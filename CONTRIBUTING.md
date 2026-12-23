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

4. **Demos.** A ```` ```python,demo ```` block is editable and runnable in the
   page; `name = 5  # 0..10` gives it a slider.
   `<div class="vm-lab" data-lab="NAME"></div>` adds a button that runs
   `lab/NAME.sh` in the browser. After changing either, run `make site`,
   `make vm-test` and `tools/demo_test.mjs` (usage at its top). CI runs both.

`make test` runs the Python examples in the pages and checks every include and
link. Before publishing output, check it for names from your own machine or
network.
