// The demo groups' web entries, one per run (web-demo.sh says how it is run and what each entry is):
//
//   node web-demo.mjs <entry> <out dir> <video.mp4>
//
// Every entry is a real visit of FreeRDP Web to the one FreeRDP shadow server (GNOME on Wayland, 127.0.0.1:3388),
// and proves itself from the client's own reading (the page's Info panel) or from the server (the remote
// clipboard, the file on its disk), never by a caption alone. A check that fails ends the entry with a FAIL:
// nothing is published under a label the picture does not prove (no silent fallback).
import { appendFileSync, readFileSync, writeFileSync, existsSync, rmSync } from "node:fs";
import { join } from "node:path";
import { start, sleep } from "./cdp.mjs";

const [entry, out, video] = process.argv.slice(2);
const PAGE = "http://127.0.0.1:8199/index.html";
const USER = "tester", PASSWORD = "kit-test-pw";   // the bed's synthetic user
const KIT = process.env.DEMO_KIT || "";
let failed = false;
const check = (name, ok, detail = "") => {
  const line = `${ok ? "PASS" : "FAIL"}  ${name}${detail ? ": " + detail : ""}`;
  console.log(line); appendFileSync(join(out, "checks.txt"), line + "\n");
  if (!ok) failed = true;
  return ok;
};
const note = text => { console.log("NOTE  " + text); appendFileSync(join(out, "checks.txt"), "NOTE  " + text + "\n"); };
// a command run as the desktop's user on the server (web-demo.sh answers it): { out, code }
let rpcN = 0;
async function server(cmd, ms = 30000) {
  const n = String(++rpcN).padStart(3, "0"), req = join(out, "rpc", n + ".req"), res = join(out, "rpc", n + ".res");
  writeFileSync(req + ".tmp", cmd); writeFileSync(req, cmd); rmSync(req + ".tmp");
  for (let t = 0; t < ms; t += 200) {
    if (existsSync(res)) {
      const text = readFileSync(res, "utf8"), m = /exit (\d+)\n$/.exec(text);
      return { out: m ? text.slice(0, m.index) : text, code: m ? +m[1] : -1 };
    }
    await sleep(200);
  }
  return { out: "", code: -1 };
}
const hashes = () => {
  try { return JSON.parse(readFileSync(join(out, "webtransport-hashes.json"), "utf8")).hashes.map(h => h.sha256); } catch { return []; }
};

const LABELS = {
  "connect-ws": "Web page → websockify → FreeRDP shadow server, GNOME Wayland",
  "connect-iwa": "Web page installed as an app (direct TCP) → FreeRDP shadow server, GNOME Wayland",
  "connect-wt": "Web page, WebTransport (QUIC) → FreeRDP shadow server, GNOME Wayland",
  "clip-text": "Web page ⇄ FreeRDP shadow server, GNOME Wayland: clipboard",
  "clip-files": "Web page ⇄ FreeRDP shadow server, GNOME Wayland: files",
  "stats": "Web page → FreeRDP shadow server, GNOME Wayland: the stats panel",
  "codecs": "Web page → FreeRDP shadow server, GNOME Wayland: AV1 and AV2",
  "camera": "Web page camera → FreeRDP shadow server, GNOME Wayland",
  "usb": "Web page USB device → FreeRDP shadow server, GNOME Wayland",
};
if (!LABELS[entry]) { console.error("unknown entry " + entry); process.exit(2); }
const IWA = entry === "connect-iwa";
const flags = ["--disable-dev-shm-usage", "--no-sandbox"];   // in a container, as its only user
if (IWA) flags.push("--enable-features=IsolatedWebApps,IsolatedWebAppDevMode", "--install-isolated-web-app-from-url=http://127.0.0.1:8080/");
if (entry === "camera") flags.push("--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream");
const S = await start(out, { flags, label: LABELS[entry], kit: KIT });
// The codecs' AV1 parts: the page's own decoder, dav1d (demo-groups.v5: "the page's own decoders"), as in a
// browser without WebCodecs: the client takes WebCodecs for AV1 whenever VideoDecoder exists
// (_av1_wc_js_available in its glue) and dav1d otherwise, and the Info panel's Live row names which.
// DEMO_AV1_DECODER=webcodecs keeps the browser's decoder.
const AV1_DECODER = process.env.DEMO_AV1_DECODER || "dav1d";
if (entry === "codecs" && AV1_DECODER === "dav1d")
  await S.send("Page.addScriptToEvaluateOnNewDocument", { source: "delete self.VideoDecoder; delete self.EncodedVideoChunk;" });
