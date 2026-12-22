#!/usr/bin/env python3
"""The verdict of a run: verdict.py <result.json>. Exit 0 green, 1 red, 2 void.

The rules, set before the run (the second one: 2026-12-22, after run 51179475230, whose result stays red):
- red:   a gate round of the next server broke a limit, or any round of it had the disk in two ports or
         plugged it into a port whose old disk Linux still knew
- void:  no dead QUIC round of the released server (the control) had the disk in two ports, no dead QUIC
         round of the next server met the old session, or a gate round is void or went over the wrong
         transport; a slow or hand round of the next server whose case did not come up in three attempts
         (the kernel busy with the old disk while the new session has the stick; the attempts before the
         last one are shown and count for nothing, a broken limit is never done again); no slow round of the server before the port rule ("before") plugged into such a port: then
         the reading of the kernel's source is wrong, or the round does not make the case
- TCP:   a dead session is gone by itself after about 10 s. When no dead TCP round of the released server
         had the disk in two ports, the dead TCP rounds of the next server are information
- FAT:   a gate for the files confirmed before the cut and for the ports; what fsck.fat says is
         information (FAT keeps no journal: the mark of the cut stays, so may the file being written)
- information, no gate: the other rounds of the released server and of "before", a killed app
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
    if r.get("done_again"):
        head += " MISSED (its case did not come up, done again):"
    print(head, f"together {r['ports_in_use_together_s']} s, old end to kernel {r['old_end_to_kernel_disconnect']} s, disk back {r['start_to_disk_again']} s,",
          f"bad files {len(r['bad_files'])} of {r['files']}, file system check {r['fsck']}, over {r['over']}, old one ended by \"{r['old_ended_by']}\",",
          *([f"PLUGGED INTO THE OLD DISK'S PORT, {r['files_written_through_the_old_disk_after_that']} files written through the old disk after that,"] if r.get("plugged_into_occupied_port") else []),
          f"port {r.get('old_port')} then {r.get('new_port')},", "met by the new one" if r["new_met_old"] else "NOT met: the guard wasn't needed")

quic = twice(r for r in of("released", "dead-quic") if run(r) and right(r))
tcp = twice(r for r in of("released", "dead-tcp") if run(r) and right(r))
print(f"control, QUIC: the disk in two ports in {len(quic)} of {len(of('released', 'dead-quic'))} rounds")
print(f"control, TCP: the disk in two ports in {len(tcp)} of {len(of('released', 'dead-tcp'))} rounds" + ("" if tcp else ": not shown, the old session is gone by itself; TCP is information"))

slow = [r for r in rounds if way(r).startswith(("slow-", "hand-"))]
taken = [r for r in slow if r in of("before") and run(r) and r["plugged_into_occupied_port"]]
if of("before"):
    print(f"control, the server before the port rule: plugged into the old disk's port in {len(taken)} of {len(of('before'))} rounds,",
          f"the old disk worked again over the new connection in {len([r for r in taken if r['files_written_through_the_old_disk_after_that']])}")

told = [r for r in of("next") if way(r).startswith("kill-") or (way(r) == "dead-tcp" and not tcp)]
gate = [r for r in of("next") if r not in told and not (r.get("done_again") and not r["fails"])]
for r in told:
    print("information:", r["round"], "| broken limits:", r.get("fails", r.get("void")), "|", r.get("fsck_says", ""))
for r in of("next"):
    if "-fat" in way(r) and run(r):
        print("FAT:", r["round"], "| confirmed files missing or changed:", r["bad_files"], "| fsck.fat:", r.get("fsck_says"))

met = [r for r in gate if run(r) and r["new_met_old"]]
print(f"the guard was needed in {len(met)} of {len(gate)} gate rounds of the next server:", names(met))
sesman = [r for r in gate if r["round"].startswith("next+sesman")]
if sesman and not any(r in met and way(r).startswith("dead-") for r in sesman):
    print("NOT SHOWN: the guard through the session manager (its dead round didn't meet the old session)")

red = [f"{r['round']}: {', '.join(r['fails'])}" for r in gate if run(r) and r["fails"]]
red += [f"{r['round']}: plugged in twice" for r in twice(told)]
red += [f"{r['round']}: plugged into the old disk's port" for r in told if run(r) and r["plugged_into_occupied_port"]]
void = []
if not quic:
    void.append("the control did not show the fault over QUIC")
if not any(way(r) == "dead-quic" for r in met):
    void.append("no dead QUIC round of the next server met the old session")
if any(r in of("next") for r in slow) and not taken:
    void.append("the server before the port rule did not plug into the old disk's port: the case is not shown")
void += [f"{r['round']}: its case did not come up: the kernel was not busy with the old disk when the new session had the stick" for r in slow if r in gate and run(r) and not r["slow_met"]]
void += [f"{r['round']}: {r['void']}" for r in gate if not run(r)] + [f"{r['round']}: over {r['over']}" for r in gate if run(r) and not right(r)]
if red:
    print("RED", red)
elif void:
    print("VOID", void)
else:
    print("GREEN")
sys.exit(1 if red else 2 if void else 0)
