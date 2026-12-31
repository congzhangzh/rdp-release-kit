"""What must be safe: wrong keys, used and old links, a removed browser, another hub, another page (bed.py)."""
from bed import *
# the code and the address line
l1=link(); time.sleep(2.5); r=ask("open",link=l1); ok("the link's code leaves the address line",r["url"].endswith("fs=0") and "code" not in r["url"],r)
r=ask("click",id="hubNotNow"); r=ask("hash",link=l1); ok("also in a tab that already shows the page, and it asks to join","code" not in r["url"] and r["join"],r)
ok("no step back leads to the code",ask("history")["same"])
r=ask("click",id="hubJoin",until="hub-"+ID); ok("joined, both computers in the list","office" in r["text"] and "other" in r["text"],r)
# a hub that lies: only its real IDs and names count, and an address of a hub never leads elsewhere
ID2=open(f"{T}/pc2/hub",encoding="utf-8").read().split()[1]; SPACED=lambda i: f"{i[:3]} {i[3:6]} {i[6:]}"
for bad_id in ("relay.example/","constructor","0"+ID2[1:],ID2+"0"):
    r=ask("lied",pairs=[[ID2,bad_id]],until="hub-"+ID); ok(f"a hub lists the ID {bad_id}: not shown","office" in r["text"] and "other" not in r["text"],r)
r=ask("lied",pairs=[["other","<b>x"]],until="hub-"+ID); ok("nor a name that is none","office" in r["text"] and ID2[:3] not in r["text"],r)
ask("open",link="")
for a in ("relay.example/.hub:3388","482913007.hub.hub","wss://relay.example/.hub:3388/","48291300.hub",".HUB:3388"):
    r=ask("dial",host=a); ok(f"typed by hand as the gateway, {a}: refused, nothing opened",r["went"]==[] and "names no computer of a hub" in r["status"],r)
for a in ("relay.example/.hub:3388",ID+".hub:3388"): r=ask("dial",server=a); ok(f"as the server, {a.replace(ID,'a real ID')}: the same",r["went"]==[] and "names no computer of a hub" in r["status"],r)
r=ask("dial",host="relay.example:3388"); ok("(and an ordinary gateway is dialled: the check above sees it)",any("relay.example" in x for x in r["went"]),r)
r=ask("open",link="",until="hub-"+ID); r=ask("seals",key=keys["pc"]); ok("no seal without a whole key, only the question for one",r["made"]==[False,False,False,True,True],r)
# a known name that leads to another computer now
ask("trust",id=ID,key=keys["pc"]); ask("trust",id=ID2,key=keys["pc2"]); r=ask("click",id="hub-"+ID); ok("a pick remembers which computer the name led to","another computer" not in r["text"],r)
swap=[["office","other"],["other","office"]]
r=ask("lied",pairs=swap,until="hub-"+ID2); r=ask("click",id="hub-"+ID2,until="hubMovedNo"); ok("the name leads to another one now: said, both IDs, No has the focus",all(x in r["text"] for x in ("office is another computer than last time",SPACED(ID),SPACED(ID2))) and r["focus"]=="hubMovedNo",r)
r=ask("enter"); ok("Enter alone is No: the list again","Your computers" in r["text"] and "another computer" not in r["text"],r)
r=ask("click",id="hub-"+ID2,until="hubMovedYes"); r=ask("click",id="hubMovedYes"); f=ask("form"); ok("Connect all the same: that one",f["way"]==ID2+".hub:3388",(r,f))
r=ask("click",id="hub-"+ID2); ok("and it is not asked again","another computer" not in r["text"],r)
ask("forgetKeys"); r=ask("open",link="",until="hub-"+ID)
r=ask("hash",link=l1); r=ask("click",id="hubJoin",says=True); ok("a used link says so","already used" in r["says"],r)
f=[x for x in os.listdir(f"{T}/hub")]; l2=link(); old=[p for p in f if "code" in p or "invite" in p]
p=f"{T}/hub/codes"; s=open(p,encoding="utf-8").read(); open(p,"w",encoding="utf-8").write(re.sub(r"\b1[789]\d{8}\b",lambda m:str(int(m[0])-3600),s))
r=ask("hash",link=l2); r=ask("click",id="hubJoin",says=True); ok("an old link says so","too old" in r["says"],(r,old))
r=ask("hash",link=l2[:-96]+"0"*32+l2[-64:]); r=ask("click",id="hubJoin",says=True); ok("an unknown link says so","doesn't know this link" in r["says"],r)
# the computer's key: No is the default
r=ask("click",id="hub-"+ID,until="hubKeyNo"); ok("the first time: its key is shown, No has the focus",keys["pc"] in r["text"] and r["focus"]=="hubKeyNo",r)
r=ask("enter"); ok("Enter alone is No: the list again, nothing remembered, nothing sent","Your computers" in r["text"] and r["known"]=={} and got==[],(r,got))
SECRET="Cookie: mstshash=verysecretname\r\n"
r=ask("session",id=ID,send=SECRET); ok("no session without a known key",not r["open"] and got==[],(r,got))
ask("trust",id=ID,key=keys["pc2"]); r=ask("session",id=ID,send=SECRET); ok("another key than the known one: refused, said, nothing sent",not r["open"] and "has another key" in r["says"] and got==[],(r,got))
ask("trust",id=ID,key=keys["pc"]); r=ask("session",id=ID,send=SECRET,keep=True); ok("the right key: the session runs",r["open"] and r["back"]=="echo:"+SECRET and got==[("office",SECRET.encode())],(r,got))
# removed while the session runs
me=ask("me")["id"]; t=time.monotonic(); do(HUB,"remove",f"{T}/hub",me); r=ask("ended"); ms=1000*(time.monotonic()-t)
ok(f"removed: the session ended and it was said, {ms:.0f} ms after the command (said {r.get('later')} ms after the end)",r["closed"] and "was removed" in r["says"] and ms<3000,r); ok("and its key is forgotten here",not r["joined"],r)
# removed while the page is closed (the hub reads its list about once a second, and within two: a visit before that still gets the old one)
r=ask("hash",link=link()); r=ask("click",id="hubJoin",until="hub-"+ID); do(HUB,"remove",f"{T}/hub",ask("me")["id"]); time.sleep(2.5); r=ask("open",link="",says=True); ok("removed while away: said at the next visit","was removed" in r["says"] and not r["joined"],r)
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
