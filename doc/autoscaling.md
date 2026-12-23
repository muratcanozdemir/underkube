# Autoscaling

**Symptom:** replica counts lag behind load, or swing.

## Mechanism

The HorizontalPodAutoscaler is a feedback loop: measure, compare with a target,
change the count, wait.

```python
{{#include ../src/autoscale.py:desired}}
```

```python
from autoscale import desired_replicas

assert desired_replicas(4, 90, 50) == 8
assert desired_replicas(4, 52, 50) == 4      # within the tolerance of 10%
```

## Try it

Try a load close to the target, then a wrong request.

```python,demo
from autoscale import desired_replicas

replicas = 4          # 1..20
used_millis = 180     # 0..1000
request_millis = 200  # 10..1000
target_percent = 50   # 10..100

value = 100 * used_millis / request_millis
print(f"utilisation {value:.0f}% of the request, target {target_percent}%")
print(f"replicas {replicas} -> {desired_replicas(replicas, value, target_percent)}")
```

CPU utilisation here is relative to the **request**, so a wrong request makes a
wrong autoscaler. A limit that [throttles](cpu.md) caps the usage that is
measured, hiding how much was wanted.

Every loop has delay: metrics are scraped, Pods must be scheduled, pull images
and become ready, and perhaps a node must be added first. A loop with delay and
a strong response oscillates, which is why scale-down is held back by a
stabilisation window.

Scaling on a queue's length or on [pressure](pressure.md) often follows the
need better than utilisation does. More replicas do not help a shared
bottleneck; a database with a connection limit gets worse.

## Diagnosing

```sh
kubectl describe hpa $NAME     # current against target, conditions and events
kubectl get deploy $NAME -o jsonpath='{.spec.template.spec.containers[*].resources}{"\n"}'
```

| You see | Meaning |
|---|---|
| `<unknown>` for the current value, `ScalingActive False` | no metric: nothing serves it, or a container has no request |
| `ScalingLimited True` | the answer is outside `minReplicas` and `maxReplicas` |
| on target, but slow | the request is too large, or the usage is capped: check [throttling](cpu.md) |
| more replicas, still pending | [scheduling](scheduling.md), not the autoscaler |

## Change one thing

In the demo, raise `request_millis` from 200 to 360 and leave the load alone.
Utilisation now reads 50%, the target, and the autoscaler stays at 4 replicas
where it had asked for 8. Nothing about the application changed, only the number
that its usage is divided by.
