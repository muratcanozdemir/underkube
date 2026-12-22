"""An API server's store: versions, optimistic writes, watches, compaction; and
an informer that keeps a cache from them."""


class Conflict(Exception):
    """The object changed since it was read (HTTP 409)."""


class Gone(Exception):
    """The version asked for has been compacted away (HTTP 410)."""


class Store:
    def __init__(self):
        self.version, self.objects, self.history, self.compacted = 0, {}, [], 0

    def get(self, name):
        return self.objects[name]                   # (version, value)

    def put(self, name, value, expect=None):
        """Write; with expect, only if the object is still at that version."""
        current = self.objects.get(name, (0, None))[0]
        if expect is not None and expect != current:
            raise Conflict(f"{name} is at {current}, not {expect}")
        self.version += 1
        if value is None:
            del self.objects[name]
        else:
            self.objects[name] = (self.version, value)
        self.history.append((self.version, name, value))
        return self.version

    def list(self):
        return self.version, dict(self.objects)

    def watch(self, since):
        if since < self.compacted:
            raise Gone(f"version {since} is older than {self.compacted}")
        return [event for event in self.history if event[0] > since]

    def compact(self):
        self.compacted, self.history = self.version, []


class Informer:
    def __init__(self, store):
        self.store, self.lists = store, 0
        self.relist()

    def relist(self):
        self.lists += 1
        self.version, self.cache = self.store.list()

    def sync(self):
        """Take in what has happened; return the names that changed."""
        try:
            events = self.store.watch(self.version)
        except Gone:
            before = self.cache
            self.relist()
            return {n for n in before.keys() | self.cache.keys() if before.get(n) != self.cache.get(n)}
        for version, name, value in events:
            self.version = version
            if value is None:
                self.cache.pop(name, None)
            else:
                self.cache[name] = (version, value)
        return {name for _, name, _ in events}
