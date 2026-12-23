/* How long do threads named "victim" wait for a CPU when they could run: from
 * being woken, or pushed off a CPU, until they are on one again. */
#include "tracepoint.h"

/* The order of RUNQLAT in load.py. */
enum { WAKEUP_PID, WAKEUP_COMM, PREV_PID, PREV_COMM, PREV_STATE, NEXT_PID };

struct wait {
	__u64 total_ns, longest_ns;
	__u64 short_ones, medium_ones, long_ones; /* below 1 ms, up to 20 ms, more */
};

struct {
	__uint(type, BPF_MAP_TYPE_HASH);
	__uint(max_entries, 128);
	__type(key, __u32);
	__type(value, __u64);
} since SEC(".maps"); /* when each waiting thread began to wait */

struct {
	__uint(type, BPF_MAP_TYPE_ARRAY);
	__uint(max_entries, 1);
	__type(key, __u32);
	__type(value, struct wait);
} waits SEC(".maps");

static __always_inline int is_victim(void *record, __u32 which)
{
	char comm[16] = {};

	field(comm, sizeof(comm), record, which);
	return !__builtin_memcmp(comm, "victim", 7);
}

static __always_inline void begin(__u32 pid)
{
	__u64 now = bpf_ktime_get_ns();

	bpf_map_update_elem(&since, &pid, &now, BPF_ANY);
}

SEC("tp/sched/sched_wakeup")
int woken(void *record)
{
	__u32 pid = 0;

	if (is_victim(record, WAKEUP_COMM)) {
		field(&pid, sizeof(pid), record, WAKEUP_PID);
		begin(pid);
	}
	return 0;
}

SEC("tp/sched/sched_switch")
int switched(void *record)
{
	__u32 pid = 0, zero = 0;
	long state = 1;

	/* Leaving the CPU while still runnable: it is waiting again. None of the
	 * low bits, the reasons to sleep, is set; a preempted thread has a higher one. */
	field(&state, sizeof(state), record, PREV_STATE);
	if (!(state & 0xff) && is_victim(record, PREV_COMM)) {
		field(&pid, sizeof(pid), record, PREV_PID);
		begin(pid);
	}

	field(&pid, sizeof(pid), record, NEXT_PID);
	__u64 *start = bpf_map_lookup_elem(&since, &pid);
	struct wait *w = bpf_map_lookup_elem(&waits, &zero);
	if (!start || !w)
		return 0;
	__u64 ns = bpf_ktime_get_ns() - *start;
	bpf_map_delete_elem(&since, &pid);
	w->total_ns += ns;
	if (ns > w->longest_ns)
		w->longest_ns = ns;
	if (ns < 1000000)
		w->short_ones++;
	else if (ns < 20000000)
		w->medium_ones++;
	else
		w->long_ones++;
	return 0;
}

char LICENSE[] SEC("license") = "Dual MIT/GPL";
