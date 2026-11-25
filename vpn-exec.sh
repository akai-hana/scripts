#!/bin/sh
# Convenience wrapper script to execute a command within a virtual network
sudo ip netns exec vpn-ns "$@"
