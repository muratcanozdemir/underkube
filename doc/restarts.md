# Restarts and CrashLoopBackOff

**Symptom:** `CrashLoopBackOff`, and a restart count that climbs ever more
slowly.

## Mechanism

`CrashLoopBackOff` is not a failure of its own. It says that the kubelet is
waiting before starting a container that keeps ending. The wait doubles from
10 seconds to a cap of 5 minutes, and is forgotten once a container has run
for 10 minutes. Linux has no part in the waiting; `systemd` does the same with
`Restart=` and its delay settings.

```python
from restart import start_times

# A program that fails at once: starts come further and further apart.
assert start_times(0, 8) == [0, 0, 10, 30, 70, 150, 310, 610]
```

The consequence: after you fix the cause (a missing Secret, a database that was
down), the Pod may sit for up to five more minutes. Deleting it resets the
delay.

## Try it

How long after a fix will the next start be?

```python,demo
from restart import start_times

run_seconds = 1     # 0..700
fixed_at = 400      # 0..1200

starts = start_times(run_seconds, 20)
print("starts at", starts[:10], "...")
later = [t for t in starts if t >= fixed_at]
if later:
    print(f"fixed at {fixed_at}s; next start at {later[0]}s, {later[0] - fixed_at}s later")
```

## In Kubernetes

```sh
{{#include ../k8s/crashloop.sh}}
```

```text
{{#include ../k8s/out/crashloop.txt}}
```

`CrashLoopBackOff` is only the reason for *waiting*; the back-off message says
how long. The failure is in `last exit` and in the log, where the program says
that it cannot open its configuration. An image or a command that could not be
run at all would have left no such line.

## Diagnosing

The current container has not failed; the previous one has. Read
`kubectl logs --previous` and `lastState`. Three different things restart a
container:

| `lastState` | Cause |
|---|---|
| `Error`, any code | the process ended on its own, or was killed |
| `OOMKilled` | the [memory limit](memory.md) |
| 137 or 143 with a `Killing` event naming a probe | a [liveness or startup probe](rollouts.md) |

An exit code of 127 means the command was not found, and 126 that it could not
be executed; both come before your program runs at all.

## A program built for another machine

The file is there and is executable, and the kernel still cannot start it. The
usual way to get one is to build an image on an ARM laptop and run it on x86
nodes.

### Without Kubernetes

```sh
{{#include ../lab/exec_format.sh}}
```

```text
{{#include ../lab/out/exec_format.txt}}
```

<div class="vm-lab" data-lab="exec_format"></div>

The two files differ in the two bytes that name the machine, and only the one
that does not match is refused. `ENOEXEC` comes from `execve` itself, so none of
the program has run. It is not a missing file or a permission: those are other
errors. A machine with an emulator registered in `/proc/sys/fs/binfmt_misc` may
run the foreign file after all.

### In Kubernetes

```sh
{{#include ../k8s/exec_format.sh}}
```

```text
{{#include ../k8s/out/exec_format.txt}}
```

The line in the log is the runtime's, not the program's, and it is what tells
this apart from a program that started and failed. The exit status is not the
shell's 126, so go by the message. Compare the node's architecture with the
platforms the image was built for, and build for the node's.

## ImagePullBackOff

The same waiting, for an image that cannot be fetched. No process of yours has
run, so there are no logs: the event's message is the evidence.

```sh
{{#include ../k8s/imagepull.sh}}
```

```text
{{#include ../k8s/out/imagepull.txt}}
```

Behind it are ordinary causes, and the message tells them apart: a name that
does not resolve, a timeout, a `401` from the registry (credentials), a `404`
(wrong name or tag), or a rate limit.

## Change one thing

In the demo, set `run_seconds = 600`. The container has now run long enough each
time for the delay to be forgotten, so it starts again as soon as it exits: a
fix at 400 s is picked up at 600 s, with no waiting added.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
