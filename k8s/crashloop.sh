apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: crash}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sh, -c, "echo 'cannot open config'; exit 1"]}
YAML
until [ "$(k get pod crash -o jsonpath='{.status.containerStatuses[0].restartCount}')" -ge 3 ] 2>/dev/null; do sleep 2; done
until_jsonpath pod/crash '{.status.containerStatuses[0].state.waiting.reason}' CrashLoopBackOff
k get pod crash -o jsonpath='restarts={.status.containerStatuses[0].restartCount} waiting={.status.containerStatuses[0].state.waiting.reason}{"\n"}last exit={.status.containerStatuses[0].lastState.terminated.exitCode}{"\n"}{.status.containerStatuses[0].state.waiting.message}{"\n"}' | sed -E 's/_underkube\([^)]*\)//'
echo '$ kubectl logs crash'
k logs crash
