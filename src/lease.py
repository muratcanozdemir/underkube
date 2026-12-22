"""Leader election on a lease, and why the thing being written to must check."""

from watch import Conflict


class Candidate:
    def __init__(self, name, store, duration=15):
        self.name, self.store, self.duration = name, store, duration
        self.seen = (None, 0)       # the lease's version, and when we first saw it
        self.renewed = None         # by our own clock
        self.token = 0

    def tick(self, now):
        """Try to take or keep the lease."""
        version, lease = self.store.objects.get("lease", (0, None))
        if version != self.seen[0]:
            self.seen = (version, now)
        # Another's lease has run out when it has not changed for its duration,
        # measured by our clock alone: two clocks are never compared.
        if lease and lease["holder"] != self.name and now - self.seen[1] < self.duration:
            return False
        changed = not lease or lease["holder"] != self.name
        token = (lease["token"] if lease else 0) + changed
        try:
            written = self.store.put("lease", {"holder": self.name, "token": token}, expect=version)
        except Conflict:
            return False
        self.seen, self.renewed, self.token = (written, now), now, token
        return True

    def believes_leader(self, now):
        return self.renewed is not None and now - self.renewed < self.duration


class Resource:
    """Refuses a writer whose token is older than one it has already seen."""

    def __init__(self):
        self.token, self.log = 0, []

    def write(self, token, value):
        if token < self.token:
            raise Conflict(f"token {token} is stale: {self.token} has written")
        self.token = token
        self.log.append(value)
