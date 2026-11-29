#!/usr/bin/env python3
"""Dimensioned drawings from hardware/rainpocket_cart.scad.
Each part is projected on its own with OpenSCAD (view="side"|"top"|"front"),
so every part keeps its outline; dimensions come from the RPDIM echo and the
projected outlines. Writes hardware/drawings/*.svg, a 4-page PDF (needs
Playwright Chromium), and copies them to docs/drawings/.
Usage: python3 tools/blueprints.py"""
import datetime, html, json, os, re, shutil, subprocess, sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
scad = os.path.join(root, "hardware", "rainpocket_cart.scad")
outdir = os.path.join(root, "hardware", "drawings")
os.makedirs(outdir, exist_ok=True)
parts = json.load(open(os.path.join(root, "hardware", "parts.json")))
D = parts["dims"]
colors = {p["id"]: p["color"] for p in parts["parts"]}
names = {p["id"]: p["name"] for p in parts["parts"]}
ORDER = ["frame", "outrigger", "wheels", "drive_motors", "battery", "controller", "bumper",
         "belt", "auger_motor", "lift", "auger"]
blob = subprocess.run(["git", "hash-object", scad], capture_output=True, text=True, cwd=root).stdout.strip()[:10]
today = datetime.date.today().isoformat()
version = "v0.4"

def project(part, view):
    out = "/tmp/rp_%s_%s.svg" % (part, view)
    r = subprocess.run(["openscad", "-o", out, "-D", '$fn=36', "-D", 'part="%s"' % part,
                        "-D", 'view="%s"' % view, scad], capture_output=True, text=True)
    if r.returncode != 0 or "ERROR" in r.stderr:
        sys.exit(r.stderr)
    txt = open(out).read()
    d = " ".join(re.findall(r'<path d="([^"]*)"', txt, re.S))
    nums = [float(v) for v in re.findall(r"-?\d+(?:\.\d+)?", d)]
    xs, ys = nums[0::2], nums[1::2]
    # svg y = -model vertical
    return {"d": " ".join(d.split()), "x0": min(xs), "x1": max(xs), "v0": -max(ys), "v1": -min(ys)}

class Sheet:
    W, H = 420.0, 297.0
    def __init__(self, title, sheet_no):
        self.el = []
        self.title = title
        self.no = sheet_no
    def add(self, s): self.el.append(s)
    def text(self, x, y, s, size=3.5, anchor="start", weight="normal", rot=0, fill="#111"):
        t = ' transform="rotate(%g %g %g)"' % (rot, x, y) if rot else ""
        self.add('<text x="%.2f" y="%.2f" font-size="%g" text-anchor="%s" font-weight="%s" fill="%s"%s>%s</text>'
                 % (x, y, size, anchor, weight, fill, t, html.escape(s)))
    def line(self, x1, y1, x2, y2, w=0.18, col="#111", dash=None):
        da = ' stroke-dasharray="%s"' % dash if dash else ""
        self.add('<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="%s" stroke-width="%g"%s/>' % (x1, y1, x2, y2, col, w, da))
    def svg(self):
        b = []
        b.append('<?xml version="1.0" encoding="UTF-8"?>')
        b.append('<svg xmlns="http://www.w3.org/2000/svg" width="420mm" height="297mm" viewBox="0 0 420 297" font-family="DejaVu Sans, Arial, sans-serif">')
        b.append('<defs><marker id="a" viewBox="0 0 10 10" refX="10" refY="5" markerWidth="3" markerHeight="3" orient="auto-start-reverse" markerUnits="strokeWidth"><path d="M0,1 L10,5 L0,9 z" fill="#111"/></marker></defs>')
        b.append('<rect width="420" height="297" fill="#fff"/>')
        b.append('<rect x="10" y="10" width="400" height="277" fill="none" stroke="#111" stroke-width="0.5"/>')
        b += self.el
        b += title_block(self.title, self.no)
        b.append('</svg>')
        return "\n".join(b)

