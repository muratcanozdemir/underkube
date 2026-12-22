// Boot the machine once, at build time, and save it at its prompt, so that a
// reader resumes it instead of waiting for it to boot.
import { writeFileSync } from "node:fs";
import { constants, zstdCompressSync } from "node:zlib";
import { machine } from "./machine.mjs";

const vm = machine();
await vm.expect(/# /, 600, 0);
await vm.run("clear");
const state = Buffer.from(await vm.emulator.save_state());
const packed = zstdCompressSync(state, { params: { [constants.ZSTD_c_compressionLevel]: 19 } });
writeFileSync(new URL("../../doc/demo/vm/state.zst", import.meta.url), packed);
console.log(`state: ${state.length >> 20} MiB, packed ${packed.length >> 20} MiB`);
process.exit(0);
