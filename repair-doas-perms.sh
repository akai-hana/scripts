#!/bin/sh
# repair-doas-perms.sh - one-time privileged repair
#
# Run as root, for example:
#   pkexec /home/akai/eudaimonia/scripts/repair-doas-perms.sh
# or
#   su -c /home/akai/eudaimonia/scripts/repair-doas-perms.sh
#
# Why this is needed:
#   /etc/doas.conf is a symlink into this dotfiles repo, and doas refuses to
#   run unless the resolved file is owned by root. Before the guard was added,
#   fix-ownership.sh reclaimed that file to the desktop user, breaking doas.
#
# It also restores the packaged /etc/resolv.conf -> /run/resolvconf/resolv.conf
# layout and regenerates it, so DHCP DNS plus the static fallbacks in
# /etc/resolvconf.conf are used.

set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "error: must be run as root" >&2
    echo "  pkexec $0" >&2
    echo "  su -c $0" >&2
    exit 1
fi

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
repo_root=$(dirname "$script_dir")
doas_conf="$repo_root/dotfiles/chimera/etc/doas.conf"

if [ ! -f "$doas_conf" ]; then
    echo "error: $doas_conf not found" >&2
    exit 1
fi

# Restore the ownership/mode that doas requires. 0644 keeps the file
# readable so git can still hash it (it is tracked in the dotfiles repo);
# doas only forbids group/other write access.
chown root:root "$doas_conf"
chmod 0644 "$doas_conf"

# Back to the packaged layout: resolvconf writes into /run, and /etc points
# there. This keeps DHCP-provided DNS and the static fallback list merged.
mkdir -p /run/resolvconf
ln -sfn ../run/resolvconf/resolv.conf /etc/resolv.conf
/usr/bin/resolvconf -u || true

echo "repaired:"
ls -l /etc/doas.conf "$doas_conf" /etc/resolv.conf
cat /etc/resolv.conf
if doas -C /etc/doas.conf >/dev/null 2>&1; then
    echo "doas config: OK"
else
    echo "doas config: still failing, check /etc/doas.conf" >&2
fi
if getent hosts example.com >/dev/null 2>&1; then
    echo "dns: OK"
else
    echo "dns: FAILED" >&2
fi
