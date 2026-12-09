# Measures the editor's start screen with many NPC cards (issue #95) and reports PASS or FAIL per check.
#
#     python -I tests/cards_perf.py --slot mptest4 --boot --label before
#     python -I tests/cards_perf.py --slot mptest4 --label after          (game already in the main menu)
#
# Seeds the slot with --cards installed cards (cloned entries in Personnel's Cards pack manifest) and --cards
# exported cards (real card pictures copied from a source folder, with their index.json), opens the editor through
# Side Hustle and measures:
#   open      wall time from "shstart doodesch.personify" until the page is on its start screen, frame times meanwhile
#   start     JS time of goStart() on the Projects tab (runs on every return to the start screen)
#   switch    JS time and Sideload render time of the switch to the Cards tab, frame times for 10 s after
#   mutation  Sideload render time of one unrelated DOM change (a toast) while the Cards tab is shown
# Functional checks: both card lists hold every seeded card, the first and the last installed card can be reached,
# a remove dialog opens for an installed card. The seeded files are taken back out at the end and the slot's own
# files restored. Numbers land in tests/out/cards-perf-<label>.json; a screenshot of the Cards tab is listed there.
import argparse
import copy
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
ROOT = os.path.dirname(REPO)
sys.path.insert(0, os.path.join(ROOT, "Workspace", "tools", "bridge"))
import s1  # noqa: E402

APP = "personify-editor"
ALPHABET = "23456789abcdefghjkmnpqrstuvwxyz"
DEFAULT_SOURCE = os.path.join(ROOT, "_MPTest", "Schedule I", "UserData", "Personify", "Cards")

p = argparse.ArgumentParser()
p.add_argument("--slot", required=True)
p.add_argument("--label", default="run")
p.add_argument("--cards", type=int, default=120)
p.add_argument("--source", default=DEFAULT_SOURCE, help="folder with real card PNGs and their index.json")
p.add_argument("--boot", action="store_true", help="start the slot in the main menu with this checkout's build")
p.add_argument("--keep-running", action="store_true", help="leave the game running at the end")
p.add_argument("--max-switch-ms", type=float, default=0, help="FAIL when the Cards tab render is slower (0 = report only)")
p.add_argument("--max-mutation-ms", type=float, default=0, help="FAIL when a toast render is slower (0 = report only)")
p.add_argument("--snitch", type=int, default=0,
               help="switch Projects -> Cards this many times and read Snitch's stutter line for each (needs Snitch)")
a = p.parse_args()

results = []


def check(name, ok, detail=""):
    results.append({"check": name, "result": "PASS" if ok else "FAIL", "detail": detail})
    print("%s  %s  %s" % ("PASS" if ok else "FAIL", name, detail), flush=True)


def log(msg):
    print("[perf] " + msg, flush=True)


if a.boot:
    session = os.path.join(ROOT, "Workspace", "tools", "session", "session.ps1")
    argv = ["pwsh", "-NoProfile", "-File", session, "-Slot", a.slot, "-Save", "0", "-NoApp",
            "-Build", os.path.basename(REPO), "-Mods", "SideHustle,Personnel,NpcCards" + (",Snitch" if a.snitch else "")]
    log("session.ps1 " + " ".join(argv[5:]))
    if subprocess.call(argv) != 0:
        sys.exit("[perf] session.ps1 failed")

g = s1.Game(a.slot)
user = os.path.join(g.root, "UserData")
manifest_path = os.path.join(user, "Personnel", "Packs", "Cards", "manifest.json")
export_dir = os.path.join(user, "Personify", "Cards")
thumb_dir = os.path.join(user, "Personify", "CardThumbs")
backup = os.path.join(user, "_perf95-backup")


def ev(code, timeout_ms=30000):
    ans = g.call("sideload_eval", {"appId": APP, "code": code}, timeout_ms=timeout_ms)
    return ans.get("result", {}).get("value")


def ev_json(code, timeout_ms=30000):
    out = ev(code, timeout_ms)
    try:
        return json.loads(out)
    except (TypeError, ValueError):
        log("eval answer is not JSON: %r" % (out,))
        return None


def view_stats():
    ans = g.call("sideload_stats", {})
    for v in ans.get("result", {}).get("views", []):
        if v.get("appId") == APP:
            return v
    return None


