// A browser logs in straight to the server, no gateway, and gets the picture: the proof host-webtransport.py's
// first answer is not. Headless Chrome opens the web client from a ready link (address, certificates, user),
// the password goes in, Connect; then the page's own Info panel must name WebTransport, never a fallback, and
// the session's canvas must hold a picture.
//
//   node webtransport-session.mjs <page url> <host:port> <hashes.json> <user> <password> <out dir>
//
// Or a ready link as `rdp-kit-server install` prints it, for <page url>: it is opened as it stands, only its user
// becomes <user>; <hashes.json> is then "-", the link has them.
//
// The page's origin must be one of the server's /quic-web pages and cross-origin isolated (coi-http.py serves it
// so). CHROME=<binary> picks the browser. Prints PASS and FAIL lines, exits with the number of FAIL lines;
// webtransport-session.png and -info.json are the record.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { sleep, start } from "./demo-groups/cdp.mjs";

const [page, address, hashesFile, user, password, out] = process.argv.slice(2);
if (!out) { console.log("webtransport-session.mjs <page url> <host:port> <hashes.json> <user> <password> <out dir>"); process.exit(64); }
mkdirSync(out, { recursive: true });
let fails = 0;
const check = (name, ok, detail = "") => {
  if (!ok) fails++;
  console.log(`${ok ? "PASS" : "FAIL"}  webtransport session: ${name}${detail ? `  (${detail})` : ""}`);
  return ok;
};
const S = await start(out, { port: 9351 });
const { ev, send, waitFor, clickOn, typeInPage, shot } = S;
const stop = async () => { try { await S.finish(null); } catch (e) { console.log(`INFO  the browser's end: ${e}`); } process.exit(fails); };
process.on("unhandledRejection", async e => { check("the visit ran", false, String(e?.message || e)); await stop(); });
const row = async name => await ev(`[...document.querySelectorAll("#infoTable tr")].find(r => r.cells[0]?.innerText.trim() === ${JSON.stringify(name)})?.cells[1]?.innerText.trim() ?? ""`);

const link = page.includes("#wt=");
const hashes = link ? page.match(/[#&]hashes=([0-9a-f,]+)/)[1].split(",").filter(Boolean) : JSON.parse(readFileSync(hashesFile, "utf8")).hashes.map(h => h.sha256);
const url = link ? page.replace("#", "?fs=0#").replace(/&user=[^&]*/, "") + `&user=${encodeURIComponent(user)}`
  : `${page}?fs=0#wt=${address}&hashes=${hashes.join(",")}&user=${encodeURIComponent(user)}`;
// the page speaks the browser's language; this check reads its words (a Mac in Chinese never said "ready")
await send("Emulation.setUserAgentOverride", { userAgent: await ev("navigator.userAgent"), acceptLanguage: "en-US" });
// a page of the internet may reach a private address only after Chrome asked its user ("Local network access"); nobody
// is here to press Allow, and headless Chrome takes that for a no. The permission has changed its name between versions
if (link) {
  const origin = new URL(url).origin, given = [];
  for (const name of ["local-network-access", "local-network", "loopback-network"])
    await send("Browser.setPermission", { origin, permission: { name }, setting: "granted" }).then(() => given.push(name), () => {});
  console.log(`INFO  Chrome's question about the local network answered with Allow, as a visitor must: ${given.join(", ") || "this browser doesn't know it"}`);
}
await send("Page.navigate", { url });
if (!check("the page is ready", !!await waitFor("self.crossOriginIsolated === true && document.getElementById('status')?.textContent === 'ready'", 120000, 300),
  `${hashes.length} certificate hashes; status "${await ev("document.getElementById('status')?.textContent")}", isolated ${await ev("self.crossOriginIsolated")}, language ${await ev("navigator.language")}`)) await stop();
// a first visit to the public page shows its tour over the form: a click would land on it
if (await waitFor("!!document.getElementById('splashSkip')?.offsetParent", 3000, 200)) {
  console.log("INFO  the page's tour lay over the form: skipped, as a visitor would");
  await clickOn("#splashSkip"); await sleep(500);
}
await clickOn("#pass"); await typeInPage(password, 20);
const t0 = Date.now();
await clickOn("#go");
const began = await waitFor("document.body.classList.contains('session') && !!document.getElementById('canvas')?.width", 60000, 200);
const ms = Date.now() - t0;
if (!check("a session started", !!began, began ? `${ms} ms after Connect` : await ev(
  "(document.getElementById('end')?.innerText || document.getElementById('log')?.textContent || '').trim().slice(-400)"))) {
  await shot(join(out, "webtransport-session.png")); await stop();
}
if (await waitFor("!document.getElementById('saveBar').hidden", 4000, 200)) await ev("document.getElementById('saveLater').click(), true");

// the Transport row, filled a moment after the start: WebTransport to this address and nothing else
await ev("document.getElementById('info').hidden && document.getElementById('tbInfo').click(), true");
let transport = "";
for (let i = 0; i < 40 && (!transport || /connecting/.test(transport)); i++) { await sleep(500); transport = await row("Transport"); }
check("it runs over WebTransport, no fallback", transport.startsWith(`WebTransport (${address}, UDP`), transport || "no Transport row");
writeFileSync(join(out, "webtransport-session-info.json"), JSON.stringify(await ev(
  "Object.fromEntries([...document.querySelectorAll('#infoTable tr')].filter(r => r.cells.length > 1).map(r => [r.cells[0].innerText.trim(), r.cells[1].innerText.trim()]))"), null, 1) + "\n");
await ev("document.getElementById('info').hidden || document.getElementById('tbInfo').click(), true");

// the picture: what the browser shows of the canvas (its own drawing buffer may be gone), its colours counted in the page
const colours = async () => {
  const clip = await ev("(() => { const r = document.getElementById('canvas').getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height, scale: 1 }; })()");
  const png = (await send("Page.captureScreenshot", { format: "png", clip })).data;
  return ev(`(async () => { const b = await createImageBitmap(await (await fetch("data:image/png;base64,${png}")).blob());
    const c = new OffscreenCanvas(b.width, b.height).getContext("2d"); c.drawImage(b, 0, 0);
    const d = c.getImageData(0, 0, b.width, b.height).data, seen = new Set();
    for (let i = 0; i < d.length; i += 4 * 7) seen.add(d[i] << 16 | d[i + 1] << 8 | d[i + 2]);
    return seen.size; })()`);
};
let n = 0;
for (let i = 0; i < 20 && n < 8; i++) { await sleep(500); n = await colours(); }
check("the desktop's picture is there", n >= 8, `${n} colours in ${await ev("(c => c.width + 'x' + c.height)(document.getElementById('canvas'))")}`);
await sleep(5000);
check("the session holds", await ev("document.body.classList.contains('session')"));
await shot(join(out, "webtransport-session.png"));
await stop();
