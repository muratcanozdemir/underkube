for name in deaf polite; do
	case $name in
	deaf) code="import time; time.sleep(3600)" ;;
	polite) code="import signal,sys,time; signal.signal(signal.SIGTERM, lambda *a: sys.exit(0)); time.sleep(3600)" ;;
	esac
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $name}
spec:
  terminationGracePeriodSeconds: 10
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [python3, -c, "$code"]}
YAML
done
k wait pod --all --for=condition=Ready --timeout=120s >/dev/null
for name in deaf polite; do
	start=$(date +%s)
	k delete pod $name >/dev/null
	echo "$name: deleting took $(($(date +%s) - start)) s (grace period 10 s)"
done
