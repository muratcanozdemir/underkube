. /lab/cgroup.sh
busy='import time
end = time.monotonic() + 10
while time.monotonic() < end: pass'
for n in 1 4; do
	mkdir $CG/p$n
	echo "== $n busy processes on one CPU =="
	for i in $(seq $n); do in_cgroup p$n taskset -c 0 python3 -c "$busy" & done
	sleep 9
	echo "cpu.pressure:"; cat $CG/p$n/cpu.pressure
	wait
done
