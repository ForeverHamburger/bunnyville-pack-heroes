#!/usr/bin/env python3
"""
Bunnyville v4 heroes: 6 heroes x 6 frames, 128x128 each, 100% pure code (pixelkit engine).

  col 0 Bunny Knight   1 Owl Mage   2 Fox Ranger   3 Red Panda Alchemist   4 Taro Cat Assassin   5 Flower Lamb Healer
  row 0 idle, 1 idle-breathe (happy blink), 2/3/4 run (played 2,3,4,3), 5 strike (glow smear in element colour)

Every frame is composed from three engine canvases:
  back  FX (glow smears / trails, no outline)  ->  main (the hero, full engine look)  ->  front FX (sparkles, bursts)
Output (staging): build/v4/heroes/{heroes_anim,heroes_atlas,review_2x,review_idle_4x}.png
"""
import os
import sys
import math
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import Canvas, bezier, _interp_r  # noqa: E402
from palette import R, ramp, mix, INK, SPARK  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "build", "v4", "heroes")
S = 128
FY = 116            # foot anchor -> sole fill bottom row 118, outline row 119
BG = (58, 92, 70, 255)

# ---------------------------------------------------------------------------
# hero-specific ramps (all via palette.ramp)
X = {
    "blade": ramp("#cfe6ff", contrast=1.2),
    # eyes
    "eye_owl": ramp("#ff9124"),
    "eye_fox": ramp("#3cc35a"),
    "eye_panda": ramp("#1fb3a4"),
    "eye_cat": ramp("#f5c52a"),
    "eye_lamb": ramp("#c45ad8"),
    # owl
    "owl_hat": ramp("#3f6ae0"),
    "beak": ramp("#f5a238"),
    # fox
    "fox_dark": ramp("#4a3236"),
    "fletch": ramp("#e8504a"),
    # red panda
    "panda_dark": ramp("#5a2e26"),
    "brass": ramp("#d9a441", contrast=1.1),
    "glass": ramp("#c8f1ff", contrast=0.7),
    "lens": ramp("#5fd6e8"),
    # cat
    "cat_dark": ramp("#7458b0"),
    "cat_suit": ramp("#4b3478"),
    "cat_hood": ramp("#3a2756", contrast=0.95),
    "sash": ramp("#d6457f"),
    # lamb
    "robe_white": ramp("#fbf3f1", hue_shift=1.3, contrast=0.6),
    "lamb_skin": ramp("#f7dccb", contrast=0.8),
    "horn": ramp("#c9955a"),
    "lamb_ear": ramp("#eab38f"),
    "hoof": ramp("#7a5648"),
    # element glows (strike smears)
    "fx_ice": ramp("#7fd4ff", contrast=1.05),
    "fx_cyan": ramp("#3fe8ff"),
    "fx_lime": ramp("#b4f53c"),
    "fx_pink": ramp("#ff5cae"),
    "fx_violet": ramp("#b85cff"),
    "fx_sun": ramp("#ffc83a"),
}


# ---------------------------------------------------------------------------
class HC(Canvas):
    """Canvas + a few hero helpers (FX smears, sparkles, bands along curves)."""

    def used(self):
        return any(r is not None for r in self.ramp)

    def glow_part(self):
        return self.part(cast=False, line=False, cleanup=False)

    def smear(self, cx, cy, r_out, width, a0, a1, rmp, taper=0.7, squash=1.0, lead_round=True):
        """Crescent swing trail. a0 = tail angle, a1 = lead angle (radians, screen coords, y down).
        Thick bright lead, thin cool tail; outer edge near-white, inner edge saturated."""
        pid = self.glow_part()
        span = a1 - a0
        ext = r_out + 2
        for y in range(int(cy - ext * squash) - 1, int(cy + ext * squash) + 2):
            for x in range(int(cx - ext) - 1, int(cx + ext) + 2):
                dx, dy = x + 0.5 - cx, (y + 0.5 - cy) / squash
                d = math.hypot(dx, dy)
                if d > r_out:
                    continue
                ang = math.atan2(dy, dx)
                if span > 0:
                    t = ((ang - a0) % (2 * math.pi)) / span
                else:
                    t = ((a0 - ang) % (2 * math.pi)) / (-span)
                if t > 1.0:
                    continue
                w = width * (t ** taper)
                if lead_round and t > 0.9:
                    w *= math.sqrt(max(0.0, 1.0 - ((t - 0.9) / 0.1) ** 2)) * 0.5 + 0.5
                if d < r_out - w or w < 0.6:
                    continue
                u = (r_out - d) / max(1.0, w)
                if u < 0.24:
                    tone = 5
                elif u < 0.55:
                    tone = 4
                elif u < 0.84:
                    tone = 3
                else:
                    tone = 2
                if t < 0.35 and tone > 2:
                    tone -= 1
                self._write(x, y, rmp, "glow", (0.0, 0.0, 1.0), 0.0, pid, None, force=tone)
        return pid

    def streak(self, x0, y0, x1, y1, r, rmp):
        """Tapered straight glow trail (thin at x0,y0 -> full at x1,y1) with a white core."""
        pid = self.glow_part()
        L = math.hypot(x1 - x0, y1 - y0) or 1.0
        ux, uy = (x1 - x0) / L, (y1 - y0) / L
        for y in range(int(min(y0, y1) - r - 2), int(max(y0, y1) + r + 3)):
            for x in range(int(min(x0, x1) - r - 2), int(max(x0, x1) + r + 3)):
                px, py = x + 0.5 - x0, y + 0.5 - y0
                al = px * ux + py * uy
                if al < 0 or al > L:
                    continue
                t = al / L
                w = r * (t ** 0.6)
                ac = abs(px * -uy + py * ux)
                if ac > w or w < 0.5:
                    continue
                u = ac / max(0.6, w)
                tone = 5 if u < 0.35 else (4 if u < 0.7 else 3)
                if t < 0.3:
                    tone = max(2, tone - 1)
                self._write(x, y, rmp, "glow", (0.0, 0.0, 1.0), 0.0, pid, None, force=tone)
        return pid

    def glow_blob(self, x, y, rx, ry, rmp, core=5, rim=3):
        pid = self.glow_part()
        for yy in range(int(y - ry) - 1, int(y + ry) + 2):
            for xx in range(int(x - rx) - 1, int(x + rx) + 2):
                d = ((xx + 0.5 - x) / rx) ** 2 + ((yy + 0.5 - y) / ry) ** 2
                if d > 1.0:
                    continue
                tone = core if d < 0.35 else (4 if d < 0.7 else rim)
                self._write(xx, yy, rmp, "glow", (0.0, 0.0, 1.0), 0.0, pid, None, force=tone)
        return pid

    def sparkle(self, x, y, s, col, core=SPARK):
        x, y = int(round(x)), int(round(y))
        self.px(x, y, core)
        for k in range(1, s + 1):
            c = col if k > 1 or s == 1 else core
            self.px(x + k, y, c)
            self.px(x - k, y, c)
            self.px(x, y + k, c)
            self.px(x, y - k, c)

    def bands(self, pts, radii, ts, width, rmp, mat, clip, extra=2.0):
        """Rings across a ribbon (tail stripes, horn ridges) that keep the tube's normals."""
        for t in ts:
            p = bezier(pts, t)
            a = bezier(pts, max(0.0, t - 0.02))
            b = bezier(pts, min(1.0, t + 0.02))
            tx, ty = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(tx, ty) or 1.0
            nx, ny = -ty / ln, tx / ln
            r = _interp_r(radii, t) + extra
            self.capsule(p[0] - nx * r, p[1] - ny * r, p[0] + nx * r, p[1] + ny * r, width, width, rmp, mat,
                         clip=clip, keep_normal=True)


class Layers:
    def __init__(self):
        self.back, self.main, self.front = HC(S), HC(S), HC(S)
        self.halos = []  # (x, y, r, colour) soft semi-transparent glow behind everything

    def halo(self, x, y, r, col):
        self.halos.append((x, y, r, col))

    def compose(self):
        img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        if self.halos:
            hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
            p = hl.load()
            for (hx_, hy_, r, col) in self.halos:
                for y in range(int(hy_ - r) - 1, int(hy_ + r) + 2):
                    for x in range(int(hx_ - r) - 1, int(hx_ + r) + 2):
                        if not (2 <= x < S - 2 and 2 <= y < S - 2):
                            continue
                        d = math.hypot(x + 0.5 - hx_, y + 0.5 - hy_) / r
                        if d > 1.0:
                            continue
                        a = 90 if d < 0.55 else 44
                        old = p[x, y]
                        if old[3] < a:
                            p[x, y] = (col[0], col[1], col[2], a)
            img.alpha_composite(hl)
        if self.back.used():
            img.alpha_composite(self.back.bake(outline=False, inner_lines=False, cast_shadows=False, cleanup=False))
        img.alpha_composite(self.main.bake())
        if self.front.used():
            img.alpha_composite(self.front.bake(outline=False, inner_lines=False, cast_shadows=False, cleanup=False))
        return img


