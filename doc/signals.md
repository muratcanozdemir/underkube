# Signals and exit codes

**Symptom:** a container ended with code 137 or 143. Or deleting a Pod takes
exactly thirty seconds.

## Mechanism

A process ends by calling `exit` with a number, or by being killed by a signal.
These are different facts, and a parent can tell them apart. Shells and
container runtimes fold them into one number, reporting death by signal *N* as
128 + *N*. So 137 is 128 + 9, `SIGKILL`, and 143 is 128 + 15, `SIGTERM`.

The folding loses information: a program may also just `exit(137)`. And
`SIGKILL` has many senders. **Exit code 137 alone does not prove an OOM kill.**

The first process of a PID namespace is special. The kernel does not deliver to
it a signal that it has no handler for, so the default action of `SIGTERM`,
which is to die, does not happen. Your program is usually that process.

## Without Kubernetes

```sh
{{#include ../lab/signals.sh}}
```

```text
{{#include ../lab/out/signals.txt}}
```

<div class="vm-lab" data-lab="signals"></div>

## In Kubernetes

Deleting a Pod runs its `preStop` hook if there is one, sends `SIGTERM` to each
container's first process, waits out `terminationGracePeriodSeconds` (30 by
default), and then sends `SIGKILL`. A program that is PID 1 and handles nothing
is therefore killed late, with whatever it was doing cut off.

```sh
{{#include ../k8s/termination.sh}}
```

```text
{{#include ../k8s/out/termination.txt}}
```

## Diagnosing

- `kubectl get pod -o jsonpath='{.status.containerStatuses[*].lastState.terminated}'`
  gives the code *and* the reason. `OOMKilled` in the reason is evidence; 137
  is not.
- A shell as PID 1 (`command: sh -c "myserver"`) may not pass signals on. Use
  `exec myserver`, or an init such as `tini`.

## Change one thing

Removing the handler from the polite program makes it behave like the deaf one.
Endpoints are removed at the same time as `SIGTERM` is sent, not before, so new
connections may still arrive for a moment: a server should go on accepting for
a short while, or have a `preStop` delay.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
