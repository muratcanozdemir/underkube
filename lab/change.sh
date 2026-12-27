# Sourced by the NAME.change.sh experiments: run NAME.sh with one thing changed,
# having first said what. It stops if the edit no longer matches anything.
change() {
	sed "$2" "/lab/$1.sh" >/tmp/changed.sh
	if cmp -s "/lab/$1.sh" /tmp/changed.sh; then
		echo "change: nothing in $1.sh to change" >&2
		exit 1
	fi
	echo "== the change to $1.sh =="
	diff "/lab/$1.sh" /tmp/changed.sh | grep '^[<>]'
	echo
	sh /tmp/changed.sh
}
