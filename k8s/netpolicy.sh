apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: web, labels: {app: web}}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [python3, -m, http.server, "8080"]}
---
apiVersion: v1
kind: Pod
metadata: {name: client}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
YAML
k wait pod --all --for=condition=Ready --timeout=120s >/dev/null
ip=$(k get pod web -o jsonpath='{.status.podIP}')
probe() { k exec client -- python3 -c "
import socket, time
t = time.monotonic()
try: socket.create_connection(('$ip', 8080), timeout=3); r = 'connected'
except OSError as e: r = str(e)
print(f'{r} after {time.monotonic()-t:.1f} s')"; }
echo "no policy:   $(probe)"
apply <<'YAML'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: deny}
spec: {podSelector: {matchLabels: {app: web}}, policyTypes: [Ingress]}
YAML
sleep 5
echo "deny ingress: $(probe)"
