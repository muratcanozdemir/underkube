# Resizing a running container

**Symptom:** a container's limits are not the ones it started with, though it
never restarted. Or a resize was accepted and nothing changed.

## Mechanism

A limit is a number in a cgroup file, and the file can be written while the
processes in the group run. Since Kubernetes 1.35, the CPU and memory requests
and limits of a running Pod can be changed, through the Pod's `resize`
subresource. The kubelet rewrites the files. By default nothing restarts.

A resize therefore passes two judges, and each can say no: the API server and
the kubelet. The `spec` holds what was asked for. The container's
`status...resources` holds what has been applied.

## Without Kubernetes

```sh
{{#include ../lab/resize.sh}}
```

```text
{{#include ../lab/out/resize.txt}}
```

<div class="vm-lab" data-lab="resize"></div>

The process is the same one throughout, and it got more CPU without being told.
Lowering `memory.max` is not refused: the kernel tries to take memory back, and
when it cannot, it kills.

## In Kubernetes

```sh
{{#include ../k8s/resize.sh}}
```

```text
{{#include ../k8s/out/resize.txt}}
```

The kubelet will not do what the script above did. It compares the new memory
limit with the current usage, and leaves the old limit in place while usage is
higher. This is a check before the write, not a guarantee: a process that grows
between the two can still be killed.

| What happened | Where it says so |
|---|---|
| Changes the QoS class, or asks for more than the node's allocatable | the API server refuses the request |
| Fits the node, but not what is unpromised | `PodResizePending`, `Deferred`: tried again later |
| Cannot be done on this node or Pod | `PodResizePending`, `Infeasible` |
| Being applied, or failing to be | `PodResizeInProgress`, with the error if there is one |

[QoS class](qos.md) is fixed when the Pod is created. A container that is allowed
to [swap](memory.md#swap) cannot have its memory request changed without a
restart.

## Diagnosing

- Compare `.spec.containers[*].resources` with
  `.status.containerStatuses[*].resources`. A difference is a resize that has
  not happened.
- Read the Pod's conditions and its `ResizeError` events.
- Do not take a Deployment's template as the truth about a running Pod: a
  resize changes the Pod, not what it was made from.
- A program that sized its threads or heap when it started does not notice that
  [CPU](cpu.md) or memory changed. More limit need not mean more use.

## Change one thing

Add `resizePolicy: [{resourceName: memory, restartPolicy: RestartContainer}]`
to the container. The memory limit of 16 MiB is now applied, by restarting the
container. The program needs 40 MiB, so it is OOM-killed as it starts, again and
again.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
