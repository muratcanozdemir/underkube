# Runbook: choose your own outage

<!-- Made by src/cascade.py. Edit that, not this page. -->

**Symptom:** something is wrong, and it is not clear where it began.

First tick what you can see, to find the room you are probably in. Then, in
that room, run the check and follow the line that matches until you reach a
root cause. On the way, each room says how to cut the chain there. Set
`$PID`, `$POD` and the like first. Each check is plain Linux, then the way to
reach the same thing in Kubernetes. Inside a container you need `sh`, `grep`,
`curl`, `ss` or `getent`; if yours has none, use `kubectl debug`. The links
and tags are judgement, not incident data.

## Where are you?

<div id="finder">
<fieldset><legend>Requests</legend>
<label><input type="checkbox" value="slow"> Requests are slow</label>
<label><input type="checkbox" value="steps"> Delays come in steps of seconds</label>
<label><input type="checkbox" value="large"> Only large requests hang</label>
<label><input type="checkbox" value="timeout"> Calls time out</label>
<label><input type="checkbox" value="connect"> Connections are refused or reset</label>
<label><input type="checkbox" value="errors"> Errors or 5xx responses</label>
<label><input type="checkbox" value="tls"> Certificate errors</label>
<label><input type="checkbox" value="denied"> 401 or 403 responses</label>
<label><input type="checkbox" value="permission"> Permission denied</label>
</fieldset>
<fieldset><legend>Control plane</legend>
<label><input type="checkbox" value="api"> kubectl or the API fails</label>
<label><input type="checkbox" value="stuck"> Changes and scheduled jobs take no effect</label>
<label><input type="checkbox" value="names"> Names do not resolve</label>
</fieldset>
<fieldset><legend>Pods and nodes</legend>
<label><input type="checkbox" value="restarts"> Containers keep restarting</label>
<label><input type="checkbox" value="oomkilled"> Something says OOMKilled</label>
<label><input type="checkbox" value="unready"> Pods are not ready</label>
<label><input type="checkbox" value="new"> Pods were just created or moved</label>
<label><input type="checkbox" value="evicted"> Pods are Evicted</label>
<label><input type="checkbox" value="node_down"> A node is NotReady</label>
<label><input type="checkbox" value="pressure"> A node reports pressure</label>
</fieldset>
<fieldset><legend>Resources</legend>
<label><input type="checkbox" value="cpu_high"> CPU is busy</label>
<label><input type="checkbox" value="cpu_low"> Slow although CPU use looks low</label>
<label><input type="checkbox" value="memory"> Memory is climbing</label>
<label><input type="checkbox" value="disk"> Disk is full or writes fail</label>
<label><input type="checkbox" value="fork"> Processes or threads will not start</label>
<label><input type="checkbox" value="backlog"> A backlog is growing</label>
<label><input type="checkbox" value="pending"> Pods stay Pending or are not created</label>
</fieldset>
<fieldset><legend>History</legend>
<label><input type="checkbox" value="deploy"> Began with a deploy or a change</label>
<label><input type="checkbox" value="traffic"> Began with more traffic</label>
<label><input type="checkbox" value="gradual"> Built up over hours or days</label>
<label><input type="checkbox" value="amplified"> A dependency gets far more calls than the front door</label>
<label><input type="checkbox" value="persists"> Still broken after the trigger ended</label>
</fieldset>
<button type="button">Clear</button>
<div aria-live="polite"></div>
<script type="application/json">[["cpu-limit-too-low", "CPU limit too low", ["slow", "cpu_low"], false], ["not-enough-cpu-on-the-node", "Not enough CPU on the node", ["slow", "cpu_high"], true], ["stalls-in-memory-reclaim", "Stalls in memory reclaim", ["slow", "cpu_low", "memory"], false], ["slow-disk-or-volume", "Slow disk or volume", ["slow", "cpu_low", "disk"], false], ["slow-dependency", "Slow dependency", ["slow", "timeout", "cpu_low"], false], ["lost-dns-packets", "Lost DNS packets", ["slow", "steps", "timeout"], true], ["lost-packets", "Lost packets", ["slow", "steps"], false], ["lock-or-garbage-collection-pauses", "Lock or garbage collection pauses", ["slow", "cpu_high", "memory"], false], ["memory-leak", "Memory leak", ["memory", "gradual", "oomkilled", "restarts"], false], ["disk-filling-up", "Disk filling up", ["disk", "gradual"], true], ["process-or-thread-leak", "Process or thread leak", ["fork", "gradual"], false], ["file-descriptor-leak", "File descriptor leak", ["connect", "gradual"], false], ["connection-tracking-table-full", "Connection tracking table full", ["connect", "timeout", "traffic"], true], ["out-of-source-ports", "Out of source ports", ["connect", "traffic"], true], ["node-lost", "Node lost", ["node_down", "unready", "new"], true], ["bad-rollout", "Bad rollout", ["errors", "deploy", "unready"], false], ["expired-certificate", "Expired certificate", ["tls", "errors"], false], ["a-service-account-is-refused", "A service account is refused", ["permission", "denied", "stuck"], false], ["your-api-key-is-wrong", "Your API key is wrong", ["denied", "errors"], false], ["mtu-mismatch", "MTU mismatch", ["large", "timeout"], false], ["traffic-spike", "Traffic spike", ["traffic", "slow", "cpu_high"], false], ["no-capacity-quota-or-addresses-left", "No capacity, quota or addresses left", ["pending", "unready"], false], ["etcd-is-slow-or-has-no-quorum", "etcd is slow or has no quorum", ["api", "slow"], true], ["the-api-server-is-down-or-overloaded", "The API server is down or overloaded", ["api"], true], ["reconciliation-stops", "Reconciliation stops", ["stuck"], true], ["cluster-dns-is-down", "Cluster DNS is down", ["names", "errors"], true], ["requests-are-slow", "Requests are slow", ["slow"], true], ["the-queue-grows", "The queue grows", ["slow", "backlog"], true], ["memory-grows-with-the-backlog", "Memory grows with the backlog", ["memory", "backlog"], true], ["connection-pool-empty", "Connection pool empty", ["timeout", "errors", "cpu_low"], true], ["calls-time-out", "Calls time out", ["timeout"], true], ["connections-fail", "Connections fail", ["connect"], true], ["errors", "Errors", ["errors"], true], ["writes-fail", "Writes fail", ["disk", "errors"], true], ["fork-fails", "fork fails", ["fork"], true], ["retries", "Retries", ["amplified", "timeout", "errors"], true], ["overload", "Overload", ["slow", "cpu_high", "persists", "amplified"], true], ["probes-fail", "Probes fail", ["unready"], true], ["containers-restart", "Containers restart", ["restarts"], true], ["cold-starts", "Cold starts", ["new", "slow"], true], ["oom-kill", "OOM kill", ["oomkilled", "restarts"], true], ["fewer-ready-replicas", "Fewer ready replicas", ["unready", "errors"], true], ["node-short-of-memory", "Node short of memory", ["pressure", "memory"], true], ["node-short-of-disk", "Node short of disk", ["pressure", "disk"], true], ["pods-are-evicted", "Pods are evicted", ["evicted"], true], ["pods-move-to-other-nodes", "Pods move to other nodes", ["new", "evicted"], true]]</script>
</div>

