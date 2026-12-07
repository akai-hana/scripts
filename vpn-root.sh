#!/bin/sh
# Run a command inside the vpn-ns network namespace with root privileges.
#
# Prefer vpn-exec.sh / vpn-run.sh for desktop applications.  A root-run
# program inherits HOME=/home/akai from doas keepenv and can create root-owned
# files in the user's home.
set -eu

[ "$#" -gt 0 ] || { echo "usage: $0 command [args...]" >&2; exit 2; }

case ${1##*/} in
    opencode)
        echo "warning: running opencode as root will leave root-owned files in $HOME" >&2
        echo "         use vpn-exec.sh opencode instead" >&2
        ;;
esac

exec doas ip netns exec vpn-ns "$@"
