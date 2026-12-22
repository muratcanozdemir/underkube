k create cm held >/dev/null
k patch cm held -p '{"metadata":{"finalizers":["underkube.example/cleanup"]}}' >/dev/null
k delete cm held --wait=false
k get cm held -o jsonpath='still here: deletionTimestamp set={.metadata.deletionTimestamp}{"\n"}finalizers={.metadata.finalizers}{"\n"}' | sed -E 's/set=.*/set=yes/'
echo 'remove the finalizer, as its controller would when done:'
k patch cm held --type=json -p '[{"op":"remove","path":"/metadata/finalizers"}]' >/dev/null
k get cm held 2>&1 || true