# ---------------------------------------------------------------------------
def pose(frame, bob=1.0, stride=1.0, lean=2.0, idle_lean=0.0):
    """Shared hero kinematics (per-hero personality via bob/stride/lean).
    lf/rf: back/front foot lift (neg = up), lfx/rfx: foot x offsets, sway: secondary horizontal motion
    (ears/cape/tail), lag: secondary vertical lag (pos = trailing/drooping), arm: weapon-hand bob."""
    p = dict(dx=0.0, dy=0.0, lf=0.0, rf=0.0, lfx=0.0, rfx=0.0, sway=0.0, wrot=0.0, blink=False, lean=idle_lean,
             squash=0.0, arm=0.0, lag=0.0, run=0, strike=0, frame=frame)
    if frame == 1:
        p.update(dy=1.0, sway=1.5, blink=True, squash=1.0, arm=1.0, lag=-1.0)
    elif frame == 2:
        p.update(dy=-3.0 * bob, lf=-6.0 * stride, lfx=-3.0 * stride, rfx=3.0 * stride, sway=-4.0, wrot=-0.12,
                 lean=lean, arm=-2.0, lag=3.0, run=1)
    elif frame == 3:
        p.update(dy=1.0, lf=-1.0, sway=1.0, wrot=0.0, lean=lean * 0.75, squash=1.0, arm=1.0, lag=-1.0, run=1)
    elif frame == 4:
        p.update(dy=-3.0 * bob, rf=-6.0 * stride, rfx=-3.0 * stride, lfx=3.0 * stride, sway=4.0, wrot=0.10,
                 lean=lean, arm=2.0, lag=3.0, run=1)
    elif frame == 5:
        p.update(dx=3.0, dy=-1.0, lfx=-3.0, rfx=3.0, sway=-6.0, lean=lean + 1.0, strike=1, lag=2.0)
    return p


def frame_geo(P, HY, BY):
    cx = 62 + P["dx"]
    hx = cx + P["lean"]
    hy = HY + P["dy"] + P["squash"] * 0.5
    by = BY + P["dy"] * 0.6 + P["squash"] * 0.5
    return cx, hx, hy, by


def foot(cv, x, lift, rmp, mat="cloth", sole=None, w=7.5, h=6.0, bias=0.0, tex=None, seed=0):
    """Chibi boot/paw resting on the baseline (sole fill bottom row = 118 when lift = 0)."""
    y = FY + lift
    cv.ellipsoid(x, y - 3.5, w, h, rmp, mat, pear=0.15, shade_bias=bias, tex=tex, seed=seed)
    cv.box(x + 0.5, y + 1.0, w, 2.0, sole or rmp, "matte", rad=1.5, bevel=1.5, shade_bias=bias - 0.05)


def eyes(cv, hx, ey, iris, blink, w=4, h=6, far=-6, near=12, look=(0, 0)):
    cv.anime_eye(hx + far, ey, w, h, iris, outer=-1, closed=blink, look=look)
    cv.anime_eye(hx + near, ey, w, h, iris, outer=1, closed=blink, look=look)


def blush(cv, hx, ey, part, far=-12, near=19, dy=8, amt=0.55):
    cv.tint(hx + far, ey + dy, 4.5, 2.4, R["blush"][3], amt, part=part)
    cv.tint(hx + near, ey + dy, 4.0, 2.4, R["blush"][3], amt, part=part)


def cat_mouth(cv, mx, my, col):
    for (a, b) in ((0, 0), (1, 1), (2, 0), (3, 1), (4, 0)):
        cv.px(mx + a, my + b, col)


# ===========================================================================
# 0  BUNNY KNIGHT  (signature: red scarf + cape, tall ears)
def hero_bunny(L, P):
    cv = L.main
    cx, hx, hy, by = frame_geo(P, 55, 95)
    sw, lag, run, st = P["sway"], P["lag"], P["run"], P["strike"]
    fur, pink = R["fur_white"], R["ear_pink"]
    steel, gold, red, blue = R["steel"], R["gold"], R["cloth_red"], R["cloth_blue"]
    leather, wood = R["leather"], R["wood"]
    boot_sole = R["leather_dark"]

    # cape (flies back + up when running / striking)
    ctx = cx - 29 + sw * 1.2 - run * 5 - st * 3
    cty = by + 15 - run * 6 - st * 4
    cv.ribbon([(cx - 6, by - 13), (cx - 22 + sw, by - 3 - run * 2), (ctx, cty)], [7, 10, 8.5], red, "cloth",
              flat=0.7, tex="cloth")
    # back ear (leans back, lags on the bounce)
    ear_b = cv.ribbon([(hx - 10, hy - 14), (hx - 19 + sw * 0.3, hy - 30 + lag * 0.4),
                       (hx - 17 + sw * 0.5 - lag, hy - 43 + lag * 1.3)], [6.5, 6.8, 3.8],
                      fur, "fur", tex="fur", seed=3, shade_bias=-0.06)
    cv.ribbon([(hx - 11, hy - 18), (hx - 18 + sw * 0.3, hy - 30 + lag * 0.4),
               (hx - 16 + sw * 0.5 - lag, hy - 39 + lag * 1.3)], [2.5, 3.0, 1.5], pink, "skin", clip=ear_b,
              keep_normal=True)
    foot(cv, cx - 9 + P["lfx"], P["lf"], steel, "metal", boot_sole, w=8, h=6.5, bias=-0.04)

    torso = cv.ellipsoid(cx + 1, by, 17, 16, steel, "metal", pear=0.18)
    cv.poly([(cx - 1, by - 13), (cx + 8, by - 13), (cx + 10, by + 16), (cx - 3, by + 16)], blue, "cloth", bevel=0,
            clip=torso, keep_normal=True)
    cv.poly([(cx + 2, by - 9), (cx + 4, by - 9), (cx + 5, by + 12), (cx + 1, by + 12)], gold, "metal", bevel=0,
            clip=torso, keep_normal=True)
    cv.box(cx + 1, by + 7, 18, 2.6, leather, "cloth", rad=1, bevel=0, clip=torso, keep_normal=True)
    cv.box(cx + 4, by + 7, 3.2, 3.2, gold, "metal", rad=1, bevel=1.5)
    foot(cv, cx + 10 + P["rfx"], P["rf"], steel, "metal", boot_sole, w=8.5, h=6.5)
    cv.ellipsoid(cx - 14, by - 11, 7.5, 6.5, gold, "metal", rot=-0.3)
    # scarf wrap + trailing tail
    cv.ribbon([(cx - 17, hy + 18), (cx, hy + 24), (cx + 17, hy + 18)], [5.5, 6.5, 5.5], red, "cloth", flat=0.3,
              tex="cloth")
    cv.ribbon([(cx - 12, hy + 21), (cx - 20 + sw * 0.5, hy + 26 - run * 2), (cx - 25 + sw - run * 3, hy + 33 - run * 4)],
              [3.4, 3.0, 2.4], red, "cloth", flat=0.5)

    ear_f = cv.ribbon([(hx + 10, hy - 14), (hx + 16 + sw * 0.3, hy - 32 + lag * 0.4),
                       (hx + 22 + sw * 0.5 - lag, hy - 44 + lag * 1.3)], [7.0, 7.0, 4.0], fur, "fur", tex="fur",
                      seed=4)
    cv.ribbon([(hx + 11, hy - 18), (hx + 16 + sw * 0.3, hy - 31 + lag * 0.4),
               (hx + 20 + sw * 0.5 - lag, hy - 40 + lag * 1.3)], [2.7, 3.2, 1.5], pink, "skin", clip=ear_f,
              keep_normal=True)
    head = cv.ellipsoid(hx + 1, hy, 24, 20.5, fur, "fur", pear=0.14, tex="fur", seed=1)
    cv.ellipsoid(hx - 21, hy + 11, 4, 3.5, fur, "fur", part=head, tex="fur", seed=5)
    cv.ellipsoid(hx + 23, hy + 11, 4, 3.5, fur, "fur", part=head, tex="fur", seed=6)
    ey = hy + 3
    eyes(cv, hx, ey, R["sapphire"], P["blink"], far=-6, near=13)
    blush(cv, hx, ey, head, far=-12, near=20, dy=9)
    cv.px(hx + 4, ey + 6, pink[2])
    cv.px(hx + 5, ey + 6, pink[2])
    cat_mouth(cv, hx + 2, ey + 9, fur[0])

    # shield (screen-left, in front of body)
    sx, sy = cx - 18, by + 4 + P["arm"] * -0.5
    if st:
        sx, sy = cx - 15, by + 2
    shield = cv.ellipsoid(sx, sy, 12, 13, wood, "wood", bulge=0.55, tex="wood", seed=8)
    cv.ellipsoid(sx, sy, 12, 13, steel, "metal", bulge=0.55, clip=shield, keep_normal=True)
    cv.ellipsoid(sx, sy, 9.5, 10.5, wood, "wood", bulge=0.55, clip=shield, keep_normal=True, tex="wood", seed=8)
    cv.box(sx, sy, 2, 10, red, "cloth", rad=1, bevel=0, clip=shield, keep_normal=True)
    cv.box(sx, sy, 10, 2, red, "cloth", rad=1, bevel=0, clip=shield, keep_normal=True)
    cv.ellipsoid(sx, sy, 4, 4, gold, "metal")

    # sword arm
    if st:
        hx_, hy_ = cx + 22, by - 2
        ang, Lb = 0.32, 33
        L.back.smear(hx_ - 2, hy_ + 2, 35, 13, -2.3, 0.42, X["fx_ice"])
        for (a, b, s) in ((hx_ + 30, hy_ - 22, 2), (hx_ + 14, hy_ - 32, 1), (hx_ + 34, hy_ + 2, 1)):
            L.front.sparkle(a, b, s, X["fx_ice"][4])
    else:
        hx_, hy_ = cx + 20, by + 2 + P["arm"]
        ang, Lb = -0.95 + P["wrot"], 44
    bx1, by1 = hx_ + math.cos(ang) * Lb, hy_ + math.sin(ang) * Lb
    gx, gy = hx_ + math.cos(ang) * 6, hy_ + math.sin(ang) * 6
    cv.blade(gx, gy, bx1, by1, 4.2, X["blade"], "metal")
    px_, py_ = -math.sin(ang), math.cos(ang)
    cv.capsule(gx - px_ * 8, gy - py_ * 8, gx + px_ * 8, gy + py_ * 8, 2.4, 2.4, gold, "metal")
    cv.ellipsoid(gx, gy, 2.5, 2.5, R["sapphire"], "gem")
    cv.capsule(hx_ - math.cos(ang) * 6, hy_ - math.sin(ang) * 6, hx_ + math.cos(ang) * 2, hy_ + math.sin(ang) * 2, 2, 2,
               R["leather_dark"], "cloth")
    cv.ellipsoid(hx_ - math.cos(ang) * 8, hy_ - math.sin(ang) * 8, 2.6, 2.6, gold, "metal")
    cv.ellipsoid(hx_, hy_, 6, 5.5, fur, "fur", tex="fur", seed=9)


