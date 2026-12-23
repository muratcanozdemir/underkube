. /lab/routed.sh
mount -t tracefs tracefs /sys/kernel/tracing 2>/dev/null || true
sysctl -qw net.ipv4.ip_forward=1
pod - client 10.244.0.2
pod - server 10.244.0.11
# A socket that nobody reads, with room for very little.
in_pod server python3 -c '
import socket, time
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1)
s.bind(("", 7000))
time.sleep(600)' &
until in_pod server ss -Hlun | grep -q ':7000 '; do sleep 0.2; done
# send COUNT PORT: datagrams that nothing will ever answer.
send() {
	in_pod client python3 -c '
import socket, sys, time
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
for i in range(int(sys.argv[1])):
    s.sendto(bytes(1000), ("10.244.0.11", int(sys.argv[2]))); time.sleep(0.05)
print(f"sent {sys.argv[1]} datagrams to port {sys.argv[2]}, and heard no complaint")' "$1" "$2"
}
# Settle the neighbour tables first, so that only our packets meet trouble.
in_pod client ping -c 1 -q 10.244.0.11 >/dev/null
python3 /bpf/load.py load /bpf/drops.o /sys/fs/bpf/drops
dropped() {
	python3 /bpf/load.py show /sys/fs/bpf/drops
	python3 /bpf/load.py forget /sys/fs/bpf/drops
	python3 /bpf/load.py load /bpf/drops.o /sys/fs/bpf/drops
}

echo '== to a port where nothing listens =='
send 5 9999
dropped

echo
echo '== to a program that does not keep up =='
send 10 7000
dropped

echo
echo "== into the node's firewall =="
nft add table ip node
nft add chain ip node forward '{ type filter hook forward priority 0; }'
nft add rule ip node forward udp dport 7000 drop
send 5 7000
dropped
