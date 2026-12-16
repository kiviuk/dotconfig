#!/usr/bin/env bash
# Move the active window between quick-terminal and the regular tmux session,
# inserting it after the target session's active window.

set -euo pipefail

TMUX_BIN=/opt/homebrew/bin/tmux
QUICK_SESSION="quick-terminal"

SRC_SESSION="${1:?source session required}"
WIN_ID="${2:?window id required}"

if [[ "$SRC_SESSION" == "$QUICK_SESSION" ]]; then
  # Pick the most recently active attached client outside quick-terminal.
  TARGET_SESSION=$("$TMUX_BIN" list-clients -F '#{client_activity}|#{session_name}' \
    | sort -t'|' -k1,1nr \
    | awk -F'|' -v q="$QUICK_SESSION" '$2 != q { print $2; exit }')

  if [[ -z "$TARGET_SESSION" ]]; then
    TARGET_SESSION=$("$TMUX_BIN" list-sessions -F '#{session_name}' \
      | awk -v q="$QUICK_SESSION" '$0 != q { print; exit }')
  fi
else
  if ! "$TMUX_BIN" has-session -t "=$QUICK_SESSION" 2>/dev/null; then
    "$TMUX_BIN" display-message "Quick terminal session does not exist"
    exit 0
  fi
  TARGET_SESSION=$QUICK_SESSION
fi

if [[ -z "$TARGET_SESSION" ]]; then
  "$TMUX_BIN" display-message "No target tmux session found"
  exit 0
fi

# Keep the source session alive when moving its only window.
WIN_COUNT=$("$TMUX_BIN" display-message -p -t "=${SRC_SESSION}:" '#{session_windows}')
if [[ "$WIN_COUNT" -le 1 ]]; then
  "$TMUX_BIN" new-window -d -t "=${SRC_SESSION}:"
fi

# Insert right after the target session's active window and select it.
"$TMUX_BIN" move-window -a -s "$WIN_ID" -t "=${TARGET_SESSION}:"
"$TMUX_BIN" move-window -r -t "=${SRC_SESSION}"
