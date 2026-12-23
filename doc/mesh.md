# Service meshes

**Symptom:** the application says it is connected to the Service, but the server
sees another peer. Every outbound call from one Pod fails at once, while the
Service works for everyone else.

## Mechanism

A service mesh puts a **proxy** in the path of a Pod's connections, to encrypt,
retry, route or count them, without changing the application. Two things have to
happen:

1. **Redirect.** A connection the application opens to somewhere else must reach
   the proxy instead. Usually an `iptables` rule in the Pod's network namespace
   does it; eBPF can do it at the `connect` call, before there is a packet.
2. **Remember.** The proxy must learn where the connection was meant to go. It
   asks the socket, with `getsockopt(SO_ORIGINAL_DST)`.

The proxy's own connections must be left alone, or they would come back to it.
Here, as in several meshes, they are told apart by the proxy's user id, 1337.

eBPF moves only the redirection into the kernel. The proxy is still a userspace
process that reads and writes every byte.

## In Kubernetes

There is no experiment without Kubernetes here: the proxy is an ordinary
program, and what is being redirected is a Pod. Three programs are attached to
the Pod's [cgroup](memory.md):

```c
{{#include ../lab/bpf/redirect.bpf.c}}
```

The proxy is as small as a proxy can be:

```python
{{#include ../k8s/mesh_proxy.py}}
```

```sh
{{#include ../k8s/mesh.sh}}
```

```text
{{#include ../k8s/out/mesh.txt}}
```

Read the two answers from the socket. The application asked for the Service and
is connected to `127.0.0.1`. The proxy knows what was asked for, and it is the
proxy that makes the connection the Service sees.

When the proxy stops, the application's calls are refused. Nothing is wrong with
the network or with the Service, and the application's own logs blame the
Service. A mesh adds a part that every call depends on.

A real mesh adds the other direction (connections arriving at the Pod), mutual
TLS between proxies, and a control plane that configures them. "Sidecarless"
meshes move the proxy to one per node; the redirect and the question stay.

## Diagnosing

- Ask the application's socket whom it is talking to: `ss -tnp` in the Pod. A
  peer of `127.0.0.1:15001` is a redirect.
- Look for the rule: `iptables-save -t nat` in the Pod's network namespace, or
  `bpftool cgroup tree` on the node.
- Read the proxy's log before the application's. A [502 or 503](http_errors.md)
  from a mesh is often the proxy's own.
- A call that fails only from Pods in the mesh: compare with one from a Pod
  outside it.

## Change one thing

Run the proxy as another user, say `runAsUser: 1000`. Its connection to the
Service is redirected to itself, which opens another, and so on, hundreds of
times within seconds, until it cannot start another thread and dies. The
application gets an empty answer, and the container is restarted with a log full
of its own address asking for the Service.
