# Capabilities, users and seccomp

**Symptom:** `Operation not permitted`, from a process running as root. Or
`permission denied` writing to a volume.

## Mechanism

The kernel asks several independent questions, and each can say no:

1. **Who are you?** User and group ids against file ownership and mode.
2. **Which privileges do you hold?** Root's power is divided into
   *capabilities*: `CAP_NET_ADMIN` to change the network, `CAP_SYS_ADMIN` for a
   very broad remainder.
3. **May you make this system call at all?** A seccomp filter decides, before
   the call does anything.
4. **What does the security module say?** AppArmor or SELinux, by policy.
5. **Is the file system read-only?** A mount flag, whoever you are.

A *user namespace* changes question 1: ids inside it map to different ids
outside, so uid 0 in the container is an ordinary uid to the host.

## Without Kubernetes

```sh
{{#include ../lab/capabilities.sh}}
```

```text
{{#include ../lab/out/capabilities.txt}}
```

<div class="vm-lab" data-lab="capabilities"></div>

A seccomp filter is a small program that the kernel runs on every system call.
This one refuses `mkdir` and allows the rest:

```python
{{#include ../lab/seccomp.py}}
```

```text
{{#include ../lab/out/seccomp.txt}}
```

<div class="vm-lab" data-lab="seccomp"></div>

The process is still uid 0, and still refused. A filter cannot be removed, and
children inherit it.

## In Kubernetes

`securityContext` sets these properties; it adds no mechanism of its own.

```sh
{{#include ../k8s/security.sh}}
```

```text
{{#include ../k8s/out/security.txt}}
```

Note the default: root, a set of capabilities, and no seccomp filter
(`Seccomp: 0`). `RuntimeDefault` has to be asked for, unless the kubelet is
configured to apply it.

`hostUsers: false` gives the Pod a user namespace. It is still root inside, with
the same bits in `CapEff`, but uid 0 there is some high, unused uid on the node,
and the capabilities count only over what the namespace owns. The map is three
numbers: the first uid inside, the uid outside that it stands for, and how many
follow. The kubelet picks the range, so yours differs.

`fsGroup` is plain Unix permissions: the volume's group is set, and the setgid
bit makes new files inherit it. On a large volume, changing ownership of every
file can delay the Pod's start.

## Diagnosing

| Evidence | Points to |
|---|---|
| `CapEff` in `/proc/<pid>/status` lacks a bit (`capsh --decode=`) | capabilities |
| `Seccomp: 2` and `EPERM` from a call that needs no privilege | seccomp |
| `audit` or `apparmor="DENIED"` in the node's kernel log | security module |
| `Read-only file system` (`EROFS`), not `Permission denied` | a mount flag |

`privileged: true` removes most of these at once, so it "fixes" the problem
without saying which one it was. Add the one capability instead.

## Not the same thing

RBAC and ServiceAccounts decide what a workload may ask of the **Kubernetes
API**. They have no effect on system calls. Capabilities have no effect on the
API.

## Change one thing

In the capabilities experiment, drop `cap_net_raw` instead of `cap_net_admin`.
The `ip link add` now succeeds, silently: the capabilities are separate, and taking one away
does nothing to what another allows.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
