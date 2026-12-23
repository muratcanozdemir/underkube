/* Which connections did the kernel have to send something on again? */
#include "tracepoint.h"

/* The order of RETRANSMITS in load.py. */
enum { SOURCE_PORT, DESTINATION_PORT, SOURCE, DESTINATION, STATE };

struct key {
	__u8 source[4], destination[4];
	__u16 destination_port;
	__u16 state; /* SYN_SENT while connecting, ESTABLISHED after */
};

struct {
	__uint(type, BPF_MAP_TYPE_HASH);
	__uint(max_entries, 256);
	__type(key, struct key);
	__type(value, __u64);
} retransmits SEC(".maps");

SEC("tp/tcp/tcp_retransmit_skb")
int retransmitted(void *record)
{
	struct key key = {};
	__u32 state = 0;
	__u64 one = 1, *count;

	field(key.source, 4, record, SOURCE);
	field(key.destination, 4, record, DESTINATION);
	field(&key.destination_port, 2, record, DESTINATION_PORT);
	field(&state, sizeof(state), record, STATE);
	key.state = state;
	count = bpf_map_lookup_elem(&retransmits, &key);
	if (count)
		__sync_fetch_and_add(count, 1);
	else
		bpf_map_update_elem(&retransmits, &key, &one, BPF_ANY);
	return 0;
}

char LICENSE[] SEC("license") = "Dual MIT/GPL";
