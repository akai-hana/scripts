#!/bin/sh
# Run a command inside the vpn-ns network namespace as the desktop user.
#
# The command is started through `su` after entering the namespace.  A plain
# `nsenter --setuid` drops supplementary groups, which removes `wheel` and
# makes `doas` unusable from inside the session; `su` keeps the normal user
# groups and restores the interactive PATH/XAUTHORITY that PAM resets.
#
# Use vpn-root.sh only for a command that genuinely needs root.  Running
# desktop applications (especially opencode) as root leaves root-owned files
# in $HOME, which then break later user sessions.
set -eu

[ "$#" -gt 0 ] || { echo "usage: $0 command [args...]" >&2; exit 2; }

if [ "$(id -u)" -eq 0 ]; then
    echo "error: run $0 as the desktop user, not root" >&2
    echo "       use vpn-root.sh for a genuinely privileged command" >&2
    exit 1
fi

target_user=$(id -un)

exec doas ip netns exec vpn-ns su -m -s /bin/sh "$target_user" -c '
    export PATH=$0 SHELL=$1
    [ -n "$2" ] && export XAUTHORITY=$2
    shift 2
    exec "$@"
' -- "$PATH" "${SHELL:-/bin/sh}" "${XAUTHORITY:-}" "$@"
