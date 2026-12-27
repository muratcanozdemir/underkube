# CPU limits and throttling

**Symptom:** latency is bad, especially at the tail, while CPU graphs show the
application well under its limit.

## Mechanism

A CPU limit is a quota per period, by default per 100 ms. A limit of `200m` is
20 ms of CPU time in each period, **shared by all threads**. When it is used up,
every thread in the cgroup stops until the next period, however idle the
machine is. A graph averaged over a minute shows low usage and hides this.

A CPU request is a *weight*. It matters only when CPUs are contended, and then
it divides them in proportion.

## Without Kubernetes

```sh
{{#include ../lab/cpu.sh}}
```

```text
{{#include ../lab/out/cpu.txt}}
```

<div class="vm-lab" data-lab="cpu"></div>

Under the quota nearly every period was a throttled one (`nr_throttled` against
`nr_periods`), and the program was stopped for most of a period at a time,
although nothing else wanted the CPU. The weights did something different: `b`
got about three times what `a` got, and only while both wanted it. `a` alone had
the whole CPU. So a pause on an idle machine points at a limit, not a request.

## The arithmetic

A request needing 50 ms of CPU under a 200m limit takes over 200 ms:

```python
{{#include ../src/throttle.py}}
```

```python
from throttle import latency

assert latency(50, quota_ms=100) == 50               # one CPU: unaffected
assert latency(50, quota_ms=20) == 210               # 200m
assert latency(50, quota_ms=20, threads=8) == 201.25  # more threads hardly help
```

## Try it

How long does one request take under a limit?

```python,demo
from throttle import latency

work_ms = 50      # 1..200
limit_m = 200     # 10..1000
threads = 1       # 1..16

took = latency(work_ms, quota_ms=limit_m / 10, threads=threads)
free = work_ms / threads
print(f"unthrottled: {free:6.1f} ms")
print(f"limit {limit_m}m:  {took:6.1f} ms  ({took / free:.1f} times as long)")
```

## In Kubernetes: a limit that restarts Pods

Throttling does not stay a latency problem. Here three replicas each answer one
request at a time, 40 ms of CPU apiece, and have liveness and readiness probes
with a timeout of one second. The load never changes. The limit is lowered in
the running containers, and later raised again.

```sh
{{#include ../k8s/cascade.sh}}
```

```text
{{#include ../k8s/out/cascade.txt}}
```

Read it as a chain, each link with its own evidence:

| Link | Evidence |
|---|---|
| the limit is too low | `cpu.stat`: stopped in periods, where before it was stopped in none |
| requests queue, and probes queue behind them | `Liveness probe failed`, `Readiness probe failed` |
| the kubelet restarts containers | `Container c failed liveness probe, will be restarted` |
| fewer replicas take the same load | ready replicas below 3, and most requests late |

The restarts are the loudest sign and the furthest from the cause. Nothing is
wrong with the program: raising the limit, and nothing else, ends it. A restart
also starts a new cgroup with `nr_throttled` at nought, so one reading taken
just after a restart can clear a limit that is to blame. Read twice.

In the [runbook](runbook.md) this is the walk from
[fewer ready replicas](runbook.md#fewer-ready-replicas) through
[restarts](runbook.md#containers-restart),
[probes](runbook.md#probes-fail) and
[slow requests](runbook.md#requests-are-slow) to
[the limit](runbook.md#cpu-limit-too-low).

## Diagnosing

`cpu.stat` in the container's cgroup: `nr_throttled / nr_periods` is the share
of periods in which it was stopped. Prometheus has it as
`container_cpu_cfs_throttled_periods_total`. Usage below the limit does not
rule throttling out.

A runtime that sizes its thread pool or garbage collector by the machine's CPU
count will run many threads into a small quota. Check `GOMAXPROCS`, JVM
container support, or the equivalent.

## Change one thing

Take away the quota and leave the weights. Before you run it: what happens to
`nr_throttled`, to the longest pause, and to the two that share a CPU?

<div class="vm-lab" data-lab="cpu.change"></div>

<details>
<summary>What it prints</summary>

```text
{{#include ../lab/out/cpu.change.txt}}
```

</details>

The heading still names the quota, but the line that set it is gone. No period
was throttled and the long pauses went with them, while `b` still got about
three times what `a` got. In a cluster this is keeping the request and removing
the limit. What you lose is predictability, since the application now runs
faster when the node is quiet.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
