# Process ids

**Symptom:** `fork: Resource temporarily unavailable`, or a node reporting
`PIDPressure`.

## Mechanism

Process and thread ids are a finite resource. `pids.max` limits a cgroup, and
the kernel has a limit for the whole machine (`kernel.pid_max`). Threads count.
A *zombie*, a child that has exited but not been waited for, holds its id until
its parent collects it.

## Without Kubernetes

```sh
{{#include ../lab/pids.sh}}
```

```text
{{#include ../lab/out/pids.txt}}
```

<div class="vm-lab" data-lab="pids"></div>

The error is the one that a short machine would give. `max` in `pids.events` is
what shows that this cgroup's own limit refused the fork: the parent and its
children had filled it.

## In Kubernetes

The limit is the kubelet's `podPidsLimit`, set per node, not a field of the Pod.
Without it, one fork bomb can starve the node, which then reports
`PIDPressure`.

## Diagnosing

`pids.current`, `pids.max` and `pids.events` in the cgroup. `ps -eLf | wc -l`
counts threads on the node; `ps -eo stat | grep -c Z` counts zombies. A program
that runs as PID 1 and starts helpers must also reap them.

Note that `EAGAIN` from `fork` reads like a transient error. It will not pass
until something exits.

## Change one thing

Raise `pids.max` to 40. The failure moves to fork number 40, one short of the
limit as before, because the parent counts too. A higher limit delays a leak and
does not stop it.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
