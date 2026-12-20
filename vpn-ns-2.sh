#!/bin/bash
# Quick configure script to setup a second virtual network space (vpn-ns-2)
#
# Same idea as vpn-ns.sh, but with its own veth pair and subnet so it can
# coexist with vpn-ns.  Run it from the host namespace, then:
#
#   doas ip netns exec vpn-ns-2 openvpn --config ~/vpn/....ovpn
#
# Note that namespaces do not isolate the filesystem: $HOME and ~/vpn are the
# same files for both namespaces, so a second tunnel needs its own .ovpn (and
# its own remote server) to avoid clashing with the first one.

NS=vpn-ns-2
HOST_VETH=veth2          # stays in the host namespace
NS_VETH=veth3            # moved into the namespace
SUBNET=192.168.101.0/24
HOST_IP=192.168.101.1/24
NS_IP=192.168.101.2/24

# Refuse to run twice: a half-configured namespace is confusing to debug.
if ip netns list | awk '{print $1}' | grep -qx "$NS"; then
    echo "error: namespace $NS already exists" >&2
    echo "       delete it first: ip netns delete $NS" >&2
    exit 1
fi

# The host namespace reaches the internet directly.  From inside another
# namespace the new one would instead be nested behind that tunnel.
current_ns=$(ip netns identify $$ 2>/dev/null)
if [ -n "$current_ns" ]; then
    echo "warning: this shell is inside namespace '$current_ns';" >&2
    echo "         $NS will reach the internet through it, not directly" >&2
fi

# Create the namespace
ip netns add "$NS"

# Create veth pair
ip link add "$HOST_VETH" type veth peer name "$NS_VETH"

# Move the peer into the namespace
ip link set "$NS_VETH" netns "$NS"

# Assign IPs and bring interfaces up
ip addr add "$HOST_IP" dev "$HOST_VETH"
ip link set "$HOST_VETH" up
ip netns exec "$NS" ip addr add "$NS_IP" dev "$NS_VETH"
ip netns exec "$NS" ip link set "$NS_VETH" up
ip netns exec "$NS" ip link set lo up

# Enable IP forwarding
sysctl -w net.ipv4.ip_forward=1

# Add NAT and forwarding rules
iptables -t nat -A POSTROUTING -s "$SUBNET" -j MASQUERADE
iptables -A FORWARD -i "$HOST_VETH" -j ACCEPT
iptables -A FORWARD -o "$HOST_VETH" -j ACCEPT

# Set default route in the namespace
ip netns exec "$NS" ip route add default via "${HOST_IP%/*}"

# Add DNS to the namespace (optional).
# ip-netns(8) bind-mounts files from /etc/netns/<name>/ over /etc/<file>
# inside the namespace, so write there. Writing /etc/resolv.conf directly
# would modify the HOST resolver because a network namespace does not
# isolate the filesystem.
mkdir -p "/etc/netns/$NS"
cat > "/etc/netns/$NS/resolv.conf" <<'EOF'
nameserver 8.8.8.8
nameserver 1.1.1.1
EOF
