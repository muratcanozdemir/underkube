#!/bin/sh
# Run one experiment in a throwaway privileged container, so that it can make
# namespaces and cgroups without touching the host's. Usage: lab/run.sh NAME
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
exec docker run --rm --privileged --cgroupns=private -v "$dir:/lab:ro" \
	underkube-lab sh "/lab/$1.sh"
