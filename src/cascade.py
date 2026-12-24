"""The cause-and-effect graph behind doc/runbook.md, and the page made from it.

    python3 src/cascade.py > doc/runbook.md

The links are judgement over mechanisms the book covers, not incident data.
"""

import json
from itertools import combinations

from evidence import CAUSE, COMMANDS, OWN, SIGNATURES, WITHOUT, evidence

# id: (title, how to confirm it, what cuts it, what that fix can cause, effects)
NODES = {
    # Causes
    "cpu_limit": ("CPU limit too low", "`nr_throttled` rising in the cgroup's `cpu.stat`",
                  "raise or remove the CPU limit", "cpu_contention", "slow"),
    "cpu_contention": ("Not enough CPU on the node", "`some` in `cpu.pressure`; run-queue latency",
                       "raise requests, or move work off the node", None, "slow node_loss"),
    "mem_reclaim": ("Stalls in memory reclaim", "`memory.pressure`; `high` rising in `memory.events`",
                    "raise the memory limit or shrink the working set", "node_mem_pressure", "slow"),
    "slow_disk": ("Slow disk or volume", "`io.pressure`; processes in state `D`",
                  "move the load off that volume, or get a faster one", None, "slow etcd_unhealthy"),
    "slow_dependency": ("Slow dependency", "the dependency's latency, measured by its caller",
                        "a deadline and a circuit breaker on the calls", "errors", "slow pool_empty"),
    "dns_loss": ("Lost DNS packets", "lookups that take 5 s; drop counters",
                 "find the drop; lower `ndots`, or cache on the node", None, "slow"),
    "packet_loss": ("Lost packets", "`TcpRetransSegs` in `nstat`; drop reasons",
                    "fix what the drop reason names", None, "slow etcd_unhealthy"),
    "lock_or_gc": ("Lock or garbage collection pauses", "a profile or the runtime's GC log, CPU not throttled",
                   "fix the code or give the runtime more memory", "node_mem_pressure", "slow"),
    "mem_leak": ("Memory leak", "`anon` in `memory.stat` rising at a steady load",
                 "roll back; restarting only delays it", None, "oom node_mem_pressure"),
    "disk_fill": ("Disk filling up", "`df -h`, `df -i`, deleted files still open",
                  "delete or rotate, and cap what the writer may use", None, "node_disk_pressure write_errors"),
    "pid_leak": ("Process or thread leak", "`max` rising in `pids.events`",
                 "reap the children; restart the Pod to buy time", "cold_start", "fork_fail"),
    "fd_leak": ("File descriptor leak", "the count of `/proc/PID/fd` against `Max open files` in `/proc/PID/limits`",
                "close what is opened; restart the Pod to buy time", "cold_start", "connect_fail"),
    "conntrack_full": ("Connection tracking table full", "`nf_conntrack: table full` in the kernel log",
                       "reuse connections; raise `nf_conntrack_max`", None, "connect_fail"),
    "port_exhaustion": ("Out of source ports", "`Cannot assign requested address`; many `TIME_WAIT`",
                        "reuse connections", None, "connect_fail"),
    "node_loss": ("Node lost", "the node is `NotReady` and its Lease is stale",
                  "replace the node; keep spare room for its Pods", None, "fewer_endpoints reschedule apiserver_down"),
    "bad_rollout": ("Bad rollout", "errors begin with the new ReplicaSet",
                    "`kubectl rollout undo`", "cold_start", "errors fewer_endpoints apiserver_down"),
    "cert_expiry": ("Expired certificate", "`openssl x509 -noout -enddate`",
                    "renew it, and check that the server reloaded it", None, "errors controllers_stop"),
    "account_refused": ("A service account is refused",
                        "`401` or `403` naming a `system:serviceaccount:`, or `Permission denied` to a daemon's own user",
                        "restore its binding or file permissions; make the client reread a rotated token", None,
                        "errors controllers_stop"),
    "wrong_key": ("Your API key is wrong", "`401` or `403` from a service that neither Kubernetes nor the host runs",
                  "check the key or password that is actually sent, and its expiry; a Secret in an environment "
                  "variable is read only when the container starts", None, "errors"),
    "mtu_mismatch": ("MTU mismatch", "small requests work, large ones hang",
                     "set one MTU along the path", None, "timeouts"),
    "traffic_spike": ("Traffic spike", "the request rate at the front door",
                      "shed load early; add replicas if the dependencies can take them", "overload", "overload pool_empty"),
    "no_capacity": ("No capacity, quota or addresses left", "a Pod stays `Pending` or is never created, and the events say why",
                    "raise the quota, add or free capacity, or widen the address range", None,
                    "fewer_endpoints queue_grows"),
    # Control plane
    "etcd_unhealthy": ("etcd is slow or has no quorum", "`etcdctl endpoint status`; leader changes in its log",
                       "restore quorum; give it a disk of its own", None, "apiserver_down"),
    "apiserver_down": ("The API server is down or overloaded", "`kubectl get --raw='/readyz?verbose'`",
                       "stop the client that floods it; then bring it back", None,
                       "controllers_stop dns_down errors"),
    "controllers_stop": ("Reconciliation stops", "a stale `renewTime` on the controller manager's Lease",
                         "find why it cannot reach the API server, and restart it", None, "fewer_endpoints"),
    "dns_down": ("Cluster DNS is down", "`nslookup kubernetes.default` fails in a Pod",
                 "keep CoreDNS off the control plane nodes, with memory to spare", None, "errors"),
    # Effects
    "slow": ("Requests are slow", "latency up", "a deadline on every request", "errors",
             "timeouts errors queue_grows probe_fail pool_empty"),
    "queue_grows": ("The queue grows", "queue length; `Recv-Q` in `ss -ltn`",
                    "bound the queue and refuse when it is full", "errors", "mem_growth timeouts"),
    "mem_growth": ("Memory grows with the backlog", "`anon` follows queue length",
                   "bound the queue", "errors", "oom node_mem_pressure etcd_unhealthy"),
    "pool_empty": ("Connection pool empty", "callers wait for a connection while the count in use sits at the maximum",
                   "a deadline for getting a connection, and a pool for each kind of caller", "errors",
                   "timeouts errors"),
    "timeouts": ("Calls time out", "timeout errors in the callers", "pass the deadline down and drop abandoned work",
                 None, "retries errors"),
    "connect_fail": ("Connections fail", "refused, reset or timed out at connect", "reuse connections and back off",
                     None, "errors probe_fail"),
    "errors": ("Errors", "5xx rate, by the layer that wrote the response", "fail fast, with a fallback",
               None, "retries disk_fill"),
    "write_errors": ("Writes fail", "`No space left on device`", "free space, then check for damaged data",
                     None, "errors probe_fail"),
    "fork_fail": ("`fork` fails", "`Resource temporarily unavailable`", "find the leak before raising the limit",
                  None, "probe_fail errors"),
    "retries": ("Retries", "requests at a dependency far above those at the front door",
                "retry at one layer, with backoff, jitter and a budget", "errors", "overload dns_loss"),
    "overload": ("Overload", "offered load above capacity; useful work falling",
                 "shed load at the entrance; let the queue drain, then readmit slowly", "errors",
                 "slow errors cpu_contention conntrack_full port_exhaustion"),
    "probe_fail": ("Probes fail", "`Unhealthy` in `kubectl describe pod`",
                   "loosen the liveness probe, so that slow is not treated as dead", None,
                   "fewer_endpoints restart"),
    "restart": ("Containers restart", "restart count; `lastState`", "read `logs --previous` and stop what kills it",
                None, "fewer_endpoints cold_start etcd_unhealthy dns_down"),
    "cold_start": ("Cold starts", "new Pods slow only at first", "a startup probe; bring replicas back gradually",
                   None, "slow"),
    "oom": ("OOM kill", "`OOMKilled`; `oom_kill` in `memory.events`", "raise the memory limit",
            "node_mem_pressure", "restart"),
    "fewer_endpoints": ("Fewer ready replicas", "the Service's EndpointSlices",
                        "add replicas, or shed load until the others return", "node_mem_pressure", "overload errors"),
    "node_mem_pressure": ("Node short of memory", "`MemoryPressure` in the node's conditions",
                          "set memory requests to real use", None, "eviction node_loss"),
    "node_disk_pressure": ("Node short of disk", "`DiskPressure` in the node's conditions",
                           "clear images and logs; set ephemeral storage limits", None, "eviction"),
    "eviction": ("Pods are evicted", "`Evicted` in the events", "fix the node's pressure first", None,
                 "reschedule fewer_endpoints"),
    "reschedule": ("Pods move to other nodes", "new Pods on the surviving nodes",
                   "keep spare capacity; spread replicas", None, "cold_start node_mem_pressure"),
}

