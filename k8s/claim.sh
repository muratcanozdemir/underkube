# A claim on a kind of device that no driver on this cluster offers.
remove() {
	k delete pod,resourceclaim,resourceclaimtemplate --all --now --ignore-not-found >/dev/null
	kubectl delete deviceclass underkube-gpu --ignore-not-found >/dev/null
}
remove
apply <<'YAML'
apiVersion: resource.k8s.io/v1
kind: DeviceClass
metadata: {name: underkube-gpu}
spec:
  selectors: [{cel: {expression: 'device.driver == "gpu.underkube.invalid"'}}]
---
apiVersion: resource.k8s.io/v1
kind: ResourceClaimTemplate
metadata: {name: one-gpu}
spec:
  spec:
    devices:
      requests: [{name: gpu, exactly: {deviceClassName: underkube-gpu}}]
---
apiVersion: v1
kind: Pod
metadata: {name: train}
spec:
  resourceClaims: [{name: gpu, resourceClaimTemplateName: one-gpu}]
  containers:
  - {name: c, image: underkube-lab, imagePullPolicy: Never, command: [sleep, "3600"], resources: {claims: [{name: gpu}]}}
YAML
why='{.status.conditions[?(@.type=="PodScheduled")].message}'
for i in $(seq 60); do k get pod train -o jsonpath="$why" | grep -q claim && break; sleep 1; done
k get pod train -o jsonpath='phase={.status.phase}{"\n"}'
k get pod train -o jsonpath="$why{\"\\n\"}" | fold -s -w 90
echo
k get resourceclaim -o jsonpath='{range .items[*]}claim for {.metadata.ownerReferences[0].name}: allocation={.status.allocation}{"\n"}{end}'
echo '$ kubectl get resourceslices'
kubectl get resourceslices 2>&1
remove