# ===========================================================================
# 1  OWL MAGE  (signature: blue starry wizard hat, crystal staff)
def star(cv, x, y, big=False):
    g = R["gold"]
    cv.px(x, y, g[5])
    for (a, b) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        cv.px(x + a, y + b, g[4])
    if big:
        for (a, b) in ((2, 0), (-2, 0), (0, 2), (0, -2)):
            cv.px(x + a, y + b, g[3])


def hero_owl(L, P):
    cv = L.main
    cx, hx, hy, by = frame_geo(P, 62, 97)
    sw, lag, run, st = P["sway"], P["lag"], P["run"], P["strike"]
    brown, cream = R["owl_brown"], R["owl_cream"]
    navy, hat, gold, beak = R["cloth_navy"], X["owl_hat"], R["gold"], X["beak"]
    wood = R["wood"]

    # back wing-sleeve
    cv.ellipsoid(cx - 15, by + 1 - P["arm"] * 0.5, 7, 10, navy, "cloth", rot=0.35, shade_bias=-0.08, tex="cloth")
    cv.ellipsoid(cx - 19, by + 9 - P["arm"] * 0.5, 4.5, 4, brown, "fur", tex="fur", seed=12)
    foot(cv, cx - 8 + P["lfx"], P["lf"], beak, "skin", beak, w=6, h=4.5, bias=-0.05)
    # robe (bell) + gold hem + open collar showing cream chest feathers
    robe = cv.ellipsoid(cx + 1, by + 1, 17.5, 17, navy, "cloth", pear=0.34, tex="cloth", seed=2)
    cv.box(cx + 1, by + 15.5, 26, 1.8, gold, "metal", rad=0, bevel=0, clip=robe, keep_normal=True)
    cv.poly([(cx - 1, by - 17), (cx + 13, by - 17), (cx + 6, by + 3)], cream, "fur", bevel=0, clip=robe,
            keep_normal=True)
    cv.poly([(cx - 3, by - 17), (cx - 1, by - 17), (cx + 6, by + 3), (cx + 5, by + 5)], gold, "metal", bevel=0,
            clip=robe, keep_normal=True)
    cv.poly([(cx + 13, by - 17), (cx + 15, by - 17), (cx + 7, by + 5), (cx + 6, by + 3)], gold, "metal", bevel=0,
            clip=robe, keep_normal=True)
    for (a, b) in ((cx + 4, by - 12), (cx + 8, by - 12), (cx + 6, by - 7)):
        cv.tone_px(a, b, 2)
        cv.tone_px(a + 1, b, 2)
    cv.ellipsoid(cx + 1, by + 6, 2, 2, gold, "metal")
    foot(cv, cx + 9 + P["rfx"], P["rf"], beak, "skin", beak, w=6.5, h=4.5)

    # head
    head = cv.ellipsoid(hx + 1, hy, 25, 21, brown, "fur", pear=0.12, tex="fur", seed=11)
    ey = hy + 3
    cv.ellipsoid(hx - 6, ey, 10, 10, cream, "fur", clip=head, keep_normal=True)
    cv.ellipsoid(hx + 13, ey, 10, 10, cream, "fur", clip=head, keep_normal=True)
    cv.ellipsoid(hx + 4, ey + 9, 13, 8, cream, "fur", clip=head, keep_normal=True)
    # owl brow V (dark feathers over the beak)
    cv.ribbon([(hx - 15, ey - 11), (hx + 4, ey - 1), (hx + 23, ey - 11)], [2.2, 2.6, 2.2], brown, "fur", clip=head,
              keep_normal=True, shade_bias=-0.32)
    # feather tufts (ears) - poke out under the brim
    cv.ribbon([(hx - 17, hy - 12), (hx - 23 - lag * 0.3, hy - 19 + lag * 0.5), (hx - 27 + sw * 0.3 - lag, hy - 27 + lag)],
              [5, 3.5, 1.2], brown, "fur", tex="fur", seed=13, shade_bias=-0.05)
    cv.ribbon([(hx + 19, hy - 12), (hx + 25 - lag * 0.3, hy - 19 + lag * 0.5), (hx + 29 + sw * 0.3 - lag, hy - 26 + lag)],
              [5, 3.5, 1.2], brown, "fur", tex="fur", seed=14)
    eyes(cv, hx, ey, X["eye_owl"], P["blink"], w=5, h=6, far=-6, near=13)
    blush(cv, hx, ey, head, far=-15, near=23, dy=8, amt=0.45)
    cv.poly([(hx + 1.5, ey + 3), (hx + 7.5, ey + 3), (hx + 4.5, ey + 8.5)], beak, "gem", bevel=1.2)

    # wizard hat: brim + curled cone + gold band + stars
    hb = hy - 16
    cv.ellipsoid(hx + 1, hb, 28, 5.5, hat, "cloth", bulge=0.6, tex="cloth", seed=15)
    tip = (hx - 15 + sw * 0.7 - lag, hb - 25 + lag)
    cone_pts = [(hx + 2, hb - 2), (hx + 4, hb - 17), (hx - 2, hb - 30 + lag * 0.4), tip]
    cone = cv.ribbon(cone_pts, [13, 9.5, 5.5, 2.4], hat, "cloth", tex="cloth", seed=16)
    cv.ribbon([(hx - 11, hb - 1), (hx + 2, hb - 5), (hx + 15, hb - 1)], [2.4, 2.6, 2.4], gold, "metal", clip=cone,
              keep_normal=True)
    cv.ellipsoid(tip[0] - 1.5, tip[1] + 1.5, 2.6, 2.6, gold, "metal")
    star(cv, hx + 7, hb - 13, True)
    star(cv, hx - 3, hb - 22)
    star(cv, hx - 5, hb - 9)
    star(cv, hx + 19, hb + 1)
    star(cv, hx - 17, hb + 1)

    # staff + crystal
    if st:
        hx_, hy_ = cx + 24, by - 8
        ang = -1.0
        top = (hx_ + math.cos(ang) * 30, hy_ + math.sin(ang) * 30)
        butt = (hx_ - math.cos(ang) * 14, hy_ - math.sin(ang) * 14)
        L.back.smear(hx_ - 4, hy_ + 6, 40, 14, -2.75, -0.62, X["fx_cyan"])
    else:
        hx_, hy_ = cx + 25, by + 1 + P["arm"]
        top = (hx_ + 5 + P["wrot"] * 8, hy - 18)
        butt = (hx_ - 3, FY + 1)
    cv.ribbon([butt, top], [2.0, 2.2], wood, "wood", tex="wood", seed=17)
    cr = top
    # prongs hugging the crystal
    cv.ribbon([(cr[0] - 1, cr[1] + 1), (cr[0] - 6, cr[1] - 4), (cr[0] - 3, cr[1] - 9)], [1.6, 1.4, 0.9], wood, "wood")
    cv.ribbon([(cr[0] + 1, cr[1] + 1), (cr[0] + 6, cr[1] - 4), (cr[0] + 3, cr[1] - 9)], [1.6, 1.4, 0.9], wood, "wood")
    c0 = (cr[0], cr[1] - 7)
    L.halo(c0[0], c0[1], 13 if st else 10, X["fx_cyan"][4])
    cv.poly([(c0[0], c0[1] - 8), (c0[0] + 5, c0[1] - 1), (c0[0], c0[1] + 6), (c0[0] - 5, c0[1] - 1)], R["ice"], "gem",
            facets=True)
    if st:
        L.front.sparkle(c0[0] + 8, c0[1] - 10, 3, X["fx_cyan"][4])
        L.front.sparkle(c0[0] - 9, c0[1] - 6, 2, X["fx_cyan"][4])
        L.front.sparkle(c0[0] + 11, c0[1] + 5, 1, X["fx_cyan"][4])
    else:
        k = P["frame"]
        L.front.sparkle(c0[0] + 7, c0[1] - 6 + (k % 3), 1, X["fx_cyan"][4])
    # wing-hand gripping the staff + sleeve
    cv.capsule(cx + 12, by - 6, hx_ - 2, hy_, 5, 4.5, navy, "cloth", tex="cloth")
    cv.ellipsoid(hx_ - 4, hy_ + 0.5, 3.8, 3.6, gold, "metal")
    cv.ellipsoid(hx_, hy_, 5, 4.5, brown, "fur", tex="fur", seed=18)


