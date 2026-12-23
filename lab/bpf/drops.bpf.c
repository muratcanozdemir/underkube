/* Why is the kernel throwing packets away? Counts the reasons, for the packets
 * that are dropped while a process of one cgroup is running. */
#include "tracepoint.h"

/* The order of DROPS in load.py. */
enum { REASON };

struct {
	__uint(type, BPF_MAP_TYPE_ARRAY);
	__uint(max_entries, 1);
	__type(key, __u32);
	__type(value, __u32);
} cgroup SEC(".maps"); /* its id; 0 counts every drop on the machine */

struct {
	__uint(type, BPF_MAP_TYPE_HASH);
	__uint(max_entries, 128);
	__type(key, __u32);
	__type(value, __u64);
} drops SEC(".maps");

SEC("tp/skb/kfree_skb")
int dropped(void *record)
{
	__u32 reason = 0, zero = 0;
	__u64 one = 1, *count;
	__u32 *wanted = bpf_map_lookup_elem(&cgroup, &zero);

	if (wanted && *wanted && *wanted != (__u32)bpf_get_current_cgroup_id())
		return 0;
	field(&reason, sizeof(reason), record, REASON);
	count = bpf_map_lookup_elem(&drops, &reason);
	if (count)
		__sync_fetch_and_add(count, 1);
	else
		bpf_map_update_elem(&drops, &reason, &one, BPF_ANY);
	return 0;
}

char LICENSE[] SEC("license") = "Dual MIT/GPL";
