. /lab/cgroup.sh
burn='
import time, sys
end = time.monotonic() + float(sys.argv[1]); worst = 0; last = time.monotonic(); n = 0
while (now := time.monotonic()) < end:
    worst = max(worst, now - last); last = now
print(f"used {time.process_time():.2f} CPU-seconds in {sys.argv[1]} s; longest pause {worst*1000:.0f} ms")'

echo '== quota 20 ms in every 100 ms (a limit of 200m) =='
mkdir $CG/app
echo '20000 100000' >$CG/app/cpu.max
in_cgroup app python3 -c "$burn" 3
grep -E '^(usage_usec|nr_periods|nr_throttled|throttled_usec)' $CG/app/cpu.stat

echo
echo '== weights: two busy processes on one CPU, 100 against 300 =='
mkdir $CG/a $CG/b
echo 100 >$CG/a/cpu.weight
echo 300 >$CG/b/cpu.weight
in_cgroup a taskset -c 0 python3 -c "$burn" 4 &
in_cgroup b taskset -c 0 python3 -c "$burn" 4 &
wait
for g in a b; do echo "$g: $(awk '/^usage_usec/ {printf "%.1f", $2/1e6}' $CG/$g/cpu.stat) CPU-seconds"; done

echo
echo '== weight 100 alone on that CPU: a request is not a ceiling =='
in_cgroup a taskset -c 0 python3 -c "$burn" 2
