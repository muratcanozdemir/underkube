# Introduction

Kubernetes is easier to understand from the Linux kernel upwards than from its
objects downwards. A cluster is a distributed system that makes heavy use of
Linux primitives, and most operational symptoms become plain once you know
which mechanism is underneath.

This book follows one chain, over and over:

**symptom → Kubernetes abstraction → Linux or distributed-systems primitive →
observable evidence → failure mode**

The aim is that you can diagnose a failure you have never seen, by finding the
primitive responsible, instead of searching for a YAML property.

## How it is put together

Every chapter is built around experiments. Where the mechanism is the kernel's,
the experiment runs **without Kubernetes**, and then again in a cluster to show
how Kubernetes presents the same thing. Where the mechanism is distributed
(watches, leases, scheduling), it is a small Python model with tests.

The output shown in this book was printed by the scripts shown above it. It is
saved to a file and included, not typed. Process ids, addresses and timings
will differ on your machine.

One thing to keep straight from the start: a Pod is not a Linux process. It is
a unit of scheduling and lifecycle, usually implemented by several processes
that share some namespaces, each container with its own filesystem and resource
limits.

## The layers

| Layer | What to know | Where Kubernetes shows it |
|---|---|---|
| [Processes](signals.md) | fork, exec, signals, exit codes | containers, restart policy |
| [Isolation](namespaces.md) | namespaces, capabilities, seccomp | Pods, SecurityContext |
| [Resources](memory.md) | cgroups, CPU scheduling, memory accounting | requests, limits, OOMKilled, eviction |
| [Filesystems](overlayfs.md) | mounts, OverlayFS, inodes, quotas | images, volumes, ConfigMaps |
| [Networking](pod_network.md) | veth, routing, NAT, conntrack, DNS, TCP | CNI, Services, NetworkPolicy, CoreDNS |
| [eBPF](ebpf.md) | tc, cgroup hooks, tracepoints, maps | CNI plugins, kube-proxy replacements, service meshes |
| [Control](reconciliation.md) | feedback loops, versions, watches, leases | controllers, API server, etcd |
| [Placement](scheduling.md) | resource accounting, constraints | the scheduler |
| [Failure](retries.md) | timeouts, retries, queues | probes, cascades |

Not covered: metrics and tracing systems (Prometheus, OpenTelemetry), and the
internals of particular CNI plugins, service meshes and CSI drivers. The eBPF
chapters show the mechanisms those are built on, with programs small enough to
read.

If you came with a broken system, start at the [symptom index](symptoms.md).
