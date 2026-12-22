"""How long a request takes under a CPU quota (CFS bandwidth control)."""


def latency(work_ms, quota_ms, period_ms=100, threads=1, start_ms=0):
    """Wall-clock ms to finish work_ms of CPU time, split over busy threads on
    idle CPUs, starting start_ms into a period with its quota unused."""
    now, left, budget = start_ms, work_ms, quota_ms
    while True:
        to_refill = period_ms - now % period_ms
        run = min(left / threads, budget / threads, to_refill)
        now += run
        left -= run * threads
        budget -= run * threads
        if left <= 1e-9:
            return now - start_ms
        now += period_ms - now % period_ms if now % period_ms else 0
        budget = quota_ms
