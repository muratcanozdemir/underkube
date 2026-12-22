# Sourced by the experiments that need cgroups. A cgroup that has processes in
# it cannot hand controllers to its children, so move ourselves into a leaf.
CG=/sys/fs/cgroup
mkdir -p $CG/shell
for p in $(cat $CG/cgroup.procs); do echo "$p" >$CG/shell/cgroup.procs 2>/dev/null || true; done
echo "+cpu +memory +pids" >$CG/cgroup.subtree_control

# in_cgroup NAME CMD...: run CMD inside the child cgroup NAME.
in_cgroup() {
	g=$CG/$1
	shift
	sh -c 'echo $$ >"$0/cgroup.procs"; exec "$@"' "$g" "$@"
}
