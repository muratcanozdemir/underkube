apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: grow}
spec:
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [python3, -c, "held = bytearray(b'x') * (40 << 20)\nimport signal, sys\nsignal.signal(signal.SIGTERM, lambda *a: sys.exit(0))\nsignal.pause()"]
    resources: {requests: {cpu: 100m, memory: 64Mi}, limits: {cpu: 200m, memory: 128Mi}}
YAML
until_jsonpath pod/grow '{.status.containerStatuses[0].ready}' true
show() {
	k exec grow -- sh -c 'cd /sys/fs/cgroup; for f in cpu.max cpu.weight memory.max; do printf "%-14s %s\n" $f "$(cat $f)"; done'
	k get pod grow -o jsonpath='restarts      {.status.containerStatuses[0].restartCount}{"\n"}qosClass      {.status.qosClass}{"\n"}'
}
resize() { k patch pod grow --subresource resize -p "{\"spec\":{\"containers\":[{\"name\":\"c\",\"resources\":$1}]}}"; }

echo '== as created =='
show
echo
echo '== resize the running container =='
resize '{"requests":{"cpu":"250m"},"limits":{"cpu":"500m","memory":"256Mi"}}'
until_jsonpath pod/grow '{.status.containerStatuses[0].resources.limits.cpu}' 500m
sleep 2
show
echo
echo '== ask for a memory limit below what it holds =='
resize '{"requests":{"memory":"16Mi"},"limits":{"memory":"16Mi"}}'
# The kubelet tries again and again; wait until it says why it has not.
why='{.status.conditions[?(@.type=="PodResizeInProgress")].message}'
for i in $(seq 60); do k get pod grow -o jsonpath="$why" | grep -q 'usage ([1-9]' && break; sleep 2; done
show
k get pod grow -o jsonpath='{range .status.conditions[?(@.type=="PodResizeInProgress")]}{.type} {.reason}: {.message}{"\n"}{end}' | fold -s -w 90
echo
echo '== ask for more CPU than the node has =='
resize '{"requests":{"cpu":"1000"},"limits":{"cpu":"2000"}}' 2>&1 | fold -s -w 90
echo
echo '== ask for all of it, when other Pods have some =='
all=$(kubectl get node underkube-control-plane -o jsonpath='{.status.allocatable.cpu}')
resize "{\"requests\":{\"cpu\":\"$all\"},\"limits\":{\"cpu\":\"$((all + 1))\"}}"
sleep 5
k get pod grow -o jsonpath='{range .status.conditions[?(@.type=="PodResizePending")]}{.type} {.reason}:{"\n"}{.message}{"\n"}{end}'
echo "spec asks     $(k get pod grow -o jsonpath='{.spec.containers[0].resources.requests.cpu}') CPUs"
echo "node applies  $(k get pod grow -o jsonpath='{.status.containerStatuses[0].resources.requests.cpu}')"
