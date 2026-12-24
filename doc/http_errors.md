# 502, 503 and 504

**Symptom:** the gateway answers with a 5xx that the application never logged.

## Mechanism

A proxy makes a second connection, and these codes report on that one.

| Code | The proxy is saying | Look for |
|---|---|---|
| 502 | I could not get a valid response: closed early, reset, and in most proxies refused | a crash, a restart, an idle connection the backend closed just as it was reused |
| 503 | I have nowhere to send this, or the service declines | no ready endpoints, overload protection |
| 504 | the backend did not answer in time | slow or stuck backend; timeouts that are shorter in front than behind |

Proxies differ in which code they use for which failure, so read the proxy's
own log, which records the reason.

## Without Kubernetes

Two real proxies, `nginx` and HAProxy, in front of the same four backends, with
one second allowed for each step:

```sh
{{#include ../lab/gateway.sh}}
```

```text
{{#include ../lab/out/gateway.txt}}
```

<div class="vm-lab" data-lab="gateway"></div>

The two agree when the backend hangs up (502) or says nothing (504). They
disagree when nothing is listening: `nginx` calls a refused connection 502, and
HAProxy calls it 503, the code it also uses when it has no server at all. So a
503 does not rule out a backend that is down, until you know which proxy sent
it. The logs keep apart what the codes merge: `Connection refused` and
`no live upstreams` in `nginx`, and in HAProxy the two letters at the end, `SC`
for a connection that the server side ended, `SH` for one it ended before the
headers, `sH` for a timeout waiting for them.

## A model of the proxy

```python
{{#include ../src/gateway.py}}
```

```python
import http.client
import socket
import threading
from gateway import proxy

backends = []
server = proxy(backends, timeout=0.2)
threading.Thread(target=server.serve_forever, daemon=True).start()

def status():
    connection = http.client.HTTPConnection(*server.server_address)
    connection.request("GET", "/")
    code = connection.getresponse().status
    connection.close()
    return code

assert status() == 503                       # no endpoints
with socket.create_server(("127.0.0.1", 0)) as silent:
    backends.append(silent.getsockname()[1])
    assert status() == 504                   # connected, but no answer
assert status() == 502                       # the backend is gone
server.shutdown()
server.server_close()
```

During a [rollout](rollouts.md), short bursts of 502 usually mean Pods that
exit before the proxy has stopped sending to them. See
[termination](signals.md).

## Diagnosing

1. Read the proxy's log. It says which of the three it met; the application's
   log may have nothing.
2. Ask the backend directly, then through the proxy, and compare:
   `curl -s -o /dev/null -w '%{http_code} %{time_total}\n' $URL`.
3. In a cluster, are there ready endpoints?

```sh
kubectl get endpointslices -l kubernetes.io/service-name=$SVC \
  -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]} ready={.conditions.ready}{"\n"}{end}'
```

4. For a 504, write down the timeout of the client, of each proxy and of the
   backend. A time in the log that is nearly always the same number is one of
   them.

## Change one thing

In the example, give the client a shorter timeout than the proxy:
`timeout=0.1` in `HTTPConnection`, against the proxy's 0.2. With the silent
backend the client gets no status at all, only its own timeout, and the proxy's
504 goes to nobody. A gateway's codes are seen only by clients that wait longer
than it does.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