const { ev, caption, clickOn, typeInPage, waitFor, shot, send } = S;
// Chrome's own prompts a user answers once (Local Network Access before a connection to 127.0.0.1 from an app,
// the clipboard): granted for the page's origin over the browser's protocol, and the caption says so
async function grant(origin, names) {
  const got = [];
  for (const n of names) {
    try { await send("Browser.grantPermissions", { origin, permissions: [n] }); got.push(n); } catch (e) { note(`no permission ${n} in this Chrome: ${e.message}`); }
  }
  return got;
}
const end = async code => {
  try { await S.finish(code === 0 ? video : null); } catch (e) { console.error(String(e)); code = 1; }
  process.exit(code);
};
process.on("unhandledRejection", async e => { check("the visit ran", false, String(e?.stack || e)); await end(1); });

// The page: loaded, isolated, the client ready, the overlays laid on it
async function load(url) {
  await send("Page.navigate", { url });
  await sleep(1500);
  const ok = await waitFor("self.crossOriginIsolated === true && document.getElementById('status')?.textContent === 'ready'", 180000, 300);
  await S.overlay();
  return check("the page is ready (cross-origin isolated, the client loaded)", !!ok, await ev("location.href"));
}
// The form as a user types it: Server (the server's 3388) and the user
async function typeForm() {
  await caption("Server: 127.0.0.1:3388, user: tester");
  await clickOn("#server"); await ev("document.getElementById('server').select(), true"); await typeInPage("127.0.0.1:3388", 55);
  await clickOn("#user"); await ev("document.getElementById('user').select(), true"); await typeInPage(USER, 55);
  await sleep(500);
  return check("the form's Server is the server's 3388", (await ev("document.getElementById('server').value")) === "127.0.0.1:3388");
}
// Connect: the password typed, Connect clicked for real (its full screen request needs the browser's activation)
async function connect() {
  await caption("The password, then Connect");
  await clickOn("#pass"); await typeInPage(PASSWORD, 45);
  await sleep(400);
  await clickOn("#go");
  const ok = await waitFor("document.body.classList.contains('session') && !!document.getElementById('canvas')?.width", 60000, 300);
  await S.overlay();
  // the page offers to keep the typed password in its passkey vault (app.js offerSave): "Not now"
  if (ok && await waitFor("!document.getElementById('saveBar').hidden", 6000, 200)) {
    await sleep(1200); await clickOn("#saveLater"); await sleep(500);
  }
  if (!ok) {
    await shot(join(out, `${entry}-fail.png`));
    note("the page: " + await ev(`JSON.stringify({ url: location.href, status: document.getElementById('status')?.textContent,
      end: document.getElementById('end')?.innerText?.slice(0, 400), log: (document.getElementById('log')?.textContent || '').trim().split('\\n').slice(-15) })`));
  }
  return check("a session started", !!ok);
}
// The Info panel's rows: { label: value }
const info = async () => {
  const t = await ev("document.getElementById('infoTable')?.innerText || ''");
  return Object.fromEntries(t.split("\n").map(l => l.split("\t")).filter(c => c.length >= 2).map(c => [c[0].trim(), c.slice(1).join(" ").trim()]));
};
async function openInfo() {
  if (await ev("!document.getElementById('info').hidden")) return true;
  // the toolbar hides itself in a session: rest the pointer at the top edge first (app.js showToolbar)
  await S.moveTo(960, 2, 500); await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: 960, y: 2 });
  await waitFor("!document.body.classList.contains('tbhide')", 4000, 100);
  await clickOn("#tbInfo");
  return waitFor("!document.getElementById('info').hidden && document.getElementById('infoTable').rows.length > 3", 8000, 200);
}
// rows of the Info panel ringed in the recording (and the screenshot): the panel redraws every second
// (app.js), so the ring is laid again on a timer; ring([]) takes it off
const ring = labels => ev(`(() => { window.__ring = ${JSON.stringify(labels)};
  const lay = () => { for (const tr of document.querySelectorAll("#infoTable tr")) {
    const on = window.__ring.some(l => (tr.cells[0]?.innerText || "").trim().startsWith(l));
    for (const td of tr.cells) { td.style.background = on ? "rgba(255,183,3,.32)" : ""; td.style.color = on ? "#fff" : "";
      td.style.boxShadow = on ? "inset 0 2px 0 #ffb703, inset 0 -2px 0 #ffb703" : ""; } } };
  clearInterval(window.__ringTimer); lay(); if (window.__ring.length) window.__ringTimer = setInterval(lay, 150); return true; })()`);
