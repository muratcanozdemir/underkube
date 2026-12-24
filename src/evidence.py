"""For every link in the graph: what to run, and what answer picks that link.

Each command is given as plain Linux first, then as the way to reach the same
thing in Kubernetes. Commands that share a key are shown once, so that one run
sorts several causes. $POD, $PID and so on are the reader's to set.
"""

POD = "kubectl exec $POD -- "
NODE, CP = "on the node", "on a control plane node"

CGROUP = "cd /sys/fs/cgroup/$GROUP && grep . *.pressure cpu.stat memory.events pids.events"
SNMP = "grep -E '^(Tcp|Udp):' /proc/net/snmp"
TIMING = "curl -s -o /dev/null -w '%{time_connect} %{time_total}\\n' $URL"
CERT = "openssl s_client -connect $HOST:443 </dev/null 2>/dev/null | openssl x509 -noout -enddate"
KERNEL = "dmesg -T | grep -E 'conntrack|Out of memory|I/O error|blocked for more than'"
STATIC = "crictl ps -a --name 'etcd|kube-apiserver'"


def same(command):
    """The same command on Linux and inside a Pod."""
    return command, POD + command


# key: (on Linux, in Kubernetes); None where there is no such thing.
COMMANDS = {
    "cgroup": (CGROUP, POD + "sh -c 'cd /sys/fs/cgroup && grep . *.pressure cpu.stat memory.events pids.events'"),
    "memstat": ("grep -E '^(anon|file) ' /sys/fs/cgroup/$GROUP/memory.stat",
                POD + "grep -E '^(anon|file) ' /sys/fs/cgroup/memory.stat"),
    "snmp": same(SNMP),
    "sockets": same("cat /proc/net/sockstat"),
    "fds": ("ls /proc/$PID/fd | wc -l; grep 'open files' /proc/$PID/limits",
            POD + "sh -c 'ls /proc/1/fd | wc -l; grep \"open files\" /proc/1/limits'"),
    "df": ("df -h; df -i", POD + "sh -c 'df -h; df -i'"),
    "dns": ("time getent hosts $NAME",
            "time " + POD + "getent hosts kubernetes.default.svc.cluster.local"),
    "timing": same(TIMING),
    "listen": same("ss -ltn"),
    "cert": (CERT, CERT),
    "pool": same("ss -Htn state established dport = :$PORT | wc -l"),
    "resolver": ("systemctl show -p NRestarts -p ActiveEnterTimestamp $RESOLVER",
                 "kubectl -n kube-system get pods -l k8s-app=kube-dns"),
    "logspace": ("du -xah /var/log | sort -h | tail -5",
                 (NODE, "du -ah /var/log/pods | sort -h | tail -5")),
    "resolverudp": ("grep '^Udp:' /proc/net/snmp",
                    ("on the resolver's node", "nsenter -t $(pidof -s coredns) -n grep '^Udp:' /proc/net/snmp")),
    "kubelet": ("cat /proc/pressure/cpu; journalctl -k | grep -E 'soft lockup|blocked for more than'",
                (NODE, "cat /proc/pressure/cpu; journalctl -u kubelet | grep 'PLEG is not healthy' | tail -5")),
    "events": (None, "kubectl get events -n $NS --field-selector type=Warning"),
    "kernel": (KERNEL, (NODE, KERNEL)),
    "logs": ("journalctl -u $UNIT -n 200", "kubectl logs $POD --tail=200"),
    "previous": ("journalctl -k | grep -i 'killed process'", "kubectl describe pod $POD; kubectl logs $POD --previous"),
    "pods": ("systemctl show -p NRestarts -p ActiveEnterTimestamp $UNIT", "kubectl get pods -A -o wide"),
    "describe": (None, "kubectl describe pod $POD"),
    "nodes": ("cat /proc/pressure/memory /proc/pressure/io", "kubectl describe node $NODE"),
    "replicasets": (None, "kubectl get rs -n $NS --sort-by=.metadata.creationTimestamp"),
    "endpoints": (None, "kubectl get endpointslices -n $NS -l kubernetes.io/service-name=$SVC"),
    "coredns": ("systemctl is-active $RESOLVER", "kubectl -n kube-system get pods -l k8s-app=kube-dns"),
    "lease": (None, "kubectl -n kube-system get lease kube-controller-manager -o jsonpath='{.spec.renewTime}'"),
    "readyz": (None, "kubectl get --raw='/readyz?verbose'"),
    "kubeadm": ("openssl x509 -noout -enddate -in $CERT", (CP, "kubeadm certs check-expiration")),
    "static": (None, (CP, STATIC)),
    "etcdlog": ("journalctl -u etcd | grep -E 'took too long|slow fdatasync|leader' | tail",
                (CP, "crictl logs $(crictl ps -a -q --name etcd | head -1) 2>&1 | grep -E 'took too long|slow fdatasync|leader' | tail")),
    "apilog": (None, (CP, "crictl logs $(crictl ps -a -q --name kube-apiserver | head -1) 2>&1 | tail -50")),
}

