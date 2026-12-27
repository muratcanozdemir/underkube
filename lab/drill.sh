# Sourced by the drills. A drill defines brief, setup, check and solve, and ends
# with `drill NAME "$@"`. With no argument it breaks the machine and leaves you
# in a shell; with `solved` it shows the fault, repairs it and checks again.
mkdir -p /tmp/drill

# running NAME: is the process whose id setup noted still there, and not stopped?
running() {
	case $(ps -o stat= -p "$(cat /tmp/drill/$1.pid)") in
	'' | T* | Z*) return 1 ;;
	esac
}

# report WHAT COMMAND...: one line of a check, which fails if the command does.
report() {
	what=$1
	shift
	if "$@"; then echo "ok   $what"; else
		echo "FAIL $what"
		failed=1
	fi
}

verdict() {
	bad=${failed:-0}
	failed=0
	if [ "$bad" = 0 ]; then echo 'repaired'; else
		echo 'not yet'
		return 1
	fi
}

drill() {
	case ${2:-} in
	check) check ;;
	solved)
		setup
		echo '== as you find it =='
		check || true
		echo
		echo '== the repair =='
		solve
		echo
		check
		;;
	*)
		setup
		printf '#!/bin/sh\nexec sh /lab/%s.sh check\n' "$1" >/tmp/drill/check
		chmod +x /tmp/drill/check
		printf "PS1='drill# '\nPATH=/tmp/drill:\$PATH\n" >/tmp/drill/rc
		echo
		brief
		echo "Type 'check' to test your repair, and 'exit' to leave."
		DRILL=$1 bash --rcfile /tmp/drill/rc -i
		;;
	esac
}
