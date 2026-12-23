/* What a service mesh does to a Pod, with eBPF: every connection that the
 * application opens goes to a proxy in the same Pod instead, and the proxy can
 * still ask where it was meant to go. Attached to the Pod's cgroup. */
#include <linux/bpf.h>
#include <linux/in.h>
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_endian.h>

#define PROXY_PORT 15001
#define PROXY_USER 1337 /* the proxy's own connections are left alone */
#define SOL_IP 0
#define SO_ORIGINAL_DST 80

struct destination {
	__u32 ip, port; /* network byte order */
};

struct {
	__uint(type, BPF_MAP_TYPE_LRU_HASH);
	__uint(max_entries, 1024);
	__type(key, __u64); /* the socket */
	__type(value, struct destination);
} by_socket SEC(".maps");

struct {
	__uint(type, BPF_MAP_TYPE_LRU_HASH);
	__uint(max_entries, 1024);
	__type(key, __u32); /* the port the connection comes from */
	__type(value, struct destination);
} by_port SEC(".maps");

/* At connect(): note where it was going, and send it to the proxy. */
SEC("cgroup/connect4")
int connecting(struct bpf_sock_addr *ctx)
{
	__u64 socket = bpf_get_socket_cookie(ctx);
	struct destination to = { .ip = ctx->user_ip4, .port = ctx->user_port };

	if (ctx->protocol != IPPROTO_TCP || (__u32)bpf_get_current_uid_gid() == PROXY_USER)
		return 1; /* 1 lets the call go on */
	if ((bpf_ntohl(ctx->user_ip4) >> 24) == 127)
		return 1;
	bpf_map_update_elem(&by_socket, &socket, &to, BPF_ANY);
	ctx->user_ip4 = bpf_htonl(0x7f000001);
	ctx->user_port = bpf_htons(PROXY_PORT);
	return 1;
}

/* Before the SYN leaves, the source port is known: that is all the proxy will
 * see of this socket. */
SEC("sockops")
int connected(struct bpf_sock_ops *ctx)
{
	if (ctx->op != BPF_SOCK_OPS_TCP_CONNECT_CB)
		return 1;
	__u64 socket = bpf_get_socket_cookie(ctx);
	struct destination *to = bpf_map_lookup_elem(&by_socket, &socket);
	__u32 port = ctx->local_port;

	if (to)
		bpf_map_update_elem(&by_port, &port, to, BPF_ANY);
	return 1;
}

/* The proxy asks with getsockopt(SO_ORIGINAL_DST), the question it would ask
 * after an iptables REDIRECT, and is answered from the map. */
SEC("cgroup/getsockopt")
int asked(struct bpf_sockopt *ctx)
{
	struct sockaddr_in *answer = ctx->optval;
	struct bpf_sock *sk = ctx->sk;

	if (ctx->level != SOL_IP || ctx->optname != SO_ORIGINAL_DST || !sk)
		return 1;
	__u32 port = bpf_ntohs(sk->dst_port);
	struct destination *to = bpf_map_lookup_elem(&by_port, &port);
	if (!to || (void *)(answer + 1) > ctx->optval_end)
		return 1;
	answer->sin_family = 2; /* AF_INET */
	answer->sin_port = to->port;
	answer->sin_addr.s_addr = to->ip;
	ctx->optlen = sizeof(*answer);
	/* The two fields are neighbours, and the verifier refuses one write to both. */
	__asm__ volatile("" ::: "memory");
	ctx->retval = 0;
	return 1;
}

char LICENSE[] SEC("license") = "Dual MIT/GPL";
