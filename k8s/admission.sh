# Policies are cluster objects: bind them to this namespace only, and remove them.
policies='validatingadmissionpolicy,validatingadmissionpolicybinding,mutatingadmissionpolicy,mutatingadmissionpolicybinding'
remove() { kubectl delete $policies -l app=underkube --ignore-not-found >/dev/null; }
remove
here='matchResources: {namespaceSelector: {matchLabels: {kubernetes.io/metadata.name: underkube}}}'
pods='matchConstraints: {resourceRules: [{apiGroups: [""], apiVersions: [v1], operations: [CREATE], resources: [pods]}]}'
create() { k run plain --image=underkube-lab --image-pull-policy=Never --command "$@" -- sleep 3600; }

kubectl apply -f - >/dev/null <<YAML
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata: {name: underkube-memory-limit, labels: {app: underkube}}
spec:
  failurePolicy: Fail
  $pods
  validations:
  - expression: object.spec.containers.all(c, has(c.resources) && has(c.resources.limits) && 'memory' in c.resources.limits)
    message: every container needs a memory limit
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata: {name: underkube-memory-limit, labels: {app: underkube}}
spec:
  policyName: underkube-memory-limit
  validationActions: [Deny]
  $here
YAML
# A new policy takes a moment to be noticed.
for i in $(seq 60); do create --dry-run=server >/dev/null 2>&1 || break; sleep 1; done
echo '== a validating policy =='
create 2>&1 | fold -s -w 90 || true

kubectl apply -f - >/dev/null <<YAML
apiVersion: admissionregistration.k8s.io/v1
kind: MutatingAdmissionPolicy
metadata: {name: underkube-default-limit, labels: {app: underkube}}
spec:
  failurePolicy: Fail
  reinvocationPolicy: Never
  $pods
  mutations:
  - patchType: ApplyConfiguration
    applyConfiguration:
      expression: >
        Object{spec: Object.spec{containers: object.spec.containers
        .filter(c, !has(c.resources) || !has(c.resources.limits))
        .map(c, Object.spec.containers{name: c.name,
        resources: Object.spec.containers.resources{limits: {"memory": "64Mi"}}})}}
---
apiVersion: admissionregistration.k8s.io/v1
kind: MutatingAdmissionPolicyBinding
metadata: {name: underkube-default-limit, labels: {app: underkube}}
spec:
  policyName: underkube-default-limit
  $here
YAML
for i in $(seq 60); do create --dry-run=server >/dev/null 2>&1 && break; sleep 1; done
echo
echo '== and a mutating policy, which runs first =='
create
k wait pod/plain --for=condition=Ready --timeout=120s >/dev/null
k get pod plain -o jsonpath='stored limits   {.spec.containers[0].resources.limits}{"\n"}'
echo "memory.max      $(k exec plain -- cat /sys/fs/cgroup/memory.max)"
echo
echo '$ kubectl get validatingwebhookconfigurations,mutatingwebhookconfigurations'
kubectl get validatingwebhookconfigurations,mutatingwebhookconfigurations 2>&1
remove
