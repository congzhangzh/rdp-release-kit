// bed.py's hands in the browser: one JSON command a line on stdin, the page's state back
import { start, sleep } from "../demo-groups/cdp.mjs";
import { createInterface } from "node:readline";
const S = await start(process.argv[2], { flags: ["--disable-dev-shm-usage", "--no-sandbox"] }), { ev, waitFor, send } = S;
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
  // a hub that lies: its words arrive changed, as if it had sent them so. pairs: [its word, the word that is heard]
  async lied({ pairs, until }) { const { identifier } = await send("Page.addScriptToEvaluateOnNewDocument", { source: `{ const d = TextDecoder.prototype.decode, lies = new Map(${JSON.stringify(pairs)});
      TextDecoder.prototype.decode = function (...a) { const s = d.apply(this, a); return /^(computer|cert|end)/.test(s) ? s.replace(/[^\\s]+/g, (w) => lies.get(w) ?? w) : s; }; }` });
    const r = await does.open({ link: "", until }); await send("Page.removeScriptToEvaluateOnNewDocument", { identifier }); return r; },
  // Connect with an address typed by hand, and a password: which ways did the page open? The page keeps the browser's
  // own WebSocket when it loads: counted from before that
  async dial({ host = "", server = "" }) { const { identifier } = await send("Page.addScriptToEvaluateOnNewDocument", { source: `window.__went = []; for (const k of ["WebSocket", "WebTransport"])
      window[k] = class extends window[k] { constructor(u, ...o) { window.__went.push(String(u)); super(u, ...o); } };` });
    await does.open({ link: "", until: "hubList" }); await send("Page.removeScriptToEvaluateOnNewDocument", { identifier });
    return JSON.parse(await ev(`(async () => { window.__went.length = 0; document.getElementById("hostNew").click();
      for (const [id, v] of Object.entries(${JSON.stringify({ server, gateway: host, transport: server ? "quic" : "tcp", wtHashes: server ? "ab".repeat(32) : "", user: "me", pass: "secret" })})) {
        const e = document.getElementById(id); e.value = v; for (const k of ["input", "change"]) e.dispatchEvent(new Event(k, { bubbles: true })); }
      document.getElementById("go").click(); for (let i = 0; i < 40 && !window.__went.length && !/hub/.test(document.getElementById("status").textContent); i++) await new Promise((y) => setTimeout(y, 100));
      await new Promise((y) => setTimeout(y, 500)); return JSON.stringify({ went: window.__went, status: document.getElementById("status").textContent }); })()`)); },
  // the seal itself: without a whole key only the question for one
  async seals({ key }) { return { made: JSON.parse(await ev(`(async () => { const M = await createHubSeal(); M._page_key_make(); const made = (kind, want) => { const p = M._malloc(80); M.stringToUTF8(want, p, 80); return !!M._page_seal_new(kind, p); };
      return JSON.stringify([made(0, ""), made(2, ""), made(0, "ab"), made(1, ""), made(0, ${JSON.stringify(key)})]); })()`)) }; },
  // what the step before left on the page is taken away first: only what the page says now counts
  async hash({ link }) { await ev(`document.getElementById("hubJoin")?.remove(), location.hash = ${JSON.stringify(link)}, true`); await waitFor(has("hubJoin"), 3000, 50); return state(); },
  async click({ id, until, says: s }) { await waitFor(has(id), 8000, 50); await ev(`document.getElementById("hubSays")?.replaceChildren(), document.getElementById(${JSON.stringify(id)}).click(), true`); if (until) await waitFor(has(until), 12000, 50); if (s) await says(); else await sleep(150); return state(); },
  async enter() { const at = await ev("document.activeElement?.id"); await S.keyDown(S.KEYS["\n"]); await S.keyUp(S.KEYS["\n"]); await waitFor(`document.activeElement?.id !== ${JSON.stringify(at)}`, 3000, 50); await sleep(300); return state({ at }); },
  async history() { const h = await send("Page.getNavigationHistory"); return { same: !h.entries.some((e) => /code=/.test(e.url)) }; },
  async trust({ id, key }) { await ev(`FreeRDPHub.trust(${JSON.stringify(id)}, ${JSON.stringify(key)}), true`); return {}; },
  async forgetKeys() { await ev(`{ const k = "freerdp-web-hub", h = JSON.parse(localStorage.getItem(k)); h.known = {}; delete h.went; localStorage.setItem(k, JSON.stringify(h)); } true`); return {}; },
  async me() { return { id: await ev("JSON.parse(localStorage.getItem('freerdp-web-hub')).id") }; },
  async session({ id, send: text, keep }) { const r = JSON.parse(await ev(`new Promise((y) => { const s = window.__s = new (FreeRDPHub.socketClass(${JSON.stringify(id)}))("ws://x"); window.__closed = false;
      const o = { open: false, back: "" }, end = () => y(JSON.stringify(o)); s.onopen = () => { o.open = true; s.send(new TextEncoder().encode(${JSON.stringify(text)})); };
      s.onmessage = (e) => { o.back += new TextDecoder().decode(e.data); if (o.back.length >= ${text.length + 5}) end(); }; s.onclose = () => { window.__closed = true; end(); }; setTimeout(end, 9000); })`)); if (!keep) await ev("window.__s.close(), true"); return state(r); },
  async ended() { const c = await waitFor("window.__closed", 8000, 20); const t = Date.now(); await says(4); return state({ closed: !!c, later: Date.now() - t }); },
};
for await (const l of createInterface({ input: process.stdin })) { const q = JSON.parse(l); if (q.cmd === "quit") break;
  let r; try { r = await does[q.cmd](q); } catch (e) { r = { url: "", says: "", text: "", error: String(e) }; } console.log(JSON.stringify(r)); }
await S.finish(null).catch(() => {}); process.exit(0);
