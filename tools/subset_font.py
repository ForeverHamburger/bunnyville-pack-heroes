#!/usr/bin/env python3
"""Subset Fusion Pixel 12px OFL font to exact characters used across all Godot scripts/scenes."""

import glob
import os
import sys
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter, Options

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_FONT = os.path.join(ROOT, "tools", "fusion_pixel_12px_full.otf")
OUT_FONT = os.path.join(ROOT, "assets", "fonts", "pixel_zh.otf")

chars = set()
# Always include ASCII printable + common punctuation
for code in range(32, 127):
    chars.add(chr(code))
for extra in "·—…，。！？：；“”‘’（）【】《》★☆♥♪%+-":
    chars.add(extra)

for pattern in ("scripts/**/*.gd", "scenes/**/*.tscn", "project.godot"):
    for path in glob.glob(os.path.join(ROOT, pattern), recursive=True):
        with open(path, "r", encoding="utf-8", errors="ignore") as f:
            for ch in f.read():
                if ord(ch) >= 32:
                    chars.add(ch)

font = TTFont(SRC_FONT)
cmap = font.getBestCmap()
missing = sorted(ch for ch in chars if ord(ch) not in cmap and ord(ch) > 127)
if missing:
    print("MISSING GLYPHS:", missing)
    sys.exit(1)

opts = Options()
opts.layout_features = ["*"]
subsetter = Subsetter(options=opts)
subsetter.populate(text="".join(sorted(chars)))
subsetter.subset(font)
os.makedirs(os.path.dirname(OUT_FONT), exist_ok=True)
font.save(OUT_FONT)
sz_kb = os.path.getsize(OUT_FONT) / 1024.0
print(f"Subsetted pixel_zh.otf: {len(chars)} glyphs, {sz_kb:.1f} KB, missing: []")
