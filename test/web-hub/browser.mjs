// bed.py's hands in the browser: one JSON command a line on stdin, the page's state back
import { start, sleep } from "../demo-groups/cdp.mjs";
import { createInterface } from "node:readline";
const S = await start(process.argv[2], { flags: ["--disable-dev-shm-usage", "--no-sandbox"] }), { ev, waitFor, send, chord } = S;
const state = async (more = {}) => ({ ...JSON.parse(await ev(`JSON.stringify({ url: location.href, join: !!document.getElementById("hubJoin"), says: document.getElementById("hubSays")?.textContent || "", text: document.getElementById("hubPanel")?.innerText || "",
  focus: document.activeElement?.id || "", joined: !!localStorage.getItem("freerdp-web-hub"), known: JSON.parse(localStorage.getItem("freerdp-web-hub") || "{}").known ?? null })`)), ...more });
const has = (id) => `!!document.getElementById(${JSON.stringify(id)})`, says = (s = 12) => waitFor("!!document.getElementById('hubSays')?.textContent", s * 1000, 50);
const does = {
  async state() { return state(); },
  // what the form shows after a pick, and after somebody typed into it
  async form() { const v = (id) => ev(`document.getElementById("${id}").value`), hint = await ev("document.getElementById('serverHint').textContent"); const o = { name: await v("hostName"), hint, way: await v("gateway"), locked: await ev("document.getElementById('server').readOnly") };
    await ev("document.getElementById('user').dispatchEvent(new Event('input', { bubbles: true })), true"); o.saved = await ev("FreeRDPHostsUI.current().name"); o.ssh = await ev("document.getElementById('routeSsh').hidden"); return o; },
  // WebTransport without our page's code: the words' stream with nothing but one byte, and one more stream
  async raw({ hash, streams, page }) { if (page) { await send("Page.navigate", { url: page }); await waitFor("document.readyState === 'complete' && location.hostname === 'localhost'", 9000, 50); }
    const r = JSON.parse(await ev(`(async () => { const o = { ready: false, ended: false }, value = Uint8Array.from(${JSON.stringify(hash)}.match(/../g), (b) => parseInt(b, 16));
      const wt = new WebTransport("https://127.0.0.1:3395/rdp", { serverCertificateHashes: [{ algorithm: "sha-256", value }] }); const end = wt.closed.then(() => { o.ended = true; }, () => { o.ended = true; });
      try { await wt.ready; o.ready = true; for (let i = 0; i < ${streams}; i++) { const s = await wt.createBidirectionalStream(); s.readable.getReader().closed.catch(() => {}); s.writable.getWriter().write(new Uint8Array([22])).catch(() => {}); } } catch (e) { o.error = String(e); }
      await Promise.race([end, new Promise((y) => setTimeout(y, 4000))]); return JSON.stringify(o); })()`)); return r; },
  async hashes() { return { n: await ev("JSON.parse(localStorage.getItem('freerdp-web-hub')).hashes.length") }; },
  // as in a browser that has no WebTransport
  async bare({ link }) { const { identifier } = await send("Page.addScriptToEvaluateOnNewDocument", { source: "delete window.WebTransport" }); const r = await does.open({ link, says: true }); await send("Page.removeScriptToEvaluateOnNewDocument", { identifier }); return r; },
  async open({ link, says: s, wait, until }) { await send("Page.navigate", { url: "about:blank" }); await sleep(150); await send("Page.navigate", { url: "http://127.0.0.1:8199/index.html?fs=0" + link });
    await waitFor("self.crossOriginIsolated === true && document.getElementById('status')?.textContent === 'ready'", 40000, 100); if (s) await says(wait); if (until) await waitFor(has(until), 6000, 50); return state({ error: "" }); },
  async hash({ link }) { await ev(`location.hash = ${JSON.stringify(link)}, true`); await waitFor(has("hubJoin"), 3000, 50); return state(); },
  async click({ id, until, says: s }) { await waitFor(has(id), 8000, 50); await ev(`document.getElementById(${JSON.stringify(id)}).click(), true`); if (until) await waitFor(has(until), 12000, 50); if (s) await says(); else await sleep(150); return state(); },
  async press({ key }) { await chord("\n"); await sleep(600); return state(); },
  async history() { const h = await send("Page.getNavigationHistory"); return { same: !h.entries.some((e) => /code=/.test(e.url)) }; },
  async trust({ id, key }) { await ev(`FreeRDPHub.trust(${JSON.stringify(id)}, ${JSON.stringify(key)}), true`); return {}; },
  async me() { return { id: await ev("JSON.parse(localStorage.getItem('freerdp-web-hub')).id") }; },
  async session({ id, send: text, keep }) { const r = JSON.parse(await ev(`new Promise((y) => { const s = window.__s = new (FreeRDPHub.socketClass(${JSON.stringify(id)}))("ws://x"); window.__closed = false;
      const o = { open: false, back: "" }, end = () => y(JSON.stringify(o)); s.onopen = () => { o.open = true; s.send(new TextEncoder().encode(${JSON.stringify(text)})); };
      s.onmessage = (e) => { o.back += new TextDecoder().decode(e.data); if (o.back.length >= ${text.length + 5}) end(); }; s.onclose = () => { window.__closed = true; end(); }; setTimeout(end, 9000); })`)); if (!keep) await ev("window.__s.close(), true"); return state(r); },
  async ended() { const c = await waitFor("window.__closed", 8000, 20); const t = Date.now(); await says(4); return state({ closed: !!c, later: Date.now() - t }); },
};
for await (const l of createInterface({ input: process.stdin })) { const q = JSON.parse(l); if (q.cmd === "quit") break;
  let r; try { r = await does[q.cmd](q); } catch (e) { r = { url: "", says: "", text: "", error: String(e) }; } console.log(JSON.stringify(r)); }
await S.finish(null).catch(() => {}); process.exit(0);
