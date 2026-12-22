# MTU

**Symptom:** connecting works and small requests work. Large responses hang.
TLS handshakes stall.

## Mechanism

Each link has a largest packet, the MTU. An overlay's wrapper takes space
(50 bytes for VXLAN over IPv4), so the Pod's MTU must be that much smaller than
the node's. TCP normally learns the path's limit from ICMP "fragmentation
needed" messages. Where those are filtered, or a bridge simply drops the frame,
large packets vanish and small ones pass.

## Without Kubernetes

```sh
{{#include ../lab/mtu.sh}}
```

```text
{{#include ../lab/out/mtu.txt}}
```

<div class="vm-lab" data-lab="mtu"></div>

The drop is silent: no error reaches the sender. (A packet a few bytes over,
up to the room for a VLAN tag, can still pass a veth, so probe well above and
below the limit.)

## Diagnosing

`ping -M do -s <size>` across the path finds the largest packet that passes.
Compare `ip link` MTUs on the Pod, its veth, the tunnel interface and the node.
`ss -ti` shows the segment size a connection is using.

## Change one thing

Lower the MTU on `a`'s side too: `ip -n a link set eth0 mtu 1400`. A large ping
that may not be fragmented now fails at once, with `message too long`, and one
that may is split and gets through. The sender knows the limit of its own link,
and only of that.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
