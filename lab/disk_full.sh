mount -t tmpfs -o size=64m,nr_inodes=100 none /mnt
cd /mnt
echo '== out of inodes, with all the bytes free =='
python3 -c '
i = 0
try:
    while True:
        open(f"f{i}", "w").close(); i += 1
except OSError as e:
    print(f"file number {i + 1}: {e.strerror} (errno {e.errno})")'
df -h . | tail -1
df -i . | tail -1
rm -f f*

echo
echo '== a deleted file that is still open keeps its space =='
python3 -c '
import os, subprocess
f = open("log", "wb"); f.write(b"x" * (40 << 20)); f.flush()
os.unlink("log")
def show(label):
    du = subprocess.check_output(["du", "-sm", "."]).split()[0].decode()
    s = os.statvfs(".")
    print(f"{label}: du says {du} MiB, the filesystem says {(s.f_blocks - s.f_bfree) * s.f_frsize >> 20} MiB used")
show("after rm")
print(os.readlink(f"/proc/self/fd/{f.fileno()}"))
f.close()
show("after close")'
