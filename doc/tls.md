# TLS

**Symptom:** certificate errors, or a handshake that times out.

## Mechanism

TLS runs over an established TCP connection. A handshake **timeout** therefore
comes after connecting worked: look at [MTU](mtu.md), or a server too busy to
answer. A certificate **error** is the client's judgement, on three separate
grounds: does the chain end in a root it trusts, is the name it asked for in
the certificate's Subject Alternative Names, and is the time within the
validity period, by *the client's* clock.

## Without Kubernetes

```sh
{{#include ../lab/tls.sh}}
```

```text
{{#include ../lab/out/tls.txt}}
```

<div class="vm-lab" data-lab="tls"></div>

One certificate, four answers. It verifies with the right authority and name;
`hostname mismatch` (62) is the name, `unable to get local issuer certificate`
(20) is the chain, and `certificate has expired` (10) is the clock, here moved
forward with `-attime`. The number tells you which of the three to fix.

## In Kubernetes

A Service has several names: `web`, `web.default`, `web.default.svc` and the
full one. A certificate is good only for those listed in it. Clusters run their
own certificate authorities, which an image's trust store does not contain.
Admission webhooks with an expired certificate block the API requests they
guard.

## Diagnosing

```sh
openssl s_client -connect host:443 -servername host </dev/null | openssl x509 -noout -dates -issuer -ext subjectAltName
```

`curl -k` proves only that the trouble is in verification. It does not say which
of the three.

## Change one thing

Sign the certificate without `-extfile san`, so that it has no Subject
Alternative Names. OpenSSL then falls back to the common name: `web` verifies and
`web.default.svc` is a mismatch. Do not rely on the fallback: Go and browsers
ignore the common name.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
