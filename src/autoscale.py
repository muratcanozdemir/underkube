"""The HorizontalPodAutoscaler's arithmetic, and a rolling update's bounds."""

import math


# ANCHOR: desired
def desired_replicas(current, value, target, tolerance=0.1):
    ratio = value / target
    if abs(ratio - 1) <= tolerance:
        return current
    return math.ceil(current * ratio)
# ANCHOR_END: desired


def rollout_bounds(replicas, max_surge="25%", max_unavailable="25%"):
    """(most Pods that may exist, fewest that must be available)."""
    def count(setting, round_):
        if isinstance(setting, str):
            return round_(replicas * int(setting.rstrip("%")) / 100)
        return setting

    return replicas + count(max_surge, math.ceil), replicas - count(max_unavailable, math.floor)


def rollout(replicas, ready_after=1, max_surge="25%", max_unavailable="25%", healthy=True):
    """(old available, new, new available) after each step of an update."""
    most, fewest = rollout_bounds(replicas, max_surge, max_unavailable)
    old, ages, steps = replicas, [], []
    for _ in range(10 * replicas):
        ages = [a + 1 for a in ages]
        ages += [0] * max(0, min(replicas - len(ages), most - old - len(ages)))
        ready = sum(healthy and a >= ready_after for a in ages)
        old -= max(0, min(old, old + ready - fewest))
        steps.append((old, len(ages), ready))
        if old == 0 and ready == replicas:
            break
    return steps
