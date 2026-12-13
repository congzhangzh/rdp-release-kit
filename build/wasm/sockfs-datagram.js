// The web client's UDP sockets (RDP-UDP, MS-RDPEUDP), linked into sdl-freerdp.js with --post-js
// by build/build-wasm-client.sh. Emscripten's SOCKFS (src/lib/libsockfs.js, 6.0.13) opens a UDP
// socket exactly as it opens a TCP one, as a WebSocket to ws://host:port, so a page could not tell
// them apart. Changes 1-3 are for datagram sockets only (SOCK_DGRAM = 2); 4 names a TCP one:
//
// 1. Opt-in. A datagram socket gets a peer only when the page says it carries UDP:
//    createFreeRDP({ websocket: { udp: true }, ... }) (the installed app, with Direct Sockets).
//    Otherwise its connect() fails with EHOSTUNREACH and FreeRDP stays on TCP: a page that sends
//    every WebSocket through a gateway must never get datagrams to the server's TCP port.
// 2. The flag. While SOCKFS builds a peer (createPeer, on the main thread: under PTHREADS every
//    syscall is proxied there, libcore.js), globalThis.freerdpSockfsPeer is
//    { type: "dgram" | "stream", addr, port }, then null again. The page's window.WebSocket reads
//    it in its constructor and opens a UDPSocket for "dgram": one message = one datagram.
// 3. poll(). SOCKFS reports a connectionless socket as always readable, so FreeRDP's UDP thread
//    (rdpemt.c emt_wait_readable) would never wait: poll() returns at once, recv() says EAGAIN,
//    again, each a round trip to the main thread. Here a datagram socket is readable only with a
//    datagram queued (SOCKFS's 'message' event wakes a waiting poll()), or once its peer closed,
//    when recv() then fails with ENOTCONN (not a transient error for FreeRDP, which gives the
//    UDP connection up and keeps TCP).
//
// 4. The transport's name. FreeRDP names the connection in its stats line (rdpMetrics::Transport,
//    transport.c) by asking Module.freerdpSocketName(fd) once the socket is open: the name the
//    page's socket object gives itself in its freerdpTransport property ("TCP" for the installed
//    app's Direct Sockets, "WebTransport (QUIC)"), or "" for a WebSocket (FreeRDP then says
//    "WebSocket", as it does with an older page).
//
// The client also says which transports it has, as Module.freerdpTransports on the module object
// createFreeRDP() resolves to (MODULARIZE: there is no global Module): the page passes
// /multitransport:udp only to a client with RDP-UDP (without it, /multitransport is a plain switch
// and :udp fails the command line). The build links this file only into a client built
// WITH_RDPEUDP (build-wasm-client.sh checks both); quic becomes true with WITH_QUIC. mode: the client
// takes /transport:auto|quic|tcp+udp|tcp (FreeRDP release-20261213.1 on): the page then passes the
// mode the user chose instead of /multitransport:udp, and a forced TCP + RDP-UDP needs it.
(function () {
  if (typeof Module !== "undefined") Module.freerdpTransports = { rdpeudp: true, quic: false, mode: true };
  if (typeof SOCKFS === "undefined" || !SOCKFS.websocket_sock_ops) return;
  const DGRAM = 2;
  const POLLIN = 1, POLLOUT = 4, POLLERR = 8, POLLHUP = 16, POLLRDNORM = 64;
  const EHOSTUNREACH = 23, ENOTCONN = 53;
  const ops = SOCKFS.websocket_sock_ops;
  const createPeer = ops.createPeer, poll = ops.poll, recvmsg = ops.recvmsg;

  const pageHasUdp = () =>
    !!((SOCKFS.websocketArgs && SOCKFS.websocketArgs.udp) ||
       (typeof Module !== "undefined" && Module.websocket && Module.websocket.udp));
  const peerClosed = (sock) => {
    const peer = ops.getPeer(sock, sock.daddr, sock.dport);
    return !!peer && (peer.socket.readyState === peer.socket.CLOSING ||
                      peer.socket.readyState === peer.socket.CLOSED);
  };

  Module.freerdpSocketName = (fd) => {
    const sock = FS.getStream(fd)?.node?.sock;
    if (!sock) return "";
    const peer = ops.getPeer(sock, sock.daddr, sock.dport);
    const name = peer && peer.socket && peer.socket.freerdpTransport;
    return typeof name === "string" ? name : "";
  };

  ops.createPeer = function (sock, addr, port) {
    const dgram = sock.type === DGRAM;
    // a peer for an accepted WebSocket (addr is the socket object) is never a datagram one
    if (dgram && typeof addr !== "object" && !pageHasUdp())
      throw new FS.ErrnoError(EHOSTUNREACH);
    globalThis.freerdpSockfsPeer = { type: dgram ? "dgram" : "stream", addr, port };
    try {
      return createPeer.apply(this, arguments);
    } finally {
      globalThis.freerdpSockfsPeer = null;
    }
  };

  ops.poll = function (sock) {
    if (sock.type !== DGRAM) return poll.apply(this, arguments);
    let mask = POLLOUT;
    if (sock.error) mask |= POLLERR;
    if (sock.recv_queue.length) mask |= POLLIN | POLLRDNORM;
    else if (peerClosed(sock)) mask |= POLLIN | POLLHUP;
    return mask;
  };

  ops.recvmsg = function (sock) {
    if (sock.type === DGRAM && !sock.recv_queue.length && peerClosed(sock))
      throw new FS.ErrnoError(ENOTCONN);
    return recvmsg.apply(this, arguments);
  };
})();
