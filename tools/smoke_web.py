#!/usr/bin/env python3
"""Browser smoke (bot-side): serve docs/ locally (or test a URL), load the page
in headless Chromium and click through every view:
  field sim (wasm, stamp, drilling at speed, STOP latch, Reset, drip lines),
  v0.4: terrain/tilt, stones, moisture, positioning, live skirt toggle, supervisor
  interlock, danger ring, zoom clamps (field, Machine, Actions), stress test worker,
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
    check(stamp.startswith("v0.4 b"), "stamp shown: " + stamp)
    check(E("rp.ada.rp_version()") == 4, "wasm version 0.4")
    # --- v0.4 controls exist ---
    for sel, n in (("#rough", 4), ("#moist", 3), ("#gnss", 2), ("#stressN", 3)):
        check(E("document.querySelectorAll('%s option').length" % sel) == n, "control %s has %d options" % (sel, n))
    for el in ("#skirt", "#supin", "#stress", "#h_stab", "#h_slope", "#h_rocks", "#h_eject", "#h_inter", "#h_pos", "#h_spc", "#h_near", "#h_patch"):
        check(E("!!document.querySelector('%s')" % el), "element %s present" % el)
    check(E("rp.G('rough')") == 2 and E("rp.G('gnss')") == 1 and E("rp.G('skirt')") == 1, "defaults: rough terrain, RTK, skirt on")
    check(E("rp.scene.stones") > 20, "stones visible near the surface: %d" % E("rp.scene.stones"))
    check(set(E("rp.scene.bumperParts()")) >= {"bumperBeam", "bumperStayL", "bumperStayR", "bumperBraceL", "bumperBraceR", "bumperGussetL", "bumperGussetR"}, "bumper brackets / stays / braces / gussets on the chassis")
    check(E("rp.G('drip')") == 1 and E("rp.G('laterals')") > 10, "drip lines on by default")
    check(E("rp.G('count')") > 1000, "half-acre grid built")
    # --- field sim ---
    E("document.getElementById('speed').value = 7; document.getElementById('speed').dispatchEvent(new Event('input'))")
    pg.wait_for_timeout(5000)
    done = E("rp.G('done')")
    check(done > 20, "pits drilled at speed: %d" % done)
    check(E("rp.G('whpit')") > 0, "Wh per pit shown")
    tilt = E("rp.scene.tilt()")
    check(abs(tilt[0]) + abs(tilt[1]) > 0.002 and (E("rp.G('pitch')") != 0 or E("rp.G('roll')") != 0), "cart pitches / rolls on rough ground: %s" % tilt)
    check("mm" in pg.inner_text("#h_stab") and "°" in pg.inner_text("#h_slope"), "stability readout: " + pg.inner_text("#h_stab"))
    t0 = E("rp.G('time')"); pg.click("#skirt"); pg.wait_for_timeout(300)
    check(E("rp.G('skirt')") == 0 and E("rp.G('time')") >= t0, "skirt toggles live (no restart)")
    pg.click("#skirt"); pg.wait_for_timeout(100)
    check(E("rp.G('skirt')") == 1, "skirt back on")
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
    # --- supervisor steps in: the auger interlock must stop drilling ---
    E("document.getElementById('speed').value = 2; document.getElementById('speed').dispatchEvent(new Event('input'))")
    pg.click("#supin")
    try:
        pg.wait_for_function("rp.G('interlocks') >= 1 || rp.G('phase') === 17", timeout=60000)
    except Exception:
        pass
    check(E("rp.G('interlocks')") >= 1, "supervisor in the zone -> interlock stop (%d)" % E("rp.G('interlocks')"))
    if E("rp.G('phase')") == 17:
        check(E("rp.G('rpm')") == 0 and E("rp.scene.ringVisible"), "interlock: auger stopped, danger ring shown")
    pg.click("#supin")
    pg.wait_for_function("rp.G('phase') !== 17", timeout=30000)
    check(E("rp.G('phase')") != 17, "supervisor steps back -> work resumes")
    # --- zoom: proportional, clamped; the scene never vanishes ---
    def zoom_test(where, n=60):
        box = pg.locator("canvas").bounding_box()
        pg.mouse.move(box["x"] + box["width"] / 2, box["y"] + box["height"] / 2)
        lo, hi = E("rp.view.limits()")
        for _ in range(n): pg.mouse.wheel(0, -400)
        pg.wait_for_timeout(1500)
        d_in, pr_in = E("rp.view.distance()"), E("rp.view.probe()")
        for _ in range(n): pg.mouse.wheel(0, 400)
        pg.wait_for_timeout(1500)
        d_out, pr_out = E("rp.view.distance()"), E("rp.view.probe()")
        check(lo - 0.01 <= d_in <= hi + 0.01 and lo - 0.01 <= d_out <= hi + 0.01 and d_out > d_in, "%s zoom stays in [%.2f, %.1f]: in %.2f, out %.2f" % (where, lo, hi, d_in, d_out))
        check(pr_in > 0.05 and pr_out > 0.02, "%s scene still rendered after zooming in / out (%.2f / %.2f of pixels)" % (where, pr_in, pr_out))
        return d_in, d_out
    zoom_test("field")
    for _ in range(12): pg.mouse.wheel(0, -400)
    pg.wait_for_timeout(1000)
    # --- stress test: N random seeds in a worker, UI keeps rendering ---
    E("window.__fr = 0; window.__gap = 0; window.__lt = performance.now(); (function f(t) { window.__fr++; const n = performance.now(); window.__gap = Math.max(window.__gap, n - window.__lt); window.__lt = n; if (!window.__stopfr) requestAnimationFrame(f); })()")
    pg.select_option("#stressN", "5"); t_st = E("performance.now()"); pg.click("#stress")
    pg.wait_for_function("rp.stress.last && rp.stress.last.done", timeout=120000)
    el = (E("performance.now()") - t_st) / 1000; fr = E("window.__fr"); E("window.__stopfr = true")
    check(E("rp.stress.last.res.length") == 5 and E("document.querySelectorAll('#stressres tr').length") >= 10, "stress test: 5 runs, results table")
    gap = E("window.__gap")
    check(fr >= 5 and gap < 1500, "UI kept rendering during the stress test (%d frames in %.1f s, longest frame gap %.0f ms, via %s)" % (fr, el, gap, E("rp.stress.last.via")))
    check(E("rp.stress.last.summary.pits.mean") > 1000, "stress: pits mean %.0f" % E("rp.stress.last.summary.pits.mean"))
    pg.click("#stressx")
    # --- clearance: nothing but the auger may enter its swept cylinder (v0.3.1) ---
    def sweep_checks(where, cases):
        for drip, rough in cases:
            r = E("rp.clearance.sweep(%d, 320, %d)" % (drip, rough))
            names = sorted({"%s/%s@ph%d" % (h["name"], h["zone"], h["phase"]) for h in r["hits"]})
            check(not r["hits"], "%s drip %s terrain %d: no mesh in the auger swept cylinder (%d checks, phases %s, headings %s) %s"
                  % (where, "on" if drip else "off", rough, r["checks"], sorted(r["phases"]), sorted(r["headings"]), names))
            check(set(r["phases"]) >= {2, 3, 15, 4, 5, 6, 16} and {0, 180} <= set(r["headings"]), "%s drip %d sweep covers all drilling phases and both row directions" % (where, drip))
            near = {k: v["dist"] for k, v in r["yellow"].items() if v["dist"] < 0.2}
            check(not near, "%s drip %d: no yellow/amber mesh within 0.2 m of the auger axis %s" % (where, drip, near))
        E("rp.configure()")
    sweep_checks("field", ((0, 0), (1, 0), (0, 3), (1, 3)))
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
    check(E("rp.machine.total") >= 13 and E("!!document.querySelector('#mlist button[data-part=bumper]')"), "bumper part in the Machine viewer")
    pg.click("#mlist button[data-part=bumper]"); pg.wait_for_timeout(200)
    check("Front bumper" in pg.inner_text("#mdata"), "bumper data panel")
    E("rp.machine.cam.position.set(-1.6, 1.0, 1.9); rp.machine.ctl.target.set(0.1, 0.25, -0.1)")
    pg.wait_for_timeout(800); shot(pg, "bumper-brackets")
    pg.click("#mreset"); pg.wait_for_timeout(300)
    zoom_test("machine", 50)
    for _ in range(14): pg.mouse.wheel(0, -400)
    pg.wait_for_timeout(1200); shot(pg, "machine-zoom")
    pg.click("#mreset")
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
    E("document.getElementById('skirt').checked = false")          # no skirt: the demo stone is thrown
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
    shot_rock = shot_eject = False
    for _ in range(40):
        if seen | {s0, s1} >= set(range(8)) and shot_eject: break
        pg.click("#a_step"); pg.wait_for_function("!rp.actions.playing", timeout=30000)
        seen.add(E("rp.actions.step"))
        if E("rp.actions.step") == 7 and not shot_rock:
            pg.wait_for_timeout(300); shot(pg, "rock-hit"); shot_rock = True
            check("Stone" in pg.inner_text("#steps") and pg.inner_text("#acap").startswith("Stone"), "stone step shown with its caption")
        if E("rp.scene.flying") > 0 and not shot_eject:
            try: pg.wait_for_function("rp.scene.flight().some((f) => f > 0.35 && f < 0.8)", timeout=8000, polling=20)
            except Exception: pass
            shot(pg, "rock-ejection-zone"); shot_eject = True
        ah = E("rp.clearance.field().hits")
        if ah: act_hits.append((E("rp.actions.step"), ah))
        if E("rp.actions.step") == 4 and not os.path.exists(os.path.join(shots, "actions" + tag + ".png.done")):
            pg.click("#a_play"); pg.wait_for_function("rp.G('phase') === 5 && rp.G('lift') < -60", timeout=20000)
            pg.click("#a_play"); pg.wait_for_timeout(400); shot(pg, "actions")
            open(os.path.join(shots, "actions" + tag + ".png.done"), "w").close()
            pg.click("#a_step"); pg.wait_for_function("!rp.actions.playing", timeout=20000); seen.add(E("rp.actions.step"))
    check(seen | {s0, s1} == set(range(8)), "all 8 steps visited (incl. the stone branch): %s" % sorted(seen | {s0, s1}))
    if E("rp.G('shifted')") == 0:
        pg.click("#a_play"); pg.wait_for_function("rp.G('shifted') >= 1", timeout=90000)
    check(E("rp.G('rocks')") >= 2 and E("rp.G('eject')") >= 1 and E("rp.G('shifted')") >= 1, "actions demo: stones hit %d, thrown %d, shifted %d" % (E("rp.G('rocks')"), E("rp.G('eject')"), E("rp.G('shifted')")))
    d_a = zoom_test("actions", 30)
    for f in os.listdir(shots):
        if f.endswith(".png.done"): os.remove(os.path.join(shots, f))
    check(not act_hits, "actions: no mesh in the auger swept cylinder at any step %s" % act_hits[:3])
    check("Nm" in pg.inner_text("#avals") and pg.inner_text("#acap").strip() != "", "live values and caption")
    sweep_checks("actions", ((0, 0), (1, 2)))
    E("document.getElementById('skirt').checked = true")
    pg.click("#tab_sim"); pg.wait_for_timeout(500)
    # --- steep terrain screenshot (low side view) ---
    pg.select_option("#rough", "3"); pg.wait_for_timeout(300)
    E("document.getElementById('speed').value = 3; document.getElementById('speed').dispatchEvent(new Event('input'))")
    try:
        pg.wait_for_function("Math.abs(rp.G('pitch')) + Math.abs(rp.G('roll')) > 90 && rp.G('phase') === 5", timeout=60000)
    except Exception:
        pass
    E("""(() => { const v = rp.view, c = rp.view.controls; const p = c.target.clone(); const h = rp.G('heading') * Math.PI / 180;
        v.camera.position.set(p.x - Math.sin(h) * 3.2 - Math.cos(h) * 0.8, p.y + 0.9, p.z + Math.cos(h) * 3.2 - Math.sin(h) * 0.8); })()""")
    pg.wait_for_timeout(700); shot(pg, "terrain-slope")
    print("terrain-slope: pitch %d roll %d permille, margin %d mm" % (E("rp.G('pitch')"), E("rp.G('roll')"), E("rp.G('margin')")))
    pg.select_option("#rough", "2"); pg.wait_for_timeout(300)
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
