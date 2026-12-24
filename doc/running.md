# Running the experiments

You need Docker, and for the cluster experiments
[kind](https://kind.sigs.k8s.io/) and `kubectl`. The models need only Python
3.10 or newer.

```sh
make test                 # the models, and the book's links and includes
make image                # the container the Linux experiments run in
lab/run.sh memory         # one Linux experiment
make cluster              # a one-node kind cluster, with its own kubeconfig
export KUBECONFIG=$PWD/.kubeconfig
k8s/run.sh oom            # one cluster experiment
make cluster-two          # a second cluster, of two nodes
k8s/run.sh bpf_nodes      # the one experiment that needs them
make cluster-down         # delete both
```

## What the lab needs, and why

Making namespaces and cgroups takes root. `lab/run.sh` therefore runs each
script in a throwaway container started with `--privileged`, which gets its own
cgroup and network namespaces. The storage
experiment also takes one of your machine's loop devices, and freezes the small
filesystem it puts there. **A privileged container is not a security
boundary**: it can do to your machine what root can. Read a script before you
run it, and use a virtual machine if the machine matters.

`k8s/run.sh` refuses to run unless the current context is `kind-underkube`. It
deletes what is in the `underkube` namespace before and after each experiment,
and the DNS one edits and then restores the CoreDNS configuration, and the swap and
eviction ones the kubelet's.

`make cluster` also removes the DNS search domains that the node copies from
your machine, so that they do not turn up in Pods, or in saved output. It also
mounts a second `sysfs` in the node, without which `kind` cannot start a Pod
with a user namespace. Look
over `lab/out` and `k8s/out` before you publish them.

## The eBPF experiments

Their programs are in `lab/bpf`. `make image` compiles them with clang in a
stage of its own, so you need no compiler. They have run on Linux 6.1 and 7.0;
an older kernel may lack a drop reason or a helper.

A tracepoint program sees the whole machine, not one container. The experiments
keep to their own threads, addresses or cgroup, but a privileged container that
loads eBPF is looking at your kernel: one more reason to use a virtual machine.

## In the browser

The pages with a Linux experiment have a button that runs it in your browser, in
a 32-bit PC emulated by [v86](https://github.com/copy/v86), running Debian with
Linux 6.1. The scripts are the same. The numbers are not: the machine is many
times slower than yours and has one CPU, so timings and the
figures of the CPU and run-queue experiments differ most. The cluster experiments
cannot run this way.

In the terminal, `lab` lists the experiments and `lab NAME` runs one in
namespaces of its own. The scripts are in `/lab`.

The software behind the demos has its own [licences](licenses.md).

## Where the output in this book came from

Ubuntu with Linux 7.0, cgroup v2, x86-64, and the current `kind` release. The
parts on resizing, sidecars, swap, admission policies and device claims were
recorded on Kubernetes 1.37, and need the version that each one names. Older kernels and
other distributions differ in places: whether an ordinary user may create a user
namespace is a distribution policy, for one, and Ubuntu restricts it by default.

`make outputs` runs every experiment again and rewrites the saved output, and
`node tools/check_outputs.mjs` then says where it differs in more than ids,
addresses and timings. CI does both every week.
