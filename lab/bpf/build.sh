#!/bin/sh
# Compile the eBPF programs: build.sh SOURCES DESTINATION. Run inside a Debian
# image build, with clang and libbpf-dev installed. No vmlinux.h and no CO-RE:
# only the kernel's stable headers, so the same source loads into any kernel.
set -eu
mkdir -p "$2"
# The architecture's own headers (asm/types.h) are in a directory named for it.
for dir in /usr/include/*-linux-gnu; do multiarch=$dir; done
for source in "$1"/*.bpf.c; do
	name=$(basename "$source" .bpf.c)
	# -g writes the type information that describes the maps.
	clang -O2 -g -Wall -Werror -target bpf -I"$multiarch" -c "$source" -o "$2/$name.o"
done
cp "$1/load.py" "$2/"