# ===========================================================================
# 2  FOX RANGER  (signature: green hood + big white-tipped tail, glowing arrow)
def hero_fox(L, P):
    cv = L.main
    cx, hx, hy, by = frame_geo(P, 55, 95)
    sw, lag, run, st = P["sway"], P["lag"], P["run"], P["strike"]
    orange, cream, dark = R["fur_orange"], R["fur_cream"], X["fox_dark"]
    green, forest, leather = R["cloth_green"], R["cloth_forest"], R["leather"]
    wood = R["wood_light"]
    white = R["wool"]

    # big fluffy tail
    tpts = [(cx - 8, by + 9), (cx - 34, by + 14), (cx - 41 + sw * 0.5, by - 10 + lag * 0.5),
            (cx - 29 + sw - lag, by - 27 + lag * 1.4)]
    tail = cv.ribbon(tpts, [5, 10, 11, 7], orange, "fur", tex="fluff", seed=21)
    tp = bezier(tpts, 0.93)
    cv.ellipsoid(tp[0], tp[1], 9.5, 9, white, "fur", clip=tail, keep_normal=True, tex="fluff", seed=22)
    # quiver (behind left shoulder) with fletchings
    q0, q1 = (cx - 6, by + 5), (cx - 21, by - 20)
    for k, (ox, oy) in enumerate(((-2, -1), (1, -3), (3, 0))):
        cv.ribbon([(q1[0] + ox, q1[1] + oy + 3), (q1[0] + ox - 3, q1[1] + oy - 4)], [1.6, 2.4], X["fletch"], "cloth")
    cv.capsule(q0[0], q0[1], q1[0], q1[1], 4.4, 4.8, leather, "cloth", tex="cloth")
    cv.capsule(q1[0] + 1, q1[1] + 2, q1[0] - 1, q1[1] - 1, 5, 5, R["leather_dark"], "cloth")
    # short cloak
    cv.ribbon([(cx - 4, by - 13), (cx - 18 + sw, by - 4 - run * 2), (cx - 23 + sw * 1.2 - run * 4, by + 9 - run * 4)],
              [8, 10, 8], green, "cloth", flat=0.7, tex="cloth", seed=23)
    foot(cv, cx - 8 + P["lfx"], P["lf"], R["leather_dark"], "cloth", dark, w=7.5, h=6, bias=-0.05)
    torso = cv.ellipsoid(cx + 1, by, 15, 15, forest, "cloth", pear=0.2, tex="cloth", seed=24)
    cv.poly([(cx + 1, by - 15), (cx + 13, by - 15), (cx + 8, by - 1)], cream, "fur", bevel=0, clip=torso,
            keep_normal=True)
    cv.capsule(cx - 12, by - 11, cx + 13, by + 9, 2.0, 2.0, leather, "cloth", clip=torso, keep_normal=True)
    cv.box(cx + 1, by + 8, 17, 2.4, leather, "cloth", rad=1, bevel=0, clip=torso, keep_normal=True)
    cv.box(cx + 5, by + 8, 2.8, 2.8, R["gold"], "metal", rad=1, bevel=1.2)
    foot(cv, cx + 9 + P["rfx"], P["rf"], R["leather_dark"], "cloth", dark, w=8, h=6)
    # capelet over shoulders
    cv.ellipsoid(cx - 1, by - 12, 16, 6.5, green, "cloth", tex="cloth", seed=25)
    cv.ellipsoid(cx + 6, by - 9, 2.4, 2.4, R["gold"], "metal")

    # hood shell (behind head), back ear, head, hood rim on head, front ear
    cv.ellipsoid(hx - 3, hy - 1, 26, 23, green, "cloth", tex="cloth", seed=26, shade_bias=-0.04)
    eb = cv.ribbon([(hx - 10, hy - 14), (hx - 15 + sw * 0.3, hy - 26 + lag * 0.3), (hx - 19 + sw * 0.5 - lag, hy - 38 + lag)],
                   [8, 5.5, 1.4], orange, "fur", tex="fur", seed=27, shade_bias=-0.06)
    cv.ribbon([(hx - 10, hy - 17), (hx - 14 + sw * 0.3, hy - 26 + lag * 0.3)], [4, 2.5], cream, "fur", clip=eb,
              keep_normal=True)
    cv.ellipsoid(hx - 19 + sw * 0.5 - lag, hy - 37 + lag, 4, 5, dark, "fur", clip=eb, keep_normal=True)
    ef = cv.ribbon([(hx + 11, hy - 14), (hx + 16 + sw * 0.3, hy - 26 + lag * 0.3), (hx + 20 + sw * 0.5 - lag, hy - 39 + lag)],
                   [8, 5.5, 1.4], orange, "fur", tex="fur", seed=30)
    cv.ribbon([(hx + 11, hy - 17), (hx + 16 + sw * 0.3, hy - 27 + lag * 0.3)], [4, 2.5], cream, "fur", clip=ef,
              keep_normal=True)
    cv.ellipsoid(hx + 20 + sw * 0.5 - lag, hy - 38 + lag, 4, 5, dark, "fur", clip=ef, keep_normal=True)
    head = cv.ellipsoid(hx + 2, hy + 2, 22.5, 19.5, orange, "fur", pear=0.16, tex="fur", seed=28)
    cv.ellipsoid(hx + 8, hy + 13, 17, 9, cream, "fur", clip=head, keep_normal=True)
    cv.ellipsoid(hx - 4, hy - 18, 30, 12, green, "cloth", clip=head, keep_normal=True, tex="cloth", seed=29)
    cv.ellipsoid(hx - 22, hy + 3, 10, 22, green, "cloth", clip=head, keep_normal=True, tex="cloth", seed=29)
    # cheek ruff
    cv.ribbon([(hx - 15, hy + 14), (hx - 21, hy + 18)], [3.2, 0.8], cream, "fur", part=head)
    # muzzle + nose
    cv.ellipsoid(hx + 20, hy + 9, 7, 5, cream, "fur", part=head)
    cv.ellipsoid(hx + 26, hy + 7, 2.4, 1.9, dark, "gem")
    ey = hy + 3
    eyes(cv, hx, ey, X["eye_fox"], P["blink"], far=-5, near=12)
    blush(cv, hx, ey, head, far=-11, near=17, dy=8)
    cv.px(hx + 21, ey + 10, cream[0])
    cv.px(hx + 22, ey + 11, cream[0])
    cv.px(hx + 23, ey + 11, cream[0])

    # bow + glowing arrow
    if st:
        hx_, hy_ = cx + 27, by - 6
        nock = (hx_ - 2, hy_)  # string snapped back to rest
        L.back.streak(hx_ - 6, hy_, 122, hy_, 3.6, X["fx_lime"])
        L.front.smear(hx_ + 4, hy_, 13, 5, -1.3, 1.3, X["fx_lime"], taper=0.4)
        L.front.poly([(120, hy_ - 3), (125, hy_), (120, hy_ + 3)], X["fx_lime"], "glow", bevel=0)
        L.front.sparkle(hx_ + 20, hy_ - 9, 2, X["fx_lime"][4])
        L.front.sparkle(hx_ + 10, hy_ + 9, 1, X["fx_lime"][4])
    else:
        hx_, hy_ = cx + 27, by - 3 + P["arm"] * 0.5
        nock = (cx + 10, hy_)
    top, bot = (hx_ - 7, hy_ - 23), (hx_ - 7, hy_ + 22)
    sc = R["cloth_cream"][4]
    cv.line(top[0] + 1, top[1] + 2, nock[0], nock[1], sc)
    cv.line(bot[0] + 1, bot[1] - 2, nock[0], nock[1], sc)
    if not st:
        ar = X["fx_lime"]
        cv.ribbon([(nock[0] - 2, hy_), (hx_ + 14, hy_)], [1.1, 1.1], ar, "glow")
        cv.poly([(hx_ + 13, hy_ - 3.5), (hx_ + 20, hy_ + 0.5), (hx_ + 13, hy_ + 4.5)], ar, "glow", bevel=1.0)
        cv.ribbon([(nock[0], hy_), (nock[0] - 4, hy_ - 3)], [1.4, 1.0], X["fletch"], "cloth")
        cv.ribbon([(nock[0], hy_ + 1), (nock[0] - 4, hy_ + 4)], [1.4, 1.0], X["fletch"], "cloth")
        L.halo(hx_ + 16, hy_, 6, ar[4])
    bow = [top, (hx_ + 11, hy_), bot]
    cv.ribbon(bow, [1.6, 2.8, 1.6], wood, "wood", tex="wood", seed=31)
    cv.ribbon([top, (top[0] - 2, top[1] - 4), (top[0] + 2, top[1] - 7)], [1.6, 1.0], wood, "wood")
    cv.ribbon([bot, (bot[0] - 2, bot[1] + 4), (bot[0] + 2, bot[1] + 7)], [1.6, 1.0], wood, "wood")
    cv.capsule(cx + 11, by - 7, hx_, hy_, 4.5, 4, forest, "cloth", tex="cloth")
    cv.ellipsoid(hx_ + 1, hy_, 4.6, 4.4, dark, "fur", tex="fur", seed=32)


