#!/bin/sh
# Run one experiment against the lab cluster. Usage: k8s/run.sh NAME
set -eu
cd "$(dirname "$0")"
: "${KUBECONFIG:?point KUBECONFIG at the lab cluster (make cluster prints it)}"
case $(kubectl config current-context) in
kind-underkube) ;;
*) echo "refusing: the current context is not kind-underkube" >&2; exit 1 ;;
esac
kubectl get ns underkube >/dev/null 2>&1 || kubectl create ns underkube >/dev/null
. ./lib.sh
fresh
. "./$1.sh"
fresh
