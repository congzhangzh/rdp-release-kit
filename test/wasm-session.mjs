// Drives headless Chrome through the DevTools protocol: opens the page,
// waits for cross-origin isolation (the service worker reloads the page once
// on hosts without COOP/COEP), logs in with a synthetic password and saves a
// screenshot.
//
//   node wasm-session.mjs <page url> <gateway host:port> <user> <password> <out dir>
//
// CHROME=<binary> picks the browser (default google-chrome; the Windows host
// test passes Chrome's path). Prints the AV1 decoders the page configured
// (WebCodecs, on a key frame: profile 0 = 4:2:0, 1 = 4:4:4), as its Info does.
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";

const [url, gateway, user, password, out] = process.argv.slice(2);
const sleep = ms => new Promise(r => setTimeout(r, ms));
const profile = mkdtempSync(join(tmpdir(), "wasm-session-"));
const chrome = spawn(process.env.CHROME || "google-chrome", ["--headless=new", "--remote-debugging-port=9347",
  `--user-data-dir=${profile}`, "--no-first-run", "--window-size=1280,900", "--mute-audio",
  "--enable-unsafe-swiftshader", ...(process.env.CHROME_FLAGS ? process.env.CHROME_FLAGS.split(" ") : []),
  "about:blank"], { stdio: "ignore" });
// Chrome must be gone before its profile can be removed
const done = code => {
  chrome.once("exit", () => { rmSync(profile, { recursive: true, force: true }); process.exit(code); });
  chrome.kill();
};

