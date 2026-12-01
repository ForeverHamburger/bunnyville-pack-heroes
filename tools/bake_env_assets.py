#!/usr/bin/env python3
"""
Bake hand-crafted 16x16-aligned environment, architecture, trees, props, and UI
assets strictly following docs/VISUAL_BIBLE.md (深空巨兽烟火像素 × 风来之国电影光影).

Rules enforced:
- ZERO #000000 pure black anywhere (warm #3A3530 / cool #1F2233 hue-shifted outlines + Sel-out)
- Low-frequency smooth ground (same-region delta luminance <= 18, no checkerboard brick noise)
- Chunky 3-4 tone foliage clusters (no noisy stipple trees)
- Exact 1:1 logical pixels for 480x270 integer viewport
"""

import math
import os
import random
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_SPR = os.path.join(ROOT, "assets", "sprites")
OUT_TILE = os.path.join(ROOT, "assets", "tiles")
OUT_UI = os.path.join(ROOT, "assets", "ui")
for d in (OUT_SPR, OUT_TILE, OUT_UI):
    os.makedirs(d, exist_ok=True)


def hx(s: str, a: int = 255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


# Locked Visual Bible Palette (ZERO pure black #000000)
PAL = {
    # Outlines & deep shadows
    "ol_cool": hx("#1F2233"),
    "ol_mid": hx("#2C2936"),
    "ol_warm": hx("#3A3530"),
    "ol_soft": hx("#4E4742"),
    # Ground: low-frequency flagstones (dLum <= 18)
    "slab_dk": hx("#4E5464"),
    "slab_0": hx("#5A6070"),
    "slab_1": hx("#646B7B"),
    "slab_2": hx("#6F7685"),
    # Ground: warm dirt path
    "dirt_dk": hx("#6E6354"),
    "dirt_0": hx("#7E7262"),
    "dirt_1": hx("#8A7D6C"),
    "dirt_2": hx("#978976"),
    # Ground: twilight woodland grass (dLum <= 14)
    "grass_dk": hx("#374B42"),
    "grass_0": hx("#42594E"),
    "grass_1": hx("#4B6456"),
    "grass_2": hx("#55705E"),
    "grass_hi": hx("#64806A"),
    # Architecture: slate roof, plaster wall, oak beams
    "roof_dk": hx("#2D3647"),
    "roof_0": hx("#3F4B5C"),
    "roof_1": hx("#4C5A6E"),
    "roof_2": hx("#5B6B80"),
    "wall_sh": hx("#9B9486"),
    "wall_0": hx("#B7B0A2"),
    "wall_1": hx("#C4BDB0"),
    "wall_2": hx("#CFC8B8"),
    "wood_dk": hx("#423128"),
    "wood_0": hx("#594336"),
    "wood_1": hx("#6B5140"),
    "wood_2": hx("#7E604B"),
    "wood_hi": hx("#94735A"),
    # Stone masonry / ruins / embankment
    "st_dk": hx("#39404F"),
    "st_0": hx("#4D5566"),
    "st_1": hx("#60697A"),
    "st_2": hx("#768092"),
    "st_hi": hx("#8F98A8"),
    # Autumn ginkgo foliage (3-4 chunky clusters)
    "aut_sh": hx("#6E482D"),
    "aut_0": hx("#966439"),
    "aut_1": hx("#C4934A"),
    "aut_2": hx("#E3C77C"),
    "aut_hi": hx("#EFE0A8"),
    # Twilight pine foliage
    "pine_sh": hx("#223238"),
    "pine_0": hx("#2D4244"),
    "pine_1": hx("#3E5855"),
    "pine_2": hx("#55705E"),
    # Warm amber lights (campfire / windows / lanterns)
    "amb_dk": hx("#9B4728"),
    "amb_0": hx("#C96134"),
    "amb_1": hx("#F7A94B"),
    "amb_2": hx("#FFE28A"),
    "amb_hi": hx("#FFF0C2"),
    # Arcane moonlight cyan (< 5% focal accents)
    "cyan_dk": hx("#2E7D96"),
    "cyan_0": hx("#4CC3D9"),
    "cyan_1": hx("#A8F5FF"),
    "cyan_hi": hx("#E8FCFF"),
    # Terracotta / cloth accents
    "red_dk": hx("#73342E"),
    "red_0": hx("#9E483C"),
    "red_1": hx("#BD5D4B"),
    "blue_0": hx("#486182"),
    "blue_1": hx("#617EA3"),
}


class Canvas:
    def __init__(self, w: int, h: int, bg=(0, 0, 0, 0)):
        self.w = w
        self.h = h
        self.img = Image.new("RGBA", (w, h), bg)
        self.px = self.img.load()

    def p(self, x: int, y: int, col):
        if 0 <= x < self.w and 0 <= y < self.h:
            if col[3] == 255:
                self.px[x, y] = col
            elif col[3] > 0:
                dst = self.px[x, y]
                a = col[3] / 255.0
                da = dst[3] / 255.0
                oa = a + da * (1.0 - a)
                if oa > 0:
                    r = int((col[0] * a + dst[0] * da * (1.0 - a)) / oa)
                    g = int((col[1] * a + dst[1] * da * (1.0 - a)) / oa)
                    b = int((col[2] * a + dst[2] * da * (1.0 - a)) / oa)
                    self.px[x, y] = (r, g, b, int(oa * 255))

    def rect(self, x: int, y: int, w: int, h: int, col):
        for j in range(max(0, y), min(self.h, y + h)):
            for i in range(max(0, x), min(self.w, x + w)):
                self.p(i, j, col)

    def hline(self, x: int, y: int, length: int, col):
        self.rect(x, y, length, 1, col)

    def vline(self, x: int, y: int, length: int, col):
        self.rect(x, y, 1, length, col)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col):
        x0 = max(0, int(cx - rx - 1))
        x1 = min(self.w - 1, int(cx + rx + 1))
        y0 = max(0, int(cy - ry - 1))
        y1 = min(self.h - 1, int(cy + ry + 1))
        for j in range(y0, y1 + 1):
            for i in range(x0, x1 + 1):
                dx = (i + 0.5 - cx) / max(0.5, rx)
                dy = (j + 0.5 - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    self.p(i, j, col)

    def line(self, x0: int, y0: int, x1: int, y1: int, col):
        dx = abs(x1 - x0)
        dy = abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx - dy
        while True:
            self.p(x0, y0, col)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x0 += sx
            if e2 < dx:
                err += dx
                y0 += sy

    def sel_outline(self, dark_col, top_col=None):
        """Apply crisp 1px Sel-out outline around non-transparent pixels."""
        if top_col is None:
            top_col = dark_col
        src = self.img.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3] == 0:
                    has_down = y + 1 < self.h and src[x, y + 1][3] > 180
                    has_up = y - 1 >= 0 and src[x, y - 1][3] > 180
                    has_left = x - 1 >= 0 and src[x - 1, y][3] > 180
                    has_right = x + 1 < self.w and src[x + 1, y][3] > 180
                    if has_down or has_up or has_left or has_right:
                        # Top-facing edge gets softer Sel-out color
                        if has_down and not has_up:
                            self.px[x, y] = top_col
                        else:
                            self.px[x, y] = dark_col

    def save(self, path: str):
        self.img.save(path)


