# Probes and rolling updates

**Symptom:** a rollout stops half way. Or Pods are restarted just when the
service is busiest.

## Mechanism

The kubelet runs three kinds of probe: an HTTP request, a TCP connect, a
gRPC health check or a command.

| Probe | On failure | Ask it |
|---|---|---|
| readiness | the Pod is taken out of [Services](services.md) | can it take traffic now? |
| liveness | the container is restarted | is it broken in a way only a restart cures? |
| startup | holds off the other two; restart if it never passes | has it finished starting? |

A liveness probe that checks a database restarts every replica when the
database is slow. One with a short timeout restarts Pods that are only
[throttled](cpu.md) or busy, moving their load to the others.

A Deployment replaces Pods by scaling a new ReplicaSet up and the old one down,
never exceeding `maxSurge` above the wanted count nor `maxUnavailable` below it,
counted by readiness:

```python
from autoscale import rollout, rollout_bounds

assert rollout_bounds(4) == (5, 3)
assert rollout(4)[-1] == (0, 4, 4)                     # (old, new, new ready)
assert rollout(4, healthy=False)[-1] == (3, 2, 0)      # stuck, and still serving
```

## In Kubernetes

```sh
{{#include ../k8s/rollout.sh}}
```

```text
{{#include ../k8s/out/rollout.txt}}
```

The update stops with the old Pods still serving: a readiness probe is what
protects you here. Without one, a Pod is ready as soon as its process starts,
and the broken version replaces everything.

A rollout that misses its progress deadline is only *reported* as failed.
Nothing rolls it back; `kubectl rollout undo` does.

## Diagnosing

```sh
kubectl rollout status deploy/$NAME --timeout=5s
kubectl get rs --sort-by=.metadata.creationTimestamp      # old and new: how many are ready?
kubectl get events --field-selector reason=Unhealthy      # which probe, and what it got
kubectl get deploy $NAME -o jsonpath='{range .status.conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

A new ReplicaSet that stays at no ready Pods is the new version's fault: read
those Pods' logs and probe messages. `ProgressDeadlineExceeded` reports that the
rollout has stopped, not why. For restarts under load, look for a `Killing`
event naming the liveness probe, then at [throttling](cpu.md).

## Change one thing

Set `maxUnavailable` to 0. With a broken version, one new Pod is made and never
becomes ready, and all four old ones stay:

```python
from autoscale import rollout

assert rollout(4, max_unavailable=0, healthy=False)[-1] == (4, 1, 0)
```

A healthy update then has to start each new Pod before it may stop an old one,
so it needs room for the extra Pod.
