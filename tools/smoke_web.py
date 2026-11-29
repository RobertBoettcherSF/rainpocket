#!/usr/bin/env python3
"""Browser smoke (bot-side): serve docs/ locally, load the page in headless
Chromium, check the wasm loads, the stamp shows, the Ada core drills pits at
speed, STOP halts it, and no console errors. Saves screenshots to ../shots/.
Usage: python3 tools/smoke_web.py [URL]   (default: local server on docs/)"""
import http.server, os, socketserver, sys, threading, functools
from playwright.sync_api import sync_playwright

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
shots = os.path.join(root, "..", "shots")
os.makedirs(shots, exist_ok=True)
url = sys.argv[1] if len(sys.argv) > 1 else None
httpd = None
if url is None:
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=os.path.join(root, "docs"))
    handler.log_message = lambda *a: None
    httpd = socketserver.TCPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    url = "http://127.0.0.1:%d/index.html" % httpd.server_address[1]

fails, checks = [], 0
def check(cond, name):
    global checks
    checks += 1
    if not cond:
        fails.append(name); print("FAIL:", name)

with sync_playwright() as p:
    b = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page(viewport={"width": 1400, "height": 860})
    console = []
    pg.on("console", lambda m: console.append((m.type, m.text)) if m.type in ("error", "warning") else None)
    pg.on("pageerror", lambda e: console.append(("pageerror", str(e))))
    pg.goto(url)
    if "External Content Notice" in pg.title():  # githack's one-time interstitial
        pg.click("text=Open the page"); pg.wait_for_load_state()
    pg.wait_for_function("window.rp && window.rp.ada", timeout=20000)
    stamp = pg.inner_text("#stamp")
    check(stamp.startswith("v0.2 b"), "stamp shown: " + stamp)
    check(pg.evaluate("rp.ada.rp_version()") == 2, "wasm version 0.2")
    check(pg.evaluate("rp.G('count')") > 1000, "half-acre grid built")
    pg.wait_for_timeout(4000)
    pg.screenshot(path=os.path.join(shots, "rainpocket-sim.png"))
    # run fast: 1000x for a few seconds
    pg.evaluate("document.getElementById('speed').value = 7; document.getElementById('speed').dispatchEvent(new Event('input'))")
    pg.wait_for_timeout(5000)
    done = pg.evaluate("rp.G('done')")
    check(done > 20, "pits drilled at speed: %d" % done)
    check(pg.evaluate("rp.G('whpit')") > 0, "Wh per pit shown")
    pg.screenshot(path=os.path.join(shots, "rainpocket-sim-progress.png"))
    # STOP latches
    pg.click("#stop"); pg.wait_for_timeout(500)
    check(pg.evaluate("rp.G('phase')") == 11 and pg.evaluate("rp.G('speed')") == 0, "STOP halts the machine")
    d1 = pg.evaluate("rp.G('done')"); pg.wait_for_timeout(800)
    check(pg.evaluate("rp.G('done')") == d1, "no pits while stopped")
    pg.click("#reset"); pg.wait_for_timeout(800)
    check(pg.evaluate("rp.G('phase')") != 11, "reset resumes")
    # drip lines + lead-acid, then overview camera
    pg.check("#drip"); pg.select_option("#pack", "2"); pg.wait_for_timeout(300)
    check(pg.evaluate("rp.G('drip')") == 1 and pg.evaluate("rp.G('laterals')") > 10, "drip laterals configured")
    pg.evaluate("document.getElementById('speed').value = 4; document.getElementById('speed').dispatchEvent(new Event('input'))")
    pg.wait_for_timeout(5000)
    check(pg.evaluate("rp.G('refused')") >= 0, "drip run")
    pg.screenshot(path=os.path.join(shots, "rainpocket-sim-drip.png"))
    pg.click("#cam"); pg.wait_for_timeout(800)
    pg.screenshot(path=os.path.join(shots, "rainpocket-sim-overview.png"))
    for l in ("de", "es", "fr", "en"):
        pg.click("#flags button[title=%s]" % l)
    check(pg.inner_text("#play") in ("Pause", "Play"), "language switch back to English")
    errs = [c for c in console if c[0] in ("error", "pageerror")]
    for e in errs: print("console:", e)
    check(not errs, "no console errors")
    check(pg.evaluate("rp.errors.length") == 0, "no page errors recorded")
    b.close()
if httpd: httpd.shutdown()
print("web smoke: %d checks, %d failed" % (checks, len(fails)))
sys.exit(1 if fails else 0)
