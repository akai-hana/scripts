#!/bin/bash
# Quick configure script to setup a virtual network space

# Create the namespace
ip netns add vpn-ns2

# Create veth pair
ip link add veth0 type veth peer name veth1

# Move veth1 to the namespace
ip link set veth1 netns vpn-ns2

# Assign IPs and bring interfaces up
ip addr add 192.168.100.1/24 dev veth0
ip link set veth0 up
ip netns exec vpn-ns2 ip addr add 192.168.100.2/24 dev veth1
ip netns exec vpn-ns2 ip link set veth1 up
ip netns exec vpn-ns2 ip link set lo up

# Enable IP forwarding
sysctl -w net.ipv4.ip_forward=1

# Add NAT and forwarding rules
iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -j MASQUERADE
iptables -A FORWARD -i veth0 -j ACCEPT
iptables -A FORWARD -o veth0 -j ACCEPT

# Set default route in the namespace
ip netns exec vpn-ns2 ip route add default via 192.168.100.1

# Add DNS to the namespace (optional)
ip netns exec vpn-ns2 bash -c "echo 'nameserver 8.8.8.8' > /etc/resolv.conf"
