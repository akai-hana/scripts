#!/bin/sh
# Run a command inside the vpn-ns network namespace as the desktop user.
#
# The command is started through `chroot -u/-g/-G` (with / as the root) after
# entering the namespace.  Unlike `su`, this drops back to the invoking user
# with the full supplementary group list (including wheel, needed for doas)
# without calling setsid(), so the process keeps the shell's controlling
# terminal, foreground process group, and SIGWINCH handling for TUI resizes.
# `nsenter --setuid` is not used because it discards supplementary groups.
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
target_group=$(id -gn)
target_groups=$(id -G | tr ' ' ',')
cwd=$(pwd)

exec doas ip netns exec vpn-ns \
    chroot -u "$target_user" -g "$target_group" -G "$target_groups" / \
    /bin/sh -c '
        cd "$0" || exit 1
        exec "$@"
    ' "$cwd" "$@"
