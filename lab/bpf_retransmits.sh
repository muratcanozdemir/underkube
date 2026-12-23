. /lab/routed.sh
mount -t tracefs tracefs /sys/kernel/tracing 2>/dev/null || true
sysctl -qw net.ipv4.ip_forward=1
pod - client 10.244.0.2
pod - web 10.244.0.11
in_pod web python3 -c '
import socket
s = socket.create_server(("", 8080))
while True:
    c, _ = s.accept()
    while c.recv(100): c.sendall(b"ok")' &
until in_pod web ss -Hltn | grep -q ':8080 '; do sleep 0.2; done
nft add table ip node
nft add chain ip node forward '{ type filter hook forward priority 0; }'
# Lose everything on the way to the server, for a while.
lose() { nft add rule ip node forward ip daddr 10.244.0.11 drop; (sleep "$1"; nft flush chain ip node forward) & }

python3 /bpf/load.py load /bpf/retransmits.o /sys/fs/bpf/retransmits
client='
import socket, subprocess, sys, time
def timed(what, call):
    t = time.monotonic(); call(); print(f"{what} after {time.monotonic() - t:.0f} s")
s = socket.socket()
if sys.argv[1] == "connect":
    timed("connected", lambda: s.connect(("10.244.0.11", 8080)))
else:
    s.connect(("10.244.0.11", 8080))
    print("go", flush=True); time.sleep(1)
    timed("answered", lambda: (s.send(b"hello"), s.recv(100)))'

echo '== packets lost while a connection is being opened =='
lose 1.5
in_pod client python3 -c "$client" connect
python3 /bpf/load.py show /sys/fs/bpf/retransmits
python3 /bpf/load.py forget /sys/fs/bpf/retransmits

echo
echo '== packets lost on a connection that is open =='
python3 /bpf/load.py load /bpf/retransmits.o /sys/fs/bpf/retransmits
mkfifo /tmp/go
in_pod client python3 -c "$client" send >/tmp/go &
read -r _ </tmp/go && lose 1.5
cat /tmp/go
wait $!
python3 /bpf/load.py show /sys/fs/bpf/retransmits
