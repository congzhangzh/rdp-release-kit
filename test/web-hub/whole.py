"""The whole way: the door, one link, the second visit, restarts, leaving (bed.py)."""
from bed import *
log=lambda: open(f"{OUT}/hub.log",encoding="utf-8").read()
def h3():   # does the hub answer a browser's handshake at all?
    r=sp.run(["/usr/bin/openssl","s_client","-quic","-alpn","h3","-connect","127.0.0.1:3395"],capture_output=True,encoding="utf-8",errors="replace",input="",timeout=6); return "BEGIN CERTIFICATE" in r.stdout and "ALPN protocol: h3" in r.stdout
def door():
    try: return h3()
    except sp.TimeoutExpired: return False
devices=lambda: do(HUB,"devices",f"{T}/hub")
ok("before any invitation the door is closed",not door()); l=link(); time.sleep(1.2); print("     the link has",len(page+l),"characters")
ok("an invitation opens it",door() and "browsers may come from "+O in log(),log()[-300:])
r=ask("bare",link=l); ok("a browser without WebTransport is told before the code is used","no WebTransport" in r["says"] and " open browser" in open(f"{T}/hub/codes",encoding="utf-8").read(),r)
r=ask("open",link=l); r=ask("click",id="hubJoin",until="hub-"+ID); ok("joined with the same link","office" in r["text"],r)
ok("the hub's list calls it a browser",devices().count(" browser")==1,devices())
n=ask("hashes"); ok(f"it knows {n['n']} certificates, a year",n["n"]>=31,n)
ask("trust",id=ID,key=keys["pc"]); ask("click",id="hub-"+ID); f=ask("form"); ok("a click fills the form: its name, through the hub, and it stays so",f=={"name":"office","hint":"Through your hub","way":ID+".hub:3388","locked":True,"saved":"office","ssh":True},f)
r=ask("session",id=ID,send="one"); ok("a session",r["back"]=="echo:one",r)
r=ask("open",link="",until="hub-"+ID); ok("second visit: the list, no code, no question","office" in r["text"] and not r["join"],r); r=ask("session",id=ID,send="two"); ok("and a session",r["back"]=="echo:two",r)
for i in range(4): r=ask("open",link="",until="hub-"+ID); ok(f"visit {i+3}","office" in r["text"] and not r["error"],r)
# the computer restarts
pcs["pc"].kill(); pcs["pc"].wait(5); t=time.monotonic(); off=on=False
while time.monotonic()-t<34 and not off: r=ask("open",link="",until="hub-"+ID); off=re.search(r"office\n[\d ]+ · off",r["text"]) is not None
ok(f"the computer is gone: 'off' after {time.monotonic()-t:.1f} s",off,r); pcs["pc"]=bg("pc",HUB,"computer",f"{T}/pc",*H,"127.0.0.1","3388"); t=time.monotonic()
while time.monotonic()-t<14 and not on: r=ask("open",link="",until="hub-"+ID); on=re.search(r"office\n[\d ]+ · on",r["text"]) is not None
ok(f"it is back: 'on' after {time.monotonic()-t:.1f} s",on,r); r=ask("session",id=ID,send="three"); ok("a session, its key is still known",r["back"]=="echo:three",r)
# the hub restarts
h.terminate(); h.wait(5); h=hub("hub"); time.sleep(1.2); r=ask("open",link="",until="hub-"+ID); ok("the hub restarted: the browser comes back without a code","office" in r["text"],r)
# leaving
r=ask("click",id="hubLeave"); time.sleep(1.5); r=ask("state"); ok("left: forgotten here and at the hub",not r["joined"] and " browser" not in devices(),(r,devices()))
ok("the door stays while the hub can still say 'used'",door()); s=open(f"{T}/hub/codes",encoding="utf-8").read(); open(f"{T}/hub/codes","w",encoding="utf-8").write(re.sub(r"\b1[789]\d{8}\b",lambda m:str(int(m[0])-90000),s)); time.sleep(1.6)
ok("a day later, no browser on the list: closed again",not door() and "closed for browsers" in log(),log()[-300:])
ok("the desktop app's line is as before",do(HUB,"devices",f"{T}/hub").count("computer")==2)
w.stdin.write('{"cmd":"quit"}\n'); w.stdin.flush(); w.wait(9); [x.terminate() for x in [h,*pcs.values()]]; raise SystemExit(done())
