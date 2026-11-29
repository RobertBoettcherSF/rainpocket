#!/usr/bin/env python3
"""One source of truth for the machine viewer: rainpocket_cart.scad (geometry,
derived dimensions) + hardware/parts_src.json (materials, ratings, costs).
Exports one binary STL per part mesh to docs/models/ and writes
hardware/parts.json (embedded into the page by build.sh).
Usage: python3 tools/gen_parts.py   (needs openscad on the PATH)"""
import json, os, re, struct, subprocess, sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
scad = os.path.join(root, "hardware", "rainpocket_cart.scad")
out_models = os.path.join(root, "docs", "models")
os.makedirs(out_models, exist_ok=True)

def openscad(out, defs):
    args = ["openscad", "-o", out, "-D", "$fn=28"]
    for k, v in defs.items():
        args += ["-D", "%s=%s" % (k, v)]
    r = subprocess.run(args + [scad], capture_output=True, text=True)
    if r.returncode != 0 or "ERROR" in r.stderr:
        sys.exit("openscad failed for %s:\n%s" % (out, r.stderr))
    return r.stderr

def rpdim(log):
    m = re.search(r'RPDIM ([^"]+)"', log)
    return {k: float(v) for k, v in (kv.split("=") for kv in m.group(1).split())}

def stl_ascii_to_binary(src, dst):
    tris = []
    vs = []
    for line in open(src):
        t = line.split()
        if t and t[0] == "vertex":
            vs.append(tuple(float(x) for x in t[1:4]))
            if len(vs) == 3:
                tris.append(vs); vs = []
    lo = [min(v[i] for t in tris for v in t) for i in range(3)]
    hi = [max(v[i] for t in tris for v in t) for i in range(3)]
    vol = 0.0
    with open(dst, "wb") as f:
        f.write(b"RainPocket part (CERN-OHL-P-2.0)".ljust(80, b" "))
        f.write(struct.pack("<I", len(tris)))
        for a, b, c in tris:
            vol += (a[0] * (b[1] * c[2] - b[2] * c[1]) - a[1] * (b[0] * c[2] - b[2] * c[0])
                    + a[2] * (b[0] * c[1] - b[1] * c[0])) / 6.0
            f.write(struct.pack("<12fH", 0, 0, 0, *a, *b, *c, 0))
    return lo, hi, abs(vol), len(tris)

def fmt(text, d):
    if not text: return text
    return text.format(**{k: (int(v) if float(v).is_integer() else v) for k, v in d.items()})

def main():
    src = json.load(open(os.path.join(root, "hardware", "parts_src.json")))
    openscad("/tmp/rp_dims.echo", {})
    dims = rpdim(open("/tmp/rp_dims.echo").read())
    parts = []
    tmp = "/tmp/rp_part.stl"
    def export(file, part, defs):
        d = {"part": '"%s"' % part}
        d.update(defs or {})
        openscad(tmp, d)
        return stl_ascii_to_binary(tmp, os.path.join(out_models, file + ".stl"))
    def summarise(meshes):
        lo = [min(m[0][i] for m in meshes) for i in range(3)]
        hi = [max(m[1][i] for m in meshes) for i in range(3)]
        return lo, hi, sum(m[2] for m in meshes), sum(m[3] for m in meshes)
    for p in src["parts"]:
        res = [export(m["file"], m.get("part", p["id"]), m.get("D")) for m in p["meshes"]]
        lo, hi, vol, ntri = summarise(res)
        q = {k: v for k, v in p.items() if k not in ("variant",)}
        q["rating"] = fmt(p["rating"], dims)
        q["dims_mm"] = [round(hi[i] - lo[i]) for i in range(3)]
        q["volume_cm3"] = round(vol / 1000, 1)
        q["triangles"] = ntri
        if "density" in p["mass"]:
            q["mass"] = {"kg": round(vol * 1e-9 * p["mass"]["density"], 1), "basis": "calc",
                         "note": "model volume x %d kg/m3" % p["mass"]["density"]}
        if "variant" in p:
            v = dict(p["variant"])
            r = export(v["file"], p["id"], v.get("D"))
            v["dims_mm"] = [round(r[1][i] - r[0][i]) for i in range(3)]
            v["meshes"] = [{"file": v["file"], "explode": p["meshes"][0]["explode"]}]
            q["variant"] = v
        parts.append(q)
    total = sum(p["mass"]["kg"] for p in parts)
    out = {"_generated": "by tools/gen_parts.py from hardware/rainpocket_cart.scad + hardware/parts_src.json; do not edit",
           "_about": src["_about"], "currency": src["currency"], "dims": dims,
           "total_mass_kg": round(total, 1), "total_cost_eur": sum(p["cost"]["eur"] for p in parts),
           "parts": parts}
    json.dump(out, open(os.path.join(root, "hardware", "parts.json"), "w"), indent=1)
    for p in parts:
        print("%-13s %5.1f kg %-5s %s mm  %6d tris" % (p["id"], p["mass"]["kg"], p["mass"]["basis"], "x".join(map(str, p["dims_mm"])), p["triangles"]))
    print("total %.1f kg incl. LFP 100 Ah pack, EUR %d" % (total, out["total_cost_eur"]))

main()
