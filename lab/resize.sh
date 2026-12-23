. /lab/cgroup.sh
mkdir $CG/app
echo '20000 100000' >$CG/app/cpu.max
echo 64M >$CG/app/memory.max
echo 0 >$CG/app/memory.swap.max

# One process that holds 40 MiB and then keeps a CPU as busy as it is let.
in_cgroup app python3 -c '
held = bytearray(b"x") * (40 << 20)
while True: pass' &
pid=$!
sleep 1

# CPU time used, over the CPU time there was in the periods that went by. Both are
# the kernel's counts, so a slow machine does not skew the figure.
stat() { awk -v key="$1" '$1 == key {print $2}' $CG/app/cpu.stat; }
show() {
	usage=$(stat usage_usec) periods=$(stat nr_periods)
	sleep 2
	usage=$(($(stat usage_usec) - usage)) periods=$(($(stat nr_periods) - periods))
	echo "pid $pid  cpu.max $(cat $CG/app/cpu.max)  memory.max $(($(cat $CG/app/memory.max) >> 20)) MiB  used $(((usage + periods * 5000) / (periods * 10000) * 10))% of a CPU"
}

echo '== as started =='
show
echo
echo '== write new limits under the running process =='
echo '50000 100000' >$CG/app/cpu.max
echo 128M >$CG/app/memory.max
show
echo
echo '== lower memory.max below what it holds =='
echo 16M >$CG/app/memory.max
echo "the write succeeded, status $?"
wait $pid
echo "the process: exit status $?"
grep -E '^oom_kill ' $CG/app/memory.events
