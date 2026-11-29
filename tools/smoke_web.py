#!/usr/bin/env python3
"""Browser smoke (bot-side): serve docs/ locally (or test a URL), load the page
in headless Chromium and click through every view:
  field sim (wasm, stamp, drilling at speed, STOP latch, Reset, drip lines),
  Machine (3D parts load, click a part, explode, battery variant),
  Blueprints (4 SVG sheets render, downloads linked), Actions (step-through
  driven by the Ada state machine). Fails on any console error.
Screenshots go to ../rainpocket-shots/ (beside the repo).
Usage: python3 tools/smoke_web.py [URL]"""
import functools, http.server, os, socketserver, sys, threading
from playwright.sync_api import sync_playwright

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
shots = os.path.abspath(os.path.join(root, "..", "rainpocket-shots"))
os.makedirs(shots, exist_ok=True)
url = sys.argv[1] if len(sys.argv) > 1 else None
tag = "" if url is None else "-remote"
httpd = None
if url is None:
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=os.path.join(root, "docs"))
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a): pass
    handler = functools.partial(Quiet, directory=os.path.join(root, "docs"))
    httpd = socketserver.TCPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    url = "http://127.0.0.1:%d/index.html" % httpd.server_address[1]

fails, checks = [], 0
def check(cond, name):
    global checks
    checks += 1
    if not cond:
        fails.append(name); print("FAIL:", name)
def shot(pg, name):
    pg.screenshot(path=os.path.join(shots, name + tag + ".png"))

