# Sourced by the experiments. They run in the namespace "underkube" of the
# cluster that KUBECONFIG names; node() runs a command on its one node.
k() { kubectl -n underkube "$@"; }
node() { docker exec underkube-control-plane "$@"; }
# pod NAME [EXTRA-SPEC-JSON] COMMAND: a Pod of the lab image running sh -c.
apply() { k apply -f - >/dev/null; }
fresh() { k delete pod,deploy,svc,netpol,cm --all --now --ignore-not-found >/dev/null 2>&1; k delete cm --all >/dev/null 2>&1 || true; }
until_jsonpath() { k wait "$1" --for=jsonpath="$2"="$3" --timeout=120s >/dev/null; }
