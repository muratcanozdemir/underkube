#!/bin/sh
# Run one experiment in a throwaway privileged container, so that it can make
# namespaces and cgroups without touching the host's. Usage: lab/run.sh NAME
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
# A drill leaves you in a shell, when there is somebody to type into it.
tty=
if [ -t 0 ] && [ -t 1 ]; then tty=-it; fi
exec docker run --rm $tty --privileged --cgroupns=private -v "$dir:/lab:ro" \
	underkube-lab sh "/lab/$1.sh"
