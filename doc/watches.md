# The API server, watches and informers

**Symptom:** `the object has been modified`. A controller seems to ignore a
change.

## Mechanism

Everything is stored in etcd, a replicated key-value store that needs a
majority of its members to accept a write. Only the API server talks to it.

Every object has a `resourceVersion`. An update that names an old version is
refused with a conflict: **optimistic concurrency**. Read again, redo the
change, write again.

A **watch** is a long-lived request that streams changes after a version. Old
versions are compacted away; a watcher that falls too far behind is told
`410 Gone` and must list everything again. An **informer** is the client's
cache, kept by list and then watch. Controllers read that cache, so they act on
a slightly old picture, and their writes are checked by version.

```python
{{#include ../src/watch.py}}
```

```python
from watch import Conflict, Informer, Store

store = Store()
first = store.put("config", "a")
informer = Informer(store)
store.put("config", "b", expect=first)
try:
    store.put("config", "c", expect=first)
    raise AssertionError("a stale write was accepted")
except Conflict:
    pass
assert informer.cache["config"][1] == "a"    # stale, until it hears
informer.sync()
assert informer.cache["config"][1] == "b"
```

## Try it

An informer that falls behind a compaction has to list again.

```python,demo
from watch import Informer, Store

writes = 3        # 0..10
compact = 0       # 0..1

store = Store()
store.put("config", 0)
informer = Informer(store)
for value in range(1, writes + 1):
    store.put("config", value)
if compact:
    store.compact()
print("before sync, the cache says", informer.cache["config"][1])
print("changed:", informer.sync())
print("after sync: ", informer.cache["config"][1])
print("full lists made:", informer.lists)
```

## In Kubernetes

```sh
{{#include ../k8s/api.sh}}
```

```text
{{#include ../k8s/out/api.txt}}
```

The `Conflict` is the version check: the copy written back was read before the
change. `410` with reason `Expired` answers a watch from a version that is no
longer kept, and the client must list again. The last table shows who holds
each lease, and how often it has changed hands.

## Diagnosing

A controller that "does nothing" may have a stale cache, a broken watch, a
work queue that is far behind, or no leader. Controllers export their queue
depth and reconcile errors as metrics; the API server's audit log says who
wrote what.

Slow etcd (usually slow `fsync` on its disk) makes every write slow, and with
it everything above. Too many requests are throttled with `429`, by the API
server's priority and fairness, or delayed by the client's own rate limiter.

## Change one thing

In the demo, set `compact = 1`. The informer ends with the same cache, but has
made two full lists instead of one: the changes it missed are gone, so it reads
everything again. With many large objects and many clients, that is a load spike
on the API server.
