apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: default}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
---
apiVersion: v1
kind: Pod
metadata: {name: hardened}
spec:
  hostUsers: true
  securityContext: {runAsUser: 1000, runAsGroup: 1000, fsGroup: 2000, seccompProfile: {type: RuntimeDefault}}
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sleep, "3600"]
    securityContext: {allowPrivilegeEscalation: false, readOnlyRootFilesystem: true, capabilities: {drop: [ALL]}}
    volumeMounts: [{name: data, mountPath: /data}]
  volumes: [{name: data, emptyDir: {}}]
YAML
k wait pod --all --for=condition=Ready --timeout=120s >/dev/null
for p in default hardened; do
	echo "== $p =="
	k exec $p -- sh -c 'id; grep -E "^(CapEff|NoNewPrivs|Seccomp):" /proc/self/status; touch /x 2>&1 || true'
done
echo
k exec hardened -- ls -ld /data
