"""Load an eBPF program and keep it, and read and write its maps: what a network
plugin's agent does, or a tracing tool, in one file and with libbpf alone.

    load.py load OBJECT DIR [CGROUP]   load OBJECT.o and pin it under DIR
    load.py route DIR ADDRESS DEVICE [NEXTHOP]
    load.py unroute DIR ADDRESS
    load.py backends DIR SERVICE:PORT BACKEND:PORT...
    load.py show DIR                   print what the maps hold
    load.py forget DIR                 unload

DIR is on a bpf file system: what is pinned there stays loaded after this exits.
"""

import ctypes as c
import os
import re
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
    ("bpf_program__section_name", c.c_char_p, [c.c_void_p]),
    ("bpf_program__pin", c.c_int, [c.c_void_p, c.c_char_p]),
    ("bpf_program__attach", c.c_void_p, [c.c_void_p]),
    ("bpf_program__attach_cgroup", c.c_void_p, [c.c_void_p, c.c_int]),
    ("bpf_link__pin", c.c_int, [c.c_void_p, c.c_char_p]),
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

# The tracepoint fields that each program reads, in the order of its enum.
RUNQLAT = ["sched/sched_wakeup:pid", "sched/sched_wakeup:comm", "sched/sched_switch:prev_pid",
           "sched/sched_switch:prev_comm", "sched/sched_switch:prev_state", "sched/sched_switch:next_pid"]
RETRANSMITS = ["tcp/tcp_retransmit_skb:" + f for f in ("sport", "dport", "saddr", "daddr", "state")]
DROPS = ["skb/kfree_skb:reason"]
FIELDS = {"runqlat": RUNQLAT, "retransmits": RETRANSMITS, "drops": DROPS}
TRACING = "/sys/kernel/tracing"
TCP_STATES = {1: "ESTABLISHED", 2: "SYN_SENT", 3: "SYN_RECV", 4: "FIN_WAIT1", 8: "CLOSE_WAIT", 9: "LAST_ACK"}


def check(ok, what):
    if not ok:
        sys.exit(f"load.py: {what}: {os.strerror(c.get_errno())}")


def event_format(event):
    with open(f"{TRACING}/events/{event}/format") as f:
        return f.read()


def offset(field):
    event, name = field.split(":")
    found = re.search(rf"field:[^;]*\b{name}(\[\d+\])?;\s*offset:(\d+);", event_format(event))
    if not found:
        sys.exit(f"load.py: this kernel's {event} has no field {name}")
    return int(found[2])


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


def load(path, directory, cgroup=None):
    obj = libbpf.bpf_object__open_file(path.encode(), None)
    check(obj, path)
    check(libbpf.bpf_object__load(obj) == 0, f"the kernel refused {path}")
    os.makedirs(directory)
    for m in each(libbpf.bpf_object__next_map, obj):
        name = libbpf.bpf_map__name(m).decode()
        if "." not in name:  # .rodata and such are libbpf's own
            check(libbpf.bpf_map__pin(m, f"{directory}/{name}".encode()) == 0, f"pin {name}")
    # A tracing program starts to run at once, so it must have its offsets first.
    stem = os.path.splitext(os.path.basename(path))[0]
    for i, field in enumerate(FIELDS.get(stem, [])):
        put(pinned(directory, "offsets"), struct.pack("I", i), struct.pack("I", offset(field)))
    if stem == "drops":
        # The id of a cgroup is the inode number of its directory.
        ours = os.stat(cgroup or "/sys/fs/cgroup").st_ino & 0xFFFFFFFF
        put(pinned(directory, "cgroup"), struct.pack("I", 0), struct.pack("I", ours))
    for program in each(libbpf.bpf_object__next_program, obj):
        name = libbpf.bpf_program__name(program).decode()
        section = libbpf.bpf_program__section_name(program).decode()
        check(libbpf.bpf_program__pin(program, f"{directory}/{name}".encode()) == 0, f"pin {name}")
        if section == "tc":
            continue  # tc attaches it, to the interfaces it is wanted on
        if section.startswith("tp/"):
            link = libbpf.bpf_program__attach(program)
        else:
            link = libbpf.bpf_program__attach_cgroup(program, os.open(cgroup, os.O_RDONLY))
        check(link, f"attach {name}")
        # A bpf file system allows no dots in names.
        check(libbpf.bpf_link__pin(link, f"{directory}/{name}_link".encode()) == 0, f"keep {name}")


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
    if "waits" in names:
        for _, value in entries(pinned(directory, "waits"), 4, 40):
            total, longest, short, medium, long = struct.unpack("5Q", value)
            print(f"waited for a CPU: {total / 1e6:.0f} ms in all, {longest / 1e6:.0f} ms at the longest")
            print(f"waits under 1 ms: {short}\nwaits of 1 to 20 ms: {medium}\nwaits over 20 ms: {long}")
    if "retransmits" in names:
        for key, value in sorted(entries(pinned(directory, "retransmits"), 12, 8)):
            source, destination, port, state = struct.unpack("4s4sHH", key)
            # A tracepoint on the whole machine sees everyone's: keep the lab's.
            if destination[:2] == bytes([10, 244]):
                print(f"{socket.inet_ntoa(source)} -> {socket.inet_ntoa(destination)}:{port}, "
                      f"{TCP_STATES.get(state, state)}: sent again {struct.unpack('Q', value)[0]} times")
    if "drops" in names:
        # The numbers differ between kernels, so take the names from this one.
        reasons = dict((int(n), r) for n, r in re.findall(r'\{ (\d+), "(\w+)" \}', event_format("skb/kfree_skb")))
        counts = {reasons.get(struct.unpack("I", k)[0], "?"): struct.unpack("Q", v)[0]
                  for k, v in entries(pinned(directory, "drops"), 4, 8)}
        # Only these: others come and go with whatever else the programs do.
        for reason in ("NO_SOCKET", "SOCKET_RCVBUFF", "NETFILTER_DROP"):
            print(f"{reason}: {counts.get(reason, 0)}")


if __name__ == "__main__":
    command, *arguments = sys.argv[1:] or ["help"]
    commands = {"load": load, "route": route, "unroute": unroute, "backends": backends,
                "show": show, "forget": shutil.rmtree}
    if command not in commands:
        sys.exit(__doc__)
    commands[command](*arguments)
