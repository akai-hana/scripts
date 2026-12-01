#!/bin/bash
# Quick configure script to setup a virtual network space

# Create the namespace
ip netns add vpn-ns

# Create veth pair
ip link add veth0 type veth peer name veth1

# Move veth1 to the namespace
ip link set veth1 netns vpn-ns

# Assign IPs and bring interfaces up
ip addr add 192.168.100.1/24 dev veth0
ip link set veth0 up
ip netns exec vpn-ns ip addr add 192.168.100.2/24 dev veth1
ip netns exec vpn-ns ip link set veth1 up
ip netns exec vpn-ns ip link set lo up

# Enable IP forwarding
sysctl -w net.ipv4.ip_forward=1

# Add NAT and forwarding rules
iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -j MASQUERADE
iptables -A FORWARD -i veth0 -j ACCEPT
iptables -A FORWARD -o veth0 -j ACCEPT

# Set default route in the namespace
ip netns exec vpn-ns ip route add default via 192.168.100.1

# Add DNS to the namespace (optional).
# ip-netns(8) bind-mounts files from /etc/netns/<name>/ over /etc/<file>
# inside the namespace, so write there. Writing /etc/resolv.conf directly
# would modify the HOST resolver because a network namespace does not
# isolate the filesystem.
mkdir -p /etc/netns/vpn-ns
cat > /etc/netns/vpn-ns/resolv.conf <<'EOF'
nameserver 8.8.8.8
nameserver 1.1.1.1
EOF
