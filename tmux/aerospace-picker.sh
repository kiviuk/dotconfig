#!/bin/bash
set -euo pipefail

TMUX_BIN="/opt/homebrew/bin/tmux"
FZF_BIN="/opt/homebrew/bin/fzf"
AEROSPACE_BIN="/opt/homebrew/bin/aerospace"
JQ_BIN="/opt/homebrew/bin/jq"
OSASCRIPT_BIN="/usr/bin/osascript"
HELIUM_SCRIPT="${HOME}/.config/tmux/helium-tabs.applescript"
SCRIPT="${HOME}/.config/tmux/aerospace-picker.sh"

usage() {
    echo "Usage: $(basename "$0") [--apps|--windows|--helium-tabs]" >&2
    echo "  --apps         Pick an open application, then a window if it has several" >&2
    echo "  --windows      Pick a specific open window" >&2
    echo "  --helium-tabs  Pick an open Helium tab (active tab first)" >&2
}

mode="${1:---windows}"
case "$mode" in
    --apps|--windows|--helium-tabs) ;;
    -h|--help) usage; exit 0 ;;
    *) usage; exit 2 ;;
esac

# Shared fzf styling copied from the tmux Branch/Worktree picker.
FZF_STYLE=(
    --height=100%
    --reverse
    --no-sort
    --delimiter=$'\t'
    --ansi
    --tabstop=1
    --info=inline-right
    --highlight-line
    --pointer='▌'
    --border=sharp
    --border-label-pos=0
    --preview-window=down,35%,wrap,border-sharp
    --preview-label='Preview'
    --preview-label-pos=0
    --color='bg:#011423,fg:#CBE0F0,fg+:#EAF6FF,bg+:#15334B,hl:#0FC5ED,hl+:#24EAF7,info:#7FAAC2,prompt:#0FC5ED,pointer:#24EAF7,marker:#A277FF,spinner:#7FAAC2,header:#A277FF,border:#214969,preview-border:#214969,preview-bg:#011423,label:#0FC5ED,gutter:#011423'
)

focus_window_from_json() {
    local json="$1"
    local prompt="$2"
    local label="$3"
    local selected

    if ! selected="$(
        "$JQ_BIN" -r '.[] | [."app-name", (."window-title" // "(untitled window)"), (."window-id" | tostring)] | @tsv' <<<"$json" |
            "$FZF_BIN" "${FZF_STYLE[@]}" \
                --with-nth=1,2 \
                --nth=1,2 \
                --prompt="$prompt" \
                --border-label="$label" \
                --header='Enter: focus window  |  Esc: cancel' \
                --preview='printf "Application: %s\nWindow: %s\nWindow ID: %s\n" {1} {2} {3}'
    )"; then
        return 1
    fi

    awk -F '\t' '{ print $NF }' <<<"$selected"
}

run_picker() {
    local selection_file="$1"
    local windows_json app_rows app_selection app_name app_windows count window_id
    local helium_rows helium_selection tab_marker tab_title tab_url window_label helium_window_id helium_tab_id tab_index

    windows_json="$("$AEROSPACE_BIN" list-windows --all --json)"
    [[ "$("$JQ_BIN" 'length' <<<"$windows_json")" -gt 0 ]] || return 0

    if [[ "$mode" == "--apps" ]]; then
        app_rows="$("$JQ_BIN" -r 'sort_by(."app-name") | group_by(."app-name")[] | [.[0]["app-name"], (length | tostring)] | @tsv' <<<"$windows_json")"
        if ! app_selection="$(printf '%s\n' "$app_rows" |
            "$FZF_BIN" "${FZF_STYLE[@]}" \
                --with-nth=1,2 \
                --nth=1 \
                --prompt='Application> ' \
                --border-label='Applications' \
                --header='Enter: choose application  |  Esc: cancel' \
                --preview='printf "Application: %s\nOpen windows: %s\n" {1} {2}')"; then
            return 0
        fi

        app_name="$(awk -F '\t' '{ print $1 }' <<<"$app_selection")"
        app_windows="$("$JQ_BIN" --arg app "$app_name" '[.[] | select(."app-name" == $app)]' <<<"$windows_json")"
        count="$("$JQ_BIN" 'length' <<<"$app_windows")"

        if [[ "$count" -eq 1 ]]; then
            window_id="$("$JQ_BIN" -r '.[0]["window-id"]' <<<"$app_windows")"
        else
            window_id="$(focus_window_from_json "$app_windows" 'Window> ' "$app_name windows")" || return 0
        fi
        [[ "$window_id" =~ ^[0-9]+$ ]] && printf '%s\n' "$window_id" >"$selection_file"
    elif [[ "$mode" == "--windows" ]]; then
        window_id="$(focus_window_from_json "$windows_json" 'Window> ' 'Applications + Windows')" || return 0
        [[ "$window_id" =~ ^[0-9]+$ ]] && printf '%s\n' "$window_id" >"$selection_file"
    else
        helium_rows="$("$OSASCRIPT_BIN" "$HELIUM_SCRIPT" list)" || return 0
        [[ -n "$helium_rows" ]] || return 0

        if ! helium_selection="$(printf '%s\n' "$helium_rows" |
            "$FZF_BIN" "${FZF_STYLE[@]}" \
                --with-nth=1,2,3 \
                --nth=1,2,3 \
                --prompt='Helium Tab> ' \
                --border-label='Helium Tabs' \
                --header='Active tab first; others in tab order  |  Enter: switch tab  |  Esc: cancel' \
                --preview='printf "Title: %s\nURL: %s\nBrowser window: %s\n" {2} {3} {4}')"; then
            return 0
        fi

        IFS=$'\t' read -r tab_marker tab_title tab_url window_label helium_window_id helium_tab_id tab_index <<<"$helium_selection"
        if [[ "$helium_window_id" =~ ^[0-9]+$ && "$helium_tab_id" =~ ^[0-9]+$ ]]; then
            printf 'helium\t%s\t%s\n' "$helium_window_id" "$helium_tab_id" >"$selection_file"
        fi
    fi
}

