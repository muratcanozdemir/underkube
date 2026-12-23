# The Pod network

**Symptom:** Pods on one node talk; across nodes they do not. Or one Pod is cut
off.

## Mechanism

A Pod's network namespace starts with only loopback. The CNI plugin connects
it, usually with a **veth pair**: two interfaces joined like a cable, one end
in the Pod, one in the node. It assigns an address and adds routes. The node
ends are joined by a bridge, or each is routed separately.

Between nodes, the Pod network is either **routed** (the underlying network
knows where each node's Pod range is) or **overlaid** (packets are wrapped in
packets between nodes, such as VXLAN). Kubernetes requires only the result:
every Pod reaches every Pod without NAT. Some plugins move packets with
[eBPF programs](ebpf.md) instead of the node's routes.

## Without Kubernetes

A node with two Pods and a bridge:

```sh
{{#include ../lab/netns.sh}}
```

```sh
{{#include ../lab/pod_network.sh}}
```

```text
{{#include ../lab/out/pod_network.txt}}
```

<div class="vm-lab" data-lab="pod_network"></div>

Inside the Pod there is one interface, whose `@if` number is the index of its
other end on the node, a default route to the bridge and a route to the Pod
subnet. On the node both other ends belong to `cni0`. Taking one down lost
every packet while the addresses and routes printed above stayed as they were,
so a correct `ip route` does not clear the path.

## Diagnosing

Follow the packet, one hop at a time: the Pod's `ip route`; the node end of the
veth (`ip link`, is it up, is it in the bridge); the node's routes to the other
node's Pod range; the firewall in between (an overlay is UDP, and is often what
is blocked). `tcpdump` on each interface says where packets stop.

## Change one thing

Instead of pulling `b`'s link down, delete its default route:
`ip -n b route del default`. The pings still get through, because `a` and `b`
are on the same subnet. The gateway is needed only to leave the node's range.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
