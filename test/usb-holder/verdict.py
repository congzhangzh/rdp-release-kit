#!/usr/bin/env python3
"""The verdict of a run: verdict.py <result.json>. Exit 0 green, 1 red, 2 void.

The rules, set before the run:
- red:   a gate round of the next server broke a limit, or any round of it had the disk in two ports
- void:  no dead QUIC round of the released server (the control) had the disk in two ports, no dead QUIC
         round of the next server met the old session, or a gate round is void or went over the wrong
         transport
- TCP:   a dead session is gone by itself after about 10 s. When no dead TCP round of the released server
         had the disk in two ports, the dead TCP rounds of the next server are information
- information, no gate: the released server's other rounds, FAT, a killed app
"""
import json
import sys

rounds = json.load(open(sys.argv[1], encoding="utf-8"))


def way(r):
    return r["round"].split("-", 1)[1].rsplit("-", 1)[0]  # released+sesman-dead-quic-1 -> dead-quic


def run(r):
    return "void" not in r


def right(r):
    return ("quic" in way(r)) == (r["over"] == "QUIC")


def of(server, *ways):
    """The rounds of a server, alone and through its session manager"""
    return [r for r in rounds if r["round"].split("-", 1)[0].split("+")[0] == server and (not ways or way(r) in ways)]


def names(some):
    return [r["round"] for r in some]


def twice(some):
    return [r for r in some if run(r) and r["ports_in_use_together_s"] > 0]


for r in rounds:
    head = f"{r['round']} | server {r.get('server')} app {r.get('app')} |"
    if not run(r):
        print(head, "VOID:", r["void"])
        continue
    print(head, f"together {r['ports_in_use_together_s']} s, old end to kernel {r['old_end_to_kernel_disconnect']} s, disk back {r['start_to_disk_again']} s,",
          f"bad files {len(r['bad_files'])} of {r['files']}, file system check {r['fsck']}, over {r['over']}, old one ended by \"{r['old_ended_by']}\",",
          "met by the new one" if r["new_met_old"] else "NOT met: the guard wasn't needed")

quic = twice(r for r in of("released", "dead-quic") if run(r) and right(r))
tcp = twice(r for r in of("released", "dead-tcp") if run(r) and right(r))
print(f"control, QUIC: the disk in two ports in {len(quic)} of {len(of('released', 'dead-quic'))} rounds")
print(f"control, TCP: the disk in two ports in {len(tcp)} of {len(of('released', 'dead-tcp'))} rounds" + ("" if tcp else ": not shown, the old session is gone by itself; TCP is information"))

told = [r for r in of("next") if way(r).endswith("-fat") or way(r).startswith("kill-") or (way(r) == "dead-tcp" and not tcp)]
gate = [r for r in of("next") if r not in told]
for r in told:
    print("information:", r["round"], "| broken limits:", r.get("fails", r.get("void")), "|", r.get("fsck_says", ""))
lost = names(r for r in told if way(r).endswith("-fat") and r.get("bad_files"))
if lost:
    print("LOOK AT ONCE: files confirmed before the cut are missing or changed on FAT with the next server:", lost)

met = [r for r in gate if run(r) and r["new_met_old"]]
print(f"the guard was needed in {len(met)} of {len(gate)} gate rounds of the next server:", names(met))
sesman = [r for r in gate if r["round"].startswith("next+sesman")]
if sesman and not any(r in met and way(r).startswith("dead-") for r in sesman):
    print("NOT SHOWN: the guard through the session manager (its dead round didn't meet the old session)")

red = [f"{r['round']}: {', '.join(r['fails'])}" for r in gate if run(r) and r["fails"]]
red += [f"{r['round']}: plugged in twice" for r in twice(told)]
void = []
if not quic:
    void.append("the control did not show the fault over QUIC")
if not any(way(r) == "dead-quic" for r in met):
    void.append("no dead QUIC round of the next server met the old session")
void += [f"{r['round']}: {r['void']}" for r in gate if not run(r)] + [f"{r['round']}: over {r['over']}" for r in gate if run(r) and not right(r)]
if red:
    print("RED", red)
elif void:
    print("VOID", void)
else:
    print("GREEN")
sys.exit(1 if red else 2 if void else 0)
