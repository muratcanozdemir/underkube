# Services are address translation

**Symptom:** the Service's address does not answer ping. Requests reach a dead
Pod. A Pod cannot reach itself through its own Service.

## Mechanism

A ClusterIP is on no interface. It exists only in rules on every node, which
rewrite the destination of a new connection to one backend's address
(**DNAT**). The kernel's connection tracker, *conntrack*, remembers the choice,
rewrites the rest of the connection the same way, and translates replies back.

Two consequences follow. Balancing is per **connection**, not per request, so
one long-lived HTTP/2 or database connection stays on one Pod. And a reply must
come back through the node that translated the request.

## Without Kubernetes

One rule stands in for a Service with two backends:

```sh
{{#include ../lab/services.sh}}
```

```text
{{#include ../lab/out/services.txt}}
```

<div class="vm-lab" data-lab="services"></div>

The first attempt is the fault called *asymmetric routing*: the request went
through the node's rules and the reply did not. It is why a Kubernetes node
requires `net.bridge.bridge-nf-call-iptables` with bridge networking.

A backend calling its own Service is a case of its own, often called
*hairpin*. When the rule picks the caller, the packet comes back to it with its
own address as the source, and the kernel drops a packet from outside that
claims to be from itself. Without masquerade the other choice fails too, as the
first attempt did, so both calls time out. `kube-proxy` marks a Pod's
connections to itself for masquerade. Where the frame has to leave a bridge by
the port it came in by, that port needs *hairpin mode* as well, which is for the
network plugin to set.

## In Kubernetes

`kube-proxy` writes such rules (with nftables or iptables), and some network
plugins do the same job [with eBPF](ebpf_services.md). It writes them from EndpointSlices, which
list only the Pods whose [readiness](rollouts.md) probe passes. That answers
the dead-backend case above: the rule is changed by a controller, after a
delay, not by the death itself.

```sh
{{#include ../k8s/services.sh}}
```

```text
{{#include ../k8s/out/services.txt}}
```

The replies need no masquerade here: `kind` routes each Pod's veth through the
node rather than bridging them, so a reply cannot go round the translation.

## Diagnosing

1. Does the Service have endpoints? `kubectl get endpointslice`. None usually
   means a selector that matches nothing, or Pods that are not ready.
2. Does the Pod answer on its own address? If so the application is fine.
3. Are the rules on the node? `nft list ruleset`, `iptables-save`.
4. What did conntrack record? `conntrack -L --orig-dst <ClusterIP>`.
   `[UNREPLIED]` means nothing came back the way it went.

A full conntrack table (`nf_conntrack: table full` in the kernel log, compare
`nf_conntrack_count` with `nf_conntrack_max`) drops new connections at random
for every Pod on the node.

## Change one thing

Set `net.ipv4.ip_forward=0` instead of 1. Before you run it: which of the
attempts still work, with masquerade or without?

<div class="vm-lab" data-lab="services.change"></div>

<details>
<summary>What it prints</summary>

```text
{{#include ../lab/out/services.change.txt}}
```

</details>

Every attempt times out. The rule still rewrites the address, but the node will
not pass the packet on to it. The dead backend no longer looks any different
from the live one, and there is no connection to remember.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
