# How long does a throttled container wait for a CPU? Measured from the node, by
# a privileged Pod, without touching the one that is measured.
apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: limited}
spec:
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sleep, "3600"]
    resources: {limits: {cpu: 200m}}
---
apiVersion: v1
kind: Pod
metadata: {name: probe}
spec:
  hostPID: true
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sh, -c, "mount -t bpf bpf /sys/fs/bpf && mount -t tracefs tracefs /sys/kernel/tracing; sleep 3600"]
    securityContext: {privileged: true}
YAML
k wait pod limited probe --for=condition=Ready --timeout=120s >/dev/null
k exec probe -- python3 /bpf/load.py load /bpf/runqlat.o /sys/fs/bpf/runqlat
k exec limited -- python3 -c '
import time
open("/proc/self/comm", "w").write("victim")
start, used = time.monotonic(), time.process_time()  # not counting how Python started
while time.process_time() - used < 0.5: pass
print(f"0.5 CPU-seconds of work took {time.monotonic() - start:.1f} s")'
echo '== seen from the node =='
k exec probe -- python3 /bpf/load.py show /sys/fs/bpf/runqlat
k exec probe -- python3 /bpf/load.py forget /sys/fs/bpf/runqlat
echo '== seen from the cgroup =='
k exec limited -- grep -E '^nr_(periods|throttled)' /sys/fs/cgroup/cpu.stat