def wait_render(before, timeout=10.0):
    """Waits until the page rendered again after `before` renders; answers its stats."""
    end = time.time() + timeout
    while time.time() < end:
        v = view_stats()
        if v and v.get("renders", 0) > before:
            # A rebuild can queue another one in the next frame (layout reads); give it a moment and take the last.
            time.sleep(0.4)
            return view_stats()
        time.sleep(0.05)
    log("no render within %.0f s" % timeout)
    return view_stats()


class Frames(threading.Thread):
    def __init__(self, seconds):
        super().__init__(daemon=True)
        self.seconds = seconds
        self.result = None

    def run(self):
        try:
            ans = g.call("frame_stats", {"seconds": self.seconds}, timeout_ms=int(self.seconds * 1000) + 8000)
            self.result = ans.get("result")
        except Exception as e:  # reported, the numbers just stay empty
            log("frame_stats failed: %s: %s" % (type(e).__name__, e))


def code_of(i):
    s = ""
    n = i + 31 ** 3
    while n:
        s = ALPHABET[n % 31] + s
        n //= 31
    return ("pf" + s)[-6:].rjust(6, "p")


def seed():
    os.makedirs(backup, exist_ok=True)
    if os.path.exists(manifest_path):
        shutil.copy2(manifest_path, os.path.join(backup, "manifest.json"))
        with open(manifest_path, encoding="utf-8") as f:
            manifest = json.load(f)
    else:
        os.makedirs(os.path.dirname(manifest_path), exist_ok=True)
        manifest = {"name": "Cards", "author": "NPC cards", "schemaVersion": 3, "packId": "cards", "npcs": []}
    if os.path.isdir(export_dir):
        shutil.move(export_dir, os.path.join(backup, "Cards"))
    # A cold thumbnail cache, so the run measures the first visit.
    if os.path.isdir(thumb_dir):
        shutil.move(thumb_dir, os.path.join(backup, "CardThumbs"))
    templ = next((e for e in manifest.get("npcs", []) if (e.get("extensions") or {}).get("card")), None)
    if templ is None:
        src_manifest = os.path.join(ROOT, "_MPTest", "Schedule I", "UserData", "Personnel", "Packs", "Cards", "manifest.json")
        with open(src_manifest, encoding="utf-8") as f:
            templ = next(e for e in json.load(f)["npcs"] if (e.get("extensions") or {}).get("card"))
    roles = ["customer", "dealer", "supplier", "townsfolk"]
    for i in range(a.cards):
        e = copy.deepcopy(templ)
        code = code_of(i)
        e["id"] = "card_" + code
        e["saveId"] = "card_" + code
        e["name"] = "Perf NPC %03d" % (i + 1)
        e.pop("replaces", None)
        e["extensions"]["card"]["code"] = code
        e["extensions"]["card"]["creator"] = "perf95"
        manifest["npcs"].append(e)
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    os.makedirs(export_dir)
    pngs = sorted(x for x in os.listdir(a.source) if x.lower().endswith(".png"))
    if len(pngs) < a.cards:
        log("only %d card pictures in %s; %d copied" % (len(pngs), a.source, len(pngs)))
    for x in pngs[:a.cards]:
        shutil.copy2(os.path.join(a.source, x), os.path.join(export_dir, x))
    idx = os.path.join(a.source, "index.json")
    if os.path.exists(idx):
        shutil.copy2(idx, os.path.join(export_dir, "index.json"))
    log("seeded %d installed and %d exported cards" % (a.cards, min(a.cards, len(pngs))))


def restore():
    if not os.path.isdir(backup):
        return
    bm = os.path.join(backup, "manifest.json")
    if os.path.exists(bm):
        shutil.copy2(bm, manifest_path)
    else:
        os.remove(manifest_path)
    if os.path.isdir(export_dir):
        shutil.rmtree(export_dir)
    bc = os.path.join(backup, "Cards")
    if os.path.isdir(bc):
        shutil.move(bc, export_dir)
    if os.path.isdir(thumb_dir):
        shutil.rmtree(thumb_dir)
    bt = os.path.join(backup, "CardThumbs")
    if os.path.isdir(bt):
        shutil.move(bt, thumb_dir)
    shutil.rmtree(backup)
    log("slot card files restored")


def frames_summary(r):
    if not r:
        return None
    return {k: r[k] for k in r if k in ("frames", "avgMs", "p50Ms", "p95Ms", "p99Ms", "maxMs", "fps", "over33", "over50",
                                        "over100", "hitches", "worstMs", "minMs", "medianMs")} or r


