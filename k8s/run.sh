#!/bin/sh
# Run one experiment against the lab cluster. Usage: k8s/run.sh NAME
set -eu
cd "$(dirname "$0")"
: "${KUBECONFIG:?point KUBECONFIG at the lab cluster (make cluster prints it)}"
# The experiment across two nodes has a cluster of its own, and a kubeconfig
# beside the other one.
cluster=underkube
if [ "$1" = bpf_nodes ]; then
	cluster=underkube-two
	export KUBECONFIG="$KUBECONFIG-two"
fi
case $(kubectl config current-context) in
"kind-$cluster") ;;
*) echo "refusing: the current context is not kind-$cluster" >&2; exit 1 ;;
esac
kubectl get ns underkube >/dev/null 2>&1 || kubectl create ns underkube >/dev/null
. ./lib.sh
fresh
. "./$1.sh"
fresh
