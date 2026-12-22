"""When the kubelet starts a crashing container again (CrashLoopBackOff)."""


def start_times(run_seconds, crashes, first=10, cap=300, reset_after=600):
    """The second at which each start happens, for a container that runs for
    run_seconds and exits each time."""
    now, delay, starts = 0, 0, []
    for _ in range(crashes):
        starts.append(now)
        now += run_seconds
        if run_seconds >= reset_after:
            delay = 0
        now += delay
        delay = min(cap, delay * 2) if delay else first
    return starts
