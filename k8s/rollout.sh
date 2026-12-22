dep() {
	apply <<YAML
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: 4
  progressDeadlineSeconds: 20
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: c
        image: underkube-lab
        imagePullPolicy: Never
        command: [sleep, "3600"]
        env: [{name: VERSION, value: "$1"}]
        readinessProbe: {exec: {command: [sh, -c, "test \$VERSION != broken"]}, periodSeconds: 1}
YAML
}
dep one
k rollout status deploy/web --timeout=120s >/dev/null
dep broken
sleep 30
k get rs -l app=web --sort-by=.metadata.creationTimestamp -o custom-columns='REPLICASET:.metadata.name,DESIRED:.spec.replicas,READY:.status.readyReplicas'
k get deploy web -o jsonpath='available={.status.availableReplicas}{"\n"}{range .status.conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
