# A method for diagnosis

1. **Say what was observed, exactly.** "Cannot connect" is three different
   things: [refused, timed out, or reset](connections.md). "Restarted" is at
   least [three](signals.md): exited, killed for memory, killed by a probe.
2. **Name the layer.** Which process, socket, file or cgroup is this about?
3. **Find the primitive's own evidence.** A counter in `memory.events`, a line
   in `ss`, an inode count. Kubernetes events say what the control plane did;
   the kernel's files say what happened.
4. **Reproduce it smaller.** If it happens with a namespace and a cgroup, it is
   not a Kubernetes problem.
5. **Change one thing** and predict the result before looking.

## Where the evidence is

| Question | Look at |
|---|---|
| What did Kubernetes decide? | `kubectl describe`, `kubectl get events` |
| How did the last container end? | `.status.containerStatuses[].lastState`, `kubectl logs --previous` |
| What did the kernel do to it? | `memory.events`, `cpu.stat`, `pids.events`, `*.pressure` in its cgroup; the node's kernel log |
| What is its network doing? | `ss -tanp`, `ip route`, `nstat`, inside its network namespace |
| What did the node translate? | `conntrack -L`, `nft list ruleset` or `iptables-save` |
| Is a program in the way? | `bpftool net show`, `bpftool cgroup tree`, `bpftool map dump` |
| Why was a packet dropped? | the [`skb:kfree_skb`](packet_loss.md) tracepoint |
| What is on its disk? | `df -h`, `df -i`, `findmnt` |

Two habits save the most time. Read the *previous* container's state, because
the current one has not failed yet. And compare counters before and after,
because most of them count from the cgroup's or the host's birth.

## From a Pod to its cgroup and namespaces

On the node, with a container's process id (`crictl inspect` gives it):

```sh
cat /proc/$PID/cgroup              # its cgroup, below /sys/fs/cgroup
ls -l /proc/$PID/ns                # its namespaces
nsenter -t $PID -n ss -tanp        # its sockets, with the node's tools
```

`nsenter` matters because a minimal image has no `ss`, `ip` or `dig`, and you
do not need it to: the namespace is the network, and the tools can come from
outside. `kubectl debug` does the same from the API.

`src/cgroup.py` reads a cgroup directory and says what has happened to it:

```python
{{#include ../src/cgroup.py}}
```
