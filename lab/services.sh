. /lab/netns.sh
sysctl -qw net.ipv4.ip_forward=1
pod client 10.244.0.2
pod web1 10.244.0.11
pod web2 10.244.0.12
# Keep bridged packets away from the IP rules, whatever the host has loaded.
sysctl -qw net.bridge.bridge-nf-call-iptables=0 2>/dev/null || true
for p in web1 web2; do
	ip netns exec $p python3 -c '
import socket, sys
s = socket.create_server(("", 8080))
while True:
    c, peer = s.accept()
    c.sendall(f"{sys.argv[1]} saw {peer[0]}".encode()); c.close()' $p &
	eval "pid_$p=\$!"
done
for p in web1 web2; do until in_pod $p ss -Hltn | grep -q ':8080 '; do sleep 0.2; done; done

# The ClusterIP 10.96.0.10 is on no interface. It exists only in this rule.
nft -f - <<'NFT'
table ip services {
	chain prerouting {
		type nat hook prerouting priority dstnat;
		ip daddr 10.96.0.10 tcp dport 80 dnat to numgen inc mod 2 map { 0 : 10.244.0.11, 1 : 10.244.0.12 }:8080
	}
}
NFT
get='import socket
s = socket.create_connection(("10.96.0.10", 80), timeout=2); print(s.recv(100).decode())'

echo '== first try =='
in_pod client python3 -c "$get" 2>&1 | tail -1
echo "the node's view of it:"
entry() { conntrack -L -p tcp --orig-dst 10.96.0.10 2>/dev/null | head -1 | tr -s ' ' | sed 's/ mark=.*//; s/ use=.*//'; }
entry
# The request was translated on its way through the node. The reply goes to a
# neighbour on the same bridge, so it never passes the node to be translated
# back, and the client drops an answer from an address it never called.

echo
echo '== masquerade, so that the reply has to come back the same way =='
nft -f - <<'NFT'
table ip services {
	chain postrouting {
		type nat hook postrouting priority srcnat;
		ct status dnat ip saddr 10.244.0.0/24 masquerade
	}
}
NFT
conntrack -F >/dev/null 2>&1
for i in 1 2 3 4; do in_pod client python3 -c "$get" 2>&1 | tail -1; done

echo
echo '== what the node remembers about one of them =='
entry

echo
echo '== the address answers no ping: there is nothing there =='
in_pod client ping -c 1 -W 1 10.96.0.10 | grep transmitted

echo
echo '== web1 calls the Service that it is behind =='
for i in 1 2; do in_pod web1 python3 -c "$get" 2>&1 | tail -1; done
echo '-- and with the masquerade taken away --'
nft flush chain ip services postrouting
conntrack -F >/dev/null 2>&1
for i in 1 2; do in_pod web1 python3 -c "$get" 2>&1 | tail -1; done
nft add rule ip services postrouting ct status dnat ip saddr 10.244.0.0/24 masquerade
conntrack -F >/dev/null 2>&1

echo
echo '== web2 dies, but the rule still names it =='
kill "$pid_web2"; sleep 0.5
for i in 1 2 3 4; do in_pod client python3 -c "$get" 2>&1 | tail -1; done
