#!/usr/bin/env python3
"""
Bunnyville v4 monsters + boss (100% pure code, PixelKit deferred-shading engine).

  A) 6 monsters x 4 frames (128x128): 0 Sprout Slime, 1 Grumpy Mushroom, 2 Twilight Bat,
     3 Moss Golem, 4 Acorn Knight, 5 Mimic.  Frames = idle/move loop (bob + squash&stretch + secondary).
  B) Boss: Giant Sprout Slime King, 160x160 x 4 frames (breathe / squash loop), baseline y=150.

All face screen-right (the game flips), key light top-left, ground monsters stand on y=118
(lowest fill row; outline row 119). Output goes to build/v4/monsters/ (staging only).

Usage: python3 tools/pixelkit/monsters.py [out_dir]
"""
import os
import sys
import math
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import Canvas, _norm3  # noqa: E402
from palette import R, ramp, INK, SPARK, mix  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "v4", "monsters")
BG = (0x3a, 0x5c, 0x46, 255)
TAU = math.pi * 2

# ---------------------------------------------------------------------------
# monster ramps (new colours only via palette.ramp)
C = dict(
    slime=R["jelly_green"],
    slime_in=R["jelly_mint"],
    leaf=R["leaf"],
    leaf_dk=R["leaf_dark"],
    eye_rasp=ramp("#d8405e"),
    blush=R["blush"],
    mouth=ramp("#a8304a"),
    tooth=ramp("#fff6e8", hue_shift=1.3, contrast=0.6),
    mush=R["mush_red"],
    dot=R["mush_cap_dot"],
    stem=ramp("#f1dab0", contrast=0.75),
    shoe=ramp("#9a5c38"),
    eye_amber=ramp("#f29a1f"),
    bat=R["bat_purple"],
    membrane=ramp("#5e3aa8"),
    belly=ramp("#cdb6f0", contrast=0.8),
    eye_gold=ramp("#ffc83a"),
    stone=R["stone"],
    stone_w=R["stone_warm"],
    moss=R["moss"],
    glow_cyan=ramp("#62f2d2"),
    cap=R["acorn_cap"],
    nut=R["acorn_nut"],
    bark=R["bark"],
    glow_y=ramp("#ffe45c"),
    wood=R["wood"],
    wood_l=R["wood_light"],
    gold=R["gold"],
    cavity=ramp("#5c1830"),
    tongue=ramp("#f0587a"),
    ruby=R["ruby"],
    sapphire=R["sapphire"],
    emerald=R["emerald"],
    velvet=R["cloth_red"],
    pink=R["flower_pink"],
    yellow=R["flower_yellow"],
    blue=R["flower_blue"],
)


def rotp(p, c, a):
    ca, sa = math.cos(a), math.sin(a)
    dx, dy = p[0] - c[0], p[1] - c[1]
    return (c[0] + dx * ca - dy * sa, c[1] + dx * sa + dy * ca)


