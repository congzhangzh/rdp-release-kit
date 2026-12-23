#!/usr/bin/env python3
"""old-rule.py <quic.c>: puts the rule of before back (asked once per pass, before the socket is read), and leaves the test's stopping places in"""
import sys
from pathlib import Path

p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")


def r(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)


r("		c->lastRx = e->lastMark;\n", "		c->lastRx = quic_now_with_sleep();\n")
r("		int n = 0;\n		quic_client_mark(e);\n", "		int n = 0;\n")
r("		quic_client_test_freeze(e, QUIC_FREEZE_BEFORE_READ);\n", "		if (e->lastMark != 0)\n			quic_client_mark(e);\n		quic_client_test_freeze(e, QUIC_FREEZE_BEFORE_READ);\n")
r("		timeout = quic_engine_service(e);\n", "		timeout = quic_engine_service(e);\n		e->lastMark = quic_now_with_sleep();\n")
p.write_text(s, encoding="utf-8")
