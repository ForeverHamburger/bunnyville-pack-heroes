#!/usr/bin/env python3
"""
Bunnyville v4 VFX, Projectiles & Weapons Generator (100% Pure Code, ZERO AI images).

Produces drop-in replacements matching exact manifest dimensions & origins:
  1. build/v4/vfx/vfx_baked/*.png + manifest.json (17 chunky Soul Knight Prequel sheets)
     - Hard-edged 4-tone elemental pixel bands (white-hot core -> bright -> mid -> dark plum/element rim)
     - Strict 3-tier pixel alpha {0, 110, 255}, <= 48 colors/sheet, scale_mul = 1.0
     - Fast anticipation -> explosive peak -> pixel-dissolve dissipation
  2. build/v4/vfx/vfx_atlas.png (480x768 = 5x8 of 96x96 frames for projectiles & legacy spawns)
  3. build/v4/vfx/weapons_atlas.png (384x64 = 6 engine-rendered 64x64 hero weapons/projectiles)
"""
import json
import math
import os
import random
import sys
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from engine import Canvas  # noqa: E402
from palette import R, ramp, INK, WHITE, SPARK, mix  # noqa: E402

ROOT = "/home/antigravity/PixelPackGodot"
OUT_ROOT = os.path.join(ROOT, "build/v4/vfx")
OUT_BAKED = os.path.join(OUT_ROOT, "vfx_baked")
os.makedirs(OUT_BAKED, exist_ok=True)

# Unified v4 VFX ramps (all derived via palette.ramp so they match heroes & biomes)
V = {
    "ice": ramp("#58d8ff", contrast=1.05),
    "arcane": ramp("#9b62ff", contrast=1.08),
    "fire": ramp("#ff7a2e", contrast=1.12),
    "crimson": ramp("#f03854", contrast=1.10),
    "gold": ramp("#ffd23f", contrast=1.05),
    "holy": ramp("#fff099", contrast=0.88),
    "heal": ramp("#4ee88a", contrast=1.02),
    "poison": ramp("#ff6fb0", contrast=1.05),
    "smoke": ramp("#6b5c78", contrast=0.95),
    "earth": ramp("#c79a66", contrast=1.00),
    "steel": ramp("#b3d8ff", contrast=1.10),
}


