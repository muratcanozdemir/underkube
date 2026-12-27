. /lab/drill.sh

brief() {
	echo 'Nothing more can be written to /mnt, and du finds nothing large there.'
	echo 'Make room, and keep it: the log must go on being written and rotated.'
}

setup() {
	mount -t tmpfs -o size=20m none /mnt
	cat >/tmp/drill/writer.py <<'PY'
"""An application that logs, and opens its log again on SIGHUP."""
import signal, time

def reopen(*_):
    global log
    log = open("/mnt/app.log", "ab", buffering=0)

signal.signal(signal.SIGHUP, reopen)
reopen()
while True:
    try:
        log.write(b"x" * (1 << 19))
    except OSError:
        pass
    time.sleep(0.2)
PY
	cat >/tmp/drill/rotate.sh <<'SH'
# Throw the log away once it passes 4 MiB.
if [ "$(stat -c %s /mnt/app.log 2>/dev/null || echo 0)" -gt 4194304 ]; then
	rm /mnt/app.log
fi
SH
	echo 'while :; do sh /tmp/drill/rotate.sh; sleep 0.5; done' >/tmp/drill/rotator.sh
	python3 /tmp/drill/writer.py >/dev/null 2>&1 &
	echo $! >/tmp/drill/writer.pid
	sh /tmp/drill/rotator.sh >/dev/null 2>&1 &
	echo $! >/tmp/drill/rotator.pid
	until [ "$(used)" -ge 20 ]; do sleep 0.5; done
}

used() { df -m /mnt | awk 'NR == 2 {print $3}'; }

stays_small() {
	for i in $(seq 15); do
		[ "$(used)" -lt 12 ] || return 1
		sleep 1
	done
}

check() {
	report 'the application is running' running writer
	report 'the rotator is running' running rotator
	report 'the log is being written' [ -s /mnt/app.log ]
	report '/mnt stays under 12 MiB for 15 s' stays_small
	verdict
}

solve() {
	echo 'the rotator removed the log without telling the writer, which still has it open:'
	sed -i 's|^\trm /mnt/app.log$|&\n\tkill -HUP "$(cat /tmp/drill/writer.pid)"|' /tmp/drill/rotate.sh
	cat /tmp/drill/rotate.sh
	echo 'and, once, for the file already lost:'
	echo 'kill -HUP "$(cat /tmp/drill/writer.pid)"'
	kill -HUP "$(cat /tmp/drill/writer.pid)"
	sleep 1
}

drill drill_disk "$@"
