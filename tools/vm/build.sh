#!/bin/sh
# Build the kernel and initramfs for the in-browser lab into doc/demo/vm/.
#
# BUILD_SECCOMP=unconfined runs the container without Docker's system call
# filter. GitHub's runners need it: under theirs a 32-bit program cannot
# resolve a name. (docker build has no such option, hence docker run.)
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
context=$(mktemp -d)
trap 'rm -rf "$context"' EXIT
cp "$root"/tools/vm/setup.sh "$root"/tools/vm/pack.sh "$root"/tools/vm/init "$root"/tools/vm/modules "$context"
cp "$root"/tools/vm/lab "$context/lab.sh"
# The experiments are the same files that lab/run.sh runs.
mkdir "$context/lab"
cp "$root"/lab/*.sh "$root"/lab/*.py "$context/lab/"
# The eBPF programs, from the stage of the lab image that compiles them. BPF byte
# code is the same for every machine, so the 32-bit one can run these.
docker build -q --target bpf -t underkube-bpf "$root/lab" >/dev/null
docker run --rm underkube-bpf tar -C /bpf -c . | tar -C "$context" -x --one-top-level=bpf
chmod 755 "$context"
mkdir -p "$root/doc/demo/vm"
docker run --rm ${BUILD_SECCOMP:+--security-opt "seccomp=$BUILD_SECCOMP"} \
	-e OWNER="$(id -u):$(id -g)" -v "$context:/in:ro" -v "$root/doc/demo/vm:/out" \
	i386/debian:bookworm-slim sh /in/setup.sh
