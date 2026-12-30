#!/usr/bin/python3
# 记录每次睡眠/唤醒/失败到 ~/Documents/睡眠记录.txt
import os, re, subprocess, datetime

OUT = os.path.expanduser("~/Library/Logs/sleeplog/睡眠记录.txt")
STATE = os.path.expanduser("~/Library/Scripts/sleeplog/state.txt")
KEEP = ("Sleep", "Wake", "DarkWake", "Failure")

def pmset_log():
    try:
        return subprocess.run(["pmset", "-g", "log"], capture_output=True, text=True, timeout=60).stdout
    except Exception:
        return ""

def parse(text):
    rows = []
    for line in text.splitlines():
        if "\t" not in line:
            continue
        left, msg = line.split("\t", 1)
        parts = left.split()
        if len(parts) < 4:
            continue
        ts = " ".join(parts[0:2])
        kind = parts[3]
        if kind not in KEEP:
            continue
        msg = msg.strip()
        if kind == "Sleep" and "Entering Sleep state" not in msg:
            continue
        if kind in ("Wake", "DarkWake") and not msg.startswith(("Wake from", "DarkWake from")):
            continue
        if kind == "Failure" and "Failure" not in msg:
            continue
        rows.append((ts, kind, msg))
    return rows

def main():
    rows = parse(pmset_log())
    if not rows:
        return
    boot = subprocess.run(["sysctl", "-n", "kern.boottime"], capture_output=True, text=True).stdout.strip()
    last = ""
    if os.path.exists(STATE):
        last = open(STATE, encoding="utf-8").read().strip()

    keys = [f"{ts}|{kind}|{msg}" for ts, kind, msg in rows]
    if last and last in keys:
        idx = keys.index(last)
        new = rows[idx + 1:]
    elif last:
        last_ts = last.split("|")[0]
        new = [r for r in rows if r[0] > last_ts]
    else:
        new = rows

    if not new and not os.path.exists(OUT):
        new = rows[-5:]

    if not new:
        return

    header_needed = not os.path.exists(OUT)
    with open(OUT, "a", encoding="utf-8") as f:
        if header_needed:
            f.write(f"===== 睡眠记录开始 {datetime.datetime.now():%Y-%m-%d %H:%M:%S} =====\n")
            f.write(f"启动时刻: {boot}\n\n")
        for ts, kind, msg in new:
            f.write(f"{ts}  {kind:<9} {msg}\n")
    open(STATE, "w", encoding="utf-8").write(keys[-1])

if __name__ == "__main__":
    main()
