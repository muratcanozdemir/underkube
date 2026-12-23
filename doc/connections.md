# Refused, timed out, reset

**Symptom:** "cannot connect".

## Mechanism

| You see | What happened on the wire | Usual cause |
|---|---|---|
| `Connection refused`, at once | a TCP reset answered the SYN | nothing listens on that address and port, or a rule rejects |
| timeout, after seconds | the SYN was never answered | a drop rule, a wrong route, a dead host, a [full accept queue](tcp.md) |
| `Network is unreachable`, at once | no route on the sender | routing table |
| `Connection reset by peer`, later | a reset on an open connection | the peer's process died or closed with data unread, or a middlebox forgot the connection |

Refused is good news in a way: the packet got there and back.

A listener on `127.0.0.1` is reachable only inside its own network namespace.
It is the commonest cause of "refused" from another Pod.

## Without Kubernetes

A network policy is a packet filter. Dropping and rejecting look different to
the client:

```sh
{{#include ../lab/netpolicy.sh}}
```

```text
{{#include ../lab/out/netpolicy.txt}}
```

<div class="vm-lab" data-lab="netpolicy"></div>

The counter shows several packets for one connection: the client's SYN and its
retries. How many fit into three seconds depends on the kernel.

## In Kubernetes

A NetworkPolicy does nothing by itself. The network plugin must enforce it; if
the plugin does not, the object is accepted and ignored.

```sh
{{#include ../k8s/netpolicy.sh}}
```

```text
{{#include ../k8s/out/netpolicy.txt}}
```

Policies select Pods, add up, and are about connections, not packets: replies
to an allowed connection are allowed. An egress policy that forgets UDP and TCP
port 53 to the DNS Pods breaks every name lookup.

## Diagnosing

Run these from where the client is: `nsenter -t $PID -n` on the node gives a
Pod's network with the node's tools ([how](method.md#from-a-pod-to-its-cgroup-and-namespaces)).

```sh
curl -sS -o /dev/null -w '%{time_connect} %{time_total}\n' http://$HOST:$PORT/   # refused, or waiting?
ip route get $ADDRESS      # is there a route, and by which interface?
ss -ltn                    # in the server's namespace: which address and port listen
nft list ruleset           # on the way: which drop or reject counter moves
```

An error at once and an error after a wait are different faults: go back to the
table above with that answer. `127.0.0.1` in the `Local Address` column means
nobody outside that namespace can connect.

## Change one thing

In the experiment, start the server with `--bind 127.0.0.1`. Port 8080, which
connected, is now refused at once, though the process is running and `ss` shows
it listening: the client's packets arrive on an address that nothing listens on.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
