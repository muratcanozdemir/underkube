echo '== a shell reports death by signal N as 128+N =='
for sig in TERM KILL INT SEGV; do
	sh -c "kill -$sig \$\$"; echo "SIG$sig -> $?"
done
sh -c 'exit 137'; echo "a plain exit(137) -> $?  (nobody was killed)"

echo
echo '== PID 1 of a PID namespace ignores signals it has no handler for =='
unshare --pid --fork --mount-proc sleep 30 2>/dev/null &
parent=$!
sleep 0.5
child=$(pgrep -P $parent)
kill -TERM "$child"; sleep 0.5
kill -0 "$child" 2>/dev/null && echo "after SIGTERM: still alive"
kill -KILL "$child"; wait $parent 2>/dev/null
kill -0 "$child" 2>/dev/null || echo "after SIGKILL: gone"

echo
echo '== the same program with a handler stops at once =='
unshare --pid --fork --mount-proc python3 -c '
import signal, sys, time
signal.signal(signal.SIGTERM, lambda *_: (print("got SIGTERM, finishing up", flush=True), sys.exit(0)))
open("/tmp/handler-ready", "w").close()
time.sleep(30)' &
parent=$!
until [ -e /tmp/handler-ready ]; do sleep 0.1; done
rm /tmp/handler-ready
kill -TERM "$(pgrep -P $parent)"; wait $parent; echo "status $?"
