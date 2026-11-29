import glob, os
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter, Options

SRC = "/home/antigravity/PixelPackGodot/tools/fusion_pixel_12px_full.otf"
OUT = "/home/antigravity/PixelPackGodot/assets/fonts/pixel_zh.otf"

chars = set()
for p in [q for ext in ("gd", "tscn", "tres", "json", "cfg") for q in glob.glob(f"/home/antigravity/PixelPackGodot/**/*.{ext}", recursive=True)]:
    if "/addons/" in p or "/tools/" in p or "/build/" in p or "/.godot/" in p:
        continue
    with open(p, "r", encoding="utf-8", errors="ignore") as f:
        chars.update(f.read())
for c in range(0x20, 0x7F):
    chars.add(chr(c))
chars.update("★☆◆◇●▶◀▲▼→←↑↓↔⇄♥·—…！？，。：；（）【】「」《》+-%/0123456789")

font = TTFont(SRC)
cmap = font.getBestCmap()
keep = [ord(ch) for ch in chars if ord(ch) in cmap]
missing = sorted([ch for ch in chars if ord(ch) > 127 and ord(ch) not in cmap])
print(f"Fusion Pixel 12px matched: {len(keep)}, missing: {missing}")

opts = Options()
opts.desubroutinize = False
opts.hinting = False
sub = Subsetter(options=opts)
sub.populate(unicodes=keep)
sub.subset(font)
font.save(OUT)
print(f"Saved {OUT} ({os.path.getsize(OUT)/1024:.1f} KB)")
