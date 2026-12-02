#!/bin/sh
# game-run.sh CMD [ARGS...]
#
# Run a game with the dGPU pinned to its highest power state, then restore the
# previous level when it exits.  Chrysanth already handles the compositor and
# shader while a game is fullscreen; this only removes the clock ramp-up delay
# at the start of a round.  The level is written with doas (nopass for wheel).

if [ $# -eq 0 ]; then
    echo "usage: game-run.sh CMD [ARGS...]" >&2
    exit 2
fi

LEVEL=/sys/class/drm/card0/device/power_dpm_force_performance_level
[ -e "$LEVEL" ] || exec "$@"

OLD=$(cat "$LEVEL")
restore() { echo "$OLD" | doas tee "$LEVEL" >/dev/null 2>&1; }
trap restore EXIT INT TERM HUP

echo high | doas tee "$LEVEL" >/dev/null
"$@"