const closeInfo = async () => { await ring([]); if (await ev("!document.getElementById('info').hidden")) await clickOn("#tbInfo"); await sleep(400); };
async function disconnect() {
  await caption("");
  await ev("document.getElementById('tbQuit').click(), true");
  await sleep(1500);
}

// ---- How it connects --------------------------------------------------------------------------
// The transport row must name the way, and nothing else (a fallback, e.g. "WebSocket gateway (WebTransport: …)", fails)
async function proveTransport(want, wrong, name) {
  await openInfo();
  const t0 = Date.now(); let row = "";
  while (Date.now() - t0 < 20000) { row = (await info()).Transport || ""; if (want.test(row) || wrong.test(row)) break; await sleep(500); }
  await ring(["Transport"]);
  const ok = check(`the stats panel's Transport row says ${name}`, want.test(row) && !wrong.test(row), JSON.stringify(row));
  await caption(`Transport: ${row}`);
  await sleep(4000);
  await shot(join(out, `${entry}-transport.png`));
  writeFileSync(join(out, `${entry}-info.txt`), JSON.stringify(await info(), null, 1) + "\n");
  await sleep(4000);
  return ok;
}

async function connectWT() {
  const h = hashes();
  if (!check("the server's WebTransport certificate hashes", h.length > 0, `${h.length} hashes`)) return end(1);
  // the server's ready link (its log and its install print it): the address, the certificates to pin, the user
  const url = `${PAGE}?fs=0#wt=127.0.0.1:3388&hashes=${h.join(",")}&user=${USER}`;
  if (!await load(url)) return end(1);
  await S.record();
  await caption("FreeRDP Web, opened from the server's ready link: 127.0.0.1:3388 and its certificates");
  await sleep(2500);
  await ev("document.getElementById('advancedPanel').open = true, true");
  await ring([]);
  const tr = await ev("document.getElementById('transport')?.value");
  note(`Advanced, Transport: ${tr}`);
  await caption("Advanced: no gateway; the page goes straight to the server over WebTransport (HTTP/3, QUIC)");
  await sleep(3000);
  await ev("document.getElementById('advancedPanel').open = false, true");
  if (!await connect()) return end(1);
  await caption("Connected: QUIC over UDP to port 3388, no gateway");
  await sleep(3000);
  const ok = await proveTransport(/^WebTransport \(127\.0\.0\.1:3388, UDP\)/, /WebSocket|connecting/, "WebTransport to 127.0.0.1:3388, UDP");
  await disconnect();
  return end(ok && !failed ? 0 : 1);
}

async function connectWS() {
  // a user whose network lets no UDP through, or a browser without WebTransport: the gateway (websockify on
  // the client's side here, TCP to the server's 3388) and WebSocket, chosen in Advanced
  if (!await load(`${PAGE}?fs=0`)) return end(1);
  await S.record();
  await caption("FreeRDP Web, and a gateway (websockify) beside the browser, TCP to the server's port 3388");
  await sleep(2500);
  await typeForm();
  await clickOn("#advancedPanel > summary");
  await sleep(600);
  await caption("Advanced: Transport WebSocket, through the gateway 127.0.0.1:3390");
  await ev("(() => { const s = document.getElementById('transport'); s.value = 'websocket'; s.dispatchEvent(new Event('change', { bubbles: true })); return s.value; })()");
  await clickOn("#gateway"); await ev("document.getElementById('gateway').select(), true");
  await typeInPage("127.0.0.1:3390", 60);
  await ev("document.getElementById('gateway').dispatchEvent(new Event('change', { bubbles: true })), true");
  await sleep(2000);
  await clickOn("#advancedPanel > summary");
  if (!await connect()) return end(1);
  await caption("Connected: WebSocket to the gateway, TCP from there to port 3388");
  await sleep(3000);
  const ok = await proveTransport(/^WebSocket gateway$/, /WebTransport/, "WebSocket gateway");
  const ws = await server("true");   // (the rpc works; the gateway's own log is the client's)
  if (existsSync(join(out, "websockify.log"))) {
    const log = readFileSync(join(out, "websockify.log"), "utf8");
    check("websockify carried the session to 127.0.0.1:3388", /connecting to: 127\.0\.0\.1:3388/.test(log), (log.match(/connecting to: \S+/) || [""])[0]);
  }
  void ws;
  await disconnect();
  return end(!failed ? 0 : 1);
}

