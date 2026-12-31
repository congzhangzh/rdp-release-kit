// The web demo groups' recorder (test/demo-groups/web-demo.mjs uses it): one headless Chromium driven over
// the DevTools protocol, its screencast kept frame by frame with the time each was shown, a pointer and a
// caption laid over the page (only in the recording), then ffmpeg makes the MP4 at the frames' own pace.
// The same overlays and pacing as test/wasm-demo.mjs, so the new groups look like the old demos.
import { spawn, spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";

export const sleep = ms => new Promise(r => setTimeout(r, ms));
export const W = 1920, H = 1080;

// start(out, {flags, port}) -> a session: send/ev/caption/click/... and finish(video)
export async function start(out, { flags = [], port = 9348, label = "", kit = "" } = {}) {
  const profile = mkdtempSync(join(tmpdir(), "web-demo-"));
  const frames = join(out, "demo-frames");
  rmSync(frames, { recursive: true, force: true }); mkdirSync(frames, { recursive: true });
  // DEMO_HEADED=1: a real window on $DISPLAY (an Xvfb of the caller's), for what headless lacks (WebUSB)
  const chrome = spawn(process.env.CHROME || "chromium", [...(process.env.DEMO_HEADED ? [] : ["--headless=new"]), `--remote-debugging-port=${port}`,
    `--user-data-dir=${profile}`, "--no-first-run", "--no-default-browser-check", `--window-size=${W},${H}`,
    "--hide-scrollbars", "--mute-audio", "--enable-unsafe-swiftshader", ...flags, "about:blank"],
    { stdio: ["ignore", "ignore", "pipe"] });
  const chromeLog = [];
  chrome.stderr.on("data", d => chromeLog.push(String(d)));
  let target;
  for (let i = 0; i < 150 && !target; i++) {
    await sleep(200);
    try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === "page"); } catch {}
  }
  if (!target) throw new Error("Chromium did not start: " + chromeLog.join("").slice(-2000));
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise(r => ws.addEventListener("open", r));
  let id = 0, stopped = false;
  const pending = new Map(), shots = [], logs = [], events = [];
  const send = (method, params = {}) => new Promise((r, j) => {
    const i = ++id; pending.set(i, { r, j, method }); ws.send(JSON.stringify({ id: i, method, params }));
  });
  ws.addEventListener("message", e => {
    const m = JSON.parse(e.data);
    if (m.id && pending.has(m.id)) {
      const p = pending.get(m.id); pending.delete(m.id);
      m.error ? p.j(new Error(`${p.method}: ${m.error.message}`)) : p.r(m.result);
    }
    if (m.method === "Runtime.consoleAPICalled")
      logs.push(new Date().toISOString().slice(11, 23) + " " + m.params.args.map(a => a.value ?? a.description ?? "").join(" "));
    if (m.method === "Runtime.exceptionThrown") logs.push("EXCEPTION " + (m.params.exceptionDetails?.exception?.description || m.params.exceptionDetails?.text));
    if (m.method === "Page.screencastFrame" && !stopped) {
      const file = join(frames, String(shots.length).padStart(5, "0") + ".jpg");
      writeFileSync(file, Buffer.from(m.params.data, "base64"));
      shots.push({ file, t: m.params.metadata.timestamp });
      send("Page.screencastFrameAck", { sessionId: m.params.sessionId }).catch(() => {});
    }
    if (m.method && /^(Page\.downloadProgress|Page\.fileChooserOpened|Browser\.download)/.test(m.method)) events.push(m);
  });
  const ev = async expression => {
    const r = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true, userGesture: true });
    if (r?.exceptionDetails) throw new Error("page: " + (r.exceptionDetails.exception?.description || r.exceptionDetails.text));
    return r?.result?.value;
  };
  await send("Runtime.enable"); await send("Page.enable");
  await send("Emulation.setDeviceMetricsOverride", { width: W, height: H, deviceScaleFactor: 1, mobile: false });

  const OVERLAY = `(() => {
    if (document.getElementById("demoCursor")) return true;
    const NS = "http://www.w3.org/2000/svg";
    const svg = document.createElementNS(NS, "svg"); svg.id = "demoCursor";
    svg.setAttribute("width", "24"); svg.setAttribute("height", "24"); svg.setAttribute("viewBox", "0 0 24 24");
    svg.style.cssText = "position:fixed;left:0;top:0;z-index:2147483647;pointer-events:none;filter:drop-shadow(0 1px 2px rgba(0,0,0,.5))";
    const p = document.createElementNS(NS, "path");
    p.setAttribute("d", "M3 2 L3 19 L8 14.5 L11.5 22 L14.5 20.7 L11 13.3 L17.5 13.3 Z");
    p.setAttribute("fill", "#fff"); p.setAttribute("stroke", "#111"); p.setAttribute("stroke-width", "1.3");
    svg.append(p); document.documentElement.append(svg);
    const cap = document.createElement("div"); cap.id = "demoCaption";
    cap.style.cssText = "position:fixed;left:50%;bottom:28px;transform:translateX(-50%);z-index:2147483646;pointer-events:none;" +
      "max-width:80vw;padding:10px 18px;border-radius:8px;background:rgba(15,22,30,.88);color:#fff;" +
      "font:500 24px/1.35 system-ui,sans-serif;text-align:center;transition:opacity .25s;opacity:0";
    document.documentElement.append(cap);
    const tag = document.createElement("div"); tag.id = "demoLabel";
    tag.style.cssText = "position:fixed;right:18px;bottom:18px;z-index:2147483646;pointer-events:none;padding:6px 12px;" +
      "border-radius:6px;background:rgba(47,111,222,.92);color:#fff;font:600 16px/1.3 system-ui,sans-serif";
    tag.textContent = ${JSON.stringify(label)}; tag.style.display = ${JSON.stringify(label)} ? "" : "none";
    document.documentElement.append(tag);
    const line = document.createElement("div"); line.id = "demoKit";
    line.style.cssText = "position:fixed;left:14px;top:52px;z-index:2147483646;pointer-events:none;max-width:52vw;" +
      "padding:3px 9px;border-radius:5px;background:rgba(15,22,30,.78);color:#fff;font:500 14px/1.35 system-ui,sans-serif;" +
      "white-space:nowrap;overflow:hidden;text-overflow:ellipsis";
    line.textContent = ${JSON.stringify(kit)}; line.style.display = ${JSON.stringify(kit)} ? "" : "none";
    document.documentElement.append(line);
    const xy = window.__demoXY ||= { x: innerWidth * 0.62, y: innerHeight * 0.55 };
    svg.style.transform = "translate(" + xy.x + "px," + xy.y + "px)";
    window.__demoMove = (x, y, ms) => new Promise(done => {
      const from = { ...xy }, t0 = performance.now();
      const step = now => {
        const k = Math.min(1, (now - t0) / ms), e = k < .5 ? 2 * k * k : 1 - (-2 * k + 2) ** 2 / 2;
        xy.x = from.x + (x - from.x) * e; xy.y = from.y + (y - from.y) * e;
        svg.style.transform = "translate(" + xy.x + "px," + xy.y + "px)";
        k < 1 ? requestAnimationFrame(step) : done(true);
      };
      requestAnimationFrame(step);
    });
    window.__demoCaption = t => { cap.textContent = t; cap.style.opacity = t ? "1" : "0"; return true; };
    window.__demoKit = t => { line.textContent = t; line.style.display = t ? "" : "none"; return true; };
    return true;
  })()`;
  const overlay = () => ev(OVERLAY);
  const caption = t => ev(`window.__demoCaption && window.__demoCaption(${JSON.stringify(t)})`);
  const moveTo = (x, y, ms = 700) => ev(`window.__demoMove ? window.__demoMove(${x}, ${y}, ${ms}) : true`);
  const center = sel => ev(`(() => { const e = document.querySelector(${JSON.stringify(sel)}); if (!e) return null;
    e.scrollIntoView({ block: "nearest" }); const r = e.getBoundingClientRect();
    return { x: Math.round(r.left + r.width / 2), y: Math.round(r.top + r.height / 2) }; })()`);
  async function click(x, y, { button = "left", count = 1 } = {}) {
    await moveTo(x, y);
    await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
    for (let c = 1; c <= count; c++) {
      await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button, clickCount: c });
      await sleep(70);
      await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button, clickCount: c });
      await sleep(60);
    }
  }
  const clickOn = async (sel, opts) => {
    const c = await center(sel); if (!c) throw new Error("no element " + sel); await click(c.x, c.y, opts);
  };
  const typeInPage = async (text, ms = 60) => { for (const ch of text) { await send("Input.insertText", { text: ch }); await sleep(ms); } };
  // real key events into the remote desktop (the client reads them by their code)
  const KEYS = {
    "\n": { key: "Enter", code: "Enter", vk: 13, text: "\r" }, " ": { key: " ", code: "Space", vk: 32, text: " " },
    "=": { key: "=", code: "Equal", vk: 187, text: "=" }, "-": { key: "-", code: "Minus", vk: 189, text: "-" }, ".": { key: ".", code: "Period", vk: 190, text: "." },
    "/": { key: "/", code: "Slash", vk: 191, text: "/" }, ",": { key: ",", code: "Comma", vk: 188, text: "," },
    ":": { key: ":", code: "Semicolon", vk: 186, text: ":", shift: true }, "!": { key: "!", code: "Digit1", vk: 49, text: "!", shift: true },
    Escape: { key: "Escape", code: "Escape", vk: 27 }, Meta: { key: "Meta", code: "MetaLeft", vk: 91 },
    Control: { key: "Control", code: "ControlLeft", vk: 17 }, Shift: { key: "Shift", code: "ShiftLeft", vk: 16 },
    ArrowLeft: { key: "ArrowLeft", code: "ArrowLeft", vk: 37 }, ArrowRight: { key: "ArrowRight", code: "ArrowRight", vk: 39 },
    Tab: { key: "Tab", code: "Tab", vk: 9 }, Home: { key: "Home", code: "Home", vk: 36 }, End: { key: "End", code: "End", vk: 35 }, Alt: { key: "Alt", code: "AltLeft", vk: 18 },
    PrintScreen: { key: "PrintScreen", code: "PrintScreen", vk: 44 },
  };
  const keyOf = ch => KEYS[ch] || (/[a-z]/.test(ch) ? { key: ch, code: "Key" + ch.toUpperCase(), vk: ch.toUpperCase().charCodeAt(0), text: ch }
    : /[A-Z]/.test(ch) ? { key: ch, code: "Key" + ch, vk: ch.charCodeAt(0), text: ch, shift: true }
    : /[0-9]/.test(ch) ? { key: ch, code: "Digit" + ch, vk: ch.charCodeAt(0), text: ch } : null);
  async function keyDown(k, modifiers = 0) {
    await send("Input.dispatchKeyEvent", { type: k.text ? "keyDown" : "rawKeyDown", key: k.key, code: k.code, windowsVirtualKeyCode: k.vk, text: k.text, modifiers });
  }
  const keyUp = (k, modifiers = 0) => send("Input.dispatchKeyEvent", { type: "keyUp", key: k.key, code: k.code, windowsVirtualKeyCode: k.vk, modifiers });
  async function typeRemote(text, ms = 90) {
    for (const ch of text) {
      const k = keyOf(ch); if (!k) throw new Error("no key for " + JSON.stringify(ch));
      if (k.shift) await keyDown(KEYS.Shift, 8);
      await keyDown(k, k.shift ? 8 : 0); await keyUp(k, k.shift ? 8 : 0);
      if (k.shift) await keyUp(KEYS.Shift);
      await sleep(ms);
    }
  }
  // a chord into the remote desktop: chord("Control", "v"), chord("Meta"), chord("Control", "Shift", "c")
  async function chord(...names) {
    const ks = names.map(n => KEYS[n] || keyOf(n));
    const bit = { Alt: 1, Control: 2, Shift: 8, Meta: 4 };
    let mods = 0;
    for (const [i, k] of ks.entries()) {
      mods |= bit[names[i]] || 0;
      await send("Input.dispatchKeyEvent", { type: "rawKeyDown", key: k.key, code: k.code, windowsVirtualKeyCode: k.vk, modifiers: mods });
    }
    await sleep(60);
    for (const [i, k] of [...ks.entries()].reverse()) {
      await send("Input.dispatchKeyEvent", { type: "keyUp", key: k.key, code: k.code, windowsVirtualKeyCode: k.vk, modifiers: mods });
      mods &= ~(bit[names[i]] || 0);
    }
  }
  const record = () => send("Page.startScreencast", { format: "jpeg", quality: 88, maxWidth: W, maxHeight: H, everyNthFrame: 1 });
  const shot = async file => writeFileSync(file, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
  const waitFor = async (expr, ms = 30000, every = 250) => {
    const t0 = Date.now(); let v;
    while (Date.now() - t0 < ms) { try { v = await ev(expr); } catch { v = undefined; } if (v) return v; await sleep(every); }
    return v;
  };
  // the MP4 from the frames at their own times (a screencast sends a frame only when the picture changes)
  async function finish(video) {
    stopped = true;
    await send("Page.stopScreencast").catch(() => {});
    writeFileSync(join(out, "page.log"), logs.join("\n") + "\n");
    writeFileSync(join(out, "chrome.log"), chromeLog.join(""));
    if (video && shots.length > 1) {
      const list = shots.map((s, i) => `file '${s.file}'\nduration ${Math.max(0.001, ((shots[i + 1]?.t ?? s.t + 1) - s.t)).toFixed(3)}`);
      list.push(`file '${shots.at(-1).file}'`);
      writeFileSync(join(out, "frames.txt"), list.join("\n") + "\n");
      const r = spawnSync("ffmpeg", ["-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", join(out, "frames.txt"),
        "-vf", `scale=${W}:${H}:force_original_aspect_ratio=decrease:flags=lanczos,pad=${W}:${H}:-1:-1:color=0x0b1220,setsar=1,format=yuv420p`, "-r", "30", "-c:v", "libx264", "-crf", "20", "-preset", "veryfast",
        "-movflags", "+faststart", video], { encoding: "utf8" });
      if (r.status !== 0) throw new Error("ffmpeg: " + r.stderr);
    }
    rmSync(frames, { recursive: true, force: true });
    await new Promise(r => { chrome.once("exit", r); chrome.kill(); setTimeout(r, 5000); });
    try { rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 }); } catch {}
    return shots.length;
  }
  return { send, ev, overlay, caption, moveTo, center, click, clickOn, typeInPage, typeRemote, chord, keyDown, keyUp, KEYS,
    record, shot, waitFor, finish, logs, events, target, profile };
}