# No command can answer these for every application.
OWN = {
    "traffic": "requests per second at the front door and at each dependency, against what each can serve",
    "runtime": "the runtime's GC log or a profile",
}

# Signs that mean one thing wherever you are: (key, answer, room). Where a room
# already runs the command, a match jumps past the rooms in between.
SIGNATURES = [
    ("cgroup", "`nr_throttled` rises between two runs", "cpu_limit"),
    ("cgroup", "`max` above 0 in `pids.events`", "pid_leak"),
    ("cgroup", "`oom_kill` rises in `memory.events`", "oom"),
    ("kernel", "`nf_conntrack: table full`", "conntrack_full"),
    ("df", "a filesystem near 100%, in bytes or inodes", "disk_fill"),
    ("cert", "`notAfter` is in the past", "cert_expiry"),
    ("kubeadm", "a certificate has expired", "cert_expiry"),
    ("readyz", "no answer, or a failed check", "apiserver_down"),
    ("lease", "the time printed is more than a minute old", "controllers_stop"),
]

# What Linux alone has in place of a room that Kubernetes adds.
WITHOUT = {
    "bad_rollout": "the same after a package or unit file changes: compare the time of that change with when the trouble began.",
    "eviction": "nothing evicts. The kernel's OOM killer picks a process, or writes fail.",
    "reschedule": "nothing moves the process. A supervisor restarts it where it was, or not at all.",
    "node_mem_pressure": "the condition is the kubelet's. Linux has `/proc/pressure/memory` and the OOM killer.",
    "node_disk_pressure": "the condition is the kubelet's. Linux fails the write.",
    "probe_fail": "a supervisor's watchdog or a load balancer's health check.",
    "restart": "the same, from `Restart=` in a systemd unit.",
    "fewer_endpoints": "a load balancer takes a backend out.",
    "apiserver_down": "there is none. Running processes carry on there too, but nothing replaces them.",
    "controllers_stop": "the nearest thing is a supervisor or configuration management that has stopped.",
    "dns_down": "your resolver is down.",
    "account_refused": "the account is a system user. Compare `id $SERVICE_USER` with `namei -l $FILE`.",
    "no_capacity": "there is no scheduler or quota object. A new process fails to start, or gets no address.",
}

