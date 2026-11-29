#!/usr/bin/env python3
"""Embed the wasm (and the part data) into the page template:
embed.py rainpocket.wasm template.html out.html "STAMP" [parts.json]."""
import base64
import json
import sys

wasm, template, out, stamp = sys.argv[1:5]
html = open(template, encoding="utf-8").read()
for marker in ("__STAMP__", "__WASM_BASE64__"):
    if marker not in html:
        sys.exit("marker %s missing from %s" % (marker, template))
b64 = base64.b64encode(open(wasm, "rb").read()).decode("ascii")
html = html.replace("__WASM_BASE64__", b64).replace("__STAMP__", stamp)
if len(sys.argv) > 5:
    parts = json.dumps(json.load(open(sys.argv[5], encoding="utf-8")), separators=(",", ":"), ensure_ascii=False)
    html = html.replace("__PARTS_JSON__", parts.replace("</", "<\\/"))
if "__PARTS_JSON__" in html:
    sys.exit("parts json missing (5th argument)")
open(out, "w", encoding="utf-8").write(html)