# What can be seen from outside, before running any check.
TAGS = {
    "Requests": {
        "slow": "Requests are slow",
        "steps": "Delays come in steps of seconds",
        "large": "Only large requests hang",
        "timeout": "Calls time out",
        "connect": "Connections are refused or reset",
        "errors": "Errors or 5xx responses",
        "tls": "Certificate errors",
        "denied": "401 or 403 responses",
        "permission": "Permission denied",
    },
    "Control plane": {
        "api": "kubectl or the API fails",
        "stuck": "Changes and scheduled jobs take no effect",
        "names": "Names do not resolve",
    },
    "Pods and nodes": {
        "restarts": "Containers keep restarting",
        "oomkilled": "Something says OOMKilled",
        "unready": "Pods are not ready",
        "new": "Pods were just created or moved",
        "evicted": "Pods are Evicted",
        "node_down": "A node is NotReady",
        "pressure": "A node reports pressure",
    },
    "Resources": {
        "cpu_high": "CPU is busy",
        "cpu_low": "Slow although CPU use looks low",
        "memory": "Memory is climbing",
        "disk": "Disk is full or writes fail",
        "fork": "Processes or threads will not start",
        "backlog": "A backlog is growing",
        "pending": "Pods stay Pending or are not created",
    },
    "History": {
        "deploy": "Began with a deploy or a change",
        "traffic": "Began with more traffic",
        "gradual": "Built up over hours or days",
        "amplified": "A dependency gets far more calls than the front door",
        "persists": "Still broken after the trigger ended",
    },
}

