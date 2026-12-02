// What test/web-hidpi.mjs checks of one step's logs: the client's ask and the server's monitor 0.
// A server that keeps its own size (the Mac shadow server: a fixed screen, no display control)
// logs "resize requested (WxH@" at that size, never the client's, and no monitor layout: no
// layout is sent after a resize and there is none to read on either side; the connect's ask is
// then the page's /size. Kit mac-host-test job 143427509007 (FreeRDP 20261202.7): 1600x900 kept,
// 0 layouts, 5 of 11 checks "no HiDPI line" / "no monitor layout".
//   verdict({ page, server, step, want }) -> [{ name, ok, detail } | { info }]
//   page: the page's console lines for this step (the first step: all of them); server: the
//   server's wlog since the connect, or null without SERVER_LOG; want: [w, h], the CSS size x 2.
const HIDPI = /HiDPI: \d+ (\S+) \(display ([\d.]+)x, (\d+)x(\d+) -> desktop (\d+)\/(\d+)\)/;
const MONITOR = /\b0 : Flags: 0x[0-9A-Fa-f]+ Left\/Top: \(-?\d+,-?\d+\) W\/H=(\d+)x(\d+)\)/g;
const KEPT = /resize requested \((\d+)x(\d+)@/g;
const SIZE = /^\[page\] sdl-freerdp .*\/size:(\d+)x(\d+)/;

export function verdict({ page, server, step, want }) {
  const near = ([w, h]) => Math.abs(w - want[0]) <= 2 && Math.abs(h - want[1]) <= 2;  // even sizes
  const out = [];
  const l = page.map((t) => t.match(HIDPI)).filter(Boolean).at(-1);
  const monitors = server === null ? [] : [...server.matchAll(MONITOR)];
  const last = server === null ? null : [...server.matchAll(KEPT)].at(-1);
  const kept = !monitors.length && last && !near([+last[1], +last[2]]) ? last : null;
  const ask = "the client asks for every pixel at 200 %, twice the canvas's CSS size";
  if (l || !kept) {
    out.push({ name: ask, ok: !!l && l[1] === "pixels" && l[2] === "2" && l[5] === "200" && near([+l[3], +l[4]]),
      detail: l ? `"${l[0]}", want ${want.join("x")}` : "no HiDPI line" });
  } else if (step === 0) {
    const s = page.map((t) => t.match(SIZE)).filter(Boolean).at(-1);
    out.push({ name: "the client connects with every pixel at 200 %, twice the canvas's CSS size",
      ok: !!s && near([+s[1], +s[2]]), detail: s ? `/size:${s[1]}x${s[2]}, want ${want.join("x")}` : "no /size on the page's command line" });
  }
  if (kept) {
    out.push({ info: `the server keeps its own size ${kept[1]}x${kept[2]} (no display control): no layout to read on either side` });
  } else if (server !== null) {
    const got = monitors.at(-1);
    out.push({ name: "the server's monitor 0 is that size", ok: !!got && near([+got[1], +got[2]]),
      detail: got ? `server ${got[1]}x${got[2]}, want ${want.join("x")}` : "no monitor layout in its log (WLOG_LEVEL=DEBUG?)" });
  } else if (step === 0) out.push({ info: "no SERVER_LOG: the server's side is not checked" });
  return out;
}
