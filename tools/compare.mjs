// Compares what an experiment printed with its saved output. Only what differs
// from one run to the next is blanked, experiment by experiment; every other
// line, and every other number, must appear as many times as it was recorded.
// Order is not compared, because processes that run together print in any order,
// except in the drills: there it says what was so before the repair and after.

const everywhere = [
  [/\s+/g, " "],
  [/^ | $/g, ""],
  // Seconds are compared to the nearest whole one.
  [/after (\d+\.\d+) s\b/g, (_, s) => `after ${Math.round(s)} s`],
];

const conntrack = [[/^tcp 6 \d+/, "tcp 6 T"], [/\b([sd]port)=\d{4,}\b(?<!=8080)/g, "$1=P"]];
const namespaces = [[/:\[\d+\]/g, ":[N]"]];

// Run-queue latency: how long the work and each wait took depends on the machine.
// That there were no long waits, or some, does not.
const runqueue = [
  [/took [\d.]+ s$/, "took N s"],
  [/^waited for a CPU: .*/, "waited for a CPU: N"],
  [/^(waits under 1 ms|waits of 1 to 20 ms): \d+$/, "$1: N"],
  [/^(waits over 20 ms): [1-9]\d*$/, "$1: N"],
  [/^(nr_periods|nr_throttled) \d+$/, "$1 N"],
];

// Weights of 100 and 300 share four CPU-seconds as about one and three. The first
// group also has the CPU to itself while the second is starting, which on a slow
// machine is a good while, so its figure is not compared. The second has clearly
// more than half; with equal weights it would have half at most.
const share = [
  [/^a: [\d.]+/, "a: N"],
  [/^b: ([\d.]+)/, (_, seconds) => `b: ${seconds > 2.5 ? "over half" : "half or less"}`],
];

