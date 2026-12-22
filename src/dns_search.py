"""The names a glibc-like resolver tries, in order."""


def candidates(name, search, ndots=1):
    if name.endswith("."):
        return [name[:-1]]
    expanded = [f"{name}.{suffix}" for suffix in search]
    if name.count(".") >= ndots:
        return [name, *expanded]
    return [*expanded, name]


def queries(name, search, ndots=1, exists=(), families=("A", "AAAA")):
    """Every query sent until a candidate exists."""
    sent = []
    for candidate in candidates(name, search, ndots):
        sent += [(family, candidate) for family in families]
        if candidate in exists:
            break
    return sent