# ---------------------------------------------------------------------------
class MCanvas(Canvas):
    """Canvas + monster helpers (lathe forms, G-buffer tone patterns, gloss, rim, brows, mouths)."""

    def lathe(self, cx, y0, y1, prof, ramp_, mat="cloth", part=None, lean=None, tex=None, seed=0, clip=None,
              keep_normal=False, shade_bias=0.0, flat=0.0, vcurve=0.0, vc=0.5):
        """Surface of revolution around a (possibly leaning) vertical axis. prof(t)->half-width, t 0 top..1 bottom.
        Normal of (x-c)^2+z^2=r^2 -> (u, -u*c' - r', nz): real top/bottom shading, flat bases, drop tips.
        vcurve>0 adds vertical roundness (ny grows away from t=vc) so big fronts don't shade flat."""
        pid = self._resolve(part) if clip is None else clip
        H = float(y1 - y0)
        e = 0.6 / H

        def lz(t):
            return lean(t) if lean else 0.0

        for y in range(int(math.floor(y0)), int(math.ceil(y1)) + 1):
            t = (y + 0.5 - y0) / H
            if t < 0.0 or t > 1.0:
                continue
            r = prof(t)
            if r < 0.5:
                continue
            ta, tb = max(0.0, t - e), min(1.0, t + e)
            dr = (prof(tb) - prof(ta)) / ((tb - ta) * H)
            dc = (lz(tb) - lz(ta)) / ((tb - ta) * H)
            dr = max(-4.0, min(4.0, dr))
            c = cx + lz(t)
            k = 1.0 - flat * 0.75
            for x in range(int(math.floor(c - r)) - 1, int(math.ceil(c + r)) + 2):
                u = (x + 0.5 - c) / r
                if abs(u) > 1.0:
                    continue
                nz = math.sqrt(max(0.0, 1.0 - u * u))
                n = _norm3(u * k, (-u * dc - dr) * k + vcurve * (t - vc) * 2.0 * nz, nz + flat * 0.6)
                off = self._tex_off(tex, x, y, seed) + shade_bias
                self._write(x, y, ramp_, mat, n, off, pid, clip, keep_normal)
        return pid

    # ---- G-buffer passes on a part -------------------------------------
    def each(self, part):
        W = self.W
        return [(i % W, i // W, i) for i, p in enumerate(self.pid)
                if p == part and self.ramp[i] is not None and self.flat[i] is None]

    def shift(self, part, fn):
        """Add fn(x,y) to the shading value of every pixel of a part (patterns that keep the form)."""
        for x, y, i in self.each(part):
            self.off[i] += fn(x, y)

    def rim(self, part, tone=4, region=None, dirs=((1, 0), (0, 1), (1, 1))):
        """Cool bounce rim: part pixels touching empty space toward bottom-right get a lighter tone."""
        W, H = self.W, self.H
        marks = []
        for x, y, i in self.each(part):
            if region and not region(x, y):
                continue
            for (dx, dy) in dirs:
                X, Y = x + dx, y + dy
                if not (0 <= X < W and 0 <= Y < H) or self.ramp[Y * W + X] is None:
                    marks.append(i)
                    break
        for i in marks:
            if self.forcet[i] is None:
                self.forcet[i] = tone

    def gloss(self, cx, cy, rx, ry, a0, a1, thick, part=None, tone=5):
        """Curved specular streak (tapered) following an ellipse arc."""
        n = int(abs(a1 - a0) * max(rx, ry) * 2) + 2
        for k in range(n + 1):
            t = k / n
            a = a0 + (a1 - a0) * t
            th = max(1.0, thick * math.sin(math.pi * t))
            for j in range(int(round(th))):
                self.tone_px(cx + (rx - j) * math.cos(a), cy + (ry - j) * math.sin(a), tone, part)

    def brow(self, ex, ey, w, h, outer, slant=3, thick=2, gap=2, col=INK, ext=1):
        """Angry brow: low at the inner (nose) end, high at the outer end, thicker at the inner end."""
        top = ey - h - gap
        n = 2 * w + 2 * ext
        for k in range(n + 1):
            dx = -(w + ext) + k
            s = (dx * outer + (w + ext)) / float(2 * (w + ext))  # 0 inner .. 1 outer
            y = top - int(round(s * slant))
            t = thick if s < 0.55 else max(1, thick - 1)
            for j in range(t):
                self.px(ex + dx, y - j, col)

    def mouth(self, mx, my, w, h, inner, tooth=None, fangs=(), tongue=None):
        """Open mouth: flat upper lip, rounded jaw, optional fangs hanging from the lip."""
        for dy in range(h + 1):
            hw = w if dy == 0 else int(round(w * math.sqrt(max(0.0, 1.0 - (dy / (h + 0.6)) ** 2))))
            hw = max(1, hw)
            for dx in range(-hw, hw + 1):
                edge = dy == h or abs(dx) == hw or dy == 0
                col = INK if edge else inner
                if tongue is not None and not edge and dy == h - 1:
                    col = tongue
                self.px(mx + dx, my + dy, col)
        for fx in fangs:
            self.px(mx + fx, my + 1, tooth)
            if h >= 3:
                self.px(mx + fx, my + 2, tooth)

    def frown(self, mx, my, w, h, inner, tooth=None):
        """Grumpy open mouth: rounded upper arc, flat lower lip, optional tooth poking up."""
        for dy in range(h + 1):
            k = h - dy
            hw = w if k == 0 else int(round(w * math.sqrt(max(0.0, 1.0 - (k / (h + 0.6)) ** 2))))
            hw = max(1, hw)
            for dx in range(-hw, hw + 1):
                edge = dy == h or abs(dx) == hw or dy == 0
                self.px(mx + dx, my + dy, INK if edge else inner)
        if tooth is not None:
            self.px(mx + 1, my + h - 1, tooth)

    def blush_flat(self, x, y, w, rmp):
        """Flat anime blush oval (for saturated bodies where a tint would turn muddy) + 2 shine strokes."""
        x, y = int(round(x)), int(round(y))
        for dx in range(-w, w + 1):
            self.px(x + dx, y, rmp[3])
            if abs(dx) < w:
                self.px(x + dx, y + 1, rmp[2] if abs(dx) < w - 1 else rmp[3])
                self.px(x + dx, y - 1, rmp[4])
        self.px(x - w + 2, y - 1, rmp[5])
        self.px(x - w + 3, y - 1, rmp[5])

    def slit_eye(self, ex, ey, w, h, rmp, outer):
        """Glowing angry almond eye with a vertical slit pupil (mimic / monsters in the dark)."""
        ex, ey = int(round(ex)), int(round(ey))
        for dy in range(-h, h + 1):
            for dx in range(-w, w + 1):
                if (dx / (w + 0.4)) ** 2 + (dy / (h + 0.4)) ** 2 > 1.0:
                    continue
                s = (dx * outer + w) / (2.0 * w)       # 0 inner .. 1 outer
                if dy < -h + 1 + int(round((1 - s) * h * 0.9)):  # angry lid cut, lower at the inner side
                    continue
                col = rmp[5] if dy < 0 else rmp[4]
                if abs(dx) <= 0:
                    col = INK
                self.px(ex + dx, ey + dy, col)
        self.px(ex - outer * 2, ey - 0, SPARK)

    def sparkle(self, x, y, big=False):
        self.px(x, y, SPARK)
        if big:
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                self.px(x + dx, y + dy, SPARK)


def blush(cv, x, y, rx, ry, part, amt=0.5):
    cv.tint(x, y, rx, ry, C["blush"][3], amt, part=part)


# ---------------------------------------------------------------------------
# shared shapes
def drop_prof(W, tip=0.75, belly=0.74, flare=0.03, tuck=0.30):
    def f(t):
        if t < belly:
            s = t / belly
            return W * (1.0 - (1.0 - s) ** 2) ** tip
        s = (t - belly) / (1.0 - belly)
        return W * (1.0 + flare * s - tuck * s ** 5)
    return f


def sprout(cv, x, y, sway, scale=1.0, leaf_ramp=None):
    """Two-leaf sprout: curved stem + two flat leaves with a darker midrib."""
    lr = leaf_ramp or C["leaf"]
    s = scale
    top = (x + sway * 0.6 * s, y - 9 * s)
    stem = cv.ribbon([(x, y + 2), (x - 1 * s, y - 4 * s), top], [1.8 * s, 1.6 * s, 1.4 * s], C["leaf_dk"], "leaf")
    a = sway * 0.05
    L = rotp((top[0] - 14 * s, top[1] - 5 * s), top, a)
    Lc = rotp((top[0] - 7 * s, top[1] - 8 * s), top, a)
    Rr = rotp((top[0] + 15 * s, top[1] - 7 * s), top, a)
    Rc = rotp((top[0] + 8 * s, top[1] - 10 * s), top, a)
    lp = cv.ribbon([top, Lc, L], [1.0 * s, 4.2 * s, 0.8 * s], lr, "leaf", flat=0.55, shade_bias=-0.04)
    cv.line(top[0] - 1, top[1] - 1, (Lc[0] + L[0]) / 2, (Lc[1] + L[1]) / 2 + 0.5, lr[2], part=lp)
    rp = cv.ribbon([top, Rc, Rr], [1.0 * s, 4.6 * s, 0.8 * s], lr, "leaf", flat=0.55)
    cv.line(top[0] + 1, top[1] - 1, (Rc[0] + Rr[0]) / 2, (Rc[1] + Rr[1]) / 2 + 0.5, lr[2], part=rp)
    return stem, lp, rp


# ---------------------------------------------------------------------------
# 0 Sprout Slime
def slime(f):
    cv = MCanvas(128)
    sq = (0.0, 1.0, 0.2, -1.0)[f]           # +1 squash, -1 stretch
    lean_amt = (0.0, -1.5, 1.0, 2.0)[f]
    W = 37.0 * (1 + 0.08 * sq)
    H = 60.0 * (1 - 0.10 * sq)
    base = 119.0
    cx = 62.0
    top = base - H

    def lean(t):
        return lean_amt * (1 - t) ** 2

    body = cv.lathe(cx, top, base, drop_prof(W, tip=0.72), C["slime"], "jelly", lean=lean)
    # sprout on the tip (lags the body)
    sprout(cv, cx + lean(0) + 1, top + 2, (0, 4, -2, -5)[f])
    # inner bubbles (clipped into the jelly, own little sphere normals)
    for (bx, by, r) in ((-17, -13, 3.2), (-24, -24, 2.0), (-8, -7, 1.6), (21, -11, 2.4), (11, -36, 1.4),
                        (-14, -40, 1.2), (27, -22, 1.3)):
        X, Y = cx + bx * W / 37.0, base + by * H / 60.0
        cv.ellipsoid(X, Y, r, r, C["slime_in"], "jelly", clip=body)
        cv.tone_px(X - r * 0.4, Y - r * 0.4, 5, body)
    # dark inner core shading near the bottom (subsurface depth)
    cv.shift(body, lambda x, y: -0.10 if (y > base - 10 and abs(x - cx) < W * 0.55) else 0.0)
    # gloss
    gx, gy = cx + lean(0.35) - W * 0.08, top + H * 0.52
    cv.gloss(gx, gy, W * 0.78, H * 0.42, math.radians(195), math.radians(250), 3.2, body)
    cv.gloss(gx, gy, W * 0.78, H * 0.42, math.radians(257), math.radians(266), 2.0, body)
    cv.rim(body, 4, region=lambda x, y: x > cx + 6 and y > top + H * 0.45)
    # face (3/4 right)
    fx = cx + lean(0.55)
    ey = int(base - H * 0.42)
    iris = C["eye_rasp"]
    cv.anime_eye(fx - 6, ey, 4, 5, iris, outer=-1)
    cv.anime_eye(fx + 13, ey, 4, 5, iris, outer=1)
    cv.brow(fx - 6, ey, 4, 5, -1, slant=2, thick=2, gap=2)
    cv.brow(fx + 13, ey, 4, 5, 1, slant=2, thick=2, gap=2)
    blush(cv, fx - 13, ey + 7, 4, 2.2, body)
    blush(cv, fx + 21, ey + 7, 3.5, 2.2, body)
    cv.mouth(int(fx + 4), ey + 6, 3, 3, C["mouth"][2], C["tooth"][4], fangs=(-2,), tongue=C["tongue"][3])
    return cv.bake()


# ---------------------------------------------------------------------------
# 1 Grumpy Mushroom
def mushroom(f):
    cv = MCanvas(128)
    cx = 62.0
    lf, rf = ((0, 0), (-4, 0), (0, 0), (0, -4))[f]
    bob = (0, -2, 0, -2)[f]
    lag = (1, 0, -1, 0)[f]          # cap lags behind the body bob
    tilt = (0.0, -0.04, 0.0, 0.04)[f]
    stem_r, cap_r, dot = C["stem"], C["mush"], C["dot"]

    # back arm (screen-left), feet
    cv.ellipsoid(cx - 22, 92 + bob - lf * 0.5, 5, 5.5, stem_r, "skin", shade_bias=-0.05)
    cv.ellipsoid(cx - 10, 113.5 + lf, 8.5, 5, C["shoe"], "skin", pear=0.1)
    # stem body
    sy0, sy1 = 64 + bob, 112.0

    def stem_prof(t):
        return 19.5 * (0.80 + 0.22 * math.sin(math.pi * min(1.0, t * 1.1))) * (1 - 0.25 * max(0.0, t - 0.9) / 0.1)

    stem = cv.lathe(cx, sy0, sy1, stem_prof, stem_r, "skin", tex="fur", seed=2)
    cv.ellipsoid(cx + 11, 113.5 + rf, 8.5, 5, C["shoe"], "skin", pear=0.1)
    # front arm: raised angry fist
    fist_y = 86 + bob + (0, -3, 0, 2)[f]
    cv.capsule(cx + 18, 92 + bob, cx + 25, fist_y + 3, 3.2, 3.0, stem_r, "skin")
    cv.ellipsoid(cx + 26, fist_y, 5.5, 5.5, stem_r, "skin", tex="fur", seed=4)
    # cap
    cy0, cy1 = 28 + bob + lag, 73 + bob + lag

    def cap_prof(t):
        if t < 0.82:
            s = t / 0.82
            return 41.0 * (1.0 - (1.0 - s) ** 2.2) ** 0.62
        s = (t - 0.82) / 0.18
        return 41.0 * (1.0 - 0.10 * s * s)

    capc = (cx, (cy0 + cy1) / 2)
    cap = cv.lathe(cx, cy0, cy1, cap_prof, cap_r, "skin", lean=lambda t: tilt * 30 * (1 - t))
    H = cy1 - cy0
    # spots, foreshortened onto the dome
    for (u, t, s) in ((-0.55, 0.42, 6.5), (0.12, 0.22, 5.5), (0.62, 0.52, 5.0), (-0.12, 0.66, 4.2),
                      (0.88, 0.80, 2.8), (-0.88, 0.78, 3.2), (0.38, 0.86, 2.6), (-0.42, 0.12, 3.0)):
        r = cap_prof(t)
        X = cx + tilt * 30 * (1 - t) + u * r
        Y = cy0 + t * H
        sx = s * math.sqrt(max(0.15, 1 - u * u))
        sy = s * (0.55 + 0.45 * min(1.0, t * 1.8)) * 0.85
        cv.ellipsoid(X, Y, sx, sy, dot, "skin", clip=cap, keep_normal=True)
    # cap underside rim (dark band right under the cap edge reads as the gill shadow)
    cv.gloss(cx - 12, cy0 + H * 0.62, 30, 22, math.radians(200), math.radians(245), 2.6, cap)
    cv.rim(cap, 4, region=lambda x, y: x > cx + 10)
    cv.rim(stem, 4, region=lambda x, y: x > cx + 8)
    # face on the stem
    ey = int(86 + bob)
    cv.anime_eye(cx - 5, ey, 4, 5, C["eye_amber"], outer=-1, look=(1, 0))
    cv.anime_eye(cx + 12, ey, 4, 5, C["eye_amber"], outer=1, look=(1, 0))
    cv.brow(cx - 4, ey, 5, 5, -1, slant=3, thick=2, gap=1)
    cv.brow(cx + 13, ey, 5, 5, 1, slant=3, thick=2, gap=1)
    blush(cv, cx - 11, ey + 7, 3.5, 2, stem, 0.45)
    blush(cv, cx + 19, ey + 7, 3.5, 2, stem, 0.45)
    # grumpy frown with a tooth
    mx, my = int(cx + 4), ey + 9
    for dx in range(-3, 4):
        cv.px(mx + dx, my - (1 if abs(dx) < 2 else 0), INK)
    cv.px(mx + 1, my, C["tooth"][4])
    # puff of anger mark on cap
    return cv.bake()


# ---------------------------------------------------------------------------
# 2 Twilight Bat
def bat(f):
    cv = MCanvas(128)
    lift = (0.35, 1.0, -0.15, -0.95)[f]
    bob = (0, 2, 1, -2)[f]
    cx, cy = 64.0, 70.0 + bob
    mem, bone, body_r = C["membrane"], C["bat"], C["bat"]

    def wing(sx, sy, side, span, bias):
        phi = lift * 0.62
        sp = span * (1.0 - 0.10 * abs(lift))
        loc = dict(O=(0, -3), E=(-14, -10), Wr=(-25, -15), T1=(-45, -12), T2=(-43, 4), T3=(-31, 15), A=(-5, 10),
                   TH=(-24, -20))
        if lift < 0:  # wing tips curl when pushing down
            loc["T1"] = (-43, -6)
            loc["T2"] = (-38, 10)

        def tr(p):
            x, y = p[0] * sp, p[1]
            ca, sa = math.cos(phi), math.sin(phi)
            xx, yy = x * ca - y * sa, x * sa + y * ca
            return (sx + (xx if side < 0 else -xx), sy + yy)

        P = {k: tr(v) for k, v in loc.items()}

        def scal(a, b, k=0.32):
            m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            return (m[0] + (P["Wr"][0] - m[0]) * k, m[1] + (P["Wr"][1] - m[1]) * k)

        poly = [P["O"], P["E"], P["Wr"], P["T1"], scal(P["T1"], P["T2"]), P["T2"], scal(P["T2"], P["T3"]),
                P["T3"], scal(P["T3"], P["A"], 0.25), P["A"]]
        m = cv.poly(poly, mem, "cloth", bevel=2.0, dome=0.3, shade_bias=bias)
        # translucent membrane: brighter between the finger bones
        wr = P["Wr"]
        cv.shift(m, lambda x, y: 0.10 if math.hypot(x - wr[0], y - wr[1]) > 14 else 0.0)
        bp = cv.part()
        cv.ribbon([P["O"], P["E"], P["Wr"]], [2.6, 2.2, 1.7], bone, "fur", part=bp, shade_bias=bias)
        for k in ("T1", "T2", "T3"):
            cv.capsule(wr[0], wr[1], P[k][0], P[k][1], 1.4, 0.6, bone, "fur", part=bp, shade_bias=bias)
        cv.capsule(wr[0], wr[1], P["TH"][0], P["TH"][1], 1.4, 0.5, C["tooth"], "skin")  # thumb claw

    wing(cx + 9, cy - 4, +1, 0.90, -0.06)   # far wing (screen-right)
    wing(cx - 9, cy - 4, -1, 1.0, 0.0)      # near wing (screen-left)
    # ears (both behind head contour so they sprout cleanly from top of skull)
    ear_l = cv.ribbon([(cx - 9, cy - 10), (cx - 15, cy - 22), (cx - 15, cy - 33)], [6.0, 4.5, 1.0], body_r, "fur",
                      shade_bias=-0.04)
    cv.ribbon([(cx - 10, cy - 12), (cx - 14, cy - 22), (cx - 14.5, cy - 29)], [3.0, 2.2, 0.6], C["pink"], "skin",
              clip=ear_l, keep_normal=True)
    ear_r = cv.ribbon([(cx + 9, cy - 10), (cx + 15, cy - 22), (cx + 17, cy - 34)], [6.0, 4.6, 1.0], body_r, "fur")
    cv.ribbon([(cx + 10, cy - 12), (cx + 14, cy - 22), (cx + 16, cy - 30)], [3.0, 2.3, 0.6], C["pink"], "skin",
              clip=ear_r, keep_normal=True)
    # feet
    cv.capsule(cx - 5, cy + 14, cx - 6, cy + 20, 2.0, 1.4, C["membrane"], "fur")
    cv.capsule(cx + 6, cy + 14, cx + 6, cy + 20, 2.0, 1.4, C["membrane"], "fur")
    body = cv.ellipsoid(cx, cy, 18, 16.5, body_r, "fur", pear=0.12, tex="fur", seed=7)
    cv.ellipsoid(cx + 3, cy + 7, 10, 8.5, C["belly"], "fur", clip=body, keep_normal=True, tex="fur", seed=8)
    # fluffy tuft on head
    cv.ribbon([(cx - 4, cy - 15), (cx - 1, cy - 20), (cx + 3, cy - 16)], [2.6, 2.8, 2.2], body_r, "fur", part=body)
    cv.rim(body, 4, region=lambda x, y: x > cx + 5 and y > cy)
    # face
    ey = int(cy - 2)
    cv.anime_eye(cx - 4, ey, 4, 5, C["eye_gold"], outer=-1, look=(1, 0))
    cv.anime_eye(cx + 11, ey, 4, 5, C["eye_gold"], outer=1, look=(1, 0))
    cv.brow(cx - 3, ey, 4, 5, -1, slant=2, thick=2, gap=1)
    cv.brow(cx + 12, ey, 4, 5, 1, slant=2, thick=2, gap=1)
    blush(cv, cx - 10, ey + 7, 3.2, 2, body, 0.5)
    blush(cv, cx + 18, ey + 7, 3.0, 2, body, 0.5)
    mx, my = int(cx + 5), ey + 8
    for dx in range(-3, 4):
        cv.px(mx + dx, my + (1 if abs(dx) == 1 else 0), INK)
    for fx in (-2, 2):
        cv.px(mx + fx, my + 1 + (0 if abs(fx) == 1 else 0), C["tooth"][4])
        cv.px(mx + fx, my + 2, C["tooth"][4])
    return cv.bake()


# ---------------------------------------------------------------------------
# 3 Moss Golem
def golem(f):
    cv = MCanvas(128)
    cx = 64.0
    bob = (0, -2, 0, -2)[f]
    ll, rl = ((0, 0), (-3, 0), (0, 0), (0, -3))[f]
    swing = (0, 3, 0, -3)[f]
    st, stw, moss = C["stone"], C["stone_w"], C["moss"]
    by = 74 + bob
    # back arm (screen-left)
    cv.ellipsoid(cx - 30, by - 10, 9, 8, stw, "stone", tex="stone", seed=11, shade_bias=-0.06)
    cv.box(cx - 36, by + 12 - swing, 9, 10, stw, "stone", rad=4, bevel=3, tex="stone", seed=12, dome=0.4,
           shade_bias=-0.06)
    # legs
    cv.box(cx - 13, 110.5 + ll, 9, 8, st, "stone", rad=3, bevel=3, tex="stone", seed=13, dome=0.3)
    cv.box(cx + 14, 110.5 + rl, 9, 8, st, "stone", rad=3, bevel=3, tex="stone", seed=14, dome=0.3)
    # body block
    body = cv.box(cx, by, 29, 27, st, "stone", rad=8, bevel=5, tex="stone", seed=10, dome=0.35)
    # embedded warm stones
    for (dx, dy, r) in ((-18, 14, 4), (-21, -2, 3), (19, 18, 3.5)):
        cv.ellipsoid(cx + dx, by + dy, r + 1, r, stw, "stone", part=body, tex="stone", seed=15)
    # cracks
    for (pts) in (((cx - 8, by + 16), (cx - 5, by + 20), (cx - 7, by + 25)),
                  ((cx + 20, by - 12), (cx + 24, by - 9), (cx + 23, by - 4))):
        for a, b in zip(pts[:-1], pts[1:]):
            cv.line(a[0], a[1], b[0], b[1], st[1], part=body)
    # glowing chest rune
    gl = C["glow_cyan"]
    rx, ry = cx + 3, by + 13
    for (a, b) in (((rx, ry - 5), (rx + 4, ry)), ((rx + 4, ry), (rx, ry + 5)), ((rx, ry + 5), (rx - 4, ry)),
                   ((rx - 4, ry), (rx, ry - 5))):
        cv.line(a[0], a[1], b[0], b[1], gl[4], part=body)
    cv.px(rx, ry, gl[5], part=body)
    cv.tint(rx, ry, 8, 8, gl[3], 0.25, part=body)
    # moss cap with drips
    mtop = by - 27
    mp = cv.part()
    for (dx, dy, rx_, ry_) in ((-18, 2, 12, 7), (-4, -1, 14, 7.5), (12, 0, 13, 7), (24, 4, 7, 6), (-26, 6, 5, 5)):
        cv.ellipsoid(cx + dx, mtop + dy + 3, rx_, ry_, moss, "leaf", part=mp, tex="leaf", seed=16)
    for (dx, L) in ((-24, 10), (-12, 6), (8, 8), (22, 12)):
        cv.capsule(cx + dx, mtop + 6, cx + dx + 0.5, mtop + 6 + L, 2.6, 2.0, moss, "leaf", part=mp, tex="leaf",
                   seed=17)
    # flowers
    for (dx, dy, col) in ((-14, -2, C["pink"]), (3, -5, C["yellow"]), (16, -1, C["blue"]), (-25, 4, C["yellow"])):
        X, Y = cx + dx, mtop + dy + 2
        for (ox, oy) in ((0, -1), (-1, 0), (1, 0), (0, 1)):
            cv.px(X + ox, Y + oy, col[4], part=mp)
        cv.px(X, Y, C["yellow"][2] if col is not C["yellow"] else C["pink"][3], part=mp)
    # eye sockets + glowing angry eyes
    ey = by - 6
    for (ex, outer) in ((cx - 7, -1), (cx + 14, 1)):
        cv.ellipsoid(ex, ey, 6, 4.5, st, "stone", clip=body, keep_normal=True, shade_bias=-0.45)
        pts = [(ex - 4, ey - 2 + (2 if outer > 0 else 0)), (ex + 4, ey - 2 + (0 if outer > 0 else 2)),
               (ex + 3, ey + 2), (ex - 3, ey + 2)]
        if outer < 0:
            pts = [(ex - 4, ey - 2), (ex + 4, ey), (ex + 3, ey + 2), (ex - 3, ey + 2)]
        else:
            pts = [(ex - 4, ey), (ex + 4, ey - 2), (ex + 3, ey + 2), (ex - 3, ey + 2)]
        cv.poly(pts, gl, "glow", bevel=0)
        cv.px(ex - 1, ey, SPARK)
        cv.tint(ex, ey, 9, 7, gl[3], 0.22, part=body)
    # jagged mouth
    mx, my = cx + 4, by + 3
    for i, dx in enumerate(range(-5, 6)):
        cv.px(mx + dx, my + (i % 2), st[0])
    cv.rim(body, 4, region=lambda x, y: x > cx + 12 and y > by)
    # front arm (screen-right)
    cv.ellipsoid(cx + 31, by - 10, 9.5, 8.5, stw, "stone", tex="stone", seed=18)
    fa = cv.box(cx + 35, by + 12 + swing, 9.5, 10, stw, "stone", rad=4, bevel=3, tex="stone", seed=19, dome=0.4)
    for k in range(3):
        cv.line(cx + 29 + k * 4, by + 18 + swing, cx + 29 + k * 4, by + 21 + swing, stw[1], part=fa)
    cv.ellipsoid(cx + 33, by - 16, 6, 3, moss, "leaf", tex="leaf", seed=20)
    return cv.bake()


# ---------------------------------------------------------------------------
# 4 Acorn Knight
def acorn(f):
    cv = MCanvas(128)
    cx = 60.0
    bob = (0, -2, 0, -2)[f]
    ll, rl = ((0, 0), (-3, 0), (0, 0), (0, -3))[f]
    sw = (0, 2, 0, -2)[f]
    cap, nut, bark = C["cap"], C["nut"], C["bark"]
    # leaf cape behind
    cape = cv.ribbon([(cx - 4, 62 + bob), (cx - 22 + sw, 78 + bob), (cx - 26 + sw * 1.5, 104)], [6, 11, 3],
                     C["leaf"], "leaf", flat=0.8, tex="leaf", seed=21)
    cv.line(cx - 6, 64 + bob, cx - 24 + sw * 1.5, 101, C["leaf"][2], part=cape)
    # legs
    cv.capsule(cx - 8, 104 + bob * 0.5, cx - 9, 113 + ll, 3.5, 3.5, bark, "wood")
    cv.ellipsoid(cx - 10, 115.5 + ll, 5.5, 3, bark, "wood")
    # spear shaft (held in front hand, behind the body edge)
    sx0, sy0, sx1, sy1 = cx + 30 + sw * 0.3, 114.0, cx + 34 + sw * 0.6, 22.0
    cv.capsule(sx0, sy0, sx1, sy1, 1.8, 1.6, bark, "wood", tex="wood", seed=22)
    # thorn tip: leaf blade
    tipc = (sx1, sy1)
    blade = [(tipc[0], tipc[1] - 15), (tipc[0] + 3.5, tipc[1] - 6), (tipc[0] + 1.5, tipc[1] + 1),
             (tipc[0] - 1.5, tipc[1] + 1), (tipc[0] - 3.5, tipc[1] - 6)]
    cv.poly(blade, R["steel"], "metal", bevel=2)
    cv.ellipsoid(tipc[0], tipc[1] + 2, 2.6, 1.8, C["leaf"], "leaf")
    # nut body
    ny0, ny1 = 54 + bob, 110.0 + bob * 0.5

    def nut_prof(t):
        return 23.0 * (math.sin(math.pi * (0.10 + 0.86 * t)) ** 0.55) * (1 - 0.12 * t)

    body = cv.lathe(cx, ny0, ny1, nut_prof, nut, "skin")
    # vertical grain stripes on the nut (decals keep the round form)
    cv.shift(body, lambda x, y: -0.08 if int((x - cx) * 0.33 + 50) % 3 == 0 else 0.0)
    cv.gloss(cx - 4, ny0 + 30, 17, 22, math.radians(160), math.radians(205), 2.2, body)
    cv.rim(body, 4, region=lambda x, y: x > cx + 6)
    # belt
    cv.box(cx, 90 + bob, 24, 2.4, R["leather"], "cloth", rad=1, bevel=0, clip=body, keep_normal=True)
    cv.box(cx + 4, 90 + bob, 3, 3, C["gold"], "metal", rad=1, bevel=1.5)
    # front leg
    cv.capsule(cx + 8, 104 + bob * 0.5, cx + 9, 113 + rl, 3.5, 3.5, bark, "wood")
    cv.ellipsoid(cx + 11, 115.5 + rl, 5.5, 3, bark, "wood")
    # helmet (acorn cap)
    hy0, hy1 = 22 + bob, 64 + bob

    def cap_prof(t):
        if t < 0.80:
            s = t / 0.80
            return 29.0 * (1.0 - (1.0 - s) ** 2) ** 0.6
        s = (t - 0.8) / 0.2
        return 29.0 * (1.0 - 0.18 * s * s)

    helm = cv.lathe(cx, hy0, hy1, cap_prof, cap, "wood")
    # scale lattice (diamond pattern) carved into the G-buffer
    def scales(x, y):
        a = (x + y) % 6
        b = (x - y) % 6
        if a == 0 or b == 0:
            return -0.22
        if a == 3 and b == 3:
            return 0.12
        return 0.0
    cv.shift(helm, scales)
    # rolled rim band
    rim = cv.lathe(cx, hy1 - 8, hy1, lambda t: 25.0 + 4.0 * math.sin(math.pi * t),
                   C["wood_l"], "wood", tex="wood", seed=23)
    # visor slit
    vy = hy1 - 14
    for x in range(int(cx - 14), int(cx + 25)):
        cv.px(x, vy, INK)
        cv.px(x, vy + 1, INK)
        cv.px(x, vy + 2, INK)
    for (ex, outer) in ((cx - 3, -1), (cx + 15, 1)):
        for dx in range(-3, 4):
            yy = vy + 1 + (1 if (dx * outer) < -1 else 0)
            cv.px(ex + dx, yy, C["glow_y"][4])
        cv.px(ex - 1, vy + 1, SPARK)
    # stem nub + leaf plume
    cv.ribbon([(cx + 1, hy0 + 2), (cx + 1, hy0 - 4), (cx + 5, hy0 - 7)], [2.4, 2.0, 1.5], bark, "wood")
    pl = cv.ribbon([(cx + 3, hy0 - 4), (cx - 8 - sw, hy0 - 12), (cx - 18 - sw * 1.5, hy0 - 8)], [1.0, 4.0, 0.8],
                   C["leaf"], "leaf", flat=0.6)
    cv.line(cx + 2, hy0 - 5, cx - 14 - sw, hy0 - 10, C["leaf"][2], part=pl)
    cv.rim(helm, 4, region=lambda x, y: x > cx + 10)
    # shield: tree-slice with rings (screen-left, in front)
    shx, shy = cx - 20, 88 + bob
    sh = cv.ellipsoid(shx, shy, 11, 12.5, C["wood_l"], "wood", bulge=0.5)
    cv.ellipsoid(shx, shy, 11, 12.5, bark, "wood", bulge=0.5, clip=sh, keep_normal=True, tex="wood", seed=24)
    cv.ellipsoid(shx, shy, 8.5, 10, C["wood_l"], "wood", bulge=0.5, clip=sh, keep_normal=True)
    for rr in (6.5, 4.0):
        cv.shift(sh, lambda x, y, rr=rr: -0.16 if abs(math.hypot((x + 0.5 - shx) / 0.85, y + 0.5 - shy) - rr * 1.15) < 0.6 else 0.0)
    cv.ellipsoid(shx, shy, 2.2, 2.2, C["leaf"], "leaf")
    # front hand on spear
    hxp = sx0 + (sx1 - sx0) * 0.35
    hyp = sy0 + (sy1 - sy0) * 0.35
    cv.capsule(cx + 18, 80 + bob, hxp - 2, hyp, 3, 3, nut, "skin")
    cv.ellipsoid(hxp, hyp, 4, 4, nut, "skin")
    return cv.bake()


# ---------------------------------------------------------------------------
# 5 Mimic
def mimic(f):
    cv = MCanvas(128)
    cx = 60.0
    o = (0.25, 0.6, 1.0, 0.6)[f]
    wag = (0, 2, 4, -1)[f]
    wood, gold = C["wood"], C["gold"]
    btop, bbot = 82.0, 119.0
    bcy = (btop + bbot) / 2
    gap = 2 + o * 18
    lhh = 12 * (1 - 0.15 * o)
    lcy = btop - gap - lhh + 2
    lrot = -0.07 * o
    # side panel (3/4 view, right side)
    side = cv.poly([(cx + 41, btop + 1), (cx + 49, btop - 3), (cx + 49, bbot - 5), (cx + 41, bbot - 0.5)], wood, "wood",
                   bevel=1.5, tex="wood", seed=31, shade_bias=-0.18)
    # cavity
    cav = cv.box(cx, (lcy + btop) / 2 + 3, 38, max(3.0, (btop - lcy) / 2 + 1), C["cavity"], "matte", rad=3,
                 bevel=2, shade_bias=-0.15)
    # glowing eyes deep inside
    ey = lcy + lhh + gap * 0.45
    for (ex, outer) in ((cx - 6, -1), (cx + 16, 1)):
        h = max(1.0, min(4.0, gap * 0.22))
        cv.ellipsoid(ex, ey, 5, h, C["glow_y"], "glow", clip=cav)
        cv.px(ex - 1, ey, SPARK)
    # coins at the back of the mouth
    for (dx, dy) in ((-24, -2), (-18, -4), (24, -3)):
        cv.ellipsoid(cx + dx, btop + dy, 3.2, 2.4, gold, "metal", clip=cav)
    # teeth
    th = min(1.0, gap / 8.0)
    for k in range(-4, 5):
        tx = cx + k * 8.5
        cv.poly([(tx - 3.5, btop + 1), (tx + 3.5, btop + 1), (tx, btop - 6 * th)], C["tooth"], "skin", bevel=1.2)
        tx2 = cx + k * 8.5 + 4
        lb = lcy + lhh - 1
        if abs(k) < 5 and tx2 < cx + 40:
            cv.poly([(tx2 - 3.5, lb), (tx2 + 3.5, lb), (tx2, lb + 7 * th)], C["tooth"], "skin", bevel=1.2)
    # lid
    lid_c = (cx, lcy)
    lid = cv.box(cx, lcy, 43, lhh, wood, "wood", rad=6, bevel=3, tex="wood", seed=32, dome=0.55, rot=lrot)
    cv.box(cx, lcy + lhh - 2.5, 43, 2.5, gold, "metal", rad=1, bevel=0, rot=lrot, clip=lid, keep_normal=True)
    for sx in (-26, 26):
        p = rotp((cx + sx, lcy), lid_c, lrot)
        cv.box(p[0], p[1], 3.5, lhh, gold, "metal", rad=1, bevel=0, rot=lrot, clip=lid, keep_normal=True)
        g = rotp((cx + sx, lcy - 2), lid_c, lrot)
        cv.ellipsoid(g[0], g[1], 2.6, 2.6, C["sapphire"], "gem")
    # lid ruby
    rc = rotp((cx, lcy - 1), lid_c, lrot)
    cv.poly([(rc[0] + 5 * math.cos(a), rc[1] + 5 * math.sin(a)) for a in [k * TAU / 8 + TAU / 16 for k in range(8)]],
            C["ruby"], "gem", facets=True)
    # base
    base = cv.box(cx, bcy, 41, (bbot - btop) / 2, wood, "wood", rad=4, bevel=3, tex="wood", seed=33, dome=0.25)
    cv.box(cx, btop + 2.5, 41, 2.5, gold, "metal", rad=1, bevel=0, clip=base, keep_normal=True)
    cv.box(cx, bbot - 2.5, 41, 2.5, gold, "metal", rad=1, bevel=0, clip=base, keep_normal=True)
    for sx in (-26, 26):
        cv.box(cx + sx, bcy, 3.5, (bbot - btop) / 2, gold, "metal", rad=1, bevel=0, clip=base, keep_normal=True)
    # corner caps
    for (px_, py_) in ((cx - 40, bbot - 3), (cx + 40, bbot - 3)):
        cv.box(px_, py_, 4, 4, gold, "metal", rad=2, bevel=2)
    # lock
    lk = cv.box(cx + 1, btop + 7, 6, 7, gold, "metal", rad=2, bevel=2)
    cv.px(cx + 1, btop + 6, INK)
    cv.px(cx + 1, btop + 7, INK)
    cv.px(cx + 1, btop + 8, INK)
    cv.px(cx, btop + 6, INK)
    cv.px(cx + 2, btop + 6, INK)
    # tongue lolling over the front, to the right
    if o > 0.3:
        L = o
        tg = cv.ribbon([(cx + 4, btop - 2), (cx + 18, btop - 1), (cx + 26 + wag, btop + 10 * L),
                        (cx + 22 + wag, btop + 18 * L + 2)], [5.5, 5.5, 5, 4], C["tongue"], "jelly", flat=0.4)
        cv.line(cx + 10, btop - 1, cx + 22 + wag, btop + 10 * L, C["tongue"][2], part=tg)
    # gold glints
    cv.sparkle(cx - 34, bbot - 3, True)
    cv.sparkle(cx + 27, btop + 2)
    cv.rim(base, 4, region=lambda x, y: y > bbot - 5)
    return cv.bake()


# ---------------------------------------------------------------------------
# BOSS: Giant Sprout Slime King (160x160)
def boss(f):
    cv = MCanvas(160)
    sq = (0.0, 1.0, 0.25, -1.0)[f]
    lean_amt = (0.0, -2.0, 1.0, 2.5)[f]
    W = 66.0 * (1 + 0.07 * sq)
    H = 92.0 * (1 - 0.08 * sq)
    base = 147.0
    cx = 79.0
    top = base - H

    def lean(t):
        return lean_amt * (1 - t) ** 2

    # sprout behind the crown (top-left)
    sprout(cv, cx - 18 + lean(0.1), top + 10, (0, 5, -2, -6)[f], scale=1.5)
    prof = drop_prof(W, tip=0.55, belly=0.80, flare=0.02, tuck=0.15)
    body = cv.lathe(cx, top, base, prof, C["slime"], "jelly", lean=lean)
    # drippy puddle base + lobes (same part)
    cv.ellipsoid(cx, 146, W + 3, 5, C["slime"], "jelly", part=body)
    for (dx, r) in ((-W + 2, 4.5), (-W * 0.55, 3.5), (W * 0.15, 4.0), (W * 0.62, 3.8), (W - 1, 4.2)):
        cv.ellipsoid(cx + dx, 146.5, r + 1.5, r, C["slime"], "jelly", part=body)
    # drips running down the body (slightly lighter streaks)
    for (dx, y0, L) in ((-W * 0.72, 0.62, 12), (W * 0.45, 0.70, 9), (-W * 0.2, 0.78, 7)):
        X = cx + dx
        Y = top + H * y0
        cv.capsule(X, Y, X, Y + L, 2.0, 2.6, C["slime_in"], "jelly", clip=body, keep_normal=True)
    # swallowed coins (submerged look via tint)
    for (dx, dy, a) in ((-30, -22, 0.0), (-40, -10, 0.4), (30, -16, -0.3)):
        X, Y = cx + dx, base + dy
        cv.ellipsoid(X, Y, 4.5, 3.5, C["gold"], "metal", clip=body, rot=a)
        cv.tint(X, Y, 5.5, 4.5, C["slime"][3], 0.42, part=body)
    # inner bubbles
    for (bx, by, r) in ((-22, -30, 4.2), (-48, -26, 2.6), (-14, -12, 2.2), (40, -30, 3.0), (52, -14, 1.8),
                        (20, -10, 2.4), (-36, -52, 1.6), (34, -54, 1.6), (6, -24, 1.4), (-55, -42, 1.4),
                        (46, -44, 2.0)):
        X, Y = cx + bx * W / 66.0, base + by * H / 92.0
        cv.ellipsoid(X, Y, r, r, C["slime_in"], "jelly", clip=body)
        cv.tone_px(X - r * 0.4, Y - r * 0.4, 5, body)
    cv.shift(body, lambda x, y: -0.10 if (y > base - 12 and abs(x - cx) < W * 0.6) else 0.0)
    # gloss
    gx, gy = cx + lean(0.3) - W * 0.06, top + H * 0.55
    cv.gloss(gx, gy, W * 0.82, H * 0.46, math.radians(192), math.radians(248), 4.2, body)
    cv.gloss(gx, gy, W * 0.82, H * 0.46, math.radians(254), math.radians(264), 2.5, body)
    cv.rim(body, 4, region=lambda x, y: x > cx + 10 and y > top + H * 0.4)
    # face
    fx = cx + lean(0.55) + 2
    ey = int(top + H * 0.56)
    cv.anime_eye(fx - 10, ey, 6, 8, C["eye_rasp"], outer=-1, lash=2)
    cv.anime_eye(fx + 18, ey, 6, 8, C["eye_rasp"], outer=1, lash=2)
    cv.brow(fx - 10, ey, 6, 8, -1, slant=4, thick=3, gap=3)
    cv.brow(fx + 18, ey, 6, 8, 1, slant=4, thick=3, gap=3)
    cv.blush_flat(int(fx - 21), ey + 11, 5, C["blush"])
    cv.blush_flat(int(fx + 29), ey + 11, 5, C["blush"])
    cv.mouth(int(fx + 4), ey + 10, 5, 4, C["mouth"][2], C["tooth"][4], fangs=(-3, 3), tongue=C["tongue"][3])
    # crown
    crx, cry = cx + lean(0.0) + 2, top + 8
    tilt = (0.0, -0.05, 0.02, 0.06)[f]

    def T(p):
        return rotp((crx + p[0], cry + p[1]), (crx, cry), tilt)

    vel = cv.ellipsoid(*T((0, -6)), 22, 11, C["velvet"], "cloth", tex="cloth")
    spires = ((-24, 14), (-12, 18), (0, 24), (12, 18), (24, 14))
    for (sx, hgt) in spires:
        pts = [T((sx - 5, 0)), T((sx + 5, 0)), T((sx + 1, -hgt + 3)), T((sx, -hgt)), T((sx - 1, -hgt + 3))]
        cv.poly(pts, C["gold"], "metal", bevel=2.2)
    for (sx, hgt) in spires:
        cv.ellipsoid(*T((sx, -hgt - 1)), 2.8, 2.8, C["gold"], "metal")
    band = cv.part()
    for k in range(-29, 30):
        p = T((k, 3 + (k / 29.0) ** 2 * 3))
        cv.ellipsoid(p[0], p[1], 1.6, 6, C["gold"], "metal", part=band)
    for (sx, gem, r) in ((-18, "sapphire", 3.0), (18, "sapphire", 3.0), (-28, "ruby", 2.0), (28, "ruby", 2.0)):
        p = T((sx, 3 + (sx / 29.0) ** 2 * 3))
        cv.ellipsoid(p[0], p[1], r, r, C[gem], "gem")
    rc = T((0, 2))
    cv.poly([(rc[0] + 6 * math.cos(a), rc[1] + 6.5 * math.sin(a)) for a in [k * TAU / 8 + TAU / 16 for k in range(8)]],
            C["ruby"], "gem", facets=True)
    cv.sparkle(int(rc[0]) - 2, int(rc[1]) - 3)
    sp = T((-12, -19))
    cv.sparkle(int(sp[0]), int(sp[1]), True)
    # loose droplets on the ground
    cv.ellipsoid(cx - W - 2, 148, 2.5, 2.0, C["slime"], "jelly")
    cv.ellipsoid(cx + W + 4, 148.5, 2.0, 1.6, C["slime"], "jelly")
    return cv.bake()


# ---------------------------------------------------------------------------
MONSTERS = [slime, mushroom, bat, golem, acorn, mimic]
NAMES = ["sprout_slime", "grumpy_mushroom", "twilight_bat", "moss_golem", "acorn_knight", "mimic"]


def check(im, name, base, hover=False):
    W, H = im.size
    bb = im.getbbox()
    msg = []
    if bb is None:
        return name + ": EMPTY"
    if bb[0] < 2 or bb[1] < 2 or bb[2] > W - 2 or bb[3] > H - 2:
        msg.append("MARGIN %s" % (bb,))
    if not hover and bb[3] - 1 != base + 1:
        msg.append("baseline outline row %d (want %d)" % (bb[3] - 1, base + 1))
    return "%s bbox=%s %s" % (name, bb, " ".join(msg) or "ok")


def main():
    os.makedirs(OUT, exist_ok=True)
    only = os.environ.get("ONLY")
    sheet = Image.new("RGBA", (768, 512), (0, 0, 0, 0))
    for mi, fn in enumerate(MONSTERS):
        if only and str(mi) not in only.split(","):
            continue
        for fr in range(4):
            im = fn(fr)
            print(check(im, "%s f%d" % (NAMES[mi], fr), 118, hover=(mi == 2)))
            sheet.paste(im, (mi * 128, fr * 128))
    sheet.save(os.path.join(OUT, "enemies_anim.png"))
    sheet.crop((0, 0, 768, 128)).save(os.path.join(OUT, "enemies_atlas.png"))
    rv = Image.new("RGBA", sheet.size, BG)
    rv.alpha_composite(sheet)
    rv.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(os.path.join(OUT, "review_2x.png"))
    if not only or "b" in only.split(","):
        bs = Image.new("RGBA", (640, 160), (0, 0, 0, 0))
        for fr in range(4):
            im = boss(fr)
            print(check(im, "boss f%d" % fr, 150))
            bs.paste(im, (fr * 160, 0))
        bs.save(os.path.join(OUT, "boss_slime_king.png"))
        rb = Image.new("RGBA", bs.size, BG)
        rb.alpha_composite(bs)
        rb.resize((bs.width * 3, bs.height * 3), Image.NEAREST).save(os.path.join(OUT, "review_boss_3x.png"))


if __name__ == "__main__":
    main()
