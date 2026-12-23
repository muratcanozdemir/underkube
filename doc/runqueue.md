# Waiting for a CPU

**Symptom:** a request takes much longer than the CPU it uses. `top` shows
nothing busy, or shows the time but not where it went.

## Mechanism

A thread that can run is not running until a CPU takes it. The time between is
**run-queue latency**: behind other threads, or set aside because its cgroup has
used up its [CPU quota](cpu.md). No counter of CPU *used* shows it.
[Pressure](pressure.md) says that someone in a cgroup waited, and for how much
of the time; it does not say which thread, or how long the longest wait was.

For that, listen to the scheduler. The kernel has **tracepoints**, fixed places
where an [eBPF](ebpf.md) program can be run: `sched_wakeup` when a thread
becomes runnable, `sched_switch` when a CPU changes thread. The time from one to
the other is the wait.

A tracepoint hands the program a record whose layout differs between kernels and
architectures. Tools built with CO-RE look the offsets up in the kernel's type
information (BTF). These programs read them from tracefs instead, so that they
also load on a kernel that has none:

```c
{{#include ../lab/bpf/tracepoint.h}}
```

## Without Kubernetes

```c
{{#include ../lab/bpf/runqlat.bpf.c}}
```

```sh
{{#include ../lab/bpf_runqlat.sh}}
```

```text
{{#include ../lab/out/bpf_runqlat.txt}}
```

<div class="vm-lab" data-lab="bpf_runqlat"></div>

The work is the same three times. With neighbours it takes about twice as long,
in many short waits: the three share one cgroup, so together they have the same
[weight](cpu.md) as the one. Under a limit it takes several times as long, in a few long
ones: each is the rest of a 100 ms period after the quota ran out. The shape
tells the two apart.

## In Kubernetes

The tracepoints are the node's, so a privileged Pod can measure any other from
outside, with nothing installed in it.

```sh
{{#include ../k8s/bpf_runqlat.sh}}
```

```text
{{#include ../k8s/out/bpf_runqlat.txt}}
```

The two views agree. The cgroup's counters say how often it was throttled, and
the node sees long waits about as often, with their length, which `cpu.stat`
does not give for each one. Nothing was installed in or changed about the
measured Pod.

## Diagnosing

1. `cpu.stat`: is the cgroup [throttled](cpu.md)?
2. `cpu.pressure`: is it waiting at all?
3. Then measure the waits: `runqlat` from the BCC or bpftrace tools does what
   the program above does, for every thread, with a histogram.

The program above knows threads by name, which is enough for an experiment. A
real tool filters by cgroup.

## Change one thing

Double both numbers of the limit, `40000 200000`: the same 200m in longer
periods. The work takes about as long, but the longest wait roughly doubles. A
request that is unlucky waits for the rest of a longer period.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
