# Which Pod does a node short of memory give up? This raises the kubelet's
# eviction threshold on the node to just above what is free, so that the node is
# short without having to be filled. It puts the configuration back afterwards.
config=/var/lib/kubelet/config.yaml
restart() {
	node systemctl restart kubelet
	sleep 5
	kubectl wait node underkube-control-plane --for=condition=Ready --timeout=120s >/dev/null
}
condition() { kubectl get node underkube-control-plane -o jsonpath='{.status.conditions[?(@.type=="MemoryPressure")].status}'; }

pod() { # name request MiB-held
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $1}
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [python3, -c, "import signal\nheld = bytearray(b'x') * ($3 << 20)\nopen('/tmp/held', 'w')\nsignal.pause()"]
    resources: {requests: {memory: $2}}
YAML
	until k exec $1 -- test -e /tmp/held 2>/dev/null; do sleep 1; done
}
# The big one asked for what it uses. The small one asked for almost nothing.
pod big-but-honest 500Mi 400
pod small-and-greedy 16Mi 300
for p in big-but-honest small-and-greedy; do
	echo "$p: asked $(k get pod $p -o jsonpath='{.spec.containers[0].resources.requests.memory}'), holds $(($(k exec $p -- cat /sys/fs/cgroup/memory.current) >> 20)) MiB"
done

# Give the kubelet's figures time to take both in.
sleep 20
free=$(kubectl get --raw /api/v1/nodes/underkube-control-plane/proxy/stats/summary |
	python3 -c 'import json, sys; print(json.load(sys.stdin)["node"]["memory"]["availableBytes"] >> 20)')
node cp $config $config.underkube
trap 'node mv $config.underkube $config; restart' EXIT
node sh -c "sed -i '/^evictionHard:/,/^[^ ]/{/^evictionHard:/d;/^ /d}' $config
printf 'evictionHard:\n  memory.available: $((free + 100))Mi\n' >>$config"
echo
echo '== the threshold is now 100 MiB above what is free =='
restart

i=0
until [ "$(k get pod small-and-greedy -o jsonpath='{.status.reason}')" = Evicted ]; do
	i=$((i + 1)); [ $i -lt 60 ] || { echo 'nothing was evicted in 120 s' >&2; exit 1; }
	sleep 2
done
sleep 15
echo "node condition MemoryPressure: $(condition)"
k get pods -o jsonpath='{range .items[*]}{.metadata.name}: {.status.phase} {.status.reason}{"\n"}{end}'
k get pod small-and-greedy -o jsonpath='{.status.message}{"\n"}' | sed 's/\. /.\n/g'
