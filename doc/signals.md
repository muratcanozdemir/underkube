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

The last line of the first part matters most: a program that calls `exit(137)`
reports the same number as one that was killed. In the second part `SIGTERM`
had no effect and `SIGKILL` from outside the namespace did. With a handler the
same signal ends the process at once, with status 0.

## In Kubernetes

Deleting a Pod starts a countdown of `terminationGracePeriodSeconds` (30 by
default). Within it, each container's `preStop` hook runs, if there is one, and
then its first process is sent `SIGTERM`. Whatever is still running when the
countdown ends is sent `SIGKILL`. A program that is PID 1 and handles nothing is
therefore killed late, with whatever it was doing cut off. A slow `preStop` hook
leaves less time after `SIGTERM`.

```sh
{{#include ../k8s/termination.sh}}
```

```text
{{#include ../k8s/out/termination.txt}}
```

The deaf program's deletion took the whole grace period: it was ended by the
`SIGKILL` at the end of it. The polite one left as soon as it was asked. A
deletion that takes exactly the grace period therefore points at a first
process that ignores `SIGTERM`, or does not finish in time.

## Sidecars

Since 1.33 an init container with `restartPolicy: Always` is a **sidecar**. It
is started before the application containers and goes on running beside them.
When the Pod is deleted it is sent `SIGTERM` only after they have exited. Two
ordinary containers have no such order.

```sh
{{#include ../k8s/sidecar.sh}}
```

```text
{{#include ../k8s/out/sidecar.txt}}
```

In the ordinary Pod the helper was gone while the application was still
finishing: a proxy or log shipper that the application needs at the end was not
there. The grace period covers the whole sequence, so an application that uses
all of it leaves the sidecar next to nothing.

## Diagnosing

- `kubectl get pod -o jsonpath='{.status.containerStatuses[*].lastState.terminated}'`
  gives the code *and* the reason. `OOMKilled` in the reason is evidence; 137
  is not.
- A shell as PID 1 (`command: sh -c "myserver"`) may not pass signals on. Use
  `exec myserver`, or an init such as `tini`.

## Change one thing

Removing the handler from the polite program makes it behave like the deaf one.
Removal from the endpoints starts when the countdown does, and nothing waits for
it to take effect, so new connections may still arrive for a moment: a server should go on accepting for
a short while, or have a `preStop` delay, which is spent from the grace period.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
