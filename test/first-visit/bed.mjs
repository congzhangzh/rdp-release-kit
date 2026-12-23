// Does the page become ready on a FIRST visit, when it reloads itself once to become isolated?
//   node bed.mjs <out> <rounds> <busy processes> <name>=<site>...
// Every visit: a new Chrome with a new profile, started as test/wasm-session.mjs starts it. The
// sites take turns. READY = isolated and the status says "ready" within LIMIT ms. A visit that
// is not ready leaves its picture, the page's words and the server's lines, says whether the
// page can still fetch a file, and gets ONE reload by hand.
import { spawn } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { tmpdir } from "node:os";
import { fileURLToPath } from "node:url";

const [outArg, rounds, busy, ...sites] = process.argv.slice(2);
const out = resolve(outArg); mkdirSync(out, { recursive: true });
const LIMIT = Number(process.env.LIMIT || 30000), PY = process.env.PYTHON || "python";
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const children = [];
const start = (cmd, args) => { const p = spawn(cmd, args, { stdio: ["ignore", "ignore", "inherit"] }); children.push(p); return p; };
process.on("exit", () => children.forEach((p) => { try { p.kill(); } catch {} }));

const servers = [];
for (const s of sites) {
  const i = s.indexOf("="), name = s.slice(0, i), pf = join(out, `${name}.port`);
  start(PY, [fileURLToPath(new URL("serve.py", import.meta.url)), resolve(s.slice(i + 1)), pf]);
  for (let n = 0; n < 200 && !existsSync(pf); n++) await sleep(50);
  servers.push({ name, url: `http://127.0.0.1:${readFileSync(pf, "utf8")}` });
}
for (let i = 0; i < Number(busy); i++) start(process.execPath, ["-e", "for(;;);"]);

const STATE = `JSON.stringify({ iso: self.crossOriginIsolated, status: document.getElementById('status')?.textContent?.slice(0, 200) ?? null,
  state: document.readyState, scripts: [...document.scripts].map((s) => s.src.split('/').pop()), controlled: !!navigator.serviceWorker?.controller,
  loaded: performance.getEntriesByType('resource').map((r) => r.name.split('/').pop() + ' ' + Math.round(r.startTime) + '-' + Math.round(r.responseEnd)) })`;

