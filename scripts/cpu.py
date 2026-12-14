#!/usr/bin/env python3
"""Waybar custom module: CPU usage in the bar, the three processes using the most CPU in the
tooltip. Runs continuously and prints one JSON line every INTERVAL seconds.

Usage is measured over each interval from /proc (like top and btop), not ps's average since a
process started. The bar is % of the whole CPU; the tooltip is per thread like btop, so one
fully busy thread is 100 % and a multithreaded process can go above that.
"""
import json, os, time

INTERVAL = 3
TOP = 3
TICK = os.sysconf("SC_CLK_TCK")

def total():  # (busy, all) jiffies from the aggregate line of /proc/stat
    f = [int(x) for x in open("/proc/stat").readline().split()[1:]]
    idle = f[3] + f[4]  # idle + iowait
    return sum(f) - idle, sum(f)

def procs():  # pid -> (name, utime + stime jiffies)
    out = {}
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            s = open(f"/proc/{pid}/stat").read()
        except OSError:
            continue
        name = s[s.index("(") + 1 : s.rindex(")")]
        f = s[s.rindex(")") + 2 :].split()
        out[pid] = (name, int(f[11]) + int(f[12]))
    return out

prev_t, prev_p, prev_wall = total(), procs(), time.monotonic()
while True:
    time.sleep(INTERVAL)
    t, p, wall = total(), procs(), time.monotonic()
    busy, all_ = t[0] - prev_t[0], t[1] - prev_t[1]
    usage = round(100 * busy / all_) if all_ else 0
    # Per thread like btop: a process's jiffies over the interval's jiffies on one CPU.
    span = (wall - prev_wall) * TICK
    top = sorted(
        ((name, 100 * (j - prev_p[pid][1]) / span) for pid, (name, j) in p.items() if pid in prev_p),
        key=lambda x: -x[1],
    )[:TOP]
    tooltip = "\n".join(f"{name:<20} {pct:>6.1f} %" for name, pct in top)
    print(json.dumps({"text": f"{usage}%", "percentage": usage, "tooltip": tooltip}), flush=True)
    prev_t, prev_p, prev_wall = t, p, wall
