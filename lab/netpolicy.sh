. /lab/netns.sh
sysctl -qw net.ipv4.ip_forward=1
pod client 10.244.0.2
pod web 10.244.0.11
in_pod web python3 -m http.server 8080 >/dev/null 2>&1 &
until in_pod web ss -Hltn | grep -q ':8080 '; do sleep 0.2; done
probe() {
	in_pod client python3 -c '
import socket, sys, time
port, t = int(sys.argv[1]), time.monotonic()
try:
    socket.create_connection(("10.244.0.11", port), timeout=3); result = "connected"
except OSError as e:
    result = str(e)
print(f"port {port}: {result} after {time.monotonic() - t:.1f} s")' "$1"
}
echo '== no rules: a listener, and no listener =='
probe 8080; probe 9999

echo
echo '== drop, as a network policy does =='
in_pod web nft -f - <<'NFT'
table ip netpol {
	chain input {
		type filter hook input priority 0; policy accept;
		tcp dport 8080 counter drop
	}
}
NFT
probe 8080
in_pod web nft list chain ip netpol input | grep counter

echo
echo '== reject instead =='
in_pod web nft flush chain ip netpol input
in_pod web nft add rule ip netpol input tcp dport 8080 reject with tcp reset
probe 8080
