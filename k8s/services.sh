apply <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: 2
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
      - name: c
        image: underkube-lab
        imagePullPolicy: Never
        command: [python3, -m, http.server, "8080"]
        readinessProbe: {exec: {command: [sh, -c, "test ! -e /tmp/unready"]}, periodSeconds: 1, failureThreshold: 1}
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 8080}]
YAML
k rollout status deploy/web --timeout=120s >/dev/null
ip=$(k get svc web -o jsonpath='{.spec.clusterIP}')
endpoints() { k get endpointslice -l kubernetes.io/service-name=web -o jsonpath='{range .items[0].endpoints[*]}{.addresses[0]} ready={.conditions.ready}{"\n"}{end}'; }
rules() { node iptables-save -t nat | grep -F 'underkube/web' | grep -E -- '-j (DNAT|KUBE-SEP)' | sed -E 's/ -m comment --comment "[^"]*"//'; }
echo "kube-proxy mode: $(kubectl -n kube-system get cm kube-proxy -o jsonpath='{.data.config\.conf}' | awk '/^mode:/ {print $2}')"
echo "ClusterIP: $ip"
echo '== endpoints =='; endpoints
sleep 5
echo '== rules on the node =='; rules
one=$(k get pod -l app=web -o jsonpath='{.items[0].metadata.name}')
k exec "$one" -- touch /tmp/unready
sleep 6
echo
echo "== after one Pod fails its readiness probe =="; endpoints
echo '== rules on the node =='; rules
k get pod -l app=web -o jsonpath='{range .items[*]}{.status.phase} restarts={.status.containerStatuses[0].restartCount}{"\n"}{end}'
