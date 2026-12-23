# Requests, limits and QoS

**Symptom:** two Pods with "the same memory" behave differently when the node
is short.

## Mechanism

Requests and limits go to different places.

| Field | Read by | Becomes |
|---|---|---|
| CPU request | scheduler, kernel | [placement](scheduling.md), `cpu.weight` |
| CPU limit | kernel | `cpu.max` |
| memory request | scheduler, kubelet | placement, `oom_score_adj`, [eviction](eviction.md) order |
| memory limit | kernel | `memory.max` |

Since 1.35 they can be [changed while the Pod runs](resize.md).

From these, each Pod gets a QoS class: `Guaranteed` when every container has
CPU and memory limits equal to its requests, `BestEffort` when none has either,
`Burstable` otherwise. It is derived, not declared.

## In Kubernetes

```sh
{{#include ../k8s/cgroups.sh}}
```

```text
{{#include ../k8s/out/cgroups.txt}}
```

The Burstable and Guaranteed Pods request the same 250m and get the same
`cpu.weight`, 35. Older runtimes wrote 10 for that request.

`memory.swap.max` is 0 in all three: none of them may [swap](memory.md#swap).

`oom_score_adj` tips the kernel's choice in a node-wide shortage:
`BestEffort` processes go first, `Guaranteed` ones almost never.

## Cautions

- A request is not a reservation. Nothing is set aside; the scheduler only
  declines to promise it twice.
- A CPU limit is not a dedicated CPU. (The kubelet's static CPU manager can pin
  `Guaranteed` Pods with whole CPUs; that is a separate setting.)
- `cpu.weight` is computed from the request by the runtime, and the formula has
  changed between runtime versions. Read the file rather than computing it.

## Diagnosing

Read what was derived, not what was written:

```sh
cd /sys/fs/cgroup/$GROUP && grep . cpu.weight cpu.max memory.max
cat /proc/$PID/oom_score_adj
kubectl get pod $POD -o jsonpath='{.status.qosClass}'
```

`max` in `memory.max` or `cpu.max` means no limit reached the kernel. Of two
processes of similar size, the one with the higher `oom_score_adj` is killed
first when the whole node is short. A class you did not expect usually means one
container, often a sidecar, lacks a request or a limit.

## Change one thing

Take the memory limit away from the `guaranteed` Pod, keeping its request and
its CPU limit. It becomes `Burstable`: `memory.max` reads `max`, and
`oom_score_adj` rises from -997 to near the top of the range. One missing line
changes which process the kernel prefers to kill.