def title_block(title, no):
    x, y, w, h = 240, 242, 170, 45
    s = ['<g font-size="3">',
         '<rect x="%g" y="%g" width="%g" height="%g" fill="#fff" stroke="#111" stroke-width="0.4"/>' % (x, y, w, h)]
    for yy in (y + 11, y + 20, y + 29, y + 38):
        s.append('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="#111" stroke-width="0.2"/>' % (x, yy, x + w, yy))
    rows = [
        ("RainPocket cart — " + title, 5, "bold", y + 8),
        ("Solar-electric self-driving zaï pit drill · %s · sheet %d of 4 · units mm" % (version, no), 3, "normal", y + 17),
        ("ALL DIMENSIONS ARE ESTIMATES (model from photos of the reference design) — not for manufacture", 2.6, "bold", y + 26),
        ("Generated from hardware/rainpocket_cart.scad (blob %s) by tools/blueprints.py, %s" % (blob, today), 2.6, "normal", y + 35),
        ("© Robert Boettcher · Licence CERN-OHL-P-2.0 · github.com/RobertBoettcherSF/rainpocket", 2.6, "normal", y + 43),
    ]
    for t, size, wgt, yy in rows:
        s.append('<text x="%g" y="%g" font-size="%g" font-weight="%s">%s</text>' % (x + 3, yy, size, wgt, html.escape(t)))
    s.append('</g>')
    return s

class View:
    """Places model coords (h, v) on the sheet at scale 1:N with origin offset."""
    def __init__(self, sheet, view, ids, N, ox, oy, label, flip_h=False):
        self.s, self.N, self.ox, self.oy = sheet, N, ox, oy
        self.p = {i: project(i, view) for i in ids}
        self.h0 = min(p["x0"] for p in self.p.values()); self.h1 = max(p["x1"] for p in self.p.values())
        self.v0 = min(p["v0"] for p in self.p.values()); self.v1 = max(p["v1"] for p in self.p.values())
        g = ['<g transform="translate(%.2f %.2f) scale(%g)">' % (ox, oy, 1.0 / N)]
        for i in ids:
            g.append('<path d="%s" fill="%s" fill-opacity="0.22" stroke="#1a1a1a" stroke-width="%g" stroke-linejoin="round"><title>%s</title></path>'
                     % (self.p[i]["d"], colors[i], 0.22 * N, html.escape(names[i])))
        g.append('</g>')
        sheet.add("\n".join(g))
        sheet.text(ox + self.h0 / N, oy - self.v1 / N - 6, "%s   (scale 1:%d)" % (label, N), 4, weight="bold")
    def X(self, h): return self.ox + h / self.N
    def Y(self, v): return self.oy - v / self.N
    def hdim(self, h1, h2, v_from, v_line, text=None):
        s = self.s; y = self.Y(v_line)
        for h in (h1, h2):
            s.line(self.X(h), self.Y(v_from) + (1 if v_line < v_from else -1), self.X(h), y + (1.5 if v_line < v_from else -1.5), 0.13)
        s.add('<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="#111" stroke-width="0.18" marker-start="url(#a)" marker-end="url(#a)"/>'
              % (self.X(h1), y, self.X(h2), y))
        s.text((self.X(h1) + self.X(h2)) / 2, y - 1.2, text or "%d" % round(abs(h2 - h1)), 3, "middle")
    def vdim(self, v1, v2, h_from, h_line, text=None):
        s = self.s; x = self.X(h_line)
        for v in (v1, v2):
            s.line(self.X(h_from) + (-1 if h_line < h_from else 1), self.Y(v), x + (-1.5 if h_line < h_from else 1.5), self.Y(v), 0.13)
        s.add('<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="#111" stroke-width="0.18" marker-start="url(#a)" marker-end="url(#a)"/>'
              % (x, self.Y(v1), x, self.Y(v2)))
        s.text(x - 1.2, (self.Y(v1) + self.Y(v2)) / 2, text or "%d" % round(abs(v2 - v1)), 3, "middle", rot=-90)
    def centre_h(self, v, label):  # horizontal centre line
        self.s.line(self.X(self.h0) - 6, self.Y(v), self.X(self.h1) + 6, self.Y(v), 0.15, "#c0392b", "8 1.5 1.5 1.5")
        self.s.text(self.X(self.h1) + 7, self.Y(v) + 1, label, 2.6, fill="#c0392b")
    def centre_v(self, h, label):
        self.s.line(self.X(h), self.Y(self.v0) + 6, self.X(h), self.Y(self.v1) - 4, 0.15, "#c0392b", "8 1.5 1.5 1.5")
        self.s.text(self.X(h) + 1, self.Y(self.v0) + 9, label, 2.6, fill="#c0392b")
    def leader(self, h, v, dx, dy, txt):
        x, y = self.X(h), self.Y(v)
        self.s.line(x, y, x + dx, y + dy, 0.15)
        self.s.add('<circle cx="%.2f" cy="%.2f" r="0.6" fill="#111"/>' % (x, y))
        self.s.text(x + dx + (1 if dx >= 0 else -1), y + dy + 1, txt, 2.8, "start" if dx >= 0 else "end")

