k create cm doc --from-literal=v=1 >/dev/null
k get cm doc -o json >/tmp/uk-doc.json
k patch cm doc -p '{"data":{"v":"2"}}' >/dev/null
echo '== write back the copy read before that change =='
sed 's/"v": "1"/"v": "3"/' /tmp/uk-doc.json | k replace -f - 2>&1 || true
rm /tmp/uk-doc.json
echo
echo '== watch from a version etcd has not got any more =='
kubectl get --raw '/api/v1/namespaces/underkube/configmaps?watch=1&resourceVersion=1&timeoutSeconds=2' 2>&1 | head -c 400 || true
echo
echo
echo '== the leases that the control plane holds =='
kubectl -n kube-system get lease kube-scheduler kube-controller-manager -o custom-columns='NAME:.metadata.name,HOLDER:.spec.holderIdentity,SECONDS:.spec.leaseDurationSeconds,TRANSITIONS:.spec.leaseTransitions'
