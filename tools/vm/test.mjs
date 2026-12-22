// Resumes the snapshot and runs every experiment in it, as a reader would. Each
// must print the lines that the recorded output has, numbers aside.
import { readFileSync, readdirSync } from "node:fs";
import { machine } from "./machine.mjs";

const out = new URL("../../lab/out/", import.meta.url);
const names = process.argv.length > 2 ? process.argv.slice(2) : readdirSync(out).map((f) => f.replace(".txt", ""));
const state = readFileSync(new URL("../../doc/demo/vm/state.zst", import.meta.url));

const vm = machine({ bzimage: undefined, initrd: undefined, initial_state: { buffer: new Uint8Array(state).buffer } });
await new Promise((resolve) => vm.emulator.add_listener("emulator-started", resolve));
await vm.run("stty -echo; PS1=; PS2=");

// Numbers, addresses and kernel versions differ from one machine to another.
const shape = (line) => line.replace(/\s+/g, " ").replace(/[0-9a-f]*\d[0-9a-f:.]*/g, "N").trim();
// Lines that depend on timing, or on how a shell words a death.
const loose = /^(Terminated|Killed|Segmentation|usage_usec|throttled_usec|some |full |used |a:|b:|N packets|low|high|max|sock_|oom_group|hostname outside)/;

let failures = 0;
for (const name of names) {
  const started = Date.now();
  const got = await vm.run(`lab ${name} 2>&1`, 600);
  const lines = new Set(got.out.split("\n").map(shape));
  const missing = readFileSync(new URL(`${name}.txt`, out), "utf8").split("\n")
    .map(shape).filter((l) => l && !loose.test(l) && !lines.has(l));
  console.log(missing.length ? "DIFF" : "ok  ", name, `(${((Date.now() - started) / 1000).toFixed(0)} s)`);
  if (missing.length) {
    failures++;
    console.log("  missing:", missing, "\n" + got.out);
  }
}
process.exit(failures ? 1 : 0);
