apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: hog}
spec:
  containers:
  - name: hog
    image: underkube-lab
    imagePullPolicy: Never
    command: [python3, -c, "held=[]\nwhile True: held.append(bytearray(b'x')*(1<<20))"]
    resources: {requests: {memory: 32Mi}, limits: {memory: 64Mi}}
  - name: bystander
    image: underkube-lab
    imagePullPolicy: Never
    command: [sleep, "3600"]
YAML
# The runtime does not always catch the kill, and then says only Error. The
# container is started again and killed again, so wait for one that it caught.
until_jsonpath pod/hog '{.status.containerStatuses[1].lastState.terminated.reason}' OOMKilled
echo '$ kubectl get pod hog -o jsonpath=...'
k get pod hog -o jsonpath='{range .status.containerStatuses[*]}{.name}: restarts={.restartCount} lastState={.lastState.terminated.reason} exit={.lastState.terminated.exitCode}{"\n"}{end}'
