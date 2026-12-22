k create cm app --from-literal=app.conf=level=info --save-config >/dev/null
apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: reader}
spec:
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sleep, "3600"]
    env: [{name: LEVEL, valueFrom: {configMapKeyRef: {name: app, key: app.conf}}}]
    volumeMounts:
    - {name: app, mountPath: /etc/whole}
    - {name: app, mountPath: /etc/single.conf, subPath: app.conf}
  volumes: [{name: app, configMap: {name: app}}]
YAML
k wait pod/reader --for=condition=Ready --timeout=120s >/dev/null
show() { k exec reader -- sh -c 'echo "directory: $(cat /etc/whole/app.conf)   subPath: $(cat /etc/single.conf)   env: $LEVEL"'; }
show
k create cm app --from-literal=app.conf=level=debug --dry-run=client -o yaml | apply
start=$(date +%s)
until k exec reader -- grep -q debug /etc/whole/app.conf 2>/dev/null; do
	[ $(($(date +%s) - start)) -lt 300 ] || { echo 'the volume did not change in 300 s' >&2; exit 1; }
	sleep 2
done
echo "(the kubelet took $(($(date +%s) - start)) s)"
show
k exec reader -- ls -la /etc/whole | awk 'NR>3 {print $9, $10, $11}'
