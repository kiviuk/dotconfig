#!/usr/bin/env bash
# Open Yazi in a tmux popup rooted at the target pane's working directory.

set -euo pipefail

TARGET_PANE="${1:?target pane id required}"
TARGET_CLIENT="${2:?target client name required}"
TMUX_BIN=/opt/homebrew/bin/tmux
YAZI_BIN=/opt/homebrew/bin/yazi
START_DIR=$("$TMUX_BIN" display-message -p -t "$TARGET_PANE" '#{pane_current_path}')

"$TMUX_BIN" display-popup -E -B -w 80% -h 80% -t "$TARGET_PANE" -c "$TARGET_CLIENT" \
  -d "$START_DIR" \
  -s "bg=#011423,fg=#CBE0F0" \
  "$YAZI_BIN"
