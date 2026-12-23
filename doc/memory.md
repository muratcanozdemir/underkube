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

## In Kubernetes

The kubelet writes the limit into `memory.max`. The `OOMKilled` reason is the
runtime reporting that the kernel's counter moved.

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

Raise the limit, and a leak takes longer to die. Set a memory *request* without
a limit, and there is no `memory.max` at all: the Pod can take what the node
has.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
