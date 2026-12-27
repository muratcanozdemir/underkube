// Clicks every demo of the built book in a real browser.
// Usage: python3 -I tools/serve.py, then
//   PLAYWRIGHT=/path/to/node_modules/playwright-core node tools/demo_test.mjs http://localhost:8000
import { createRequire } from "node:module";
import { readdirSync, readFileSync } from "node:fs";

const { chromium } = createRequire(import.meta.url)(process.env.PLAYWRIGHT || "playwright-core");
const base = process.argv[2] || "http://localhost:8000";
const pages = readdirSync("doc").filter((f) => f.endsWith(".md") && readFileSync(`doc/${f}`, "utf8").includes("```python,demo"));

const browser = await chromium.launch({ channel: "chrome" });
let failures = 0;
const check = (ok, what) => { console.log(ok ? "ok  " : "FAIL", what); failures += !ok; };

for (const file of pages) {
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(`${base}/${file.replace(".md", ".html")}`);
  const box = page.locator(".demo-box");
  await box.getByRole("button", { name: "Run" }).click();
  await box.locator(".demo-bar button:first-child:enabled").waitFor({ timeout: 60000 });
  const out = await box.locator(".demo-output").textContent();
  check(!/Error|Traceback|no output|Could not/.test(out) && !errors.length, `${file}: ${out.trim().split("\n").at(-1)} ${errors}`);

  if (file === "retries.md") {
    // A slider rewrites the code and runs it again.
    await box.getByRole("slider").nth(1).fill("0");
    await box.getByRole("slider").nth(1).dispatchEvent("change");
    await box.locator(".demo-output", { hasText: /^useful[^]*\nrecovered/ }).waitFor({ timeout: 30000 });
    check((await box.locator("textarea").inputValue()).includes("retries_each = 0 "), "slider rewrites the code and reruns");
    await box.locator("textarea").fill("while True:\n    pass");
    await box.getByRole("button", { name: "Run" }).click();
    await page.waitForTimeout(1500);
    await box.getByRole("button", { name: "Stop" }).click();
    check((await box.locator(".demo-output").textContent()) === "Stopped.", "an endless loop can be stopped");
    await box.getByRole("button", { name: "Reset" }).click();
    await box.getByRole("button", { name: "Run" }).click();
    await box.locator(".demo-output", { hasText: "still down" }).waitFor({ timeout: 60000 });
    check(true, "it runs again after Reset");
    const url = page.url();
    await box.locator("textarea").press("ArrowRight");
    await page.waitForTimeout(500);
    check(page.url() === url, "arrow keys in the editor do not turn the page");
  }
  await page.close();
}
// The runbook's picker: ticking a room's own tags puts that room first.
{
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(`${base}/runbook.html`);
  const rooms = JSON.parse(await page.locator("#finder script").textContent());
  const wrong = [];
  for (const [id, title, signs, walkable] of rooms) {
    await page.locator("#finder > button").click();
    for (const tag of signs) await page.locator(`#finder input[value="${tag}"]`).check();
    const heading = walkable ? "Start here and walk back:" : "Or it may already be this cause:";
    const first = await page.locator(`#finder p:text-is("${heading}") + ol li a`).first().textContent();
    if (first !== title || !(await page.locator(`[id="${id}"]`).count())) wrong.push(title);
  }
  check(!wrong.length && !errors.length, `runbook: the picker finds all ${rooms.length} rooms ${wrong} ${errors}`);
  // "Slow" alone asks a follow-up, and answering it ticks the tag.
  await page.locator("#finder > button").click();
  await page.locator('#finder input[value="slow"]').check();
  await page.locator("#finder .follow-up button").first().click();
  check(await page.locator('#finder input[value="cpu_high"]').isChecked()
    && !(await page.locator("#finder .follow-up").count()), "runbook: the follow-up to \"slow\" ticks a tag");
  // "Errors" asks how they began, and each room says which ticks it matched.
  await page.locator("#finder > button").click();
  await page.locator('#finder input[value="errors"]').check();
  const reasons = await page.locator("#finder li").allTextContents();
  check(reasons.length && reasons.every((text) => text.includes("(matched: errors or 5xx responses)")),
    "runbook: each room says what it matched");
  await page.locator("#finder .follow-up button").first().click();
  check(await page.locator('#finder input[value="tls"]').isChecked(), "runbook: the follow-up to \"errors\" ticks a tag");
  await page.close();
}
// The Linux lab: the buttons on two pages, the second button reusing the machine.
for (const [file, labs] of [["memory", [["memory", "still charged"]]], ["tcp", [["tcp", "TcpExtListenDrops: 4"], ["ports", "to port 8002: 10 connections"]]], ["ebpf", [["bpf_forward", "dev wire via 192.168.50.2: 3 packets"]]], ["drills", [["drill_memory", "Type 'check' to test your repair"]]]]) {
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  const fetched = [];
  page.on("request", (r) => fetched.push(r.url()));
  // Everything that the status line says, however briefly.
  await page.addInitScript(() => {
    window.said = [];
    new MutationObserver(() => {
      for (const p of document.querySelectorAll(".vm-status"))
        if (window.said.at(-1) !== p.textContent) window.said.push(p.textContent);
    }).observe(document, { subtree: true, childList: true, characterData: true });
  });
  await page.goto(`${base}/${file}.html`);
  check(!fetched.some((u) => /state\.zst|v86\.wasm/.test(u)), `${file}: nothing of the machine is fetched before a click`);
  for (const [lab, expected] of labs) {
    const box = page.locator(`.vm-lab[data-lab="${lab}"]`);
    const started = Date.now();
    await box.getByRole("button").click();
    // One machine for the page: its screen stays where it was first opened.
    await page.locator(".xterm-rows", { hasText: expected }).waitFor({ timeout: 180000 }).then(
      () => check(true, `lab ${lab} in the browser, ${((Date.now() - started) / 1000).toFixed(0)} s`),
      async () => check(false, `lab ${lab}: ${await box.locator(".vm-status").textContent()} ${errors}\n${await page.locator(".xterm-rows").allTextContents()}`),
    );
  }
  const said = await page.evaluate(() => window.said);
  check(said.some((t) => /Downloading the machine: [1-9]\d* (MiB )?of/.test(t)), `${file}: the download's progress is shown`);
  check(!errors.length, `${file}: no page errors ${errors}`);
  await page.close();
}
// A download that fails can be tried again, without reloading the page.
{
  const page = await browser.newPage();
  await page.route("**/state.zst", (route) => route.fulfill({ status: 404, body: "not found" }));
  await page.goto(`${base}/signals.html`);
  const box = page.locator(`.vm-lab[data-lab="signals"]`);
  await box.getByRole("button").click();
  await box.locator(".vm-status", { hasText: "HTTP 404" }).waitFor({ timeout: 60000 }).then(
    () => check(true, "a failed download is reported"),
    async () => check(false, `a failed download: ${await box.locator(".vm-status").textContent()}`),
  );
  await page.unroute("**/state.zst");
  await box.getByRole("button").click();
  await page.locator(".xterm-rows", { hasText: "got SIGTERM" }).waitFor({ timeout: 180000 }).then(
    () => check(true, "and the next press starts the machine"),
    async () => check(false, `after a failed download: ${await box.locator(".vm-status").textContent()}`),
  );
  check(await page.locator(".xterm").count() === 1, "with one terminal");
  await page.close();
}
await browser.close();
process.exit(failures ? 1 : 0);
