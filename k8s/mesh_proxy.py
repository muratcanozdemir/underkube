"""The smallest sidecar proxy: find out where a redirected connection was meant
to go, say so, and carry the bytes. It runs until /tmp/stop appears."""

import os
import socket
import struct
import threading

SO_ORIGINAL_DST = 80


def original_destination(connection):
    """What an iptables REDIRECT, or the eBPF program, says the caller asked for."""
    raw = connection.getsockopt(socket.SOL_IP, SO_ORIGINAL_DST, 16)
    port, address = struct.unpack("!2xH4s8x", raw)
    return socket.inet_ntoa(address), port


def carry(source, sink):
    while data := source.recv(4096):
        sink.sendall(data)
    sink.shutdown(socket.SHUT_WR)


def serve(connection):
    to = original_destination(connection)
    print("%s:%d asked for %s:%d" % (*connection.getpeername(), *to), flush=True)
    with connection, socket.create_connection(to) as server:
        outward = threading.Thread(target=carry, args=(connection, server))
        outward.start()
        carry(server, connection)
        outward.join()


listener = socket.create_server(("127.0.0.1", 15001))
listener.settimeout(0.2)
while not os.path.exists("/tmp/stop"):
    try:
        client, _ = listener.accept()
    except TimeoutError:
        continue
    client.settimeout(None)
    threading.Thread(target=serve, args=(client,), daemon=True).start()
listener.close()
threading.Event().wait()  # stay, so that the container is not restarted
