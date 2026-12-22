#!/bin/sh
# Let the node start Pods with hostUsers: false. The kernel mounts sysfs for a
# new user namespace only if a whole one is already to be seen, and kind covers
# parts of the node's /sys with files of its own. So mount a second, whole one.
docker exec underkube-control-plane sh -c 'mkdir -p /run/sysfs && mount -t sysfs -o ro sysfs /run/sysfs'
