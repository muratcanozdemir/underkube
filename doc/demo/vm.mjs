// The Linux lab in the page: an emulated PC resumed from a snapshot, and a
// terminal on its serial port.
import { V86 } from "./vendor/v86/libv86.mjs";
import { Terminal } from "./vendor/@xterm/xterm/xterm.mjs";
import { config } from "./vm-config.mjs";

const base = new URL("./", import.meta.url).href;
let machine = null; // one for each page, shared by its buttons

function start(screen, status) {
  const terminal = new Terminal({ cols: 100, rows: 30, fontSize: 13, convertEol: false, scrollback: 2000 });
  terminal.open(screen);

  const settings = config((path) => ({ url: base + path }), base);
  delete settings.bzimage; // the snapshot has the kernel in memory already
  delete settings.initrd;
  settings.initial_state = { url: `${base}vm/state.zst` };
  const emulator = new V86(settings);

  emulator.add_listener("download-progress", (e) => {
    if (!e.file_name.endsWith("state.zst")) return;
    // A server that compresses, as GitHub Pages does, leaves the browser not
    // knowing the total. Say what has arrived either way.
    const size = (bytes) => (bytes / 2 ** 20).toFixed(0);
    const total = e.lengthComputable ? `of ${size(e.total)} MiB` : "MiB of about 45";
    status.textContent = `Downloading the machine: ${size(e.loaded)} ${total}. A slow connection takes minutes.`;
  });
  const ready = new Promise((resolve, reject) => {
    emulator.add_listener("emulator-started", resolve);
    // The emulator asks again by itself after a network or server error, but
    // gives up in silence when told that there is no such file.
    emulator.add_listener("download-error", ({ request }) => {
      if (request.status >= 400 && request.status < 500)
        reject(new Error(`a download failed (HTTP ${request.status}). Press the button to try again.`));
      else status.textContent = "The download failed. Trying again…";
    });
  });
  let bytes = [];
  emulator.add_listener("serial0-output-byte", (byte) => {
    if (!bytes.length) queueMicrotask(() => { terminal.write(new Uint8Array(bytes)); bytes = []; });
    bytes.push(byte);
  });
  terminal.onData((data) => emulator.serial0_send(data));
  ready.then(() => {
    status.textContent = "Running in your browser. It is slower than a real machine.";
    emulator.serial0_send("\n");
  }, () => {}); // runLab says what went wrong
  return { emulator, terminal, ready, screen };
}

export async function runLab(name, container) {
  const status = container.querySelector(".vm-status");
  const screen = container.querySelector(".vm-screen");
  if (!machine) {
    status.textContent = "Downloading the emulator…";
    machine = start(screen, status);
  }
  // The terminal goes to the button that was pressed.
  if (screen !== machine.screen) {
    screen.append(machine.terminal.element);
    machine.screen.closest(".vm-lab").querySelector(".vm-status").textContent = "The terminal has moved further down or up the page.";
    machine.screen = screen;
    status.textContent = "Running in your browser. It is slower than a real machine.";
  }
  try {
    await machine.ready;
  } catch (error) {
    // Forget this machine, so that the next press starts another.
    machine?.terminal.dispose();
    machine = null;
    throw error;
  }
  machine.emulator.serial0_send(`\x15clear; lab ${name}\n`);
  machine.terminal.focus();
}
