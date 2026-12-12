// Browser USB end to end (the kit's JSPI client with USB, dist/wasm/web): drives Chrome through the DevTools
// protocol, as wasm-session.mjs does, and shares a USB device the web client gets through WebUSB.
//
//   node usb-web.mjs <page url> <gateway host:port> <user> <password> <out dir>
//
// Chrome runs HEADED (DISPLAY must name an X server, Xvfb in CI): 🔎 headless Chrome may have no USB
// device service. The device is the one Chrome's enterprise policy WebUsbAllowDevicesForUrls grants
// the page (usb-web-e2e.sh writes the policy), so no chooser opens: navigator.usb.getDevices() has it.
//
// Steps: open the page; wait for cross-origin isolation and the client; wait until the client has
// USB (the page's "Share a USB device (preview)" button is on, which it is only when the client
// exports _libusb_get_version); share the granted device(s) with the page's hook
// freerdpUsbShareGranted() (the same open-and-close check as a click in Chrome's chooser, no chooser);
// fill gateway, user and password; Connect (the page adds /usb:id:<vid>:<pid> to the client's
// arguments); keep the tab open until <out dir>/close exists (usb-web-e2e.sh writes it once it has
// seen what it waits for), at most USB_WEB_TIMEOUT seconds (default 300); close the tab (its WebUSB
// devices close with it, the session ends); save <out dir>/console.txt (the page's Log, then the
// console) and usb-web.png.
//
// Exit: 0 when the session started with the device shared and the tab closed on cue; 1 when a step
// failed (each says which); 2 when the close file never came (the logs are saved all the same).
// CHROME=<binary> picks the browser; CHROME_FLAGS adds flags.
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";

const [url, gateway, user, password, out] = process.argv.slice(2);
if (!out) { console.error("usage: node usb-web.mjs <page url> <gateway host:port> <user> <password> <out dir>"); process.exit(1); }
mkdirSync(out, { recursive: true });
const timeout = Number(process.env.USB_WEB_TIMEOUT || 300);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const profile = mkdtempSync(join(tmpdir(), "usb-web-"));
// port 0: Chrome picks a free one and writes it to DevToolsActivePort (a Chrome left on a fixed port
// by an earlier run would answer instead, and hang this one)
const chrome = spawn(process.env.CHROME || "google-chrome", ["--remote-debugging-port=0", `--user-data-dir=${profile}`,
  "--no-first-run", "--no-default-browser-check", "--window-size=1280,900", "--mute-audio",
  ...(process.env.CHROME_FLAGS ? process.env.CHROME_FLAGS.split(" ") : []), "about:blank"], { stdio: "ignore" });
let ended = false;
// Chrome must be gone before its profile can be removed
const done = (code, why = "") => {
  if (why) console.log(why);
  if (ended) return; ended = true;
  const finish = () => { rmSync(profile, { recursive: true, force: true }); process.exit(code); };
  if (chrome.exitCode !== null) finish(); else { chrome.once("exit", finish); chrome.kill(); }
};
process.on("SIGTERM", () => done(1, "stopped (SIGTERM)"));
process.on("SIGINT", () => done(1, "stopped (SIGINT)"));

let port;
for (let i = 0; i < 150 && !port; i++) {
  await sleep(200);
  try { port = readFileSync(join(profile, "DevToolsActivePort"), "utf8").split("\n")[0]; } catch {}
}
if (!port) done(1, "Chrome did not start (no DevToolsActivePort): is DISPLAY set?");
let target;
for (let i = 0; i < 150 && !target; i++) {
  await sleep(200);
  try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === "page"); } catch {}
}
if (!target) done(1, "no page target in Chrome");
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener("open", r));
let id = 0, closing = false; const pending = new Map(); const logs = [];
ws.addEventListener("message", (e) => {
  const m = JSON.parse(e.data);
  if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result); pending.delete(m.id); }
  if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map((a) => a.value ?? a.description).join(" "));
  if (m.method === "Runtime.exceptionThrown") logs.push("EXCEPTION " + (m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text));
  // the browser's own messages (blocked requests, security checks)
  if (m.method === "Log.entryAdded") logs.push(`[browser ${m.params.entry.source}] ${m.params.entry.text}`);
});
ws.addEventListener("close", () => { if (!ended && !closing) logs.push("[usb-web] DevTools connection closed"); });
// every call gives up after 30 s: a stuck page fails the step instead of hanging the job
const send = (method, params = {}) => new Promise((r) => {
  const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params }));
  setTimeout(() => { if (pending.delete(i)) r({ timedOut: method }); }, 30000);
});
const ev = async (expression) => (await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true, userGesture: true }))?.result?.value;
async function saveLogs() {
  const pageLog = await ev("document.getElementById('log')?.textContent ?? ''").catch(() => "") ?? "";
  writeFileSync(join(out, "console.txt"), pageLog + "\n--- console ---\n" + logs.join("\n") + "\n");
}
async function fail(why) { console.log(why); await saveLogs(); done(1); await new Promise(() => {}); }

