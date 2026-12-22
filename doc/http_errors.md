# 502, 503 and 504

**Symptom:** the gateway answers with a 5xx that the application never logged.

## Mechanism

A proxy makes a second connection, and these codes report on that one.

| Code | The proxy is saying | Look for |
|---|---|---|
| 502 | I could not get a valid response: refused, reset, or closed early | a crash, a restart, an idle connection the backend closed just as it was reused |
| 503 | I have nowhere to send this, or the service declines | no ready endpoints, overload protection |
| 504 | the backend did not answer in time | slow or stuck backend; timeouts that are shorter in front than behind |

Proxies differ in which code they use for which failure, so read the proxy's
own log, which records the reason.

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

## Change one thing

In the example, give the client a shorter timeout than the proxy:
`timeout=0.1` in `HTTPConnection`, against the proxy's 0.2. With the silent
backend the client gets no status at all, only its own timeout, and the proxy's
504 goes to nobody. A gateway's codes are seen only by clients that wait longer
than it does.
