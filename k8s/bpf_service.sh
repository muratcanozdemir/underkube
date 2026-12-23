# A privileged Pod on the node stands for a network plugin's agent: it loads the
# program and attaches it to the node's end of the client Pod's veth.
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
        readinessProbe: {tcpSocket: {port: 8080}, periodSeconds: 1}
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 8080}]
---
apiVersion: v1
kind: Pod
metadata: {name: client}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
---
apiVersion: v1
kind: Pod
metadata: {name: agent}
spec:
  hostNetwork: true
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sh, -c, "mount -t bpf bpf /sys/fs/bpf && sleep 3600"]
    securityContext: {privileged: true}
YAML
k rollout status deploy/web --timeout=120s >/dev/null
k wait pod client agent --for=condition=Ready --timeout=120s >/dev/null
sleep 3 # for the Service's rules to be written
ip=$(k get svc web -o jsonpath='{.spec.clusterIP}')
agent() { k exec agent -- "$@"; }
# The node's end of a Pod's veth is where the node's route to the Pod points.
veth() { node ip -o route get "$1" | sed 's/.* dev \([^ ]*\).*/\1/'; }
get() { k exec client -- python3 -c "
import urllib.request
for i in range(4): urllib.request.urlopen('http://$ip/', timeout=3).read()
print('4 requests answered')"; }
# The packet counter of kube-proxy's first rule for this Service: it counts the
# first packet of every new connection that reaches it.
proxied() { node iptables-save -c -t nat | grep -F 'underkube/web cluster IP' | grep -- '-j KUBE-SVC' | sed 's/^\[\([0-9]*\):.*/\1/'; }

echo '== through kube-proxy =='
get
echo "connections kube-proxy's rule has counted: $(proxied)"

echo
echo '== through the eBPF program =='
set -- $(k get pod -l app=web -o jsonpath='{.items[*].status.podIP}')
agent python3 /bpf/load.py load /bpf/service.o /sys/fs/bpf/service
agent python3 /bpf/load.py backends /sys/fs/bpf/service "$ip:80" "$1:8080" "$2:8080"
dev=$(veth "$(k get pod client -o jsonpath='{.status.podIP}')")
agent tc qdisc replace dev "$dev" clsact
for direction in ingress egress; do
	agent tc filter add dev "$dev" "$direction" bpf direct-action object-pinned /sys/fs/bpf/service/translate
done
# Forget the four connections made through kube-proxy.
agent conntrack -D --orig-dst "$ip" >/dev/null 2>&1
get
echo "connections kube-proxy's rule has counted: $(proxied)"
echo "conntrack entries for the ClusterIP: $(agent conntrack -L --orig-dst "$ip" 2>/dev/null | wc -l)"
agent python3 /bpf/load.py show /sys/fs/bpf/service
