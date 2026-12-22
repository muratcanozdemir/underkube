"""Read a cgroup v2 directory and say what the kernel has done to it.

    python3 src/cgroup.py                     # your own cgroup
    python3 src/cgroup.py /sys/fs/cgroup/...  # any other
"""

import sys
from pathlib import Path


def fields(text):
    """'name value' lines, as in cpu.stat and memory.events."""
    return {key: int(value) for key, value in (line.split() for line in text.splitlines())}


def pressure(text):
    """The PSI files: {'some': {'avg10': 0.0, ..., 'total': 0}, 'full': {...}}."""
    result = {}
    for line in text.splitlines():
        kind, *pairs = line.split()
        result[kind] = {k: float(v) for k, v in (p.split("=") for p in pairs)}
    return result


def findings(directory):
    """What has happened to this cgroup since it was made, worst first."""
    directory = Path(directory)

    def read(name):
        path = directory / name
        return path.read_text().strip() if path.exists() else None

    found = []
    if events := read("memory.events"):
        e = fields(events)
        if e.get("oom_kill"):
            found.append(f"{e['oom_kill']} process(es) OOM-killed")
        elif e.get("max"):
            found.append(f"reached memory.max {e['max']} times and reclaimed instead of dying")
    if (stat := read("cpu.stat")) and (s := fields(stat)).get("nr_throttled"):
        share = 100 * s["nr_throttled"] // s["nr_periods"]
        found.append(f"throttled in {share}% of periods, {s['throttled_usec'] / 1e6:.1f} s in all")
    if (events := read("pids.events")) and fields(events).get("max"):
        found.append(f"fork refused {fields(events)['max']} times by pids.max")
    for resource in ("cpu", "memory", "io"):
        if text := read(f"{resource}.pressure"):
            if (avg := pressure(text)["some"]["avg60"]) >= 10:
                found.append(f"some task waited for {resource} {avg:.0f}% of the last minute")
    return found


def own():
    path = Path("/proc/self/cgroup").read_text().strip().split("::", 1)[1]
    return Path("/sys/fs/cgroup") / path.lstrip("/")


if __name__ == "__main__":
    where = sys.argv[1] if len(sys.argv) > 1 else own()
    print(where)
    for line in findings(where) or ["nothing to report"]:
        print(" ", line)
