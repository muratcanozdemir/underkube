apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: big}
spec:
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"], resources: {requests: {cpu: "1000"}}}
YAML
sleep 3
k get pod big -o jsonpath='phase={.status.phase}{"\n"}{.status.conditions[0].message}{"\n"}'
echo
kubectl describe node underkube-control-plane | sed -n '/^Allocated resources/,/^Events/p' | grep -v '^Events'
