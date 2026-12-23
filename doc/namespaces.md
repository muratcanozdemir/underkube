# Namespaces and the Pod

**Symptom:** two containers in a Pod reach each other on `localhost`, yet
cannot see each other's files. A port is "already in use" though your container
is not using it.

## Mechanism

A namespace gives a group of processes its own view of one kind of thing:

| Namespace | Its own |
|---|---|
| `pid` | process numbers, and a PID 1 |
| `net` | interfaces, addresses, routes, ports, firewall rules |
| `mnt` | mount table |
| `uts` | hostname |
| `ipc` | shared memory, semaphores, message queues |
| `user` | user and group ids, and capabilities |
| `cgroup` | view of the cgroup tree |

A "container" is not a kernel object. It is a process that was started with
some of these, a root filesystem, and a [cgroup](memory.md). A Pod is several
containers that share `net`, `ipc` and `uts`, but not `mnt` or (by default)
`pid`.

**Namespaces isolate; they do not authorise.** A new network namespace has a
separate network stack. What it can reach depends on routes and filters, and
once it is connected, that is usually everything.

## Without Kubernetes

```sh
{{#include ../lab/namespaces.sh}}
```

```text
{{#include ../lab/out/namespaces.txt}}
```

<div class="vm-lab" data-lab="namespaces"></div>

In the new set the shell is PID 1 and there is only a loopback that is down,
while the hostname outside has not changed. The last part is the Pod: the
second process sees none of the first one's files, yet reaches its server on
`127.0.0.1`, which nothing outside the network namespace can.

## In Kubernetes

The namespaces have to belong to something that outlives any one container, or
a restart would lose the Pod's address. The runtime starts a `pause` process to
hold them, and the containers join.

```sh
{{#include ../k8s/pod.sh}}
```

```text
{{#include ../k8s/out/pod.txt}}
```

Read the numbers: the two containers have the same `net`, `ipc` and `uts`
namespaces and different `pid`, `mnt` and `cgroup` ones. That is why
`localhost` works between them and files and process lists do not. The `pause`
processes are one for each Pod on the node.

## Diagnosing

- Port clashes inside a Pod are ordinary port clashes: one network namespace,
  one set of ports.
- `ls -l /proc/<pid>/ns` on the node tells whether two processes share a
  namespace: same number, same namespace. `lsns` lists them all.
- `hostNetwork`, `hostPID` and `hostIPC` mean "do not make this one".

## Change one thing

Set `shareProcessNamespace: true`, and the containers see one another's
processes. The first process of your image is then no longer PID 1, which
changes [how it takes signals](signals.md).

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
