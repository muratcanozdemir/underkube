"""Load an eBPF program and keep it, and read and write its maps: what a network
plugin's agent does, in one file and with libbpf alone.

    load.py load OBJECT DIR            load OBJECT.o and pin it under DIR
    load.py route DIR ADDRESS DEVICE [NEXTHOP]
    load.py unroute DIR ADDRESS
    load.py backends DIR SERVICE:PORT BACKEND:PORT...
    load.py show DIR                   print what the maps hold
    load.py forget DIR                 unload

DIR is on a bpf file system: what is pinned there stays loaded after this exits.
"""

import ctypes as c
import os
import shutil
import socket
import struct
import sys

libbpf = c.CDLL("libbpf.so.1", use_errno=True)
for name, result, arguments in [
    ("bpf_object__open_file", c.c_void_p, [c.c_char_p, c.c_void_p]),
    ("bpf_object__load", c.c_int, [c.c_void_p]),
    ("bpf_object__next_program", c.c_void_p, [c.c_void_p, c.c_void_p]),
    ("bpf_object__next_map", c.c_void_p, [c.c_void_p, c.c_void_p]),
    ("bpf_program__name", c.c_char_p, [c.c_void_p]),
    ("bpf_program__pin", c.c_int, [c.c_void_p, c.c_char_p]),
    ("bpf_map__name", c.c_char_p, [c.c_void_p]),
    ("bpf_map__pin", c.c_int, [c.c_void_p, c.c_char_p]),
    ("bpf_obj_get", c.c_int, [c.c_char_p]),
    ("bpf_map_update_elem", c.c_int, [c.c_int, c.c_void_p, c.c_void_p, c.c_uint64]),
    ("bpf_map_lookup_elem", c.c_int, [c.c_int, c.c_void_p, c.c_void_p]),
    ("bpf_map_delete_elem", c.c_int, [c.c_int, c.c_void_p]),
    ("bpf_map_get_next_key", c.c_int, [c.c_int, c.c_void_p, c.c_void_p]),
]:
    function = getattr(libbpf, name)
    function.restype, function.argtypes = result, arguments

def check(ok, what):
    if not ok:
        sys.exit(f"load.py: {what}: {os.strerror(c.get_errno())}")


def pinned(directory, name):
    fd = libbpf.bpf_obj_get(f"{directory}/{name}".encode())
    check(fd >= 0, f"{directory}/{name}")
    return fd


def put(fd, key, value):
    check(libbpf.bpf_map_update_elem(fd, key, value, 0) == 0, "map update")


def entries(fd, key_size, value_size):
    key, following = None, c.create_string_buffer(key_size)
    while libbpf.bpf_map_get_next_key(fd, key, following) == 0:
        key = c.create_string_buffer(following.raw, key_size)
        value = c.create_string_buffer(value_size)
        if libbpf.bpf_map_lookup_elem(fd, key, value) == 0:
            yield key.raw, value.raw


def each(function, obj):
    item = function(obj, None)
    while item:
        yield item
        item = function(obj, item)


def load(path, directory):
    obj = libbpf.bpf_object__open_file(path.encode(), None)
    check(obj, path)
    check(libbpf.bpf_object__load(obj) == 0, f"the kernel refused {path}")
    os.makedirs(directory)
    for m in each(libbpf.bpf_object__next_map, obj):
        name = libbpf.bpf_map__name(m).decode()
        if "." not in name:  # .rodata and such are libbpf's own
            check(libbpf.bpf_map__pin(m, f"{directory}/{name}".encode()) == 0, f"pin {name}")
    for program in each(libbpf.bpf_object__next_program, obj):
        name = libbpf.bpf_program__name(program).decode()
        check(libbpf.bpf_program__pin(program, f"{directory}/{name}".encode()) == 0, f"pin {name}")


def address(text):
    return socket.inet_aton(text)


def endpoint(text):
    """An address and port, such as 10.0.0.1:80, as the programs' struct address."""
    ip, port = text.split(":")
    return address(ip) + struct.pack("!H2x", int(port))


def route(directory, destination, device, nexthop="0.0.0.0"):
    value = struct.pack("I", socket.if_nametoindex(device)) + address(nexthop) + bytes(8)
    put(pinned(directory, "pods"), address(destination), value)


def unroute(directory, destination):
    check(libbpf.bpf_map_delete_elem(pinned(directory, "pods"), address(destination)) == 0, destination)


def backends(directory, service, *targets):
    for i, target in enumerate(targets):
        put(pinned(directory, "backends"), struct.pack("I", i), endpoint(target))
    put(pinned(directory, "service"), struct.pack("I", 0), endpoint(service) + struct.pack("II", len(targets), 0))


def show_endpoint(raw):
    return f"{socket.inet_ntoa(raw[:4])}:{struct.unpack('!H', raw[4:6])[0]}"


def show(directory):
    names = set(os.listdir(directory))
    if "pods" in names:
        for key, value in sorted(entries(pinned(directory, "pods"), 4, 16)):
            ifindex, nexthop, packets = struct.unpack("I4sQ", value)
            via = "" if nexthop == bytes(4) else f" via {socket.inet_ntoa(nexthop)}"
            print(f"{socket.inet_ntoa(key)} dev {socket.if_indextoname(ifindex)}{via}: {packets} packets")
    if "service" in names:
        for _, value in entries(pinned(directory, "service"), 4, 16):
            count = struct.unpack("I", value[8:12])[0]
            table = dict(entries(pinned(directory, "backends"), 4, 8))
            listed = ", ".join(show_endpoint(table[struct.pack("I", i)]) for i in range(count))
            print(f"{show_endpoint(value)} -> {listed}")
        print(f"connections tracked: {sum(1 for _ in entries(pinned(directory, 'chosen'), 12, 8))}")

if __name__ == "__main__":
    command, *arguments = sys.argv[1:] or ["help"]
    commands = {"load": load, "route": route, "unroute": unroute, "backends": backends,
                "show": show, "forget": shutil.rmtree}
    if command not in commands:
        sys.exit(__doc__)
    commands[command](*arguments)
