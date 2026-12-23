# Scheduling

**Symptom:** a Pod stays `Pending` with `Insufficient cpu`, on a cluster that is
nearly idle.

## Mechanism

The scheduler **filters** the nodes that can take a Pod (requests fit in what
is allocatable and unpromised, taints tolerated, selectors and affinity met),
**scores** those that pass, and binds the Pod to the best. It works from
declared requests. It does not look at what anything is using.

*Allocatable* is a node's capacity less what is reserved for the system and the
eviction threshold.

```python
{{#include ../src/scheduler.py}}
```

```python
from scheduler import Node, Pod, schedule

node = Node("n1", cpu=7000, memory=8000)     # 8 CPUs, 1 reserved
schedule(Pod("a", cpu=4000), [node])
schedule(Pod("b", cpu=3000), [node])
# Full, even if a and b are both asleep.
assert schedule(Pod("c", cpu=1), [node]) == (None, {"n1": ["Insufficient cpu"]})
# A higher priority pod takes a place by preemption.
assert schedule(Pod("d", cpu=2000, priority=1), [node])[0] == "n1"
```

This model leaves out most of the real scheduler: affinity between Pods,
topology spread, volumes, disruption budgets.

## Try it

Fill a node, then give the last Pod a priority and watch preemption.

```python,demo
from scheduler import Node, Pod, schedule

first = 4000       # 0..7000
second = 3000      # 0..7000
third = 2000       # 0..7000
priority = 0       # 0..10

nodes = [Node("n1", cpu=7000, memory=8000)]
for pod in (Pod("a", cpu=first), Pod("b", cpu=second), Pod("c", cpu=third, priority=priority)):
    where, extra = schedule(pod, nodes)
    if where:
        print(f"{pod.name} ({pod.cpu}m) -> {where}", *(f"  evicting {v.name}" for v in extra))
    else:
        print(f"{pod.name} ({pod.cpu}m) Pending:", extra)
```

## In Kubernetes

```sh
{{#include ../k8s/pending.sh}}
```

```text
{{#include ../k8s/out/pending.txt}}
```

The message counts the one node and its reason, and says that preemption would
not help: removing every other Pod would still leave too little for this
request. The table below it is what the scheduler adds up, requests and limits
as declared. Nowhere does it show what is in use.

### Claims on devices

CPU and memory are amounts. A device such as a GPU is a particular thing, with
properties. Since 1.34, **Dynamic Resource Allocation** handles these: a driver
publishes a node's devices in `ResourceSlice` objects, a `ResourceClaim` says
which kind is wanted, and the scheduler picks the devices along with the node.

```sh
{{#include ../k8s/claim.sh}}
```

```text
{{#include ../k8s/out/claim.txt}}
```

`cannot allocate all claims` is not a shortage of CPU or memory. Look at the
claim, at the `DeviceClass` selectors, and at whether any `ResourceSlice` has a
device that matches. This cluster has no driver, so there are none. With one,
its program on the node has to prepare the device before the container can use
it, which in the kernel is a device node, the permission to open it, and
whatever the driver mounts or sets beside it.

## Diagnosing

The `FailedScheduling` message counts the nodes rejected for each reason. Read
all the reasons: one Pod may be refused by different nodes for different ones.

A placement is decided once. A node that later becomes crowded or empty does not
move running Pods; they move only when something evicts or replaces them.

Requests far above real use waste machines; requests far below it put the Pods
first in line for [eviction](eviction.md).

## Change one thing

In the demo, set `priority = 1`. The third Pod is now bound, and `a` is evicted
to make room. `b` stays: removing `a` alone is enough. The scheduler made that
choice from requests, without knowing which of the two was doing anything.
