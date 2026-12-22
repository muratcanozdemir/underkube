// After `make outputs`: does what the experiments print now still agree with
// what is committed, and so with what the book shows?
//     node tools/check_outputs.mjs
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { compare } from "./compare.mjs";

const git = (...args) => execFileSync("git", args, { encoding: "utf8" });
let failures = 0;
for (const path of git("ls-files", "lab/out", "k8s/out").trim().split("\n")) {
  const name = path.replace("/out", "").replace(".txt", "");
  const now = readFileSync(path, "utf8");
  const { missing, extra } = compare(name, git("show", `HEAD:${path}`), now);
  if (missing.length + extra.length) {
    failures++;
    console.log("DIFF", name, "\n  missing:", missing, "\n  extra:", extra, "\n" + now);
  } else console.log("ok  ", name);
}
process.exit(failures ? 1 : 0);
