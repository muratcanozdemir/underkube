# Services without kube-proxy

**Symptom:** a Service works, but the node has no rules for it, and
`conntrack -L` has no entry for its address. Or it sends connections to a Pod
that is gone, and `iptables-save` looks right.

## Mechanism

A [Service is address translation](services.md), and a [tc program](ebpf.md) can
translate. At the node's end of the client's veth it rewrites the destination of
each new connection to a backend, remembers the choice in a map, and rewrites
the replies back on their way to the client. The map does the work of conntrack,
and a second map, the list of backends, does the work of the rules.

The packet is changed before netfilter sees it. Whatever is in `iptables` or
`nftables` for that address is never reached.

## Without Kubernetes

```c
{{#include ../lab/bpf/service.bpf.c}}
```

```sh
{{#include ../lab/bpf_service.sh}}
```

```text
{{#include ../lab/out/bpf_service.txt}}
```

<div class="vm-lab" data-lab="bpf_service"></div>

Compare this with [the NAT rule](services.md). The client's address reaches the
backend unchanged, and no masquerade is needed: the translation is at the
client's own interface, which the reply cannot avoid. A dead backend is the same
problem as before, with the same answer: something must notice and update the
map.

## In Kubernetes

Attached to one client Pod's veth, the program takes that Pod's traffic to a
ClusterIP away from `kube-proxy`, which carries on serving everyone else.

```sh
{{#include ../k8s/bpf_service.sh}}
```

```text
{{#include ../k8s/out/bpf_service.txt}}
```

The counter on `kube-proxy`'s rule stands still while requests are answered.

Cilium can replace `kube-proxy` altogether. It usually translates even earlier,
when the application calls `connect`, so that no packet ever carries the
Service's address.

## Diagnosing

1. Is this traffic translated by rules or by a program? A rule counter that does
   not move (`iptables-save -c`) while requests succeed points at eBPF.
2. Look in the plugin's maps for the backends, not in the rules:
   `cilium bpf lb list`, or `bpftool map dump`.
3. A capture on the client's `eth0` shows the Service's address; one on the
   backend's shows only the Pod's.

## Change one thing

Attach the program to `ingress` only. The request reaches a backend, and its
reply arrives at the client from an address it never called, so every attempt
times out. It is the first try of the [iptables experiment](services.md) again.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
