echo "== namespaces of this shell =="
ls -l /proc/self/ns | awk 'NR>1 {print $9, $11}' | grep -E '^(net|pid|mnt|uts|ipc|cgroup) '

echo
echo "== a new set: own PID 1, own hostname, only a loopback that is down =="
unshare --pid --fork --mount-proc --net --uts sh -c '
	hostname inside
	echo "hostname: $(hostname)"
	ps -o pid,comm
	ip -brief link'
echo "hostname outside is still: $(hostname)"

echo
echo "== what a Pod is: two processes, one network namespace, two filesystems =="
ip netns add pod
ip -n pod link set lo up
ip netns exec pod unshare --mount sh -c 'mount -t tmpfs none /tmp; echo web >/tmp/me; cd /tmp; exec python3 -m http.server 8080 --bind 127.0.0.1' >/dev/null 2>&1 &
server=$!
until ip netns exec pod ss -Hltn | grep -q ':8080 '; do sleep 0.2; done
ip netns exec pod unshare --mount sh -c 'mount -t tmpfs none /tmp; echo "sidecar sees files: [$(ls /tmp)]"
	python3 -c "import urllib.request; print(\"sidecar over localhost:\", urllib.request.urlopen(\"http://127.0.0.1:8080/me\").read().decode().strip())"'
python3 -c 'import socket; print("from outside the namespace:", socket.socket().connect_ex(("127.0.0.1", 8080)) and "connection refused")'
kill $server
