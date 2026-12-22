// Resumes the snapshot and runs every experiment in it, as a reader would. Each
// must print what the recorded output has; tools/compare.mjs says what may differ.
import { readFileSync, readdirSync } from "node:fs";
import { compare } from "../compare.mjs";
import { machine } from "./machine.mjs";

const out = new URL("../../lab/out/", import.meta.url);
const names = process.argv.length > 2 ? process.argv.slice(2) : readdirSync(out).map((f) => f.replace(".txt", ""));
const state = readFileSync(new URL("../../doc/demo/vm/state.zst", import.meta.url));

const vm = machine({ bzimage: undefined, initrd: undefined, initial_state: { buffer: new Uint8Array(state).buffer } });
await new Promise((resolve) => vm.emulator.add_listener("emulator-started", resolve));
await vm.run("stty -echo; PS1=; PS2=");

let failures = 0;
for (const name of names) {
  const started = Date.now();
  const got = await vm.run(`lab ${name} 2>&1`, 600);
  const { missing, extra } = compare(`lab/${name}`, readFileSync(new URL(`${name}.txt`, out), "utf8"), got.out);
  const differs = missing.length + extra.length > 0;
  console.log(differs ? "DIFF" : "ok  ", name, `(${((Date.now() - started) / 1000).toFixed(0)} s)`);
  if (differs) {
    failures++;
    console.log("  missing:", missing, "\n  extra:", extra, "\n" + got.out);
  }
}
process.exit(failures ? 1 : 0);
