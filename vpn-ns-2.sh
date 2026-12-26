#!/bin/bash
# Set up the vpn-ns-2 network namespace, linked to the host by a veth pair.
# Run as root from the host namespace:
#
#   doas ./vpn-ns-2.sh
#   doas ip netns exec vpn-ns-2 openvpn --config ~/vpn/....ovpn
#
# Namespaces do not isolate the filesystem: $HOME and ~/vpn are the same files
# in every namespace, so each simultaneous tunnel needs its own .ovpn (and its
# own remote server) to avoid clashing with the others.
set -euo pipefail

NS=vpn-ns-2
HOST_VETH=veth2          # stays in the host namespace
NS_VETH=veth3            # moved into the namespace
SUBNET=192.168.101.0/24
HOST_IP=192.168.101.1/24
NS_IP=192.168.101.2/24

die() {
    echo "error: $*" >&2
    exit 1
}

# Add an iptables rule only if an identical one is not already there.
# usage: add_rule table chain rule...
add_rule() {
    local table=$1 chain=$2
    shift 2
    iptables -t "$table" -C "$chain" "$@" 2>/dev/null ||
        iptables -t "$table" -A "$chain" "$@"
}

# Check everything before changing anything.
[ "$(id -u)" -eq 0 ] || die "run this script as root"

if [ -e "/var/run/netns/$NS" ]; then
    die "namespace $NS already exists (delete it first: ip netns delete $NS)"
fi

if ip link show "$HOST_VETH" >/dev/null 2>&1; then
    die "interface $HOST_VETH already exists"
fi

# From inside another namespace, the new one would be nested behind its tunnel.
current_ns=$(ip netns identify $$ 2>/dev/null || true)
if [ -n "$current_ns" ]; then
    echo "warning: this shell is inside namespace '$current_ns';" >&2
    echo "         $NS will reach the internet through it, not directly" >&2
fi

# Namespace and veth pair
ip netns add "$NS"
ip link add "$HOST_VETH" type veth peer name "$NS_VETH"
ip link set "$NS_VETH" netns "$NS"

# Addresses and links
ip addr add "$HOST_IP" dev "$HOST_VETH"
ip link set "$HOST_VETH" up
ip netns exec "$NS" ip addr add "$NS_IP" dev "$NS_VETH"
ip netns exec "$NS" ip link set "$NS_VETH" up
ip netns exec "$NS" ip link set lo up

# Forwarding and NAT
sysctl -w net.ipv4.ip_forward=1
add_rule nat POSTROUTING -s "$SUBNET" -j MASQUERADE
add_rule filter FORWARD -i "$HOST_VETH" -j ACCEPT
add_rule filter FORWARD -o "$HOST_VETH" -j ACCEPT

# Default route inside the namespace
ip netns exec "$NS" ip route add default via "${HOST_IP%/*}"

# DNS for the namespace. ip-netns(8) bind-mounts files from /etc/netns/<name>/
# over /etc/<file> inside the namespace. Writing /etc/resolv.conf directly
# would change the HOST resolver.
mkdir -p "/etc/netns/$NS"
cat > "/etc/netns/$NS/resolv.conf" <<'EOF'
nameserver 8.8.8.8
nameserver 1.1.1.1
EOF

echo "namespace $NS is ready"
