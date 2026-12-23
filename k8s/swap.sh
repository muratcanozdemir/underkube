# Let Burstable Pods swap. This edits the kubelet's configuration on the node,
# restarts the kubelet, and puts it all back. The node needs swap: it has the
# swap of your machine.
[ "$(node awk '/^SwapTotal/ {print $2}' /proc/meminfo)" -gt 0 ] || { echo 'this machine has no swap'; exit 1; }
config=/var/lib/kubelet/config.yaml
restart() {
	node systemctl restart kubelet
	sleep 5
	kubectl wait node underkube-control-plane --for=condition=Ready --timeout=120s >/dev/null
}
node cp $config $config.underkube
trap 'node mv $config.underkube $config; restart' EXIT
node sh -c "sed -i '/^memorySwap:/,/^[^ ]/{/^memorySwap:/d;/^ /d}; /^failSwapOn:/d' $config
printf 'failSwapOn: false\nmemorySwap:\n  swapBehavior: LimitedSwap\n' >>$config"
restart

pod() { # name resources
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $1}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"], resources: $2}
YAML
}
pod besteffort '{}'
pod burstable '{requests: {memory: 256Mi}, limits: {memory: 288Mi}}'
pod equal '{requests: {memory: 288Mi}, limits: {memory: 288Mi}}'
pod guaranteed '{requests: {cpu: 100m, memory: 288Mi}, limits: {cpu: 100m, memory: 288Mi}}'
k wait pod --all --for=condition=Ready --timeout=120s >/dev/null

for p in besteffort burstable equal guaranteed; do
	echo "$p $(k get pod $p -o jsonpath='{.status.qosClass}') memory.swap.max=$(($(k exec $p -- cat /sys/fs/cgroup/memory.swap.max) >> 20))MiB"
done
echo
node awk '/^MemTotal/ {m=$2} /^SwapTotal/ {s=$2} END {printf "256 MiB requested x (%d MiB of swap / %d MiB of memory) = %d MiB\n", s/1024, m/1024, 256*s/m}' /proc/meminfo

fill='
held = bytearray(b"x") * (304 << 20)
g = "/sys/fs/cgroup/memory."
print("holding 304 MiB; in swap:", int(open(g + "swap.current").read()) >> 20, "MiB")'
for p in burstable equal; do
	echo
	echo "== $p: touch 304 MiB under a 288 MiB limit =="
	k exec $p -- python3 -c "$fill" 2>&1 || true
done

echo
echo '== resize a container that may swap: its limit, then its request =='
for change in '{"limits":{"memory":"384Mi"}}' '{"requests":{"memory":"300Mi"}}'; do
	k patch pod burstable --subresource resize -p "{\"spec\":{\"containers\":[{\"name\":\"c\",\"resources\":$change}]}}"
	sleep 8
	k get pod burstable -o jsonpath='applied: {.status.containerStatuses[0].resources}{"\n"}{range .status.conditions[?(@.type=="PodResizePending")]}{.type} {.reason}: {.message}{"\n"}{end}'
done
