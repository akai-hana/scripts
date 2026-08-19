#!/bin/bash
# run-in-vpn.sh
doas nsenter --net=/var/run/netns/vpn-ns \
  --setuid="$(id -u)" --setgid="$(id -g)" \
  -- "$@"
