#!/bin/sh
# Run macOS GPU checks without opening a window or activating a Space.
set -eu
godot=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
if [ "$#" -eq 0 ]; then
    echo "Usage: $0 [--fixed-fps 60] --script res://tools/...gd [-- arguments]" >&2
    exit 2
fi
# Some builds silently ignore unknown flags. Never fall back to a regular window.
if ! "$godot" --embedded --help | grep -F '"embedded" (' >/dev/null; then
    echo "This Godot build does not advertise the embedded display driver." >&2
    exit 1
fi
# Godot 4.8 requires a debugger, process and window ID even for offscreen
# rendering. Use its local debugger and our own PID (preserved by exec).
# The embedded macOS driver ignores the parent window, so pass -1.
exec "$godot" --embedded --debug --editor-pid "$$" --wid -1 \
    --skip-breakpoints --ignore-error-breaks \
    --rendering-driver "${GODOT_RENDERING_DRIVER:-metal}" --audio-driver Dummy \
    --disable-vsync --path "$(dirname "$0")/../.." "$@"
