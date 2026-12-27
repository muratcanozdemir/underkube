# Memory and OOMKilled

**Symptom:** `OOMKilled`, on a node with gigabytes free.

## Mechanism

A memory limit is `memory.max` on a cgroup. When the group's charge reaches it,
the kernel first tries to take memory back: it drops clean page cache, writes
out dirty pages, and swaps if it may. If that is not enough, the OOM killer
picks a process **in that group** and sends `SIGKILL`. The rest of the node is
not involved.

Three things are often mistaken:

- The limit is not on virtual memory. Mapping costs nothing; touching pages
  does.
- File cache counts towards the charge, but is given back. A container "using"
  its whole limit may be healthy. Pages not yet written to disk have to be
  written first, and on some kernels a fast enough writer is killed before they
  are.
- Files in `tmpfs` (an `emptyDir` with `medium: Memory`, `/dev/shm`) are memory
  that cannot be given back, and they outlive the process that wrote them.

## Without Kubernetes

```sh
{{#include ../lab/memory.sh}}
```

```text
{{#include ../lab/out/memory.txt}}
```

<div class="vm-lab" data-lab="memory"></div>

Exit status 137 says only `SIGKILL`; `oom_kill` in `memory.events` is what says
why. `max` counts the times the limit was reached, most of which the group
survived. Mapping 1 GiB cost next to nothing. The writer of 200 MiB ended with
its group near the limit and unharmed, because the charge was `file` and not
`anon`, while the `tmpfs` file was still charged after the process that wrote it
had been killed.

## In Kubernetes

The kubelet writes the limit into `memory.max`. The `OOMKilled` reason is the
runtime reporting that the kernel's counter moved. It does not always notice:
the same kill is now and then reported as `Error`, with 137. So `OOMKilled` is
evidence of an OOM kill, and its absence does not rule one out.

```sh
{{#include ../k8s/oom.sh}}
```

```text
{{#include ../k8s/out/oom.txt}}
```

On cgroup v2 the kubelet also sets `memory.oom.group`, so that the kernel kills
every process in the container together, not one worker among several (a
[kubelet setting](https://kubernetes.io/docs/reference/config-api/kubelet-config.v1beta1/),
`singleProcessOOMKill`, turns this off). The [next page](qos.md) shows the
files.

## Swap

Kubernetes supports swap since 1.34, and by default gives containers none, even
on a node that has it: `memory.swap.max` is 0, as the [next page](qos.md)
shows. With the kubelet's `swapBehavior: LimitedSwap` (and `failSwapOn: false`)
a container of a `Burstable` Pod may swap, in proportion to its memory request:

```sh
{{#include ../k8s/swap.sh}}
```

```text
{{#include ../k8s/out/swap.txt}}
```

The two containers that touched 304 MiB had the same limit. The one that may
swap slows down and lives; the one whose request equals its limit is killed.
Where swap is allowed, reaching `memory.max` is not the end: look for the delay
in `memory.pressure` and the amount in `memory.swap.current`. It also costs
something: such a container's memory request
[cannot be resized](resize.md) in place.

## Diagnosing

- `memory.events`: `oom_kill` counts kills, `max` counts the times the limit
  was hit and survived.
- `memory.stat`: `anon` is what cannot be dropped; `file` mostly can;
  `shmem` is tmpfs.
- A kill with no limit reached is a **node** OOM: the kernel log says
  `global_oom`, and the victim is chosen by size and `oom_score_adj`, which
  follows the Pod's [QoS class](qos.md). That is different again from
  [eviction](eviction.md), where the kubelet acts first and nobody is
  OOM-killed.

## Change one thing

Give the first group 150 MiB instead of 64. Before you run it: how far does the
program get, and do the other three parts come out any differently?

<div class="vm-lab" data-lab="memory.change"></div>

<details>
<summary>What it prints</summary>

```text
{{#include ../lab/out/memory.change.txt}}
```

</details>

The program holds more and is killed all the same: a higher limit makes a leak
take longer to die. The other groups have limits of their own, so nothing else
changes.

In a cluster, set a memory *request* without a limit, and there is no
`memory.max` at all: the Pod can take what the node has.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