def legend(s, x, y, ids, cols=1):
    s.text(x, y, "Parts", 3.2, weight="bold")
    rows = (len(ids) + cols - 1) // cols
    for k, i in enumerate(ids):
        xx = x + (k // rows) * 112
        yy = y + 5 + (k % rows) * 4.6
        s.add('<rect x="%g" y="%g" width="5" height="3.2" fill="%s" fill-opacity="0.5" stroke="#111" stroke-width="0.15"/>' % (xx, yy - 2.6, colors[i]))
        s.text(xx + 7, yy, names[i], 2.8)

ALL = ORDER
sheets = {}

# --- side ---
s = Sheet("Side view", 1)
v = View(s, "side", ALL, 5, 70, 215, "SIDE VIEW (from −Y, operator end left)")
v.hdim(v.h0, v.h1, 0, -110, "overall %d" % round(v.h1 - v.h0))
v.hdim(0, D["frame_len"], D["beam_z"] - 25, -60, "frame %d" % D["frame_len"])
v.hdim(D["auger_x"], D["axle_x"], 0, -25, "auger ℄ to axle %d" % (D["axle_x"] - D["auger_x"]))
v.vdim(0, v.v1, v.h0, v.h0 - 90, "overall height %d" % round(v.v1))
v.vdim(0, D["wheel_d"], D["axle_x"] + D["wheel_d"] / 2, D["axle_x"] + D["wheel_d"] / 2 + 60, "Ø tyre %d" % D["wheel_d"])
v.vdim(0, D["beam_z"], D["frame_len"], D["frame_len"] + 120, "beam ℄ %d" % D["beam_z"])
v.vdim(0, D["post_h"], 60, -60, "handlebar %d" % D["post_h"])
v.centre_v(D["auger_x"], "auger ℄"); v.centre_v(D["axle_x"], "axle ℄")
legend(s, 15, 254, ALL, 2)
sheets["side"] = s

# --- top ---
s = Sheet("Top view", 2)
v = View(s, "top", ALL, 6, 70, 135, "TOP VIEW (operator end left)")
v.centre_h(0, "drip lateral ℄ (cart straddles it)")
v.centre_h(D["auger_y"], "pit row ℄")
v.hdim(v.h0, v.h1, v.v0, v.v0 - 110, "overall %d" % round(v.h1 - v.h0))
v.vdim(-D["track"] / 2, D["track"] / 2, D["axle_x"] + 250, D["axle_x"] + 330, "track %d = lateral spacing" % D["track"])
v.vdim(v.v0, v.v1, v.h1, v.h1 + 90, "overall width %d" % round(v.v1 - v.v0))
v.vdim(0, D["auger_y"], D["auger_x"], D["auger_x"] - 330, "pit offset %d" % D["pit_offset"])
v.vdim(D["auger_y"] - D["lift_side"], D["auger_y"], D["auger_x"], D["auger_x"] - 230, "lift %d" % D["lift_side"])
v.centre_v(D["axle_x"], "axle ℄")
legend(s, 15, 254, ALL, 2)
sheets["top"] = s

# --- front ---
s = Sheet("Front view", 3)
v = View(s, "front", ALL, 6, 200, 215, "FRONT VIEW (from the operator end)")
# front: horizontal = -Y
v.hdim(-D["track"] / 2, D["track"] / 2, 0, -60, "track %d" % D["track"])
v.hdim(v.h0, v.h1, 0, -105, "overall width %d" % round(v.h1 - v.h0))
v.hdim(-D["auger_y"] - D["auger_d"] / 2, -D["auger_y"] + D["auger_d"] / 2, 0, -25, "Ø auger %d (ref: 20 cm pit)" % D["auger_d"])
v.vdim(0, v.v1, v.h0, v.h0 - 60, "overall height %d" % round(v.v1))
v.centre_v(0, "lateral ℄"); v.centre_v(-D["auger_y"], "auger ℄")
legend(s, 15, 254, ALL, 2)
sheets["front"] = s

# --- detail: auger line and drivetrain ---
DET = ["auger", "belt", "auger_motor", "lift"]
s = Sheet("Auger and drivetrain detail", 4)
t = View(s, "top", DET, 6, 30, 115, "DETAIL A — TOP: belt stages")
t.leader(D["auger_x"], D["auger_y"] + D["auger_pulley_d"] / 2, 10, -6, "auger pulley Ø%d" % D["auger_pulley_d"])
t.leader(D["inter_x"], D["auger_y"] + D["inter_big_d"] / 2, 8, -10, "intermediate Ø%d / Ø%d" % (D["inter_big_d"], D["inter_small_d"]))
t.leader(D["motor_x"], D["auger_y"] + D["motor_pulley_d"] / 2, -6, -12, "motor pulley Ø%d" % D["motor_pulley_d"])
t.hdim(D["auger_x"], D["inter_x"], D["auger_y"] - 160, D["auger_y"] - 225, "%d" % (D["inter_x"] - D["auger_x"]))
t.hdim(D["inter_x"], D["motor_x"], D["auger_y"] - 160, D["auger_y"] - 225, "%d" % (D["motor_x"] - D["inter_x"]))
t.vdim(D["auger_y"] - D["lift_side"], D["auger_y"], D["auger_x"], D["auger_x"] - 210, "%d" % D["lift_side"])
v = View(s, "side", DET, 6, 30, 272, "DETAIL B — SIDE: auger column, lift beside it, motor")
v.vdim(0, D["pulley_z"], D["auger_x"], D["auger_x"] - 240, "pulley %d" % D["pulley_z"])
v.hdim(D["auger_x"] - D["auger_d"] / 2, D["auger_x"] + D["auger_d"] / 2, 0, -25, "Ø%d" % D["auger_d"])
v.centre_v(D["auger_x"], "auger ℄")
v.leader(D["auger_x"], 900, 18, 0, "lift actuator beside the column, %d mm off the auger ℄ — clear of cutter and shroud (Ø%d)" % (D["lift_side"], D["cone_top_d"]))
y0 = 40
s.text(265, y0, "Belt drive (from the model)", 3.6, weight="bold")
rows = [("Stage 1", "motor Ø%d → intermediate Ø%d" % (D["motor_pulley_d"], D["inter_big_d"]), "%.2f : 1" % D["stage1"]),
        ("Stage 2", "intermediate Ø%d → auger Ø%d" % (D["inter_small_d"], D["auger_pulley_d"]), "%.2f : 1" % D["stage2"]),
        ("Total", "", "%.1f : 1" % D["ratio"])]
for k, (a, b, c) in enumerate(rows):
    yy = y0 + 7 + k * 6
    s.text(265, yy, a, 3, weight="bold"); s.text(283, yy, b, 3); s.text(405, yy, c, 3, "end")
notes = ["Auger motor 48 V BLDC, 2.2 kW peak (sim limit, video calibration).",
         "At ~2,600 motor rpm the auger turns ~%d rpm (est.)." % round(2600 / D["ratio"]),
         "Belt slip acts as the overload limiter; the controller",
         "reverses on stall (stone) and retries.",
         "Lift: 48 V→24 V linear actuator, rod down to a yoke on the",
         "shaft top cap; lowers 300 mm/s, raises 400 mm/s (sim).",
         "Manual seesaw kept as fallback.",
         "Reference: two-stage layout as in the IFDC drivetrain photo",
         "(linked in docs/MECHANICS.md; no photo copied)."]
for k, n in enumerate(notes):
    s.text(265, y0 + 34 + k * 5, n, 2.9)
legend(s, 265, 150, DET)
sheets["detail"] = s

for name, sh in sheets.items():
    open(os.path.join(outdir, name + ".svg"), "w").write(sh.svg())
    print("wrote hardware/drawings/%s.svg" % name)

# PDF via headless Chromium (optional)
pdf = os.path.join(outdir, "rainpocket-drawings.pdf")
try:
    from playwright.sync_api import sync_playwright
    pages = "".join('<div class="p">%s</div>' % open(os.path.join(outdir, n + ".svg")).read().split("?>", 1)[1]
                    for n in ("side", "top", "front", "detail"))
    doc = ('<html><head><style>@page{size:420mm 297mm;margin:0} body{margin:0} .p{width:420mm;height:297mm;page-break-after:always}'
           '.p svg{width:420mm;height:297mm}</style></head><body>%s</body></html>' % pages)
    with sync_playwright() as p:
        b = p.chromium.launch(); pg = b.new_page(); pg.set_content(doc)
        pg.pdf(path=pdf, width="420mm", height="297mm", print_background=True); b.close()
    print("wrote hardware/drawings/rainpocket-drawings.pdf")
except ImportError:
    print("Playwright not installed: PDF skipped")

docs = os.path.join(root, "docs", "drawings")
os.makedirs(docs, exist_ok=True)
for f in os.listdir(outdir):
    shutil.copy(os.path.join(outdir, f), docs)
