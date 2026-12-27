. /lab/drill.sh

brief() {
	echo 'Calls to the server on 127.0.0.1:8080 time out. It is running, and idle:'
	echo '    call'
	echo 'Make it answer, without restarting it.'
}

setup() {
	ip link set lo up
	mkfifo /tmp/drill/log.pipe
	cat >/tmp/drill/server.py <<'PY'
"""One request at a time, and a line in the log for each."""
import socket

server = socket.create_server(("127.0.0.1", 8080), backlog=2)
log = open("/tmp/drill/log.pipe", "w")
while True:
    connection, _ = server.accept()
    with connection:
        try:
            connection.recv(1000)
            log.write("request " + "." * 8000 + "\n")
            log.flush()
            connection.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: 3\r\nConnection: close\r\n\r\nok\n")
        except OSError:
            pass
PY
	cat >/tmp/drill/call <<'PY'
#!/usr/bin/env python3
"""call [N]: make N requests, each allowed one second."""
import sys, urllib.request

try:
    for _ in range(int(sys.argv[1]) if len(sys.argv) > 1 else 1):
        answer = urllib.request.urlopen("http://127.0.0.1:8080/", timeout=1).read()
    print(answer.decode(), end="")
except OSError as error:
    sys.exit(f"call: {getattr(error, 'reason', error)}")
PY
	chmod +x /tmp/drill/call
	cat >/tmp/drill/callers.py <<'PY'
"""Other people's requests."""
import time, urllib.request

while True:
    try:
        urllib.request.urlopen("http://127.0.0.1:8080/", timeout=1).read()
    except OSError:
        pass
    time.sleep(0.1)
PY
	cat /tmp/drill/log.pipe >/dev/null 2>&1 &
	echo $! >/tmp/drill/shipper.pid
	python3 /tmp/drill/server.py >/dev/null 2>&1 &
	echo $! >/tmp/drill/server.pid
	until ss -Hltn | grep -q ':8080 '; do sleep 0.2; done
	kill -STOP "$(cat /tmp/drill/shipper.pid)"
	python3 /tmp/drill/callers.py >/dev/null 2>&1 &
	until ss -Hltn 'sport = :8080' | awk '{exit !($2 > $3)}'; do sleep 0.5; done
}

answers() { /tmp/drill/call 20 >/dev/null 2>&1; }

check() {
	report 'the server is the one you found' running server
	report 'the log is being collected' running shipper
	sleep 2
	report 'twenty calls in a row are answered' answers
	verdict
}

solve() {
	echo 'the log collector is stopped, so the pipe filled and the server waits in write:'
	echo 'kill -CONT "$(cat /tmp/drill/shipper.pid)"'
	kill -CONT "$(cat /tmp/drill/shipper.pid)"
}

drill drill_timeout "$@"
