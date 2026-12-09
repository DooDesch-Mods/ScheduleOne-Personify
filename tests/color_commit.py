# Colours of clothing pieces reach the project (issue #96). Reports PASS or FAIL per check.
#
#     python -I tests/color_commit.py --slot mptest4 --boot                     (this checkout's build)
#     python -I tests/color_commit.py --slot mptest4 --boot --build _wt-x       (another checkout, e.g. main)
#     python -I tests/color_commit.py --slot mptest4                            (game already in the main menu)
#
# Opens the editor through Side Hustle, makes a throwaway project with one customer wearing a top and a bottom
# (both in appearance.bodyLayers, white), and picks colours for them through Sideload's raycast, as a mouse does:
#   one after another   top picked and closed, then bottom picked and closed: both colours stay
#   with pauses         the same with three seconds between the pieces (the face render runs meanwhile)
#   picker left open    a colour picked, the picker left open for three seconds, then closed: kept
#   two spots           two spots clicked in one open picker: the last colour is kept
# "Kept" is read back from the host: the project is closed and opened again, and its manifest file is read once
# the autosave wrote it. The project is deleted at the end.
import argparse
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
ROOT = os.path.dirname(REPO)
sys.path.insert(0, os.path.join(ROOT, "Workspace", "tools", "bridge"))
import s1  # noqa: E402

APP = "personify-editor"
PROJECT = "Colour Check"
PIECES = [None, None]

p = argparse.ArgumentParser()
p.add_argument("--slot", required=True)
p.add_argument("--boot", action="store_true")
p.add_argument("--build", default=os.path.basename(REPO), help="checkout folder to build into the slot with --boot")
p.add_argument("--keep-running", action="store_true")
a = p.parse_args()

results = []


def check(name, ok, detail=""):
    results.append({"check": name, "result": "PASS" if ok else "FAIL", "detail": detail})
    print("%s  %s  %s" % ("PASS" if ok else "FAIL", name, detail), flush=True)


def log(msg):
    print("[color] " + msg, flush=True)


if a.boot:
    session = os.path.join(ROOT, "Workspace", "tools", "session", "session.ps1")
    argv = ["pwsh", "-NoProfile", "-File", session, "-Slot", a.slot, "-Save", "0", "-NoApp",
            "-Build", a.build, "-Mods", "SideHustle,Personnel,NpcCards"]
    log("session.ps1 " + " ".join(argv[5:]))
    if subprocess.call(argv) != 0:
        sys.exit("[color] session.ps1 failed")

g = s1.Game(a.slot)


def ev(code, timeout_ms=30000):
    return g.call("sideload_eval", {"appId": APP, "code": code}, timeout_ms=timeout_ms).get("result", {}).get("value")


def ev_json(code):
    out = ev(code)
    try:
        return json.loads(out)
    except (TypeError, ValueError):
        log("eval answer is not JSON: %r" % (out,))
        return None


# The colour inputs of the Top and Bottom rows (their rows edit appearance.bodyLayers; shoes and hats sit in
# appearance.accessories).
COLS = ("Array.from(document.querySelectorAll('[data-sec=clothes] .col'))"
        ".filter(c => c.parentNode && c.parentNode.getAttribute('data-path') === 'appearance.bodyLayers')")
def stored(folder):
    """Tints of top and bottom as the host has them: close the project, open it again, read the page copy."""
    ev("goStart(); openProject('%s'); setArea('look'); 'ok'" % folder)
    arr = ev_json("JSON.stringify(getPath(npcById(st.active), 'appearance.bodyLayers') || [])") or []
    log('bodyLayers: %s' % json.dumps(arr))
    by = {l.get('path'): (l.get('tint') or l.get('color') or '').upper() for l in arr if isinstance(l, dict)}
    return [by.get(PIECES[0], 'missing'), by.get(PIECES[1], 'missing')]


def reset(folder, top, bottom):
    ev("goStart(); openProject('%s'); 'ok'" % folder)
    ev("write([{ path: 'appearance.bodyLayers', value: [{ path: '%s', tint: '#FFFFFF' }, { path: '%s', tint: '#FFFFFF' }] }]); setArea('look');"
       " (ui.open.look || (ui.open.look = {})).clothes = true; renderFields(); 'ok'" % (top, bottom))
    time.sleep(0.5)
    n = ev("String(" + COLS + ".length)")
    if n != "2":
        log("clothing colour inputs after the reset: %s" % n)
    return n == "2"


