apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: client}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
YAML
k wait pod/client --for=condition=Ready --timeout=120s >/dev/null
echo '$ cat /etc/resolv.conf'
k exec client -- cat /etc/resolv.conf
# Turn on CoreDNS's query log for the experiment, and put its configuration back.
saved=$(mktemp) logging=$(mktemp)
kubectl -n kube-system get cm coredns -o jsonpath='{.data.Corefile}' >"$saved"
sed 's/^\.:53 {$/.:53 {\n    log/' "$saved" >"$logging"
corefile() {
	kubectl -n kube-system create cm coredns --from-file=Corefile="$1" --dry-run=client -o yaml |
		kubectl replace -f - >/dev/null
	kubectl -n kube-system rollout restart deploy/coredns >/dev/null
	kubectl -n kube-system rollout status deploy/coredns --timeout=120s >/dev/null
}
trap 'corefile "$saved"' EXIT
corefile "$logging"
sleep 5
k exec client -- python3 -c 'import socket
try: socket.getaddrinfo("nope.example.com", 80, socket.AF_INET)
except OSError as e: print("\nlookup of nope.example.com:", e.strerror)'
sleep 2
echo
echo 'what CoreDNS was asked:'
kubectl -n kube-system logs -l k8s-app=kube-dns --tail=200 --timestamps --prefix=false | grep 'nope' | sort | sed -E 's/.*"(A|AAAA) IN ([^ ]+) .*" (\w+).*/\1  \2  \3/'
corefile "$saved"
trap - EXIT
rm "$saved" "$logging"