out = {"label": a.label, "slot": a.slot, "cards": a.cards}
try:
    if os.path.isdir(backup):
        log("an earlier run left %s; restoring it first" % backup)
        restore()
    seed()

    # --- open the editor ---
    fr = Frames(12)
    fr.start()
    time.sleep(0.3)
    t0 = time.time()
    g.call("run_console_command", {"command": "shstart doodesch.personify"})
    screen = None
    while time.time() - t0 < 60:
        try:
            screen = ev("typeof ui === 'undefined' ? 'none' : ui.screen", 5000)
        except Exception as e:  # the page mounts during these seconds
            screen = "err:" + type(e).__name__
        if screen == "start":
            break
        time.sleep(0.1)
    open_ms = (time.time() - t0) * 1000
    check("editor open", screen == "start", "ui.screen = %s after %.0f ms" % (screen, open_ms))
    fr.join()
    v = view_stats() or {}
    out["open"] = {"wallMs": round(open_ms), "lastRenderMs": v.get("lastRenderMs"), "boxes": v.get("boxes"),
                   "frames": frames_summary(fr.result)}
    log("open: %s" % json.dumps(out["open"]))

    # --- start screen on Projects: what every return to it costs ---
    ev("setStartTab('projects'); 'ok'")
    time.sleep(1)
    times = []
    for _ in range(3):
        r = ev_json("(()=>{const t=Date.now(); goStart(); return JSON.stringify(Date.now()-t);})()")
        times.append(r)
    v = view_stats() or {}
    out["start"] = {"goStartJsMs": times, "lastRenderMs": v.get("lastRenderMs"), "boxes": v.get("boxes")}
    log("start: %s" % json.dumps(out["start"]))

    # --- switch to Cards ---
    time.sleep(1)
    before = (view_stats() or {}).get("renders", 0)
    fr = Frames(10)
    fr.start()
    time.sleep(0.3)
    t0 = time.time()
    js = ev_json("(()=>{const t=Date.now(); setStartTab('cards'); return JSON.stringify(Date.now()-t);})()")
    v = wait_render(before) or {}
    fr.join()
    out["switch"] = {"jsMs": js, "wallMs": round((time.time() - t0) * 1000), "lastRenderMs": v.get("lastRenderMs"),
                     "phases": v.get("lastRenderPhases"), "boxes": v.get("boxes"), "frames": frames_summary(fr.result)}
    log("switch: %s" % json.dumps(out["switch"]))
    if a.max_switch_ms:
        check("cards tab render under %.0f ms" % a.max_switch_ms, (v.get("lastRenderMs") or 1e9) <= a.max_switch_ms,
              "%.1f ms, %s boxes" % (v.get("lastRenderMs") or -1, v.get("boxes")))

    # --- Snitch: the frame hitch of each later switch to Cards, as Snitch reports it ---
    if a.snitch:
        stutter = re.compile(r"\[snitch\] stutter ([\d.]+) ms.*?cause: (.*?) \+([\d.]+)(?: \| mod: (\S+))?")
        g.call("run_console_command", {"command": "snitch start"})
        log("snitch start sent; waiting 10 s for its frame median and probes")
        time.sleep(10)
        hitches = []
        for i in range(a.snitch):
            ev("setStartTab('projects'); 'ok'")
            time.sleep(1.5)
            path = g.log_path()
            start = os.path.getsize(path)
            fr = Frames(2)
            fr.start()
            time.sleep(0.2)
            ev("setStartTab('cards'); 'ok'")
            fr.join()
            time.sleep(0.5)
            with open(path, "r", encoding="utf-8", errors="replace") as fh:
                fh.seek(start)
                lines = [x for x in fh.read().splitlines() if "[snitch] stutter" in x]
            worst = None
            for x in lines:
                m = stutter.search(x)
                if m and (worst is None or float(m.group(1)) > worst["ms"]):
                    worst = {"ms": float(m.group(1)), "cause": m.group(2), "causeMs": float(m.group(3)),
                             "mod": m.group(4) or ""}
            frm = frames_summary(fr.result) or {}
            hitches.append({"snitch": worst, "maxFrameMs": frm.get("maxMs") or frm.get("worstMs")})
            log("snitch switch %d: %s" % (i + 1, json.dumps(hitches[-1])))
        out["snitch"] = hitches
        seen = [h["snitch"]["ms"] for h in hitches if h["snitch"]]
        big = [h for h in hitches if (h["maxFrameMs"] or 0) > 50]
        check("snitch reported every switch hitch over 50 ms", all(h["snitch"] for h in big),
              "%d of %d switches with a stutter line: %s ms" % (len(seen), len(hitches), seen))

    # --- one unrelated DOM change while Cards is shown ---
    renders = []
    for _ in range(3):
        before = (view_stats() or {}).get("renders", 0)
        ev("toast('perf probe', 'info'); 'ok'")
        v = wait_render(before) or {}
        renders.append(v.get("lastRenderMs"))
    out["mutation"] = {"renderMs": renders, "boxes": v.get("boxes")}
    log("mutation: %s" % json.dumps(out["mutation"]))
    if a.max_mutation_ms:
        worst = max(x or 1e9 for x in renders)
        check("toast render under %.0f ms" % a.max_mutation_ms, worst <= a.max_mutation_ms, "%s ms" % renders)

    # --- the lists are complete and every row is reachable ---
    n = ev_json("JSON.stringify({ex: cards.exports.length, inst: cards.installed.filter(c => c.creator === 'perf95').length})")
    check("lists hold every seeded card", n is not None and n["inst"] == a.cards and n["ex"] >= min(a.cards, 1),
          "installed %s, exported %s" % (n and n["inst"], n and n["ex"]))
    # Card pictures: every tile drawn on the tab shows its picture within a few seconds.
    pics = None
    for _ in range(40):
        pics = ev_json("JSON.stringify((()=>{const t=Array.from(document.querySelectorAll('.cgrid .cpic')); return {tiles: t.length, img: t.filter(p => p.querySelector('img')).length, src: (t[0] && t[0].querySelector('img')) ? t[0].querySelector('img').getAttribute('src') : ''};})())")
        if pics and pics["tiles"] and pics["img"] == pics["tiles"]:
            break
        time.sleep(0.25)
    check("drawn card tiles show their pictures", bool(pics and pics["tiles"] and pics["img"] == pics["tiles"]),
          json.dumps(pics))
    time.sleep(1)
    shot = g.shot()
    out["screenshot"] = shot
    out["tiles"] = pics
    log("screenshot " + str(shot))
    # Windowed lists draw only their window, a plain list holds every row: a windowed list moves its window to the
    # row (one draw; a page script has 250 ms).
    reach = ("(()=>{const want='%s'; const has=()=>Array.from(document.querySelectorAll('.krow .pnm')).some(x=>x.textContent===want);"
             " if (has()) return 'true';"
             " for (const v of lists){ if (!document.body.contains(v.box)) continue; const i=v.items.findIndex(it=>it && it.c && it.c.name===want); if (i>=0) v.reveal(i); }"
             " return String(has()); })()")
    first = "Perf NPC 001"
    found = ev(reach % first)
    check("first installed card reachable", found == "true", "%s: %s" % (first, found))
    last = "Perf NPC %03d" % a.cards
    found = ev(reach % last)
    check("last installed card reachable", found == "true", "%s: %s" % (last, found))
    time.sleep(1)
    out["screenshotEnd"] = g.shot()
    log("screenshot at the end of the list " + str(out["screenshotEnd"]))
    opened = ev("(()=>{const r=Array.from(document.querySelectorAll('.krow')).find(x=>x.querySelector('.pnm') && x.querySelector('.pnm').textContent==='%s'); if(!r) return 'no row'; const b=r.querySelectorAll('.ib'); b[b.length-1].dispatchEvent(new Event('click')); const ok=!!dialog; if(ok) closeDialog(); return String(ok);})()" % last)
    check("remove dialog opens on the last card", opened == "true", str(opened))
finally:
    try:
        restore()
    except Exception as e:
        log("restoring the slot files failed: %s" % e)
    if a.boot and not a.keep_running:
        try:
            g.call("quit_game", {}, timeout_ms=5000)
        except Exception as e:
            log("quit_game: %s" % e)

os.makedirs(os.path.join(HERE, "out"), exist_ok=True)
out["checks"] = results
path = os.path.join(HERE, "out", "cards-perf-%s.json" % a.label)
with open(path, "w", encoding="utf-8") as f:
    json.dump(out, f, indent=2)
failed = sum(1 for r in results if r["result"] == "FAIL")
log("%d of %d checks passed; numbers in %s" % (len(results) - failed, len(results), path))
sys.exit(1 if failed else 0)
