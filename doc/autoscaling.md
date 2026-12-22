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
