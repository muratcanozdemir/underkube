. /lab/cgroup.sh
mount -t bpf bpf /sys/fs/bpf
mount -t tracefs tracefs /sys/kernel/tracing 2>/dev/null || true
# One second of work, by a thread that calls itself "victim".
work='
import time
open("/proc/self/comm", "w").write("victim")
start, used = time.monotonic(), time.process_time()  # not counting how Python started
while time.process_time() - used < 0.5: pass
print(f"0.5 CPU-seconds of work took {time.monotonic() - start:.1f} s")'
measure() { # measure CGROUP
	python3 /bpf/load.py load /bpf/runqlat.o /sys/fs/bpf/runqlat
	in_cgroup "$1" taskset -c 0 python3 -c "$work"
	python3 /bpf/load.py show /sys/fs/bpf/runqlat
	python3 /bpf/load.py forget /sys/fs/bpf/runqlat
}
mkdir $CG/alone $CG/crowd $CG/limited

echo '== alone on a CPU =='
measure alone

echo
echo '== with three busy neighbours on the same CPU =='
for i in 1 2 3; do in_cgroup crowd taskset -c 0 sh -c 'while :; do :; done' & done
sleep 0.5
measure alone
# SIGPIPE is the one death that a shell does not announce.
kill -PIPE $(cat $CG/crowd/cgroup.procs)
wait

echo
echo '== alone again, under a limit of 200m =='
echo '20000 100000' >$CG/limited/cpu.max
measure limited
grep -E '^(nr_periods|nr_throttled)' $CG/limited/cpu.stat
