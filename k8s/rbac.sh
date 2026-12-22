k delete sa,role,rolebinding reader --ignore-not-found >/dev/null
k create sa reader >/dev/null
k create role reader --verb=get,list --resource=configmaps >/dev/null
as="--as=system:serviceaccount:underkube:reader"
ask() { echo "can reader $1 $2? $(k auth can-i $1 $2 $as 2>/dev/null)"; }
ask list configmaps
k create rolebinding reader --role=reader --serviceaccount=underkube:reader >/dev/null
echo '(role now bound)'
ask list configmaps
ask delete configmaps
ask list secrets
echo
k get secrets $as 2>&1 || true
echo
echo '== admission: authorised, well formed, and still refused =='
kubectl label ns underkube pod-security.kubernetes.io/enforce=restricted --overwrite >/dev/null
k run plain --image=underkube-lab 2>&1 | fold -s -w 90 || true
kubectl label ns underkube pod-security.kubernetes.io/enforce- >/dev/null
k delete sa,role,rolebinding reader >/dev/null
