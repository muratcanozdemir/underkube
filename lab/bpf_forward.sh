. /lab/routed.sh
sysctl -qw net.ipv4.ip_forward=1
pod - a 10.244.0.2
pod - b 10.244.0.3
ping_b() { in_pod a ping -c 3 -i 0.2 -q -W 1 10.244.0.3 | grep -o '.* received'; }
forwarded() { nft list chain ip node forward | grep -o 'counter packets [0-9]*'; }

# The node's firewall: count what it forwards.
nft -f - <<'NFT'
table ip node {
	chain forward {
		type filter hook forward priority 0; policy accept;
		counter
	}
}
NFT
echo '== routed by the node: a to b =='
ip route | grep 'dev v-'
ping_b
echo "the node's forward chain: $(forwarded)"

echo
echo '== a program where each veth arrives on the node =='
python3 /bpf/load.py load /bpf/forward.o /sys/fs/bpf/node
python3 /bpf/load.py route /sys/fs/bpf/node 10.244.0.2 v-a
python3 /bpf/load.py route /sys/fs/bpf/node 10.244.0.3 v-b
attach - v-a ingress /sys/fs/bpf/node/forward
attach - v-b ingress /sys/fs/bpf/node/forward
tc filter show dev v-a ingress | grep -o 'forward.*direct-action'
nft flush chain ip node forward; nft add rule ip node forward counter
ping_b
echo "the node's forward chain: $(forwarded)"
python3 /bpf/load.py show /sys/fs/bpf/node

echo
echo '== now forbid it, in the firewall =='
nft insert rule ip node forward ip saddr 10.244.0.2 drop
ping_b

echo
echo '== take b out of the map: the packets go through the node again =='
python3 /bpf/load.py unroute /sys/fs/bpf/node 10.244.0.3
ping_b
nft delete table ip node

echo
echo '== two nodes and a wire between them =='
ip netns add node1
ip netns add node2
ip -n node1 link add wire type veth peer name wire netns node2
n=1
for node in node1 node2; do
	on $node sysctl -qw net.ipv4.ip_forward=1
	on $node ip link set lo up
	on $node ip addr add 192.168.50.$n/24 dev wire
	on $node ip link set wire up
	n=2
done
pod node1 c 10.244.1.2
pod node2 d 10.244.2.2
ping_d() { in_pod c ping -c 3 -i 0.2 -q -W 1 10.244.2.2 | grep -o '.* received'; }
echo "no route to the other node's Pods yet: $(ping_d)"
# Each node has a map of its own: where its own Pods are, and on which other
# node everyone else's are. An agent on each node keeps it in step with the cluster.
python3 /bpf/load.py load /bpf/forward.o /sys/fs/bpf/node1
python3 /bpf/load.py load /bpf/forward.o /sys/fs/bpf/node2
on node1 python3 /bpf/load.py route /sys/fs/bpf/node1 10.244.1.2 v-c
on node1 python3 /bpf/load.py route /sys/fs/bpf/node1 10.244.2.2 wire 192.168.50.2
on node2 python3 /bpf/load.py route /sys/fs/bpf/node2 10.244.2.2 v-d
on node2 python3 /bpf/load.py route /sys/fs/bpf/node2 10.244.1.2 wire 192.168.50.1
attach node1 v-c ingress /sys/fs/bpf/node1/forward
attach node1 wire ingress /sys/fs/bpf/node1/forward
attach node2 v-d ingress /sys/fs/bpf/node2/forward
attach node2 wire ingress /sys/fs/bpf/node2/forward
echo "with a program on each veth and each end of the wire: $(ping_d)"
echo "node1's route to 10.244.2.0/24: $(on node1 ip route show 10.244.2.0/24 | grep . || echo none)"
echo "-- node1's map --"
on node1 python3 /bpf/load.py show /sys/fs/bpf/node1
