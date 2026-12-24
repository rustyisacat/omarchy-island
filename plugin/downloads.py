#!/usr/bin/python3
"""Prints one JSON line whenever a browser or Steam download starts, moves or ends."""
import json
import os
import re
import sys
import time
from pathlib import Path

HOME = Path.home()
DOWNLOADS = Path(sys.argv[1]) if len(sys.argv) > 1 else HOME / "Downloads"
STEAM = Path(sys.argv[2]) if len(sys.argv) > 2 else HOME / ".local/share/Steam"


def final_name(part):
    if part.endswith(".crdownload"):
        stem = part[: -len(".crdownload")]
        return None if stem.startswith("Unconfirmed") else stem
    stem = part[: -len(".part")]
    # Firefox puts a random tag before the extension: name.Ab3_xY9z.zip.part
    return re.sub(r"\.[A-Za-z0-9_-]{6,8}(\.[^.]+)$", r"\1", stem)


def browser():
    found = {}
    try:
        for f in DOWNLOADS.iterdir():
            if f.suffix in (".part", ".crdownload"):
                st = f.stat()
                if time.time() - st.st_mtime < 20:
                    found[f.name] = st.st_size
    except OSError:
        pass
    return found


def libraries():
    dirs = [STEAM]
    try:
        text = (STEAM / "steamapps/libraryfolders.vdf").read_text()
        dirs += [Path(p) for p in re.findall(r'"path"\s+"([^"]+)"', text)]
    except OSError:
        pass
    return {d.resolve() / "steamapps" for d in dirs}


def steam():
    for lib in libraries():
        for f in lib.glob("appmanifest_*.acf"):
            try:
                v = dict(re.findall(r'"(\w+)"\s+"([^"]*)"', f.read_text(errors="replace")))
                got, total = int(v.get("BytesDownloaded", 0)), int(v.get("BytesToDownload", 0))
                flags, age = int(v.get("StateFlags", 0)), time.time() - f.stat().st_mtime
            except (OSError, ValueError):
                continue
            # 0x100000 is "downloading"; a stale file means Steam has stopped.
            busy = bool(flags & 0x100000) and 0 < total and got < total and age < 120
            # A paused download also stops being busy, so finishing is its own test.
            installed = not flags & 0x100000 and (flags == 4 or 0 < total <= got)
            yield f.name, v.get("name", "Steam"), got, total, busy, installed


last, sizes, seen = None, {}, {}
while True:
    now = time.time()
    active, done = [], []
    current = browser()
    for part, size in current.items():
        then, before = sizes.get(part, (now, size))
        speed = (size - before) / (now - then) if now > then else 0
        sizes[part] = (now, size)
        active.append({"name": final_name(part) or "Download", "bytes": size, "speed": int(speed), "progress": -1})
    for part in list(sizes):
        if part not in current and not (DOWNLOADS / part).exists():
            name = final_name(part)
            sizes.pop(part)
            # A cancelled download leaves no finished file behind.
            try:
                if name and (DOWNLOADS / name).is_file() and (DOWNLOADS / name).stat().st_size > 0:
                    done.append(name)
            except OSError:
                pass
    for key, name, got, total, busy, installed in steam():
        if busy:
            active.append({"name": name, "bytes": got, "speed": 0, "progress": got / total})
            seen[key] = name
        elif installed and key in seen:
            done.append(seen.pop(key))
    line = json.dumps({"active": active, "done": done})
    if line != last or done:
        print(line, flush=True)
        last = line
    time.sleep(1.5)