async function connectIWA() {
  // the page installed as an Isolated Web App (Chrome's dev mode here; a signed bundle for users): the app
  // opens its own TCP connection to the server (Direct Sockets), no gateway, no WebTransport
  let app = "";
  for (let i = 0; i < 60 && !app; i++) {
    await sleep(500);
    try { app = (readFileSync(`${S.profile}/Default/Preferences`, "utf8").match(/isolated-app:\/\/[a-z0-9]+/) || [""])[0]; } catch {}
  }
  if (!check("the page is installed as an Isolated Web App", !!app, app)) return end(1);
  const lna = await grant(app, ["loopbackNetwork", "localNetworkAccess", "localNetwork"]);
  for (const name of ["loopback-network", "local-network-access", "local-network"])
    await send("Browser.setPermission", { origin: app, permission: { name }, setting: "granted" }).then(() => lna.push("set:" + name), e => note(`setPermission ${name}: ${e.message}`));
  if (!await load(`${app}/?fs=0`)) return end(1);
  note("the app's permissions: " + await ev(`Promise.all(["loopback-network", "local-network-access", "local-network"].map(n =>
    navigator.permissions.query({ name: n }).then(r => n + "=" + r.state, e => n + ": " + e.message))).then(a => a.join(", "))`));
  check("Local Network Access allowed for the app (a user answers Chrome's prompt once)", lna.length > 0, lna.join(", "));
  check("the app has Direct Sockets (TCPSocket)", await ev("location.protocol === 'isolated-app:' && typeof TCPSocket === 'function'"));
  await S.record();
  await caption("FreeRDP Web installed as an app: it may open a TCP connection itself");
  await sleep(2500);
  // Direct first: it switches Server to the host's direct address (app.js showTarget), then Server is typed
  await clickOn("#advancedPanel > summary");
  await sleep(600);
  await caption("Advanced: Direct TCP to the RDP server, no gateway");
  if (!await ev("document.getElementById('direct').checked")) await clickOn("#direct");
  await sleep(2000);
  await clickOn("#advancedPanel > summary");
  await typeForm();
  if (!await connect()) return end(1);
  await caption("Connected: the app's own TCP connection to port 3388");
  await sleep(3000);
  const ok = await proveTransport(/^direct TCP \(IWA\)/, /WebSocket|WebTransport/, "direct TCP (IWA)");
  await disconnect();
  return end(ok && !failed ? 0 : 1);
}

// ---- Codecs and stats ------------------------------------------------------------------------
// a session over WebTransport (the page's way to our server), with extra options when a codec is asked for
const wtUrl = extra => `${PAGE}?fs=0${extra ? "&extra=" + encodeURIComponent(extra) : ""}#wt=127.0.0.1:3388&hashes=${hashes().join(",")}&user=${USER}`;
// the moving content, the same in every part (the bed's: text and video); none when the bed has no command
// (bed.sh scene: Big Buck Bunny looping in mpv beside a text in Text Editor, GNOME's overview hidden)
async function moving() {
  const r = await server("@scene");
  check("the moving content plays (bed.sh scene)", r.code === 0, r.out.trim().split("\n").pop());
}
const rate = async () => { const v = (await info())["Video codecs"] || ""; const m = /(\d+)\/s (\d+) kbit\/s/.exec(v); return m ? { fps: +m[1], kbit: +m[2], v } : { fps: 0, kbit: 0, v }; };

async function stats() {
  if (!await load(wtUrl(""))) return end(1);
  await S.record();
  await caption("FreeRDP Web on a FreeRDP shadow server (GNOME, Wayland): the stats panel");
  if (!await connect()) return end(1);
  await moving();
  await caption("A moving picture on the remote desktop: video beside a text");
  await sleep(6000);
  await openInfo();
  const rows = ["Transport", "Live", "Video codecs", "AV1 decoder", "Round trip", "Network in (RDP)"];
  await ring(rows);
  await caption("Info: the codec and its colour form, frames per second, bit rate, the transport, the round trip");
  await sleep(6000);
  const i = await info(), r = await rate();
  check("the stats panel names the transport", /^WebTransport \(127\.0\.0\.1:3388, UDP\)/.test(i.Transport || ""), i.Transport);
  check("the stats panel names the codec, its colour form and the decoder (Live)", /^(AV1|AV2|HEVC|H\.264) 4:[24]:[04] \d+-bit: .+ » .+/.test(i.Live || ""), i.Live);
  check("the stats panel counts frames and bit rate", r.fps > 0 && r.kbit > 0, r.v);
  check("the stats panel has the round trip", /\d+ ms/.test(i["Round trip (measured by the server)"] || Object.entries(i).find(([k]) => /^Round trip/.test(k))?.[1] || ""),
    Object.entries(i).find(([k]) => /^Round trip/.test(k))?.[1]);
  await shot(join(out, "stats-panel.png"));
  writeFileSync(join(out, "stats-info.txt"), JSON.stringify(i, null, 1) + "\n");
  await sleep(4000);
  await closeInfo();
  await sleep(2500);
  await disconnect();
  return end(!failed ? 0 : 1);
}

