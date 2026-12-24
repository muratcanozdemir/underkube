# Eviction

**Symptom:** Pods in state `Failed` with reason `Evicted`, and a node condition
`MemoryPressure` or `DiskPressure`.

## Mechanism

Eviction is not the kernel. The kubelet watches the node's free memory, disk
space, inodes and process ids, and when one falls below a threshold it ends
whole Pods, to act before the kernel has to. The hard defaults on Linux include
`memory.available < 100Mi`, `nodefs.available < 10%` and
`nodefs.inodesFree < 5%`; see
[node-pressure eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/).

For memory, Pods are ranked by whether their use exceeds their request, then by
priority, then by how far over they are:

```python
{{#include ../src/eviction.py}}
```

```python
from eviction import Running, ranking

pods = [Running("big-but-honest", 4000, request=4000),
        Running("small-and-greedy", 200, request=50)]
assert ranking(pods)[0].name == "small-and-greedy"
```

The biggest Pod is not the first to go. The one that lied about its needs is.

## In Kubernetes

A real node, and two Pods that do nothing but hold memory. The big one asked
for about what it uses. The small one asked for 16 MiB and holds 300.

```sh
{{#include ../k8s/eviction.sh}}
```

```text
{{#include ../k8s/out/eviction.txt}}
```

The smaller Pod went. It was not the larger of the two, but it was the one
using more than it asked for, and the message says so: what it was using,
against its request. Ending it was enough, so the other Pod was not touched.
The node condition is what tells a shortage of the node apart from a container
over its own limit, which is [`OOMKilled`](memory.md) and leaves the condition
alone.

## Try it

Which Pod goes first? Change what each asked for and what it uses.

```python,demo
from eviction import Running, ranking

big_usage = 4000       # 0..8000
big_request = 4000     # 0..8000
small_usage = 200      # 0..8000
small_request = 50     # 0..8000
small_priority = 0     # 0..10

pods = [Running("big", big_usage, big_request),
        Running("small", small_usage, small_request, small_priority),
        Running("besteffort", 100)]
for place, pod in enumerate(ranking(pods), 1):
    print(place, pod.name, f"uses {pod.usage}, asked {pod.request}, priority {pod.priority}")
```

## Disk

For disk, the kubelet first deletes unused images and dead containers, then
evicts Pods. A Pod that exceeds its own `ephemeral-storage` limit, or an
`emptyDir`'s `sizeLimit`, is evicted whatever the node's state: this is the
kubelet measuring and reacting, not the filesystem refusing a write, so a fast
writer can overshoot.

## Diagnosing

- `kubectl describe pod` gives the message with the resource that ran out.
- `kubectl describe node` shows conditions and their last transition.
- Evicted Pods remain as records. Their controller has already made new ones,
  perhaps [onto the same node](scheduling.md).
- A full disk may be [inodes, or a deleted file](disk_full.md).

## Change one thing

In the demo, set `small_priority = 10`. The small Pod moves behind the
`besteffort` one, but still goes before the big one: priority orders the Pods
that are over their requests among themselves, and does not excuse one for being
over.
