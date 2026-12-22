// Runs Python away from the page, so that a loop that never ends can be stopped.
import { loadPyodide } from "./vendor/pyodide/pyodide.mjs";

const ready = (async () => {
  const python = await loadPyodide({ indexURL: new URL("vendor/pyodide/", import.meta.url).href });
  python.FS.mkdir("/models");
  return { python, loaded: new Set() };
})();

onmessage = async ({ data: { code } }) => {
  try {
    const { python, loaded } = await ready;
    // Fetch the models that the code imports, and those that they import.
    const need = [code];
    while (need.length) {
      for (const [, name] of need.pop().matchAll(/^\s*(?:from|import)\s+(\w+)/gm)) {
        if (loaded.has(name)) continue;
        const response = await fetch(new URL(`py/${name}.py`, import.meta.url));
        if (!response.ok) continue; // the standard library's
        const source = await response.text();
        python.FS.writeFile(`/models/${name}.py`, source);
        loaded.add(name);
        need.push(source);
      }
    }
    python.setStdout({ batched: (line) => postMessage({ line }) });
    python.setStderr({ batched: (line) => postMessage({ line }) });
    const globals = python.toPy({});
    python.runPython("import sys\nif '/models' not in sys.path: sys.path.insert(0, '/models')", { globals });
    python.runPython(code, { globals });
    globals.destroy();
    postMessage({ done: true });
  } catch (error) {
    // The traceback's last lines say what went wrong; the rest is Pyodide's.
    const text = String(error.message || error);
    const start = text.indexOf('File "<exec>"');
    postMessage({ done: true, error: start < 0 ? text : text.slice(start) });
  }
};
