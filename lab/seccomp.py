"""Forbid one system call to this process, as a seccomp profile does (x86)."""

import ctypes, os, struct, sys

LOAD, JEQ, RET = 0x20, 0x15, 0x06
ALLOW, ERRNO, EPERM = 0x7FFF0000, 0x00050000, 1
# A filter sees numbers, and they differ between architectures: (arch, mkdir).
NUMBERS = {"x86_64": (0xC000003E, 83), "i686": (0x40000003, 39)}
if os.uname().machine not in NUMBERS:
    sys.exit("this filter is written for x86")
ARCH, SYS_MKDIR = NUMBERS[os.uname().machine]


def op(code, k, jt=0, jf=0):
    return struct.pack("HBBI", code, jt, jf, k)


program = b"".join([
    op(LOAD, 4),                    # the architecture
    op(JEQ, ARCH, jf=3),          # another one: allow (a real profile kills)
    op(LOAD, 0),                    # the system call number
    op(JEQ, SYS_MKDIR, jf=1),
    op(RET, ERRNO | EPERM),
    op(RET, ALLOW),
])


class Prog(ctypes.Structure):
    _fields_ = [("length", ctypes.c_ushort), ("filter", ctypes.c_char_p)]


libc = ctypes.CDLL(None, use_errno=True)
prog = Prog(len(program) // 8, program)
PR_SET_NO_NEW_PRIVS, PR_SET_SECCOMP, FILTER = 38, 22, 2
assert libc.prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) == 0
assert libc.prctl(PR_SET_SECCOMP, FILTER, ctypes.byref(prog)) == 0
try:
    os.mkdir("/tmp/never")
except PermissionError as error:
    print("mkdir:", error.strerror, f"(uid {os.getuid()})")
with open("/proc/self/status") as status:
    print(*(line.strip() for line in status if line.startswith(("Seccomp:", "NoNewPrivs"))), sep="\n")
