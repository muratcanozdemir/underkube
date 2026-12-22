// Turns each ```python,demo block into an editor with a Run button. A line like
//     retries = 2        # 0..5
// also gets a slider, which rewrites the number and runs the code again.
(() => {
  const root = typeof path_to_root === "string" ? path_to_root : "";

  // <div class="vm-lab" data-lab="NAME"> gets a button that runs that
  // experiment in an emulated Linux. Nothing of it is fetched until then.
  for (const box of document.querySelectorAll(".vm-lab")) {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = `Run \`lab ${box.dataset.lab}\` here`;
    const status = document.createElement("p");
    status.className = "vm-status";
    status.setAttribute("aria-live", "polite");
    status.textContent = "A Linux machine in your browser. The first run downloads it.";
    const screen = document.createElement("div");
    screen.className = "vm-screen";
    // Otherwise the arrow keys turn the book's pages while you type.
    screen.addEventListener("keydown", (e) => e.stopPropagation());
    button.addEventListener("click", async () => {
      button.disabled = true;
      try {
        const { runLab } = await import(new URL(`${root}demo/vm.mjs`, document.baseURI));
        await runLab(box.dataset.lab, box);
      } catch (error) {
        status.textContent = `Could not start the machine: ${error.message}`;
      }
      button.disabled = false;
    });
    box.append(button, status, screen);
  }

  const blocks = document.querySelectorAll("code.language-python.demo");
  if (!blocks.length) return;
  const workerURL = new URL(`${root}demo/worker.js`, document.baseURI);
  const slider = /^(\w+) *= *(\d+)( *# *(\d+)\.\.(\d+).*)$/gm;

  for (const block of blocks) {
    const original = block.textContent.replace(/\n$/, "");
    const box = document.createElement("div");
    box.className = "demo-box";
    const controls = document.createElement("div");
    const editor = document.createElement("textarea");
    editor.spellcheck = false;
    editor.setAttribute("aria-label", "Python code, editable");
    editor.value = original;
    editor.rows = original.split("\n").length;
    const bar = document.createElement("div");
    const output = document.createElement("pre");
    output.className = "demo-output";
    output.setAttribute("aria-live", "polite");
    output.hidden = true;

    const button = (label, action) => {
      const b = document.createElement("button");
      b.type = "button";
      b.textContent = label;
      b.addEventListener("click", action);
      bar.append(b);
      return b;
    };

    let worker = null, busy = false, again = false, lines = [];
    const show = (text) => { output.hidden = false; output.textContent = text; };
    const idle = () => { busy = false; run_.disabled = false; stop_.disabled = true; };

    function stop(message) {
      worker?.terminate();
      worker = null;
      again = false;
      idle();
      if (message) show(message);
    }

    function run() {
      if (busy) { again = true; return; }
      busy = true;
      run_.disabled = true;
      stop_.disabled = false;
      lines = [];
      if (!worker) {
        show("Loading Python (about 13 MB, once)…");
        worker = new Worker(workerURL, { type: "module" });
        worker.onerror = () => stop("Could not start Python. Was the book built with `make site`?");
        worker.onmessage = ({ data }) => {
          if (data.line !== undefined) {
            if (lines.length < 500) lines.push(data.line);
            return;
          }
          if (data.error) lines.push(data.error);
          show(lines.join("\n") || "(no output)");
          idle();
          if (again) { again = false; run(); }
        };
      }
      worker.postMessage({ code: editor.value });
    }

    const run_ = button("Run", run);
    const stop_ = button("Stop", () => stop("Stopped."));
    stop_.disabled = true;
    button("Reset", () => { stop(); editor.value = original; output.hidden = true; sliders(); });

    function sliders() {
      controls.replaceChildren();
      for (const [, name, value, , low, high] of editor.value.matchAll(slider)) {
        const label = document.createElement("label");
        const range = document.createElement("input");
        const number = document.createElement("output");
        Object.assign(range, { type: "range", min: low, max: high, value });
        number.textContent = value;
        range.addEventListener("input", () => {
          number.textContent = range.value;
          editor.value = editor.value.replace(slider, (line, n, _, rest) => (n === name ? `${n} = ${range.value}${rest}` : line));
        });
        range.addEventListener("change", run);
        label.append(name, range, number);
        controls.append(label);
      }
    }
    sliders();

    // Otherwise the arrow keys turn the book's pages while you type.
    for (const element of [editor, controls]) element.addEventListener("keydown", (e) => e.stopPropagation());
    controls.className = "demo-controls";
    bar.className = "demo-bar";
    box.append(controls, editor, bar, output);
    block.closest("pre").replaceWith(box);
  }
})();