# ===========================================================================
# 3  RED PANDA ALCHEMIST  (signature: teal coat + brass goggles + pink potion)
def flask(cv, L, fx, fy_, glow_r=10, bubbles=0):
    glass, pink = X["glass"], R["potion_pink"]
    L.halo(fx, fy_, glow_r, pink[4])
    cv.capsule(fx, fy_ - 6, fx, fy_ - 11, 2.6, 2.4, glass, "jelly")
    cv.ellipsoid(fx, fy_ - 12.5, 3.2, 2.2, R["wood_light"], "wood")
    g = cv.ellipsoid(fx, fy_, 7.5, 7.5, glass, "jelly")
    cv.ellipsoid(fx, fy_ + 2.5, 7.5, 5.5, pink, "jelly", clip=g, keep_normal=True)
    cv.ellipsoid(fx - 2.5, fy_ - 3, 1.6, 2.2, X["glass"], "glow", clip=g)
    bub = [(fx + 1, fy_ - 17), (fx - 2, fy_ - 21), (fx + 2, fy_ - 25)]
    for k, (a, b) in enumerate(bub[: bubbles]):
        L.front.px(a, b, pink[5])
        L.front.px(a + 1, b, pink[4])
        L.front.px(a, b + 1, pink[4])
        L.front.px(a + 1, b + 1, pink[3])


def hero_panda(L, P):
    cv = L.main
    cx, hx, hy, by = frame_geo(P, 62, 95)
    sw, lag, run, st = P["sway"], P["lag"], P["run"], P["strike"]
    rust, dark, white = R["fur_redpanda"], X["panda_dark"], R["wool"]
    teal, cream, brass = R["cloth_teal"], R["cloth_cream"], X["brass"]

    # ringed tail (low, curling up at the end)
    tpts = [(cx - 8, by + 10), (cx - 30, by + 18), (cx - 44 + sw * 0.5, by + 5 + lag * 0.3),
            (cx - 39 + sw - lag * 0.5, by - 11 + lag)]
    tail = cv.ribbon(tpts, [5, 8.5, 9, 6.5], rust, "fur", tex="fluff", seed=41)
    cv.bands(tpts, [5, 8.5, 9, 6.5], [0.36, 0.55, 0.74], 2.3, dark, "fur", tail)
    tp = bezier(tpts, 0.97)
    cv.ellipsoid(tp[0], tp[1], 6, 5, dark, "fur", clip=tail, keep_normal=True)
    # back arm
    cv.capsule(cx - 10, by - 6, cx - 16, by + 4 + P["arm"] * -0.5, 4.5, 4, teal, "cloth", shade_bias=-0.06)
    cv.ellipsoid(cx - 17, by + 6 + P["arm"] * -0.5, 4.2, 4, dark, "fur", tex="fur", seed=42)
    foot(cv, cx - 8 + P["lfx"], P["lf"], dark, "fur", R["leather_dark"], w=7.5, h=6, bias=-0.05)
    # coat + apron
    torso = cv.ellipsoid(cx + 1, by, 16, 15.5, teal, "cloth", pear=0.26, tex="cloth", seed=43)
    cv.poly([(cx - 1, by - 7), (cx + 12, by - 7), (cx + 15, by + 16), (cx - 4, by + 16)], cream, "cloth", bevel=0,
            clip=torso, keep_normal=True)
    cv.box(cx + 1, by + 2, 18, 2.2, R["leather"], "cloth", rad=1, bevel=0, clip=torso, keep_normal=True)
    cv.box(cx + 6, by + 2, 2.6, 2.6, brass, "metal", rad=1, bevel=1.2)
    pk = cv.box(cx + 5, by + 10, 5, 3.5, cream, "cloth", rad=1, bevel=1.0, shade_bias=-0.05)
    cv.capsule(cx + 2, by + 6, cx + 2, by + 9, 1.3, 1.3, R["emerald"], "gem")
    cv.capsule(cx + 6, by + 5, cx + 6, by + 9, 1.3, 1.3, R["sapphire"], "gem")
    del pk
    # lapels + plush neck ruff joining head and coat cleanly
    cv.ellipsoid(cx + 2, by - 14, 13, 6.5, white, "fur", tex="fluff", seed=46)
    cv.poly([(cx - 8, by - 14), (cx, by - 14), (cx - 1, by - 5)], teal, "cloth", bevel=1.0, shade_bias=0.06)
    cv.poly([(cx + 9, by - 14), (cx + 16, by - 13), (cx + 11, by - 5)], teal, "cloth", bevel=1.0, shade_bias=0.06)
    foot(cv, cx + 9 + P["rfx"], P["rf"], dark, "fur", R["leather_dark"], w=8, h=6)

    # ears (white rim, dark inside) behind head
    for (ex, eyy, s) in ((hx - 16, hy - 15, -0.05), (hx + 17, hy - 16, 0.0)):
        e = cv.ellipsoid(ex - lag * 0.2, eyy + lag * 0.3, 8, 8, white, "fur", tex="fur", seed=44, shade_bias=s)
        cv.ellipsoid(ex + 0.5 - lag * 0.2, eyy + 1.5 + lag * 0.3, 5, 5, dark, "fur", clip=e, keep_normal=True)
    head = cv.ellipsoid(hx + 1, hy, 23.5, 20, rust, "fur", pear=0.16, tex="fur", seed=45)
    ey = hy + 4
    cv.ellipsoid(hx + 5, ey + 10, 13, 8, white, "fur", clip=head, keep_normal=True)
    cv.ellipsoid(hx - 18, ey + 6, 6, 5.5, white, "fur", clip=head, keep_normal=True)
    cv.ellipsoid(hx + 24, ey + 6, 5, 5.5, white, "fur", clip=head, keep_normal=True)
    # tear marks
    cv.ribbon([(hx - 5, ey + 5), (hx - 3, ey + 12)], [1.6, 1.0], dark, "fur", clip=head, keep_normal=True)
    cv.ribbon([(hx + 13, ey + 5), (hx + 11, ey + 12)], [1.6, 1.0], dark, "fur", clip=head, keep_normal=True)
    # goggles on forehead
    cv.ribbon([(hx - 24, hy - 6), (hx + 2, hy - 15), (hx + 25, hy - 7)], [2.2, 2.4, 2.2], R["leather_dark"], "cloth",
              clip=head, keep_normal=True)
    for (gx_, gy_) in ((hx - 4, hy - 13), (hx + 12, hy - 13)):
        cv.ellipsoid(gx_, gy_, 6, 5.5, brass, "metal")
        cv.ellipsoid(gx_ + 0.3, gy_ + 0.2, 3.8, 3.4, X["lens"], "gem")
    eyes(cv, hx, ey, X["eye_panda"], P["blink"], far=-5, near=12)
    blush(cv, hx, ey, head, far=-13, near=20, dy=7, amt=0.4)
    cv.ellipsoid(hx + 4.5, ey + 7, 2.6, 1.8, dark, "gem")
    cat_mouth(cv, hx + 2, ey + 10, dark[0])

    # flask arm
    if st:
        hx_, hy_ = cx + 26, by - 14
        fx, fy_ = cx + 33, by - 25
        L.back.smear(cx + 18, by - 12, 36, 13, -2.2, 0.55, X["fx_pink"])
        for (a, b, r) in ((cx + 52, by - 4, 2.6), (cx + 47, by + 6, 2.0), (cx + 56, by - 16, 1.8)):
            L.front.glow_blob(a, b, r, r, X["fx_pink"])
        L.front.sparkle(cx + 46, by - 38, 2, X["fx_pink"][4])
        flask(cv, L, fx, fy_, glow_r=13, bubbles=0)
    else:
        hx_, hy_ = cx + 24, by - 4 + P["arm"] * 0.5
        fx, fy_ = cx + 28, by - 13 + P["arm"] * 0.5
        flask(cv, L, fx, fy_, glow_r=10, bubbles=1 + P["frame"] % 3)
    cv.capsule(cx + 11, by - 7, hx_, hy_, 4.5, 4, teal, "cloth", tex="cloth")
    cv.ellipsoid(hx_ - 2, hy_, 3.8, 3.6, cream, "cloth")
    cv.ellipsoid(hx_ + 1, hy_ - 1, 4.6, 4.4, dark, "fur", tex="fur", seed=46)