SIGNS = {node: tags.split() for node, tags in {
    "cpu_limit": "slow cpu_low",
    "cpu_contention": "slow cpu_high",
    "mem_reclaim": "slow cpu_low memory",
    "slow_disk": "slow cpu_low disk",
    "slow_dependency": "slow timeout cpu_low",
    "dns_loss": "slow steps timeout",
    "packet_loss": "slow steps",
    "lock_or_gc": "slow cpu_high memory",
    "mem_leak": "memory gradual oomkilled restarts",
    "disk_fill": "disk gradual",
    "pid_leak": "fork gradual",
    "fd_leak": "connect gradual",
    "conntrack_full": "connect timeout traffic",
    "port_exhaustion": "connect traffic",
    "node_loss": "node_down unready new",
    "bad_rollout": "errors deploy unready",
    "cert_expiry": "tls errors",
    "account_refused": "permission denied stuck",
    "wrong_key": "denied errors",
    "mtu_mismatch": "large timeout",
    "traffic_spike": "traffic slow cpu_high",
    "no_capacity": "pending unready",
    "etcd_unhealthy": "api slow",
    "apiserver_down": "api",
    "controllers_stop": "stuck",
    "dns_down": "names errors",
    "slow": "slow",
    "queue_grows": "slow backlog",
    "mem_growth": "memory backlog",
    "pool_empty": "timeout errors cpu_low",
    "timeouts": "timeout",
    "connect_fail": "connect",
    "errors": "errors",
    "write_errors": "disk errors",
    "fork_fail": "fork",
    "retries": "amplified timeout errors",
    "overload": "slow cpu_high persists amplified",
    "probe_fail": "unready",
    "restart": "restarts",
    "cold_start": "new slow",
    "oom": "oomkilled restarts",
    "fewer_endpoints": "unready errors",
    "node_mem_pressure": "pressure memory",
    "node_disk_pressure": "pressure disk",
    "eviction": "evicted",
    "reschedule": "new evicted",
}.items()}

