. /lab/routed.sh
sysctl -qw net.ipv4.ip_forward=1
pod - client 10.244.0.2
pod - web1 10.244.0.11
pod - web2 10.244.0.12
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

get='import socket
try:
    print(socket.create_connection(("10.96.0.10", 80), timeout=2).recv(100).decode())
except OSError as e:
    print(e)'
four() { for i in 1 2 3 4; do in_pod client python3 -c "$get"; done; }

echo "== one program on the client's veth, in both directions, and a map =="
python3 /bpf/load.py load /bpf/service.o /sys/fs/bpf/service
python3 /bpf/load.py backends /sys/fs/bpf/service 10.96.0.10:80 10.244.0.11:8080 10.244.0.12:8080
attach - v-client ingress /sys/fs/bpf/service/translate
attach - v-client egress /sys/fs/bpf/service/translate
python3 /bpf/load.py show /sys/fs/bpf/service

echo
echo '== four connections to the address =='
four

echo
echo '== what the node knows about it =='
echo "conntrack entries for 10.96.0.10: $(conntrack -L --orig-dst 10.96.0.10 2>/dev/null | wc -l)"
echo "nftables rules: $(nft list ruleset | wc -l)"
python3 /bpf/load.py show /sys/fs/bpf/service | tail -1

echo
echo '== web2 dies, but the map still names it =='
kill "$pid_web2"; sleep 0.5
four

echo
echo '== what a controller would do: update the map =='
python3 /bpf/load.py backends /sys/fs/bpf/service 10.96.0.10:80 10.244.0.11:8080
four