async function visit(s, n) {
  await (await fetch(`${s.url}/__log`)).text();
  const res = { site: s.name, n }, profile = mkdtempSync(join(tmpdir(), "first-visit-"));
  const chrome = spawn(process.env.CHROME || "google-chrome", ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`,
    "--no-first-run", "--window-size=1280,900", "--mute-audio", "--enable-unsafe-swiftshader", "about:blank"], { stdio: "ignore" });
  children.push(chrome);
  const gone = new Promise((r) => chrome.once("exit", r));
  try {
    let port, target;
    for (let i = 0; i < 600 && !port; i++) { await sleep(50); try { port = readFileSync(join(profile, "DevToolsActivePort"), "utf8").split("\n")[0]; } catch {} }
    for (let i = 0; i < 200 && !target; i++) { try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === "page"); } catch {} if (!target) await sleep(50); }
    if (!target) throw new Error("Chrome gave no page target");
    const ws = new WebSocket(target.webSocketDebuggerUrl); await new Promise((r) => ws.addEventListener("open", r));
    let id = 0; const pending = new Map(), words = [];
    ws.addEventListener("message", (e) => {
      const m = JSON.parse(e.data);
      if (m.id) { pending.get(m.id)?.(m.result ?? {}); pending.delete(m.id); return; }
      if (m.method === "Page.frameNavigated" && !m.params.frame.parentId) words.push("-- navigation");
      if (m.method === "Runtime.consoleAPICalled") words.push(m.params.args.map((a) => a.value ?? a.description).join(" ").slice(0, 200));
      if (m.method === "Runtime.exceptionThrown") words.push("EXCEPTION " + (m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text).slice(0, 300));
      if (m.method === "Log.entryAdded") words.push(`[browser ${m.params.entry.source}] ${m.params.entry.text}`);
    });
    const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); setTimeout(() => { if (pending.delete(i)) r({ none: true }); }, 8000); });
    const ev = async (expression, awaitPromise = false) => (await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise }))?.result?.value;
    const ready = async () => { const t = Date.now(); while (Date.now() - t < LIMIT) { if (await ev("self.crossOriginIsolated === true && document.getElementById('status')?.textContent === 'ready'")) return Date.now() - t; await sleep(150); } return null; };
    await send("Page.enable"); await send("Runtime.enable"); await send("Log.enable");
    await send("Page.navigate", { url: `${s.url}/index.html` });
    res.ms = await ready();
    const log = await (await fetch(`${s.url}/__log`)).json(), at = (kind, name, from = 0) => log.findIndex((l, i) => i >= from && l[1] === kind && l[2] === name);
    const first = at("GET", "/index.html"), again = at("GET", "/index.html", first + 1), app = at("GET", "/app.js"), end = log.findIndex((l) => l[1] !== "GET" && l[2] === "/app.js");
    res.reload = again < 0 ? "none" : app < 0 || app > again ? "before app.js" : end < 0 || end > again ? "in app.js" : "after app.js";
    if (res.ms === null) {
      const state = await ev(STATE), more = await ev("Promise.race([fetch('MANIFEST?' + Math.random()).then((r) => 'fetch ' + r.status, (e) => 'fetch failed: ' + e), new Promise((r) => setTimeout(() => r('fetch: no answer in 5 s'), 5000))])", true);
      const shot = await send("Page.captureScreenshot", { format: "png" });
      writeFileSync(join(out, `${s.name}-${n}.json`), JSON.stringify({ res, state: state && JSON.parse(state), more, words, log }, null, 1));
      if (shot.data) writeFileSync(join(out, `${s.name}-${n}.png`), Buffer.from(shot.data, "base64"));
      await send("Page.reload"); await sleep(500); const ms = await ready(); res.more = more; res.byHand = ms === null ? "still not ready" : `ready after ${ms} ms`;
    }
    ws.close();
  } catch (e) { res.error = String(e); }
  chrome.kill(); await Promise.race([gone, sleep(5000)]); if (chrome.exitCode === null) { chrome.kill("SIGKILL"); await Promise.race([gone, sleep(3000)]); }
  children.splice(children.indexOf(chrome), 1);
  await sleep(200); try { rmSync(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 }); } catch {}
  appendFileSync(join(out, "visits.jsonl"), JSON.stringify(res) + "\n"); return res;
}

const sum = {};
for (let n = 1; n <= Number(rounds); n++) for (const s of n % 2 ? servers : [...servers].reverse()) {
  const r = await visit(s, n), x = sum[s.name] ??= { visits: 0, ready: 0, notReady: 0, errors: 0, reload: {}, helpedByHand: 0, ms: [] };
  x.visits++;
  if (r.error) { x.errors++; console.log(`ERROR ${s.name} ${n}: ${r.error}`); continue; }
  x.reload[r.reload] = (x.reload[r.reload] || 0) + 1;
  if (r.ms !== null) { x.ready++; x.ms.push(r.ms); continue; }
  x.notReady++; if (r.byHand.startsWith("ready")) x.helpedByHand++;
  console.log(`NOT READY ${s.name} ${n}: reload ${r.reload}; ${r.more}; by hand: ${r.byHand}`);
}
for (const [name, x] of Object.entries(sum)) { x.ms.sort((a, b) => a - b); console.log(`RESULT ${name}: ${x.ready} of ${x.visits} ready, ${x.notReady} not, ${x.errors} errors; reload ${JSON.stringify(x.reload)}; middle ${x.ms[x.ms.length >> 1]} ms, longest ${x.ms.at(-1)} ms; a reload by hand helped ${x.helpedByHand} of ${x.notReady}`); delete x.ms; }
writeFileSync(join(out, "sum.json"), JSON.stringify(sum, null, 1));
process.exit(0);