def bake_far_sky():
    """480x160 parallax twilight sky with crescent moon, soft clouds, distant castle & mountains."""
    c = Canvas(480, 160)
    # Soft stepped twilight indigo gradient (87% cool base, no pure black)
    sky_stops = [
        (0, hx("#181E30")),
        (34, hx("#1E263D")),
        (72, hx("#26324F")),
        (108, hx("#314062")),
        (140, hx("#415273")),
        (160, hx("#516280")),
    ]
    for y in range(160):
        c0 = sky_stops[0][1]
        c1 = sky_stops[-1][1]
        t = 0.0
        for idx in range(len(sky_stops) - 1):
            y0, col0 = sky_stops[idx]
            y1, col1 = sky_stops[idx + 1]
            if y0 <= y <= y1:
                c0, c1 = col0, col1
                t = (y - y0) / max(1, y1 - y0)
                break
        # Gently quantized smooth step for crisp pixel sky bands
        qt = round(t * 6.0) / 6.0
        col = tuple(int(c0[k] + (c1[k] - c0[k]) * qt) for k in range(3)) + (255,)
        c.hline(0, y, 480, col)

    # Subtle 1px stars
    rng = random.Random(42)
    for _ in range(52):
        sx = rng.randint(6, 474)
        sy = rng.randint(5, 86)
        sc = PAL["amb_hi"] if rng.random() < 0.2 else hx("#9EB0CC")
        c.p(sx, sy, sc)
        if rng.random() < 0.14:
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                c.p(sx + dx, sy + dy, hx("#6F80A3", 140))

    # Crescent moon (upper right-center)
    mx, my = 336, 32
    c.ellipse(mx, my, 13, 13, hx("#FFE28A", 28))
    c.ellipse(mx, my, 9, 9, PAL["amb_hi"])
    c.ellipse(mx + 3.5, my - 1.5, 8, 8, hx("#1E263D"))

    # Layered soft clouds (low contrast)
    cloud_col = hx("#394869")
    cloud_hi = hx("#4B5C80")
    for cx, cy, w in ((92, 46, 38), (225, 58, 30), (410, 42, 42)):
        c.ellipse(cx, cy, w * 0.5, 5, cloud_col)
        c.ellipse(cx - w * 0.22, cy - 2, w * 0.28, 4, cloud_hi)
        c.ellipse(cx + w * 0.18, cy - 1, w * 0.25, 3.5, cloud_col)

    # Far misty mountain ridge (atmospheric perspective)
    m_far = hx("#2B3752")
    m_mid = hx("#232E45")
    for x in range(480):
        h1 = 98 + int(math.sin(x * 0.017) * 14 + math.cos(x * 0.043) * 7)
        for y in range(h1, 160):
            c.p(x, y, m_far)
        h2 = 114 + int(math.sin(x * 0.025 + 1.2) * 10 + math.cos(x * 0.06) * 5)
        for y in range(h2, 160):
            c.p(x, y, m_mid)

    # Distant fantasy cliffside castle spire silhouette on right hill
    bx, by = 376, 86
    c.rect(bx, by, 26, 32, m_far)
    c.rect(bx + 4, by - 12, 8, 14, m_far)
    c.rect(bx + 15, by - 8, 7, 10, m_far)
    # Pointed spires
    for i in range(6):
        c.hline(bx + 4 + i // 2, by - 13 - i, max(1, 8 - i), m_far)
    for i in range(5):
        c.hline(bx + 15 + i // 2, by - 9 - i, max(1, 7 - i), m_far)
    # Two tiny distant warm tower lights
    c.rect(bx + 7, by - 6, 2, 3, PAL["amb_1"])
    c.rect(bx + 18, by - 2, 2, 2, PAL["amb_0"])

    c.save(os.path.join(OUT_SPR, "far_sky.png"))


def bake_world_ground():
    """
    960x384 seamless 1:1 logical pixel ground canvas aligned to 16x16 grid:
    - Calm, uniform velvety meadow base (NO military-camo sine blobs!)
    - Organic weathered town flagstone terrace, steps, cobblestone square, stone canal embankment
    - Real north-to-south mountain brook branch at x=478..524 flowing into the southern canal
      so the wooden bridge actually spans rippling water between Town and Moonlit Forest!
    - Smooth tapering warm dirt trail opening into an organic mossy broken-flagstone glade
    """
    W, H = 960, 384
    c = Canvas(W, H, PAL["grass_0"])
    rng = random.Random(777)

    # 1. Calm velvety woodland grass (single soothing base + very subtle soft sunlit clearings)
    c.rect(0, 0, W, H, PAL["grass_0"])
    # Subtle soft atmospheric tonal lift in clearing centers (low contrast, dLum <= 8)
    for gx, gy, rx, ry in ((720, 224, 150, 88), (220, 355, 180, 30), (610, 140, 110, 50)):
        c.ellipse(gx, gy, rx, ry, PAL["grass_1"])
    # Soft darkened treeline perimeter along very top (y < 92) with organic curved edge
    for x in range(W):
        edge_y = 84 + int(math.sin(x * 0.03) * 6 + math.cos(x * 0.07) * 3)
        c.rect(x, 0, 1, edge_y, PAL["grass_dk"])
    # Small organic leaf-edge grass patches (clustered, NOT big camo blobs)
    for _ in range(130):
        px = rng.randint(10, W - 10)
        py = rng.randint(100, H - 10)
        w = rng.randint(6, 16)
        h = rng.randint(3, 7)
        col = PAL["grass_1"] if rng.random() < 0.65 else PAL["grass_dk"]
        c.ellipse(px, py, w * 0.5, h * 0.5, col)

    # 2. Upper Twilight Town Terrace & Lower Plaza Flagstones (organic weathered edge!)
    def draw_smooth_flagstones(x0, y0, x1, y1, tone_shift=0):
        base = PAL["slab_1"] if tone_shift == 0 else PAL["slab_0"]
        alt = PAL["slab_2"] if tone_shift == 0 else PAL["slab_1"]
        seam = PAL["slab_dk"]
        c.rect(x0, y0, x1 - x0, y1 - y0, base)
        row_h = 12
        for r, ry in enumerate(range(y0, y1, row_h)):
            offset = (r % 2) * 8
            for rx in range(x0 - offset, x1, 16):
                bx0 = max(x0, rx)
                bx1 = min(x1, rx + 16)
                by1 = min(y1, ry + row_h)
                if bx1 <= bx0 or by1 <= ry:
                    continue
                hval = (rx * 17 + ry * 31) % 11
                if hval in (0, 3):
                    c.rect(bx0, ry, bx1 - bx0, by1 - ry, alt)
                elif hval == 7:
                    c.rect(bx0, ry, bx1 - bx0, by1 - ry, PAL["slab_0"] if tone_shift == 0 else PAL["slab_dk"])
                # Very soft seam only on bottom-right
                if by1 < y1:
                    c.hline(bx0, by1 - 1, bx1 - bx0, seam)
                if bx1 < x1:
                    c.vline(bx1 - 1, ry, by1 - ry, seam)
        # Clean weathered stone curb lip along top & left/right
        c.hline(x0, y0, x1 - x0, PAL["st_2"])
        c.vline(x0, y0, y1 - y0, PAL["st_dk"])
        c.vline(x1 - 1, y0, y1 - y0, PAL["st_dk"])

    # Upper terrace behind tavern & bookstall (x=28..452, y=116..196)
    draw_smooth_flagstones(28, 116, 452, 196, tone_shift=0)
    # Stone retaining wall between upper terrace (y=196) and lower street (y=206)
    c.rect(28, 196, 424, 3, PAL["st_hi"])
    c.rect(28, 199, 424, 6, PAL["st_0"])
    c.hline(28, 205, 424, PAL["ol_cool"])
    for x in range(28, 452, 16):
        c.vline(x, 199, 6, PAL["st_dk"])
    # Creeping moss tufts along stone terrace retaining wall
    for mx in (42, 86, 152, 274, 342, 412):
        c.rect(mx, 196, 6, 3, PAL["grass_0"])
        c.rect(mx + 1, 196, 4, 2, PAL["grass_2"])

    # Weathered wide stone steps (x=184..248)
    for step in range(4):
        sy = 194 + step * 3
        c.rect(184, sy, 64, 2, PAL["st_hi"] if step == 0 else PAL["st_2"])
        c.hline(184, sy + 2, 64, PAL["st_dk"])
    c.rect(180, 193, 4, 14, PAL["st_1"])
    c.rect(248, 193, 4, 14, PAL["st_1"])

    # Lower Campfire Street & Riverside Quay (x=20..476, y=206..274)
    draw_smooth_flagstones(20, 206, 476, 274, tone_shift=1)
    # Organic worn earth & cobblestone hearth around campfire (x=216, y=238) — feathered, NOT a hard oval!
    for y in range(214, 264):
        for x in range(170, 262):
            dx = (x - 216) / 42.0
            dy = (y - 238) / 21.0
            d = math.sqrt(dx * dx + dy * dy) + 0.08 * math.sin(x * 0.35) * math.cos(y * 0.4)
            if d < 0.72:
                c.px[x, y] = PAL["dirt_1"]
            elif d < 0.94:
                c.px[x, y] = PAL["dirt_0"]
            elif d < 1.03 and ((x + y) % 2 == 0):
                c.px[x, y] = PAL["dirt_dk"]

    # 3. Smooth Curved Dirt Path leading east across bridge (x=454..872) into forest clearing
    for x in range(454, 872):
        cy = 238 + int(math.sin((x - 454) * 0.015) * 14)
        glade_boost = 30.0 * math.exp(-((x - 720.0) / 88.0) ** 2)
        end_taper = max(0.0, min(1.0, (872.0 - x) / 38.0))
        half_w = int((15 + glade_boost) * end_taper)
        if half_w < 1:
            continue
        for y in range(cy - half_w - 2, cy + half_w + 3):
            if 0 <= y < H:
                jitter = 1.6 * math.sin(x * 0.23 + y * 0.19)
                dist = (abs(y - cy) + jitter) / max(1.0, half_w)
                if dist < 0.62:
                    c.px[x, y] = PAL["dirt_1"]
                elif dist < 0.88:
                    c.px[x, y] = PAL["dirt_0"]
                elif dist < 1.0 and ((x * 3 + y) % 2 == 0):
                    c.px[x, y] = PAL["dirt_dk"]

    # 4. Weathered Ancient Broken Flagstones in the Moonlit Forest Glade (center ~720, 226)
    # Organic sunken stone slabs instead of a flat geometric grey oval!
    glade_slabs = [
        (666, 206, 24, 14), (694, 198, 28, 16), (726, 202, 26, 15), (756, 210, 22, 14),
        (656, 224, 22, 16), (682, 218, 30, 18), (716, 220, 32, 18), (752, 226, 26, 16),
        (676, 240, 26, 14), (706, 242, 30, 15), (740, 244, 24, 14), (696, 184, 22, 11),
    ]
    for sx, sy, sw, sh in glade_slabs:
        # Soft stone shadow border + smooth weathered slate top
        c.rect(sx, sy + 1, sw, sh, PAL["st_dk"])
        c.rect(sx + 1, sy, sw - 2, sh - 1, PAL["slab_0"])
        c.rect(sx + 2, sy + 1, sw - 4, sh - 3, PAL["slab_1"])
        # Occasional moss corner creeping over slab
        if (sx + sy) % 3 == 0:
            c.rect(sx + 1, sy, 5, 3, PAL["grass_0"])
            c.rect(sx + 1, sy, 3, 2, PAL["grass_1"])
    # Subtle glowing ancient cyan rune etched on center hero slab
    c.rect(725, 226, 12, 1, PAL["cyan_dk"])
    c.rect(728, 224, 6, 5, PAL["slab_1"])
    c.rect(729, 225, 4, 3, PAL["cyan_dk"])
    c.rect(730, 226, 2, 1, PAL["cyan_0"])

    # 5. Canal Stone Embankment (y=274..294) + North-South Creek Branch at x=478..522!
    # The north-south creek flows right underneath the wooden bridge at x=470..536, y=214..268!
    for y in range(0, 298):
        cx = 500 + int(math.sin(y * 0.025) * 6)
        hw = 22
        # Left bank stone/earth edge + right bank mossy edge
        c.rect(cx - hw - 4, y, 4, 1, PAL["st_0"] if y > 190 else PAL["dirt_dk"])
        c.p(cx - hw, y, PAL["ol_cool"])
        c.rect(cx + hw, y, 4, 1, PAL["dirt_dk"])
        c.p(cx + hw, y, PAL["ol_cool"])

    def stream_top_y(x: int) -> int:
        if x < 540:
            return 294
        return 294 + int(math.sin((x - 540) * 0.012) * 12)

    for x in range(W):
        wy = stream_top_y(x)
        if x < 476:
            # Town stone quay coping + masonry embankment down to water
            c.rect(x, wy - 20, 1, 3, PAL["st_hi"])
            c.rect(x, wy - 17, 1, 2, PAL["st_2"])
            c.rect(x, wy - 15, 1, 14, PAL["st_0"])
            c.p(x, wy - 1, PAL["ol_cool"])
            if (x * 13) % 19 < 4:
                c.rect(x, wy - 17, 1, 3, PAL["grass_0"])
            if x % 16 == 0:
                c.vline(x, wy - 15, 7, PAL["st_dk"])
            if (x + 8) % 16 == 0:
                c.vline(x, wy - 8, 7, PAL["st_dk"])
            c.p(x, wy - 8, PAL["st_dk"])
        elif x > 526:
            c.rect(x, wy - 6, 1, 5, PAL["dirt_dk"])
            c.p(x, wy - 1, PAL["ol_cool"])

        bot_y = wy + 46
        if bot_y < H:
            c.rect(x, bot_y, 1, 3, PAL["grass_dk"])
            c.rect(x, bot_y + 3, 1, 2, PAL["grass_0"])

    # 6. Clustered Ground Details (ONLY at curbs, wall corners, glade borders!)
    leaf_clusters = [
        (56, 198), (96, 209), (144, 211), (268, 209), (336, 208),
        (398, 214), (112, 266), (296, 268), (366, 265), (432, 212),
        (560, 224), (620, 264),
    ]
    for lx, ly in leaf_clusters:
        for _ in range(8):
            dx = rng.randint(-10, 10)
            dy = rng.randint(-3, 3)
            lc = rng.choice([PAL["aut_1"], PAL["aut_2"], PAL["aut_0"]])
            c.rect(lx + dx, ly + dy, 2, 1, lc)
            if rng.random() < 0.45:
                c.p(lx + dx, ly + dy + 1, PAL["aut_sh"])

    # Hand-placed tiny 3-blade grass tufts & tiny pebbles ONLY in grass regions
    for _ in range(110):
        gx = rng.randint(12, W - 12)
        gy = rng.randint(110, H - 12)
        if c.px[gx, gy] in (PAL["grass_0"], PAL["grass_1"]):
            c.p(gx, gy, PAL["grass_hi"])
            c.p(gx - 1, gy + 1, PAL["grass_2"])
            c.p(gx + 1, gy + 1, PAL["grass_dk"])

    c.save(os.path.join(OUT_TILE, "world_ground.png"))


def bake_tavern():
    """
    148x116 half-timbered medieval fantasy tavern (3/4 oblique view):
    Scalloped slate-blue roof, brick chimney, cream-stone plaster, dark oak beams,
    warm amber mullioned windows, arched wooden door, porch flowerboxes & hanging herbs.
    """
    c = Canvas(148, 116)

    # Soft ground contact shadow
    c.rect(8, 108, 132, 6, hx("#1F2233", 110))

    # Brick Chimney (left roof)
    c.rect(24, 8, 14, 34, PAL["st_0"])
    c.rect(25, 9, 12, 32, PAL["st_1"])
    c.rect(22, 6, 18, 4, PAL["st_2"])
    for cy in range(12, 38, 4):
        c.hline(25, cy, 12, PAL["st_dk"])
        off = 4 if (cy // 4) % 2 == 0 else 0
        for cx in range(26 + off, 36, 6):
            c.vline(cx, cy, 4, PAL["st_dk"])
    c.vline(24, 8, 32, PAL["ol_warm"])
    c.vline(37, 8, 32, PAL["ol_warm"])

    # Main Plaster Building Body (x=14..134, y=54..110)
    c.rect(14, 54, 120, 56, PAL["wall_0"])
    # Subtle top eaves cast shadow on upper wall
    c.rect(14, 54, 120, 7, PAL["wall_sh"])
    # Stone plinth foundation (y=98..110)
    c.rect(14, 98, 120, 12, PAL["st_0"])
    c.hline(14, 98, 120, PAL["st_2"])
    for sx in range(14, 134, 12):
        c.vline(sx, 99, 11, PAL["st_dk"])
    c.hline(14, 104, 120, PAL["st_dk"])

    # Half-Timber Oak Framing Beams
    for bx in (14, 46, 86, 130):
        c.rect(bx, 54, 4, 56, PAL["wood_0"])
        c.vline(bx + 1, 54, 56, PAL["wood_1"])
    c.rect(14, 76, 120, 4, PAL["wood_0"])
    c.hline(14, 77, 120, PAL["wood_1"])
    # Diagonal timber braces
    for d in range(18):
        c.rect(18 + d, 58 + d, 2, 2, PAL["wood_0"])
        c.rect(128 - d, 58 + d, 2, 2, PAL["wood_0"])

    # Pitched Slate-Blue Shingled Roof (trapezoid overhang y=18..58)
    for ry in range(18, 59):
        t = (ry - 18) / 40.0
        left = int(28 - t * 22)
        right = int(120 + t * 22)
        # Roof lighting gradient: brighter near ridge, darker near eaves
        base = PAL["roof_2"] if ry < 30 else (PAL["roof_1"] if ry < 44 else PAL["roof_0"])
        c.hline(left, ry, right - left, base)
        # Scalloped shingle tile rows every 5px
        if (ry - 18) % 5 == 4:
            c.hline(left, ry, right - left, PAL["roof_dk"])
        if (ry - 18) % 5 in (1, 2, 3):
            off = 4 if ((ry - 18) // 5) % 2 else 0
            for sx in range(left + off, right, 8):
                c.p(sx, ry, PAL["roof_dk"])
    # Wooden ridge beam & eaves fascia
    c.rect(26, 16, 96, 4, PAL["wood_1"])
    c.hline(26, 16, 96, PAL["wood_hi"])
    c.rect(5, 56, 138, 4, PAL["wood_0"])
    c.hline(5, 56, 138, PAL["wood_2"])
    c.hline(5, 60, 138, PAL["ol_warm"])

    # Subtle mossy patch on roof (lived-in detail)
    c.ellipse(98, 44, 9, 3.5, PAL["grass_0"])
    c.ellipse(96, 43, 5, 2, PAL["grass_1"])

    # Gable Attic Dormer Window (center-top roof, glowing warm amber!)
    dx, dy = 60, 26
    c.rect(dx, dy, 26, 22, PAL["wall_1"])
    for i in range(15):
        c.hline(dx - 2 + i, dy - i // 2, 30 - i * 2, PAL["roof_1"])
    c.rect(dx + 6, dy + 5, 14, 13, PAL["wood_dk"])
    c.rect(dx + 8, dy + 7, 10, 9, PAL["amb_1"])
    c.rect(dx + 9, dy + 8, 8, 6, PAL["amb_2"])
    c.rect(dx + 10, dy + 9, 4, 3, PAL["amb_hi"])
    # Mullions
    c.vline(dx + 12, dy + 7, 9, PAL["wood_dk"])
    c.hline(dx + 8, dy + 11, 10, PAL["wood_dk"])

    # Arched Oak Front Door (left-center x=54..76, y=82..110)
    c.rect(53, 81, 24, 29, PAL["st_1"])
    c.rect(55, 83, 20, 27, PAL["wood_0"])
    c.rect(56, 84, 18, 25, PAL["wood_1"])
    for pl in (60, 65, 70):
        c.vline(pl, 84, 25, PAL["wood_dk"])
    # Door iron strap hinges & brass ring handle
    c.rect(56, 90, 6, 2, PAL["ol_cool"])
    c.rect(56, 101, 6, 2, PAL["ol_cool"])
    c.rect(70, 96, 2, 2, PAL["amb_2"])
    # Warm glow leaking through tiny door peek window
    c.rect(62, 87, 6, 5, PAL["amb_2"])
    c.rect(63, 88, 4, 3, PAL["amb_hi"])

    # Two Warm Glowing Ground-Floor Tavern Windows (left x=22..40, right x=94..122)
    def draw_warm_window(wx, wy, ww, wh):
        c.rect(wx - 2, wy - 2, ww + 4, wh + 4, PAL["wood_dk"])
        c.rect(wx - 1, wy - 1, ww + 2, wh + 2, PAL["wood_1"])
        c.rect(wx, wy, ww, wh, PAL["amb_0"])
        c.rect(wx + 1, wy + 1, ww - 2, wh - 3, PAL["amb_1"])
        c.rect(wx + 2, wy + 2, ww - 4, wh - 5, PAL["amb_2"])
        c.rect(wx + 3, wy + 3, max(2, ww // 2 - 2), max(2, wh // 2 - 2), PAL["amb_hi"])
        # Warm window mullions
        c.vline(wx + ww // 2, wy, wh, PAL["wood_dk"])
        if ww > 18:
            c.vline(wx + ww // 3, wy, wh, PAL["wood_dk"])
            c.vline(wx + (2 * ww) // 3, wy, wh, PAL["wood_dk"])
        c.hline(wx, wy + wh // 2, ww, PAL["wood_dk"])
        # Window sill + cozy flowerbox with tiny warm buds
        c.rect(wx - 2, wy + wh + 1, ww + 4, 3, PAL["wood_2"])
        c.rect(wx - 1, wy + wh + 3, ww + 2, 4, PAL["wood_0"])
        for fx in range(wx, wx + ww, 4):
            c.rect(fx, wy + wh + 1, 3, 2, PAL["grass_1"])
            if fx % 8 == 0:
                c.p(fx + 1, wy + wh, PAL["amb_2"])

    draw_warm_window(22, 82, 18, 14)
    draw_warm_window(94, 82, 28, 14)

    # Hanging Dried Herb Bundles under eaves (lived-in Eastward detail)
    for hx0 in (50, 56, 62):
        c.rect(hx0, 61, 3, 7, PAL["grass_0"])
        c.rect(hx0 + 1, 62, 2, 5, PAL["grass_2"])
        c.p(hx0 + 1, 61, PAL["wood_2"])

    # Iron Street Lantern Bracket on left porch post (x=10..18, y=72..84)
    c.hline(8, 72, 10, PAL["ol_cool"])
    c.vline(10, 72, 4, PAL["ol_cool"])
    c.rect(7, 76, 7, 8, PAL["ol_cool"])
    c.rect(8, 77, 5, 6, PAL["amb_1"])
    c.rect(9, 78, 3, 4, PAL["amb_hi"])

    # Clean Sel-out perimeter
    c.sel_outline(PAL["ol_warm"], PAL["ol_soft"])
    c.save(os.path.join(OUT_SPR, "tavern.png"))


def bake_tavern_sign():
    """20x20 hanging carved wooden tavern sign (sword + tankard emblem)."""
    c = Canvas(20, 20)
    # Iron bracket bar at top
    c.hline(0, 2, 18, PAL["ol_cool"])
    c.vline(5, 2, 4, PAL["ol_cool"])
    c.vline(13, 2, 4, PAL["ol_cool"])
    # Shield wooden plaque
    c.rect(3, 5, 13, 12, PAL["wood_0"])
    c.rect(4, 6, 11, 10, PAL["wood_2"])
    c.rect(5, 16, 9, 2, PAL["wood_1"])
    # Tiny amber mug emblem
    c.rect(7, 8, 5, 6, PAL["amb_1"])
    c.rect(8, 8, 3, 2, PAL["amb_hi"])
    c.p(12, 10, PAL["amb_2"])
    c.sel_outline(PAL["ol_warm"], PAL["ol_soft"])
    c.save(os.path.join(OUT_SPR, "tavern_sign.png"))


def bake_bookstall():
    """76x64 scholar's rustic bookstall & parchment quest board."""
    c = Canvas(76, 64)
    c.rect(6, 57, 64, 5, hx("#1F2233", 100))

    # Wooden back wall & posts
    c.rect(8, 22, 60, 36, PAL["wood_dk"])
    c.rect(10, 24, 56, 32, PAL["wood_0"])
    for px in (8, 44, 64):
        c.rect(px, 16, 4, 44, PAL["wood_1"])
        c.vline(px + 1, 16, 44, PAL["wood_2"])

    # Book shelves packed with tiny low-sat colored pixel books (left bay x=12..44)
    book_cols = [PAL["red_0"], PAL["blue_0"], PAL["aut_1"], PAL["grass_2"], PAL["wall_2"], PAL["red_1"]]
    rng = random.Random(99)
    for sy in (29, 38, 47):
        c.rect(12, sy, 32, 2, PAL["wood_2"])
        bx = 13
        while bx < 42:
            bw = rng.choice([2, 3])
            bh = rng.choice([5, 6, 7])
            bc = rng.choice(book_cols)
            c.rect(bx, sy - bh, bw, bh, bc)
            c.p(bx, sy - bh + 1, PAL["wall_2"])
            bx += bw + 1

    # Wooden counter desk
    c.rect(10, 48, 36, 11, PAL["wood_1"])
    c.rect(10, 48, 36, 3, PAL["wood_hi"])
    # Open parchment book on counter
    c.rect(20, 46, 10, 4, PAL["wall_2"])
    c.vline(25, 46, 4, PAL["wood_0"])

    # Parchment Adventurer Notice Board (right bay x=48..64)
    c.rect(48, 26, 16, 20, PAL["wood_1"])
    c.rect(50, 28, 12, 16, PAL["wood_dk"])
    # 3 pinned notices
    c.rect(51, 29, 5, 6, PAL["wall_2"])
    c.rect(57, 30, 4, 5, PAL["amb_hi"])
    c.rect(52, 37, 8, 5, PAL["wall_1"])
    c.p(53, 29, PAL["red_1"])
    c.p(58, 30, PAL["red_1"])

    # Striped Sloped Fabric Awning (warm muted terracotta & cream)
    for ay in range(8, 23):
        left = 4 + (22 - ay) // 3
        right = 72 - (22 - ay) // 3
        for ax in range(left, right):
            stripe = ((ax - 4) // 7) % 2
            col = PAL["red_0"] if stripe == 0 else PAL["wall_1"]
            if ay > 19:
                col = PAL["red_dk"] if stripe == 0 else PAL["wall_sh"]
            c.p(ax, ay, col)
    # Scalloped awning trim
    for ax in range(5, 71, 4):
        c.rect(ax, 23, 3, 2, PAL["red_dk"] if ((ax - 4) // 7) % 2 == 0 else PAL["wall_sh"])

    # Warm hanging paper lantern under awning
    c.vline(38, 23, 3, PAL["ol_warm"])
    c.rect(36, 26, 5, 6, PAL["amb_1"])
    c.rect(37, 27, 3, 4, PAL["amb_hi"])

    c.sel_outline(PAL["ol_warm"], PAL["ol_soft"])
    c.save(os.path.join(OUT_SPR, "bookstall.png"))


def bake_bridge():
    """76x64 arched wooden-and-stone footbridge spanning the stream vertically/obliquely."""
    c = Canvas(76, 64)
    # Bridge runs vertically (north-south) or horizontally?
    # Let's make a clean horizontal-friendly OR vertical crossing bridge!
    # Wait: stream runs horizontally at y=294..340, while town->forest path runs horizontally
    # at y=236 AND a scenic stone-arch wooden bridge crosses the stream south at x=336..412!
    # Better yet: let's have the stream curve north-east at x=455..505 OR cross vertically so the
    # player WALKS DIRECTLY OVER THE BRIDGE to go from Town (left) to Moonlit Forest (right)!
    # Wait: if the stream runs horizontally at y=294..340 AND branches north at x=470, or if the
    # bridge spans a vertical creek channel at x=464..520, the player literally walks across the
    # wooden bridge with water rippling underneath! Let's build a horizontal crossing bridge (68x54)!
    c = Canvas(68, 54)
    # Stone bridge abutments left & right
    c.rect(0, 14, 10, 34, PAL["st_0"])
    c.rect(58, 14, 10, 34, PAL["st_0"])
    c.rect(0, 14, 10, 4, PAL["st_2"])
    c.rect(58, 14, 10, 4, PAL["st_2"])
    # Underside arch shadow & pilings
    c.rect(10, 36, 48, 10, PAL["wood_dk"])
    c.rect(18, 42, 5, 10, PAL["wood_0"])
    c.rect(45, 42, 5, 10, PAL["wood_0"])
    # Plank deck (slightly arched upward in middle by 2px)
    for px in range(6, 62):
        arch = -2 if 20 <= px <= 48 else (-1 if 12 <= px <= 56 else 0)
        dy = 16 + arch
        plank = PAL["wood_2"] if (px % 6) in (1, 2, 3) else PAL["wood_1"]
        if px % 6 == 0:
            plank = PAL["wood_dk"]
        c.rect(px, dy, 1, 24, plank)
        c.p(px, dy, PAL["wood_hi"])
        c.p(px, dy + 23, PAL["wood_dk"])
    # Top & bottom wooden handrails + posts
    for rail_y in (8, 34):
        for px in range(6, 62):
            arch = -2 if 20 <= px <= 48 else (-1 if 12 <= px <= 56 else 0)
            c.rect(px, rail_y + arch, 1, 3, PAL["wood_2"])
            c.p(px, rail_y + arch, PAL["wood_hi"])
        for post_x in (8, 22, 44, 58):
            arch = -2 if 20 <= post_x <= 48 else (-1 if 12 <= post_x <= 56 else 0)
            c.rect(post_x, rail_y - 2 + arch, 4, 11, PAL["wood_0"])
            c.rect(post_x + 1, rail_y - 2 + arch, 2, 9, PAL["wood_2"])
    # Two warm bridge post lanterns (top-left & top-right)
    for lx in (8, 58):
        c.rect(lx, 2, 4, 5, PAL["ol_cool"])
        c.rect(lx + 1, 3, 2, 3, PAL["amb_hi"])
    c.sel_outline(PAL["ol_warm"], PAL["ol_soft"])
    c.save(os.path.join(OUT_SPR, "bridge.png"))


def bake_ruin_arch():
    """76x84 ancient weathered moonlit stone ruin pillar + embedded glowing sword."""
    c = Canvas(76, 84)
    c.ellipse(38, 76, 30, 7, hx("#1F2233", 105))

    # Stepped ancient stone dais
    c.rect(8, 66, 60, 12, PAL["st_0"])
    c.rect(10, 66, 56, 3, PAL["st_2"])
    c.rect(16, 58, 44, 10, PAL["st_1"])
    c.rect(18, 58, 40, 3, PAL["st_hi"])

    # Tall cracked pillar on right-center (x=42..60, y=10..62)
    c.rect(42, 12, 18, 50, PAL["st_0"])
    c.rect(44, 14, 14, 46, PAL["st_1"])
    c.rect(44, 14, 4, 46, PAL["st_2"])
    # Pillar capital & cracks
    c.rect(39, 8, 24, 6, PAL["st_2"])
    c.hline(39, 8, 24, PAL["st_hi"])
    c.line(46, 26, 54, 32, PAL["st_dk"])
    c.line(52, 42, 58, 47, PAL["st_dk"])

    # Broken shorter pillar on left (x=14..28, y=34..62)
    c.rect(14, 36, 14, 26, PAL["st_0"])
    c.rect(16, 38, 10, 22, PAL["st_1"])
    c.rect(14, 34, 8, 4, PAL["st_2"])

    # Glowing ancient cyan rune carvings on tall pillar
    for ry in (22, 34, 46):
        c.rect(49, ry, 3, 1, PAL["cyan_0"])
        c.p(50, ry + 1, PAL["cyan_1"])
        c.rect(49, ry + 2, 3, 1, PAL["cyan_0"])

    # Draping moss vines over stone (low-sat woodland green)
    for vx, vy, rx, ry in ((44, 13, 6, 4), (56, 16, 5, 5), (46, 56, 7, 4), (19, 38, 5, 4)):
        c.ellipse(vx, vy, rx, ry, PAL["grass_0"])
        c.ellipse(vx - 1, vy - 1, rx - 2, max(1.5, ry - 1.5), PAL["grass_2"])

    # Giant Ancient Sword embedded diagonally in the dais (x=22..40, y=28..60)
    # Blade
    for i in range(22):
        bx = 24 + int(i * 0.65)
        by = 36 + i
        c.rect(bx, by, 4, 2, PAL["st_hi"])
        c.p(bx, by, PAL["cyan_1"])
        c.p(bx + 3, by, PAL["st_dk"])
    # Crossguard & hilt
    c.line(18, 40, 32, 32, PAL["st_2"])
    c.line(18, 41, 32, 33, PAL["st_0"])
    c.line(21, 29, 25, 36, PAL["wood_1"])
    c.rect(20, 27, 3, 3, PAL["amb_2"])

    c.sel_outline(PAL["ol_cool"], PAL["st_dk"])
    c.save(os.path.join(OUT_SPR, "ruin_arch.png"))


def bake_trees():
    """
    Bake 2 chunky-clustered tree species strictly matching 深空巨兽 foliage style:
    1) tree_autumn.png (68x78): Golden-ochre ginkgo with scalloped organic leaf clusters
    2) tree_pine.png (58x76): Twilight woodland pine with jagged natural bough fronds
    """
    # 1. Autumn Ginkgo Tree — irregular scalloped leaf bunches (NO smooth peanut ovals!)
    c = Canvas(68, 78)
    c.ellipse(34, 72, 18, 5, hx("#1F2233", 95))
    # Warm gnarled trunk & roots
    c.rect(29, 44, 9, 28, PAL["wood_0"])
    c.rect(31, 44, 5, 27, PAL["wood_1"])
    c.rect(32, 47, 2, 23, PAL["wood_2"])
    c.rect(25, 68, 6, 4, PAL["wood_0"])
    c.rect(37, 68, 6, 4, PAL["wood_0"])
    c.line(31, 48, 20, 39, PAL["wood_0"])
    c.line(37, 46, 47, 38, PAL["wood_0"])

    # Deep caramel underside clusters (many small overlapping bunches for organic scalloped rim!)
    sh_bunches = [
        (14, 41, 7, 6), (22, 45, 9, 6), (34, 47, 11, 6), (46, 45, 9, 6), (54, 40, 7, 6),
        (13, 33, 7, 7), (55, 33, 7, 7), (19, 24, 8, 7), (49, 24, 8, 7), (34, 18, 12, 9),
    ]
    for x, y, rx, ry in sh_bunches:
        c.ellipse(x, y, rx, ry, PAL["aut_sh"])

    mid_bunches = [
        (16, 38, 7, 6), (25, 42, 9, 6), (35, 43, 10, 6), (45, 42, 8, 6), (52, 37, 7, 5),
        (15, 30, 7, 6), (26, 33, 9, 7), (42, 33, 9, 7), (52, 30, 7, 6),
        (22, 22, 8, 7), (34, 24, 11, 8), (46, 22, 8, 7), (34, 14, 9, 6),
    ]
    for x, y, rx, ry in mid_bunches:
        c.ellipse(x, y, rx, ry, PAL["aut_0"])

    lit_bunches = [
        (17, 34, 6, 5), (27, 36, 8, 5), (42, 36, 7, 5), (50, 33, 6, 4),
        (19, 26, 7, 5), (32, 28, 9, 6), (45, 27, 7, 5),
        (26, 18, 7, 5), (36, 17, 8, 6), (44, 19, 6, 4), (33, 11, 7, 4),
    ]
    for x, y, rx, ry in lit_bunches:
        c.ellipse(x, y, rx, ry, PAL["aut_1"])

    crown_bunches = [
        (19, 24, 5, 3.5), (27, 16, 5.5, 4), (36, 14, 6.5, 4.5),
        (44, 18, 5, 3.5), (32, 25, 6, 4), (43, 26, 5, 3.5), (25, 34, 5, 3),
    ]
    for x, y, rx, ry in crown_bunches:
        c.ellipse(x, y, rx, ry, PAL["aut_2"])

    # Sunlit creamy-gold ginkgo leaf tips + tiny dark shadow notches for depth
    for x, y in ((33, 9), (38, 11), (25, 13), (44, 15), (19, 22), (31, 22), (46, 24), (24, 32)):
        c.rect(x, y, 3, 2, PAL["aut_hi"])
    for x, y in ((28, 30), (39, 31), (22, 39), (44, 39)):
        c.rect(x, y, 3, 2, PAL["aut_sh"])

    c.sel_outline(PAL["ol_warm"], PAL["aut_0"])
    c.save(os.path.join(OUT_SPR, "tree_autumn.png"))

    # 2. Twilight Woodland Pine — jagged hanging bough fronds (NO smooth concentric discs!)
    p = Canvas(58, 76)
    p.ellipse(29, 70, 15, 5, hx("#1F2233", 105))
    p.rect(25, 53, 8, 17, PAL["wood_dk"])
    p.rect(27, 53, 4, 16, PAL["wood_0"])

    # Draw 4 stepped jagged triangular pine tiers with scalloped needle-cluster undersides
    tier_specs = [
        # (top_y, bot_y, half_w_top, half_w_bot)
        (40, 58, 8, 24),
        (29, 46, 6, 20),
        (18, 34, 4, 15),
        (6, 22, 1, 10),
    ]
    for ty, by, hw0, hw1 in tier_specs:
        for y in range(ty, by + 1):
            t = (y - ty) / max(1.0, by - ty)
            hw = int(hw0 + (hw1 - hw0) * t)
            # Jagged scalloped bottom bough notches on last 3 rows
            for x in range(29 - hw, 29 + hw + 1):
                if y >= by - 2 and ((x + ty) % 5 in (0, 1)):
                    continue
                if y >= by - 3:
                    col = PAL["pine_sh"]
                elif x < 29 - hw * 0.25 and y < ty + (by - ty) * 0.65:
                    col = PAL["pine_2"]
                elif y < ty + (by - ty) * 0.55:
                    col = PAL["pine_1"]
                else:
                    col = PAL["pine_0"]
                p.p(x, y, col)
    p.sel_outline(PAL["ol_cool"], PAL["pine_0"])
    p.save(os.path.join(OUT_SPR, "tree_pine.png"))


def bake_campfire():
    """96x24 (4 frames of 24x24) crackling stone-ring campfire."""
    c = Canvas(96, 24)
    for f in range(4):
        ox = f * 24
        # Soft dark base + ring of 7 mossy cobblestones
        c.ellipse(ox + 12, 18, 9, 4.5, PAL["ol_warm"])
        stones = [(5, 17), (8, 20), (12, 21), (16, 20), (19, 17), (16, 15), (8, 15)]
        for sx, sy in stones:
            c.rect(ox + sx - 1, sy - 1, 3, 2, PAL["st_1"])
            c.p(ox + sx, sy - 1, PAL["st_2"])
        # Crossed oak logs
        c.line(ox + 7, 18, ox + 17, 14, PAL["wood_1"])
        c.line(ox + 7, 14, ox + 17, 18, PAL["wood_0"])
        c.rect(ox + 10, 15, 4, 3, PAL["amb_dk"])
        # Lively 4-frame leaping pixel flame
        sway = (0, 1, 0, -1)[f]
        h_add = (0, 2, 1, -1)[f]
        c.ellipse(ox + 12 + sway * 0.5, 13, 4.5, 5.5 + h_add * 0.5, PAL["amb_0"])
        c.ellipse(ox + 12 + sway, 12, 3.2, 4.5 + h_add * 0.4, PAL["amb_1"])
        c.ellipse(ox + 12 + sway * 0.5, 13.5, 2.0, 2.6, PAL["amb_2"])
        c.rect(ox + 11, 14, 2, 2, PAL["amb_hi"])
        # Tip lick + rising ember spark
        c.p(ox + 12 + sway * 2, 5 - max(0, h_add), PAL["amb_1"])
        spark_y = (4, 2, 6, 3)[f]
        spark_x = (15, 9, 14, 10)[f]
        c.p(ox + spark_x, spark_y, PAL["amb_hi"])
    c.save(os.path.join(OUT_SPR, "campfire.png"))


def bake_props_atlas():
    """
    128x64 props atlas (8x4 grid of 16x16 or 32x32 cells):
    (0,0) oak barrel 16x16
    (16,0) wooden crate 16x16
    (32,0) firewood stack 16x16
    (48,0) glowing cyan woodland mushrooms 16x16
    (64,0) mossy boulder 16x16
    (80,0) reed tuft 16x16
    (96,0) wooden signpost 16x24 (uses y=0..24)
    (112,0) stone lantern post 16x32 (uses y=0..32)
    (0,32) wooden park bench 32x16
    (32,32) wooden sitting log 24x16
    """
    c = Canvas(128, 64)

    # (0,0) Oak Barrel 16x16
    c.ellipse(8, 13, 5, 2, hx("#1F2233", 95))
    c.rect(4, 4, 8, 10, PAL["wood_0"])
    c.rect(5, 4, 6, 9, PAL["wood_1"])
    c.rect(6, 5, 3, 7, PAL["wood_2"])
    c.hline(4, 6, 8, PAL["st_dk"])
    c.hline(4, 11, 8, PAL["st_dk"])
    c.hline(5, 3, 6, PAL["wood_hi"])

    # (16,0) Wooden Crate 16x16
    c.rect(19, 13, 10, 2, hx("#1F2233", 95))
    c.rect(19, 4, 10, 10, PAL["wood_0"])
    c.rect(20, 5, 8, 8, PAL["wood_2"])
    c.line(20, 5, 27, 12, PAL["wood_1"])
    c.hline(19, 4, 10, PAL["wood_hi"])

    # (32,0) Firewood Stack 16x16
    for lx, ly in ((34, 11), (38, 11), (42, 11), (36, 8), (40, 8), (38, 5)):
        c.rect(lx, ly, 4, 3, PAL["wood_0"])
        c.rect(lx + 1, ly + 1, 2, 1, PAL["wood_hi"])

    # (48,0) Glowing Cyan Woodland Mushrooms 16x16
    for mx, my, r in ((53, 10, 3), (59, 11, 2.5), (56, 7, 2)):
        c.vline(mx, my, 4, PAL["wall_1"])
        c.ellipse(mx, my, r, r * 0.75, PAL["cyan_0"])
        c.p(mx - 1, my - 1, PAL["cyan_hi"])

    # (64,0) Mossy Boulder 16x16
    c.ellipse(72, 11, 6, 4.5, PAL["st_dk"])
    c.ellipse(72, 10, 5.5, 4, PAL["st_0"])
    c.ellipse(71, 9, 4, 2.5, PAL["st_2"])
    c.ellipse(70, 8, 3, 1.5, PAL["grass_1"])

    # (80,0) Reed Tuft 16x16
    for rx, h in ((83, 10), (86, 13), (89, 11), (92, 9)):
        c.line(rx, 14, rx + (1 if h > 10 else -1), 14 - h, PAL["grass_1"])
        c.p(rx + (1 if h > 10 else -1), 14 - h, PAL["aut_1"])

    # (96,0) Wooden Trail Signpost (16x24)
    c.rect(103, 6, 3, 17, PAL["wood_0"])
    c.rect(104, 6, 1, 16, PAL["wood_2"])
    c.rect(98, 7, 13, 5, PAL["wood_2"])
    c.hline(98, 7, 13, PAL["wood_hi"])
    c.p(111, 9, PAL["wood_2"])  # arrow tip pointing right to forest
    c.hline(100, 9, 7, PAL["ol_warm"])

    # (112,0) Stone Street Lantern Post (16x32)
    c.ellipse(120, 29, 5, 2, hx("#1F2233", 100))
    c.rect(118, 12, 4, 18, PAL["st_0"])
    c.rect(119, 12, 2, 17, PAL["st_2"])
    c.rect(116, 26, 8, 4, PAL["st_1"])
    # Lantern housing with warm amber core
    c.rect(116, 4, 8, 8, PAL["ol_cool"])
    c.rect(115, 2, 10, 3, PAL["st_2"])
    c.rect(118, 5, 4, 6, PAL["amb_1"])
    c.rect(119, 6, 2, 4, PAL["amb_hi"])

    # (0,32) Wooden Bench (32x16)
    c.rect(3, 44, 26, 2, hx("#1F2233", 95))
    c.rect(4, 34, 24, 4, PAL["wood_1"])
    c.rect(3, 39, 26, 4, PAL["wood_2"])
    c.hline(3, 39, 26, PAL["wood_hi"])
    c.rect(5, 42, 3, 4, PAL["wood_dk"])
    c.rect(24, 42, 3, 4, PAL["wood_dk"])

    # (32,32) Sitting Log by Campfire (24x16)
    c.ellipse(44, 44, 10, 3, hx("#1F2233", 90))
    c.rect(35, 37, 18, 7, PAL["wood_0"])
    c.rect(35, 37, 18, 3, PAL["wood_2"])
    c.ellipse(35, 40.5, 2, 3.5, PAL["wood_hi"])
    c.ellipse(53, 40.5, 2, 3.5, PAL["wood_dk"])

    c.save(os.path.join(OUT_SPR, "props_atlas.png"))


def bake_fg_foliage():
    """96x64 dark silhouette foreground foliage for corner parallax depth (1.15x)."""
    c = Canvas(96, 64)
    sil = hx("#171C2B", 235)
    sil2 = hx("#232C40", 230)
    # Left corner overhanging pine bough + fern fronds (0..48)
    for cx, cy, rx, ry in ((6, 56, 16, 10), (18, 58, 14, 9), (8, 44, 12, 8), (28, 60, 12, 7)):
        c.ellipse(cx, cy, rx, ry, sil)
        c.ellipse(cx + 1, cy - 2, rx - 4, max(2, ry - 3), sil2)
    # Right corner fern silhouettes (48..96)
    for cx, cy, rx, ry in ((90, 56, 16, 10), (76, 58, 14, 9), (88, 44, 12, 8), (66, 60, 12, 7)):
        c.ellipse(cx, cy, rx, ry, sil)
        c.ellipse(cx - 1, cy - 2, rx - 4, max(2, ry - 3), sil2)
    c.save(os.path.join(OUT_SPR, "fg_foliage.png"))


def bake_ui_and_light():
    """Crisp 16x16 UI icons & radial soft light disc for PointLight2D."""
    # 1. UI Icons (64x16): gear(0), heart(16), moon(32), sword(48)
    u = Canvas(64, 16)
    gold = PAL["amb_2"]
    cream = PAL["wall_2"]
    ol = PAL["ol_cool"]
    # Gear (0..16)
    u.ellipse(8, 8, 5, 5, cream)
    for dx, dy in ((0, -6), (0, 6), (-6, 0), (6, 0), (-4, -4), (4, -4), (-4, 4), (4, 4)):
        u.rect(7 + dx, 7 + dy, 2, 2, cream)
    u.ellipse(8, 8, 2.2, 2.2, ol)
    # Heart (16..32)
    u.ellipse(21, 6, 3, 3, PAL["red_1"])
    u.ellipse(26, 6, 3, 3, PAL["red_1"])
    for i in range(6):
        u.hline(19 + i, 8 + i, 10 - i * 2, PAL["red_1"])
    u.p(20, 5, PAL["amb_hi"])
    # Moon (32..48)
    u.ellipse(40, 8, 5, 5, gold)
    u.ellipse(42.5, 6.5, 4.2, 4.2, (0, 0, 0, 0))
    # Sword (48..64)
    u.line(52, 12, 60, 4, PAL["cyan_1"])
    u.line(53, 12, 60, 5, PAL["cyan_0"])
    u.line(51, 9, 56, 14, gold)
    u.save(os.path.join(OUT_UI, "ui_icons.png"))

    # 2. Smooth Radial Light Disc (128x128) for PointLight2D
    ld = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    lpx = ld.load()
    for y in range(128):
        for x in range(128):
            dx = (x - 63.5) / 63.5
            dy = (y - 63.5) / 63.5
            d = math.sqrt(dx * dx + dy * dy)
            if d < 1.0:
                val = int(((1.0 - d) ** 1.85) * 255)
                lpx[x, y] = (255, 255, 255, val)
    ld.save(os.path.join(OUT_SPR, "light_disc.png"))


if __name__ == "__main__":
    bake_far_sky()
    bake_world_ground()
    bake_tavern()
    bake_tavern_sign()
    bake_bookstall()
    bake_bridge()
    bake_ruin_arch()
    bake_trees()
    bake_campfire()
    bake_props_atlas()
    bake_fg_foliage()
    bake_ui_and_light()
    print("Baked all environment, architecture, tree, prop, and UI assets successfully.")
