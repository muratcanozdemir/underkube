# A Pod network in eBPF

**Symptom:** packets between Pods take a path that `ip route` and the firewall
do not explain. A rule that should drop them never counts one.

## Mechanism

**eBPF** runs a small program inside the kernel when something happens: a packet
arrives at an interface, a thread is switched, a process calls `connect`. Before
loading it, the kernel's **verifier** follows every path through it, and refuses
one that might read outside the packet or never end. The program keeps its state
in **maps**, tables that ordinary processes read and write while it runs.

A network plugin built on it has two parts: programs attached to interfaces, and
an **agent** on each node that keeps the maps in step with the cluster. The
program moves packets; the agent only says where Pods are.

The hook used here is **tc** (traffic control): a packet that arrives on, or
leaves by, an interface is shown to the program, which can change it, drop it,
pass it on to the kernel's network stack, or **redirect** it to another
interface. A redirected packet skips the node's routing and netfilter.

## Without Kubernetes

First the [Pod network](pod_network.md) made of routes and nothing else:

```sh
{{#include ../lab/routed.sh}}
```

The program looks up the destination in a map, and redirects:

```c
{{#include ../lab/bpf/forward.bpf.c}}
```

```sh
{{#include ../lab/bpf_forward.sh}}
```

```text
{{#include ../lab/out/bpf_forward.txt}}
```

<div class="vm-lab" data-lab="bpf_forward"></div>

The node forwarded six packets, then none, although the pings went on. The drop
rule that follows is in place and is never consulted. Take the entry out of the
map and the packets meet it again.

Between nodes the same program does the work of a route: node1 has none to
node2's Pods, and its map says which interface and which neighbour.

`load.py`, beside the programs, is the loader and the agent: it asks libbpf to
load the object, **pins** the program and its map in a bpf file system so that
they outlive the command, and writes the map.

## In Kubernetes

The same program, attached on two nodes of a `kind` cluster by a privileged Pod
on each. The programs replace neither the CNI plugin nor its addresses: they
take over the path for the Pods in their maps.

```sh
{{#include ../k8s/bpf_nodes.sh}}
```

```text
{{#include ../k8s/out/bpf_nodes.txt}}
```

A program is needed at both ends of the path, out of the Pod and in from the
other node. Attach only the first, and the replies are routed by a node that
never saw the request: its connection tracker calls them invalid, and they are
dropped. A packet path that is half in eBPF and half in netfilter is a common
source of one-way connectivity.

Cilium and Calico's eBPF mode are built this way, with much more in them:
policy, encapsulation, and connection tracking of their own.

## Diagnosing

1. Is anything attached? `bpftool net show`, or
   `tc filter show dev <veth> ingress` (and `egress`).
2. Which programs are loaded? `bpftool prog show`.
3. What do they believe? `bpftool map show`, `bpftool map dump id <ID>`. A stale
   entry is the eBPF form of a stale route.
4. `tcpdump` on the interface a packet is redirected *to* shows it; a firewall
   counter in between does not.

A plugin's own tool (`cilium monitor`, `calico-node -bpf`) reads the same maps
and says more about them.

## Change one thing

In the experiment, do not take `b` out of the map: instead set its interface to
`v-a`, with `load.py route /sys/fs/bpf/node 10.244.0.3 v-a`. The pings to `b`
stop, although every address and route on the machine is right. Only the map is
wrong.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
