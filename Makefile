# `make help` lists the targets.
.PHONY: help test assets vm site book demo-test image cluster cluster-down outputs

LABS = signals namespaces capabilities seccomp memory cpu pids pressure overlayfs disk_full mounts \
	pod_network mtu services netpolicy tcp ports dns tls
CLUSTER = oom cgroups pod termination crashloop imagepull pending dns services configmap security \
	netpolicy rollout finalizer api rbac
export KUBECONFIG = $(CURDIR)/.kubeconfig

help: ## list the targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

test: ## the models, the book's examples, includes and links
	python3 -m unittest discover -t . -s tests

assets: ## fetch what the in-browser demos run on
	sh tools/fetch.sh

vm: assets ## build the machine that the Linux demos run on (needs Docker and Node 22.15)
	sh tools/vm/build.sh
	node tools/vm/snapshot.mjs

	rm doc/demo/vm/initramfs doc/demo/vm/vmlinuz

vm-test: ## run every experiment in the built machine, against the recorded output
	node --test tools/compare.test.mjs
	node tools/vm/test.mjs

site: vm ## build the book, with its demos, into book/
	mdbook build

book: assets ## preview the book (Linux demos need `make vm` once)
	mdbook serve --open

image: ## build the container the experiments run in
	docker build -t underkube-lab lab

cluster: image ## make the kind cluster, with its kubeconfig in .kubeconfig
	kind create cluster --name underkube --wait 180s
	kind load docker-image underkube-lab --name underkube
	sh k8s/clean-node-dns.sh
	sh k8s/allow-userns.sh
	@echo 'export KUBECONFIG=$(KUBECONFIG)'

cluster-down: ## delete the cluster
	kind delete cluster --name underkube

outputs: image ## run every experiment again and rewrite its saved output (needs `make cluster`)
	for n in $(LABS); do echo $$n; sh lab/run.sh $$n >lab/out/$$n.txt 2>&1 || exit 1; done
	for n in $(CLUSTER); do echo $$n; sh k8s/run.sh $$n >k8s/out/$$n.txt 2>&1 || exit 1; done
