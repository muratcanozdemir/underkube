# Principles

1. **An abstraction does not remove the mechanism.** A claim still ends in a
   filesystem or a block device; a Service still ends in packets rewritten.
2. **Limits are enforcement, not guarantees.** A [CPU limit](cpu.md) promises
   no CPU; a [memory request](qos.md) does not protect from every OOM kill.
3. **Failures cross layers.** The [symptom](retries.md) is often several
   mechanisms away from the cause.
4. **Observe along the path the work takes.** Pod events cannot show a dropped
   packet.
5. **Desired and observed state differ,** and nothing promises that they will
   [meet](reconciliation.md).
6. **Most Kubernetes failures are not special to Kubernetes.** They are Linux,
   network, storage, distributed-systems or application failures, seen through
   Kubernetes.
