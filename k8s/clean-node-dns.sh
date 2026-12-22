#!/bin/sh
# Drop the search domains that the kind node copied from your machine. Pods
# would inherit them, and they would show up in the output of k8s/dns.sh.
docker exec underkube-control-plane sh -c 'grep -v ^search /etc/resolv.conf >/tmp/r; cat /tmp/r >/etc/resolv.conf'
