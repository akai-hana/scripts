#!/bin/sh
# Convenience wrapper script to execute a command within a virtual network
doas ip netns exec vpn-ns "$@"
