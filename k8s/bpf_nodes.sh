# Pod to Pod across two nodes, through eBPF programs instead of the nodes' own
# routing. One Pod on each node, and on each node an agent.
pod() { # pod NAME NODE
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $1}
spec:
  nodeName: $2
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
YAML
}
agent() { # agent NAME NODE
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $1}
spec:
  nodeName: $2
  hostNetwork: true
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sh, -c, "mount -t bpf bpf /sys/fs/bpf && sleep 3600"]
    securityContext: {privileged: true}
YAML
}
one=underkube-two-control-plane two=underkube-two-worker
pod a $one; pod b $two; agent agent1 $one; agent agent2 $two
k wait pod --all --for=condition=Ready --timeout=120s >/dev/null
ip_of() { k get pod "$1" -o jsonpath='{.status.podIP}'; }
node_of() { k get pod "$1" -o jsonpath='{.status.hostIP}'; }
a=$(ip_of a) b=$(ip_of b) node1=$(node_of agent1) node2=$(node_of agent2)
ping_b() { k exec a -- ping -c 3 -i 0.2 -q -W 1 "$b" 2>/dev/null | grep -o '.* received'; }
# The node's end of a Pod's veth is where the node's route to the Pod points.
veth() { docker exec "$1" ip -o route get "$2" | sed 's/.* dev \([^ ]*\).*/\1/'; }

echo "a is $a on one node, b is $b on the other"
echo '== routed by the nodes =='
ping_b
docker exec $one ip route get "$b" | grep -q "via $node2" && echo "node one's route to b goes to node two's address"

echo
echo '== forbid it on node one =='
docker exec $one iptables -I FORWARD -s "$a" -j DROP
ping_b

echo
echo '== programs on both nodes =='
# attach AGENT DEVICE
attach() {
	k exec "$1" -- tc qdisc replace dev "$2" clsact
	k exec "$1" -- tc filter add dev "$2" ingress bpf direct-action object-pinned /sys/fs/bpf/node/forward
}
for n in agent1 agent2; do k exec $n -- python3 /bpf/load.py load /bpf/forward.o /sys/fs/bpf/node; done
dev_a=$(veth $one "$a") dev_b=$(veth $two "$b")
k exec agent1 -- python3 /bpf/load.py route /sys/fs/bpf/node "$a" "$dev_a"
k exec agent1 -- python3 /bpf/load.py route /sys/fs/bpf/node "$b" eth0 "$node2"
k exec agent2 -- python3 /bpf/load.py route /sys/fs/bpf/node "$b" "$dev_b"
k exec agent2 -- python3 /bpf/load.py route /sys/fs/bpf/node "$a" eth0 "$node1"
# On the way out of a Pod, and on the way in from the other node. With only the
# first, the replies would still be routed by a node that never saw the request,
# and its connection tracker would have them dropped.
for dev in "$dev_a" eth0; do attach agent1 "$dev"; done
for dev in "$dev_b" eth0; do attach agent2 "$dev"; done
ping_b
echo "-- node one's map --"
k exec agent1 -- python3 /bpf/load.py show /sys/fs/bpf/node
docker exec $one iptables -D FORWARD -s "$a" -j DROP
for n in agent1 agent2; do k exec $n -- tc qdisc del dev eth0 clsact; done
