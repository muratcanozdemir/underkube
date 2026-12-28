. /lab/cgroup.sh
mkdir $CG/app
echo 64M >$CG/app/memory.max
echo 0 >$CG/app/memory.swap.max

echo '== allocate 1 MiB at a time under a 64 MiB limit =='
in_cgroup app python3 -u -c '
held = []
for i in range(1, 200):
    held.append(bytearray(b"x") * (1 << 20))
    if i % 20 == 0: print("holding", i, "MiB")'
echo "exit status $?"
cat $CG/app/memory.events

echo
echo '== virtual memory is not charged: map 1 GiB and touch none of it =='
in_cgroup app python3 -c '
import mmap
m = mmap.mmap(-1, 1 << 30)
print(f"mapped {len(m) >> 30} GiB; charged:", int(open("/sys/fs/cgroup/app/memory.current").read()) >> 20, "MiB")'

echo
echo '== page cache is charged, but given back under pressure =='
# Each block is written through to the disk. Pages still waiting to be written
# cannot be dropped, and on some kernels a fast writer is killed because of them.
mkdir $CG/cache
echo 64M >$CG/cache/memory.max
in_cgroup cache sh -c 'dd if=/dev/zero of=/var/tmp/big bs=1M count=200 oflag=dsync status=none'
echo "wrote 200 MiB under a 64 MiB limit, status $?"
echo "memory.current: $(($(cat $CG/cache/memory.current) >> 20)) MiB"
grep -E '^(anon|file) ' $CG/cache/memory.stat
grep -E '^oom_kill ' $CG/cache/memory.events

echo
echo '== a tmpfs file is memory too, and cannot be given back =='
mkdir $CG/shm
echo 64M >$CG/shm/memory.max
echo 0 >$CG/shm/memory.swap.max
mount -t tmpfs none /mnt
in_cgroup shm dd if=/dev/zero of=/mnt/big bs=1M count=200 status=none
echo "status $?"
grep -E '^oom_kill ' $CG/shm/memory.events
echo "the file is still there: $(du -m /mnt/big | cut -f1) MiB, still charged"
