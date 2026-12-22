# Sourced by the network experiments: a bridge with namespaces on it, which is
# the shape of a node and its Pods under a bridge-based CNI.
ip link add cni0 type bridge
ip addr add 10.244.0.1/24 dev cni0
ip link set cni0 up

# pod NAME ADDRESS: a namespace joined to the bridge by a veth pair.
pod() {
	ip netns add "$1"
	ip link add "v-$1" type veth peer name eth0 netns "$1"
	ip link set "v-$1" master cni0 up
	ip -n "$1" link set lo up
	ip -n "$1" addr add "$2/24" dev eth0
	ip -n "$1" link set eth0 up
	ip -n "$1" route add default via 10.244.0.1
}
in_pod() { p=$1; shift; ip netns exec "$p" "$@"; }
