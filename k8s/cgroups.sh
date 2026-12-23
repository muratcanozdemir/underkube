for q in besteffort burstable guaranteed; do
	case $q in
	besteffort) r='{}' ;;
	burstable) r='{requests: {cpu: 250m, memory: 64Mi}, limits: {cpu: 500m, memory: 128Mi}}' ;;
	guaranteed) r='{requests: {cpu: 250m, memory: 64Mi}, limits: {cpu: 250m, memory: 64Mi}}' ;;
	esac
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $q}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"], resources: $r}
YAML
done
k wait pod --all --for=condition=Ready --timeout=120s >/dev/null
for q in besteffort burstable guaranteed; do
	echo "== $q: $(k get pod $q -o jsonpath='{.status.qosClass}') =="
	k exec $q -- sh -c 'cd /sys/fs/cgroup; for f in cpu.max cpu.weight memory.max memory.swap.max memory.oom.group; do printf "%-18s %s\n" $f "$(cat $f)"; done; printf "%-18s %s\n" oom_score_adj "$(cat /proc/1/oom_score_adj)"'
done
