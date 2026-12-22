# Pressure, not utilisation

**Symptom:** the node is "only 60% busy" and requests are slow. Or it is at 90%
and everything is fine.

## Mechanism

Utilisation says how busy a resource is. **Pressure Stall Information** (PSI)
says how long tasks *waited* for it, which is the thing that hurts. The kernel
keeps it for CPU, memory and I/O, for the machine (`/proc/pressure/`) and for
each cgroup (`cpu.pressure` and so on).

- `some`: the share of time at least one task was waiting.
- `full`: the share of time all of them were.
- `avg10`, `avg60`, `avg300`: recent averages; `total`: microseconds since the
  start.

## Without Kubernetes

One busy process on one CPU uses all of it and waits for nothing. Four use the
same CPU, no more, and wait:

```sh
{{#include ../lab/pressure.sh}}
```

```text
{{#include ../lab/out/pressure.txt}}
```

<div class="vm-lab" data-lab="pressure"></div>

Both cases show 100% utilisation. Only `total` and the averages tell them
apart. `avg10` had not yet risen to its final value after nine seconds; compare
the `total` of the two runs.

## Diagnosing

Memory pressure is the early warning that an OOM kill or a stall is coming:
the group is busy reclaiming. I/O pressure separates "the disk is slow" from
"we read a lot". Recent Kubernetes releases report PSI through the kubelet's
metrics, and the files are readable on any node.

## Change one thing

Remove `taskset -c 0`, on a machine with at least four idle CPUs. The same four
processes do four times the work, and `cpu.pressure` stays near zero: nobody
waits. The browser's machine has one CPU, so this needs a real one.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
