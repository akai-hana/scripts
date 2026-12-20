#!/bin/sh
# Run a command inside the vpn-ns-2 network namespace as the desktop user.
#
# Same implementation and reasoning as vpn-run.sh: this is the default wrapper
# for desktop applications.  Use vpn-root.sh only when the command genuinely
# needs root; root-run desktop tools leave root-owned files in $HOME.
set -eu

[ "$#" -gt 0 ] || { echo "usage: $0 command [args...]" >&2; exit 2; }

if [ "$(id -u)" -eq 0 ]; then
    echo "error: run $0 as the desktop user, not root" >&2
    echo "       use vpn-root.sh for a genuinely privileged command" >&2
    exit 1
fi

target_user=$(id -un)
target_group=$(id -gn)
target_groups=$(id -G | tr ' ' ',')
cwd=$(pwd)

exec doas ip netns exec vpn-ns-2 \
    chroot -u "$target_user" -g "$target_group" -G "$target_groups" / \
    /bin/sh -c '
        cd "$0" || exit 1
        exec "$@"
    ' "$cwd" "$@"
