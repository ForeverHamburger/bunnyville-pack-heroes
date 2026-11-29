#!/usr/bin/env python3
"""
Builds Sephiria cozy woodland pixel environment tileset:
assets/sprites/env_atlas.png (512x64: 8 crisp 64x64 pixel props @ 32x32 logical x2 Nearest)
  0: Sunlit Oak Tree (trunk + lush layered crown)
  1: Cozy Round Berry Bush
  2: Woodland Wooden Signpost / Fence Post
  3: Swaying Pixel Grass Tuft (tall emerald blades)
  4: Wildflower Grass Tuft (grass + tiny pink/yellow blossoms)
  5: Mossy Meadow Stone / Pebble Cluster
  6: Breeze Speed Ring Pad (glowing mint-gold floral rune)
  7: Boss Golden Slime Crown (for Giant Sprout Slime King!)
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw

OUT_PATH = "/home/antigravity/PixelPackGodot/assets/sprites/env_atlas.png"
OUTLINE = (61, 38, 28, 255)


def add_outline(img: Image.Image, col=OUTLINE) -> Image.Image:
    arr = np.array(img)
    h, w = arr.shape[:2]
    a = arr[:, :, 3] > 20
    out = arr.copy()
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        shifted = np.zeros_like(a)
        ys0, ys1 = max(0, dy), min(h, h + dy)
        xs0, xs1 = max(0, dx), min(w, w + dx)
        shifted[ys0:ys1, xs0:xs1] = a[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
        edge = shifted & (~a)
        out[edge] = col
    return Image.fromarray(out, "RGBA")


def build_env_atlas():
    sheet = Image.new("RGBA", (64 * 8, 64), (0, 0, 0, 0))

    def put(idx: int, im32: Image.Image, outline: bool = True):
        if outline:
            im32 = add_outline(im32)
        up = im32.resize((64, 64), Image.NEAREST)
        sheet.paste(up, (idx * 64, 0), up)

    # 0: Sunlit Oak Tree (warm trunk + 3-tone leafy canopy + sunny speckles)
    t0 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t0)
    # Trunk & roots
    d.rectangle([13, 19, 18, 29], fill=(138, 86, 52, 255))
    d.rectangle([14, 20, 16, 28], fill=(172, 114, 70, 255))
    d.rectangle([11, 27, 20, 29], fill=(122, 74, 44, 255))
    # Shadow canopy layer
    d.ellipse([4, 9, 27, 24], fill=(56, 128, 62, 255))
    # Main canopy lobes
    d.ellipse([5, 5, 26, 21], fill=(84, 168, 76, 255))
    d.ellipse([8, 2, 23, 15], fill=(116, 202, 92, 255))
    d.ellipse([6, 8, 16, 18], fill=(104, 188, 86, 255))
    d.ellipse([16, 8, 25, 18], fill=(92, 178, 80, 255))
    # Sunlit leaf highlights + cute yellow blossom dots
    for (x, y) in [(11, 5), (14, 4), (17, 6), (10, 10), (19, 10), (15, 12)]:
        d.rectangle([x, y, x + 1, y + 1], fill=(168, 232, 114, 255))
    for (x, y) in [(9, 14), (21, 13), (15, 7)]:
        d.point((x, y), fill=(255, 240, 148, 255))
    put(0, t0)

    # 1: Cozy Round Berry Bush
    t1 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t1)
    d.ellipse([4, 11, 27, 28], fill=(58, 132, 64, 255))
    d.ellipse([5, 9, 26, 25], fill=(88, 174, 80, 255))
    d.ellipse([9, 7, 22, 19], fill=(122, 206, 98, 255))
    # Cute pink & golden woodland berries
    for (x, y, c) in [(9, 16, (242, 112, 144, 255)), (19, 14, (242, 112, 144, 255)), (15, 20, (255, 208, 78, 255)), (22, 20, (242, 112, 144, 255)), (12, 11, (255, 236, 140, 255))]:
        d.rectangle([x, y, x + 1, y + 1], fill=c)
    put(1, t1)

    # 2: Woodland Wooden Fence / Signpost Pillar
    t2 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t2)
    d.rectangle([11, 8, 20, 28], fill=(154, 98, 58, 255))
    d.rectangle([12, 9, 16, 27], fill=(188, 128, 78, 255))
    d.rectangle([10, 6, 21, 10], fill=(208, 148, 92, 255))
    # Crossbeam plank
    d.rectangle([4, 14, 27, 19], fill=(176, 118, 72, 255))
    d.line([(5, 15), (26, 15)], fill=(214, 158, 104, 255))
    put(2, t2)

    # 3: Swaying Pixel Grass Tuft (soft green outline)
    t3 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t3)
    blades = [
        [(16, 28), (11, 16), (8, 11)],
        [(16, 28), (14, 15), (15, 8)],
        [(16, 28), (18, 16), (22, 10)],
        [(16, 28), (21, 19), (26, 16)],
        [(16, 28), (10, 21), (6, 18)],
    ]
    for b in blades:
        d.line(b, fill=(58, 134, 62, 255), width=3)
        d.line(b, fill=(118, 206, 94, 255), width=1)
    d.ellipse([11, 24, 21, 29], fill=(74, 156, 72, 255))
    put(3, t3, outline=False)

    # 4: Wildflower Grass Tuft
    t4 = t3.copy()
    d = ImageDraw.Draw(t4)
    for (fx, fy, fc) in [(9, 11, (255, 252, 232, 255)), (21, 10, (255, 196, 214, 255)), (15, 8, (255, 238, 134, 255))]:
        d.rectangle([fx - 2, fy - 1, fx + 2, fy + 1], fill=fc)
        d.rectangle([fx - 1, fy - 2, fx + 1, fy + 2], fill=fc)
        d.point((fx, fy), fill=(242, 168, 38, 255))
    put(4, t4, outline=False)

    # 5: Mossy Meadow Stone Cluster
    t5 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t5)
    d.ellipse([6, 13, 25, 27], fill=(148, 142, 132, 255))
    d.ellipse([8, 13, 23, 23], fill=(184, 178, 164, 255))
    d.ellipse([10, 14, 18, 18], fill=(214, 208, 194, 255))
    # Moss cap
    d.ellipse([12, 12, 23, 17], fill=(106, 186, 86, 255))
    d.ellipse([15, 13, 21, 16], fill=(144, 218, 106, 255))
    put(5, t5)

    # 6: Breeze Speed Ring Pad (glowing mint-gold floral rune)
    t6 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t6)
    d.ellipse([3, 3, 28, 28], outline=(62, 196, 174, 230), width=3)
    d.ellipse([5, 5, 26, 26], outline=(196, 255, 240, 245), width=1)
    # Wind chevron arrows inside
    d.line([(10, 18), (16, 11), (22, 18)], fill=(255, 248, 180, 250), width=2)
    d.line([(12, 22), (16, 17), (20, 22)], fill=(122, 242, 220, 230), width=2)
    put(6, t6, outline=False)

    # 7: Giant Sprout Slime King Golden Crown!
    t7 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(t7)
    d.polygon([(5, 24), (5, 10), (11, 16), (16, 7), (21, 16), (27, 10), (27, 24)], fill=(248, 192, 46, 255))
    d.rectangle([5, 21, 27, 25], fill=(218, 144, 22, 255))
    d.line([(6, 22), (26, 22)], fill=(255, 236, 138, 255))
    # Crown gems
    d.rectangle([15, 15, 17, 18], fill=(242, 74, 112, 255))
    d.rectangle([9, 18, 11, 20], fill=(72, 204, 255, 255))
    d.rectangle([21, 18, 23, 20], fill=(72, 204, 255, 255))
    d.point((16, 8), fill=(255, 255, 240, 255))
    put(7, t7)

    sheet.save(OUT_PATH)
    print("Built", OUT_PATH, sheet.size)


if __name__ == "__main__":
    build_env_atlas()