folder = None
try:
    t0 = time.time()
    g.call("run_console_command", {"command": "shstart doodesch.personify"})
    screen = None
    while time.time() - t0 < 60:
        try:
            screen = ev("typeof ui === 'undefined' ? 'none' : ui.screen", 5000)
        except Exception as e:  # the page mounts during these seconds
            screen = "err:" + type(e).__name__
        if screen in ("start", "editor"):
            break
        time.sleep(0.2)
    check("editor open", screen in ("start", "editor"), "ui.screen = %s" % screen)

    ev("JSON.stringify(call('projects.delete', '%s'))" % PROJECT)
    made = ev_json("JSON.stringify(call('projects.create', {name: '%s', author: 'Check'}))" % PROJECT)
    folder = made and made.get("folder")
    check("project created", bool(folder), str(made))
    ev("openProject('%s'); 'ok'" % folder)
    added = ev_json("JSON.stringify(call('npc.add', {name: 'Cole Ourpick', role: 'customer'}))")
    ev("openProject('%s'); setActive(npcs()[0].id); setArea('look'); 'ok'" % folder)
    pieces = ev_json("JSON.stringify([catalog('tops')[0] && catalog('tops')[0].path, catalog('bottoms')[0] && catalog('bottoms')[0].path])")
    check("customer with a top and a bottom", bool(added and pieces and all(pieces)), "%s, %s" % (added and added.get("ok"), pieces))
    top, bottom = pieces
    PIECES[:] = pieces

    # Everything below goes through the real pointer path: Sideload's raycast clicks the colour input (opens the
    # picker), a spot in the picker's colour field or hue bar (Sideload sends `input` with the colour), and the
    # scrim (closes the picker, `change`). Events dispatched from a script carry no value in Sideload, so they
    # cannot stand in for the picker.
    def mark():
        r = ev("(()=>{const c=" + COLS + "; if (c.length < 2) return String(c.length); c[0].id='coltop'; c[1].id='colbot'; return 'ok';})()")
        time.sleep(0.3)  # the page lays out again before the ids can be clicked
        return r

    def click(sel):
        ans = g.call("sideload_click", {"appId": APP, "selector": sel})
        ok = bool(ans.get("result", {}).get("dispatched"))
        if not ok:
            log("click %s: %s" % (sel, ans))
        time.sleep(0.4)
        return ok

    def value(which):
        return (ev("(()=>{const c=" + COLS + "[%d]; return c ? c.value : '';})()" % which) or "").upper()

    def pick(which, hue=False):
        """Opens the picker of top (0) or bottom (1) and clicks the middle of the colour field (white turns
        #804040), with `hue` also the middle of the hue bar (#408080); answers the colour the input then holds."""
        mark()
        click("#coltop" if which == 0 else "#colbot")
        click("[data-part=sv]")
        if hue:
            click("[data-part=hue]")
        return value(which)

    def close():
        click("[data-part=scrim]")

    # 1. Top picked and closed, then bottom picked and closed, one right after the other.
    reset(folder, top, bottom)
    want_top = pick(0); close()
    want_bot = pick(1, True); close()
    time.sleep(1)
    got = stored(folder)
    check("one after another: both colours kept", got == [want_top, want_bot] and "#FFFFFF" not in got,
          "picked %s, kept %s" % ([want_top, want_bot], got))

    # 2. The same with three seconds between the pieces, as a player picks them (the face renders meanwhile).
    reset(folder, top, bottom)
    want_top = pick(0, True); close()
    time.sleep(3)
    want_bot = pick(1); close()
    time.sleep(1)
    got = stored(folder)
    check("with pauses: both colours kept", got == [want_top, want_bot] and "#FFFFFF" not in got,
          "picked %s, kept %s" % ([want_top, want_bot], got))

    # 3. A picker left open: the face render after the first colour redraws the fields under it.
    reset(folder, top, bottom)
    want_top = pick(0)
    time.sleep(3)
    open_after = ev("String(!!document.getElementById('coltop'))")
    close()
    time.sleep(1)
    got = stored(folder)
    check("picker left open: colour kept", got and got[0] == want_top and want_top != "#FFFFFF",
          "picked %s, kept %s, input still on the page after 3 s: %s" % (want_top, got and got[0], open_after))

    # 4. Two spots within one open picker (a drag that ends quickly): the last one is kept.
    reset(folder, top, bottom)
    mark()
    click("#colbot")
    click("[data-part=sv]")
    click("[data-part=hue]")
    want_bot = value(1)
    close()
    time.sleep(1)
    got = stored(folder)
    check("two spots in one picker: last colour kept", got and got[1] == want_bot and want_bot != "#FFFFFF",
          "picked %s, kept %s" % (want_bot, got and got[1]))

    # The file on disk after the autosave.
    path = os.path.join(g.root, "UserData", "Personify", "Projects", folder, "manifest.json")
    disk = None
    for _ in range(20):
        try:
            with open(path, encoding="utf-8") as f:
                m = json.load(f)
            by = {l.get('path'): (l.get('tint') or l.get('color') or '').upper() for l in m['npcs'][0]['appearance']['bodyLayers']}
            disk = [by.get(PIECES[0], 'missing'), by.get(PIECES[1], 'missing')]
            if disk == got:
                break
        except (OSError, ValueError, KeyError, IndexError) as e:
            disk = "unreadable: %s" % e
        time.sleep(0.5)
    check("manifest on disk matches", disk == got, "disk %s, host %s" % (disk, got))
finally:
    try:
        if folder:
            ev("goStart(); JSON.stringify(call('projects.delete', '%s'))" % folder)
    except Exception as e:
        log("deleting the project failed: %s" % e)
    if a.boot and not a.keep_running:
        try:
            g.call("quit_game", {}, timeout_ms=5000)
        except Exception as e:
            log("quit_game: %s" % e)

failed = sum(1 for r in results if r["result"] == "FAIL")
log("%d of %d checks passed" % (len(results) - failed, len(results)))
sys.exit(1 if failed else 0)
