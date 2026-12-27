# Symptom index

| What you see | Look first at | Chapter |
|---|---|---|
| `OOMKilled` | `memory.events`, limit, `memory.stat` | [Memory](memory.md) |
| Exit 137, not `OOMKilled` | who sent `SIGKILL`: probe, grace period | [Signals](signals.md) |
| Deletion takes 30 s | PID 1 and `SIGTERM` | [Signals](signals.md) |
| `CrashLoopBackOff` | `logs --previous`, `lastState` | [Restarts](restarts.md) |
| Limits changed without a restart, or a resize does nothing | `status...resources`, `PodResize*` conditions | [Resizing](resize.md) |
| Pods with the same limits are treated differently when memory is short | QoS class, `oom_score_adj` | [QoS](qos.md) |
| Slow, CPU looks low | `cpu.stat` throttling | [CPU](cpu.md) |
| Restarts under load, probes failing | `cpu.stat` throttling, read twice | [CPU](cpu.md#in-kubernetes-a-limit-that-restarts-pods) |
| Slow, nothing looks busy | `*.pressure` | [Pressure](pressure.md) |
| `fork: Resource temporarily unavailable` | `pids.events` | [Process ids](pids.md) |
| `Evicted` | node conditions, requests | [Eviction](eviction.md) |
| A deleted file does not shrink the image, or written files vanish on restart | upper and lower directories | [Image layers](overlayfs.md) |
| `No space left on device` | `df -i`, deleted open files | [A full disk](disk_full.md) |
| Containers share `localhost` but not files, or a port is already in use | the Pod's namespaces | [Namespaces](namespaces.md) |
| `Operation not permitted` | capabilities, seccomp, security module | [Security](security.md) |
| Config change not seen | `subPath`, environment variable | [Mounts](mounts.md) |
| `FailedMount`, hung I/O | driver, kernel log, `D` state | [Volumes](storage.md) |
| Pods talk on one node and not across nodes | veth, routes, the overlay | [Pod network](pod_network.md) |
| `Connection refused` | listener address and port | [Connections](connections.md) |
| Connection timeout | drops, policy, routes, accept queue | [Connections](connections.md) |
| Large transfers hang | MTU | [MTU](mtu.md) |
| Slow or odd DNS, 5 s delays | `resolv.conf`, `ndots`, lost packets | [DNS](dns.md) |
| Service unreachable, Pods fine | endpoints, rules, conntrack | [Services](services.md) |
| Many `CLOSE_WAIT` | the application's `close` | [TCP](tcp.md) |
| `Cannot assign requested address` | source ports | [TCP](tcp.md) |
| Certificate error | chain, name, clock | [TLS](tls.md) |
| 502, 503, 504 | the proxy's log, endpoints, timeouts | [5xx](http_errors.md) |
| `exec format error` | the file's machine, `uname -m` | [Restarts](restarts.md#a-program-built-for-another-machine) |
| `ImagePullBackOff` | the event's message | [Restarts](restarts.md#imagepullbackoff) |
| `401`, `403`, webhook or policy refusal | identity, RBAC, admission | [Refused requests](api_requests.md) |
| A field nobody wrote | mutating policies and webhooks | [Refused requests](api_requests.md) |
| Helper stops before the application has finished | sidecar or ordinary container | [Signals](signals.md) |
| `cannot allocate all claims` | `ResourceClaim`, `ResourceSlice` | [Scheduling](scheduling.md) |
| `Pending` | `FailedScheduling` reasons, requests | [Scheduling](scheduling.md) |
| Rollout stuck | readiness, ReplicaSets | [Rollouts](rollouts.md) |
| A deleted Pod comes back, or a change is undone | the owning controller | [Reconciliation](reconciliation.md) |
| Replica count lags behind load, or swings | `kubectl describe hpa`, requests | [Autoscaling](autoscaling.md) |
| `the object has been modified` | concurrent writers | [API server](watches.md) |
| `NotReady` node | kubelet, its Lease, pressure | [Leases](leases.md) |
| Stuck `Terminating` | finalizers, kubelet, `D` state | [Deletion](deletion.md) |
| Firewall rule counts nothing, packets still flow | programs on the veth | [eBPF network](ebpf.md) |
| Service works, no rules or conntrack entry | the plugin's maps | [Services in eBPF](ebpf_services.md) |
| Socket's peer is `127.0.0.1`, or all calls from one Pod fail | the sidecar proxy | [Meshes](mesh.md) |
| Slow, far more than the CPU used | run-queue latency | [Waiting for a CPU](runqueue.md) |
| Calls sometimes take 1 s or 3 s, datagrams vanish | retransmissions, drop reasons | [Lost packets](packet_loss.md) |
| Down after the cause is fixed | retries, queues | [Cascades](retries.md) |
| Something is wrong, and not clear where it began | tick what you see | [Runbook](runbook.md) |
