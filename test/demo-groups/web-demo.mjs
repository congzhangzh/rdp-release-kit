// The demo groups' web entries, one per run (web-demo.sh says how it is run and what each entry is):
//
//   node web-demo.mjs <entry> <out dir> <video.mp4>
//
// Every entry is a real visit of FreeRDP Web to the one FreeRDP shadow server (GNOME on Wayland, 127.0.0.1:3388),
// and proves itself from the client's own reading (the page's Info panel) or from the server (the remote
// clipboard, the file on its disk), never by a caption alone. A check that fails ends the entry with a FAIL:
// nothing is published under a label the picture does not prove (no silent fallback).
import { appendFileSync, readFileSync, writeFileSync, existsSync, rmSync, mkdirSync } from "node:fs";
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
  "sesman-soul": "",
  "soul": "",   // Soul's dock is where the label would be
};
if (LABELS[entry] === undefined) { console.error("unknown entry " + entry); process.exit(2); }
const IWA = entry === "connect-iwa";
const flags = ["--disable-dev-shm-usage", "--no-sandbox"];   // in a container, as its only user
if (IWA) flags.push("--enable-features=IsolatedWebApps,IsolatedWebAppDevMode", "--install-isolated-web-app-from-url=http://127.0.0.1:8080/");
// the camera: Chromium's own test camera (a moving pattern with a clock), so no camera of this machine is ever
// opened; the browser's question answered yes (a visitor answers it once)
if (entry === "camera") flags.push("--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream");
// USB: Chromium headed on its own Xvfb (web-demo.sh starts it for this entry): the existing WebUSB rig
// (test/usb-web) does not count on headless Chrome's USB
if (entry === "usb") process.env.DEMO_HEADED = "1";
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
  // grantPermissions replaces the origin's whole set: find the names this Chrome knows, then grant them together
  const known = [];
  for (const n of names) await send("Browser.grantPermissions", { origin, permissions: [n] }).then(() => known.push(n), e => note(`no permission ${n} in this Chrome: ${e.message}`));
  if (known.length) await send("Browser.grantPermissions", { origin, permissions: known });
  return known;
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
  // cross-origin isolation comes from the page's service worker (coi-serviceworker: a static server sends no
  // COOP/COEP): on a fresh profile it registers, then reloads the page once. When that reload comes before the
  // worker controls the page, the page stays not isolated and never asks again (kit run 49008073143, web-camera:
  // "SharedArrayBuffer transfer requires self.crossOriginIsolated", twice); the worker is installed by then, so the
  // next visit is isolated. Before the recording starts: up to two more visits, each noted. A visit is a reload:
  // navigating to the same address with a #fragment (wtUrl) stays in the document and loads nothing, so these
  // visits never took place there (kit run 50346767460, web-stats: 3 visits, the page loaded twice)
  for (let visit = 2; visit <= 3; visit++) {
    if (await waitFor("self.crossOriginIsolated === true", 20000, 300)) break;
    note(`the page is not cross-origin isolated after 20 s (its service worker's first reload came too early): visit ${visit}`);
    await send("Page.reload");
    await sleep(1500);
  }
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
async function connect(offer = 6000, words = "The password, then Connect") {
  await caption(words);
  await clickOn("#pass"); await typeInPage(PASSWORD, 45);
  await sleep(400);
  await clickOn("#go");
  const ok = await waitFor("document.body.classList.contains('session') && !!document.getElementById('canvas')?.width", 60000, 300);
  await S.overlay();
  // the page offers to keep the typed password in its passkey vault (app.js offerSave): "Not now"
  if (ok && await waitFor("!document.getElementById('saveBar').hidden", offer, 200)) {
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
// the toolbar hides itself in a session: rest the pointer at the top edge first (app.js showToolbar)
async function toolbar(sel) {
  await S.moveTo(960, 2, 500); await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: 960, y: 2 });
  await waitFor("!document.body.classList.contains('tbhide')", 4000, 100);
  // it slides in: a click aimed while it moves misses the button on a slow runner (kit run 52797918714,
  // web-soul: the bar on the screen, the panel never open), so it waits until the button stands still
  let was = ""; const place = `(() => { const r = document.querySelector(${JSON.stringify(sel)}).getBoundingClientRect(); return r.top >= 0 && r.width ? [r.left, r.top].join() : ""; })()`;
  for (let i = 0; i < 30; i++) { const now = await ev(place); if (now && now === was) break; was = now; await sleep(120); }
  await clickOn(sel);
}
async function openInfo() {
  if (await ev("!document.getElementById('info').hidden")) return true;
  await toolbar("#tbInfo");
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
async function disconnect(last = false) {
  // the film ends on the desktop, not on the empty form behind it
  if (last) await send("Page.stopScreencast");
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
  await disconnect(true);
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
  await caption("Advanced: Transport TCP only, through the gateway 127.0.0.1:3390");
  // the page's modes (web 20261213): auto, quic, tcp+udp, tcp; a value with no option leaves the select empty
  const mode = await ev("(() => { const s = document.getElementById('transport'); s.value = 'tcp'; s.dispatchEvent(new Event('change', { bubbles: true })); return s.value; })()");
  if (!check("Advanced: Transport TCP only", mode === "tcp", JSON.stringify(mode))) return end(1);
  await clickOn("#gateway"); await ev("document.getElementById('gateway').select(), true");
  await typeInPage("127.0.0.1:3390", 60);
  await ev("document.getElementById('gateway').dispatchEvent(new Event('change', { bubbles: true })), true");
  await sleep(2000);
  await clickOn("#advancedPanel > summary");
  if (!await connect()) return end(1);
  await caption("Connected: WebSocket to the gateway, TCP from there to port 3388");
  await sleep(3000);
  // the row names the way, then the mode in its own brackets: chosen by the user, "(forced)"
  const ok = await proveTransport(/^WebSocket gateway \(forced\)$/, /WebTransport/, "WebSocket gateway (forced)");
  const ws = await server("true");   // (the rpc works; the gateway's own log is the client's)
  if (existsSync(join(out, "websockify.log"))) {
    const log = readFileSync(join(out, "websockify.log"), "utf8");
    check("websockify carried the session to 127.0.0.1:3388", /connecting to: 127\.0\.0\.1:3388/.test(log), (log.match(/connecting to: \S+/) || [""])[0]);
  }
  void ws;
  await disconnect(true);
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
  await caption("Connected: the app's own connection to port 3388, TCP and RDP-UDP");
  await sleep(3000);
  // the app's own sockets (Direct Sockets): TCP, and RDP-UDP beside it (FreeRDP 20261212.6's web client; kit run
  // 48990784648 showed it, the check then asked for "direct TCP (IWA)"). A prefix: the page adds the mode, " (auto)"
  // (web 20261213). Not "direct TCP (IWA)": that is the app's fallback when RDP-UDP did not come up, a failure here
  const ok = await proveTransport(/^TCP \+ RDP-UDP \(installed app, Direct Sockets\)/, /WebSocket|WebTransport/, "TCP + RDP-UDP (installed app, Direct Sockets)");
  await disconnect(true);
  return end(ok && !failed ? 0 : 1);
}

// ---- Codecs and stats ------------------------------------------------------------------------
// a session over WebTransport (the page's way to our server), with extra options when a codec is asked for
const wtUrl = extra => `${PAGE}?fs=0${extra ? "&extra=" + encodeURIComponent(extra) : ""}#wt=127.0.0.1:3388&hashes=${hashes().join(",")}&user=${USER}`;
// the moving content, the same in every part (the bed's: text and video); none when the bed has no command
// (bed.sh scene: Big Buck Bunny looping in mpv beside a text in Text Editor, GNOME's overview hidden)
async function moving() {
  // a clean Text Editor (no drafts from an earlier visit on this server), then the scene
  await server("pkill -x gnome-text-editor; rm -rf ~/.local/share/org.gnome.TextEditor ~/.local/state/org.gnome.TextEditor; true");
  const r = await server("@scene");
  check("the moving content plays (bed.sh scene)", r.code === 0, r.out.trim().split("\n").pop());
  await sleep(800);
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
  await disconnect(true);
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
    // the same host for every part: it is saved after the first, and a saved host keeps its own options
    // whatever a link says, so they are typed into the form, as a user changes them
    if (!await load(wtUrl(""))) return end(1);
    if (!recording) { await S.record(); recording = true; }
    await caption(`${P.title}: Extra options ${P.extra}`);
    await ev("document.getElementById('advancedPanel').open = true, true");
    await sleep(600);
    await clickOn("#extra"); await ev("document.getElementById('extra').select(), true");
    await typeInPage(P.extra, 45);
    await ev("document.getElementById('extra').dispatchEvent(new Event('change', { bubbles: true })), true");
    const typed = await ev("document.getElementById('extra').value");
    if (!check(`${P.title}: the form's Extra options hold ${P.extra}`, typed === P.extra, JSON.stringify(typed))) return end(1);
    await sleep(1500);
    await ev("document.getElementById('advancedPanel').open = false, true");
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

// ---- Clipboard ---------------------------------------------------------------------------------
// the scene's right column (bed.sh scene: the video at 30,60 880x495, Text Editor at 930,60 640x495), where the
// entries put the window they work in
const RIGHT = [930, 60, 640, 495];
// GNOME Shell's Eval (the bed runs it --unsafe-mode): the windows on the remote desktop, and a layout
async function shell(js) {
  const r = await server(`gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell --method org.gnome.Shell.Eval '${js}'`);
  const m = /^\(true, '(.*)'\)\s*$/s.exec(r.out.trim());
  return m ? m[1].replace(/\\'/g, "'").replace(/\\\\/g, "\\") : null;
}
// (Eval answers with its value as JSON)
const windows = async () => JSON.parse(await shell(`global.get_window_actors().map(a => { const w = a.meta_window, r = w.get_frame_rect();
  return { cls: w.get_wm_class(), title: w.get_title(), x: r.x, y: r.y, w: r.width, h: r.height }; })`) || "[]");
const place = (cls, x, y, w, h) => shell(`global.get_window_actors().map(a => a.meta_window).filter(w => w.get_wm_class() == "${cls}")
  .map(w => { w.unmaximize?.(3); w.move_resize_frame(false, ${x}, ${y}, ${w}, ${h}); w.activate(global.get_current_time()); return 1; }).length`);
const closeWindows = re => shell(`global.get_window_actors().map(a => a.meta_window).filter(w => ${re}.test(w.get_title() || "") || ${re}.test(w.get_wm_class() || ""))
  .map(w => { w.delete(global.get_current_time()); return 1; }).length`);
const focused = async () => JSON.parse(await shell(`global.display.focus_window ? global.display.focus_window.get_wm_class() : ""`) || '""');
const waitWindow = async (re, ms = 20000) => {
  for (let t = 0; t < ms; t += 500) { const w = (await windows()).find(w => re.test(w.cls || "") || re.test(w.title || "")); if (w) return w; await sleep(500); }
  return null;
};
// a point of the remote desktop (1600 x 900 here) on the page's canvas
async function toPage(x, y) {
  const c = await ev(`(() => { const r = document.getElementById("canvas").getBoundingClientRect(); return { l: r.left, t: r.top, w: r.width, h: r.height }; })()`);
  const sw = +(process.env.DEMO_SERVER_W || 1600), sh = +(process.env.DEMO_SERVER_H || 900), k = Math.min(c.w / sw, c.h / sh);
  const ox = c.l + (c.w - sw * k) / 2, oy = c.t + (c.h - sh * k) / 2;
  return { x: Math.round(ox + x * k), y: Math.round(oy + y * k) };
}
const clickRemote = async (x, y, opts) => { const p = await toPage(x, y); await S.click(p.x, p.y, opts); };
// "This computer" panel, top left: what the visitor's own clipboard holds (text or a picture)
const LOCAL_PANEL = `(() => { let p = document.getElementById("demoLocal"); if (!p) { p = document.createElement("div"); p.id = "demoLocal";
  p.style.cssText = "position:fixed;left:18px;top:92px;z-index:2147483646;pointer-events:none;width:360px;padding:10px 14px;border-radius:8px;" +
    "background:rgba(250,250,250,.96);color:#111;font:500 16px/1.4 system-ui,sans-serif;box-shadow:0 4px 18px rgba(0,0,0,.45)";
  document.documentElement.append(p); }
  window.__local = (title, text, src) => { p.replaceChildren(Object.assign(document.createElement("b"), { textContent: title }));
    if (text) p.append(Object.assign(document.createElement("div"), { textContent: text, style: "margin-top:6px;white-space:pre-wrap;font:500 15px/1.35 monospace" }));
    if (src) p.append(Object.assign(document.createElement("img"), { src, style: "display:block;margin-top:8px;max-width:330px;max-height:200px;border:1px solid #999" }));
    p.style.display = title ? "" : "none"; return true; }; return true; })()`;
const local = async (title, text = "", src = "") => { await ev(LOCAL_PANEL); return ev(`window.__local(${JSON.stringify(title)}, ${JSON.stringify(text)}, ${JSON.stringify(src)})`); };
// a PNG's size from its header, on the server (no "file" there): "<w> x <h>", or ""
const pngSize = async src => {
  const b = (await server(`${src} 2> /dev/null | head -c 24 | od -An -tu1 -j16 -N8`)).out.trim().split(/\s+/).map(Number);
  return b.length === 8 && b.every(x => x >= 0) ? `${((b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3]) >>> 0} x ${((b[4] << 24) | (b[5] << 16) | (b[6] << 8) | b[7]) >>> 0}` : "";
};
const until = async (fn, ms = 20000) => { for (let t = 0; t < ms; t += 500) { const v = await fn(); if (v) return v; await sleep(500); } return null; };

async function clipText() {
  const origin = "http://127.0.0.1:8199";
  // the browser asks the visitor once to let the page read the clipboard: allowed (as test-clip.mjs does)
  const got = await grant(origin, ["clipboardReadWrite", "clipboardSanitizedWrite"]);
  await send("Emulation.setFocusEmulationEnabled", { enabled: true });
  if (!await load(wtUrl(""))) return end(1);
  check("clipboard permission for the page (a visitor answers the browser's question once)",
    (await ev(`navigator.permissions.query({ name: "clipboard-read" }).then(r => r.state)`)) === "granted", got.join(", "));
  await S.record();
  await caption("The clipboard, both ways: FreeRDP Web and a FreeRDP shadow server (GNOME, Wayland)");
  if (!await connect()) return end(1);
  await moving();
  const ed = await waitWindow(/TextEditor|text-editor/i);
  if (!check("Text Editor is on the remote desktop", !!ed, ed && `${ed.w}x${ed.h} at ${ed.x},${ed.y}`)) return end(1);
  await sleep(1500);

  // 1. text: this computer -> the remote desktop
  const t1 = "Copied on this computer at " + new Date().toISOString().slice(11, 19);
  await caption("Copied on this computer: a line of text");
  await ev(`navigator.clipboard.writeText(${JSON.stringify(t1)}).then(() => true)`);
  await local("This computer's clipboard", t1);
  const there = await until(async () => (await server("wl-paste -n -t text/plain 2> /dev/null")).out.trim() === t1, 15000);
  check("text, this computer -> the remote desktop: GNOME's clipboard holds it (wl-paste)", !!there, t1);
  await clickRemote(ed.x + ed.w / 2, ed.y + ed.h - 60);
  await S.chord("Control", "End"); await S.typeRemote("\n"); await S.chord("Control", "v");
  await caption("Pasted in Text Editor on the remote desktop: Ctrl+V");
  await sleep(3000);
  await shot(join(out, "clip-text-to-remote.png"));

  // 2. text: the remote desktop -> this computer
  const t2 = "copied in gnome " + new Date().toISOString().slice(11, 19).replace(/:/g, "-");
  await caption("Now the other way: a line typed and copied in GNOME");
  await S.typeRemote("\n" + t2, 70);
  await S.chord("Shift", "Home"); await sleep(300); await S.chord("Control", "c");
  const back = await until(async () => (await ev(`navigator.clipboard.readText().catch(() => "")`)) === t2, 15000);
  check("text, the remote desktop -> this computer: the browser's clipboard holds it", !!back, t2);
  await local("This computer's clipboard", back ? t2 : "(nothing arrived)");
  await caption("Arrived on this computer: paste it anywhere here");
  await sleep(3500);
  await shot(join(out, "clip-text-to-local.png"));

  // 3. a picture: this computer -> the remote desktop, pasted in Files as a new file and opened
  await caption("A picture copied on this computer");
  const png = await ev(`(async () => { const c = new OffscreenCanvas(480, 270), g = c.getContext("2d");
    const grad = g.createLinearGradient(0, 0, 480, 270); grad.addColorStop(0, "#2f6fde"); grad.addColorStop(1, "#ffb703");
    g.fillStyle = grad; g.fillRect(0, 0, 480, 270); g.fillStyle = "#fff"; g.font = "bold 44px sans-serif"; g.fillText("FreeRDP Web", 40, 120);
    g.font = "28px sans-serif"; g.fillText("a picture from this computer", 40, 170);
    const blob = await c.convertToBlob({ type: "image/png" });
    await navigator.clipboard.write([new ClipboardItem({ "image/png": blob })]);
    const b = new Uint8Array(await blob.arrayBuffer()); let s = ""; for (const x of b) s += String.fromCharCode(x); return "data:image/png;base64," + btoa(s); })()`);
  await local("This computer's clipboard", "a picture, 480 × 270", png);
  const types = await until(async () => { const t = (await server("wl-paste -l 2> /dev/null")).out; return /image\/png/.test(t) && t; }, 15000);
  check("picture, this computer -> the remote desktop: GNOME's clipboard offers image/png (wl-paste -l)", !!types, (types || "").trim().replace(/\n/g, " "));
  await server("mkdir -p ~/Pictures/pasted && rm -f ~/Pictures/pasted/* && (systemd-run --user --unit=demo-files-$RANDOM nautilus --new-window ~/Pictures/pasted > /dev/null 2>&1)");
  if (await waitWindow(/Nautilus/i)) await place("org.gnome.Nautilus", ...RIGHT);
  await sleep(1500);
  const files = await waitWindow(/Nautilus/i);
  if (files) await clickRemote(files.x + files.w / 2 + 120, files.y + files.h - 90);
  await S.chord("Control", "v");
  await caption("Pasted in Files on the remote desktop: a new picture file");
  const pasted = await until(async () => { const r = (await server("ls ~/Pictures/pasted 2> /dev/null")).out.trim(); return r && r; }, 12000);
  const fsize = pasted ? await pngSize(`cat ~/Pictures/pasted/*.png`) : "";
  check("picture: pasted in Files as a new PNG file, 480 x 270", fsize === "480 x 270", `${pasted || "nothing"}: ${fsize}`);
  if (pasted) await server(`(systemd-run --user --unit=demo-view-$RANDOM loupe ~/Pictures/pasted/*.png > /dev/null 2>&1)`);
  const view = pasted ? await waitWindow(/Loupe|Image Viewer/i, 15000) : null;
  if (view) await place("org.gnome.Loupe", ...RIGHT);
  await caption("Opened on the remote desktop");
  await sleep(3500);
  await shot(join(out, "clip-picture-to-remote.png"));

  // 4. a picture: the remote desktop -> this computer: GNOME's screenshot of a window (Alt+Print) puts it on
  // GNOME's clipboard as image data (Image Viewer's Ctrl+C copies a file instead: the files entry)
  await server("pkill -x loupe");
  const vid = await waitWindow(/^mpv$/);
  await caption("Now the other way: on the remote desktop, a screenshot of the video window (Alt+Print) goes to GNOME's clipboard");
  if (vid) await clickRemote(vid.x + vid.w / 2, vid.y + vid.h / 2);
  await sleep(800);
  await S.chord("Alt", "PrintScreen");
  const remoteSize = await until(async () => { const t = (await server("wl-paste -l 2> /dev/null")).out; if (!/image\/png/.test(t)) return null;
    const z = await pngSize("wl-paste -t image/png"); return z && z !== "480 x 270" ? z : null; }, 10000);
  check("picture copied on the remote desktop: GNOME's clipboard holds it", !!remoteSize, remoteSize || (await server("wl-paste -l")).out.trim().replace(/\n/g, " "));
  const [rw, rh] = (remoteSize || "0 x 0").split(" x ").map(Number);
  const img = await until(async () => ev(`navigator.clipboard.read().then(async items => { for (const i of items) if (i.types.includes("image/png")) {
    const b = await i.getType("image/png"), bm = await createImageBitmap(b), u = new Uint8Array(await b.arrayBuffer()); let s = ""; for (const x of u) s += String.fromCharCode(x);
    return bm.width === ${rw} && bm.height === ${rh} ? { w: bm.width, h: bm.height, src: "data:image/png;base64," + btoa(s) } : null; } return null; }).catch(() => null)`), 15000);
  check(`picture, the remote desktop -> this computer: the browser's clipboard holds the remote picture (${remoteSize})`, !!img && rw > 0, img ? `${img.w} x ${img.h}` : "none");
  if (img) await local("This computer's clipboard", `a picture, ${img.w} × ${img.h}`, img.src);
  await caption("Arrived on this computer");
  await sleep(4000);
  await shot(join(out, "clip-picture-to-local.png"));
  await local("");
  await disconnect(true);
  return end(!failed ? 0 : 1);
}

// Files both ways. A browser takes a file to the session from the toolbar's Files (or a drop on the page), not
// from this computer's own clipboard; a file from the session comes with the page's Save bar: into a folder the
// visitor picks where the browser can (File System Access), else as a download (this headless Chromium has no
// pickers, as Firefox and Safari: a download)
// Files starts again with a folder: a new one started while the old one still leaves the session bus asks
// the old one to open the window and dies with it ("Failed to register ... recipient disconnected")
const openFiles = folder => `pkill -x nautilus; for i in $(seq 50); do pgrep -x nautilus > /dev/null || break; sleep 0.2; done; (systemd-run --user --unit=demo-files-$RANDOM nautilus --new-window ${folder} > /dev/null 2>&1)`;
async function clipFiles() {
  const origin = "http://127.0.0.1:8199";
  await grant(origin, ["clipboardReadWrite", "clipboardSanitizedWrite"]);
  await send("Emulation.setFocusEmulationEnabled", { enabled: true });
  const downloads = join(out, "downloads"); mkdirSync(downloads, { recursive: true });
  await send("Browser.setDownloadBehavior", { behavior: "allow", downloadPath: downloads, eventsEnabled: true });
  await send("Page.setInterceptFileChooserDialog", { enabled: true });
  // Save into a folder needs the browser's own picker (File System Access), which DevTools can open but not
  // answer: the page here saves as it does in Firefox and Safari, which have no picker: a download
  await send("Page.addScriptToEvaluateOnNewDocument", { source: "delete self.showSaveFilePicker; delete self.showDirectoryPicker; delete self.showOpenFilePicker;" });
  if (!await load(wtUrl(""))) return end(1);
  note("this page's folder pickers (File System Access): " + await ev("typeof showDirectoryPicker === 'function' ? 'yes' : 'none, as in Firefox and Safari: the Save bar downloads'"));
  await S.record();
  await caption("Files, both ways: FreeRDP Web and a FreeRDP shadow server (GNOME, Wayland)");
  if (!await connect()) return end(1);
  await moving();
  await sleep(1000);

  // 1. a file from this computer to the remote desktop
  const up = join(out, "upload"); mkdirSync(up, { recursive: true });
  const name = "notes-from-this-computer.txt";
  const text = `Notes from this computer\nsent at ${new Date().toISOString().slice(0, 19)}Z\nthrough FreeRDP Web's Files button.\n`;
  writeFileSync(join(up, name), text);
  await local("This computer: " + name, text);
  await caption("Files on the toolbar: a browser sends a file you pick (or drop on the page), not this computer's clipboard");
  S.events.length = 0;
  await toolbar("#tbFiles");
  const chooser = await until(async () => S.events.find(e => e.method === "Page.fileChooserOpened"), 8000);
  if (!check("the toolbar's Files opens the file chooser", !!chooser, chooser ? chooser.params.mode : "no chooser")) return end(1);
  await send("DOM.setFileInputFiles", { files: [join(up, name)], backendNodeId: chooser.params.backendNodeId });
  const listed = await until(async () => { const t = (await server("wl-paste -l 2> /dev/null")).out; return /uri-list|gnome-copied-files|portal\.files/.test(t) && t; }, 15000);
  check("the file is on GNOME's clipboard (wl-paste -l)", !!listed, (listed || "").trim().replace(/\n/g, " "));
  await server("rm -rf ~/Documents/arrived; mkdir -p ~/Documents/arrived; " + openFiles("~/Documents/arrived"));
  if (await waitWindow(/Nautilus/i)) await place("org.gnome.Nautilus", ...RIGHT);
  await sleep(1500);
  let fw = await waitWindow(/Nautilus/i);
  if (fw) await clickRemote(fw.x + fw.w / 2 + 120, fw.y + fw.h - 90);
  await caption("Pasted in Files on the remote desktop: Ctrl+V");
  await S.chord("Control", "v");
  const arrived = await until(async () => { const r = await server(`cat ~/Documents/arrived/${name} 2> /dev/null`); return r.code === 0 && r.out === text; }, 20000);
  check("the file arrived on the remote desktop, the same bytes (cat)", !!arrived, `~/Documents/arrived/${name}`);
  if (arrived) {
    await server(`(systemd-run --user --unit=demo-open-$RANDOM gnome-text-editor --new-window ~/Documents/arrived/${name} > /dev/null 2>&1)`);
    await sleep(2500);
    await shell(`global.get_window_actors().map(a => a.meta_window).filter(w => w.get_title().startsWith("${name}"))
      .map(w => { w.move_resize_frame(false, 930, 330, 640, 300); w.activate(global.get_current_time()); return 1; }).length`);
  }
  await caption("Opened on arrival, in Text Editor on the remote desktop");
  await sleep(4000);
  await shot(join(out, "clip-files-to-remote.png"));

  // 2. a file from the remote desktop to this computer
  const rname = "report-from-gnome.txt";
  const rtext = `A report written on the remote desktop\n${new Date().toISOString().slice(0, 19)}Z, GNOME on Wayland\n`;
  await server(`rm -rf ~/Documents/from-gnome; mkdir -p ~/Documents/from-gnome; echo ${Buffer.from(rtext).toString("base64")} | base64 -d > ~/Documents/from-gnome/${rname}; ${openFiles("~/Documents/from-gnome")}`);
  await closeWindows(`/^${name.replace(/[.]/g, "\\.")}/`);
  check("the remote file is there", (await server(`cat ~/Documents/from-gnome/${rname}`)).out === rtext);
  if (await waitWindow(/Nautilus/i)) await place("org.gnome.Nautilus", ...RIGHT);
  await sleep(1500);
  fw = await waitWindow(/Nautilus/i);
  await local("");
  await caption("Now the other way: a file copied in Files on the remote desktop (Ctrl+C)");
  if (fw) await clickRemote(fw.x + fw.w / 2 + 120, fw.y + fw.h - 90);
  await sleep(500);
  check("Files has the focus on the remote desktop", (await focused()) === "org.gnome.Nautilus", await focused());
  await S.chord("Control", "a"); await sleep(400); await S.chord("Control", "c");
  const bar = await waitFor("!document.getElementById('filesBar').hidden && document.getElementById('filesText').innerText", 15000, 300);
  check("the page's Save bar offers the copied file", !!bar && bar.includes(`1 file, ${Buffer.byteLength(rtext)} B`), bar || "no bar");
  await caption("The page's Save bar: Save");
  await sleep(2000);
  S.events.length = 0;
  await clickOn("#filesSave");
  await sleep(3000);
  note("after Save: " + JSON.stringify(S.events.map(e => [e.method, e.params?.mode || e.params?.state || e.params?.suggestedFilename])) +
    " | bar: " + await ev("document.getElementById('filesText')?.innerText"));
  const got = await until(async () => existsSync(join(downloads, rname)) && readFileSync(join(downloads, rname), "utf8") === rtext, 20000);
  check("saved on this computer as a download, the same bytes", !!got, join("downloads", rname));
  if (got) await local("This computer, Downloads: " + rname, rtext);
  await caption("Saved on this computer as a download, and opened (Chrome and Edge can also save into a folder you pick)");
  await sleep(4500);
  await shot(join(out, "clip-files-to-local.png"));
  await local("");
  await disconnect(true);
  return end(!failed ? 0 : 1);
}

// ---- Devices (CI only: DEMO_DEVICES=on; the server's camera and USB are the runner kernel's devices) -------
const devicesOn = () => check("the server has its devices (DEMO_DEVICES=on, a CI runner: never a developer's machine)",
  process.env.DEMO_DEVICES === "on", process.env.DEMO_DEVICES || "off");

async function camera() {
  if (!devicesOn()) return end(1);
  await grant(new URL(PAGE).origin, ["videoCapture"]);
  if (!await load(wtUrl(""))) return end(1);
  await S.record();
  await caption("Session settings: Camera sends this browser's camera to the remote desktop");
  await clickOn("#sessionPanel > summary");
  await sleep(800);
  const can = await waitFor("!document.getElementById('optCamera').disabled", 15000, 300);
  if (!check("the page offers the camera (a secure page, a client with the camera, H.264 encoding)", !!can,
    await ev("document.getElementById('optCamera').closest('label')?.title || ''"))) return end(1);
  if (!await ev("document.getElementById('optCamera').checked")) await clickOn("#optCamera");
  await sleep(1500);
  check("Camera is on", await ev("document.getElementById('optCamera').checked"));
  await clickOn("#sessionPanel > summary");
  if (!await connect()) return end(1);
  await caption("On the remote desktop: Camera (Snapshot) opens the camera the browser sends");
  // PipeWire has the FreeRDP Camera (the bed set it up as rdp-kit-server does): bed.sh camera checks it, into camera-server.log
  writeFileSync(join(out, "camera-server.log"), (await server("@camera")).out);
  // the desktop, not the overview (the shell starts in it): under the overview Snapshot stayed on its spinner and
  // never asked for the camera (kit run 48984407366), while desktop-camera, its overview hidden, streamed
  note("overview before Snapshot: visible " + await shell("Main.overview.hide(); Main.overview.visible"));
  await server("pkill -x snapshot; (systemd-run --user --unit=demo-cam-$RANDOM snapshot > /dev/null 2>&1)");
  const cam = await waitWindow(/snapshot|Camera/i, 20000);
  if (cam) await place(cam.cls, 360, 60, 880, 700);
  const sent = await until(async () => {
    const st = await ev("JSON.stringify(Module.freerdpCameraStats || {})"); return /"(encoded|chunks)":\s*[1-9]\d{1,}/.test(st) && st; }, 30000);
  check("the page encodes and sends the camera (its camera counters)", !!sent, (sent || await ev("JSON.stringify(Module.freerdpCameraStats || {})")).slice(0, 300));
  const log = (await server("@journal")).out.split("\n").filter(l => /camera/i.test(l));
  check("the server's camera streams (its log)", log.some(l => /start.?stream|streaming|frames/i.test(l)), log.slice(-3).join(" | ").slice(0, 400));
  await sleep(6000);
  await shot(join(out, "camera-snapshot.png"));
  await sleep(3000);
  await disconnect(true);
  return end(!failed ? 0 : 1);
}

// WebUSB: a vendor-class test device (usbip-device.py, 1d6b:0104, class 0xff: WebUSB keeps HID, mass storage,
// video and the other protected classes from pages, and Linux binds no driver to it) that the runner plugs in,
// lent by the page (the client's urbdrc over libusb's WebUSB backend) to the server, which plugs in its copy
async function usb() {
  if (!devicesOn()) return end(1);
  if (!await load(wtUrl(""))) return end(1);
  await S.record();
  await caption("A USB device this browser may use (an admin's policy here; a visitor picks it in the browser's list)");
  const granted = await until(async () => ev("navigator.usb ? navigator.usb.getDevices().then(d => d.map(x => x.vendorId.toString(16) + ':' + x.productId.toString(16) + ' ' + (x.productName || '')).join(', ')) : ''"), 15000);
  if (!check("the browser lets the page use the test device (WebUSB)", /1d6b:104/.test(granted || ""), granted || "none")) return end(1);
  await clickOn("#sessionPanel > summary");
  await sleep(800);
  // the page's hook for devices the browser already grants (app.js freerdpUsbShareGranted): as the chooser's pick
  const shared = await ev("window.freerdpUsbShareGranted ? window.freerdpUsbShareGranted().then(() => document.getElementById('usbList')?.innerText || 'shared') : 'no hook'");
  check("the page shares the device with the session", !/no hook/.test(shared || ""), shared);
  await sleep(1500);
  await clickOn("#sessionPanel > summary");
  if (!await connect()) return end(1);
  const before = +(await server("lsusb -d 1d6b:0104 2> /dev/null | wc -l")).out.trim() || 0;
  const seen = await until(async () => { const r = await server("lsusb -d 1d6b:0104 2> /dev/null"); return r.out.trim().split("\n").filter(Boolean).length >= 2 && r.out.trim(); }, 60000);
  check("the remote side has the device: a second 1d6b:0104, the server's copy (lsusb)", !!seen, seen || `${before} listed`);
  await server(`printf '%s\n' "$ lsusb -d 1d6b:0104" "$(lsusb -d 1d6b:0104)" > ~/usb.txt; (systemd-run --user --unit=demo-usb-$RANDOM gnome-text-editor --new-window ~/usb.txt > /dev/null 2>&1)`);
  await sleep(2500);
  await shell(`global.get_window_actors().map(a => a.meta_window).filter(w => w.get_title().startsWith("usb.txt")).map(w => { w.move_resize_frame(false, 360, 120, 880, 300); w.activate(global.get_current_time()); return 1; }).length`);
  await caption("On the remote desktop: the device the browser lent, listed by lsusb");
  await sleep(5000);
  await shot(join(out, "usb-remote.png"));
  await disconnect(true);
  return end(!failed ? 0 : 1);
}

// ---- Soul ----------------------------------------------------------------------------------------
// The bed's other desktop (bed.sh BED_DESKTOP=soul): opened from the server's ready link, used by hand. Everything the
// hand does goes through the page; Soul's own door only says where things are, and proves what the hand did
const soulAsk = async (what, ms) => {
  const r = await server("@ask " + JSON.stringify(what), ms);
  try { return JSON.parse(r.out.trim().split("\n").pop()); } catch { return null; }
};
// Soul's screen in the page, once it has the browser's size: where its windows and its dock are
async function soulScreen(least = 1280) {
  const until1 = async (f, ms = 15000) => { for (let t = 0; t < ms; t += 400) { const v = await f(); if (v) return v; await sleep(400); } return null; };
  // its screen follows the browser's size
  const c = await ev("(() => { const r = document.getElementById('canvas').getBoundingClientRect(); return { l: r.left, t: r.top, w: r.width, h: r.height }; })()");
  const fits = await until1(async () => { const b = (await soulAsk({ do: "monitors" }))?.[0]?.box; return b && Math.abs(b[2] / b[3] - c.w / c.h) < 0.02 && b[2] > least && b; });
  if (!check("Soul's screen follows the browser's size", !!fits, `${fits?.slice(2).join("x")} in a page of ${Math.round(c.w)}x${Math.round(c.h)}`)) return null;
  const [, , sw, sh] = fits, k = c.w / sw;
  const at = (x, y) => [Math.round(c.l + x * k), Math.round(c.t + y * k)];
  const windows = () => soulAsk({ do: "windows" }).then(w => w || []);
  // the dock, bottom middle: tiles of 64; the overview, Files and the editor stay, then the other programs that run
  const tile = (n, others = 0) => at(sw / 2 - (192 + (others ? 20 + 64 * others : 0)) / 2 + 32 + 64 * n, sh - 34);
  return { sw, sh, at, windows, tile, until1 };
}
async function soul() {
  const h = hashes();
  if (!check("the server's WebTransport certificate hashes", h.length > 0, `${h.length} hashes`)) return end(1);
  // fill: the remote desktop takes the whole window, and the page's toolbar hides itself
  if (!await load(wtUrl("").replace("?fs=0", "?fill=1"))) return end(1);
  await S.record();
  await caption("The link your server printed, opened in a browser. Nothing to install");
  await sleep(2000);
  if (!await connect(1500)) return end(1);
  // the captions at the top: the dock is at the bottom
  await ev("(() => { const c = document.getElementById('demoCaption').style; c.bottom = 'auto'; c.top = '64px'; return true; })()");
  await caption("Your Linux desktop, in the browser. This one is Soul");
  const d = await soulScreen(); if (!d) return end(1);
  const { sw, at, windows, tile, until1 } = d;
  const drag = async (w, x, y) => {
    const [x0, y0] = at(w.box[0] + 120, w.box[1] + 16), [x1, y1] = at(x + 120, y + 16);
    await S.moveTo(x0, y0, 500);
    const mouse = (type, x, y, buttons) => send("Input.dispatchMouseEvent", { type, x, y, button: "left", buttons, clickCount: type === "mouseMoved" ? 0 : 1 });
    await mouse("mouseMoved", x0, y0, 0); await sleep(150); await mouse("mousePressed", x0, y0, 1); await sleep(150);
    const moved = S.moveTo(x1, y1, 900);
    for (let i = 1; i <= 30; i++) { const e = i / 30, s = e < .5 ? 2 * e * e : 1 - (-2 * e + 2) ** 2 / 2; await mouse("mouseMoved", Math.round(x0 + (x1 - x0) * s), Math.round(y0 + (y1 - y0) * s), 1); await sleep(30); }
    await moved; await mouse("mouseReleased", x1, y1, 0); await sleep(300);
  };
  const place = async (re, x, y, name) => {
    const w = (await windows()).find(w => re.test(w.app)); if (!w) return check(`${name} is on the desktop`, false);
    await drag(w, x, y);
    const now = (await windows()).find(o => o.id === w.id);
    return check(`${name}, moved with the mouse`, !!now && Math.abs(now.box[0] - x) < 60 && Math.abs(now.box[1] - y) < 60, `${w.box} -> ${now?.box}`);
  };

  await sleep(1500);
  await caption("Its dock starts your programs");
  await S.click(...tile(2));
  const editor = await until1(async () => (await windows()).find(w => /texteditor|text-editor/i.test(w.app)));
  if (!check("the editor opened from the dock", !!editor, editor?.app)) return end(1);
  await sleep(1200);
  await S.typeRemote("Hello from a browser.\n\nThis desktop runs on another computer.", 45);
  await sleep(600);
  await place(/texteditor|text-editor/i, 60, 70, "the editor");
  const video = await server("@scene");
  check("a video plays (bed.sh scene)", video.code === 0, video.out.trim().split("\n").pop());
  await until1(async () => (await windows()).find(w => /mpv/i.test(w.app)));
  await caption("Text stays sharp, video plays, windows follow your hand");
  await sleep(800);
  await place(/mpv/i, sw - 960, 110, "the video");
  await sleep(2500);
  await shot(join(out, "soul-desktop.png"));
  await caption("One click shows everything that is open");
  await S.click(...tile(0, 1));
  const all = await until1(async () => (await soulAsk({ do: "state" }))?.overview);
  check("the overview opened from the dock", !!all);
  await sleep(2600);
  await shot(join(out, "soul-overview.png"));
  await S.click(...tile(0, 1));
  await until1(async () => (await soulAsk({ do: "state" }))?.overview === false);
  await sleep(600);
  await openInfo();
  const want = /^WebTransport \(127\.0\.0\.1:3388, UDP\)/;
  let row = ""; for (let t = 0; t < 20 && !want.test(row); t++) { row = (await info()).Transport || ""; await sleep(400); }
  await ring(["Transport", "Live"]);
  const ok = check("the stats panel's Transport row says WebTransport to 127.0.0.1:3388, UDP", want.test(row), JSON.stringify(row));
  await caption("One port, 3388, straight from the browser: no gateway, no tunnel");
  await sleep(4500);
  await shot(join(out, "soul-transport.png"));
  writeFileSync(join(out, "soul-info.txt"), JSON.stringify(await info(), null, 1) + "\n");
  await closeInfo();
  await disconnect(true);
  return end(ok && !failed ? 0 : 1);
}

// The session manager: nobody is logged in on the server; one login starts the user's own desktop, it goes on without
// them, the next login finds it, and a logout ends it. Its first connection is TCP (sesman starts no desktop for QUIC),
// so a browser comes through the gateway (web-demo.sh)
async function sesmanSoul() {
  if (!await load(`${PAGE}?fill=1`)) return end(1);
  const none = await server("pgrep -u tester -f soul_desktop/compositor.py");
  if (!check("nobody is logged in on the server, no desktop runs", none.code === 1, none.out.trim())) return end(1);
  await ev(`(() => { const set = (id, v) => { const e = document.getElementById(id); e.value = v; e.dispatchEvent(new Event("change", { bubbles: true })); };
    set("transport", "tcp"); set("gateway", "127.0.0.1:3390"); return true; })()`);
  await S.record();
  await caption("A Linux computer somewhere else. Nobody is logged in there");
  await sleep(2600);
  await typeForm();
  if (!await connect(1500)) return end(1);
  // the captions above the dock, clear of the page's own hint at the top
  const low = () => ev("(() => { document.getElementById('demoCaption').style.bottom = '92px'; return true; })()");
  await low();
  await caption("One login, and the session manager starts your own desktop");
  let d = await soulScreen(); if (!d) return end(1);
  await sleep(2200);
  const opened = async (tile, re, name) => {
    await S.click(...d.tile(tile));
    const w = await d.until1(async () => (await d.windows()).find(w => re.test(w.app)));
    check(`${name} opened from the dock`, !!w, w?.app); await sleep(1200);
    return w;
  };
  const half = async (w, key, left) => {
    await S.chord("Meta", key);
    const on = await d.until1(async () => { const b = (await d.windows()).find(o => o.id === w.id)?.box; return b && Math.abs(b[2] - d.sw / 2) < 40 && (b[0] < 40) === left && b; }, 5000);
    check(`Super+${key}: half of the screen`, !!on, String(on)); await sleep(700);
  };
  const files = await opened(1, /nautilus|files/i, "Files"); if (!files) return end(1);
  await half(files, "ArrowRight", false);
  const editor = await opened(2, /texteditor|text-editor/i, "the editor"); if (!editor) return end(1);
  await half(editor, "ArrowLeft", true);
  // larger letters: Text Editor's own zoom
  for (let i = 0; i < 8; i++) { await S.chord("Control", "="); await sleep(60); }
  await S.typeRemote("Started at the office.\n", 45);
  await sleep(900);
  await caption("Close the page: your desktop keeps running");
  await sleep(2200);
  await disconnect();
  const alone = (await d.windows()).filter(w => [editor.id, files.id].includes(w.id));
  check("without a viewer the desktop runs on, both windows open", alone.length === 2, alone.map(w => w.title).join(", "));
  // another computer: a smaller screen
  await send("Page.stopScreencast");
  await send("Emulation.setDeviceMetricsOverride", { width: 1280, height: 800, deviceScaleFactor: 1, mobile: false });
  await sleep(400);
  await S.record();
  // the page loads itself anew after a session: the pointer and the captions are laid on it again
  await waitFor("self.crossOriginIsolated === true && document.getElementById('status')?.textContent === 'ready'", 60000, 200);
  await S.overlay(); await low();
  await caption("Later, on another computer: log in again");
  await sleep(500);
  check("the caption stands in the picture", await ev("(() => { const c = document.getElementById('demoCaption'), r = c?.getBoundingClientRect(); return !!c && c.textContent.startsWith('Later') && +getComputedStyle(c).opacity > .9 && r.top > 0 && r.bottom < innerHeight; })()"));
  await sleep(1900);
  if (!await connect(1500, "Later, on another computer: log in again")) return end(1);
  await low();
  await caption("The same desktop, just as you left it");
  d = await soulScreen(1000); if (!d) return end(1);
  const again = (await d.windows()).filter(w => [editor.id, files.id].includes(w.id));
  check("the same desktop, the same two windows", again.length === 2, again.map(w => `${w.id} ${w.title} ${w.box}`).join(", "));
  await sleep(2000);
  await S.typeRemote("Finished at home.", 45);
  await sleep(1500);
  await shot(join(out, "sesman-soul-again.png"));
  await caption("Log out in Soul's menu, and the remote desktop closes");
  await S.click(...d.at(22, 12));
  await sleep(1300);
  // its rows are 30 apart: Log out… is the fourth, then "No, stay" and "Yes, close 2 windows and log out"
  await S.click(...d.at(46, 134));
  await sleep(1600);
  await shot(join(out, "sesman-soul-menu.png"));
  await S.click(...d.at(90, 74));
  await caption("");
  const said = "[...document.querySelectorAll('body *')].some(e => !e.children.length && e.offsetParent && /logged off/.test(e.textContent))";
  const closed = await waitFor(said, 20000, 200);
  check("the logout closed the remote desktop, and the page says so: logged off", !!closed);
  await caption("Logged out: the desktop is gone. One port, one login, your own desktop");
  await sleep(2000);
  await send("Page.stopScreencast");
  await shot(join(out, "sesman-soul-end.png"));
  const after = await server("pgrep -u tester -f soul_desktop/compositor.py");
  check("the desktop has ended on the server too", after.code === 1, after.out.trim());
  return end(!failed ? 0 : 1);
}

const ENTRIES = { "sesman-soul": sesmanSoul, "soul": soul, "camera": camera, "usb": usb, "clip-files": clipFiles, "clip-text": clipText, "stats": stats, "codecs": codecs, "connect-wt": connectWT, "connect-ws": connectWS, "connect-iwa": connectIWA };
if (!ENTRIES[entry]) { check(`the entry ${entry} is written`, false, "not yet"); await end(1); }
await ENTRIES[entry]();
