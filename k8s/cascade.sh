# One chain, end to end: a CPU limit that is too low, slow probes, restarts, and
# more load on the replicas that are left. The load is the same all the way
# through; only the limit changes.
app='
import http.server, time
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/work":                      # 40 ms of CPU
            end = time.thread_time() + 0.04
            while time.thread_time() < end: pass
        self.send_response(200); self.end_headers()
    def log_message(self, *a): pass
    def handle(self):
        try: super().handle()
        except OSError: pass                          # the caller gave up
# One request at a time, so that a probe waits its turn like everybody else.
http.server.HTTPServer.request_queue_size = 64
http.server.HTTPServer(("", 8080), H).serve_forever()'

# 12 requests a second, sent on time whether or not the earlier ones are back.
load='
import threading, time, urllib.request
ok = sent = 0
def one():
    global ok
    try:
        urllib.request.urlopen("http://web/work", timeout=1).read(); ok += 1
    except OSError: pass
start = time.time()
while True:
    threading.Thread(target=one, daemon=True).start(); sent += 1
    if sent % 12 == 0: open("/tmp/count", "w").write(f"{ok} {sent}")
    time.sleep(max(0, start + sent / 12 - time.time()))'

apply <<YAML
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: 3
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: c
        image: underkube-lab
        imagePullPolicy: Never
        command: [python3, -c, $(python3 -c 'import json, sys; print(json.dumps(sys.argv[1]))' "$app")]
        resources: {requests: {cpu: 100m}, limits: {cpu: "1"}}
        readinessProbe: {httpGet: {path: /healthz, port: 8080}, periodSeconds: 2, timeoutSeconds: 1, failureThreshold: 2}
        livenessProbe: {httpGet: {path: /healthz, port: 8080}, periodSeconds: 2, timeoutSeconds: 1, failureThreshold: 3}
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec: {selector: {app: web}, ports: [{port: 80, targetPort: 8080}]}
YAML
k rollout status deploy/web --timeout=120s >/dev/null
k run load --image=underkube-lab --image-pull-policy=Never --command -- python3 -c "$load" >/dev/null
k wait pod load --for=condition=Ready --timeout=60s >/dev/null

pods() { k get pod -l app=web -o name; }
count() { k exec load -- cat /tmp/count; }
answered() { # over the next 20 s
	set -- $(count); ok=$1 sent=$2
	sleep 20
	set -- $(count)
	echo "answered within 1 s: $(((100 * ($1 - ok)) / ($2 - sent)))%"
}
ready() { echo "ready replicas: $(k get deploy web -o jsonpath='{.status.readyReplicas}' | grep . || echo 0) of 3"; }
restarts() { k get pod -l app=web -o jsonpath='{range .items[*]}{.status.containerStatuses[0].restartCount}{"\n"}{end}'; }
throttled() { # pod: periods in which it was stopped, of those in the next 3 s
	# A container that restarts under the reader starts a new cgroup, with its
	# counters at nought: then read again.
	for try in $(seq 30); do
		periods $1 && return
		sleep 2
	done
	echo 'cpu.stat could not be read' >&2; return 1
}
periods() {
	stat='cat /sys/fs/cgroup/cpu.stat'
	a=$(k exec $1 -- $stat 2>/dev/null) && sleep 3 && b=$(k exec $1 -- $stat 2>/dev/null) || return 1
	printf '%s\n%s\n' "$a" "$b" | awk '$1 == "nr_periods" {p[++i] = $2} $1 == "nr_throttled" {t[++j] = $2}
		END {if (p[2] <= p[1]) exit 1; printf "cpu.stat: stopped in %d of %d periods\n", t[2] - t[1], p[2] - p[1]}'
}
limit() { # cpus: resize the running containers, without restarting them
	for p in $(pods); do
		k patch $p --subresource resize -p "{\"spec\":{\"containers\":[{\"name\":\"c\",\"resources\":{\"limits\":{\"cpu\":\"$1\"}}}]}}" >/dev/null
	done
}
first() { pods | head -1; }

echo '== limit of 1 CPU, 12 requests a second =='
sleep 5
answered
ready
echo "restarts: $(restarts | awk '{n += $1} END {print n}')"
throttled $(first)

echo
echo '== the same load, limit lowered to 120m in the running containers =='
limit 120m
sleep 1
throttled $(first)
i=0
until [ "$(restarts | awk '$1 > 0' | wc -l)" = 3 ]; do
	i=$((i + 1)); [ $i -lt 100 ] || { echo 'not every replica restarted in 300 s' >&2; exit 1; }
	sleep 3
done
echo 'every replica has been restarted at least once'
answered
i=0
while [ "$(k get deploy web -o jsonpath='{.status.readyReplicas}')" = 3 ]; do
	i=$((i + 1)); [ $i -lt 100 ] || { echo 'all replicas stayed ready' >&2; exit 1; }
	sleep 1
done
ready
k get events --field-selector reason=Unhealthy -o jsonpath='{range .items[*]}{.message}{"\n"}{end}' |
	grep -o '^[A-Za-z]* probe failed' | sort -u
k get events --field-selector reason=Killing -o jsonpath='{range .items[*]}{.message}{"\n"}{end}' |
	grep -m1 'liveness'

echo
echo '== cut the chain: raise the limit again =='
# New containers take the limit in the Pod, so this reaches the restarted ones too.
limit 1
i=0
until [ "$(k get deploy web -o jsonpath='{.status.readyReplicas}')" = 3 ]; do
	i=$((i + 1)); [ $i -lt 100 ] || { echo 'not ready again in 300 s' >&2; exit 1; }
	sleep 3
done
sleep 5
answered
ready
throttled $(first)
