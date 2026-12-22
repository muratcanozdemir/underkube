import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { compare } from "./compare.mjs";

const saved = (name) => readFileSync(new URL(`../${name.replace("/", "/out/")}.txt`, import.meta.url), "utf8");
const agree = (name, got) => compare(name, saved(name), got);

test("every saved output agrees with itself", () => {
  for (const kind of ["lab", "k8s"])
    for (const file of readdirSync(new URL(`../${kind}/out/`, import.meta.url))) {
      const name = `${kind}/${file.replace(".txt", "")}`;
      assert.deepEqual(agree(name, saved(name)), { missing: [], extra: [] }, name);
    }
});

test("a different number of the same lines is noticed", () => {
  const got = saved("lab/dns").replace(/(  asked AAAA api\.example\.com\n)/, "$1$1");
  assert.deepEqual(agree("lab/dns", got).extra, ["asked AAAA api.example.com"]);
});

test("a different count is noticed", () => {
  const got = saved("lab/tcp").replace("ListenDrops: 4", "ListenDrops: 0");
  assert.deepEqual(agree("lab/tcp", got), { missing: ["TcpExtListenDrops: 4"], extra: ["TcpExtListenDrops: 0"] });
});

test("what varies between runs is not", () => {
  const got = saved("lab/services").replaceAll(/sport=\d\d\d\d\d/g, "sport=12345").replaceAll(/dport=5\d+/g, "dport=12345");
  assert.deepEqual(agree("lab/services", got), { missing: [], extra: [] });
});

test("a fixed port that changes is noticed", () => {
  const got = saved("lab/services").replace("dport=80 ", "dport=81 ");
  assert.notDeepEqual(agree("lab/services", got).missing, []);
});