# ===========================================================================
# 4  TARO CAT ASSASSIN  (signature: dark-purple mask scarf with long tails, twin daggers)
def dagger(cv, hx_, hy_, ang, length, curve, flip=1):
    """Curved dagger from grip at (hx_,hy_) along angle; curve bends the tip (karambit-like)."""
    ca, sa = math.cos(ang), math.sin(ang)
    nx, ny = -sa * flip, ca * flip
    p0 = (hx_ + ca * 3, hy_ + sa * 3)
    p1 = (hx_ + ca * length * 0.55 + nx * curve, hy_ + sa * length * 0.55 + ny * curve)
    p2 = (hx_ + ca * length + nx * curve * 2.2, hy_ + sa * length + ny * curve * 2.2)
    b = cv.ribbon([p0, p1, p2], [2.6, 2.1, 0.5], X["blade"], "metal")
    cv.ribbon([(p0[0] + nx * 0.8, p0[1] + ny * 0.8), (p1[0] + nx * 0.8, p1[1] + ny * 0.8),
               (p2[0] + nx * 1.2, p2[1] + ny * 1.2)], [0.7, 0.6, 0.3], X["blade"], "glow", clip=b)
    cv.capsule(hx_ - ca * 5, hy_ - sa * 5, hx_ + ca * 1, hy_ + sa * 1, 1.8, 1.8, X["cat_hood"], "cloth")
    cv.capsule(hx_ + ca * 2 - sa * 3.5, hy_ + sa * 2 + ca * 3.5, hx_ + ca * 2 + sa * 3.5, hy_ + sa * 2 - ca * 3.5, 1.5,
               1.5, R["gold"], "metal")


