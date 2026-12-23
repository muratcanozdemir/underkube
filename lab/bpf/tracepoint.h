/* A tracepoint's record has different offsets on different kernels and
 * architectures. The kernel publishes them in /sys/kernel/tracing/events/.../format;
 * load.py reads that and puts the ones a program needs into `offsets`. It is what
 * CO-RE does from the kernel's BTF, done by hand, for kernels without BTF. */
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

struct {
	__uint(type, BPF_MAP_TYPE_ARRAY);
	__uint(max_entries, 8);
	__type(key, __u32);
	__type(value, __u32);
} offsets SEC(".maps");

static __always_inline void field(void *to, __u32 size, void *record, __u32 which)
{
	__u32 *offset = bpf_map_lookup_elem(&offsets, &which);

	if (offset)
		bpf_probe_read_kernel(to, size, record + (*offset & 0xff));
}
