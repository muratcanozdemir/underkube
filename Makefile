# `make help` lists the targets.
.PHONY: help test assets vm vm-test site book image cluster cluster-two cluster-down outputs

LABS = signals exec_format namespaces capabilities seccomp memory cpu resize pids pressure overlayfs disk_full mounts frozen \
	pod_network mtu services netpolicy tcp ports dns tls gateway \
	bpf_forward bpf_service bpf_runqlat bpf_retransmits bpf_drops \
	memory.change cpu.change services.change \
	drill_memory.solved drill_disk.solved drill_timeout.solved
CLUSTER = oom cgroups resize pod termination sidecar crashloop exec_format cascade imagepull pending dns services configmap security \
	netpolicy rollout finalizer api rbac admission claim swap eviction \
	bpf_service bpf_runqlat mesh
# These need two nodes, and so a cluster of their own.
CLUSTER2 = bpf_nodes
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

cluster-two: image ## make a second kind cluster, of two nodes, in .kubeconfig-two
	printf 'kind: Cluster\napiVersion: kind.x-k8s.io/v1alpha4\nnodes:\n- role: control-plane\n- role: worker\n' | \
		kind create cluster --name underkube-two --wait 180s --config - --kubeconfig $(KUBECONFIG)-two
	kind load docker-image underkube-lab --name underkube-two

cluster-down: ## delete the clusters
	kind delete cluster --name underkube
	kind delete cluster --name underkube-two --kubeconfig $(KUBECONFIG)-two

outputs: outputs-lab outputs-k8s-1 outputs-k8s-2 ## run every experiment again and rewrite its saved output (needs `make cluster cluster-two`)

# The three parts of `outputs`, which CI runs side by side. The first half of the
# cluster's experiments is named here; the second is all the others.
CLUSTER_1 = crashloop configmap eviction rollout
CLUSTER_2 = $(filter-out $(CLUSTER_1),$(CLUSTER)) $(CLUSTER2)
# run DIRECTORY, NAMES
run = for n in $(2); do echo $$n; sh $(1)/run.sh $$n >$(1)/out/$$n.txt 2>&1 || exit 1; done

outputs-lab: image
	$(call run,lab,$(LABS))

outputs-k8s-1: image
	$(call run,k8s,$(CLUSTER_1))

outputs-k8s-2: image
	$(call run,k8s,$(CLUSTER_2))
