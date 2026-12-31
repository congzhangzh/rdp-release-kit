"""The bed of the web page through a session hub: a hub, two computers behind it (their desktop servers only echo) and the
page in headless Chrome, all on 127.0.0.1. safe.py and whole.py are the checks:

    python3 <safe.py|whole.py> <freerdp-session-hub> <the built web client's folder> <out dir>

CHROME=<binary> picks the browser. One line per check, exits with the number of failed ones; the hub's and the
computers' logs are in the out dir. No real desktop here: linux-host-test and wasm-session.sh have those."""
import atexit,tempfile,subprocess as sp,os,socket,threading,time,re,shutil,json,sys
HERE=os.path.dirname(os.path.abspath(__file__)); HUB,PAGE,OUT=(os.path.abspath(x) for x in sys.argv[1:4]); T=tempfile.mkdtemp(prefix="web-hub.")
os.makedirs(OUT,exist_ok=True); atexit.register(shutil.rmtree,T,True); H=("127.0.0.1","3395"); O="http://127.0.0.1:8199"
for d in ("hub","hub2","pc","pc2"): os.makedirs(f"{T}/{d}")
do=lambda b,*a: (lambda r:(r.stdout+r.stderr).strip())(sp.run([b,*a],capture_output=True,encoding="utf-8",stdin=sp.DEVNULL))
bg=lambda n,*a: sp.Popen(a,stdout=open(f"{OUT}/{n}.log","a",encoding="utf-8"),stderr=sp.STDOUT,stdin=sp.DEVNULL)
got=[]
def serve(c,who):
    try:
        while True:
            d=c.recv(65536)
            if not d: return
            got.append((who,d)); c.sendall(b"echo:"+d)
    except OSError: pass
def listen(port,who):
    s=socket.create_server(("127.0.0.1",port))
    def run():
        while True: c,_=s.accept(); threading.Thread(target=serve,args=(c,who),daemon=True).start()
    threading.Thread(target=run,daemon=True).start()
listen(3388,"office"); listen(3389,"other")
def hub(d): p=bg(d,HUB,"hub",f"{T}/{d}",*H); time.sleep(.5); return p
do(HUB,"key",f"{T}/hub"); do(HUB,"key",f"{T}/hub2"); h=hub("hub"); keys={}
for d,name in (("pc","office"),("pc2","other")):
    r=do(HUB,"join",f"{T}/{d}",*H,"computer",name,do(HUB,"invite",f"{T}/hub","computer")); keys[d]=re.search(r"^key (\w{64})$",r,re.M)[1]
pcs={"pc":bg("pc",HUB,"computer",f"{T}/pc",*H,"127.0.0.1","3388"),"pc2":bg("pc2",HUB,"computer",f"{T}/pc2",*H,"127.0.0.1","3389")}
bg("http","python3","-m","http.server","8199","--bind","127.0.0.1","-d",PAGE); time.sleep(.6)
page=O+"/index.html?fs=0"
link=lambda d="hub": do(HUB,"invite",f"{T}/{d}","web","127.0.0.1:3395",page)[len(page):]
w=sp.Popen(["node",f"{HERE}/browser.mjs",OUT],stdin=sp.PIPE,stdout=sp.PIPE,encoding="utf-8",bufsize=1); bad=0
def ask(cmd,**k):
    w.stdin.write(json.dumps({"cmd":cmd,**k})+"\n"); w.stdin.flush()
    while True:
        l=w.stdout.readline()
        if not l: raise SystemExit("the browser's driver ended")
        if l.startswith("{"): return json.loads(l)
        print("  |",l.rstrip())
def ok(what,c,more=""):
    global bad; bad+=not c; print("ok  " if c else "FAIL",what,"" if c else f"<< {str(more)[:500]}",flush=True)
ID=open(f"{T}/pc/hub",encoding="utf-8").read().split()[1]
def done(): print(f"{bad} failed"); return min(bad,99)
