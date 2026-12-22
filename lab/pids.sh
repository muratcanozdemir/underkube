. /lab/cgroup.sh
mkdir $CG/app
echo 20 >$CG/app/pids.max
in_cgroup app python3 -c '
import os, signal, time
children = []
try:
    while True:
        pid = os.fork()
        if pid == 0:
            time.sleep(30); os._exit(0)
        children.append(pid)
except OSError as e:
    print(f"fork number {len(children) + 1} failed: {e.strerror}")
for pid in children:
    os.kill(pid, signal.SIGKILL); os.waitpid(pid, 0)'
cat $CG/app/pids.events
