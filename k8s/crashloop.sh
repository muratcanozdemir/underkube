apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: crash}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sh, -c, "echo 'cannot open config'; exit 1"]}
YAML
# Wait for a back-off after the second restart or a later one: the kubelet does not
# report every one. Read the Pod once for both the test and the printing.
snapshot() { k get pod crash -o jsonpath='restarts={.status.containerStatuses[0].restartCount} waiting={.status.containerStatuses[0].state.waiting.reason}{"\n"}last exit={.status.containerStatuses[0].lastState.terminated.exitCode}{"\n"}{.status.containerStatuses[0].state.waiting.message}{"\n"}'; }
start=$(date +%s)
until state=$(snapshot) && printf '%s\n' "$state" | grep -Eq '^restarts=([2-9]|[1-9][0-9]+) waiting=CrashLoopBackOff$'; do
	[ $(($(date +%s) - start)) -lt 400 ] || { printf 'no second restart and back-off in 400 s:\n%s\n' "$state" >&2; exit 1; }
	sleep 1
done
printf '%s\n' "$state" | sed -E 's/_underkube\([^)]*\)//'
echo '$ kubectl logs crash'
k logs crash
