// FreeRDP Web on a HiDPI screen (the RM, 2026-12-02): every other web test runs at device scale 1,
// so nothing caught the web client's HiDPI bugs (FreeRDP release-20261202.1: the size in pixels,
// no size flip; the white canvas). One session in Chrome at deviceScaleFactor 2 (CDP), the window
// resized twice; after the connect and after each resize:
//  - the client asks for every pixel at 200 %: its own line "HiDPI: <display> pixels (display 2x, WxH ->
//    desktop 200/...)" (sdl_disp.cpp), with W x H twice the canvas's CSS size
//  - the server got that size: its display control log "0 : Flags: ... W/H=WxH)" (disp_main.c,
//    DEBUG: the server must run with WLOG_LEVEL=DEBUG, as test/mac-host.sh starts it); skipped
//    with an INFO line when SERVER_LOG is not set
//  - the canvas is no white sheet: under 90 % of its screenshot's pixels are near white
//
//   [SERVER_LOG=<the server's wlog>] node test/web-hidpi.mjs <page url> <gateway host:port>
//
// Env: CHROME (its binary, default google-chrome), OUT (a directory for screenshots and the page's
// log), USER_NAME / PASSWORD (default probe), PORT (CDP, default 9333), SIZES (the window, CSS
// pixels: three WxH, default 1200x760,1000x640,1280x800).
import { verdict } from "./web-hidpi-verdict.mjs";
import { spawn } from "node:child_process";
import { mkdirSync, mkdtempSync, openSync, readSync, fstatSync, closeSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { inflateSync } from "node:zlib";

const [PAGE, GATEWAY] = process.argv.slice(2);
if (!PAGE || !GATEWAY) {
  console.error("usage: [SERVER_LOG=<wlog>] node web-hidpi.mjs <page url> <gateway host:port>");
  process.exit(2);
}
const { SERVER_LOG } = process.env;
const USER = process.env.USER_NAME || "probe", PASSWORD = process.env.PASSWORD || "probe";
const OUT = process.env.OUT || ""; if (OUT) mkdirSync(OUT, { recursive: true });
const PORT = process.env.PORT || "9333", DPR = 2;
const SIZES = (process.env.SIZES || "1200x760,1000x640,1280x800").split(",").map((s) => s.split("x").map(Number));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let fails = 0;
const check = (name, ok, detail = "") => { console.log(`${ok ? "PASS" : "FAIL"}  hidpi: ${name}${detail ? "  (" + detail + ")" : ""}`); if (!ok) fails++; };
const info = (s) => console.log(`INFO  hidpi: ${s}`);

// the server's log from a byte offset on (WLog's file appender flushes every line)
const logSize = () => { try { const fd = openSync(SERVER_LOG, "r"); const n = fstatSync(fd).size; closeSync(fd); return n; } catch { return 0; } };
const logFrom = (offset) => {
  try {
    const fd = openSync(SERVER_LOG, "r"), size = fstatSync(fd).size, buf = Buffer.alloc(Math.max(0, size - offset));
    readSync(fd, buf, 0, buf.length, offset); closeSync(fd);
    return buf.toString("utf8");
  } catch { return ""; }
};

// a PNG (Chrome's screenshot: 8-bit RGB or RGBA, not interlaced) to its share of near-white pixels
function whiteShare(png) {
  let pos = 8, w = 0, h = 0, type = 0; const idat = [];
  while (pos < png.length) {
    const len = png.readUInt32BE(pos), kind = png.toString("ascii", pos + 4, pos + 8), data = png.subarray(pos + 8, pos + 8 + len);
    if (kind === "IHDR") { w = data.readUInt32BE(0); h = data.readUInt32BE(4); type = data[9]; if (data[8] !== 8 || data[12]) throw new Error("PNG not 8-bit or interlaced"); }
    if (kind === "IDAT") idat.push(data);
    pos += 12 + len;
  }
  const bpp = type === 6 ? 4 : type === 2 ? 3 : 0;
  if (!bpp) throw new Error(`PNG colour type ${type}`);
  const raw = inflateSync(Buffer.concat(idat)), stride = w * bpp, cur = Buffer.alloc(stride), prev = Buffer.alloc(stride);
  let white = 0;
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)], line = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1));
    for (let i = 0; i < stride; i++) {
      const a = i >= bpp ? cur[i - bpp] : 0, b = prev[i], c = i >= bpp ? prev[i - bpp] : 0;
      const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
      const pred = [0, a, b, (a + b) >> 1, pa <= pb && pa <= pc ? a : pb <= pc ? b : c][f];
      cur[i] = (line[i] + pred) & 0xff;
    }
    for (let x = 0; x < stride; x += bpp) if (cur[x] > 245 && cur[x + 1] > 245 && cur[x + 2] > 245) white++;
    cur.copy(prev);
  }
  return { share: white / (w * h), w, h };
}

