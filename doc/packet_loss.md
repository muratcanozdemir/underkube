# Lost packets

**Symptom:** a call that takes milliseconds sometimes takes a second or three.
Datagrams vanish. Neither end logs an error.

## Mechanism

TCP hides loss: it sends again, after a timeout that starts near a second for a
new connection and no less than 200 ms on an open one. The application sees only
delay. UDP hides nothing and reports nothing: the datagram is gone.

The kernel knows both. It passes a [tracepoint](runqueue.md) each time TCP sends
a segment again (`tcp_retransmit_skb`), and each time it frees a packet that it
did not deliver (`skb:kfree_skb`), with a **reason**.

## Which connection is losing packets?

```c
{{#include ../lab/bpf/retransmits.bpf.c}}
```

```sh
{{#include ../lab/bpf_retransmits.sh}}
```

```text
{{#include ../lab/out/bpf_retransmits.txt}}
```

<div class="vm-lab" data-lab="bpf_retransmits"></div>

`SYN_SENT` is a connection that is slow to open: look at the path, or at a full
[accept queue](tcp.md). `ESTABLISHED` is loss in the middle of a conversation.

## Why was it dropped?

```c
{{#include ../lab/bpf/drops.bpf.c}}
```

```sh
{{#include ../lab/bpf_drops.sh}}
```

```text
{{#include ../lab/out/bpf_drops.txt}}
```

<div class="vm-lab" data-lab="bpf_drops"></div>

Three causes, one symptom for the sender: silence. The reason names the place to
look next.

## In a cluster

The tracepoints belong to the kernel, not to a Pod: run such a program on the
node, as in [the run-queue experiment](runqueue.md#in-kubernetes), and filter
by address or cgroup. It sees every Pod there.

## Diagnosing

- `nstat -az TcpRetransSegs` and `UdpRcvbufErrors`, in the network namespace in
  question: that it happens, and how often.
- `ss -ti`: retransmissions of each open connection.
- `perf trace -e skb:kfree_skb`, `dropwatch` or `pwru`: where and why, live.
- A plugin that drops in its own eBPF programs has its own reasons:
  `cilium monitor --type drop`.

## Change one thing

In the drop experiment, give the slow server's socket a large buffer: remove the
`SO_RCVBUF` line. `SOCKET_RCVBUFF` stays at 0, although the program still reads
nothing. The loss has not gone; it needs more datagrams to show.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
