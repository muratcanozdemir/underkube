# Retries and cascading failure

**Symptom:** the original fault is fixed and the system stays down.

## Failure crosses layers

A lost DNS packet becomes a slow request, which holds a connection from a pool,
which empties the pool, which fails a readiness probe, which removes a replica,
which loads the others. Each step is reasonable alone.

## Retries multiply

Three layers that each try three times make 27 attempts at the bottom:

```python
from retries import attempts_at_bottom

assert attempts_at_bottom(3, 3) == 27
```

## Abandoned work

A client that gives up does not remove its request from the server's queue. The
server then spends its capacity on answers nobody is waiting for.

```python
{{#include ../src/retries.py}}
```

```python
from retries import queue

# 8 arrivals a second, capacity 10, and a ten-second outage.
outage = range(10, 20)
without = queue(8, 10, timeout=3, retries=0, seconds=200, outage=outage)
with_retries = queue(8, 10, timeout=3, retries=2, seconds=200, outage=outage)

assert sum(without[-50:]) == 400      # drained the backlog and recovered
assert sum(with_retries[-50:]) == 0   # never answers usefully again
```

The same load, the same outage. With retries the offered work stays above
capacity, so the queue never drains. This is a *metastable failure*: the
trigger is gone, and the system holds itself down.

## Try it

Move the sliders. Find the load at which the service recovers despite retries.

```python,demo
from retries import queue

arrivals = 8          # 1..12
retries_each = 2      # 0..5
outage_seconds = 10   # 0..40
capacity, timeout = 10, 3

useful = queue(arrivals, capacity, timeout, retries_each, seconds=120,
               outage=range(10, 10 + outage_seconds))
print("useful answers per second")
for second in range(0, 120, 4):
    print(f"{second:4}s {'#' * useful[second]}")
print("recovered" if useful[-1] >= arrivals else "still down")
```

## What helps

- Deadlines passed down, so that abandoned work is dropped.
- Retry at one layer, with exponential backoff and jitter, within a budget
  (say, retries at most 10% of requests).
- Bounded queues that refuse early.
- Circuit breakers, which stop calling what keeps failing.
- Probes that do not turn overload into restarts.

## Diagnosing

1. Count requests at the front door and at each dependency over the same
   minute. A ratio well above the number of calls one request should make is
   retries.
2. At a server, is work queueing? `ss -ltn`: `Recv-Q` on the listening socket is
   the connections not yet accepted.
3. At a client, `ss -Htn state established dport = :$PORT | wc -l` says how much
   of its connection pool is in use.
4. Does it recover when you stop the trigger? If not, look at the offered load,
   not at what started it.

TCP's retransmissions (`TcpRetransSegs`) are not these retries: the kernel sends
those, inside one request.

## Change one thing

In the demo, lower `arrivals` to 3 and leave two retries. Even tripled, the
load is 9 a second, under the capacity of 10, so the queue drains and the service
recovers. Retries are dangerous in proportion to how little room is left.