const PARTS = {
  "av1-420": { extra: "/gfx:AV1:i420", live: /^AV1 4:2:0 8-bit: /, title: "AV1 4:2:0" },
  "av1-444": { extra: "/gfx:AV1:i444", live: /^AV1 4:4:4 8-bit: /, title: "AV1 4:4:4" },
  "av2-420": { extra: "/gfx:AV2:i420", live: /^AV2 4:2:0 8-bit: /, title: "AV2 4:2:0" },
  "av2-444": { extra: "/gfx:AV2:i444", live: /^AV2 4:4:4 8-bit: /, title: "AV2 4:4:4" },
};
async function codecs() {
  const parts = (process.env.DEMO_PARTS || Object.keys(PARTS).join(",")).split(",");
  let recording = false;
  for (const p of parts) {
    const P = PARTS[p];
    if (!P) { check(`the part ${p}`, false, "unknown"); continue; }
    if (!await load(wtUrl(P.extra))) return end(1);
    if (!recording) { await S.record(); recording = true; }
    await caption(`${P.title}: Extra options ${P.extra}`);
    await sleep(2500);
    if (!await connect()) return end(1);
    await moving();
    await caption(`${P.title}: the moving picture (Big Buck Bunny beside a text), as it arrives`);
    await sleep(7000);
    await shot(join(out, `codecs-${p}-picture.png`));
    await openInfo();
    await ring(["Live", "Video codecs", "AV1 decoder"]);
    const dec = /^AV2/.test(P.title) ? /» libavm \(software, in this page\)/ : AV1_DECODER === "dav1d" ? /» dav1d \(software, in this page\)/ : /» WebCodecs/;
    let live = "";
    for (let t = 0; t < 20 && !(P.live.test(live) && dec.test(live)); t++) { live = (await info()).Live || ""; await sleep(500); }
    check(`${P.title}: the stats panel's Live row names it, decoded by ${dec.source.replace(/\\/g, "")}`, P.live.test(live) && dec.test(live), live);
    const [enc, decd] = live.replace(/^[^:]+: /, "").split(" » ");
    await caption(`${P.title}, 8-bit — the server encodes with ${enc}, this page decodes with ${(decd || "").replace(/, in this page\)/, ")")}`);
    await sleep(6000);
    const r = await rate();
    check(`${P.title}: frames arrive`, r.fps > 0, r.v);
    await shot(join(out, `codecs-${p}.png`));
    writeFileSync(join(out, `codecs-${p}-info.txt`), JSON.stringify(await info(), null, 1) + "\n");
    await sleep(2000);
    await closeInfo();
    await caption(`${P.title}`);
    await sleep(3000);
    await disconnect();
  }
  // HEVC: a browser decodes it only through WebCodecs with a hardware decoder; the page has none of its own.
  // Not recorded on a machine without one (the plan): the reason, from this browser's own answer
  const hevc = await ev(`self.VideoDecoder ? VideoDecoder.isConfigSupported({ codec: "hvc1.1.6.L123.B0" }).then(r => r.supported, () => false) : false`);
  note(`HEVC: this browser ${hevc ? "decodes" : "does not decode"} HEVC through WebCodecs here; the page has no HEVC decoder of its own${hevc ? "" : ": the HEVC parts are not recorded"}`);
  return end(!failed ? 0 : 1);
}

const ENTRIES = { "stats": stats, "codecs": codecs, "connect-wt": connectWT, "connect-ws": connectWS, "connect-iwa": connectIWA };
if (!ENTRIES[entry]) { check(`the entry ${entry} is written`, false, "not yet"); await end(1); }
await ENTRIES[entry]();
