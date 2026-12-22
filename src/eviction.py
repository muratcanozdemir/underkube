"""The order in which the kubelet evicts Pods when a node is short of memory."""

from dataclasses import dataclass


@dataclass
class Running:
    name: str
    usage: int          # MiB in use
    request: int = 0
    priority: int = 0


def ranking(pods):
    """First to go first: those over their request, then the lowest priority,
    then the furthest over."""
    return sorted(pods, key=lambda p: (p.usage <= p.request, p.priority, p.request - p.usage))
