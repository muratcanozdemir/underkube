apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: two}
spec:
  containers:
  - {name: web, image: underkube-lab, imagePullPolicy: Never, command: [python3, -m, http.server, "8080"]}
  - {name: sidecar, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
YAML
k wait pod/two --for=condition=Ready --timeout=120s >/dev/null
show='for n in net ipc uts pid mnt cgroup; do printf "%-7s %s\n" $n $(readlink /proc/self/ns/$n); done'
k exec two -c web -- sh -c "$show" >/tmp/uk-web
k exec two -c sidecar -- sh -c "$show" >/tmp/uk-side
echo 'namespace  web                  sidecar'
paste /tmp/uk-web /tmp/uk-side | awk '{printf "%-10s %-20s %s%s\n", $1, $2, $4, ($2==$4 ? "   shared" : "")}'
rm /tmp/uk-web /tmp/uk-side
echo
echo 'sidecar asks 127.0.0.1:8080:'
k exec two -c sidecar -- python3 -c 'import urllib.request; print(urllib.request.urlopen("http://127.0.0.1:8080").status)'
echo
echo 'on the node, the process that holds the namespaces:'
node ps -eo pid,comm | grep -c ' pause$' | sed 's/^/pause processes: /'
