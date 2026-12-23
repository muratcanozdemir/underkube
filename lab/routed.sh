# Sourced by the eBPF experiments: a Pod network made of routes alone, with no
# bridge. Each Pod's veth ends on its node, which has a route to that one Pod.
mount -t bpf bpf /sys/fs/bpf

# on NODE CMD...: run CMD in that node's network. "-" is this machine itself.
on() {
	node=$1
	shift
	if [ "$node" = - ]; then "$@"; else nsenter --net="/run/netns/$node" "$@"; fi
}

# pod NODE NAME ADDRESS. 169.254.1.1 stands for "the node": every node end of a
# veth has it, so that the Pod has a next hop to ask for.
pod() {
	ip netns add "$2"
	on "$1" ip link add "v-$2" type veth peer name eth0 netns "$2"
	on "$1" ip addr add 169.254.1.1/32 dev "v-$2"
	on "$1" ip link set "v-$2" up
	on "$1" ip route add "$3/32" dev "v-$2"
	ip -n "$2" link set lo up
	ip -n "$2" addr add "$3/32" dev eth0
	ip -n "$2" link set eth0 up
	ip -n "$2" route add 169.254.1.1 dev eth0
	ip -n "$2" route add default via 169.254.1.1
}
in_pod() { p=$1; shift; ip netns exec "$p" "$@"; }

# attach NODE DEVICE DIRECTION PROGRAM: run a pinned program on what arrives at
# that interface (ingress) or leaves by it (egress).
attach() {
	on "$1" tc qdisc replace dev "$2" clsact
	on "$1" tc filter add dev "$2" "$3" bpf direct-action object-pinned "$4"
}
