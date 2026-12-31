"""What must be safe: wrong keys, used and old links, a removed browser, another hub, another page (bed.py)."""
from bed import *
# the code and the address line
l1=link(); time.sleep(1.2); r=ask("open",link=l1); ok("the link's code leaves the address line",r["url"].endswith("fs=0") and "code" not in r["url"],r)
r=ask("click",id="hubNotNow"); r=ask("hash",link=l1); ok("also in a tab that already shows the page, and it asks to join","code" not in r["url"] and r["join"],r)
ok("no step back leads to the code",ask("history")["same"])
r=ask("click",id="hubJoin",until="hub-"+ID); ok("joined, both computers in the list","office" in r["text"] and "other" in r["text"],r)
r=ask("hash",link=l1); r=ask("click",id="hubJoin",says=True); ok("a used link says so","already used" in r["says"],r)
f=[x for x in os.listdir(f"{T}/hub")]; l2=link(); old=[p for p in f if "code" in p or "invite" in p]
p=f"{T}/hub/codes"; s=open(p,encoding="utf-8").read(); open(p,"w",encoding="utf-8").write(re.sub(r"\b1[789]\d{8}\b",lambda m:str(int(m[0])-3600),s))
r=ask("hash",link=l2); r=ask("click",id="hubJoin",says=True); ok("an old link says so","too old" in r["says"],(r,old))
r=ask("hash",link=l2[:-96]+"0"*32+l2[-64:]); r=ask("click",id="hubJoin",says=True); ok("an unknown link says so","doesn't know this link" in r["says"],r)
# the computer's key: No is the default
r=ask("click",id="hub-"+ID,until="hubKeyNo"); ok("the first time: its key is shown, No has the focus",keys["pc"] in r["text"] and r["focus"]=="hubKeyNo",r)
r=ask("press",key="Enter"); ok("Enter alone is No: nothing remembered, nothing sent",r["known"]=={} and got==[],(r,got))
SECRET="Cookie: mstshash=verysecretname\r\n"
r=ask("session",id=ID,send=SECRET); ok("no session without a known key",not r["open"] and got==[],(r,got))
ask("trust",id=ID,key=keys["pc2"]); r=ask("session",id=ID,send=SECRET); ok("another key than the known one: refused, said, nothing sent",not r["open"] and "has another key" in r["says"] and got==[],(r,got))
ask("trust",id=ID,key=keys["pc"]); r=ask("session",id=ID,send=SECRET,keep=True); ok("the right key: the session runs",r["open"] and r["back"]=="echo:"+SECRET and got==[("office",SECRET.encode())],(r,got))
# removed while the session runs
me=ask("me")["id"]; t=time.monotonic(); do(HUB,"remove",f"{T}/hub",me); r=ask("ended"); ms=1000*(time.monotonic()-t)
ok(f"removed: the session ended and it was said, {ms:.0f} ms after the command (said {r.get('later')} ms after the end)",r["closed"] and "was removed" in r["says"] and ms<3000,r); ok("and its key is forgotten here",not r["joined"],r)
# removed while the page is closed
r=ask("hash",link=link()); r=ask("click",id="hubJoin",until="hub-"+ID); do(HUB,"remove",f"{T}/hub",ask("me")["id"]); r=ask("open",link="",says=True); ok("removed while away: said at the next visit","was removed" in r["says"] and not r["joined"],r)
# not even a page or a stream too early
l4=link(); hs=re.search("hash=([0-9a-f]{64})",l4)[1]; hl=lambda: open(f"{OUT}/hub.log",encoding="utf-8").read()
r=ask("raw",hash=hs,streams=2); time.sleep(.4); ok("a stream before the key: the hub ends the line and logs why",r["ready"] and r["ended"] and "wanted a pipe before" in hl(),(r,hl()[-300:]))
r=ask("raw",hash=hs,streams=0,page="http://localhost:8199/index.html?fs=0"); time.sleep(.4); ok("a page at another address: refused, and the log says why",not r["ready"] and "another address than the invited" in hl(),(r,hl()[-300:]))
ask("open",link="")
# another hub with this certificate
r=ask("hash",link=link()); r=ask("click",id="hubJoin",until="hub-"+ID); l3=link(); h.terminate(); h.wait(5); shutil.copytree(f"{T}/hub/web",f"{T}/hub2/web"); link("hub2"); h2=hub("hub2"); time.sleep(.8)
r=ask("open",link="",says=True); ok("another hub's key: refused and said","not the hub that made the link" in r["says"],r); r=ask("hash",link=l3); r=ask("click",id="hubJoin",says=True)
ok("so with a new link: the code is not given to it","not the hub that made the link" in r["says"] and "wanted to join" not in open(f"{OUT}/hub2.log",encoding="utf-8").read(),(r,open(f"{OUT}/hub2.log",encoding="utf-8").read()[-300:])); h2.terminate(); h2.wait(5)
r=ask("click",id="hubNotNow",says=True); ok("no hub at all: said","doesn't answer" in r["says"],r)
w.stdin.write('{"cmd":"quit"}\n'); w.stdin.flush(); w.wait(9); [x.terminate() for x in pcs.values()]; raise SystemExit(done())