# What a cause looks like, from whichever room you come.
CAUSE = {
    "cpu_limit": ("cgroup", "`nr_throttled` rises between two runs"),
    "cpu_contention": ("cgroup", "`cpu.pressure` is high and `nr_throttled` does not move"),
    "mem_reclaim": ("cgroup", "`memory.pressure` is high, or `high` rises in `memory.events`"),
    "slow_disk": ("cgroup", "`io.pressure` is high"),
    "slow_dependency": ("timing", "with `$URL` on the dependency, most of the total comes after connecting"),
    "dns_loss": ("dns", "some lookups take about 5 s"),
    "packet_loss": ("snmp", "`RetransSegs` climbs between two runs"),
    "lock_or_gc": ("runtime", "long pauses while CPU is not throttled"),
    "mem_leak": ("memstat", "`anon` climbs while the load is steady"),
    "disk_fill": ("df", "a filesystem near 100%, in bytes or inodes"),
    "pid_leak": ("cgroup", "`max` above 0 in `pids.events`"),
    "fd_leak": ("fds", "the count is close to the limit"),
    "conntrack_full": ("kernel", "`nf_conntrack: table full`"),
    "port_exhaustion": ("sockets", "`tw` in the tens of thousands"),
    "node_loss": ("pods", "Pods on one node are `Unknown` or `Terminating`"),
    "bad_rollout": ("replicasets", "a new ReplicaSet from just before it began"),
    "cert_expiry": ("cert", "`notAfter` is in the past"),
    "account_refused": ("logs", "`401`, `403` or `Permission denied` for the service's own account"),
    "wrong_key": ("logs", "`401`, `403` or `invalid API key` from somebody else's service"),
    "mtu_mismatch": ("logs", "large transfers time out while small requests succeed"),
    "traffic_spike": ("traffic", "front door requests rose first"),
    "etcd_unhealthy": ("etcdlog", "`took too long`, `slow fdatasync` or repeated leader changes"),
    "apiserver_down": ("static", "`kube-apiserver` is not `Running`, or keeps restarting"),
    "controllers_stop": ("lease", "the time printed is more than a minute old"),
    "dns_down": ("coredns", "no CoreDNS Pod is ready"),
    "slow": ("timing", "the total is far above its usual value"),
    "queue_grows": ("listen", "`Recv-Q` on the listening socket stays above 0"),
    "mem_growth": ("memstat", "`anon` climbs with the backlog and falls when it drains"),
    "pool_empty": ("pool", "with `$PORT` the dependency's, the count stays at the pool's maximum"),
    "no_capacity": ("events", "`FailedScheduling`, `exceeded quota`, or a sandbox that gets no IP address"),
    "timeouts": ("logs", "`timeout` or `deadline exceeded` on outgoing calls"),
    "connect_fail": ("logs", "`connection refused`, `reset` or `cannot assign requested address`"),
    "errors": ("logs", "5xx or error responses from a dependency"),
    "write_errors": ("logs", "`No space left on device` or `Input/output error`"),
    "fork_fail": ("logs", "`Resource temporarily unavailable`"),
    "retries": ("traffic", "a dependency gets several times the front door's requests"),
    "overload": ("traffic", "offered load is above capacity"),
    "probe_fail": ("describe", "`Unhealthy` events"),
    "restart": ("pods", "`RESTARTS` is rising"),
    "cold_start": ("pods", "the slow Pods are the young ones"),
    "oom": ("previous", "nothing logged at the end, and `describe` says `OOMKilled`"),
    "fewer_endpoints": ("endpoints", "fewer ready addresses than replicas"),
    "node_mem_pressure": ("nodes", "`MemoryPressure` is `True`"),
    "node_disk_pressure": ("nodes", "`DiskPressure` is `True`"),
    "eviction": ("pods", "Pods in `Evicted`"),
    "reschedule": ("pods", "young Pods on the other nodes"),
}

# Where the link needs a sharper question than the cause alone: (cause, effect).
LINK = {
    ("restart", "etcd_unhealthy"): ("static", "`etcd` shows restarts in its `ATTEMPT` column"),
    ("mem_growth", "etcd_unhealthy"): ("kernel", "`Out of memory` naming `etcd`"),
    ("slow_disk", "etcd_unhealthy"): ("etcdlog", "`slow fdatasync`"),
    ("packet_loss", "etcd_unhealthy"): ("etcdlog", "leader changes without `slow fdatasync`"),
    ("node_loss", "apiserver_down"): ("static", "you cannot reach the node, or nothing on it runs"),
    ("bad_rollout", "apiserver_down"): ("apilog", "a flood of requests from something just deployed"),
    ("overload", "cpu_contention"): ("cgroup", "`cpu.pressure` rose after the request rate did"),
    ("cert_expiry", "controllers_stop"): ("kubeadm", "a certificate shows `<invalid>` residual time"),
    ("restart", "cold_start"): ("pods", "the slow Pods have just restarted"),
    ("slow", "errors"): ("timing", "the total is close to the timeout of a proxy or client in front"),
    ("slow", "pool_empty"): ("timing", "requests slowed before the pool filled, and the dependency alone answers as usual"),
    ("restart", "dns_down"): ("resolver", "the resolver's restart count is rising"),
    ("apiserver_down", "dns_down"): ("apilog", "the API server went down before lookups failed"),
    ("errors", "disk_fill"): ("logspace", "the biggest files are logs, and they are full of errors"),
    ("retries", "dns_loss"): ("resolverudp", "`RcvbufErrors` climbs between two runs while callers retry"),
    ("cpu_contention", "node_loss"): ("kubelet", "`some` CPU pressure is high, and the node stalls or `PLEG is not healthy`"),
    ("node_mem_pressure", "node_loss"): ("kernel", "`Out of memory` naming `kubelet` or `containerd`, or tasks `blocked for more than` 120 s"),
}


def evidence(cause, effect):
    return LINK.get((cause, effect), CAUSE[cause])