let target;
for (let i = 0; i < 150 && !target; i++) {
  await sleep(200);
  try { target = (await (await fetch("http://127.0.0.1:9347/json")).json()).find(t => t.type === "page"); } catch {}
}
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise(r => ws.addEventListener("open", r));
let id = 0; const pending = new Map(); const logs = [];
ws.addEventListener("message", e => {
  const m = JSON.parse(e.data);
  if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result); pending.delete(m.id); }
  if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map(a => a.value).join(" "));
  // the browser's own messages (blocked requests, security checks)
  if (m.method === "Log.entryAdded") logs.push(`[browser ${m.params.entry.source}] ${m.params.entry.text}`);
});
const send = (method, params = {}) => new Promise(r => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expression => (await send("Runtime.evaluate", { expression, returnByValue: true, userGesture: true }))?.result?.value;

// A public page needs the user's permission to reach 127.0.0.1 (Chrome's
// Local Network Access); grant it as a user clicking "Allow" would. The
// permission's name changed between Chrome versions: grant all of them.
if (!/^http:\/\/(127\.0\.0\.1|localhost)[:/]/.test(url)) {
  const v = await (await fetch("http://127.0.0.1:9347/json/version")).json();
  const bws = new WebSocket(v.webSocketDebuggerUrl);
  await new Promise(r => bws.addEventListener("open", r));
  let bid = 0;
  const bsend = (method, params) => new Promise(r => {
    const i = ++bid;
    bws.addEventListener("message", e => { const m = JSON.parse(e.data); if (m.id === i) r(m); });
    bws.send(JSON.stringify({ id: i, method, params }));
  });
  // for both schemes: a site may redirect http:// to https://
  const host = new URL(url).host;
  for (const origin of [`https://${host}`, `http://${host}`])
    for (const name of ["local-network-access", "loopback-network", "local-network"])
      await bsend("Browser.setPermission", { permission: { name }, setting: "granted", origin });
  console.log(`granted local network access to ${host}`);
}

await send("Runtime.enable"); await send("Page.enable"); await send("Log.enable");
await send("Page.navigate", { url });
let isolated = false;
for (let i = 0; i < 100 && !isolated; i++) {
  await sleep(300);
  isolated = await ev("self.crossOriginIsolated === true");
  // served without COOP/COEP, the page is isolated only after coi-serviceworker's reload; on a
  // cold Chrome (a job's first page) that reload was sometimes lost, and the login never began
  // (screens rung 1 in CI, 2026-10-28): reload once ourselves halfway
  if (!isolated && i === 49) { console.log("not cross-origin isolated after 15 s: reloading once"); await send("Page.reload"); }
}
console.log(`cross-origin isolated: ${isolated}`);
if (!isolated) done(1);

// wait until the WASM runtime is ready, then fill the form and connect: filled any earlier,
// the page's own start (loading the remembered settings) can overwrite the fields
let ready = false;
for (let i = 0; i < 200 && !ready; i++) {
  await sleep(300);
  ready = await ev("document.getElementById('status')?.textContent === 'ready' && !document.getElementById('go')?.disabled");
}
console.log(`client ready: ${ready}`);
if (!ready) done(1);
// even after ready, a late start step could still overwrite them: fill, give the page a
// second, read the fields back, and connect only once they hold (an empty user leaves xrdp
// waiting at its login screen, which once failed CI runs at random)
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
if (!filled) done(1);
await ev("document.getElementById('go').click(); true");
await sleep(25000);
// what the page has of the server (freerdp-web 20261203.1+: abilities.js, freerdpWeb.server) and
// whether its toolbar offers the server's screens (20261203.2+), for wasm-session.sh's checks
const server = await ev(`JSON.stringify({ abilitiesPage: !!globalThis.FreeRDPAbilities, server: globalThis.freerdpWeb?.server ?? null,
  serverScreensButton: document.getElementById("tbServerScreens") ? !document.getElementById("tbServerScreens").hidden : null,
  pickExport: typeof globalThis.Module?._freerdp_web_screens_pick === "function" })`);
writeFileSync(join(out, "server.json"), (server ?? "null") + "\n");
console.log(`the page has of the server: ${server}`);
// PICK_SCREEN=<n>: Server screens on the toolbar, as a user ticks it: screen n first, then every
// other screen off, each click waiting for the server's next list; pick.json has the server's
// picture (RDPGFX surface 1), its list and the session's start, before and after
if (process.env.PICK_SCREEN && JSON.parse(server ?? "{}").serverScreensButton) {
  const want = Number(process.env.PICK_SCREEN);
  const snap = async () => JSON.parse(await ev(`JSON.stringify((() => { const n = clientStats() || {};
    return { surface: [n.RDPGFX_SURFACE1_WIDTH ?? 0, n.RDPGFX_SURFACE1_HEIGHT ?? 0], started: typeof info !== "undefined" ? info.started : null,
      list: n.SERVER_SCREENS_LIST ?? 0, screens: freerdpClientStats.strings(Module).SERVER_SCREENS ?? "" }; })())`));
  const ticks = () => ev(`[...document.querySelectorAll("#serverScreensMenu [role=menuitemcheckbox]")]
    .filter((b) => b.getAttribute("aria-checked") === "true").map((b) => +b.dataset.n)`);
  const click = async (n) => {
    const list = (await snap()).list;
    await ev(`document.querySelector('#serverScreensMenu [data-n="${n}"]').click(); true`);
    for (let i = 0; i < 30 && (await snap()).list === list; i++) await sleep(500);
    console.log(`server screens: clicked ${n}, the ticks now ${JSON.stringify(await ticks())}`);
  };
  const before = await snap();
  await ev(`document.getElementById("tbServerScreens").click(); true`);
  await sleep(500);
  if (!(await ticks()).includes(want)) await click(want);
  for (const n of (await ticks()).filter((x) => x !== want)) await click(n);
  // the surface's size is copied each second at most
  let after = await snap();
  for (let i = 0; i < 20 && after.surface.join() === before.surface.join(); i++) { await sleep(500); after = await snap(); }
  const pick = { want, before, after, ticks: await ticks(), status: await ev(`document.querySelector("#serverScreensMenu small")?.textContent ?? ""`) };
  writeFileSync(join(out, "pick.json"), JSON.stringify(pick, null, 1) + "\n");
  console.log(`server screens: picked ${want}: surface ${before.surface.join("x")} -> ${after.surface.join("x")}, same session: ${before.started === after.started}`);
  await ev(`document.getElementById("tbServerScreens").click(); true`);   // the menu closes again
  await sleep(1000);
}
const shot = await send("Page.captureScreenshot", { format: "png" });
writeFileSync(join(out, "wasm-session.png"), Buffer.from(shot.data, "base64"));
const pageLog = await ev("document.getElementById('log')?.textContent ?? ''");
writeFileSync(join(out, "page.log"), pageLog + "\n--- console ---\n" + logs.join("\n"));
console.log(`page status: ${await ev("document.getElementById('status')?.textContent")}`);
console.log(`av1 decoders configured: ${await ev("[...(globalThis.Module?.freerdpAv1?.decoders?.values() ?? [])].filter((d) => d.profile >= 0).map((d) => 'profile ' + d.profile).join(', ') || 'none'")}`);
done(0);