Without the picker, start from the nearest symptom:

[Not enough CPU on the node](#not-enough-cpu-on-the-node), [Lost DNS packets](#lost-dns-packets), [Disk filling up](#disk-filling-up), [Connection tracking table full](#connection-tracking-table-full), [Out of source ports](#out-of-source-ports), [Node lost](#node-lost), [etcd is slow or has no quorum](#etcd-is-slow-or-has-no-quorum), [The API server is down or overloaded](#the-api-server-is-down-or-overloaded), [Reconciliation stops](#reconciliation-stops), [Cluster DNS is down](#cluster-dns-is-down), [Requests are slow](#requests-are-slow), [The queue grows](#the-queue-grows), [Memory grows with the backlog](#memory-grows-with-the-backlog), [Connection pool empty](#connection-pool-empty), [Calls time out](#calls-time-out), [Connections fail](#connections-fail), [Errors](#errors), [Writes fail](#writes-fail), [fork fails](#fork-fails), [Retries](#retries), [Overload](#overload), [Probes fail](#probes-fail), [Containers restart](#containers-restart), [Cold starts](#cold-starts), [OOM kill](#oom-kill), [Fewer ready replicas](#fewer-ready-replicas), [Node short of memory](#node-short-of-memory), [Node short of disk](#node-short-of-disk), [Pods are evicted](#pods-are-evicted), [Pods move to other nodes](#pods-move-to-other-nodes).

## Before you fix anything

A chain that has closed into a loop holds itself up. Cut the loop first, then
remove the cause. The graph as drawn has 675 loops, and cutting at
4 places breaks all of them; a real system may have others:
[Disk filling up](#disk-filling-up), [Node short of memory](#node-short-of-memory), [Overload](#overload), [Requests are slow](#requests-are-slow).

## CPU limit too low

**Confirm:** `nr_throttled` rising in the cgroup's `cpu.stat`.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

- `nr_throttled` rises between two runs: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** raise or remove the CPU limit.
**It can backfire:** watch for [Not enough CPU on the node](#not-enough-cpu-on-the-node).

**The mechanism:** [the chapter](cpu.md).

## Not enough CPU on the node

**Confirm:** `some` in `cpu.pressure`; run-queue latency.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

   - `cpu.pressure` rose after the request rate did: [Overload](#overload)
   - **skip ahead:** `nr_throttled` rises between two runs: [CPU limit too low](#cpu-limit-too-low)
   - **skip ahead:** `max` above 0 in `pids.events`: [Process or thread leak](#process-or-thread-leak)
   - **skip ahead:** `oom_kill` rises in `memory.events`: [OOM kill](#oom-kill)

If none of these fits, the trouble may start here.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

- `cpu.pressure` is high and `nr_throttled` does not move: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** raise requests, or move work off the node.

**The mechanism:** [the chapter](cpu.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Stalls in memory reclaim

**Confirm:** `memory.pressure`; `high` rising in `memory.events`.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

- `memory.pressure` is high, or `high` rises in `memory.events`: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** raise the memory limit or shrink the working set.
**It can backfire:** watch for [Node short of memory](#node-short-of-memory).

**The mechanism:** [the chapter](memory.md).

## Slow disk or volume

**Confirm:** `io.pressure`; processes in state `D`.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

- `io.pressure` is high: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** move the load off that volume, or get a faster one.

**The mechanism:** [the chapter](storage.md).

## Slow dependency

**Confirm:** the dependency's latency, measured by its caller.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

- with `$URL` on the dependency, most of the total comes after connecting: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** a deadline and a circuit breaker on the calls.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](retries.md).

## Lost DNS packets

**Confirm:** lookups that take 5 s; drop counters.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   grep '^Udp:' /proc/net/snmp
   # Kubernetes, on the resolver's node
   nsenter -t $(pidof -s coredns) -n grep '^Udp:' /proc/net/snmp
   ```

   - `RcvbufErrors` climbs between two runs while callers retry: [Retries](#retries)

If none of these fits, the trouble may start here.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   time getent hosts $NAME
   # Kubernetes
   time kubectl exec $POD -- getent hosts kubernetes.default.svc.cluster.local
   ```

- some lookups take about 5 s: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** find the drop; lower `ndots`, or cache on the node.

**The mechanism:** [the chapter](dns.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Lost packets

**Confirm:** `TcpRetransSegs` in `nstat`; drop reasons.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   grep -E '^(Tcp|Udp):' /proc/net/snmp
   # Kubernetes
   kubectl exec $POD -- grep -E '^(Tcp|Udp):' /proc/net/snmp
   ```

- `RetransSegs` climbs between two runs: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** fix what the drop reason names.

**The mechanism:** [the chapter](packet_loss.md).

## Lock or garbage collection pauses

**Confirm:** a profile or the runtime's GC log, CPU not throttled.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, look in your own metrics: the runtime's GC log or a profile.

- long pauses while CPU is not throttled: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** fix the code or give the runtime more memory.
**It can backfire:** watch for [Node short of memory](#node-short-of-memory).

**The mechanism:** [the chapter](memory.md).

## Memory leak

**Confirm:** `anon` in `memory.stat` rising at a steady load.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   grep -E '^(anon|file) ' /sys/fs/cgroup/$GROUP/memory.stat
   # Kubernetes
   kubectl exec $POD -- grep -E '^(anon|file) ' /sys/fs/cgroup/memory.stat
   ```

- `anon` climbs while the load is steady: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** roll back; restarting only delays it.

**The mechanism:** [the chapter](memory.md).

## Disk filling up

**Confirm:** `df -h`, `df -i`, deleted files still open.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   du -xah /var/log | sort -h | tail -5
   # Kubernetes, on the node
   du -ah /var/log/pods | sort -h | tail -5
   ```

   - the biggest files are logs, and they are full of errors: [Errors](#errors)

If none of these fits, the trouble may start here.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   df -h; df -i
   # Kubernetes
   kubectl exec $POD -- sh -c 'df -h; df -i'
   ```

- a filesystem near 100%, in bytes or inodes: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** delete or rotate, and cap what the writer may use.

**The mechanism:** [the chapter](disk_full.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Process or thread leak

**Confirm:** `max` rising in `pids.events`.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

- `max` above 0 in `pids.events`: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** reap the children; restart the Pod to buy time.
**It can backfire:** watch for [Cold starts](#cold-starts).

**The mechanism:** [the chapter](pids.md).

## File descriptor leak

**Confirm:** the count of `/proc/PID/fd` against `Max open files` in `/proc/PID/limits`.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   ls /proc/$PID/fd | wc -l; grep 'open files' /proc/$PID/limits
   # Kubernetes
   kubectl exec $POD -- sh -c 'ls /proc/1/fd | wc -l; grep "open files" /proc/1/limits'
   ```

- the count is close to the limit: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** close what is opened; restart the Pod to buy time.
**It can backfire:** watch for [Cold starts](#cold-starts).

**The mechanism:** [the chapter](tcp.md).

## Connection tracking table full

**Confirm:** `nf_conntrack: table full` in the kernel log.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. In your own metrics: requests per second at the front door and at each dependency, against what each can serve.
   - offered load is above capacity: [Overload](#overload)

If none of these fits, the trouble may start here.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux, with or without Kubernetes
   dmesg -T | grep -E 'conntrack|Out of memory|I/O error|blocked for more than'
   ```

- `nf_conntrack: table full`: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** reuse connections; raise `nf_conntrack_max`.

**The mechanism:** [the chapter](services.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Out of source ports

**Confirm:** `Cannot assign requested address`; many `TIME_WAIT`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. In your own metrics: requests per second at the front door and at each dependency, against what each can serve.
   - offered load is above capacity: [Overload](#overload)

If none of these fits, the trouble may start here.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   cat /proc/net/sockstat
   # Kubernetes
   kubectl exec $POD -- cat /proc/net/sockstat
   ```

- `tw` in the tens of thousands: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** reuse connections.

**The mechanism:** [the chapter](tcp.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Node lost

**Confirm:** the node is `NotReady` and its Lease is stale.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   cat /proc/pressure/cpu; journalctl -k | grep -E 'soft lockup|blocked for more than'
   # Kubernetes, on the node
   cat /proc/pressure/cpu; journalctl -u kubelet | grep 'PLEG is not healthy' | tail -5
   ```

   - `some` CPU pressure is high, and the node stalls or `PLEG is not healthy`: [Not enough CPU on the node](#not-enough-cpu-on-the-node)
2. Run:

   ```sh
   # Linux, with or without Kubernetes
   dmesg -T | grep -E 'conntrack|Out of memory|I/O error|blocked for more than'
   ```

   - `Out of memory` naming `kubelet` or `containerd`, or tasks `blocked for more than` 120 s: [Node short of memory](#node-short-of-memory)
   - **skip ahead:** `nf_conntrack: table full`: [Connection tracking table full](#connection-tracking-table-full)

If none of these fits, the trouble may start here.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT
   # Kubernetes
   kubectl get pods -A -o wide
   ```

- Pods on one node are `Unknown` or `Terminating`: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** replace the node; keep spare room for its Pods.

**The mechanism:** [the chapter](leases.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Bad rollout

**Confirm:** errors begin with the new ReplicaSet.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Kubernetes only
   kubectl get rs -n $NS --sort-by=.metadata.creationTimestamp
   ```

- a new ReplicaSet from just before it began: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** `kubectl rollout undo`.
**It can backfire:** watch for [Cold starts](#cold-starts).

**Without Kubernetes:** the same after a package or unit file changes: compare the time of that change with when the trouble began.

**The mechanism:** [the chapter](rollouts.md).

## Expired certificate

**Confirm:** `openssl x509 -noout -enddate`.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux, with or without Kubernetes
   openssl s_client -connect $HOST:443 </dev/null 2>/dev/null | openssl x509 -noout -enddate
   ```

- `notAfter` is in the past: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** renew it, and check that the server reloaded it.

**The mechanism:** [the chapter](tls.md).

## A service account is refused

**Confirm:** `401` or `403` naming a `system:serviceaccount:`, or `Permission denied` to a daemon's own user.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

- `401`, `403` or `Permission denied` for the service's own account: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** restore its binding or file permissions; make the client reread a rotated token.

**Without Kubernetes:** the account is a system user. Compare `id $SERVICE_USER` with `namei -l $FILE`.

**The mechanism:** [the chapter](api_requests.md).

## Your API key is wrong

**Confirm:** `401` or `403` from a service that neither Kubernetes nor the host runs.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

- `401`, `403` or `invalid API key` from somebody else's service: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** check the key or password that is actually sent, and its expiry; a Secret in an environment variable is read only when the container starts.

**The mechanism:** [the chapter](api_requests.md).

## MTU mismatch

**Confirm:** small requests work, large ones hang.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

- large transfers time out while small requests succeed: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** set one MTU along the path.

**The mechanism:** [the chapter](mtu.md).

## Traffic spike

**Confirm:** the request rate at the front door.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, look in your own metrics: requests per second at the front door and at each dependency, against what each can serve.

- front door requests rose first: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** shed load early; add replicas if the dependencies can take them.
**It can backfire:** watch for [Overload](#overload).

**The mechanism:** [the chapter](retries.md).

## No capacity, quota or addresses left

**Confirm:** a Pod stays `Pending` or is never created, and the events say why.

**Check it.** If the room before sent you here, you have done this. If you came from the picker, run:

   ```sh
   # Kubernetes only
   kubectl get events -n $NS --field-selector type=Warning
   ```

- `FailedScheduling`, `exceeded quota`, or a sandbox that gets no IP address: **you have reached a root cause.**
- If not, this is the wrong room: go back, or [tick what you see](#where-are-you).

**Cut here:** raise the quota, add or free capacity, or widen the address range.

**Without Kubernetes:** there is no scheduler or quota object. A new process fails to start, or gets no address.

**The mechanism:** [the chapter](scheduling.md).

## etcd is slow or has no quorum

**Confirm:** `etcdctl endpoint status`; leader changes in its log.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux, with or without Kubernetes
   dmesg -T | grep -E 'conntrack|Out of memory|I/O error|blocked for more than'
   ```

   - `Out of memory` naming `etcd`: [Memory grows with the backlog](#memory-grows-with-the-backlog)
   - **skip ahead:** `nf_conntrack: table full`: [Connection tracking table full](#connection-tracking-table-full)
2. Run:

   ```sh
   # Kubernetes, on a control plane node only
   crictl ps -a --name 'etcd|kube-apiserver'
   ```

   - `etcd` shows restarts in its `ATTEMPT` column: [Containers restart](#containers-restart)
3. Run:

   ```sh
   # Linux
   journalctl -u etcd | grep -E 'took too long|slow fdatasync|leader' | tail
   # Kubernetes, on a control plane node
   crictl logs $(crictl ps -a -q --name etcd | head -1) 2>&1 | grep -E 'took too long|slow fdatasync|leader' | tail
   ```

   - `slow fdatasync`: [Slow disk or volume](#slow-disk-or-volume)
   - leader changes without `slow fdatasync`: [Lost packets](#lost-packets)

**Cut here:** restore quorum; give it a disk of its own.

**The mechanism:** [the chapter](storage.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## The API server is down or overloaded

**Confirm:** `kubectl get --raw='/readyz?verbose'`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Kubernetes, on a control plane node only
   crictl ps -a --name 'etcd|kube-apiserver'
   ```

   - you cannot reach the node, or nothing on it runs: [Node lost](#node-lost)
2. Run:

   ```sh
   # Linux
   journalctl -u etcd | grep -E 'took too long|slow fdatasync|leader' | tail
   # Kubernetes, on a control plane node
   crictl logs $(crictl ps -a -q --name etcd | head -1) 2>&1 | grep -E 'took too long|slow fdatasync|leader' | tail
   ```

   - `took too long`, `slow fdatasync` or repeated leader changes: [etcd is slow or has no quorum](#etcd-is-slow-or-has-no-quorum)
3. Run:

   ```sh
   # Kubernetes, on a control plane node only
   crictl logs $(crictl ps -a -q --name kube-apiserver | head -1) 2>&1 | tail -50
   ```

   - a flood of requests from something just deployed: [Bad rollout](#bad-rollout)

**Cut here:** stop the client that floods it; then bring it back.

**Without Kubernetes:** there is none. Running processes carry on there too, but nothing replaces them.

**The mechanism:** [the chapter](watches.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Reconciliation stops

**Confirm:** a stale `renewTime` on the controller manager's Lease.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Kubernetes, on a control plane node only
   crictl ps -a --name 'etcd|kube-apiserver'
   ```

   - `kube-apiserver` is not `Running`, or keeps restarting: [The API server is down or overloaded](#the-api-server-is-down-or-overloaded)
2. Run:

   ```sh
   # Linux
   openssl x509 -noout -enddate -in $CERT
   # Kubernetes, on a control plane node
   kubeadm certs check-expiration
   ```

   - a certificate shows `<invalid>` residual time: [Expired certificate](#expired-certificate)
3. Run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

   - `401`, `403` or `Permission denied` for the service's own account: [A service account is refused](#a-service-account-is-refused)

**Cut here:** find why it cannot reach the API server, and restart it.

**Without Kubernetes:** the nearest thing is a supervisor or configuration management that has stopped.

**The mechanism:** [the chapter](reconciliation.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Cluster DNS is down

**Confirm:** `nslookup kubernetes.default` fails in a Pod.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Kubernetes, on a control plane node only
   crictl logs $(crictl ps -a -q --name kube-apiserver | head -1) 2>&1 | tail -50
   ```

   - the API server went down before lookups failed: [The API server is down or overloaded](#the-api-server-is-down-or-overloaded)
2. Run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $RESOLVER
   # Kubernetes
   kubectl -n kube-system get pods -l k8s-app=kube-dns
   ```

   - the resolver's restart count is rising: [Containers restart](#containers-restart)

**Cut here:** keep CoreDNS off the control plane nodes, with memory to spare.

**Without Kubernetes:** your resolver is down.

**The mechanism:** [the chapter](dns.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Requests are slow

**Confirm:** latency up.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

   - `nr_throttled` rises between two runs: [CPU limit too low](#cpu-limit-too-low)
   - `cpu.pressure` is high and `nr_throttled` does not move: [Not enough CPU on the node](#not-enough-cpu-on-the-node)
   - `memory.pressure` is high, or `high` rises in `memory.events`: [Stalls in memory reclaim](#stalls-in-memory-reclaim)
   - `io.pressure` is high: [Slow disk or volume](#slow-disk-or-volume)
   - **skip ahead:** `max` above 0 in `pids.events`: [Process or thread leak](#process-or-thread-leak)
   - **skip ahead:** `oom_kill` rises in `memory.events`: [OOM kill](#oom-kill)
2. Run:

   ```sh
   # Linux
   time getent hosts $NAME
   # Kubernetes
   time kubectl exec $POD -- getent hosts kubernetes.default.svc.cluster.local
   ```

   - some lookups take about 5 s: [Lost DNS packets](#lost-dns-packets)
3. Run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT
   # Kubernetes
   kubectl get pods -A -o wide
   ```

   - the slow Pods are the young ones: [Cold starts](#cold-starts)
4. In your own metrics: requests per second at the front door and at each dependency, against what each can serve.
   - offered load is above capacity: [Overload](#overload)
5. Run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

   - with `$URL` on the dependency, most of the total comes after connecting: [Slow dependency](#slow-dependency)
6. Run:

   ```sh
   # Linux
   grep -E '^(Tcp|Udp):' /proc/net/snmp
   # Kubernetes
   kubectl exec $POD -- grep -E '^(Tcp|Udp):' /proc/net/snmp
   ```

   - `RetransSegs` climbs between two runs: [Lost packets](#lost-packets)
7. In your own metrics: the runtime's GC log or a profile.
   - long pauses while CPU is not throttled: [Lock or garbage collection pauses](#lock-or-garbage-collection-pauses)

**Cut here:** a deadline on every request.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](pressure.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## The queue grows

**Confirm:** queue length; `Recv-Q` in `ss -ltn`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

   - the total is far above its usual value: [Requests are slow](#requests-are-slow)
2. Run:

   ```sh
   # Kubernetes only
   kubectl get events -n $NS --field-selector type=Warning
   ```

   - `FailedScheduling`, `exceeded quota`, or a sandbox that gets no IP address: [No capacity, quota or addresses left](#no-capacity-quota-or-addresses-left)

**Cut here:** bound the queue and refuse when it is full.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](tcp.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Memory grows with the backlog

**Confirm:** `anon` follows queue length.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   ss -ltn
   # Kubernetes
   kubectl exec $POD -- ss -ltn
   ```

   - `Recv-Q` on the listening socket stays above 0: [The queue grows](#the-queue-grows)

**Cut here:** bound the queue.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](memory.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Connection pool empty

**Confirm:** callers wait for a connection while the count in use sits at the maximum.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

   - with `$URL` on the dependency, most of the total comes after connecting: [Slow dependency](#slow-dependency)
   - requests slowed before the pool filled, and the dependency alone answers as usual: [Requests are slow](#requests-are-slow)
2. In your own metrics: requests per second at the front door and at each dependency, against what each can serve.
   - front door requests rose first: [Traffic spike](#traffic-spike)

**Cut here:** a deadline for getting a connection, and a pool for each kind of caller.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](retries.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Calls time out

**Confirm:** timeout errors in the callers.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

   - the total is far above its usual value: [Requests are slow](#requests-are-slow)
2. Run:

   ```sh
   # Linux
   ss -ltn
   # Kubernetes
   kubectl exec $POD -- ss -ltn
   ```

   - `Recv-Q` on the listening socket stays above 0: [The queue grows](#the-queue-grows)
3. Run:

   ```sh
   # Linux
   ss -Htn state established dport = :$PORT | wc -l
   # Kubernetes
   kubectl exec $POD -- ss -Htn state established dport = :$PORT | wc -l
   ```

   - with `$PORT` the dependency's, the count stays at the pool's maximum: [Connection pool empty](#connection-pool-empty)
4. Run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

   - large transfers time out while small requests succeed: [MTU mismatch](#mtu-mismatch)

**Cut here:** pass the deadline down and drop abandoned work.

**The mechanism:** [the chapter](retries.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Connections fail

**Confirm:** refused, reset or timed out at connect.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux, with or without Kubernetes
   dmesg -T | grep -E 'conntrack|Out of memory|I/O error|blocked for more than'
   ```

   - `nf_conntrack: table full`: [Connection tracking table full](#connection-tracking-table-full)
2. Run:

   ```sh
   # Linux
   cat /proc/net/sockstat
   # Kubernetes
   kubectl exec $POD -- cat /proc/net/sockstat
   ```

   - `tw` in the tens of thousands: [Out of source ports](#out-of-source-ports)
3. Run:

   ```sh
   # Linux
   ls /proc/$PID/fd | wc -l; grep 'open files' /proc/$PID/limits
   # Kubernetes
   kubectl exec $POD -- sh -c 'ls /proc/1/fd | wc -l; grep "open files" /proc/1/limits'
   ```

   - the count is close to the limit: [File descriptor leak](#file-descriptor-leak)

**Cut here:** reuse connections and back off.

**The mechanism:** [the chapter](connections.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Errors

**Confirm:** 5xx rate, by the layer that wrote the response.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

   - `401`, `403` or `Permission denied` for the service's own account: [A service account is refused](#a-service-account-is-refused)
   - `401`, `403` or `invalid API key` from somebody else's service: [Your API key is wrong](#your-api-key-is-wrong)
   - `timeout` or `deadline exceeded` on outgoing calls: [Calls time out](#calls-time-out)
   - `connection refused`, `reset` or `cannot assign requested address`: [Connections fail](#connections-fail)
   - `No space left on device` or `Input/output error`: [Writes fail](#writes-fail)
   - `Resource temporarily unavailable`: [fork fails](#fork-fails)
2. Run:

   ```sh
   # Kubernetes, on a control plane node only
   crictl ps -a --name 'etcd|kube-apiserver'
   ```

   - `kube-apiserver` is not `Running`, or keeps restarting: [The API server is down or overloaded](#the-api-server-is-down-or-overloaded)
3. Run:

   ```sh
   # Linux
   systemctl is-active $RESOLVER
   # Kubernetes
   kubectl -n kube-system get pods -l k8s-app=kube-dns
   ```

   - no CoreDNS Pod is ready: [Cluster DNS is down](#cluster-dns-is-down)
4. Run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

   - the total is close to the timeout of a proxy or client in front: [Requests are slow](#requests-are-slow)
5. Run:

   ```sh
   # Linux
   ss -Htn state established dport = :$PORT | wc -l
   # Kubernetes
   kubectl exec $POD -- ss -Htn state established dport = :$PORT | wc -l
   ```

   - with `$PORT` the dependency's, the count stays at the pool's maximum: [Connection pool empty](#connection-pool-empty)
6. Run:

   ```sh
   # Kubernetes only
   kubectl get endpointslices -n $NS -l kubernetes.io/service-name=$SVC
   ```

   - fewer ready addresses than replicas: [Fewer ready replicas](#fewer-ready-replicas)
7. In your own metrics: requests per second at the front door and at each dependency, against what each can serve.
   - offered load is above capacity: [Overload](#overload)
8. Run:

   ```sh
   # Kubernetes only
   kubectl get rs -n $NS --sort-by=.metadata.creationTimestamp
   ```

   - a new ReplicaSet from just before it began: [Bad rollout](#bad-rollout)
9. Run:

   ```sh
   # Linux, with or without Kubernetes
   openssl s_client -connect $HOST:443 </dev/null 2>/dev/null | openssl x509 -noout -enddate
   ```

   - `notAfter` is in the past: [Expired certificate](#expired-certificate)

**Cut here:** fail fast, with a fallback.

**The mechanism:** [the chapter](http_errors.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Writes fail

**Confirm:** `No space left on device`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   df -h; df -i
   # Kubernetes
   kubectl exec $POD -- sh -c 'df -h; df -i'
   ```

   - a filesystem near 100%, in bytes or inodes: [Disk filling up](#disk-filling-up)

**Cut here:** free space, then check for damaged data.

**The mechanism:** [the chapter](disk_full.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## `fork` fails

**Confirm:** `Resource temporarily unavailable`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events
   # Kubernetes
   kubectl exec $POD -- sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'
   ```

   - `max` above 0 in `pids.events`: [Process or thread leak](#process-or-thread-leak)

**Cut here:** find the leak before raising the limit.

**The mechanism:** [the chapter](pids.md).

## Retries

**Confirm:** requests at a dependency far above those at the front door.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

   - `timeout` or `deadline exceeded` on outgoing calls: [Calls time out](#calls-time-out)
   - 5xx or error responses from a dependency: [Errors](#errors)

**Cut here:** retry at one layer, with backoff, jitter and a budget.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](retries.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Overload

**Confirm:** offered load above capacity; useful work falling.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Kubernetes only
   kubectl get endpointslices -n $NS -l kubernetes.io/service-name=$SVC
   ```

   - fewer ready addresses than replicas: [Fewer ready replicas](#fewer-ready-replicas)
2. In your own metrics: requests per second at the front door and at each dependency, against what each can serve.
   - front door requests rose first: [Traffic spike](#traffic-spike)
   - a dependency gets several times the front door's requests: [Retries](#retries)

**Cut here:** shed load at the entrance; let the queue drain, then readmit slowly.
**It can backfire:** watch for [Errors](#errors).

**The mechanism:** [the chapter](retries.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Probes fail

**Confirm:** `Unhealthy` in `kubectl describe pod`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   journalctl -u $UNIT -n 200
   # Kubernetes
   kubectl logs $POD --tail=200
   ```

   - `connection refused`, `reset` or `cannot assign requested address`: [Connections fail](#connections-fail)
   - `No space left on device` or `Input/output error`: [Writes fail](#writes-fail)
   - `Resource temporarily unavailable`: [fork fails](#fork-fails)
2. Run:

   ```sh
   # Linux
   curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   # Kubernetes
   kubectl exec $POD -- curl -s -o /dev/null -w '%{time_connect} %{time_total}\n' $URL
   ```

   - the total is far above its usual value: [Requests are slow](#requests-are-slow)

**Cut here:** loosen the liveness probe, so that slow is not treated as dead.

**Without Kubernetes:** a supervisor's watchdog or a load balancer's health check.

**The mechanism:** [the chapter](rollouts.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Containers restart

**Confirm:** restart count; `lastState`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Kubernetes only
   kubectl describe pod $POD
   ```

   - `Unhealthy` events: [Probes fail](#probes-fail)
2. Run:

   ```sh
   # Linux
   journalctl -k | grep -i 'killed process'
   # Kubernetes
   kubectl describe pod $POD; kubectl logs $POD --previous
   ```

   - nothing logged at the end, and `describe` says `OOMKilled`: [OOM kill](#oom-kill)

**Cut here:** read `logs --previous` and stop what kills it.

**Without Kubernetes:** the same, from `Restart=` in a systemd unit.

**The mechanism:** [the chapter](restarts.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Cold starts

**Confirm:** new Pods slow only at first.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT
   # Kubernetes
   kubectl get pods -A -o wide
   ```

   - the slow Pods have just restarted: [Containers restart](#containers-restart)
   - young Pods on the other nodes: [Pods move to other nodes](#pods-move-to-other-nodes)

**Cut here:** a startup probe; bring replicas back gradually.

**The mechanism:** [the chapter](restarts.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## OOM kill

**Confirm:** `OOMKilled`; `oom_kill` in `memory.events`.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   grep -E '^(anon|file) ' /sys/fs/cgroup/$GROUP/memory.stat
   # Kubernetes
   kubectl exec $POD -- grep -E '^(anon|file) ' /sys/fs/cgroup/memory.stat
   ```

   - `anon` climbs while the load is steady: [Memory leak](#memory-leak)
   - `anon` climbs with the backlog and falls when it drains: [Memory grows with the backlog](#memory-grows-with-the-backlog)

**Cut here:** raise the memory limit.
**It can backfire:** watch for [Node short of memory](#node-short-of-memory).

**The mechanism:** [the chapter](memory.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Fewer ready replicas

**Confirm:** the Service's EndpointSlices.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT
   # Kubernetes
   kubectl get pods -A -o wide
   ```

   - Pods on one node are `Unknown` or `Terminating`: [Node lost](#node-lost)
   - `RESTARTS` is rising: [Containers restart](#containers-restart)
   - Pods in `Evicted`: [Pods are evicted](#pods-are-evicted)
2. Run:

   ```sh
   # Kubernetes only
   kubectl -n kube-system get lease kube-controller-manager -o jsonpath='{.spec.renewTime}'
   ```

   - the time printed is more than a minute old: [Reconciliation stops](#reconciliation-stops)
3. Run:

   ```sh
   # Kubernetes only
   kubectl describe pod $POD
   ```

   - `Unhealthy` events: [Probes fail](#probes-fail)
4. Run:

   ```sh
   # Kubernetes only
   kubectl get rs -n $NS --sort-by=.metadata.creationTimestamp
   ```

   - a new ReplicaSet from just before it began: [Bad rollout](#bad-rollout)
5. Run:

   ```sh
   # Kubernetes only
   kubectl get events -n $NS --field-selector type=Warning
   ```

   - `FailedScheduling`, `exceeded quota`, or a sandbox that gets no IP address: [No capacity, quota or addresses left](#no-capacity-quota-or-addresses-left)

**Cut here:** add replicas, or shed load until the others return.
**It can backfire:** watch for [Node short of memory](#node-short-of-memory).

**Without Kubernetes:** a load balancer takes a backend out.

**The mechanism:** [the chapter](services.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Node short of memory

**Confirm:** `MemoryPressure` in the node's conditions.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   grep -E '^(anon|file) ' /sys/fs/cgroup/$GROUP/memory.stat
   # Kubernetes
   kubectl exec $POD -- grep -E '^(anon|file) ' /sys/fs/cgroup/memory.stat
   ```

   - `anon` climbs while the load is steady: [Memory leak](#memory-leak)
   - `anon` climbs with the backlog and falls when it drains: [Memory grows with the backlog](#memory-grows-with-the-backlog)
2. Run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT
   # Kubernetes
   kubectl get pods -A -o wide
   ```

   - young Pods on the other nodes: [Pods move to other nodes](#pods-move-to-other-nodes)

**Cut here:** set memory requests to real use.

**Without Kubernetes:** the condition is the kubelet's. Linux has `/proc/pressure/memory` and the OOM killer.

**The mechanism:** [the chapter](eviction.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Node short of disk

**Confirm:** `DiskPressure` in the node's conditions.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   df -h; df -i
   # Kubernetes
   kubectl exec $POD -- sh -c 'df -h; df -i'
   ```

   - a filesystem near 100%, in bytes or inodes: [Disk filling up](#disk-filling-up)

**Cut here:** clear images and logs; set ephemeral storage limits.

**Without Kubernetes:** the condition is the kubelet's. Linux fails the write.

**The mechanism:** [the chapter](eviction.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Pods are evicted

**Confirm:** `Evicted` in the events.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   cat /proc/pressure/memory /proc/pressure/io
   # Kubernetes
   kubectl describe node $NODE
   ```

   - `MemoryPressure` is `True`: [Node short of memory](#node-short-of-memory)
   - `DiskPressure` is `True`: [Node short of disk](#node-short-of-disk)

**Cut here:** fix the node's pressure first.

**Without Kubernetes:** nothing evicts. The kernel's OOM killer picks a process, or writes fail.

**The mechanism:** [the chapter](eviction.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Pods move to other nodes

**Confirm:** new Pods on the surviving nodes.

**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.

1. Run:

   ```sh
   # Linux
   systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT
   # Kubernetes
   kubectl get pods -A -o wide
   ```

   - Pods on one node are `Unknown` or `Terminating`: [Node lost](#node-lost)
   - Pods in `Evicted`: [Pods are evicted](#pods-are-evicted)

**Cut here:** keep spare capacity; spread replicas.

**Without Kubernetes:** nothing moves the process. A supervisor restarts it where it was, or not at all.

**The mechanism:** [the chapter](scheduling.md).

*This is on a feedback loop. Removing what started it may not stop it.*

## Change one thing

Pick a fix marked as able to backfire, follow where it leads, and see whether
you come back to the room you left.
