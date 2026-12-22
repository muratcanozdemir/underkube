# DNS and ndots:5

**Symptom:** calls to external services are slow or fail now and then; DNS
servers get far more queries than you expect.

## Mechanism

Name resolution happens in the C library (or the language's own resolver),
reading `/etc/resolv.conf`. With `ndots:5`, a name with fewer than five dots is
tried with each **search** suffix first, and as written only after they all
fail. Each try asks for both IPv4 and IPv6.

```python
{{#include ../src/dns_search.py}}
```

```python
from dns_search import queries

search = ["default.svc.cluster.local", "svc.cluster.local", "cluster.local"]
assert len(queries("api.example.com", search, ndots=5, exists={"api.example.com"})) == 8
assert len(queries("api.example.com.", search, ndots=5, exists={"api.example.com"})) == 2
```

## Try it

Count the queries for a name. Add a trailing dot to it, or change `ndots`.

```python,demo
from dns_search import queries

name = "api.example.com"
ndots = 5     # 0..6
search = ["default.svc.cluster.local", "svc.cluster.local", "cluster.local"]

sent = queries(name, search, ndots, exists={"api.example.com"})
for kind, candidate in sent:
    print(f"{kind:5}{candidate}")
print(len(sent), "queries")
```

## Without Kubernetes

A name server that logs what it is asked, and glibc asking it:

```python
{{#include ../lab/dns.py}}
```

```text
{{#include ../lab/out/dns.txt}}
```

<div class="vm-lab" data-lab="dns"></div>

Eight queries for one lookup, two with a trailing dot. In the last case the
server says nothing, and the delay is the timeout times the attempts. The
glibc defaults are 5 seconds and 2, so **a lookup that takes almost exactly 5
seconds is a lost packet**, not a slow server.

The order and the parallelism differ between resolvers: musl (Alpine) and Go's
built-in resolver do not behave exactly as glibc does.

## In Kubernetes

The kubelet writes the file, according to the Pod's `dnsPolicy`.

```sh
{{#include ../k8s/dns.sh}}
```

```text
{{#include ../k8s/out/dns.txt}}
```

The lookup asked for IPv4 only, so there is one query for each name. The last
one went on to the real upstream server.

## Diagnosing

- Read the Pod's `/etc/resolv.conf` first.
- Turn on CoreDNS's `log` plugin briefly and count queries per lookup.
- Time the lookup apart from the connection (`curl -w '%{time_namelookup}'`).
- Fixes: a trailing dot, a lower `ndots` in `dnsConfig`, reusing connections,
  a caching resolver on each node.

`ndots:5` exists so that `service`, `service.namespace` and the longer forms
all work. Lowering it can break short names that have dots.

## Change one thing

In the experiment, look up `api.example.org`, which does not exist, with
`ndots:2`. The name is now tried as written first, but the search suffixes are
still tried after it: eight queries, as before. `ndots` sets the order, and
saves queries only for names that are found.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
