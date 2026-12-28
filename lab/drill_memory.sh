. /lab/drill.sh

brief() {
	echo 'A worker that needs 40 MiB is killed, under a limit of 64 MiB:'
	echo '    sh /tmp/drill/worker.sh'
	echo 'Make it finish. Keep the limit, and keep everything that runs, running.'
}

# The worker, kept here too: the check runs this, whatever became of the file.
WORKER=$(
	cat <<'SH'
sh -c 'echo $$ >/sys/fs/cgroup/app/cgroup.procs
	exec python3 -c "held = bytearray(1) * (40 << 20); print(\"worker: done\")"'
SH
)

setup() {
	. /lab/cgroup.sh
	mkdir $CG/app
	echo 64M >$CG/app/memory.max
	echo 0 >$CG/app/memory.swap.max
	mount -t tmpfs -o size=48m none /mnt
	printf "# Runs the worker in the service's cgroup.\n%s\n" "$WORKER" >/tmp/drill/worker.sh
	cat >/tmp/drill/report-writer.sh <<'SH'
# Writes a report now and then, for somebody else to collect and remove.
n=0
while :; do
	if [ "$(du -sm /mnt | cut -f1)" -lt 40 ]; then
		n=$((n + 1))
		dd if=/dev/zero of=/mnt/report-$n.dat bs=1M count=4 status=none
	fi
	sleep 0.3
done
SH
	echo 'rm -f /mnt/*.tmp' >/tmp/drill/clean.sh
	echo 'while :; do sh /tmp/drill/clean.sh; sleep 0.2; done' >/tmp/drill/cleaner.sh
	# Not in_cgroup, so that the id noted is the writer's own.
	sh -c 'echo $$ >/sys/fs/cgroup/app/cgroup.procs
		exec sh /tmp/drill/report-writer.sh' >/dev/null 2>&1 &
	echo $! >/tmp/drill/writer.pid
	sh /tmp/drill/cleaner.sh >/dev/null 2>&1 &
	echo $! >/tmp/drill/cleaner.pid
	until [ "$(du -sm /mnt | cut -f1)" -ge 40 ]; do sleep 0.5; done
}

finishes() { sh -c "$WORKER" >/dev/null 2>&1; }

check() {
	report 'the limit is still 64 MiB' [ "$(cat /sys/fs/cgroup/app/memory.max)" = 67108864 ]
	report 'the report writer is running' running writer
	report 'the cleaner is running' running cleaner
	report 'the report writer is still in the service' grep -qxF "$(cat /tmp/drill/writer.pid)" /sys/fs/cgroup/app/cgroup.procs
	sleep 3 # long enough for anything only removed once to come back
	report 'the worker finishes' finishes
	verdict
}

solve() {
	echo 'the cleaner removes *.tmp, and the writer writes *.dat:'
	sed -i 's/\.tmp/.dat/' /tmp/drill/clean.sh
	cat /tmp/drill/clean.sh
}

drill drill_memory "$@"
