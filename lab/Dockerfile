# The eBPF programs are compiled in a stage of their own: the image that runs them
# has no compiler.
FROM debian:trixie-slim AS bpf
RUN apt-get update && apt-get install -y --no-install-recommends clang libbpf-dev linux-libc-dev
COPY bpf /src
RUN sh /src/build.sh /src /bpf

FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
	python3 iproute2 nftables iputils-ping procps util-linux e2fsprogs \
	libcap2-bin conntrack openssl libbpf1 bpftool nginx haproxy
COPY --from=bpf /bpf /bpf