# Rooms with causes of their own that can also be where the trouble starts.
ALSO_ROOT = {"disk_fill", "node_loss", "dns_loss", "cpu_contention", "conntrack_full", "port_exhaustion"}

GRAPH = {node: row[4].split() for node, row in NODES.items()}
CAUSED_BY = {node: [a for a in GRAPH if node in GRAPH[a]] for node in GRAPH}


def loops(graph=GRAPH):
    """Every simple cycle, once, starting at its first node by name."""
    found = []

    def walk(path):
        for after in graph[path[-1]]:
            if after == path[0]:
                found.append(path)
            elif after > path[0] and after not in path:
                walk(path + [after])

    for node in graph:
        walk([node])
    return found


def fewest_cuts():
    """A smallest set of nodes that lies on every loop."""
    cycles = loops()
    on_a_loop = sorted({node for cycle in cycles for node in cycle})
    return next(list(cut) for size in range(len(on_a_loop) + 1)
                for cut in combinations(on_a_loop, size)
                if all(set(cut) & set(cycle) for cycle in cycles))


def anchor(node):
    title = NODES[node][0].lower()
    return "".join(c for c in title if c.isalnum() or c in "_- ").replace(" ", "-")


def link(node):
    return f"[{NODES[node][0].replace('`', '')}](#{anchor(node)})"


def checks(node):
    """The commands that sort this room's causes, the most telling first."""
    found = {}
    for cause in CAUSED_BY[node]:
        key, answer = evidence(cause, node)
        found.setdefault(key, []).append((answer, cause))
    # A cause on a loop is asked about first, since that is what has to be cut
    # first; then commands before the reader's own metrics, the most telling first.
    looped = {n for cycle in loops() for n in cycle}
    return sorted(found.items(), key=lambda item: (not any(cause in looped for _, cause in item[1]),
                                                   item[0] in OWN, -len(item[1])))


# The chapter that explains the mechanism behind a room.
CHAPTERS = {
    "cpu.md": "cpu_limit cpu_contention", "memory.md": "mem_reclaim mem_leak mem_growth oom lock_or_gc",
    "storage.md": "slow_disk etcd_unhealthy", "disk_full.md": "disk_fill write_errors",
    "pids.md": "pid_leak fork_fail", "dns.md": "dns_loss dns_down", "packet_loss.md": "packet_loss",
    "services.md": "conntrack_full fewer_endpoints", "tcp.md": "port_exhaustion fd_leak queue_grows",
    "leases.md": "node_loss", "rollouts.md": "bad_rollout probe_fail", "tls.md": "cert_expiry",
    "mtu.md": "mtu_mismatch", "retries.md": "slow_dependency timeouts retries overload traffic_spike pool_empty",
    "connections.md": "connect_fail", "http_errors.md": "errors", "restarts.md": "restart cold_start",
    "eviction.md": "node_mem_pressure node_disk_pressure eviction", "scheduling.md": "reschedule no_capacity",
    "watches.md": "apiserver_down", "api_requests.md": "account_refused wrong_key", "reconciliation.md": "controllers_stop", "pressure.md": "slow",
    "runqueue.md": "", "qos.md": "",
}
CHAPTER = {node: page for page, nodes in CHAPTERS.items() for node in nodes.split()}


def command(key):
    """One code block: on Linux, then in Kubernetes."""
    linux, kube = COMMANDS[key]
    where = ""
    if isinstance(kube, tuple):
        where, kube = ", " + kube[0], kube[1]
    lines = ["   ```sh"]
    if linux == kube:
        lines += ["   # Linux, with or without Kubernetes", f"   {linux}"]
    else:
        if linux:
            lines += ["   # Linux", f"   {linux}"]
        lines += [f"   # Kubernetes{where}" + ("" if linux else " only"), f"   {kube}"]
    return lines + ["   ```"]


def upstream(node):
    """Every room that can lead to this one."""
    found, frontier = set(), [node]
    while frontier:
        for cause in CAUSED_BY[frontier.pop()]:
            if cause not in found:
                found.add(cause)
                frontier.append(cause)
    return found


