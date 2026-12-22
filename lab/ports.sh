ip link set lo up
# Ten source ports, so that running out takes ten connections and not 28,000.
sysctl -w net.ipv4.ip_local_port_range='40000 40009'
python3 -c '
import socket
servers = [socket.create_server(("127.0.0.1", p)) for p in (8001, 8002)]
for p in (8001, 8002):
    held = []
    try:
        while True:
            held.append(socket.create_connection(("127.0.0.1", p)))
    except OSError as e:
        print(f"to port {p}: {len(held)} connections, then: {e}")
'
