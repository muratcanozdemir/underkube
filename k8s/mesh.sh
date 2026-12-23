# A sidecar mesh in miniature. The application calls the Service "web"; an eBPF
# program on the Pod's cgroup sends the call to the proxy beside it instead.
k create configmap proxy --from-file=proxy.py=mesh_proxy.py >/dev/null
apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: web, labels: {app: web}}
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
metadata: {name: app}
spec:
  containers:
  - {name: app, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"]}
  - name: proxy
    image: underkube-lab
    imagePullPolicy: Never
    command: [python3, -u, /proxy/proxy.py]
    securityContext: {runAsUser: 1337}
    volumeMounts: [{name: proxy, mountPath: /proxy}]
  volumes: [{name: proxy, configMap: {name: proxy}}]
---
apiVersion: v1
kind: Pod
metadata: {name: agent}
spec:
  containers:
  - name: c
    image: underkube-lab
    imagePullPolicy: Never
    command: [sh, -c, "mount -t bpf bpf /sys/fs/bpf && sleep 3600"]
    securityContext: {privileged: true}
    volumeMounts: [{name: cgroup, mountPath: /node-cgroup}]
  volumes: [{name: cgroup, hostPath: {path: /sys/fs/cgroup}}]
YAML
k wait pod web app agent --for=condition=Ready --timeout=120s >/dev/null
sleep 3 # for the Service's rules to be written
ip=$(k get svc web -o jsonpath='{.spec.clusterIP}')
call() { k exec app -c app -- python3 -c "
import socket
try:
    s = socket.create_connection(('$ip', 80), timeout=3)
    print('the socket says it is connected to %s:%d' % s.getpeername())
    s.sendall(b'GET / HTTP/1.0\r\n\r\n'); print(s.makefile('rb').read().split(b'\r\n')[0].decode())
except OSError as e: print(e)"; }
logs() { sleep 1; k logs app -c proxy; }

echo '== before =='
call
echo "the proxy has seen: $(logs | grep -c .) connections"

echo
echo '== with the program on the Pod'"'"'s cgroup =='
uid=$(k get pod app -o jsonpath='{.metadata.uid}' | tr - _)
cgroup=$(k exec agent -- find /node-cgroup -type d -name "*pod$uid.slice")
k exec agent -- python3 /bpf/load.py load /bpf/redirect.o /sys/fs/bpf/redirect "$cgroup"
call
echo '-- the proxy logged --'
logs

echo
echo '== the proxy dies; the application and the Service are fine =='
k exec app -c proxy -- touch /tmp/stop
sleep 1
call
echo "another Pod, calling the same Service: $(k exec agent -- python3 -c "
import urllib.request; print(urllib.request.urlopen('http://$ip/', timeout=3).status)")"