def jumps(node, key):
    """Deeper rooms that a command run here already gives away."""
    skipped = upstream(node) - set(CAUSED_BY[node]) - {node}
    return [(answer, deep) for k, answer, deep in SIGNATURES if k == key and deep in skipped]


def own_check(node):
    """The check that confirms a root cause, and only then the verdict. A reader
    the picker sent straight here has run nothing yet."""
    key, answer = CAUSE[node]
    lines = ["", "**Check it.** If the room before sent you here, you have done this. "
                 "If you came from the picker,"]
    if key in OWN:
        lines[-1] += f" look in your own metrics: {OWN[key]}."
        lines += [""]
    else:
        lines[-1] += " run:"
        lines += ["", *command(key), ""]
    return lines + [f"- {answer}: **you have reached a root cause.**",
                    "- If not, this is the wrong room: go back, or [tick what you see](#where-are-you)."]


def room(node, in_loop):
    title, check, fix, risk, _ = NODES[node]
    lines = [f"## {title}", "", f"**Confirm:** {check}.", ""]
    if CAUSED_BY[node]:
        lines += ["**Why is this happening?** Run these in order, and follow the first answer that fits. Causes that can feed themselves come first.", ""]
        for number, (key, answers) in enumerate(checks(node), 1):
            if key in OWN:
                lines += [f"{number}. In your own metrics: {OWN[key]}."]
            else:
                lines += [f"{number}. Run:", "", *command(key), ""]
            lines += [f"   - {answer}: {link(cause)}" for answer, cause in answers]
            lines += [f"   - **skip ahead:** {answer}: {link(deep)}" for answer, deep in jumps(node, key)]
        if node in ALSO_ROOT:
            lines += ["", "If none of these fits, the trouble may start here.", *own_check(node)]
    else:
        lines += own_check(node)[1:]
    lines += ["", f"**Cut here:** {fix}."]
    if risk:
        lines += [f"**It can backfire:** watch for {link(risk)}."]
    if node in WITHOUT:
        lines += ["", f"**Without Kubernetes:** {WITHOUT[node]}"]
    lines += ["", f"**The mechanism:** [the chapter]({CHAPTER[node]})."]
    if node in in_loop:
        lines += ["", "*This is on a feedback loop. Removing what started it may not stop it.*"]
    return "\n".join(lines) + "\n"


def finder():
    """Step one: tick what you see. doc/demo/runbook.js ranks the rooms."""
    rooms = [[anchor(node), NODES[node][0].replace("`", ""), SIGNS[node], bool(CAUSED_BY[node])]
             for node in GRAPH]
    lines = ['<div id="finder">']
    for group, tags in TAGS.items():
        lines += [f"<fieldset><legend>{group}</legend>"]
        lines += [f'<label><input type="checkbox" value="{tag}"> {label}</label>' for tag, label in tags.items()]
        lines += ["</fieldset>"]
    lines += ['<button type="button">Clear</button>', '<div aria-live="polite"></div>',
              f'<script type="application/json">{json.dumps(rooms)}</script>', "</div>"]
    return "\n".join(lines)


def page():
    in_loop = {node for cycle in loops() for node in cycle}
    symptoms = [node for node in GRAPH if CAUSED_BY[node]]
    head = f"""# Runbook: choose your own outage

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

{finder()}

Without the picker, start from the nearest symptom:

{", ".join(link(node) for node in symptoms)}.

## Before you fix anything

A chain that has closed into a loop holds itself up. Cut the loop first, then
remove the cause. The graph as drawn has {len(loops())} loops, and cutting at
{len(fewest_cuts())} places breaks all of them; a real system may have others:
{", ".join(link(node) for node in fewest_cuts())}.
"""
    tail = """## Change one thing

Pick a fix marked as able to backfire, follow where it leads, and see whether
you come back to the room you left.
"""
    return "\n".join([head] + [room(node, in_loop) for node in GRAPH] + [tail])


if __name__ == "__main__":
    print(page(), end="")