with sync_playwright() as p:
    b = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page(viewport={"width": 1400, "height": 860})
    console = []
    pg.on("console", lambda m: console.append((m.type, m.text)) if m.type in ("error", "warning") else None)
    pg.on("pageerror", lambda e: console.append(("pageerror", str(e))))
    pg.goto(url)
    if "External Content Notice" in pg.title():  # githack's one-time interstitial
        pg.click("text=Open the page"); pg.wait_for_load_state()
    pg.wait_for_function("window.rp && window.rp.ada", timeout=30000)
    E = pg.evaluate
    stamp = pg.inner_text("#stamp")
    check(stamp.startswith("v0.3 b"), "stamp shown: " + stamp)
    check(E("rp.ada.rp_version()") == 3, "wasm version 0.3")
    check(E("rp.G('drip')") == 1 and E("rp.G('laterals')") > 10, "drip lines on by default")
    check(E("rp.G('count')") > 1000, "half-acre grid built")
    # --- field sim ---
    E("document.getElementById('speed').value = 7; document.getElementById('speed').dispatchEvent(new Event('input'))")
    pg.wait_for_timeout(5000)
    done = E("rp.G('done')")
    check(done > 20, "pits drilled at speed: %d" % done)
    check(E("rp.G('whpit')") > 0, "Wh per pit shown")
    pg.click("#stop"); pg.wait_for_timeout(500)
    check(E("rp.G('phase')") == 11 and E("rp.G('speed')") == 0, "STOP halts the machine")
    d1 = E("rp.G('done')"); pg.wait_for_timeout(800)
    check(E("rp.G('done')") == d1, "no pits while stopped")
    pg.click("#reset"); pg.wait_for_timeout(800)
    check(E("rp.G('phase')") != 11, "reset resumes")
    pg.select_option("#pack", "2"); pg.wait_for_timeout(300)
    E("document.getElementById('speed').value = 2; document.getElementById('speed').dispatchEvent(new Event('input'))")
    pg.wait_for_timeout(6000)
    check(E("rp.G('done')") >= 1, "drip + car batteries run drills")
    shot(pg, "field-drip")
    pg.click("#cam"); pg.wait_for_timeout(800)
    shot(pg, "field-overview")
    pg.click("#cam")
    # --- clearance: nothing but the auger may enter its swept cylinder (v0.3.1) ---
    def sweep_checks(where):
        for drip in (0, 1):
            r = E("rp.clearance.sweep(%d)" % drip)
            names = sorted({"%s/%s@ph%d" % (h["name"], h["zone"], h["phase"]) for h in r["hits"]})
            check(not r["hits"], "%s drip %s: no mesh in the auger swept cylinder (%d checks, phases %s, headings %s) %s"
                  % (where, "on" if drip else "off", r["checks"], sorted(r["phases"]), sorted(r["headings"]), names))
            check(set(r["phases"]) >= {2, 3, 15, 4, 5, 6, 16} and {0, 180} <= set(r["headings"]), "%s drip %d sweep covers all drilling phases and both row directions" % (where, drip))
            near = {k: v["dist"] for k, v in r["yellow"].items() if v["dist"] < 0.2}
            check(not near, "%s drip %d: no yellow/amber mesh within 0.2 m of the auger axis %s" % (where, drip, near))
        E("rp.configure()")
    sweep_checks("field")
    # --- machine viewer ---
    pg.click("#tab_machine")
    pg.wait_for_function("rp.machine.total > 0 && rp.machine.loaded === rp.machine.total", timeout=30000)
    check(E("rp.machine.total") >= 12, "all part meshes loaded: %d" % E("rp.machine.total"))
    pg.wait_for_timeout(500)
    shot(pg, "machine-assembled")
    pt = E("rp.machine.screenPos('battery')")
    pg.mouse.click(pt["x"], pt["y"]); pg.wait_for_timeout(300)
    check(E("rp.machine.selected") is not None and "Mass" in pg.inner_text("#mdata"), "click on the model selects a part: %s" % E("rp.machine.selected"))
    pg.click("#explode"); pg.wait_for_timeout(1500)
    check(E("rp.machine.explode") == 1, "exploded view animates to 1")
    pg.click("#mlist button[data-part=lift]"); pg.wait_for_timeout(300)
    txt = pg.inner_text("#mdata")
    check("Lift actuator" in txt and "kg" in txt and "€" in txt, "lift actuator data panel")
    shot(pg, "machine-exploded-selected")
    pg.click("#mbatt"); pg.wait_for_timeout(300)
    check("car batteries" in pg.inner_text("#mdata"), "car-battery variant data")
    pg.click("#explode"); pg.wait_for_timeout(1500)
    check(E("rp.machine.explode") == 0, "assembles again")
    for v in ("car batteries", "LFP pack"):
        hits = E("rp.clearance.machine()")
        check(not hits, "machine (%s): no part samples in the auger swept cylinder %s" % (v, hits))
        pg.click("#mbatt"); pg.wait_for_timeout(200)
    # --- blueprints ---
    pg.click("#tab_blue")
    for sheet in ("side", "top", "front", "detail"):
        pg.click("#bp_" + sheet)
        pg.wait_for_function("document.getElementById('bpimg').complete && document.getElementById('bpimg').naturalWidth > 0", timeout=15000)
        check(E("document.getElementById('bpimg').src").endswith(sheet + ".svg"), "blueprint %s shown" % sheet)
        if sheet in ("side", "detail"):
            pg.wait_for_timeout(300); shot(pg, "blueprint-" + sheet)
    for a in ("bp_svg", "bp_pdf"):
        href = E("document.getElementById('%s').href" % a)
        st = E("fetch(document.getElementById('%s').href).then(r => r.status)" % a)
        check(st == 200, "download %s -> %s" % (href.rsplit('/', 1)[-1], st))
    # --- actions ---
    pg.click("#tab_actions"); pg.wait_for_timeout(300)
    pg.select_option("#a_speed", "1")
    pg.wait_for_function("rp.actions.step >= 1", timeout=20000)
    pg.click("#a_play")   # pause
    s0 = E("rp.actions.step")
    pg.click("#a_step"); pg.wait_for_function("!rp.actions.playing", timeout=20000)
    s1 = E("rp.actions.step")
    check(s1 != s0, "Step advances to the next step (%d -> %d)" % (s0, s1))
    seen = set(); act_hits = []
    for f in os.listdir(shots):
        if f.endswith(".png.done"): os.remove(os.path.join(shots, f))
    for _ in range(9):
        pg.click("#a_step"); pg.wait_for_function("!rp.actions.playing", timeout=20000)
        seen.add(E("rp.actions.step"))
        ah = E("rp.clearance.field().hits")
        if ah: act_hits.append((E("rp.actions.step"), ah))
        if E("rp.actions.step") == 4 and not os.path.exists(os.path.join(shots, "actions" + tag + ".png.done")):
            pg.click("#a_play"); pg.wait_for_function("rp.G('phase') === 5 && rp.G('lift') < -60", timeout=20000)
            pg.click("#a_play"); pg.wait_for_timeout(400); shot(pg, "actions")
            open(os.path.join(shots, "actions" + tag + ".png.done"), "w").close()
            pg.click("#a_step"); pg.wait_for_function("!rp.actions.playing", timeout=20000); seen.add(E("rp.actions.step"))
    check(seen >= {0, 1, 2, 3, 4, 5, 6} - {s0, s1} and len(seen | {s0, s1}) == 7, "all 7 steps visited: %s" % sorted(seen | {s0, s1}))
    for f in os.listdir(shots):
        if f.endswith(".png.done"): os.remove(os.path.join(shots, f))
    check(not act_hits, "actions: no mesh in the auger swept cylinder at any step %s" % act_hits[:3])
    check("Nm" in pg.inner_text("#avals") and pg.inner_text("#acap").strip() != "", "live values and caption")
    sweep_checks("actions")
    pg.click("#tab_sim"); pg.wait_for_timeout(500)
    check(E("rp.mode") == "sim" and E("rp.G('count')") > 1000, "back to the field")
    for l in ("de", "es", "fr", "en"):
        pg.click("#flags button[title=%s]" % l)
    check(pg.inner_text("#tab_machine") == "Machine", "language switch back to English")
    errs = [c for c in console if c[0] in ("error", "pageerror")]
    for e in errs: print("console:", e)
    check(not errs, "no console errors")
    check(E("rp.errors.length") == 0, "no page errors recorded")
    b.close()
if httpd: httpd.shutdown()
print("web smoke: %d checks, %d failed (screenshots in %s)" % (checks, len(fails), shots))
sys.exit(1 if fails else 0)
