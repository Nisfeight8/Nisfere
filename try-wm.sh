#!/usr/bin/env bash
#
# try-wm.sh — this checkout's shell in nisfere-wm, in a window of the desktop in
# use (or on the whole screen, from a text console). It needs a checkout of
# nisfere-wm next to this one, in $HOME or in $NISFERE_WM_DIR.
#
# The settings are your real ones: what you change in there changes on your
# desktop too.
#
# Usage: ./try-wm.sh [command to run inside, instead of foot]

set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for wm in "${NISFERE_WM_DIR:-}" "$here/../nisfere-wm" "$HOME/nisfere-wm"; do
    [[ -n "$wm" && -x "$wm/run.sh" ]] && break
    wm=""
done
if [[ -z "$wm" ]]; then
    echo "nisfere-wm's checkout wasn't found. Say where it is: NISFERE_WM_DIR=/path/to/nisfere-wm $0" >&2
    exit 1
fi

# It keeps the shell from putting the computer to sleep, and the like.
export NISFERE_NESTED=1
# Also for `qs ipc call` in there, which would else reach the desktop's.
export QS_CONFIG_PATH="$here/shell/shell.qml"
# A session bus of its own: notifications and the tray in there aren't the
# desktop's.
exec dbus-run-session "$wm/run.sh" "awww-daemon >/dev/null 2>&1 & qs & ${*:-foot}"
