/* A Pod network's data path: at the node end of each Pod's veth, send a packet
 * straight to the interface that leads to its destination, past the node's
 * routing and firewall. */
#include "packet.h"

struct route {
	__u32 ifindex; /* the interface to send it out of */
	__u32 nexthop; /* another node's address, or 0 for a Pod on this node */
	__u64 packets;
};

struct {
	__uint(type, BPF_MAP_TYPE_HASH);
	__uint(max_entries, 64);
	__type(key, __u32); /* the destination address */
	__type(value, struct route);
} pods SEC(".maps");

SEC("tc")
int forward(struct __sk_buff *skb)
{
	struct iphdr *ip = ipv4(skb);
	struct route *route;

	if (!ip || ip->ttl <= 1)
		return TC_ACT_OK; /* not ours: let the stack have it */
	__u32 destination = ip->daddr;
	route = bpf_map_lookup_elem(&pods, &destination);
	if (!route)
		return TC_ACT_OK;
	__sync_fetch_and_add(&route->packets, 1);

	/* A router counts down the time to live, and repairs the checksum. */
	__u16 before = bpf_htons(ip->ttl << 8), after = bpf_htons((ip->ttl - 1) << 8);
	__u8 ttl = ip->ttl - 1;
	bpf_l3_csum_replace(skb, IP_AT(check), before, after, 2);
	bpf_skb_store_bytes(skb, IP_AT(ttl), &ttl, 1, 0);

	/* The kernel fills in the Ethernet addresses, from its neighbour table. */
	if (!route->nexthop)
		return bpf_redirect_neigh(route->ifindex, NULL, 0, 0);
	struct bpf_redir_neigh next = { .nh_family = 2 /* AF_INET */, .ipv4_nh = route->nexthop };
	return bpf_redirect_neigh(route->ifindex, &next, sizeof(next), 0);
}

char LICENSE[] SEC("license") = "Dual MIT/GPL";
