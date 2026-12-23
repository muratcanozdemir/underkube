# Reconciliation

**Symptom:** you delete a Pod and it comes back. You change something a
controller owns and it is changed back.

## Mechanism

Linux does what it is told, once. Kubernetes keeps a **desired state** and runs
loops that compare it with what is observed and act on the difference.
`replicas: 3` does not mean "start three"; it means "keep three".

The loops are *level-triggered*: an event only says that something may have
changed, and the loop then looks at the whole state. A lost or duplicated event
does no harm. Code that acts on the events themselves drifts:

```python
{{#include ../src/reconcile.py}}
```

```python
from reconcile import World, on_events, reconcile

for control, expected in ((on_events, 2), (lambda w: reconcile(w, 3), 3)):
    world = World()
    reconcile(world, 3)
    world.crash(delivered=False)   # the news is lost
    control(world)
    assert len(world.running) == expected
```

## Try it

Lose some events and compare the two controllers.

```python,demo
from reconcile import World, on_events, reconcile

crashes = 3     # 0..10
lost = 1        # 0..10

for name, control in (("acts on events", on_events), ("compares state", lambda w: reconcile(w, 5))):
    world = World()
    reconcile(world, 5)
    for i in range(crashes):
        world.crash(delivered=i >= lost)
    control(world)
    print(f"{name}: {len(world.running)} of 5 running")
```

## The controllers you meet

| Object | The loop keeps |
|---|---|
| ReplicaSet | a number of Pods |
| Deployment | ReplicaSets, moving from the old to the new ([rollouts](rollouts.md)) |
| StatefulSet | Pods with stable names and their own claims, made in order |
| DaemonSet | one Pod on each eligible node |
| Job | Pods until enough have succeeded |
| CronJob | Jobs, by a schedule |

## The chain of loops

A Deployment controller makes a ReplicaSet; the ReplicaSet controller makes
Pods; the scheduler gives each a node; that node's kubelet makes containers.
None calls the next. Each watches the [API server](watches.md) and writes back.
When something does not happen, find the last object that did appear, and read
the events and logs of the loop that should have acted next.

Convergence is not promised. A loop may fail for ever (a quota, a webhook), or
two loops may want different things and undo each other, which shows as an
object whose `resourceVersion` climbs without end.

An **operator** is this, for a resource of your own. Write it so that running
it twice, or after missing everything, gives the same result.

## Diagnosing

Walk the chain from the object you changed to the last one that appeared:

```sh
kubectl get deploy,rs,pod                        # where does the chain stop?
kubectl get deploy $NAME -o jsonpath='{.metadata.generation} {.status.observedGeneration}{"\n"}'
kubectl get events --sort-by=.lastTimestamp      # what the next loop says
kubectl get deploy $NAME --watch -o jsonpath='{.metadata.resourceVersion}{"\n"}'
```

An `observedGeneration` behind `generation` means the controller has not yet
acted on your change: is it running, and does it hold its
[Lease](leases.md)? A `resourceVersion` that climbs while you change nothing
means something keeps writing; `metadata.managedFields`
(`--show-managed-fields`) names the writers.

## Change one thing

In the demo, set `lost = 0`. Both controllers now keep five running, and nothing
tells them apart. The difference shows only when an event goes missing, which is
why a controller that acts on events can pass its tests and drift later.