const rules = {
  // With busy neighbours the work waits many times, and without them hardly at
  // all. Which of the two it was is compared.
  "lab/bpf_runqlat": [
    [/^(waits of 1 to 20 ms): (\d+)$/, (_, what, n) => `${what}: ${n < 20 ? "few" : "many"}`],
    ...runqueue,
  ],
  // How often TCP tries again, and when it gets through, depends on the kernel's
  // timeouts.
  "lab/bpf_retransmits": [[/after \d+ s$/, "after N s"], [/sent again \d+ times/, "sent again N times"]],
  // How many datagrams fit into the smallest buffer depends on the kernel.
  "lab/bpf_drops": [[/^(SOCKET_RCVBUFF): [1-9]\d*$/, "$1: N"]],
  "lab/cpu": [
    [/[\d.]+ CPU-seconds in/, "N CPU-seconds in"], [/pause \d+ ms/, "pause N ms"],
    [/^(usage_usec|nr_periods|nr_throttled|throttled_usec) \d+$/, "$1 N"], ...share,
  ],
  // The machine that runs it: x86-64 in a container, 32-bit x86 in the browser.
  "lab/exec_format": [[/^uname -m: \w+$/, "uname -m: M"], [/^(\/bin\/true is built for machine) \d+$/, "$1 N"]],
  // The mapping costs next to nothing. The page cache and the tmpfs file fill
  // most of the 64 MiB that their groups may have.
  "lab/memory": [
    [/charged: \d{1,2} MiB/, "charged: N MiB"], [/^max \d+$/, "max N"], [/^file [3-6]\d{7}$/, "file N"],
    [/^(memory\.current:|the file is still there:) (3[2-9]|[4-6]\d) MiB/, "$1 N MiB"],
  ],
  // Without a quota no period is throttled, so those counters must stay at nought.
  "lab/cpu.change": [
    [/[\d.]+ CPU-seconds in/, "N CPU-seconds in"], [/pause \d+ ms/, "pause N ms"],
    [/^(usage_usec) \d+$/, "$1 N"], ...share,
  ],
  "lab/namespaces": [...namespaces, [/^(hostname outside is still:) .*/, "$1 H"]],
  // How many retries fit into three seconds depends on the kernel.
  "lab/netpolicy": [[/packets \d+ bytes \d+/, "packets N bytes N"]],
  "lab/pod_network": [[/fe80::[0-9a-f:]+/, "fe80::A"], [/@if\d+/, "@ifN"], [/time \d+ms/, "time Nms"]],
  // Over the last ten seconds: four processes on one CPU stall each other much of
  // the time, and one alone hardly at all.
  "lab/pressure": [
    [/avg10=([\d.]+)/, (_, n) => `avg10=${n < 20 ? "low" : "high"}`],
    [/(avg60|avg300)=[\d.]+/g, "$1=N"], [/total=\d+/, "total=N"],
  ],
  // Which of the two backends the first entry names is chance.
  "lab/resize": [[/^pid \d+/, "pid P"]],
  "lab/services": [...conntrack, [/src=10\.244\.0\.1[12]\b(?= dst=10\.244\.0\.1 )/, "src=BACKEND"]],
  "lab/tls": [[/-attime \d+/, "-attime T"]],
  "k8s/api": [[/version: 1 \(\d+\)/, "version: 1 (N)"], [/_[0-9a-f-]{36}/, "_UUID"]],
  "k8s/bpf_nodes": [[/10\.244\.\d+\.\d+/g, "POD"], [/172\.\d+\.\d+\.\d+/, "NODE"], [/veth[0-9a-f]{8}/, "vethX"]],
  "k8s/bpf_runqlat": runqueue,
  // Under the low limit, how much gets through and how many replicas are ready
  // at that moment are chance. With the high one, everything does.
  "k8s/cascade": [
    [/^(answered within 1 s:) (?!100%)\d+%$/, "$1 N%"], [/^ready replicas: [0-2] of 3$/, "ready replicas: N of 3"],
    [/stopped in [1-9]\d* of \d+/, "stopped in N of M"], [/stopped in 0 of \d+/, "stopped in 0 of M"],
  ],
  "k8s/bpf_service": [[/10\.96\.\d+\.\d+/, "CLUSTERIP"], [/10\.244\.0\.\d+/g, "POD"]],
  "k8s/configmap": [[/took \d+ s/, "took N s"], [/\.\.\d{4}_[\d_]+\.\d+/g, "..STAMP"]],
  // Which restart is caught waiting is chance, and the delay grows with it.
  "k8s/crashloop": [[/^restarts=\d+/, "restarts=N"], [/^back-off [\dms]+ /, "back-off T "]],
  "k8s/mesh": [[/10\.96\.\d+\.\d+/, "CLUSTERIP"], [/^127\.0\.0\.1:\d+ asked/, "127.0.0.1:P asked"]],
  // What each process holds, and what was free on the node, depend on the machine.
  "k8s/eviction": [
    [/holds \d+ MiB/, "holds N MiB"], [/quantity: \d+\w+, available: \d+\w+\./, "quantity: N, available: N."],
    [/was using \d+Ki/, "was using N"],
  ],
  "k8s/imagepull": [[/ \d+s$/, " AGE"], [/on [\d.]+:53/, "on RESOLVER:53"]],
  // The restarts before the runtime reports the reason are not always one.
  "k8s/oom": [[/^(hog: restarts=)[1-9]\d*/, "$1N"]],
  "k8s/pending": [[/\(\d+%\)/g, "(N%)"]],
  "k8s/pod": [...namespaces, [/^(pause processes:) \d+/, "$1 N"]],
  // How much the process holds, how many CPUs the node has and what else asks
  // for them, depend on the machine. The message is folded where it falls.
  "k8s/resize": [
    [/usage \(\d+\)/g, "usage (N)"], [/allocatable: \d+/, "allocatable: N"], [/^(spec asks|node applies) \d\S* CPUs$/, "$1 N CPUs"],
    [/requested: \d+, used: \d+, capacity: \d+/, "requested: N, used: N, capacity: N"],
  ],
  // Swap is shared out by the memory and the swap that the machine has.
  "k8s/swap": [
    [/swap\.max=[1-9]\d*MiB/, "swap.max=N"], [/^256 MiB requested x .*/, "256 MiB requested x N"],
    [/in swap: [1-9]\d* MiB/, "in swap: N MiB"],
  ],
  "k8s/security": [[/[A-Z][a-z]{2} +\d+ \d\d:\d\d/, "DATE"], [/^0 [1-9]\d* 65536$/, "0 UID 65536"]],
  "k8s/services": [
    [/10\.96\.\d+\.\d+/, "CLUSTERIP"], [/10\.244\.0\.\d+/, "POD"], [/KUBE-(SEP|SVC)-[A-Z0-9]+/g, "KUBE-$1-H"],
    // Either Pod can be the one that was made unready.
    [/^POD ready=(true|false)$/, "POD ready=R"],
  ],
  "k8s/termination": [[/took \d+ s/, "took N s"]],
};

// How a shell words a death differs between shells, and some counters are only
// in newer kernels.
const optional = /^(Terminated|Killed|Segmentation fault.*|(oom_group_kill|sock_throttled) \d+)$/;

function lines(name, text) {
  const kept = [];
  for (let line of text.split("\n")) {
    for (const [pattern, replacement] of [...everywhere, ...(rules[name] || rules[name.replace(/\.change$/, "")] || [])])
      line = line.replace(pattern, replacement);
    if (line && !optional.test(line)) kept.push(line);
  }
  return kept;
}

const count = (list) => list.reduce((counts, line) => counts.set(line, (counts.get(line) || 0) + 1), new Map());

/** What is in one output and not in the other, for the experiment `lab/NAME` or
 * `k8s/NAME`. Both lists are empty when they agree. */
export function compare(name, recorded, got) {
  const before = lines(name, recorded), after = lines(name, got);
  const a = count(before), b = count(after);
  const excess = (from, other) => [...from].flatMap(([line, n]) => Array(Math.max(0, n - (other.get(line) || 0))).fill(line));
  const missing = excess(a, b), extra = excess(b, a);
  if (!missing.length && !extra.length && name.startsWith("lab/drill_")) {
    const i = before.findIndex((line, i) => line !== after[i]);
    if (i >= 0) return { missing: [before[i]], extra: [after[i]] };
  }
  return { missing, extra };
}
