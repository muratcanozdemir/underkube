# Adding a chapter

1. **The experiment** goes in `lab/NAME.sh` (without Kubernetes) and, where it
   applies, `k8s/NAME.sh`. Add the names to the lists in the `Makefile`, run
   them, and commit the output in `out/`. Do not edit output by hand. Whatever
   differs from run to run (ids, addresses, timings) needs a rule in
   `tools/compare.mjs`, or the checks will fail.
   An eBPF program goes in `lab/bpf/NAME.bpf.c`; `make image` and `make vm`
   compile it. No `vmlinux.h`, CO-RE or `fentry`: the browser's kernel has no
   BTF. Read a tracepoint's offsets from its format, as `lab/bpf/load.py` does.
2. **A model**, where the mechanism is not the kernel's, goes in `src/`, with
   tests in `tests/`.
3. **The page** goes in `doc/NAME.md`, with an entry in `doc/SUMMARY.md` and a
   row in `doc/symptoms.md`. Structure: symptom, mechanism, without Kubernetes,
   in Kubernetes, diagnosing, change one thing.
   `make test` insists on the last two. After each saved output, say which
   lines matter and what they rule out, without numbers that differ between
   runs.

4. **Demos.** A ```` ```python,demo ```` block is editable and runnable in the
   page; `name = 5  # 0..10` gives it a slider.
   `<div class="vm-lab" data-lab="NAME"></div>` adds a button that runs
   `lab/NAME.sh` in the browser. For "Change one thing", `lab/NAME.change.sh`
   runs the same script with one edit (see `lab/change.sh`): ask the reader to
   predict, then give the button, with the output folded away. After changing either, run `make site`,
   `make vm-test` and `tools/demo_test.mjs` (usage at its top). CI runs both.

`make test` runs the Python examples in the pages and checks every include and
link. Before publishing output, check it for names from your own machine or
network.

# Adding a drill

`lab/drill_NAME.sh` breaks the machine and leaves a shell (see `lab/drill.sh`),
and `lab/drill_NAME.solved.sh` shows it broken, repairs it and checks again, so
that CI proves both. `check` tests the machine, not what was typed. The cause
is more than one step from the symptom. Add the `.solved` name to the `Makefile`
and the drill to `doc/drills.md`.

# Scope

The book teaches Kubernetes from the Linux kernel upwards, so that a reader can
diagnose a failure they have never seen.

## In scope

- A mechanism, check or shortcut shown in plain Linux first, then Kubernetes.
- Output printed by the scripts, never typed.
- The whole chain: symptom, abstraction, primitive, evidence, failure mode.
- Experiments the reader can run, with one thing to change and predict.
- Models and eBPF programs small enough to read.
- Ways in from a symptom, where a command tells the reader whether each link
  applies.

## Out of scope

- A Kubernetes troubleshooting site. The runbook serves the explanation.
- Extra steps in a runbook walk where a shorter link exists.
- Debugging the reader's own credentials: "your API key is wrong" is enough.
  Service accounts that Kubernetes or Linux owns are in scope.
- Metrics and tracing systems, and the internals of particular CNI plugins,
  service meshes and CSI drivers.
- YAML recipes and best-practice checklists.
- A backend, accounts or hosted clusters: the demos are static files.
- A runbook room for every postmortem. Postmortems test the chains.

A new room must name a Linux or distributed-systems primitive and show
evidence for it.
