/* A Service without kube-proxy: at the node's end of the client's veth,
 * translate a connection to the Service's address to one backend on the way in,
 * and translate the replies back on the way out. Everything between sees only the
 * backend, in both directions, so the node's own connection tracker stays
 * content. One service, TCP, and no IP options. */
#include <linux/tcp.h>
#include "packet.h"

#define TCP_AT(field) (ETH_HLEN + sizeof(struct iphdr) + offsetof(struct tcphdr, field))

struct address {
	__u32 ip;
	__u32 port; /* network byte order, in the low half */
};
struct service {
	struct address address;
	__u32 backends; /* how many */
	__u32 next;     /* whose turn it is */
};
struct connection {
	__u32 client, backend;
	__u16 client_port, backend_port;
};

struct {
	__uint(type, BPF_MAP_TYPE_ARRAY);
	__uint(max_entries, 1);
	__type(key, __u32);
	__type(value, struct service);
} service SEC(".maps");

struct {
	__uint(type, BPF_MAP_TYPE_ARRAY);
	__uint(max_entries, 8);
	__type(key, __u32);
	__type(value, struct address);
} backends SEC(".maps");

/* The connection tracking that conntrack does for kube-proxy's rules. */
struct {
	__uint(type, BPF_MAP_TYPE_LRU_HASH);
	__uint(max_entries, 1024);
	__type(key, struct connection);   /* backend is 0: not chosen yet */
	__type(value, struct address);    /* the backend */
} chosen SEC(".maps");

struct {
	__uint(type, BPF_MAP_TYPE_LRU_HASH);
	__uint(max_entries, 1024);
	__type(key, struct connection);
	__type(value, struct address);    /* the Service */
} replies SEC(".maps");

/* Rewrite one end of the packet: the address and port at the offsets given. */
static __always_inline void rewrite(struct __sk_buff *skb, int ip_at, int port_at,
				    __u32 old_ip, __u16 old_port, struct address *to)
{
	__u32 new_ip = to->ip;
	__u16 new_port = to->port;

	bpf_l4_csum_replace(skb, TCP_AT(check), old_ip, new_ip, BPF_F_PSEUDO_HDR | 4);
	bpf_l4_csum_replace(skb, TCP_AT(check), old_port, new_port, 2);
	bpf_l3_csum_replace(skb, IP_AT(check), old_ip, new_ip, 4);
	bpf_skb_store_bytes(skb, ip_at, &new_ip, 4, 0);
	bpf_skb_store_bytes(skb, port_at, &new_port, 2, 0);
}

SEC("tc")
int translate(struct __sk_buff *skb)
{
	struct iphdr *ip = ipv4(skb);
	__u32 zero = 0;

	if (!ip || ip->protocol != IPPROTO_TCP || ip->ihl != 5)
		return TC_ACT_OK;
	struct tcphdr *tcp = (void *)(ip + 1);
	if ((void *)(tcp + 1) > (void *)(long)skb->data_end)
		return TC_ACT_OK;
	__u32 from = ip->saddr, to = ip->daddr;
	__u16 from_port = tcp->source, to_port = tcp->dest;

	struct service *s = bpf_map_lookup_elem(&service, &zero);
	if (!s || !s->backends)
		return TC_ACT_OK;

	if (to == s->address.ip && to_port == s->address.port) {
		struct connection key = { .client = from, .client_port = from_port };
		struct address *backend = bpf_map_lookup_elem(&chosen, &key);
		if (!backend) {
			/* Round robin. Not atomic: two CPUs may give one backend two turns. */
			__u32 turn = s->next++ % s->backends;
			backend = bpf_map_lookup_elem(&backends, &turn);
			if (!backend)
				return TC_ACT_OK;
			bpf_map_update_elem(&chosen, &key, backend, BPF_ANY);
			struct connection back = { .client = from, .client_port = from_port,
						   .backend = backend->ip, .backend_port = backend->port };
			bpf_map_update_elem(&replies, &back, &s->address, BPF_ANY);
		}
		rewrite(skb, IP_AT(daddr), TCP_AT(dest), to, to_port, backend);
		return TC_ACT_OK;
	}

	struct connection key = { .client = to, .client_port = to_port,
				  .backend = from, .backend_port = from_port };
	struct address *original = bpf_map_lookup_elem(&replies, &key);
	if (original)
		rewrite(skb, IP_AT(saddr), TCP_AT(source), from, from_port, original);
	return TC_ACT_OK;
}

char LICENSE[] SEC("license") = "Dual MIT/GPL";
