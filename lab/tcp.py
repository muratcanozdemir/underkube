"""Make each troubled TCP state on loopback, and count them with ss."""

import socket, subprocess, time


def states(port):
    out = subprocess.check_output(["ss", "-Htan"]).decode().split("\n")
    count = {}
    for line in filter(None, out):
        state, _, _, local, peer = line.split()[:5]
        if str(port) in (local.rsplit(":", 1)[1], peer.rsplit(":", 1)[1]) and state != "LISTEN":
            count[state] = count.get(state, 0) + 1
    return dict(sorted(count.items()))


server = socket.create_server(("127.0.0.1", 0), backlog=128)
port = server.getsockname()[1]

print("== the peer closes, and we do not ==")
clients = [socket.create_connection(("127.0.0.1", port)) for _ in range(5)]
accepted = [server.accept()[0] for _ in clients]
for c in clients:
    c.close()
time.sleep(0.2)
print(states(port))
print("...and no amount of waiting helps:")
time.sleep(3)
print(states(port))
for a in accepted:
    a.close()
time.sleep(0.2)
print("after close():", states(port))

print("\n== a full accept queue ==")
slow = socket.create_server(("127.0.0.1", 0), backlog=2)
held = []
for i in range(1, 6):
    c = socket.socket()
    c.settimeout(1.5)
    try:
        c.connect(slow.getsockname())
        print(f"connection {i}: established, though nobody has called accept()")
        held.append(c)
    except TimeoutError:
        print(f"connection {i}: timed out")
out = subprocess.check_output(["nstat", "-asz", "TcpExtListenDrops"]).decode()
print("TcpExtListenDrops:", out.split("TcpExtListenDrops")[1].split()[0])
