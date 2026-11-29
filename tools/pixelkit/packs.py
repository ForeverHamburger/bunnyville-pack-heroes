#!/usr/bin/env python3
"""
Bunnyville v4 booster packs, 100% pure code (no AI images).

Outputs (staging, build/v4/packs/):
  packs_atlas.png   660x336  3 packs of 220x336 (0 meadow / 1 dewdrop / 2 sunlit legendary)
  card_back.png     80x118   collector card back (replaces HoloStage3D._bake_card_back_texture)
  card_frame_<rarity>.png 304x448  layer-4 card frame art, transparent window [28..276]x[54..240]
  review_2x.png     contact sheet

Pack layout contract (must match scripts/packs/*):
  * silhouette: top crimp y4..39 (x15..204, serrated top edge), step y40..43 (x18..201),
    body y44..291 (x21..198), step y292..295, bottom crimp y296..331 (serrated bottom edge).
  * tear seam: HoloStage3D.PACK_SEAM_V = 0.125 -> y = 42 (cap mesh = y0..42). The crimp strip and the
    perforation line are fully above y=42, so the curling cap carries the whole crimp.
  * front UV only samples u 0.052..0.948 (x 11..208); everything lives inside that.

Rendering: a small tone G-buffer ("Plate": ramp + tone per pixel) for the foil/frames so the foil sheen
pass can raise tones in hard bevelled bands; emblems are rendered with tools/pixelkit/engine.py.
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import Canvas  # noqa: E402
from palette import R, ramp, INK, SPARK, mix  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "v4", "packs")

PW, PH = 220, 336
SEAM_Y = 42

# ---------------------------------------------------------------------------
# pack-specific ramps (all from palette.ramp)
RP = {
    # 0 meadow
    "m_foil": ramp("#e3edc6", contrast=0.62, hue_shift=1.1),
    "m_frame": ramp("#5fae4e"),
    "m_seal": ramp("#4f9b45"),
    "m_crimp": ramp("#c9dcae", contrast=0.75, hue_shift=1.1),
    "m_sky": ramp("#f3efc4", contrast=0.55),
    "m_ray": ramp("#e6ecb0", contrast=0.55),
    "m_hill": ramp("#7cbc55", contrast=0.8),
    "m_hill2": ramp("#5c9e48", contrast=0.8),
    "wood_sword": ramp("#d9a462"),
    # 1 dewdrop
    "d_foil": ramp("#cdeaf8", contrast=0.62, hue_shift=1.1),
    "d_frame": ramp("#3f9ee6"),
    "d_seal": ramp("#2f86d6"),
    "d_crimp": ramp("#b2d7ef", contrast=0.75, hue_shift=1.1),
    "d_water": ramp("#8fd3f4", contrast=0.75),
    "d_crys": ramp("#3fb0ec", contrast=1.15),
    "d_drop": ramp("#7fd6f7", contrast=1.0),
    "sakura": ramp("#ffb3cc", contrast=0.8),
    # 2 sunlit legendary
    "s_foil": ramp("#f6e2b0", contrast=0.62, hue_shift=1.1),
    "s_frame": ramp("#f0b432", contrast=1.1),
    "s_seal": ramp("#e89c1c"),
    "s_crimp": ramp("#ecd09a", contrast=0.75, hue_shift=1.1),
    "s_sky": ramp("#f2a65e", contrast=0.6),
    "s_ray": ramp("#ffc870", contrast=0.6),
    "s_rose": ramp("#d9736e", contrast=0.8),
    "s_field": ramp("#6b3a8f"),
    "gold": R["gold"],
    "ruby": R["ruby"],
}


# ---------------------------------------------------------------------------
class Plate:
    """Tone G-buffer: each pixel = (ramp, tone, tag) or flat colour. Tones 0..5 index the ramp."""

    def __init__(self, w, h):
        self.W, self.H = w, h
        n = w * h
        self.r = [None] * n
        self.t = [0] * n
        self.tag = [None] * n
        self.flat = [None] * n

    def ok(self, x, y):
        return 0 <= x < self.W and 0 <= y < self.H

    def put(self, x, y, rp, t, tag=None):
        if self.ok(x, y):
            i = y * self.W + x
            self.r[i], self.t[i], self.flat[i] = rp, max(0, min(5, t)), None
            if tag is not None:
                self.tag[i] = tag

    def col(self, x, y, c, tag=None):
        if self.ok(x, y):
            i = y * self.W + x
            self.flat[i] = c
            if self.r[i] is None:
                self.r[i] = (c,) * 6
            if tag is not None:
                self.tag[i] = tag

    def shift(self, x, y, d, tags=None, floor=1):
        if self.ok(x, y):
            i = y * self.W + x
            if self.r[i] is None or self.flat[i] is not None or self.t[i] == 0:
                return
            if tags is not None and self.tag[i] not in tags:
                return
            self.t[i] = max(floor, min(5, self.t[i] + d))

    def filled(self, x, y):
        return self.ok(x, y) and self.r[y * self.W + x] is not None

    def gettag(self, x, y):
        return self.tag[y * self.W + x] if self.ok(x, y) else None

    def image(self):
        im = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        p = im.load()
        for i in range(self.W * self.H):
            if self.r[i] is None:
                continue
            c = self.flat[i] if self.flat[i] is not None else self.r[i][self.t[i]]
            p[i % self.W, i // self.W] = (c[0], c[1], c[2], 255)
        return im


def ink_of(rp, k=0.55):
    return mix(rp[0], INK, k)


# ---------------------------------------------------------------------------
# silhouette
def row_span(y):
    """(x0, x1) inclusive filled span of the pack silhouette on row y (ignoring the serration), or None."""
    if y < 4 or y > 331:
        return None
    if y <= 39 or y >= 296:
        return 15, 204
    if y <= 43 or y >= 292:
        return 18, 201
    return 21, 198


TOOTH = [7, 6, 5, 4, 4, 5]  # serrated edge (period 6): top y per column phase; peaks 2px wide


def in_pack(x, y):
    s = row_span(y)
    if s is None or x < s[0] or x > s[1]:
        return False
    u = (x - 15) % 6
    if y < 8 and y < TOOTH[u]:
        return False
    if y > 327 and (335 - y) < TOOTH[u]:
        return False
    return True


# ---------------------------------------------------------------------------
# foil crimp strip
RIB = [4, 5, 4, 4, 3, 3, 3, 3, 3, 2, 2, 1]  # 12px rounded vertical crimp rib (lit left)


def draw_crimp(pl, foil, seal, top=True):
    for yy in range(4, 40):
        y = yy if top else 335 - yy
        for x in range(15, 205):
            if not in_pack(x, y):
                continue
            t = RIB[(x - 15) % 12]
            if yy >= 22 and yy < 28 and t > 1:  # strip curves away from the light toward the seal
                t -= 1
            rp, tg = foil, "crimp"
            if 28 <= yy <= 33:  # coloured heat-seal band (flatter ribs)
                rp, tg = seal, "seal"
                t = 3 if t >= 3 else 2
                if yy == 28:
                    t = 4 if RIB[(x - 15) % 12] >= 3 else 3
                if yy == 33:
                    t = 2 if RIB[(x - 15) % 12] >= 3 else 1
            if yy in (12, 13, 22, 23) and t >= 3:  # micro crimp groove rows
                t -= 1
            if yy == 39:
                t = 1
            if top and yy == 37 and (x - 15) % 4 < 2:  # tear perforation (above the seam y=42)
                t = 1
            pl.put(x, y, rp, t, tg)
        # top edge of the teeth catches light
    for x in range(15, 205):
        u = (x - 15) % 6
        y = TOOTH[u] if top else 335 - TOOTH[u]
        if pl.filled(x, y):
            pl.shift(x, y, 1 if top else -1)


# ---------------------------------------------------------------------------
def draw_body(pl, foil):
    for y in range(40, 296):
        s = row_span(y)
        for x in range(s[0], s[1] + 1):
            t = 3
            pl.put(x, y, foil, t, "foil")
    # bevel: lit left/top-left, shaded right/bottom; shadow cast by the crimp strip lip
    for y in range(40, 296):
        x0, x1 = row_span(y)
        pl.put(x0, y, foil, 5, "foil")
        pl.put(x0 + 1, y, foil, 4, "foil")
        pl.put(x1, y, foil, 1, "foil")
        pl.put(x1 - 1, y, foil, 2, "foil")
    for x in range(18, 202):
        pl.put(x, 40, foil, 1, "foil")
        pl.put(x, 41, foil, 2, "foil")
        pl.put(x, 294, foil, 4, "foil")
        pl.put(x, 295, foil, 2, "foil")
    for x in range(21, 199):
        pl.put(x, 44, foil, 2, "foil")
        pl.put(x, 291, foil, 2, "foil")


def bevel_frame(pl, x0, y0, x1, y1, rp, tag="frame", width=3):
    """Pixel metal frame: 1px dark line, `width` px bevel (lit top/left, shaded bottom/right), 1px inner line."""
    def ring(k, tl, br):
        for x in range(x0 + k, x1 - k + 1):
            pl.put(x, y0 + k, rp, tl, tag)
            pl.put(x, y1 - k, rp, br, tag)
        for y in range(y0 + k, y1 - k + 1):
            pl.put(x0 + k, y, rp, tl, tag)
            pl.put(x1 - k, y, rp, br, tag)
        # diagonal miter: top-right and bottom-left corners split
        for j in range(width + 2):
            if k <= j:
                pl.put(x1 - k, y0 + k, rp, (tl + br) // 2 + 1, tag)
                pl.put(x0 + k, y1 - k, rp, (tl + br) // 2, tag)
    ring(0, 0, 0)
    tones = [(5, 2), (4, 3), (3, 2), (4, 2)][:width]
    for k, (a, b) in enumerate(tones):
        ring(k + 1, a, b)
    ring(width + 1, 1, 1)


def rivet(pl, cx, cy, rp, tag="rivet"):
    pts = {(-1, -1): 0, (0, -1): 0, (1, -1): 0, (-1, 0): 0, (0, 0): 0, (1, 0): 0, (-1, 1): 0, (0, 1): 0, (1, 1): 0}
    for (dx, dy) in pts:
        pl.put(cx + dx, cy + dy, rp, 3, tag)
    pl.put(cx - 1, cy - 1, rp, 5, tag)
    pl.put(cx, cy - 1, rp, 4, tag)
    pl.put(cx - 1, cy, rp, 4, tag)
    pl.put(cx + 1, cy + 1, rp, 1, tag)
    pl.put(cx + 1, cy, rp, 2, tag)
    pl.put(cx, cy + 1, rp, 2, tag)
    for (dx, dy) in ((-2, 0), (2, 0), (0, -2), (0, 2), (-2, -1), (-1, -2), (1, -2), (2, -1), (-2, 1), (-1, 2), (1, 2), (2, 1)):
        pl.put(cx + dx, cy + dy, rp, 0, tag)


def diamond(pl, cx, cy, r, rp, tag="gem"):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            d = abs(dx) + abs(dy)
            if d > r:
                continue
            if d == r:
                t = 0
            elif dx + dy < -1:
                t = 5 if d >= r - 2 and dx + dy < -2 else 4
            elif dx + dy > 1:
                t = 2 if d < r - 1 else 1
            else:
                t = 3
            pl.put(cx + dx, cy + dy, rp, t, tag)
    pl.put(cx - r // 2, cy - r // 2 + 1, rp, 5, tag)


def sheen(pl, bands, tags=("foil", "panel", "frame", "seal")):
    """Hard bevelled foil glare bands along '/' diagonals: d = x + 0.5*y. bands: (d0, d1, lift)."""
    for y in range(pl.H):
        for x in range(pl.W):
            i = y * pl.W + x
            if pl.r[i] is None or pl.tag[i] not in tags:
                continue
            d = x + 0.5 * y
            for (d0, d1, lift) in bands:
                if d0 <= d < d1:
                    lead = 2 if (d - d0) < 1.5 and lift > 0 else lift
                    pl.shift(x, y, lead, floor=1)
                    break


def emboss_shadow(pl, img, ox, oy, d=(2, 2), amt=-1, tags=("panel", "frame", "foil", "medal")):
    """Emblem drop shadow onto the plate (raised/embossed look), offset down-right (key light top-left)."""
    a = img.split()[3].load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if a[x, y] < 128:
                continue
            tx, ty = x + d[0], y + d[1]
            if 0 <= tx < w and 0 <= ty < h and a[tx, ty] >= 128:
                continue
            pl.shift(ox + tx, oy + ty, amt, tags=tags)


def paste(base, img, ox, oy):
    base.alpha_composite(img, (ox, oy))


# ---------------------------------------------------------------------------
# engine emblems
def leaf(cv, bx, by, dx, dy, rx, ry, rp, mat="leaf", tex="leaf", seed=0, part=None, pear=-0.45):
    l = math.hypot(dx, dy) or 1.0
    dx, dy = dx / l, dy / l
    rot = math.atan2(-dx, dy)
    return cv.ellipsoid(bx + dx * ry * 0.9, by + dy * ry * 0.9, rx, ry, rp, mat, rot=rot, pear=pear, tex=tex, seed=seed,
                        bulge=0.9, part=part)


def wreath(cv, cx, cy, rad, rps, mat="leaf", tex="leaf", n=7, a0=100.0, a1=242.0, s0=1.0, s1=0.7, stem=None,
           berries=None):
    for side in (-1, 1):
        def P(th):
            x = cx + rad * math.cos(math.radians(th))
            y = cy + rad * math.sin(math.radians(th))
            return (x if side < 0 else 2 * cx - x), y
        items = []
        for i in range(n):
            t = i / (n - 1)
            th = a0 + (a1 - a0) * t
            bx, by = P(th)
            tx, ty = -math.sin(math.radians(th)), math.cos(math.radians(th))
            if side > 0:
                tx = -tx
            s = s0 + (s1 - s0) * t
            items.append((t, bx, by, tx, ty, s, i))
        # stem
        if stem is not None:
            pid = cv.part()
            pts = [P(a0 + (a1 - a0) * k / 10) for k in range(11)]
            for k in range(10):
                r0 = 2.0 - 0.9 * k / 10
                cv.capsule(pts[k][0], pts[k][1], pts[k + 1][0], pts[k + 1][1], r0, r0 - 0.09, stem, "wood", part=pid)
        # leaves: top first so the lower (bigger) ones overlap in front
        for (t, bx, by, tx, ty, s, i) in reversed(items):
            ang = 0.62
            for k, sgn in enumerate((1, -1)):
                # rotate tangent outward / inward
                c, sn = math.cos(ang * sgn * side), math.sin(ang * sgn * side)
                ddx, ddy = tx * c - ty * sn, tx * sn + ty * c
                rp = rps[(i + k) % len(rps)]
                leaf(cv, bx, by, ddx, ddy, 3.6 * s, 7.6 * s, rp, mat, tex, seed=i * 7 + k)
            if berries and i % 3 == 1:
                ox, oy = -ty * 5 * side, tx * 5 * side
                sakura(cv, bx + ox, by + oy, 4.2, berries, rot=i * 0.7)
        # tip bud
        bx, by = P(a1 + 6)
        tx, ty = -math.sin(math.radians(a1)), math.cos(math.radians(a1))
        if side > 0:
            tx = -tx
        leaf(cv, bx, by, tx, ty, 2.8 * s1, 6.0 * s1, rps[0], mat, tex, seed=99)


def bow(cv, cx, cy, rp):
    # ribbon tails, loops, knot
    cv.ribbon([(cx - 2, cy + 2), (cx - 8, cy + 10), (cx - 12, cy + 18)], [2.6, 2.8, 2.6], rp, "cloth", flat=0.6)
    cv.ribbon([(cx + 2, cy + 2), (cx + 8, cy + 10), (cx + 11, cy + 19)], [2.6, 2.8, 2.6], rp, "cloth", flat=0.6)
    cv.ellipsoid(cx - 7, cy - 1, 6.5, 4.2, rp, "cloth", rot=0.25)
    cv.ellipsoid(cx + 7, cy - 1, 6.5, 4.2, rp, "cloth", rot=-0.25)
    cv.ellipsoid(cx, cy, 3.2, 3.4, rp, "cloth")


def emblem_meadow():
    W, H = 132, 150
    cv = Canvas(W, H)
    cx, cy = 66, 76
    wreath(cv, cx, cy, 45, [R["leaf"], R["leaf_dark"], R["moss"]], n=10, s0=1.3, s1=0.85, a0=98, a1=246,
           stem=R["bark"], berries=R["mush_cap_dot"])
    # wooden sword (vertical, point up)
    wood = RP["wood_sword"]
    tip_y, guard_y = 14, 104
    blade = cv.poly([(cx, tip_y), (cx + 8, tip_y + 12), (cx + 8, guard_y - 4), (cx - 8, guard_y - 4), (cx - 8, tip_y + 12)],
                    wood, "wood", bevel=3.2, tex="wood", seed=3)
    # central fuller groove (decal keeps the bevel normals)
    cv.box(cx + 0.5, (tip_y + guard_y) / 2 + 4, 1.0, (guard_y - tip_y) / 2 - 14, R["wood"], "wood", rad=0.5, bevel=0,
           clip=blade, keep_normal=True)
    # notch scratches for a hand-carved toy look
    for (yy, k) in ((44, 1), (62, -1), (80, 1)):
        cv.tone_px(cx + 5 * k, yy, 2, part=blade)
        cv.tone_px(cx + 4 * k, yy + 1, 2, part=blade)
    # crossguard + gem
    cv.box(cx, guard_y, 19, 4.2, R["wood"], "wood", rad=2.5, bevel=2.2, tex="wood", seed=5)
    cv.ellipsoid(cx - 19, guard_y, 3.6, 4.6, R["wood"], "wood")
    cv.ellipsoid(cx + 19, guard_y, 3.6, 4.6, R["wood"], "wood")
    cv.ellipsoid(cx, guard_y, 3.6, 3.6, R["emerald"], "gem")
    # grip with leather wrap
    grip = cv.capsule(cx, guard_y + 5, cx, guard_y + 19, 3.4, 3.4, R["leather_dark"], "cloth")
    for k in range(4):
        y = guard_y + 6 + k * 4
        for dx in range(-3, 4):
            cv.tone_px(cx + dx, y + (dx + 3) // 3, 4 if dx < 0 else 3, part=grip)
    cv.ellipsoid(cx, guard_y + 24, 5.2, 4.8, R["wood"], "wood", tex="wood", seed=9)
    # bow tying the wreath
    bow(cv, cx, cy + 46, R["cloth_red"])
    return cv.bake()


def drop(cv, cx, cy, r, rp, mat="jelly"):
    pid = cv.ellipsoid(cx, cy, r, r, rp, mat)
    cv.ribbon([(cx, cy - r * 0.3), (cx, cy - r * 1.3), (cx, cy - r * 2.1)], [r * 0.92, r * 0.55, 0.6], rp, mat, part=pid)
    return pid


def teardrop_pts(cx, cy, r, tip, n=14):
    pts = [(cx, cy - tip)]
    a_start, a_end = -62.0, 242.0
    for k in range(n + 1):
        a = math.radians(a_start + (a_end - a_start) * k / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def emblem_dew():
    W, H = 132, 150
    cv = Canvas(W, H)
    cx, cy = 66, 98
    crys = RP["d_crys"]
    r = 27
    big = cv.ellipsoid(cx, cy, r, r, crys, "jelly", pear=0.06)
    cv.ribbon([(cx, cy - r * 0.35), (cx, cy - r * 1.25), (cx + 1, cy - r * 2.05)], [r * 0.93, r * 0.52, 1.2], crys,
              "jelly", part=big)
    # inner caustic: brighter core lower-right (light refracted through the drop)
    cv.ellipsoid(cx + 6, cy + 9, 14, 12, ramp("#7fd8fa", contrast=1.0), "jelly", clip=big, keep_normal=True)
    # window reflection: crescent hugging the upper-left rim + glint dots
    hi = R["ice"][5]
    for k in range(-70, 40):
        a = math.radians(180 + k * 0.9)
        for rr in (r - 5, r - 6):
            cv.px(cx + math.cos(a) * rr, cy + math.sin(a) * rr, hi, part=big)
    for k in range(9):
        cv.px(cx - 6 + k * 0.45, cy - 30 + k * 2.2, hi, part=big)
        cv.px(cx - 5 + k * 0.45, cy - 30 + k * 2.2, hi, part=big)
    cv.rectf(cx - 14, cy - 15, cx - 12, cy - 12, SPARK, part=big)
    cv.px(cx - 11, cy - 16, SPARK, part=big)
    cv.px(cx + 15, cy + 15, SPARK, part=big)
    cv.px(cx + 16, cy + 14, SPARK, part=big)
    cv.px(cx + 17, cy + 12, SPARK, part=big)
    # small satellite droplets
    drop(cv, cx - 42, cy - 10, 6.0, RP["d_drop"])
    drop(cv, cx + 41, cy - 24, 5.0, RP["d_drop"])
    drop(cv, cx + 36, cy + 22, 3.6, RP["d_drop"])
    drop(cv, cx - 33, cy + 28, 3.4, RP["d_drop"])
    return cv.bake()


def sakura(cv, cx, cy, r, rp, rot=0.0, centre=True):
    for k in range(5):
        a = rot + k * 2 * math.pi / 5 - math.pi / 2
        px_, py_ = cx + math.cos(a) * r * 0.62, cy + math.sin(a) * r * 0.62
        pid = cv.ellipsoid(px_, py_, r * 0.42, r * 0.56, rp, "cloth", rot=a + math.pi / 2, pear=-0.25)
        # heart notch at the petal tip
        tx, ty = cx + math.cos(a) * (r * 1.12), cy + math.sin(a) * (r * 1.12)
        cv.tone_px(tx, ty, 1, part=pid)
    if centre:
        cv.ellipsoid(cx, cy, max(1.5, r * 0.26), max(1.5, r * 0.26), R["flower_yellow"], "cloth")
        for k in range(5):
            a = rot + (k + 0.5) * 2 * math.pi / 5 - math.pi / 2
            cv.px(cx + math.cos(a) * r * 0.42, cy + math.sin(a) * r * 0.42, rp[1])


def corner_sakura(flip=False):
    W = 34
    cv = Canvas(W, W)
    leafr = R["leaf"]
    leaf(cv, 12, 12, 1, -0.6, 2.6, 6, leafr, seed=1)
    leaf(cv, 12, 12, -0.5, 1, 2.6, 6, leafr, seed=2)
    sakura(cv, 21, 20, 8.5, RP["sakura"], rot=0.2)
    sakura(cv, 9, 9, 6.0, RP["sakura"], rot=0.6)
    cv.ellipsoid(25, 7, 2.6, 3.0, RP["sakura"], "cloth")
    im = cv.bake()
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


def corner_leaves(flip=False):
    W = 30
    cv = Canvas(W, W)
    for k, (dx, dy) in enumerate(((1, 0.15), (0.75, 0.75), (0.15, 1))):
        leaf(cv, 6, 6, dx, dy, 3.2, 8.0, [R["leaf"], R["leaf_dark"], R["moss"]][k], seed=k)
    cv.ellipsoid(7, 7, 3.2, 3.2, R["mush_red"], "jelly")
    im = cv.bake()
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


def crown(cv, cx, cy, s=1.0):
    gold = R["gold"]
    # velvet cap behind the points
    cv.ellipsoid(cx, cy - 10 * s, 20 * s, 12 * s, R["cloth_red"], "cloth", tex="cloth")
    pts = [(-26, -3), (-27, -22), (-17, -11), (-12, -27), (-5, -12), (0, -32), (5, -12), (12, -27), (17, -11), (27, -22),
           (26, -3)]
    cv.poly([(cx + x * s, cy + y * s) for (x, y) in pts], gold, "metal", bevel=2.6)
    for (x, y, r) in ((-27, -23, 3.0), (-12, -28, 3.2), (0, -34, 3.8), (12, -28, 3.2), (27, -23, 3.0)):
        cv.ellipsoid(cx + x * s, cy + y * s, r * s, r * s, R["wool"] if x else R["ruby"], "jelly" if x else "gem")
    band = cv.box(cx, cy, 28 * s, 6.5 * s, gold, "metal", rad=2.5, bevel=2.5)
    cv.box(cx, cy, 28 * s, 1.0, R["bronze"], "metal", rad=0.5, bevel=0, clip=band, keep_normal=True)
    cv.ellipsoid(cx, cy, 4.6 * s, 5.0 * s, R["ruby"], "gem")
    cv.ellipsoid(cx - 16 * s, cy, 3.4 * s, 3.4 * s, R["sapphire"], "gem")
    cv.ellipsoid(cx + 16 * s, cy, 3.4 * s, 3.4 * s, R["emerald"], "gem")


def emblem_sunlit():
    W, H = 140, 160
    cv = Canvas(W, H)
    cx, cy = 70, 92
    gold = R["gold"]
    # golden laurel hugging the medallion
    wreath(cv, cx, cy, 44, [gold, ramp("#f7c64a", contrast=1.1)], mat="cloth", tex=None, n=9, a0=100, a1=232,
           s0=0.95, s1=0.7)
    # medallion: gold rim + plum field
    cv.ellipsoid(cx, cy, 37, 37, gold, "metal", bulge=0.55)
    cv.ellipsoid(cx, cy, 30, 30, RP["s_field"], "cloth", bulge=0.35, tex="cloth")
    # gold bunny relief (chibi silhouette sitting, facing right)
    body = cv.ellipsoid(cx - 4, cy + 15, 14, 10, gold, "metal", pear=0.25)
    cv.ellipsoid(cx - 17, cy + 17, 4.5, 4.5, gold, "metal", part=body)  # tail puff
    ear_b = cv.ribbon([(cx - 3, cy - 9), (cx - 8, cy - 19), (cx - 9, cy - 27)], [3.6, 4.0, 2.4], gold, "metal",
                      shade_bias=-0.08)
    ear_f = cv.ribbon([(cx + 6, cy - 10), (cx + 9, cy - 20), (cx + 14, cy - 27)], [3.8, 4.2, 2.4], gold, "metal")
    cv.ribbon([(cx + 7, cy - 13), (cx + 9, cy - 20), (cx + 13, cy - 25)], [1.3, 1.7, 0.8], R["bronze"], "metal",
              clip=ear_f, keep_normal=True)
    head = cv.ellipsoid(cx + 3, cy - 1, 13, 11, gold, "metal", pear=0.15)
    cv.ellipsoid(cx + 9, cy + 23, 5, 3.2, gold, "metal")  # front paw
    # engraved face (eye + nose) and blush
    for (ex, ey) in ((cx + 9, cy - 3), (cx + 9, cy - 2), (cx + 9, cy - 1), (cx + 10, cy - 3), (cx + 10, cy - 2)):
        cv.px(ex, ey, RP["s_field"][1])
    cv.px(cx + 10, cy - 3, R["gold"][5])
    cv.px(cx + 15, cy + 3, gold[1])
    cv.tint(cx + 10, cy + 4, 2.6, 1.6, R["blush"][3], 0.45, part=head)
    # crown crest on top of the medallion
    crown(cv, cx, cy - 40, 0.9)
    return cv.bake()


def brand_badge(rp_plate):
    """Tiny Bunnyville bunny-head mark (text-free brand)."""
    W, H = 26, 24
    cv = Canvas(W, H)
    fur, pink = R["fur_white"], R["ear_pink"]
    e1 = cv.ribbon([(9, 12), (7, 6), (8, 2)], [2.6, 2.6, 1.6], fur, "fur")
    e2 = cv.ribbon([(16, 12), (18, 6), (19, 2)], [2.6, 2.6, 1.6], fur, "fur")
    cv.ribbon([(9, 10), (7.5, 6), (8, 3)], [1.0, 1.1, 0.6], pink, "skin", clip=e1, keep_normal=True)
    cv.ribbon([(16, 10), (18, 6), (19, 3)], [1.0, 1.1, 0.6], pink, "skin", clip=e2, keep_normal=True)
    head = cv.ellipsoid(13, 15.5, 8, 6.5, fur, "fur", pear=0.15)
    cv.px(10, 15, INK)
    cv.px(10, 16, INK)
    cv.px(16, 15, INK)
    cv.px(16, 16, INK)
    cv.px(13, 17, pink[2])
    cv.tint(8.5, 18, 1.8, 1.2, R["blush"][3], 0.5, part=head)
    cv.tint(17.5, 18, 1.8, 1.2, R["blush"][3], 0.5, part=head)
    return cv.bake()


def banner(width, rp, pips, pip_rp, star=False):
    """Text-free scroll banner with rarity pips."""
    W, H = width, 30
    cv = Canvas(W, H)
    cx = W // 2
    # folded tails behind (darker)
    for sgn in (-1, 1):
        x_end = cx + sgn * (W // 2 - 3)
        x_in = cx + sgn * (W // 2 - 20)
        cv.poly([(x_in, 10), (x_end, 10), (x_end - sgn * 6, 16), (x_end, 22), (x_in, 22)], rp, "cloth", bevel=1.5,
                shade_bias=-0.22)
    main = cv.ribbon([(cx - W // 2 + 15, 13), (cx, 17), (cx + W // 2 - 15, 13)], [7, 7, 7], rp, "cloth", flat=0.85,
                     tex="cloth", cap=False)
    # stitched trim lines
    for x in range(cx - W // 2 + 16, cx + W // 2 - 15):
        t = (x - cx) / (W / 2 - 15)
        yc = 13 + 4 * (1 - t * t)
        cv.tone_px(x, yc - 5, 4, part=main)
        if x % 3:
            cv.tone_px(x, yc + 5, 2, part=main)
    # pips
    gap = 13
    x0 = cx - (pips - 1) * gap / 2
    for k in range(pips):
        x = x0 + k * gap
        if star:
            cv.poly([(x, 9.5), (x + 2, 14), (x + 6, 14.5), (x + 3, 17.5), (x + 4, 22), (x, 19.5), (x - 4, 22), (x - 3, 17.5),
                     (x - 6, 14.5), (x - 2, 14)], pip_rp, "metal", bevel=1.6)
        else:
            cv.poly([(x, 10.5), (x + 5, 16), (x, 21.5), (x - 5, 16)], pip_rp, "gem", facets=True)
    return cv.bake()


# ---------------------------------------------------------------------------
# panels (backgrounds inside the frame)
PX0, PY0, PX1, PY1 = 34, 58, 185, 277  # panel interior (inclusive)
FX0, FY0, FX1, FY1 = 28, 52, 191, 283  # frame outer rect
EC_X, EC_Y = 110, 162  # emblem centre


def panel_meadow(pl):
    sky, ray, hill, hill2 = RP["m_sky"], RP["m_ray"], RP["m_hill"], RP["m_hill2"]
    for y in range(PY0, PY1 + 1):
        for x in range(PX0, PX1 + 1):
            a = math.atan2(y - EC_Y, x - EC_X)
            k = int((a + math.pi) / (2 * math.pi) * 20) % 2
            t = 4 if k == 0 else 3
            rp = sky if k == 0 else ray
            # sky vignette rings (hard) toward the panel edges
            d = math.hypot((x - EC_X) / 1.0, (y - EC_Y) / 1.35)
            if d > 92:
                t -= 1
            pl.put(x, y, rp, t, "panel")
    # rolling hills at the bottom
    for x in range(PX0, PX1 + 1):
        h1 = 250 + int(6 * math.sin((x - 20) / 19.0) + 3 * math.sin(x / 7.3))
        h2 = 260 + int(5 * math.sin((x + 40) / 15.0))
        for y in range(h1, PY1 + 1):
            t = 4 if y == h1 else (3 if y < h1 + 6 else 2)
            pl.put(x, y, hill2, t, "panel")
        for y in range(h2, PY1 + 1):
            t = 5 if y == h2 else (4 if y < h2 + 3 else 3)
            pl.put(x, y, hill, t, "panel")
    # grass tufts + tiny flowers on the front hill
    for x in range(PX0 + 3, PX1 - 2, 9):
        h2 = 260 + int(5 * math.sin((x + 40) / 15.0))
        pl.put(x, h2 - 1, hill, 4, "panel")
        pl.put(x + 1, h2 - 2, hill, 5, "panel")
        pl.put(x + 2, h2 - 1, hill, 4, "panel")
        if (x // 9) % 3 == 1:
            fr = R["flower_yellow"] if (x // 9) % 2 else R["flower_pink"]
            pl.put(x + 5, h2 + 4, fr, 4, "panel")
            pl.put(x + 4, h2 + 5, fr, 3, "panel")
            pl.put(x + 6, h2 + 5, fr, 3, "panel")
            pl.put(x + 5, h2 + 6, fr, 3, "panel")
            pl.put(x + 5, h2 + 5, R["fur_white"], 5, "panel")


def panel_dew(pl):
    wat = RP["d_water"]
    for y in range(PY0, PY1 + 1):
        band = (y - PY0) * 5 // (PY1 - PY0 + 1)  # 5 hard bands light->deep
        t = [5, 4, 4, 3, 3][band]
        for x in range(PX0, PX1 + 1):
            tt = t
            # dithered-free wave edge between bands
            yb = PY0 + (band + 1) * (PY1 - PY0 + 1) / 5
            if band < 4 and yb - y < 2 + 1.5 * math.sin(x / 6.0 + band):
                tt = [5, 4, 4, 3, 3][band + 1]
            pl.put(x, y, wat, tt, "panel")
    # ripple rings under the crystal
    for (rx, ry, t) in ((56, 11, 5), (40, 8, 5), (25, 5, 4)):
        for k in range(360):
            a = math.radians(k)
            x = int(round(EC_X + rx * math.cos(a)))
            y = int(round(226 + ry * math.sin(a)))
            if PX0 <= x <= PX1 and PY0 <= y <= PY1:
                pl.put(x, y, wat, t, "panel")
                if math.sin(a) > 0.2:
                    pl.put(x, y + 1, wat, 2, "panel")
    # bubbles
    for (x, y, r) in ((50, 84, 3), (62, 104, 2), (168, 96, 3), (158, 124, 2), (172, 200, 2), (46, 190, 2), (54, 226, 3)):
        for dy in range(-r - 1, r + 2):
            for dx in range(-r - 1, r + 2):
                d = math.hypot(dx, dy)
                if r - 0.5 <= d <= r + 0.5:
                    pl.put(x + dx, y + dy, wat, 5 if dx + dy < 0 else 2, "panel")
        pl.put(x - r // 2, y - r // 2, wat, 5, "panel")


def panel_sunlit(pl):
    sky, ray = RP["s_sky"], RP["s_ray"]
    for y in range(PY0, PY1 + 1):
        for x in range(PX0, PX1 + 1):
            a = math.atan2(y - EC_Y, x - EC_X)
            k = int((a + math.pi) / (2 * math.pi) * 24) % 2
            d = math.hypot(x - EC_X, (y - EC_Y) * 0.85)
            if k == 0:
                rp, t = ray, (4 if d < 72 else 3)
            else:
                rp, t = sky, (3 if d < 72 else 2)
            if d > 100:
                rp, t = RP["s_rose"], (3 if k == 0 else 2)
            pl.put(x, y, rp, t, "panel")
    # star dust
    for (x, y) in ((44, 70), (176, 80), (52, 132), (170, 150), (40, 240), (180, 236), (64, 262), (160, 266), (100, 70)):
        pl.put(x, y, ray, 5, "panel")


# ---------------------------------------------------------------------------
def sparkle(base, cx, cy, size, col=SPARK, core=None):
    p = base.load()
    def s(x, y, c):
        if 0 <= x < base.width and 0 <= y < base.height:
            p[x, y] = (c[0], c[1], c[2], 255)
    for k in range(1, size + 1):
        c = col if k < size else mix(col, (255, 210, 120), 0.5)
        s(cx + k, cy, c)
        s(cx - k, cy, c)
        s(cx, cy + k, c)
        s(cx, cy - k, c)
    if size >= 3:
        for (dx, dy) in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            s(cx + dx, cy + dy, mix(col, (255, 220, 140), 0.35))
    s(cx, cy, core or col)


def build_pack(kind):
    pl = Plate(PW, PH)
    if kind == 0:
        foil, frame, seal = RP["m_foil"], RP["m_frame"], RP["m_seal"]
    elif kind == 1:
        foil, frame, seal = RP["d_foil"], RP["d_frame"], RP["d_seal"]
    else:
        foil, frame, seal = RP["s_foil"], RP["s_frame"], RP["s_seal"]

    draw_body(pl, foil)
    crimp = RP[["m_crimp", "d_crimp", "s_crimp"][kind]]
    draw_crimp(pl, crimp, seal, top=True)
    draw_crimp(pl, crimp, seal, top=False)
    [panel_meadow, panel_dew, panel_sunlit][kind](pl)
    # inner shadow cast by the frame onto the panel (top + left edges)
    for x in range(PX0, PX1 + 1):
        pl.shift(x, PY0, -1)
        pl.shift(x, PY0 + 1, -1)
    for y in range(PY0, PY1 + 1):
        pl.shift(PX0, y, -1)
    bevel_frame(pl, FX0, FY0, FX1, FY1, frame, width=4)
    # body margin rivets
    for (x, y) in ((24, 48), (195, 48), (24, 287), (195, 287)):
        rivet(pl, x, y, frame)
    # side-margin studs midway
    for y in (120, 167, 214):
        pl.put(24, y, frame, 4, "rivet")
        pl.put(24, y + 1, frame, 2, "rivet")
        pl.put(195, y, frame, 4, "rivet")
        pl.put(195, y + 1, frame, 2, "rivet")

    # sheen is applied before emblems so they stay crisp
    sheen(pl, [(64, 82, 1), (88, 92, 1), (238, 252, 1), (257, 260, 1)])

    # emblem
    if kind == 0:
        em = emblem_meadow()
        ox, oy = EC_X - em.width // 2, EC_Y - 78
    elif kind == 1:
        em = emblem_dew()
        ox, oy = EC_X - em.width // 2, EC_Y - 92
    else:
        em = emblem_sunlit()
        ox, oy = EC_X - em.width // 2, EC_Y - 94
    emboss_shadow(pl, em, ox, oy, d=(2, 2), amt=-1)
    emboss_shadow(pl, em, ox, oy, d=(1, 1), amt=-1)
    # corner diamonds on the frame (sunlit uses gems)
    if kind == 2:
        for (x, y) in ((FX0 + 2, FY0 + 2), (FX1 - 2, FY0 + 2), (FX0 + 2, FY1 - 2), (FX1 - 2, FY1 - 2)):
            diamond(pl, x, y, 6, RP["s_frame"], "gem")
            diamond(pl, x, y, 3, RP["ruby"], "gem")
    else:
        for (x, y) in ((FX0 + 2, FY0 + 2), (FX1 - 2, FY0 + 2), (FX0 + 2, FY1 - 2), (FX1 - 2, FY1 - 2)):
            diamond(pl, x, y, 4, frame, "gem")

    # brand clasp: round frame-metal boss on the top frame rail (painted on the plate, badge pasted later)
    clasp_y = FY0 + 3
    for dy in range(-12, 13):
        for dx in range(-14, 15):
            d = math.hypot(dx / 14.0, dy / 12.0)
            if d > 1.0:
                continue
            if d > 0.88:
                t = 0
            elif d > 0.72:
                t = 4 if dx + dy < 0 else 2
            else:
                t = 3 if dx + dy < 4 else 2
                if d < 0.62 and dx + dy < -6:
                    t = 4
            pl.put(EC_X + dx, clasp_y + dy, frame, t, "clasp")
    # outline: outermost silhouette pixels -> coloured ink
    for y in range(PH):
        for x in range(PW):
            if not in_pack(x, y):
                continue
            if not (in_pack(x - 1, y) and in_pack(x + 1, y) and in_pack(x, y - 1) and in_pack(x, y + 1)):
                i = y * PW + x
                rp = pl.r[i] if pl.r[i] is not None else foil
                pl.col(x, y, ink_of(rp, 0.6))
    # clear anything outside the silhouette
    for y in range(PH):
        for x in range(PW):
            if not in_pack(x, y):
                i = y * PW + x
                pl.r[i] = None
                pl.flat[i] = None

    img = pl.image()
    paste(img, em, ox, oy)
    bb = brand_badge(foil)
    paste(img, bb, EC_X - bb.width // 2, clasp_y - 13)

    # foreground ornaments
    if kind == 0:
        cl = corner_leaves()
        paste(img, cl, FX0 + 1, FY0 + 1)
        paste(img, cl.transpose(Image.FLIP_LEFT_RIGHT), FX1 - cl.width, FY0 + 1)
        paste(img, cl.transpose(Image.FLIP_TOP_BOTTOM), FX0 + 1, FY1 - cl.height)
        paste(img, cl.transpose(Image.ROTATE_180), FX1 - cl.width, FY1 - cl.height)
        bn = banner(150, R["cloth_cream"], 1, R["emerald"])
        paste(img, bn, EC_X - bn.width // 2, 238)
    elif kind == 1:
        cs = corner_sakura()
        paste(img, cs, FX0 - 3, FY0 - 3)
        paste(img, cs.transpose(Image.FLIP_LEFT_RIGHT), FX1 - cs.width + 4, FY0 - 3)
        paste(img, cs.transpose(Image.FLIP_TOP_BOTTOM), FX0 - 3, FY1 - cs.height + 4)
        paste(img, cs.transpose(Image.ROTATE_180), FX1 - cs.width + 4, FY1 - cs.height + 4)
        bn = banner(150, R["cloth_blue"], 2, R["sapphire"])
        paste(img, bn, EC_X - bn.width // 2, 240)
        for (x, y, s) in ((62, 92, 3), (160, 110, 4), (150, 196, 2), (70, 210, 2)):
            sparkle(img, x, y, s)
    else:
        bn = banner(156, R["cloth_red"], 3, R["gold"], star=True)
        paste(img, bn, EC_X - bn.width // 2, 240)
        for (x, y, s) in ((52, 96, 4), (168, 92, 3), (176, 176, 4), (44, 182, 3), (150, 226, 2), (68, 230, 2), (110, 64, 2)):
            sparkle(img, x, y, s, core=(255, 236, 160))
    return img


# ---------------------------------------------------------------------------
def build_atlas():
    atlas = Image.new("RGBA", (PW * 3, PH), (0, 0, 0, 0))
    packs = []
    for k in range(3):
        im = build_pack(k)
        packs.append(im)
        atlas.paste(im, (k * PW, 0))
    return atlas


def review(atlas, extras, path):
    pad = 12
    old = Image.open(os.path.join(ROOT, "assets", "sprites", "packs_atlas.png")).convert("RGBA")
    W = atlas.width + pad * 2
    H = atlas.height * 2 + pad * 3 + max([e.height for e in extras] + [0]) + pad
    sheet = Image.new("RGBA", (W, H), (58, 92, 70, 255))
    sheet.alpha_composite(atlas, (pad, pad))
    sheet.alpha_composite(old, (pad, pad * 2 + atlas.height))
    x = pad
    for e in extras:
        sheet.alpha_composite(e, (x, pad * 3 + atlas.height * 2))
        x += e.width + pad
    sheet = sheet.resize((W * 2, H * 2), Image.NEAREST)
    sheet.save(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    atlas = build_atlas()
    atlas.save(os.path.join(OUT, "packs_atlas.png"))
    extras = []
    try:
        import cards  # noqa
        extras = cards.build_all(OUT)
    except ImportError:
        pass
    review(atlas, extras, os.path.join(OUT, "review_2x.png"))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