await send("Runtime.enable"); await send("Page.enable"); await send("Log.enable");
// the stall try (usb-g3, browser-usb-stall-analysis.v1.md): a main-thread heartbeat in every document
// this tab loads. A timer due every 10 ms that fires late means the main thread did not return to its
// event loop for that long: libusb's WebUSB calls (proxied to the main thread) wait for exactly that.
await send("Page.addScriptToEvaluateOnNewDocument", { source: `(() => { let t = performance.now();
  setInterval(() => { const n = performance.now();
    if (n - t > 100) console.log("[hb] main thread gap " + Math.round(n - t) + " ms ending " + new Date().toISOString().slice(11, 23));
    t = n; }, 10); })();` });
await send("Page.navigate", { url });
let isolated = false;
for (let i = 0; i < 100 && !isolated; i++) {
  await sleep(300);
  isolated = await ev("self.crossOriginIsolated === true");
  if (!isolated && i === 49) { console.log("not cross-origin isolated after 15 s: reloading once"); await send("Page.reload"); }
}
console.log(`cross-origin isolated: ${isolated}`);
if (!isolated) await fail("the page never became cross-origin isolated");

let ready = false;
for (let i = 0; i < 200 && !ready; i++) {
  await sleep(300);
  ready = await ev("document.getElementById('status')?.textContent === 'ready' && !document.getElementById('go')?.disabled");
}
console.log(`client ready: ${ready}`);
if (!ready) await fail("the client never became ready");

// the client has USB: the page turned its button on (Module._libusb_get_version exported)
const usb = await ev(`({ webusb: !!navigator.usb, exported: typeof Module?._libusb_get_version === "function",
  row: !document.getElementById('usbRow')?.hidden, button: document.getElementById('usbShare')?.disabled === false })`);
console.log(`usb: ${JSON.stringify(usb)}`);
if (!usb?.webusb) await fail("this Chrome has no navigator.usb");
if (!usb.exported || !usb.button) await fail("the client has no USB (no _libusb_get_version), or the page kept its button off");

// the policy-granted device(s), shared as a pick would share them
const granted = await ev("navigator.usb.getDevices().then((l) => l.map((d) => d.vendorId.toString(16).padStart(4, '0') + ':' + d.productId.toString(16).padStart(4, '0') + ' ' + (d.productName || '')))");
console.log(`granted by the policy: ${JSON.stringify(granted)}`);
const shared = await ev("window.freerdpUsbShareGranted()");
const arg = await ev("usbArg()");
console.log(`shared: ${shared}, client argument: ${arg || "(none)"}`);
writeFileSync(join(out, "usb-web.json"), JSON.stringify({ usb, granted, shared, arg }, null, 2) + "\n");
if (!shared) await fail(`no device shared: the policy granted ${granted?.length ?? 0}, and the page's open-and-close check refused the rest (see console.txt)`);

const fill = `document.getElementById('gateway').value = ${JSON.stringify(gateway)};
              document.getElementById('user').value = ${JSON.stringify(user)};
              document.getElementById('pass').value = ${JSON.stringify(password)}; true`;
const held = `document.getElementById('gateway').value === ${JSON.stringify(gateway)} &&
              document.getElementById('user').value === ${JSON.stringify(user)} &&
              document.getElementById('pass').value === ${JSON.stringify(password)}`;
let filled = false;
for (let i = 1; i <= 5 && !filled; i++) {
  await ev(fill);
  await sleep(1000);
  filled = await ev(held);
  console.log(`form filled (attempt ${i}): ${filled}`);
}
if (!filled) await fail("the form did not hold its fields");
// the main thread's CPU profile from Connect on (1 ms samples): what it ran during a heartbeat gap
await send("Profiler.enable");
await send("Profiler.setSamplingInterval", { interval: 1000 });
await send("Profiler.start");
let profiling = true;
const stopProfile = async () => {
  if (!profiling) return;
  profiling = false;
  const p = await send("Profiler.stop");
  if (p?.profile) writeFileSync(join(out, "main.cpuprofile"), JSON.stringify(p.profile));
  console.log(`main thread profile: ${p?.profile ? p.profile.samples.length + " samples" : "none (" + JSON.stringify(p) + ")"}`);
};
await ev("document.getElementById('go').click(); true");
console.log(`connect clicked at ${new Date().toISOString().slice(11, 23)}`);

// until usb-web-e2e.sh says it has seen enough, or the time is up
const cue = join(out, "close");
let cued = false, last = "";
for (let s = 0; s < timeout && !cued; s++) {
  await sleep(1000);
  cued = existsSync(cue);
  if (s === 60) await stopProfile();
  if (s % 10 === 0) {
    const st = await ev("document.getElementById('status')?.textContent ?? ''");
    if (st !== last) { console.log(`page status after ${s} s: ${st}`); last = st; }
  }
}
console.log(cued ? "close cue found" : `no close cue after ${timeout} s`);
await stopProfile();
const shot = await send("Page.captureScreenshot", { format: "png" });
if (shot?.data) writeFileSync(join(out, "usb-web.png"), Buffer.from(shot.data, "base64"));
await saveLogs();
// closing the tab closes its WebUSB devices and its session: the host's copy of the device goes
closing = true;
await fetch(`http://127.0.0.1:${port}/json/close/${target.id}`).catch(() => {});
console.log("tab closed");
await sleep(3000);
done(cued ? 0 : 2);
