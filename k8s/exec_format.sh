# The same file as the Pod's command. An init container makes it, from the
# image's own /bin/true, so that no second image has to be built.
apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: foreign}
spec:
  volumes: [{name: work, emptyDir: {}}]
  initContainers:
  - name: make
    image: underkube-lab
    imagePullPolicy: Never
    command: [sh, -c, 'cp /bin/true /work/foreign; m="\267"; [ $(uname -m) != aarch64 ] || m="\076"; printf "$m" | dd of=/work/foreign bs=1 seek=18 conv=notrunc status=none']
    volumeMounts: [{name: work, mountPath: /work}]
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [/work/foreign]
    volumeMounts: [{name: work, mountPath: /work}]
YAML
until_jsonpath pod/foreign '{.status.containerStatuses[0].state.waiting.reason}' CrashLoopBackOff
k get pod foreign -o jsonpath='last exit={.status.containerStatuses[0].lastState.terminated.exitCode} reason={.status.containerStatuses[0].lastState.terminated.reason}{"\n"}'
echo '$ kubectl logs foreign'
k logs foreign -c c
echo '$ kubectl get node -o jsonpath={..nodeInfo.architecture}'
kubectl get node -o jsonpath='{..nodeInfo.architecture}{"\n"}'
