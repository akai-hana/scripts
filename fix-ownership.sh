#!/bin/sh
# fix-ownership.sh - reclaim files under $HOME that are not owned by you
#
# This repairs the damage caused by running ordinary commands as root, e.g.
#   doas mv / doas cp / doas rm / doas ln / doas make
# or by a rootless container writing into a bind-mounted home directory.
#
# Rootless container storage is deliberately skipped: those files must keep
# their subuid/subgid ownership or podman/distrobox will break.
#
# /etc/doas.conf is a symlink into this repo. doas refuses to run unless its
# config is owned by root, so that one file must never be reclaimed.
#
# Usage:
#   doas fix-ownership.sh [--dry-run] [path ...]
#
# With no path, the user's home directory is scanned.

set -u

# Work out which user to give the files back to. When run through doas or
# sudo, USER/LOGNAME still describe the invoking user, but be explicit.
user=${DOAS_USER:-${SUDO_USER:-${USER:-}}}
if [ -z "$user" ]; then
    user=$(id -un)
fi

if [ "$user" = "root" ]; then
    echo "refusing to run: target user resolved to root" >&2
    echo "run as 'doas $0' from your normal account" >&2
    exit 1
fi

group=$(id -gn "$user")
home=$(getent passwd "$user" | cut -d: -f6)
[ -n "$home" ] || home=$HOME
home=$(CDPATH= cd "$home" && pwd -P) || {
    echo "error: cannot access home directory for $user" >&2
    exit 1
}

# /etc/doas.conf points here and must stay owned by root. Match with a
# wildcard prefix so relative scan paths ("./eudaimonia/...") are covered too.
doas_conf="*/eudaimonia/dotfiles/chimera/etc/doas.conf"

dry_run=0
if [ "${1:-}" = "--dry-run" ]; then
    dry_run=1
    shift
fi

[ "$#" -gt 0 ] || set -- "$home"

# Canonicalise the scan roots so the absolute prune patterns always match.
# (doas preserves the working directory, so relative paths still work.)
new_args=
for p in "$@"; do
    if [ ! -d "$p" ]; then
        echo "error: not a directory: $p" >&2
        exit 1
    fi
    abs=$(CDPATH= cd "$p" && pwd -P) || exit 1
    new_args="$new_args$abs
"
done
old_ifs=$IFS
IFS='
'
set -f
set -- $new_args
set +f
IFS=$old_ifs

# -xdev: never cross into a different filesystem (e.g. ~/mount).
# Pruned paths: rootless container storage and the media mount.
if [ "$dry_run" -eq 1 ]; then
    find "$@" -xdev \
        \( -path "$home/.local/share/containers" \
           -o -path "$home/distrobox" \
           -o -path "$home/mount" \
           -o -path "$doas_conf" \) -prune -o \
        ! -user "$user" -print
else
    find "$@" -xdev \
        \( -path "$home/.local/share/containers" \
           -o -path "$home/distrobox" \
           -o -path "$home/mount" \
           -o -path "$doas_conf" \) -prune -o \
        ! -user "$user" -exec chown -h "$user:$group" {} +
fi
