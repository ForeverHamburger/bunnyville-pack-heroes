#!/usr/bin/env python3
"""Visual Bible & Asset Integrity Linter."""

import glob
import os
import re
import sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []

# 1. Check ZERO #000000 pure black opaque pixels in all sprites/tiles/UI
for path in sorted(glob.glob(os.path.join(ROOT, "assets", "**", "*.png"), recursive=True)):
    if path.endswith("light_disc.png"):
        continue
    im = Image.open(path).convert("RGBA")
    px = im.load()
    w, h = im.size
    black_cnt = sum(
        1 for y in range(h) for x in range(w)
        if px[x, y][3] > 20 and px[x, y][:3] == (0, 0, 0)
    )
    if black_cnt > 0:
        errors.append(f"Pure #000000 found ({black_cnt}px) in {os.path.relpath(path, ROOT)}")

# 2. Verify all res:// paths in scripts & scenes exist on disk
res_pat = re.compile(r'res://([A-Za-z0-9_./-]+)')
for pat in ("scripts/**/*.gd", "scenes/**/*.tscn", "project.godot"):
    for path in glob.glob(os.path.join(ROOT, pat), recursive=True):
        txt = open(path, encoding="utf-8").read()
        for m in res_pat.finditer(txt):
            rel = m.group(1)
            full = os.path.join(ROOT, rel)
            if not os.path.exists(full):
                errors.append(f"Broken res:// link in {os.path.relpath(path, ROOT)}: res://{rel}")

if errors:
    for e in errors:
        print("[LINT FAIL]", e)
    sys.exit(1)

print("[LINT PASS] Zero #000000 pure-black pixels, zero broken res:// paths.")
