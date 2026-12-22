apply <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: nowhere}
spec:
  containers:
  - {name: c, image: registry.invalid/app:1}
YAML
until_jsonpath pod/nowhere '{.status.containerStatuses[0].state.waiting.reason}' ImagePullBackOff
k get pod nowhere
echo
k get events --field-selector involvedObject.name=nowhere,reason=Failed -o jsonpath='{.items[0].message}{"\n"}' | fold -s -w 90
