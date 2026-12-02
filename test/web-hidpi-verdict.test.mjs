// test/web-hidpi-verdict.mjs on lines copied from real runs (node web-hidpi-verdict.test.mjs).
import assert from "node:assert/strict";
import { verdict } from "./web-hidpi-verdict.mjs";

const checks = (v) => v.filter((x) => !x.info);
const infos = (v) => v.filter((x) => x.info);

// kit mac-host-test job 143427509007 (FreeRDP 20261202.7, the Mac shadow server, WLOG_LEVEL=DEBUG)
const macPage = [
  "[page] FreeRDP Web 20261201.2",
  "[page] sdl-freerdp /v:127.0.0.1:3390 /u:*** /p:*** /cert:ignore /size:2322x1472 /dynamic-resolution /gfx /sound +clipboard +auto-reconnect /scale-desktop:200",
  "[11:47:27:397] [42:01ce38a8] [INFO][com.freerdp.channels.drdynvc.client] - [dvcman_load_addin]: Loading Dynamic Virtual Channel disp",
];
const macServer = [
  "[11:47:27:244] [11770:6f31f001] [INFO][com.freerdp.client.shadow] - [shadow_client_post_connect]: Client from 127.0.0.1 is activated (2322x1472@32)",
  "[11:47:27:253] [11770:6f31f001] [INFO][com.freerdp.client.shadow] - [shadow_send_desktop_resize]: Client 127.0.0.1 resize requested (1600x900@32)",
].join("\n");

// the connect: no layout line, the page's /size is the ask; the server keeps 1600x900
let v = verdict({ page: macPage, server: macServer, step: 0, want: [2322, 1472] });
assert.deepEqual(checks(v).map((c) => c.ok), [true], JSON.stringify(v));
assert.match(checks(v)[0].detail, /\/size:2322x1472/);
assert.match(infos(v)[0].info, /keeps its own size 1600x900/);
// a resize: nothing to read, and nothing failed
v = verdict({ page: [], server: macServer, step: 1, want: [1922, 1232] });
assert.equal(checks(v).length, 0, JSON.stringify(v));
// the connect asked for twice the size (FreeRDP Web 20261202.1): still a failure
v = verdict({ page: [macPage[0], macPage[1].replace("2322x1472", "4644x2944")], server: macServer, step: 0, want: [2322, 1472] });
assert.deepEqual(checks(v).map((c) => c.ok), [false]);

// a server with display control that took the client's size (shadow on Linux, no DEBUG): its
// "resize requested" is the client's size, so it is no fixed server: the checks run and fail
const disp = "[INFO][com.freerdp.client.shadow] - [shadow_send_desktop_resize]: Client 127.0.0.1 resize requested (2322x1472@32)";
v = verdict({ page: macPage, server: disp, step: 0, want: [2322, 1472] });
assert.deepEqual(checks(v).map((c) => [c.ok, c.detail]), [[false, "no HiDPI line"], [false, "no monitor layout in its log (WLOG_LEVEL=DEBUG?)"]]);

// FreeRDP Web of 8c48528da against xrdp (local run, no SERVER_LOG): the client's lines
const xrdp = ["[04:06:02:988] [42:014b57c8] [INFO][com.freerdp.client.SDL] - [sendLayout]: HiDPI: 1 pixels (display 2x, 2322x1472 -> desktop 200/180)"];
v = verdict({ page: xrdp, server: null, step: 0, want: [2322, 1472] });
assert.deepEqual(checks(v).map((c) => c.ok), [true]);
assert.match(infos(v)[0].info, /no SERVER_LOG/);
// the same without the line and without SERVER_LOG: a failure, as before
v = verdict({ page: [], server: null, step: 1, want: [1922, 1232] });
assert.deepEqual(checks(v).map((c) => c.ok), [false]);
// a monitor layout in the server's log is read, a wrong one fails
const layout = (w, h) => `[DEBUG][com.freerdp.server.shadow] - [x]: 0 : Flags: 0x00000001 Left/Top: (0,0) W/H=${w}x${h})`;
v = verdict({ page: xrdp, server: layout(2322, 1472), step: 0, want: [2322, 1472] });
assert.deepEqual(checks(v).map((c) => c.ok), [true, true]);
v = verdict({ page: xrdp, server: layout(4644, 2944), step: 0, want: [2322, 1472] });
assert.deepEqual(checks(v).map((c) => c.ok), [true, false]);
console.log("web-hidpi-verdict: 10 cases passed");
