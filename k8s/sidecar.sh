# Two Pods with a helper beside the application: one as an ordinary container,
# one as a sidecar (an init container that is restarted always). Each program
# writes to a file on the node when it starts and when it is told to stop.
log=/var/tmp/uk-order
node rm -f $log
program='import os, signal, sys, time
def say(what):
    with open("/log/uk-order", "a") as f: print(os.environ["WHO"], what, file=f)
def stop(*a):
    say("got SIGTERM")
    time.sleep(int(os.environ["DRAIN"]))
    say("exits")
    sys.exit(0)
signal.signal(signal.SIGTERM, stop)
say("starts")
signal.pause()'
container() { # name seconds-to-finish
	printf '{name: %s, image: underkube-lab, imagePullPolicy: Never, command: [python3, -c, %s], env: [{name: WHO, value: %s}, {name: DRAIN, value: "%s"}], volumeMounts: [{name: log, mountPath: /log}]' \
		"$1" "$(printf '%s' "$program" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))')" "$1" "$2"
}
for kind in ordinary sidecar; do
	case $kind in
	ordinary) containers="containers: [$(container app 3)}, $(container proxy 0)}]" ;;
	sidecar) containers="initContainers: [$(container proxy 0), restartPolicy: Always}]
  containers: [$(container app 3)}]" ;;
	esac
	node rm -f $log
	apply <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $kind}
spec:
  volumes: [{name: log, hostPath: {path: /var/tmp}}]
  $containers
YAML
	k wait pod/$kind --for=condition=Ready --timeout=120s >/dev/null
	sleep 2
	echo "== $kind =="
	k get pod $kind --no-headers | awk '{print "ready " $2}'
	k delete pod $kind >/dev/null
	node cat $log
done
node rm -f $log
