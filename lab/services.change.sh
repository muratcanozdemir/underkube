. /lab/change.sh
# The node translates addresses as before, and forwards nothing.
change services 's/net.ipv4.ip_forward=1/net.ipv4.ip_forward=0/'
