"""A reverse proxy in forty lines, to see where 502, 503 and 504 come from."""

import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def proxy(backends, timeout=1.0):
    """A server that sends each GET to the first of backends, a list of ports
    that the caller may change: an empty list is a Service with no endpoints."""

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if not backends:
                return self.reply(503, b"no healthy upstream")
            upstream = http.client.HTTPConnection("127.0.0.1", backends[0], timeout=timeout)
            try:
                upstream.request("GET", self.path)
                response = upstream.getresponse()
                self.reply(response.status, response.read())
            except TimeoutError:
                self.reply(504, b"upstream did not answer in time")
            except (OSError, http.client.HTTPException) as error:
                self.reply(502, f"bad answer from upstream: {type(error).__name__}".encode())
            finally:
                upstream.close()

        def reply(self, status, body):
            self.send_response(status)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    return ThreadingHTTPServer(("127.0.0.1", 0), Handler)