if [[ "${2:-}" == "--popup" ]]; then
    selection_file="${3:?selection file argument required}"
    run_picker "$selection_file"
    exit 0
fi

for executable in "$TMUX_BIN" "$FZF_BIN" "$AEROSPACE_BIN" "$JQ_BIN" "$OSASCRIPT_BIN" /usr/bin/open /bin/ps /usr/bin/lsappinfo; do
    if [[ ! -x "$executable" ]]; then
        echo "Required command not found: $executable" >&2
        exit 1
    fi
done

client="$("$TMUX_BIN" list-clients -F '#{client_name}' 2>/dev/null | head -n 1)"
if [[ -z "$client" ]]; then
    echo "No attached tmux client is available for the fzf popup." >&2
    exit 1
fi

pane="$("$TMUX_BIN" display-message -p -t "$client" '#{pane_id}')"
start_dir="$("$TMUX_BIN" display-message -p -t "$client" '#{pane_current_path}')"
client_pid="$("$TMUX_BIN" list-clients -F '#{client_pid}' | head -n 1)"

# Find the terminal app hosting this tmux client so the popup can receive keys.
terminal_app=""
pid="$client_pid"
while [[ "$pid" =~ ^[0-9]+$ ]] && (( pid > 1 )); do
    process_path="$(/bin/ps -p "$pid" -o comm= 2>/dev/null | sed 's/^[[:space:]]*//')"
    case "$process_path" in
        *.app/Contents/MacOS/*)
            terminal_app="${process_path%%.app/Contents/MacOS/*}.app"
            break
            ;;
    esac
    parent_pid="$(/bin/ps -p "$pid" -o ppid= 2>/dev/null | tr -d '[:space:]')"
    [[ -n "$parent_pid" && "$parent_pid" != "$pid" ]] || break
    pid="$parent_pid"
done

previous_app_asn="$(/usr/bin/lsappinfo front 2>/dev/null || true)"
selection_file="$(mktemp "${TMPDIR:-/tmp}/aerospace-picker.XXXXXX")"
trap 'rm -f "$selection_file"' EXIT

if [[ -n "$terminal_app" ]]; then
    /usr/bin/open -a "$terminal_app"
    sleep 0.2
fi

# Run fzf in a tmux popup, matching the existing tmux picker appearance.
"$TMUX_BIN" display-popup -E -B -w 80% -h 70% \
    -c "$client" -t "$pane" -d "$start_dir" \
    -s 'bg=#011423,fg=#CBE0F0' \
    "$SCRIPT" "$mode" --popup "$selection_file" || true

selection="$(tr -d '\n' <"$selection_file")"
if [[ "$selection" == helium$'\t'* ]]; then
    IFS=$'\t' read -r selection_type helium_window_id helium_tab_id <<<"$selection"
    if [[ "$helium_window_id" =~ ^[0-9]+$ && "$helium_tab_id" =~ ^[0-9]+$ ]]; then
        if ! "$OSASCRIPT_BIN" "$HELIUM_SCRIPT" select "$helium_window_id" "$helium_tab_id" && [[ -n "$previous_app_asn" ]]; then
            /usr/bin/lsappinfo setfront "$previous_app_asn" >/dev/null 2>&1 || true
        fi
    fi
elif [[ "$selection" =~ ^[0-9]+$ ]]; then
    "$AEROSPACE_BIN" focus --window-id "$selection"
elif [[ -n "$previous_app_asn" ]]; then
    /usr/bin/lsappinfo setfront "$previous_app_asn" >/dev/null 2>&1 || true
fi