const profile = mkdtempSync(join(process.env.TMPDIR || tmpdir(), "web-hidpi-"));
const chrome = spawn(process.env.CHROME || "google-chrome", ["--headless=new", `--remote-debugging-port=${PORT}`,
  `--user-data-dir=${profile}`, "--no-first-run", "--no-default-browser-check", "--lang=en-US", "--window-size=1400,900",
  "about:blank"], { stdio: "ignore" });
let ws = null;
const done = (code) => {
  try { ws?.close(); } catch {}
  chrome.kill(); setTimeout(() => rmSync(profile, { recursive: true, force: true }), 500);
  console.log(`hidpi: ${code ? "FAILED" : "PASSED"}`); setTimeout(() => process.exit(code), 700);
};

try {
  let target;
  for (let i = 0; i < 150 && !target; i++) {
    await sleep(200);
    try { target = (await (await fetch(`http://127.0.0.1:${PORT}/json`)).json()).find((t) => t.type === "page"); } catch {}
  }
  if (!target) { check("Chrome answers on CDP", false); done(1); throw 0; }
  ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((r) => ws.addEventListener("open", r));
  let id = 0; const pending = new Map(), logs = [];
  ws.addEventListener("message", (e) => {
    const m = JSON.parse(e.data);
    if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result ?? { error: m.error }); pending.delete(m.id); }
    if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map((a) => a.value ?? a.description).join(" "));
  });
  const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  const ev = async (expression) => (await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true }))?.result?.value;
  const size = ([w, h]) => send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: DPR, mobile: false });
  await send("Runtime.enable"); await send("Page.enable");
  await size(SIZES[0]);
  const offset = logSize();
  await send("Page.navigate", { url: `${PAGE}${PAGE.includes("?") ? "&" : "?"}v=${GATEWAY}&u=${encodeURIComponent(USER)}&fs=0` });
  let ready = false;
  for (let i = 0; i < 300 && !ready; i++) { await sleep(300); ready = await ev("document.getElementById('status')?.textContent === 'ready' && !document.getElementById('go')?.disabled"); }
  check(`the page is ready at devicePixelRatio ${DPR}`, ready && (await ev("devicePixelRatio")) === DPR, `devicePixelRatio ${await ev("devicePixelRatio")}`);
  if (!ready) { done(1); throw 0; }
  // Connect with a real click (the page's full screen request needs the browser's own activation),
  // on the button in view; when something covers it (a dialog), a click by script
  const at = JSON.parse(await ev(`(() => { document.getElementById('pass').value = ${JSON.stringify(PASSWORD)};
    const b = document.getElementById('go'); b.scrollIntoView({ block: "center" });
    const r = b.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2;
    return JSON.stringify({ x, y, hit: b.contains(document.elementFromPoint(x, y)) }); })()`));
  if (at.hit) {
    for (const type of ["mouseMoved", "mousePressed", "mouseReleased"])
      await send("Input.dispatchMouseEvent", { type, x: at.x, y: at.y, button: type === "mouseMoved" ? "none" : "left", clickCount: 1 });
  } else {
    await send("Runtime.evaluate", { expression: "document.getElementById('go').click()", userGesture: true });
  }
  let session = false;
  for (let i = 0; i < 90 && !session; i++) { await sleep(500); session = await ev("document.body.classList.contains('session') && !!document.getElementById('canvas').width"); }
  check("a session started", session);
  if (!session) {
    info(`the page's log: ${logs.slice(-12).join(" | ")}`);
    const shot = await send("Page.captureScreenshot", { format: "png" });
    if (OUT && shot?.data) writeFileSync(join(OUT, "hidpi-no-session.png"), Buffer.from(shot.data, "base64"));
    done(1); throw 0;
  }

  for (let step = 0; step < SIZES.length; step++) {
    const label = step === 0 ? `connected at ${SIZES[0].join("x")}` : `resized to ${SIZES[step].join("x")}`;
    const from = logs.length;
    if (step) await size(SIZES[step]);
    await sleep(step ? 9000 : 12000);  // the client waits out a resize, then the server answers
    // the canvas's box in the document: a screenshot's clip is in document coordinates, the bounding
    // rect in the viewport's, and the page is scrolled (the click on #go above). Without the scroll
    // the clip was 172 CSS px too high on both rigs: the page's text above the canvas, the desktop
    // "starting at row 344", the canvas's bottom never captured (kit mac-host-test 143459217828)
    const css = JSON.parse(await ev(`(() => { const r = document.getElementById('canvas').getBoundingClientRect();
      return JSON.stringify({ x: r.left + window.scrollX, y: r.top + window.scrollY, w: r.width, h: r.height,
        scroll: window.scrollY }); })()`));
    const want = [Math.round(css.w * DPR), Math.round(css.h * DPR)];
    const near = ([w, h]) => Math.abs(w - want[0]) <= 2 && Math.abs(h - want[1]) <= 2;  // even sizes
    // the client: its last layout line since this step began (the first step: since the start)
    // the canvas's pixels: its backing store is the CSS size times devicePixelRatio (FreeRDP
    // 8c48528da: the session's size over the density; kept "in points" it was twice that)
    const backing = JSON.parse(await ev(`(() => { const c = document.getElementById('canvas');
      return JSON.stringify([c.width, c.height]); })()`));
    check(`${label}: the canvas has every pixel, twice its CSS size`, near(backing),
      `canvas ${backing.join("x")} for ${css.w}x${css.h} CSS, want ${want.join("x")}`);
    // the client's ask and the server's monitor 0 (test/web-hidpi-verdict.mjs)
    for (const v of verdict({ page: logs.slice(step ? from : 0), server: SERVER_LOG ? logFrom(offset) : null, step, want })) {
      if (v.info) info(`${label}: ${v.info}`); else check(`${label}: ${v.name}`, v.ok, `${v.detail}; canvas ${css.w}x${css.h} CSS`);
    }
    const shot = await send("Page.captureScreenshot", { format: "png", clip: { x: css.x, y: css.y, width: css.w, height: css.h, scale: 1 } });
    if (!shot?.data) { check(`${label}: a screenshot of the canvas`, false); continue; }
    const png = Buffer.from(shot.data, "base64");
    if (OUT) writeFileSync(join(OUT, `hidpi-${step}.png`), png);
    const white = whiteShare(png);
    check(`${label}: the canvas is no white sheet (under 90 % near white)`, white.share < 0.9,
      `${(white.share * 100).toFixed(1)} % of ${white.w}x${white.h}`);
  }
  if (OUT) writeFileSync(join(OUT, "hidpi-page.log"), logs.join("\n") + "\n");
  if (OUT && SERVER_LOG) writeFileSync(join(OUT, "hidpi-server.wlog"), logFrom(offset));
  done(fails ? 1 : 0);
} catch (e) { if (e !== 0) { check("the run", false, e?.message || String(e)); done(1); } }
