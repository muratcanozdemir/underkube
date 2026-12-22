"""A name server that knows one name and prints every question it is asked, and
the C library's resolver asking it, configured as a Pod's is."""

import socket, struct, sys, threading, time

KNOWN = "api.example.com"


def serve(sock, silent):
    while True:
        query, peer = sock.recvfrom(512)
        labels, i = [], 12
        while query[i]:
            labels.append(query[i + 1 : i + 1 + query[i]].decode())
            i += 1 + query[i]
        name, kind = ".".join(labels), struct.unpack("!H", query[i + 1 : i + 3])[0]
        print(f"  asked {({1: 'A', 28: 'AAAA'}).get(kind, kind):4} {name}", flush=True)
        if silent:
            continue
        found = name == KNOWN
        answer = b"\xc0\x0c" + struct.pack("!HHIH4B", 1, 1, 30, 4, 192, 0, 2, 7) if found and kind == 1 else b""
        flags = 0x8180 if found else 0x8183  # NOERROR, or NXDOMAIN
        header = query[:2] + struct.pack("!HHHHH", flags, 1, 1 if answer else 0, 0, 0)
        sock.sendto(header + query[12 : i + 5] + answer, peer)


def lookup(name, options):
    with open("/etc/resolv.conf", "w") as conf:
        conf.write("nameserver 127.0.0.1\n"
                   "search default.svc.cluster.local svc.cluster.local cluster.local\n"
                   f"options {options}\n")
    print(f"\n== getaddrinfo({name!r}) with {options} ==")
    # A new process each time: the C library reads resolv.conf once.
    import subprocess
    code = ("import socket,sys,time\nt=time.monotonic()\n"
            "try: r=socket.getaddrinfo(sys.argv[1],80,type=socket.SOCK_STREAM)[0][4][0]\n"
            "except OSError as e: r=str(e)\n"
            "time.sleep(0.2); print(f'  -> {r} after {time.monotonic()-t-0.2:.1f} s')")
    sys.stdout.flush()
    subprocess.run([sys.executable, "-c", code, name])


sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
sock.bind(("127.0.0.1", 53))
silent = threading.Event()


class Silent:
    def __bool__(self):
        return silent.is_set()


threading.Thread(target=serve, args=(sock, Silent()), daemon=True).start()
lookup(KNOWN, "ndots:5")
lookup(KNOWN + ".", "ndots:5")
lookup(KNOWN, "ndots:2")
silent.set()
lookup(KNOWN + ".", "timeout:2 attempts:2")
