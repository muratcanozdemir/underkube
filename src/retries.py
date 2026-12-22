"""What retries do to a service that is already failing."""


def attempts_at_bottom(layers, tries):
    """One request through this many layers, each trying this many times, when
    the bottom one always fails."""
    return tries ** layers


def queue(arrivals, capacity, timeout, retries, seconds, outage=range(0)):
    """A server with a queue. Clients give up after timeout seconds and send
    again; the server does not know, and serves the abandoned request anyway.
    Returns the useful answers given in each second."""
    waiting, useful = [], []      # (sent at, tries left)
    for now in range(seconds):
        waiting += [(now, retries)] * arrivals
        for sent, left in list(waiting):
            if left and now - sent == timeout:
                waiting.append((now, left - 1))
        done = 0 if now in outage else capacity
        served, waiting = waiting[:done], waiting[done:]
        useful.append(sum(now - sent < timeout for sent, _ in served))
    return useful
