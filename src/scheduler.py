"""A scheduler: filter the nodes that can take a Pod, score them, and preempt
when none can. It reads requests and never usage."""

from dataclasses import dataclass, field


@dataclass
class Pod:
    name: str
    cpu: int = 0        # millicores requested
    memory: int = 0     # MiB requested
    priority: int = 0
    tolerations: frozenset = frozenset()
    selector: dict = field(default_factory=dict)


@dataclass
class Node:
    name: str
    cpu: int            # allocatable
    memory: int
    labels: dict = field(default_factory=dict)
    taints: frozenset = frozenset()
    pods: list = field(default_factory=list)

    def free(self):
        return (self.cpu - sum(p.cpu for p in self.pods),
                self.memory - sum(p.memory for p in self.pods))


def why_not(pod, node):
    """The reasons this node cannot take the pod; none means it can."""
    reasons = []
    if node.taints - pod.tolerations:
        reasons.append("untolerated taint")
    if any(node.labels.get(k) != v for k, v in pod.selector.items()):
        reasons.append("didn't match node selector")
    cpu, memory = node.free()
    if pod.cpu > cpu:
        reasons.append("Insufficient cpu")
    if pod.memory > memory:
        reasons.append("Insufficient memory")
    return reasons


def score(pod, node):
    """Prefer the node that would be left emptiest (LeastAllocated)."""
    cpu, memory = node.free()
    return ((cpu - pod.cpu) / node.cpu + (memory - pod.memory) / node.memory) / 2


def schedule(pod, nodes):
    """Bind the pod and return (node name, evicted pods), or (None, reasons)."""
    fits = [n for n in nodes if not why_not(pod, n)]
    if fits:
        best = max(fits, key=lambda n: score(pod, n))
        best.pods.append(pod)
        return best.name, []
    for node in nodes:
        if victims := preempt(pod, node):
            node.pods = [p for p in node.pods if p not in victims]
            node.pods.append(pod)
            return node.name, victims
    return None, {n.name: why_not(pod, n) for n in nodes}


def preempt(pod, node):
    """The fewest, lowest-priority pods whose removal lets this one in."""
    lower = sorted((p for p in node.pods if p.priority < pod.priority), key=lambda p: p.priority)
    trial = Node(node.name, node.cpu, node.memory, node.labels, node.taints,
                 [p for p in node.pods if p not in lower])
    if why_not(pod, trial):
        return []
    victims = []
    for candidate in reversed(lower):   # give back the most important first
        trial.pods.append(candidate)
        if why_not(pod, trial):
            trial.pods.pop()
            victims.append(candidate)
    return victims