def hero_cat(L, P):
    cv = L.main
    cx, hx, hy, by = frame_geo(P, 56, 96)
    sw, lag, run, st = P["sway"], P["lag"], P["run"], P["strike"]
    lilac, dark, suit, hood = R["fur_lilac"], X["cat_dark"], X["cat_suit"], X["cat_hood"]
    pink, sash = R["ear_pink"], X["sash"]

    # S-curve tail with rings
    tpts = [(cx - 9, by + 9), (cx - 32, by + 10), (cx - 34 + sw * 0.5, by - 18 + lag * 0.5),
            (cx - 22 + sw - lag, by - 28 + lag * 1.2)]
    tr = [3.8, 3.4, 3.2, 2.8]
    tail = cv.ribbon(tpts, tr, lilac, "fur", tex="fur", seed=51)
    cv.bands(tpts, tr, [0.28, 0.44, 0.6, 0.76], 1.3, dark, "fur", tail)
    tp = bezier(tpts, 0.97)
    cv.ellipsoid(tp[0], tp[1], 3.6, 3.6, dark, "fur", clip=tail, keep_normal=True)
    # scarf tails (long, fluttering)
    for k, (oy, ln) in enumerate(((0, 1.0), (4, 0.8))):
        cv.ribbon([(cx - 8, hy + 20 + oy), (cx - 22 + sw * 0.8, hy + 18 + oy - run * 3 + lag * 0.3),
                   (cx - 22 - 14 * ln + sw * 1.4 - run * 5 - st * 3, hy + 24 + oy - run * 7 + lag)],
                  [3.6, 3.4, 2.4], hood, "cloth", flat=0.6, tex="cloth", seed=52 + k, shade_bias=-0.04 * k)
    # back dagger arm (reverse grip, behind body)
    if st:
        bh = (cx + 6, by - 14)
        cv.capsule(cx - 4, by - 7, bh[0], bh[1], 4, 3.6, suit, "cloth", shade_bias=-0.08)
        dagger(cv, bh[0], bh[1], -1.15, 15, 1.6, flip=-1)
        cv.ellipsoid(bh[0], bh[1], 4, 3.8, lilac, "fur", tex="fur", seed=53, shade_bias=-0.06)
    else:
        bh = (cx - 15, by + 3 - P["arm"] * 0.5)
        cv.capsule(cx - 8, by - 7, bh[0], bh[1], 4, 3.6, suit, "cloth", shade_bias=-0.08)
        dagger(cv, bh[0], bh[1], 2.3, 15, 1.6, flip=1)
        cv.ellipsoid(bh[0], bh[1], 4, 3.8, lilac, "fur", tex="fur", seed=53, shade_bias=-0.06)
    foot(cv, cx - 8 + P["lfx"], P["lf"], hood, "cloth", hood, w=7, h=5.5, bias=-0.05)
    torso = cv.ellipsoid(cx + 1, by, 14.5, 14.5, suit, "cloth", pear=0.2, tex="cloth", seed=54)
    cv.ellipsoid(cx + 6, by + 3, 7, 9, lilac, "fur", clip=torso, keep_normal=True)
    cv.box(cx + 1, by + 6, 16, 2.4, sash, "cloth", rad=1, bevel=0, clip=torso, keep_normal=True)
    cv.ribbon([(cx - 9, by + 6), (cx - 15 + sw * 0.4, by + 12 - run * 2)], [2.4, 1.6], sash, "cloth", flat=0.5)
    foot(cv, cx + 9 + P["rfx"], P["rf"], hood, "cloth", hood, w=7.5, h=5.5)

    # cowl behind head + both cat ears behind head contour
    cv.ellipsoid(hx - 6, hy + 3, 22, 20, hood, "cloth", tex="cloth", seed=55, shade_bias=-0.05)
    eb = cv.ribbon([(hx - 12, hy - 12), (hx - 16 - lag * 0.3, hy - 24 + lag * 0.5), (hx - 19 + sw * 0.4 - lag, hy - 35 + lag)],
                   [8, 5, 1.4], lilac, "fur", tex="fur", seed=56, shade_bias=-0.06)
    cv.ribbon([(hx - 12, hy - 15), (hx - 16 - lag * 0.3, hy - 24 + lag * 0.5)], [4, 2.2], pink, "skin", clip=eb,
              keep_normal=True)
    ef = cv.ribbon([(hx + 11, hy - 12), (hx + 15 - lag * 0.3, hy - 24 + lag * 0.5), (hx + 18 + sw * 0.4 - lag, hy - 36 + lag)],
                   [8, 5, 1.4], lilac, "fur", tex="fur", seed=60)
    cv.ribbon([(hx + 11, hy - 15), (hx + 15 - lag * 0.3, hy - 24 + lag * 0.5)], [4, 2.2], pink, "skin", clip=ef,
              keep_normal=True)
    head = cv.ellipsoid(hx + 1, hy, 23, 19.5, lilac, "fur", pear=0.14, tex="fur", seed=57)
    # tabby stripes
    for (a, b, c, d, r0) in ((hx - 1, hy - 20, hx, hy - 13, 2.0), (hx + 5, hy - 20, hx + 5, hy - 12, 2.0),
                              (hx + 11, hy - 19, hx + 10, hy - 13, 1.8), (hx - 24, hy + 1, hx - 17, hy + 2, 1.5),
                              (hx - 24, hy + 6, hx - 18, hy + 6, 1.4), (hx + 25, hy + 2, hx + 20, hy + 3, 1.4),
                              (hx - 12, hy - 17, hx - 9, hy - 12, 1.6)):
        cv.ribbon([(a, b), (c, d)], [r0, 0.7], dark, "fur", clip=head, keep_normal=True)
    # scarf mask over the mouth
    cv.ellipsoid(hx + 3, hy + 21, 27, 11.5, hood, "cloth", clip=head, keep_normal=True, tex="cloth", seed=58)
    cv.ribbon([(hx - 19, hy + 15), (hx + 2, hy + 21), (hx + 23, hy + 14)], [6, 7, 6], hood, "cloth", tex="cloth",
              seed=59)
    cv.ribbon([(hx - 16, hy + 12), (hx + 3, hy + 17), (hx + 21, hy + 11)], [1.0, 1.0, 1.0], sash, "cloth", clip=head,
              keep_normal=True)
    ey = hy + 2
    eyes(cv, hx, ey, X["eye_cat"], P["blink"], w=4, h=5, far=-6, near=12, look=(1, 0))
    blush(cv, hx, ey, head, far=-12, near=19, dy=6, amt=0.45)

    # front dagger arm
    if st:
        fh = (cx + 26, by - 4)
        L.back.smear(cx + 22, by - 10, 30, 11, -2.1, 0.75, X["fx_violet"])
        L.back.smear(cx + 24, by - 8, 28, 9, 2.05, -0.55, X["fx_violet"])
        L.front.sparkle(cx + 50, by - 20, 2, X["fx_violet"][4])
        L.front.sparkle(cx + 40, by + 16, 1, X["fx_violet"][4])
        cv.capsule(cx + 10, by - 6, fh[0], fh[1], 4, 3.6, suit, "cloth", tex="cloth")
        dagger(cv, fh[0], fh[1], 0.45, 17, 2.0, flip=-1)
    else:
        fh = (cx + 20, by + 1 + P["arm"])
        cv.capsule(cx + 9, by - 6, fh[0], fh[1], 4, 3.6, suit, "cloth", tex="cloth")
        dagger(cv, fh[0], fh[1], -0.75 + P["wrot"], 17, 2.0, flip=-1)
    cv.ellipsoid(fh[0], fh[1], 4.4, 4.2, lilac, "fur", tex="fur", seed=61)


# ===========================================================================
# 5  FLOWER LAMB HEALER  (signature: cloud wool + flower crown + golden sun staff)
def flower(cv, x, y, petal, centre):
    f = cv.part()
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        cv.ellipsoid(x + math.cos(a) * 2.3, y + math.sin(a) * 2.3, 2.0, 2.0, petal, "cloth", part=f)
    cv.px(x, y, centre[4])
    cv.px(x + 1, y, centre[3])
    cv.px(x, y + 1, centre[3])
    cv.px(x + 1, y + 1, centre[2])


def sun_emblem(cv, L, x, y, r, rays=8, rot=0.0):
    gold, sun = R["gold"], X["fx_sun"]
    rp = cv.part()
    for k in range(rays):
        a = rot + k * 2 * math.pi / rays
        ca, sa = math.cos(a), math.sin(a)
        nx, ny = -sa, ca
        cv.poly([(x + ca * (r - 1) + nx * 2.4, y + sa * (r - 1) + ny * 2.4), (x + ca * (r + 5), y + sa * (r + 5)),
                 (x + ca * (r - 1) - nx * 2.4, y + sa * (r - 1) - ny * 2.4)], gold, "metal", part=rp, bevel=1.2)
    cv.ellipsoid(x, y, r, r, gold, "metal")
    cv.ellipsoid(x, y, r - 1.8, r - 1.8, sun, "glow")
    # tiny sun face
    cv.px(x - 2, y - 1, R["bronze"][1])
    cv.px(x + 2, y - 1, R["bronze"][1])
    cv.px(x - 1, y + 2, R["bronze"][1])
    cv.px(x, y + 2, R["bronze"][1])
    cv.px(x + 1, y + 2, R["bronze"][1])


