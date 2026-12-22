# TCP states and queues

**Symptom:** thousands of sockets in `CLOSE_WAIT` or `TIME_WAIT`. Connections
time out although the server is idle. `Cannot assign requested address`.

## Mechanism

- `CLOSE_WAIT`: the peer has closed; **your application has not**. It lasts
  until your code calls `close`. A growing number is a leak in that program.
- `TIME_WAIT`: you closed first, and the kernel is waiting out stray packets,
  60 seconds on Linux. Normal, though very many short connections to one
  destination use up source ports.
- A listener has a queue of connections not yet `accept`ed. The kernel
  completes the handshake for them without the application. When the queue is
  full, new SYNs are dropped, and clients see timeouts.
- An outgoing connection needs a free source port for that destination
  address and port, from `ip_local_port_range`.

## Without Kubernetes

```python
{{#include ../lab/tcp.py}}
```

```text
{{#include ../lab/out/tcp.txt}}
```

<div class="vm-lab" data-lab="tcp"></div>

A backlog of 2 accepted three: the kernel allows one more than asked.

```sh
{{#include ../lab/ports.sh}}
```

```text
{{#include ../lab/out/ports.txt}}
```

<div class="vm-lab" data-lab="ports"></div>

The limit is per destination: a second destination gets all the ports again.

## In Kubernetes

These are per network namespace, so look inside the Pod's. The same exhaustion
happens on a node when many Pods' connections to one outside address are
rewritten to the node's address.

## Diagnosing

```sh
ss -s                               # totals by state
ss -tanp state close-wait           # whose they are
ss -ltn                             # Recv-Q is the queue now, Send-Q its limit
nstat -az TcpExtListenDrops TcpRetransSegs
```

`Too many open files` is a different limit: descriptors per process
(`/proc/<pid>/limits`). A socket leak reaches it first.

## Change one thing

In the experiment, give the slow listener `backlog=0`. One connection is
established and the rest time out, again one more than asked. The server's code
never ran for any of them.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
