// The virtual machine, under Node: for making the snapshot and for tests.
import { existsSync, readFileSync } from "node:fs";
import { V86 } from "../../doc/demo/vendor/v86/libv86.mjs";
import { config } from "../../doc/demo/vm-config.mjs";

export function machine(extra = {}) {
  // The kernel is not there once the snapshot is made, and not needed then.
  const file = (path) => {
    const url = new URL(`../../doc/demo/${path}`, import.meta.url);
    return existsSync(url) ? { buffer: new Uint8Array(readFileSync(url)).buffer } : undefined;
  };
  const emulator = new V86({ ...config(file, new URL("../../doc/demo/", import.meta.url).pathname), ...extra });
  let out = "";
  const waiting = [];
  emulator.add_listener("serial0-output-byte", (byte) => {
    out += String.fromCharCode(byte);
    if (process.env.ECHO) process.stdout.write(String.fromCharCode(byte));
    for (const w of [...waiting]) if (w.pattern.test(out.slice(w.from))) w.done();
  });
  // Resolves with what has been printed once it matches pattern.
  const expect = (pattern, seconds, from = out.length) =>
    new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error(`no ${pattern} in ${seconds} s:\n${out.slice(-2000)}`)), seconds * 1000);
      const w = { pattern, from, done: () => { clearTimeout(timer); waiting.splice(waiting.indexOf(w), 1); resolve(out.slice(from)); } };
      waiting.push(w);
      if (pattern.test(out.slice(from))) w.done();
    });
  let n = 0;
  // Types a command and returns what it printed and its status.
  async function run(command, seconds = 300) {
    const mark = `@${++n}@`;
    const from = out.length;
    emulator.serial0_send(`${command}; printf '\\n@%s@%s\\n' ${n} $?\n`);
    const got = await expect(new RegExp(`\\n${mark}(\\d+)\\r?\\n`), seconds, from);
    const body = got.slice(0, got.lastIndexOf(`\n${mark}`));
    return { out: body.replace(/\r/g, "").trimEnd(), status: Number(got.match(new RegExp(`${mark}(\\d+)`))[1]) };
  }
  return { emulator, expect, run };
}
