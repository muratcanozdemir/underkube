# Leases and leader election

**Symptom:** two replicas both acted as leader. Or for some seconds nobody did.

## Mechanism

Controllers run several replicas and let one work. They agree through a
**Lease** object: the holder renews it, and another takes it over when it has
not changed for its duration. Version-checked writes make sure that two cannot
take it at once.

That does not ensure that only one *believes* it leads. A process can pause (a
long garbage collection, a throttled CPU, a suspended machine) and resume
believing what it believed before. Clocks that run at different rates do the
same. So whatever the leader writes to should refuse a stale one, by a
**fencing token** that rises with each change of holder.

```python
{{#include ../src/lease.py}}
```

```python
from lease import Candidate, Resource
from watch import Conflict, Store

store, resource = Store(), Resource()
a, b = Candidate("a", store), Candidate("b", store)
assert a.tick(0) and not b.tick(1)
assert b.tick(16)                      # a was paused and did not renew
resource.write(b.token, "from b")
try:
    resource.write(a.token, "from a")  # a wakes up and carries on
    raise AssertionError("a stale leader wrote")
except Conflict:
    pass
```

## Try it

Pause the leader for longer than the lease and see the fencing token work.

```python,demo
from lease import Candidate, Resource
from watch import Conflict, Store

pause = 20       # 0..40
store, resource = Store(), Resource()
a, b = Candidate("a", store), Candidate("b", store)
a.tick(0)
for now in range(1, pause + 1):     # a is paused; b keeps trying
    if b.tick(now):
        print(f"b takes the lease at {now}s with token {b.token}")
        resource.write(b.token, "from b")
        break
else:
    print("b never got the lease")
try:
    resource.write(a.token, "from a")
    print("a's write is accepted")
except Conflict as error:
    print("a's write is refused:", error)
```

The control plane's own leases are shown with the
[API server experiment](watches.md#in-kubernetes). A node's heartbeat is a
Lease too: when it stops being renewed the node becomes `NotReady`, and after a
tolerance period its Pods are evicted. The control plane cannot tell a dead
node from an unreachable one, whose containers may still be running.

## Diagnosing

```sh
kubectl -n $NS get lease $NAME -o jsonpath='{.spec.holderIdentity} {.spec.renewTime} {.spec.leaseTransitions}{"\n"}'
kubectl -n kube-node-lease get lease $NODE -o jsonpath='{.spec.renewTime}{"\n"}'
date -u
```

The first line says who leads, when it last renewed, and how often the lead has
changed hands. A `renewTime` older than the lease's duration means nobody is
leading. A count that keeps rising means holders keep losing it: look for
[throttling](cpu.md), long pauses or a slow API server. For a `NotReady` node,
compare its Lease with the clock, then ask on the node whether the kubelet
runs.

## Change one thing

In the demo, set `pause = 15`, and then 16. At 15, `b` never gets the lease and
`a`'s write is accepted; at 16, `b` takes over and `a` is refused. `b` counts
the 15 seconds from when it first saw the lease, at second 1, not from when `a`
wrote it.