class FxFrame:
    """Fast pixel-crisp VFX buffer with priority-tiered alpha strictly in {0, 110, 255}."""
    __slots__ = ("W", "H", "buf")

    def __init__(self, w: int, h: int):
        self.W = w
        self.H = h
        self.buf = [None] * (w * h)  # (r, g, b, a) where a in {110, 255}

    def put(self, x: int, y: int, col, a: int = 255):
        if 0 <= x < self.W and 0 <= y < self.H:
            i = y * self.W + x
            cur = self.buf[i]
            # Opaque always overrides translucent glow; brighter overrides darker on same tier
            if cur is None or a > cur[3] or (a == cur[3] and (col[0] + col[1] + col[2]) >= (cur[0] + cur[1] + cur[2])):
                self.buf[i] = (col[0], col[1], col[2], a)

    def disc(self, cx: float, cy: float, r: float, col, a: int = 255, yscale: float = 1.0):
        if r <= 0.2:
            return
        rx = r
        ry = max(0.5, r * yscale)
        x0, x1 = max(0, int(cx - rx - 1)), min(self.W - 1, int(cx + rx + 1))
        y0, y1 = max(0, int(cy - ry - 1)), min(self.H - 1, int(cy + ry + 1))
        for y in range(y0, y1 + 1):
            dy = (y + 0.5 - cy) / ry
            for x in range(x0, x1 + 1):
                dx = (x + 0.5 - cx) / rx
                if dx * dx + dy * dy <= 1.0:
                    self.put(x, y, col, a)

    def ring(self, cx: float, cy: float, r: float, thick: float, col, a: int = 255, yscale: float = 1.0,
             a0: float = -math.pi, a1: float = math.pi, taper: bool = False):
        if r <= 0.5 or thick <= 0.2:
            return
        ro = r + thick * 0.5
        ri = max(0.0, r - thick * 0.5)
        x0, x1 = max(0, int(cx - ro - 1)), min(self.W - 1, int(cx + ro + 1))
        y0, y1 = max(0, int(cy - ro * yscale - 1)), min(self.H - 1, int(cy + ro * yscale + 1))
        span = a1 - a0
        full = abs(span) >= math.tau - 0.02
        for y in range(y0, y1 + 1):
            dy = (y + 0.5 - cy) / max(0.1, yscale)
            for x in range(x0, x1 + 1):
                dx = x + 0.5 - cx
                d = math.hypot(dx, dy)
                if d < ri or d > ro:
                    continue
                if not full:
                    ang = math.atan2(dy, dx)
                    # normalize relative to a0
                    rel = (ang - a0) % math.tau
                    if span > 0:
                        if rel > span:
                            continue
                        u = rel / max(0.01, span)
                    else:
                        rel_neg = (a0 - ang) % math.tau
                        if rel_neg > -span:
                            continue
                        u = rel_neg / max(0.01, -span)
                    if taper:
                        hw = (thick * 0.5) * math.sin(u * math.pi)
                        if abs(d - r) > max(0.5, hw):
                            continue
                self.put(x, y, col, a)

    def line(self, x0: float, y0: float, x1: float, y1: float, thick: float, col, a: int = 255):
        steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * 1.6))
        for i in range(steps + 1):
            t = i / steps
            self.disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, thick * 0.5, col, a)

    def star4(self, cx: float, cy: float, arm: float, col, a: int = 255):
        ix, iy = int(round(cx)), int(round(cy))
        n = max(1, int(round(arm)))
        for k in range(-n, n + 1):
            self.put(ix + k, iy, col, a)
            self.put(ix, iy + k, col, a)
        if n >= 3:
            for dx in (-1, 1):
                for dy in (-1, 1):
                    self.put(ix + dx, iy + dy, col, a)

    def add_glow_halo(self, col):
        """Add crisp 1px alpha=110 outer glow halo around all opaque pixels."""
        W, H = self.W, self.H
        halo = []
        for y in range(H):
            for x in range(W):
                i = y * W + x
                if self.buf[i] is not None:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H:
                        nb = self.buf[ny * W + nx]
                        if nb is not None and nb[3] == 255:
                            halo.append(i)
                            break
        for i in halo:
            self.buf[i] = (col[0], col[1], col[2], 110)

    def add_dark_outline(self, col=INK):
        """Crisp 1px dark rim around solid VFX silhouette (Soul Knight Prequel punch!)."""
        W, H = self.W, self.H
        out = []
        for y in range(H):
            for x in range(W):
                i = y * W + x
                if self.buf[i] is not None and self.buf[i][3] == 255:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H:
                        nb = self.buf[ny * W + nx]
                        if nb is not None and nb[3] == 255:
                            out.append(i)
                            break
        for i in out:
            self.buf[i] = (col[0], col[1], col[2], 255)

    def to_image(self) -> Image.Image:
        im = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        px = im.load()
        W = self.W
        for i, c in enumerate(self.buf):
            if c is not None:
                px[i % W, i // W] = c
        return im


# ---------------------------------------------------------------------------
# 17 Baked VFX Sheet Generators (exact manifest specs!)
# ---------------------------------------------------------------------------
def gen_sword_slash(f: FxFrame, t: float, ox: float, oy: float):
    # Big chunky steel-cyan crescent sweep!
    ramp_c = V["ice"]
    cx, cy = ox + 12, oy - 36
    if t < 0.78:
        p = t / 0.78
        a0 = -2.35 + p * 1.15
        a1 = -0.25 + p * 1.85
        r = 38.0 + p * 8.0
        th = 16.0 * math.sin(min(1.0, p * 1.25) * math.pi)
        if th > 1.2:
            f.ring(cx, cy, r + 2, th + 4, ramp_c[2], 110, 0.78, a0, a1, taper=True)
            f.ring(cx, cy, r, th, ramp_c[3], 255, 0.78, a0, a1, taper=True)
            f.ring(cx, cy, r + 1.5, th * 0.58, ramp_c[4], 255, 0.78, a0 + 0.2, a1, taper=True)
            f.ring(cx, cy, r + 2.5, th * 0.28, SPARK, 255, 0.78, a0 + 0.45, a1, taper=True)
        # Flying golden impact sparks off the blade tip
        rng = random.Random(101)
        for k in range(7):
            ang = a1 - rng.uniform(0.1, 1.3)
            dist = r + rng.uniform(4, 24) * p
            sx = cx + math.cos(ang) * dist
            sy = cy + math.sin(ang) * dist * 0.78
            if p > 0.15:
                f.disc(sx, sy, 2.2 * (1.0 - p * 0.6), V["gold"][4] if k % 2 == 0 else SPARK, 255)
    else:
        # Crisp dissipating ember flecks
        p = (t - 0.78) / 0.22
        rng = random.Random(101)
        for k in range(6):
            ang = -0.6 + k * 0.38
            dist = 46 + p * 16
            f.star4(cx + math.cos(ang) * dist, cy + math.sin(ang) * dist * 0.78, 2.0 * (1.0 - p), ramp_c[4], 255)


def gen_spin_slash(f: FxFrame, t: float, ox: float, oy: float):
    ramp_c = V["ice"]
    cx, cy = ox, oy - 12
    p = t
    r = 16 + p * 28
    th = 11.0 * math.sin(p * math.pi)
    rot = p * math.tau * 1.4
    if th > 1.0:
        for off in (0.0, math.pi):
            f.ring(cx, cy, r, th + 3, ramp_c[2], 110, 0.46, rot + off, rot + off + 2.5, taper=True)
            f.ring(cx, cy, r, th, ramp_c[3], 255, 0.46, rot + off, rot + off + 2.4, taper=True)
            f.ring(cx, cy, r + 1, th * 0.45, SPARK, 255, 0.46, rot + off + 0.4, rot + off + 2.2, taper=True)
    for k in range(6):
        ang = rot + k * 1.05
        f.disc(cx + math.cos(ang) * (r + 4), cy + math.sin(ang) * (r + 4) * 0.46, max(0.8, 2.0 * (1 - p)), SPARK, 255)


def gen_claw_swipe(f: FxFrame, t: float, ox: float, oy: float):
    rc = V["arcane"]
    cx, cy = ox + 24, oy - 36
    p = t
    for idx, dy in enumerate((-14, 0, 14)):
        ang0 = -1.6 + p * 0.7 + idx * 0.08
        ang1 = 0.2 + p * 1.3 + idx * 0.08
        th = 6.5 * math.sin(min(1.0, p * 1.15) * math.pi)
        if th > 0.8:
            f.ring(cx - 10, cy + dy, 34 + idx * 3, th + 2, rc[1], 110, 0.65, ang0, ang1, taper=True)
            f.ring(cx - 10, cy + dy, 34 + idx * 3, th, rc[3], 255, 0.65, ang0, ang1, taper=True)
            f.ring(cx - 10, cy + dy, 35 + idx * 3, th * 0.45, SPARK, 255, 0.65, ang0 + 0.3, ang1, taper=True)


def gen_hit_spark(f: FxFrame, t: float, ox: float, oy: float):
    rc = V["gold"]
    cx, cy = ox + 16, oy - 18
    if t < 0.22:
        r = 8 + t * 40
        f.disc(cx, cy, r + 3, rc[3], 110)
        f.disc(cx, cy, r, SPARK, 255)
    else:
        p = (t - 0.22) / 0.78
        if p < 0.45:
            f.ring(cx, cy, 10 + p * 34, max(1.2, 5.0 * (1 - p * 2)), rc[4], 255)
        rng = random.Random(202)
        for k in range(10):
            ang = k * (math.tau / 10.0) + rng.uniform(-0.18, 0.18)
            spd = rng.uniform(18, 42)
            d0 = 6 + p * spd
            d1 = d0 + max(2.0, (1.0 - p) * 14.0)
            col = SPARK if p < 0.35 else (rc[4] if k % 2 == 0 else V["fire"][3])
            f.line(cx + math.cos(ang) * d0, cy + math.sin(ang) * d0,
                   cx + math.cos(ang) * d1, cy + math.sin(ang) * d1, max(1.0, 3.2 * (1 - p)), col, 255)
    f.add_glow_halo(rc[2])


def gen_crit_hit(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox + 10, oy - 16
    if t < 0.25:
        r = 11 + t * 34
        f.disc(cx, cy, r + 4, V["crimson"][3], 110)
        f.disc(cx, cy, r, V["gold"][4], 255)
        f.disc(cx, cy, r * 0.65, SPARK, 255)
        f.star4(cx, cy, r * 1.9, SPARK, 255)
    else:
        p = (t - 0.25) / 0.75
        f.ring(cx, cy, 12 + p * 34, max(1.5, 6.0 * (1 - p)), V["crimson"][3], 255, 0.72)
        f.ring(cx, cy, 10 + p * 28, max(1.0, 3.5 * (1 - p)), V["gold"][4], 255, 0.72)
        for k in range(8):
            ang = k * (math.tau / 8.0) + 0.25
            d = 10 + p * 32
            f.star4(cx + math.cos(ang) * d, cy + math.sin(ang) * d * 0.72, 4.5 * (1 - p),
                    SPARK if k % 2 == 0 else V["gold"][4], 255)
    f.add_glow_halo(V["crimson"][2])


def gen_ground_slam(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 10
    p = t
    r = 12 + p * 54
    th = max(1.5, 9.0 * (1.0 - p * 0.85))
    f.ring(cx, cy, r, th + 4, V["earth"][1], 110, 0.45)
    f.ring(cx, cy, r, th, V["earth"][3], 255, 0.45)
    f.ring(cx, cy, r - 2, th * 0.45, V["gold"][4], 255, 0.45)
    # Chunky dust puffs & rock chips popping upward
    rng = random.Random(303)
    for k in range(10):
        ang = k * (math.tau / 10.0) + rng.uniform(-0.2, 0.2)
        dist = 10 + p * rng.uniform(34, 56)
        arc_y = -math.sin(p * math.pi) * rng.uniform(18, 42)
        px = cx + math.cos(ang) * dist
        py = cy + math.sin(ang) * dist * 0.45 + arc_y
        rad = max(1.0, (1.0 - p * 0.75) * rng.uniform(4.5, 8.5))
        col = V["smoke"][4] if k % 2 == 0 else V["earth"][4]
        f.disc(px, py, rad, col, 255)
        f.disc(px - 1, py - 1, rad * 0.55, WHITE if k % 2 == 0 else V["earth"][5], 255)
    f.add_dark_outline(V["earth"][0])


def gen_small_explosion(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 28
    rng = random.Random(404)
    if t < 0.35:
        p = t / 0.35
        r = 10 + p * 28
        f.disc(cx, cy, r + 6, V["fire"][2], 110)
        f.disc(cx, cy, r, V["crimson"][3], 255)
        f.disc(cx, cy - 2, r * 0.78, V["fire"][4], 255)
        f.disc(cx, cy - 3, r * 0.52, V["gold"][4], 255)
        f.disc(cx, cy - 4, r * 0.28, SPARK, 255)
        f.ring(cx, cy + 8, 12 + p * 44, 3.0, V["gold"][4], 255, 0.45)
    else:
        p = (t - 0.35) / 0.65
        for k in range(11):
            ang = rng.uniform(0, math.tau)
            dist = rng.uniform(4, 36) * (0.4 + p * 0.8)
            px = cx + math.cos(ang) * dist
            py = cy + math.sin(ang) * dist * 0.65 - p * rng.uniform(16, 46)
            rad = max(1.0, rng.uniform(7, 15) * (1.0 - p * 0.75))
            if p < 0.32:
                f.disc(px, py, rad, V["fire"][3], 255)
                f.disc(px - 1, py - 2, rad * 0.6, V["gold"][4], 255)
            else:
                f.disc(px, py, rad, V["smoke"][2], 255)
                f.disc(px - 1, py - 2, rad * 0.6, V["smoke"][3], 255)
                if k < 4 and p < 0.65:
                    f.disc(px + 4, py + 2, 2.0, V["gold"][4], 255)
    f.add_dark_outline(V["smoke"][0])


def gen_firework_burst(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy + 6
    ramps = [V["gold"], V["crimson"], V["ice"], V["heal"], V["poison"]]
    rng = random.Random(505)
    for k in range(16):
        ang = k * (math.tau / 16.0) + rng.uniform(-0.12, 0.12)
        rc = ramps[k % len(ramps)]
        spd = rng.uniform(24, 48)
        d = t * spd
        px = cx + math.cos(ang) * d
        py = cy + math.sin(ang) * d + t * t * 14.0
        rad = max(1.0, 4.2 * (1.0 - t * 0.75))
        if t < 0.75:
            # Trail dot
            tx = cx + math.cos(ang) * max(0.0, d - 7)
            ty = cy + math.sin(ang) * max(0.0, d - 7) + t * t * 10.0
            f.disc(tx, ty, rad * 0.6, rc[2], 110)
        f.disc(px, py, rad, rc[4], 255)
        f.star4(px, py, rad * 1.4, SPARK if t < 0.5 else rc[5], 255)


def gen_frost_nova(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 10
    rc = V["ice"]
    p = t
    r = 10 + p * 52
    th = max(1.5, 7.5 * (1.0 - p * 0.75))
    f.ring(cx, cy, r, th + 4, rc[2], 110, 0.42)
    f.ring(cx, cy, r, th, rc[3], 255, 0.42)
    f.ring(cx, cy, r, th * 0.4, SPARK, 255, 0.42)
    # Jagged pixel ice crystal spikes jutting up around ring!
    if 0.12 < p < 0.85:
        sp = math.sin(((p - 0.12) / 0.73) * math.pi)
        for k in range(10):
            ang = k * (math.tau / 10.0) + 0.15
            bx = cx + math.cos(ang) * (r * 0.88)
            by = cy + math.sin(ang) * (r * 0.88) * 0.42
            h = (12 + (k % 3) * 6) * sp
            f.line(bx, by, bx + math.cos(ang) * 4, by - h, 4.0 * sp, rc[2], 255)
            f.line(bx, by, bx + math.cos(ang) * 4, by - h, 2.0 * sp, SPARK, 255)
    f.add_glow_halo(rc[3])


def gen_mana_burst(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 18
    rc = V["arcane"]
    p = t
    if p < 0.35:
        r = 6 + (p / 0.35) * 26
        f.disc(cx, cy, r + 5, rc[2], 110)
        f.disc(cx, cy, r, rc[3], 255)
        f.disc(cx, cy, r * 0.55, SPARK, 255)
    else:
        q = (p - 0.35) / 0.65
        f.ring(cx, cy, 16 + q * 32, max(1.5, 7.0 * (1 - q)), rc[4], 255, 0.72)
        for k in range(8):
            ang = k * (math.tau / 8.0) + q * 0.9
            d = 12 + q * 34
            f.star4(cx + math.cos(ang) * d, cy + math.sin(ang) * d * 0.72, 4.5 * (1 - q),
                    SPARK if k % 2 == 0 else rc[4], 255)
    f.add_glow_halo(rc[2])


def gen_star_fall(f: FxFrame, t: float, ox: float, oy: float):
    rc = V["gold"]
    if t < 0.48:
        p = t / 0.48
        sx = ox + 36 - p * 36
        sy = oy - 68 + p * 54
        f.line(sx + 18, sy - 26, sx, sy, 6.0, V["arcane"][3], 110)
        f.line(sx + 12, sy - 18, sx, sy, 4.0, rc[4], 255)
        f.star4(sx, sy, 8.0, SPARK, 255)
    else:
        p = (t - 0.48) / 0.52
        cx, cy = ox, oy - 14
        f.ring(cx, cy, 8 + p * 42, max(1.5, 7.0 * (1 - p)), rc[4], 255, 0.45)
        f.star4(cx, cy - 6, 12.0 * (1 - p), SPARK, 255)
        for k in range(6):
            ang = k * (math.tau / 6.0) + p * 0.8
            d = 10 + p * 34
            f.star4(cx + math.cos(ang) * d, cy + math.sin(ang) * d * 0.5, 3.5 * (1 - p), V["arcane"][4], 255)
    f.add_glow_halo(rc[2])


def gen_feather_burst(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy + 6
    rng = random.Random(606)
    for k in range(10):
        ang = k * (math.tau / 10.0) + rng.uniform(-0.2, 0.2)
        d = 6 + t * rng.uniform(22, 34)
        px = cx + math.cos(ang) * d + math.sin(t * 7 + k) * 3
        py = cy + math.sin(ang) * d + t * t * 8
        rad = max(1.0, 3.2 * (1 - t * 0.65))
        f.disc(px, py, rad + 1, V["holy"][3], 110)
        f.disc(px, py, rad, SPARK if k % 2 == 0 else V["holy"][4], 255)
    if t < 0.4:
        f.star4(cx, cy, 10 * (1 - t / 0.4), SPARK, 255)


def gen_heal_aoe(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 8
    rc = V["heal"]
    r = 16 + t * 38
    th = max(1.2, 6.0 * math.sin(t * math.pi))
    f.ring(cx, cy, r, th + 3, rc[2], 110, 0.42)
    f.ring(cx, cy, r, th, rc[4], 255, 0.42)
    f.ring(cx, cy, r, th * 0.4, SPARK, 255, 0.42)
    # Rising pixel '+' heal crosses
    rng = random.Random(707)
    for k in range(7):
        ang = k * (math.tau / 7.0)
        px = cx + math.cos(ang) * rng.uniform(12, 42)
        py = cy + math.sin(ang) * 14 - t * rng.uniform(18, 38)
        f.star4(px, py, max(1.5, 3.5 * (1 - t * 0.6)), SPARK if k % 2 == 0 else rc[5], 255)


def gen_holy_pillar(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 8
    rc = V["gold"]
    w = 24 * math.sin(t * math.pi)
    if w > 1.2:
        for y in range(4, int(cy) + 2):
            for dx in range(-int(w) - 3, int(w) + 4):
                ad = abs(dx)
                if ad < w * 0.35:
                    f.put(int(cx + dx), y, SPARK, 255)
                elif ad < w * 0.72:
                    f.put(int(cx + dx), y, rc[4], 255)
                elif ad < w:
                    f.put(int(cx + dx), y, rc[3], 255)
                else:
                    f.put(int(cx + dx), y, rc[2], 110)
    f.ring(cx, cy, 12 + t * 28, max(1.5, 6.0 * (1 - t)), rc[4], 255, 0.42)


def gen_sunburst(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy
    rc = V["gold"]
    p = t
    r = 12 + math.sin(p * math.pi) * 24
    # 12 crisp rotating sun rays
    for k in range(12):
        ang = k * (math.tau / 12.0) + p * 0.55
        ray_l = r * (1.9 if k % 2 == 0 else 1.35)
        f.line(cx, cy, cx + math.cos(ang) * ray_l, cy + math.sin(ang) * ray_l, max(1.5, 4.5 * (1 - p * 0.5)), rc[3], 255)
        f.line(cx, cy, cx + math.cos(ang) * (ray_l * 0.7), cy + math.sin(ang) * (ray_l * 0.7), max(1.0, 2.5 * (1 - p * 0.5)), SPARK, 255)
    f.disc(cx, cy, r * 0.65, rc[4], 255)
    f.disc(cx, cy, r * 0.38, SPARK, 255)
    f.add_glow_halo(rc[2])


def gen_collect_burst(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 34
    rc = V["gold"]
    f.ring(cx, cy, 6 + t * 34, max(1.2, 5.0 * (1 - t)), rc[4], 255, 0.78)
    for k in range(8):
        ang = k * (math.tau / 8.0) + t * 0.7
        d = 8 + t * 36
        f.star4(cx + math.cos(ang) * d, cy + math.sin(ang) * d * 0.78, 4.0 * (1 - t * 0.7),
                SPARK if k % 2 == 0 else rc[4], 255)
    f.add_glow_halo(rc[2])


def gen_power_star(f: FxFrame, t: float, ox: float, oy: float):
    cx, cy = ox, oy - 30
    rc = V["gold"]
    s = math.sin(t * math.pi)
    f.star4(cx, cy, 4 + s * 24, rc[3], 110)
    f.star4(cx, cy, 3 + s * 18, rc[4], 255)
    f.star4(cx, cy, 2 + s * 11, SPARK, 255)
    f.ring(cx, cy, 6 + t * 28, max(1.0, 4.0 * (1 - t)), rc[4], 255)


GENERATORS = {
    "arcane/mana-burst": gen_mana_burst,
    "arcane/star-fall": gen_star_fall,
    "explosions/firework-burst": gen_firework_burst,
    "explosions/small-explosion": gen_small_explosion,
    "holy/feather-burst": gen_feather_burst,
    "holy/heal-aoe": gen_heal_aoe,
    "holy/holy-pillar": gen_holy_pillar,
    "holy/sunburst": gen_sunburst,
    "ice/frost-nova": gen_frost_nova,
    "melee/claw-swipe": gen_claw_swipe,
    "melee/spin-slash": gen_spin_slash,
    "melee/sword-slash": gen_sword_slash,
    "pickups/collect-burst": gen_collect_burst,
    "pickups/power-star": gen_power_star,
    "impacts/crit-hit": gen_crit_hit,
    "impacts/ground-slam": gen_ground_slam,
    "impacts/hit-spark": gen_hit_spark,
}


def build_vfx_baked():
    manifest_src = os.path.join(ROOT, "assets/vfx_baked/manifest.json")
    manifest = json.load(open(manifest_src, "r", encoding="utf-8"))
    out_manifest = {}
    sample_frames = []

    for key, info in manifest.items():
        n = int(info["n"])
        cols = int(info["cols"])
        rows = int(info["rows"])
        w = int(info["w"])
        h = int(info["h"])
        ox = float(info["ox"])
        oy = float(info["oy"])
        gen = GENERATORS[key]
        sheet = Image.new("RGBA", (cols * w, rows * h), (0, 0, 0, 0))
        peak_img = None
        for idx in range(n):
            t = idx / max(1.0, float(n - 1))
            fr = FxFrame(w, h)
            gen(fr, t, ox, oy)
            im = fr.to_image()
            c, r = idx % cols, idx // cols
            sheet.paste(im, (c * w, r * h))
            if idx == int(n * 0.35):
                peak_img = im
        fn = key.replace("/", "__") + ".png"
        sheet.save(os.path.join(OUT_BAKED, fn), optimize=True)
        out_manifest[key] = dict(info)
        out_manifest[key]["scale_mul"] = 1.0
        sample_frames.append((key, peak_img))

    with open(os.path.join(OUT_BAKED, "manifest.json"), "w", encoding="utf-8") as fp:
        json.dump(out_manifest, fp, indent=2)
    return sample_frames


# ---------------------------------------------------------------------------
# vfx_atlas.png (480x768 = 5 cols x 8 rows of 96x96)
# ---------------------------------------------------------------------------
def build_vfx_atlas():
    sheet = Image.new("RGBA", (480, 768), (0, 0, 0, 0))
    for row in range(8):
        for col in range(5):
            t = col / 4.0
            f = FxFrame(96, 96)
            cx, cy = 48.0, 48.0
            if row == 0:  # Crescent sword wave projectile
                th = max(2.0, 11.0 * (1.0 - t * 0.72))
                f.ring(cx - 10, cy, 30, th + 3, V["ice"][2], 110, 1.0, -1.25, 1.25, taper=True)
                f.ring(cx - 10, cy, 30, th, V["ice"][3], 255, 1.0, -1.25, 1.25, taper=True)
                f.ring(cx - 8, cy, 30, th * 0.45, SPARK, 255, 1.0, -0.95, 0.95, taper=True)
            elif row == 1:  # Ice frost ring
                r = 14 + t * 28
                th = max(1.5, 6.0 * (1 - t * 0.65))
                f.ring(cx, cy, r, th, V["ice"][4], 255)
                for k in range(6):
                    a = k * (math.tau / 6.0)
                    f.line(cx, cy, cx + math.cos(a) * r, cy + math.sin(a) * r, 2.0, V["ice"][3], 255)
                f.add_glow_halo(V["ice"][2])
            elif row == 2:  # Wind/emerald cyclone
                r = 12 + t * 26
                for k in range(4):
                    a0 = k * (math.tau / 4.0) + t * 1.4
                    f.ring(cx, cy, r, max(1.5, 5.0 * (1 - t * 0.6)), V["heal"][4], 255, 1.0, a0, a0 + 1.1, taper=True)
                f.add_glow_halo(V["heal"][2])
            elif row == 3:  # Purple cross slash
                r = 16 + t * 26
                th = max(1.5, 6.0 * (1 - t * 0.7))
                for ang in (0.78, 2.35):
                    f.line(cx - math.cos(ang) * r, cy - math.sin(ang) * r,
                           cx + math.cos(ang) * r, cy + math.sin(ang) * r, th, V["arcane"][4], 255)
                    f.line(cx - math.cos(ang) * r * 0.7, cy - math.sin(ang) * r * 0.7,
                           cx + math.cos(ang) * r * 0.7, cy + math.sin(ang) * r * 0.7, th * 0.4, SPARK, 255)
                f.add_glow_halo(V["arcane"][2])
            elif row == 4:  # Fireball explosion
                gen_small_explosion(f, t, cx, cy + 24)
            elif row == 5:  # Gold holy starburst
                gen_sunburst(f, t, cx, cy)
            elif row == 6:  # Impact sparks
                gen_hit_spark(f, t, cx - 14, cy + 16)
            elif row == 7:  # Footstep dust puff
                rad = 18 * (1.0 - t * 0.55)
                f.disc(cx, cy, rad, V["earth"][4], 255)
                f.disc(cx - 2, cy - 2, rad * 0.65, WHITE, 255)
                f.add_dark_outline(V["earth"][1])
            sheet.paste(f.to_image(), (col * 96, row * 96))
    sheet.save(os.path.join(OUT_ROOT, "vfx_atlas.png"), optimize=True)
    return sheet


# ---------------------------------------------------------------------------
# weapons_atlas.png (384x64 = 6 engine-rendered 64x64 hero weapons/projectiles)
# ---------------------------------------------------------------------------
def build_weapons_atlas():
    sheet = Image.new("RGBA", (384, 64), (0, 0, 0, 0))
    # 0: Sky Broadsword (horizontal pointing right)
    cv = Canvas(64)
    cv.blade(22, 32, 58, 32, 5.5, V["steel"], "metal")
    cv.capsule(20, 21, 20, 43, 2.6, 2.6, R["gold"], "metal")
    cv.capsule(10, 32, 19, 32, 2.4, 2.4, R["leather_dark"], "cloth")
    cv.ellipsoid(8, 32, 3.5, 3.5, R["gold"], "metal")
    cv.ellipsoid(20, 32, 2.6, 2.6, R["sapphire"], "gem")
    sheet.paste(cv.bake(), (0, 0))

    # 1: Owl Crystal Staff
    cv = Canvas(64)
    cv.capsule(8, 32, 44, 32, 2.6, 2.6, R["wood"], "wood", tex="wood")
    cv.ellipsoid(44, 32, 4.5, 6.0, R["gold"], "metal")
    cv.poly([(44, 32), (51, 23), (58, 32), (51, 41)], V["ice"], "gem", facets=True)
    sheet.paste(cv.bake(), (64, 0))

    # 2: Fox Recurve Bow + Arrow
    cv = Canvas(64)
    cv.ribbon([(24, 10), (38, 32), (24, 54)], [2.2, 3.2, 2.2], R["wood"], "wood", tex="wood")
    cv.line(24, 12, 24, 52, R["cloth_cream"][4])
    cv.capsule(12, 32, 48, 32, 1.5, 1.5, V["heal"], "glow")
    cv.poly([(46, 27), (56, 32), (46, 37)], V["heal"], "glow")
    sheet.paste(cv.bake(), (128, 0))

    # 3: Red Panda Pink Potion Flask
    cv = Canvas(64)
    cv.capsule(32, 14, 32, 24, 4.5, 4.0, V["steel"], "jelly")
    cv.ellipsoid(32, 12, 5.5, 3.5, R["wood_light"], "wood")
    g = cv.ellipsoid(32, 38, 16, 16, V["steel"], "jelly")
    cv.ellipsoid(32, 42, 15, 11, R["potion_pink"], "jelly", clip=g, keep_normal=True)
    cv.ellipsoid(26, 32, 3.5, 5.0, V["steel"], "glow", clip=g)
    sheet.paste(cv.bake(), (192, 0))

    # 4: Taro Cat Curved Assassin Dagger
    cv = Canvas(64)
    cv.blade(22, 32, 56, 30, 4.8, V["arcane"], "metal")
    cv.capsule(21, 24, 21, 40, 2.2, 2.2, R["cloth_purple"], "metal")
    cv.capsule(10, 32, 20, 32, 2.2, 2.2, R["leather_dark"], "cloth")
    cv.ellipsoid(9, 32, 3.0, 3.0, R["gold"], "metal")
    sheet.paste(cv.bake(), (256, 0))

    # 5: Flower Lamb Golden Sun Wand
    cv = Canvas(64)
    cv.capsule(8, 32, 42, 32, 2.4, 2.4, R["gold"], "metal")
    for k in range(8):
        a = k * (math.tau / 8.0)
        cv.capsule(48, 32, 48 + math.cos(a) * 11, 32 + math.sin(a) * 11, 2.0, 0.9, R["gold"], "metal")
    cv.ellipsoid(48, 32, 6.5, 6.5, V["gold"], "glow")
    sheet.paste(cv.bake(), (320, 0))

    sheet.save(os.path.join(OUT_ROOT, "weapons_atlas.png"), optimize=True)
    return sheet


def build_review(samples, atlas, weapons):
    # Review sheet showing all 17 baked peak frames + weapons on dark & grass strips
    cols = 6
    rows = (len(samples) + cols - 1) // cols
    cell = 156
    W = cols * cell
    H = rows * cell + 140
    bg = Image.new("RGBA", (W, H), (36, 54, 46, 255))
    for i, (k, im) in enumerate(samples):
        cx = (i % cols) * cell + (cell - im.width) // 2
        cy = (i // cols) * cell + (cell - im.height) // 2
        bg.alpha_composite(im, (cx, cy))
    w2 = weapons.resize((weapons.width * 2, weapons.height * 2), Image.NEAREST)
    bg.alpha_composite(w2, (20, rows * cell + 6))
    bg.save(os.path.join(OUT_ROOT, "review_vfx.png"))


def main():
    samples = build_vfx_baked()
    atlas = build_vfx_atlas()
    weapons = build_weapons_atlas()
    build_review(samples, atlas, weapons)
    print(f"Generated 17 vfx_baked sheets + vfx_atlas + weapons_atlas -> {OUT_ROOT}")


if __name__ == "__main__":
    main()
