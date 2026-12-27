# Summary

[Introduction](introduction.md)

# Start here

- [A method for diagnosis](method.md)
- [Running the experiments](running.md)
- [Symptom index](symptoms.md)

# Processes

- [Signals and exit codes](signals.md)
- [Restarts and CrashLoopBackOff](restarts.md)

# Isolation

- [Namespaces and the Pod](namespaces.md)
- [Capabilities, users and seccomp](security.md)

# Resources

- [Memory and OOMKilled](memory.md)
- [Requests, limits and QoS](qos.md)
- [CPU limits and throttling](cpu.md)
- [Resizing a running container](resize.md)
- [Process ids](pids.md)
- [Pressure, not utilisation](pressure.md)
- [Eviction](eviction.md)

# Filesystems and storage

- [Image layers and the writable layer](overlayfs.md)
- [A full disk](disk_full.md)
- [Mounts, ConfigMaps and subPath](mounts.md)
- [Volumes, durability and remote filesystems](storage.md)

# Networking

- [The Pod network](pod_network.md)
- [A Pod network in eBPF](ebpf.md)
- [MTU](mtu.md)
- [Services are address translation](services.md)
- [Services without kube-proxy](ebpf_services.md)
- [DNS and ndots:5](dns.md)
- [Refused, timed out, reset](connections.md)
- [TCP states and queues](tcp.md)
- [TLS](tls.md)
- [502, 503 and 504](http_errors.md)
- [Service meshes](mesh.md)

# Measuring it yourself

- [Waiting for a CPU](runqueue.md)
- [Lost packets](packet_loss.md)

# The control plane

- [Reconciliation](reconciliation.md)
- [The API server, watches and informers](watches.md)
- [Authentication, authorisation, admission](api_requests.md)
- [Leases and leader election](leases.md)
- [Deletion: owners and finalizers](deletion.md)
- [Probes and rolling updates](rollouts.md)
- [Autoscaling](autoscaling.md)
- [Scheduling](scheduling.md)

# Failure

- [Retries and cascading failure](retries.md)
- [Runbook: choose your own outage](runbook.md)
- [Broken machines](drills.md)
- [Principles](principles.md)

---

[Licences](licenses.md)