def hero_lamb(L, P):
    cv = L.main
    cx, hx, hy, by = frame_geo(P, 57, 97)
    sw, lag, run, st = P["sway"], P["lag"], P["run"], P["strike"]
    wool, skin, robe, pink = R["wool"], X["lamb_skin"], X["robe_white"], R["cloth_pink"]
    gold, horn, hoof = R["gold"], X["horn"], X["hoof"]

    # back wool sleeve
    sl = cv.ellipsoid(cx - 15, by + 1 - P["arm"] * 0.5, 6.5, 7.5, wool, "fur", tex="fluff", seed=61, shade_bias=-0.06)
    cv.ellipsoid(cx - 18, by + 7 - P["arm"] * 0.5, 5.5, 5, wool, "fur", part=sl, tex="fluff", seed=62,
                 shade_bias=-0.06)
    foot(cv, cx - 8 + P["lfx"], P["lf"], hoof, "skin", hoof, w=6.5, h=5, bias=-0.05)
    # robe + pink trim + sash
    rb = cv.ellipsoid(cx + 1, by + 1, 17, 17, robe, "cloth", pear=0.3, tex="cloth", seed=63)
    cv.box(cx + 1, by + 15, 26, 2.2, pink, "cloth", rad=0, bevel=0, clip=rb, keep_normal=True)
    cv.poly([(cx + 4, by - 16), (cx + 8, by - 16), (cx + 9, by + 16), (cx + 3, by + 16)], pink, "cloth", bevel=0,
            clip=rb, keep_normal=True)
    cv.poly([(cx + 5, by - 16), (cx + 7, by - 16), (cx + 7.5, by + 16), (cx + 4.5, by + 16)], gold, "metal", bevel=0,
            clip=rb, keep_normal=True)
    foot(cv, cx + 9 + P["rfx"], P["rf"], hoof, "skin", hoof, w=7, h=5)
    # wool collar (lumpy)
    col = cv.part()
    for k in range(6):
        a = math.pi * (0.95 - k * 0.18)
        cv.ellipsoid(cx + 1 + math.cos(a) * 15, hy + 22 - math.sin(a) * 1.5 + abs(k - 2.5) * 0.6, 5.5, 4.5, wool,
                     "fur", part=col, tex="fluff", seed=64 + k)

    # ears (floppy, sideways), wool cloud, face, horns, fringe, crown
    ebk = cv.ellipsoid(hx - 22, hy + 3 + lag * 0.5, 8, 4.2, X["lamb_ear"], "skin", rot=0.55 + lag * 0.05,
                       shade_bias=-0.05)
    cv.ellipsoid(hx - 22, hy + 3.5 + lag * 0.5, 5, 2, R["ear_pink"], "skin", rot=0.55, clip=ebk, keep_normal=True)
    cloud = cv.part()
    cv.ellipsoid(hx + 1, hy - 3, 22, 19, wool, "fur", part=cloud, tex="fluff", seed=65)
    for k in range(11):
        a = math.radians(158 + k * 22.4)
        px_ = hx + 1 + math.cos(a) * 21
        py_ = hy - 3 + math.sin(a) * 18
        cv.ellipsoid(px_, py_, 7.5, 7.0, wool, "fur", part=cloud, tex="fluff", seed=66 + k)
    face = cv.ellipsoid(hx + 3, hy + 5, 17.5, 15, skin, "skin", pear=0.12)
    # horns (curled spirals)
    for (sgn, base, sb) in ((-1, hx - 13, -0.06), (1, hx + 17, 0.0)):
        hp = [(base, hy - 6), (base + sgn * 13, hy - 11), (base + sgn * 17, hy + 5), (base + sgn * 7, hy + 6)]
        hr = [4.6, 4.2, 3.2, 1.8]
        h_ = cv.ribbon(hp, hr, horn, "skin", shade_bias=sb)
        cv.bands(hp, hr, [0.2, 0.38, 0.56, 0.74], 0.7, horn, "skin", h_, extra=0)
        for t in (0.2, 0.38, 0.56, 0.74):
            pass
    # darken horn ridges by forcing tone on band pixels is noisy; keep the bands as subtle inner lines
    fr = cv.part()
    for (a, b, r) in ((hx - 11, hy - 10, 6.0), (hx - 3, hy - 13, 6.5), (hx + 6, hy - 13, 6.5), (hx + 14, hy - 11, 6.0)):
        cv.ellipsoid(a, b, r, r - 0.8, wool, "fur", part=fr, tex="fluff", seed=int(a))
    efr = cv.ellipsoid(hx + 27, hy + 4 + lag * 0.5, 8, 4.2, X["lamb_ear"], "skin", rot=-0.55 - lag * 0.05)
    cv.ellipsoid(hx + 27, hy + 4.5 + lag * 0.5, 5, 2, R["ear_pink"], "skin", rot=-0.55, clip=efr, keep_normal=True)
    # flower crown
    fls = [(hx - 15, hy - 16, 0), (hx - 7, hy - 21, 1), (hx + 2, hy - 23, 0), (hx + 11, hy - 22, 1),
           (hx + 19, hy - 17, 0)]
    for (a, b, k) in fls[:-1]:
        cv.ellipsoid(a + 4.5, b - 1, 2.4, 1.5, R["leaf"], "leaf", rot=-0.4)
    for (a, b, k) in fls:
        if k == 0:
            flower(cv, a, b - lag * 0.3, R["flower_pink"], R["flower_yellow"])
        else:
            flower(cv, a, b - lag * 0.3, R["flower_yellow"], R["bronze"])
    ey = hy + 5
    eyes(cv, hx, ey, X["eye_lamb"], P["blink"], w=4, h=5, far=-4, near=12)
    blush(cv, hx, ey, face, far=-9, near=18, dy=6, amt=0.6)
    cv.px(hx + 4, ey + 5, R["ear_pink"][1])
    cv.px(hx + 5, ey + 5, R["ear_pink"][1])
    cv.px(hx + 3, ey + 7, skin[0])
    cv.px(hx + 4, ey + 8, skin[0])
    cv.px(hx + 5, ey + 8, skin[0])
    cv.px(hx + 6, ey + 7, skin[0])

    # sun staff
    if st:
        hx_, hy_ = cx + 24, by - 8
        ang = -0.95
        top = (hx_ + math.cos(ang) * 30, hy_ + math.sin(ang) * 30)
        butt = (hx_ - math.cos(ang) * 12, hy_ - math.sin(ang) * 12)
        L.back.smear(hx_ - 4, hy_ + 6, 40, 14, -2.7, -0.55, X["fx_sun"])
        L.halo(top[0], top[1], 16, X["fx_sun"][4])
        for k in range(8):
            a = k * math.pi / 4 + 0.39
            L.front.streak(top[0] + math.cos(a) * 12, top[1] + math.sin(a) * 12, top[0] + math.cos(a) * 17,
                           top[1] + math.sin(a) * 17, 1.2, X["fx_sun"])
        L.front.sparkle(top[0] - 14, top[1] + 12, 2, X["fx_sun"][4])
        rays_rot = 0.39
    else:
        hx_, hy_ = cx + 25, by + 1 + P["arm"]
        top = (hx_ + 5 + P["wrot"] * 8, hy - 17)
        butt = (hx_ - 3, FY + 1)
        L.halo(top[0], top[1], 12, X["fx_sun"][4])
        rays_rot = 0.2 * P["frame"]
    cv.ribbon([butt, top], [1.9, 2.1], gold, "metal")
    sun_emblem(cv, L, top[0], top[1], 6.5, rot=rays_rot)
    cv.capsule(cx + 11, by - 6, hx_ - 2, hy_, 4.5, 4, wool, "fur", tex="fluff", seed=70)
    cv.ellipsoid(hx_ - 4, hy_ + 0.5, 3.8, 3.6, pink, "cloth")
    cv.ellipsoid(hx_, hy_, 4.4, 4.2, skin, "skin")


# ===========================================================================
HEROES = [
    (hero_bunny, dict(bob=0.8, stride=1.0, lean=2.0)),
    (hero_owl, dict(bob=0.6, stride=0.7, lean=1.5)),
    (hero_fox, dict(bob=1.0, stride=1.2, lean=2.5)),
    (hero_panda, dict(bob=0.8, stride=0.9, lean=1.5)),
    (hero_cat, dict(bob=0.7, stride=1.2, lean=3.0, idle_lean=1.0)),
    (hero_lamb, dict(bob=1.0, stride=0.8, lean=1.5)),
]
NAMES = ["bunny", "owl", "fox", "panda", "cat", "lamb"]


def render(h, f):
    fn, kw = HEROES[h]
    L = Layers()
    fn(L, pose(f, **kw))
    return L.compose()


def check(img, tag):
    """Spec check: 2px margin incl. outline, top >= 6, solid foot row 118 + outline row 119."""
    bb = img.getbbox()
    msg = []
    if bb is None:
        return ["%s empty" % tag]
    x0, y0, x1, y1 = bb
    if x0 < 2 or x1 > S - 2:
        msg.append("x-margin %d..%d" % (x0, x1 - 1))
    if y0 < 6:
        msg.append("top %d" % y0)
    if y1 - 1 != 119:
        msg.append("bottom %d" % (y1 - 1))
    return ["%s: %s" % (tag, ", ".join(msg))] if msg else []


def main():
    os.makedirs(OUT, exist_ok=True)
    only = [int(a) for a in sys.argv[1:]] if len(sys.argv) > 1 else list(range(6))
    sheet_path = os.path.join(OUT, "heroes_anim.png")
    if os.path.exists(sheet_path) and len(only) < 6:
        sheet = Image.open(sheet_path).convert("RGBA")
    else:
        sheet = Image.new("RGBA", (S * 6, S * 6), (0, 0, 0, 0))
    problems = []
    for h in only:
        for f in range(6):
            im = render(h, f)
            problems += check(im, "%s f%d" % (NAMES[h], f))
            sheet.paste(Image.new("RGBA", (S, S), (0, 0, 0, 0)), (h * S, f * S))
            sheet.paste(im, (h * S, f * S))
    sheet.save(sheet_path)
    sheet.crop((0, 0, S * 6, S)).save(os.path.join(OUT, "heroes_atlas.png"))
    bg = Image.new("RGBA", sheet.size, BG)
    bg.alpha_composite(sheet)
    bg.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(os.path.join(OUT, "review_2x.png"))
    idle = Image.new("RGBA", (S * 6, S), BG)
    idle.alpha_composite(sheet.crop((0, 0, S * 6, S)))
    idle.resize((S * 6 * 4, S * 4), Image.NEAREST).save(os.path.join(OUT, "review_idle_4x.png"))
    # per-hero strips (3x) for close review
    for h in only:
        st = Image.new("RGBA", (S * 6, S), BG)
        for f in range(6):
            st.alpha_composite(sheet.crop((h * S, f * S, h * S + S, f * S + S)), (f * S, 0))
        st.resize((S * 6 * 2, S * 2), Image.NEAREST).save(os.path.join(OUT, "strip_%d_%s.png" % (h, NAMES[h])))
    print("\n".join(problems) if problems else "spec OK")


if __name__ == "__main__":
    main()
