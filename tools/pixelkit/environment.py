#!/usr/bin/env python3
"""
Bunnyville v4 ENVIRONMENT generator (100% pure code, zero AI images).

Outputs (build/v4/env/):
  tiles_<b>.png / tiles_<b>.json   32x32 ground atlas (16 cols) + ground decal sprites
  props_<b>.png  + props.json      engine-rendered props (outlined) + separate flat contact shadows
  map_<b>.json                     45x45 ground grid, 45x45 overlay grid (plaza stones), decals, props, pads
  map_<b>_full.png / _view.png     exact 1x renders (1440x1440 and 540x960 crop centred on the plaza)
  home_diorama.png                 540x480 home-screen village clearing

Why the ground no longer looks like "stickers on a map":
  * all ground noise is tile-periodic (period 32) -> every tile edge is seamless with every other tile;
    variant detail is multiplied by a window that is 0 on the tile border.
  * grass<->path / grass<->tall-grass transitions are corner-Wang (marching squares) tiles whose boundary is
    smoothstep(corner blend) + periodic noise, so the organic edge lines up across tiles. Edges get a
    lit lip (light from top-left) and a dark bank + hanging blades.
  * plaza stones are an alpha overlay layer; stones are kept/dropped *whole* (edge stones use only the two
    shared corners, so neighbours agree), with a raised kerb and a soft drop shadow onto the ground.
  * every prop gets a flat contact shadow in the ground's own deep tone (separate sprite, drawn in the ground
    pass) and ground-coloured grass tufts painted over its base after the outline pass.
"""
import os
import sys
import math
import json
import random
import time
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from engine import Canvas, vnoise, _hash  # noqa: E402
from palette import ramp, mix, INK  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(REPO, "build", "v4", "env")
T = 32
N = 45
WORLD = N * T
ACOLS = 16  # tile atlas columns

# atlas tile index layout ---------------------------------------------------------------
GRASS = list(range(0, 8))
LUSH_FULL = [8, 9, 10]
PATH_FULL = [11, 12, 13, 14]
PATH_WANG_A = 16      # + corner mask (1..14)
PATH_WANG_B = 32
LUSH_WANG = 48
STONE_WANG = 64       # overlay layer, + corner mask (1..14)
STONE_FULL = [80, 81, 82, 83]
TILE_ROWS = 6
DECAL_Y0 = TILE_ROWS * T

# ----------------------------------------------------------------------------------------
SPECS = [
    dict(key="meadow", name="晨曦草地",
         grass="#6aa94b", lush="#4c9447", path="#d2a76c", stone="#b9ad99", moss="#86b24c",
         leaf_a="#62b345", leaf_b="#3e9058", bush="#56a748", berry="#e8304f", bark="#7a4e33",
         wood="#a8693d", wood_l="#d49a5c", metal="#4a4f63", prop_stone="#a9a39a",
         flowers=("#ffd23f", "#ff9ec4", "#fff3e2", "#7ec8ff"), rune="#7fe6c8", glow="#ffd27a",
         tree_b="pine", fruit=None, mush="#e8434e", outer="#2c5a3a"),
    dict(key="dew", name="露珠花林",
         grass="#3e9a8e", lush="#2e7f86", path="#a998d0", stone="#a2a7c6", moss="#4cc2a6",
         leaf_a="#4ea2dc", leaf_b="#6f7fe0", bush="#3ea6b5", berry="#a6f4ff", bark="#5e4a6e",
         wood="#7d6390", wood_l="#a68bbf", metal="#3c3f66", prop_stone="#9aa0c2",
         flowers=("#8fe6ff", "#c79bff", "#ff9ec4", "#effaff"), rune="#8fefff", glow="#9ff6ff",
         tree_b="poplar", fruit="#c8f8ff", mush="#7ef0e0", outer="#1d3f4a"),
    dict(key="throne", name="史莱姆王座",
         grass="#b59f45", lush="#a3803a", path="#d9b47c", stone="#dcc08a", moss="#93a046",
         leaf_a="#eab03c", leaf_b="#dc743a", bush="#cf9b3a", berry="#e8434e", bark="#6e4630",
         wood="#9a5f38", wood_l="#cf9258", metal="#6b4a3a", prop_stone="#d6b882",
         flowers=("#ff8a3c", "#ffd23f", "#e8434e", "#fff3e2"), rune="#ffd954", glow="#ffcf5a",
         tree_b="poplar", fruit=None, mush="#ff8a3c", outer="#4a3a22"),
]


def clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def sstep(t):
    t = clamp(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bay(x, y):
    """2x2 ordered dither offset in [-0.375, 0.375]."""
    return (((0, 2), (3, 1))[y & 1][x & 1] + 0.5) / 4.0 - 0.5


def q3(v, x, y, th, tones=(2, 3, 4), d=0.07):
    v += bay(x, y) * d
    return tones[0] if v < th[0] else (tones[1] if v < th[1] else tones[2])


def win(x, y):
    if x < 0 or y < 0 or x > 31 or y > 31:
        return 0.0
    return math.sin(math.pi * (x + 0.5) / 32) * math.sin(math.pi * (y + 0.5) / 32)


def hp(x, y, s):
    """periodic per-pixel hash (tile period)"""
    return _hash(x & 31, y & 31, s)


def corner_blend(c, u, v):
    su, sv = sstep(u), sstep(v)
    top = c[0] * (1 - su) + c[1] * su
    bot = c[2] * (1 - su) + c[3] * su
    return top * (1 - sv) + bot * sv


def rgba(c, a=255):
    return (c[0], c[1], c[2], a)


# blade shapes (dx, dy, tone)
BLADES = [
    [(0, -2, 4), (0, -1, 4), (0, 0, 2)],
    [(-1, -1, 4), (1, -2, 4), (1, -1, 4), (0, 0, 2), (1, 0, 2)],
    [(0, -1, 4), (0, 0, 2)],
    [(0, -2, 4), (1, -1, 4), (0, -1, 4), (0, 0, 2), (1, 0, 2)],
    [(0, -1, 5), (0, 0, 2)],
]
LUSH_BLADES = [
    [(0, -3, 4), (0, -2, 3), (0, -1, 3), (0, 0, 1)],
    [(-1, -2, 4), (1, -3, 4), (-1, -1, 3), (1, -2, 3), (1, -1, 3), (0, 0, 1), (1, 0, 1)],
    [(0, -2, 4), (0, -1, 3), (0, 0, 1)],
    [(0, -3, 5), (0, -2, 4), (1, -1, 3), (0, -1, 3), (0, 0, 1)],
]


# ========================================================================================
# GROUND
# ========================================================================================
class Ground:
    def __init__(self, b):
        sp = SPECS[b]
        self.b = b
        self.sp = sp
        self.s = 1000 + b * 7919
        self.G = ramp(sp["grass"], contrast=0.70, sat=0.80)
        self.L = ramp(sp["lush"], contrast=0.74, sat=0.80)
        self.P = ramp(sp["path"], contrast=0.66, sat=0.74)
        self.S = ramp(sp["stone"], contrast=0.72, sat=0.78)
        self.M = ramp(sp["moss"], contrast=0.72, sat=0.80)
        self.base_blades = self.blade_map(self.s + 11, 0.42, BLADES)
        self.lush_blades = self.blade_map(self.s + 13, 0.85, LUSH_BLADES, cell=4)
        self.pebbles = self.pebble_map(self.s + 17, 0.22, interior=False)
        self.stone_amp = (0.55, 0.60, 0.95)[b]
        self.holes = (0.02, 0.03, 0.10)[b]

    # ---- torus feature maps ----
    def blade_map(self, seed, density, shapes, cell=4, interior=False):
        m = {}
        n = 32 // cell
        for cj in range(n):
            for ci in range(n):
                if _hash(ci, cj, seed) > density:
                    continue
                bx = ci * cell + int(_hash(ci, cj, seed + 1) * cell)
                by = cj * cell + int(_hash(ci, cj, seed + 2) * cell)
                if interior and not (3 <= bx <= 28 and 5 <= by <= 28):
                    continue
                shape = shapes[int(_hash(ci, cj, seed + 3) * len(shapes)) % len(shapes)]
                for (dx, dy, t) in shape:
                    m[((bx + dx) & 31, (by + dy) & 31)] = t
        return m

    def pebble_map(self, seed, density, interior=True):
        m = {}
        for cj in range(4):
            for ci in range(4):
                if _hash(ci, cj, seed) > density:
                    continue
                bx = ci * 8 + 1 + int(_hash(ci, cj, seed + 1) * 5)
                by = cj * 8 + 1 + int(_hash(ci, cj, seed + 2) * 5)
                if interior and not (3 <= bx <= 27 and 3 <= by <= 27):
                    continue
                if _hash(ci, cj, seed + 3) < 0.5:
                    pts = [(0, 0, 5), (1, 0, 4), (0, 1, 3), (1, 1, 2), (2, 1, 1)]
                else:
                    pts = [(0, 0, 4), (0, 1, 2), (1, 1, 1)]
                for (dx, dy, t) in pts:
                    m[((bx + dx) & 31, (by + dy) & 31)] = t
        return m

    # ---- fields ----
    def grass_tone(self, x, y, vs, vbl):
        k = (x & 31, y & 31)
        t = vbl.get(k) if vbl else None
        if t is None and not vs:
            t = self.base_blades.get(k)
        if t is not None:
            return t
        s = self.s
        a = 0.50 + (vnoise(x, y, 16, s, 32) - 0.5) * 0.20 + (vnoise(x, y, 8, s + 1, 32) - 0.5) * 0.22 + (vnoise(x, y, 4, s + 2, 32) - 0.5) * 0.14
        if vs:
            a += (vnoise(x, y, 10, vs) - 0.5) * 0.52 * win(x, y)
        return q3(a, x, y, (0.37, 0.65))

    def lush_tone(self, x, y, vs):
        k = (x & 31, y & 31)
        t = self.lush_blades.get(k)
        if t is not None:
            return t
        s = self.s + 50
        a = vnoise(x, y, 8, s, 32) * 0.6 + vnoise(x, y, 4, s + 1, 32) * 0.4
        if vs:
            a += (vnoise(x, y, 4, vs) - 0.5) * 0.4 * win(x, y)
        return q3(a, x, y, (0.50, 0.70), tones=(2, 2, 3))

    def dirt_tone(self, x, y, vs, peb):
        k = (x & 31, y & 31)
        t = peb.get(k) if peb else None
        if t is None:
            t = self.pebbles.get(k)
        if t is not None:
            return t
        s = self.s + 300
        a = vnoise(x, y, 8, s, 32) * 0.55 + vnoise(x, y, 4, s + 1, 32) * 0.27 + vnoise(x, y, 2, s + 2, 32) * 0.18
        if vs:
            a += (vnoise(x, y, 8, vs) - 0.5) * 0.45 * win(x, y)
        return q3(a, x, y, (0.35, 0.67))

    def mval(self, kind, c, x, y, vs):
        u = clamp((x + 0.5) / 32.0, 0.0, 1.0)
        v = clamp((y + 0.5) / 32.0, 0.0, 1.0)
        b = corner_blend(c, u, v)
        if kind == "path":
            s, amp = self.s + 100, 0.95
            n = vnoise(x, y, 8, s, 32) * 0.55 + vnoise(x, y, 4, s + 1, 32) * 0.30 + vnoise(x, y, 2, s + 2, 32) * 0.15
        else:
            s, amp = self.s + 200, 1.15
            n = vnoise(x, y, 16, s, 32) * 0.45 + vnoise(x, y, 8, s + 1, 32) * 0.35 + vnoise(x, y, 4, s + 2, 32) * 0.2
        val = b + (n - 0.5) * amp
        if vs:
            val += (vnoise(x, y, 8, vs) - 0.5) * 0.36 * win(x, y)
        return val

    # ---- tiles ----
    def grass_tile(self, vs):
        vbl = self.blade_map(vs + 5, 0.30, BLADES, interior=True) if vs else None
        px, cls = [], []
        for y in range(32):
            for x in range(32):
                px.append(rgba(self.G[self.grass_tone(x, y, vs, vbl)]))
                cls.append(0)
        return px, cls

    def lush_tile(self, vs):
        px, cls = [], []
        for y in range(32):
            for x in range(32):
                px.append(rgba(self.L[self.lush_tone(x, y, vs)]))
                cls.append(2)
        return px, cls

    def path_tile(self, vs):
        peb = self.pebble_map(vs + 9, 0.35)
        px, cls = [], []
        for y in range(32):
            for x in range(32):
                px.append(rgba(self.P[self.dirt_tone(x, y, vs, peb)]))
                cls.append(1)
        return px, cls

    def wang_tile(self, kind, c, vs):
        R = 3
        S = 32 + 2 * R
        ins = [False] * (S * S)
        for yy in range(S):
            for xx in range(S):
                ins[yy * S + xx] = self.mval(kind, c, xx - R, yy - R, vs) > 0.5

        def I(x, y):
            return ins[(y + R) * S + x + R]

        G, P, L = self.G, self.P, self.L
        vbl = self.blade_map(vs + 5, 0.30, BLADES, interior=True)
        peb = self.pebble_map(vs + 9, 0.30)
        s = self.s
        px, cls = [], []
        for y in range(32):
            for x in range(32):
                if kind == "path":
                    if I(x, y):
                        cl = 1
                        col = P[self.dirt_tone(x, y, vs, peb)]
                        if not I(x, y - 1):
                            col = P[1]
                            if hp(x, 0, s + 21) < 0.38:
                                col = G[2]
                        elif not I(x, y - 2):
                            col = P[2]
                            if hp(x, 0, s + 21) < 0.12:
                                col = G[1]
                        elif not I(x - 1, y) or not I(x - 1, y - 1):
                            col = P[2]
                        elif not I(x, y + 1) and hp(x, y, s + 23) < 0.30:
                            col = G[4]
                    else:
                        cl = 0
                        col = G[self.grass_tone(x, y, vs, vbl)]
                        if I(x, y - 1) or I(x - 1, y):
                            col = G[5] if hp(x, y, s + 25) < 0.18 else G[4]
                        elif I(x + 1, y) or I(x + 1, y + 1):
                            col = G[2]
                else:  # lush (tall grass) over grass
                    if I(x, y):
                        cl = 2
                        col = L[self.lush_tone(x, y, vs)]
                        if not I(x, y + 1) or not I(x + 1, y):
                            col = L[1]
                        elif not I(x, y - 1) or not I(x - 1, y):
                            col = L[4]
                    else:
                        cl = 0
                        col = G[self.grass_tone(x, y, vs, vbl)]
                        if I(x, y - 1) or I(x - 1, y - 1) or (I(x, y - 2) and bay(x, y) < 0):
                            col = G[2]
                        elif I(x, y + 1) and hp(x, 0, s + 27) < 0.45:
                            col = L[4] if hp(x, 1, s + 28) < 0.6 else L[3]
                        elif I(x, y + 2) and hp(x, 0, s + 27) < 0.18:
                            col = L[4]
                px.append(rgba(col))
                cls.append(cl)
        return px, cls

    # ---- plaza stones (overlay layer, alpha) ----
    ROWS = [(0, 9, 5, 26), (11, 19, 3, 20), (21, 30, 12, 29)]  # y0, y1, a, b

    def layout(self, seed):
        rnd = random.Random(seed)
        rows = []
        for (y0, y1, a, b) in self.ROWS:
            cuts = [a]
            x = a
            while True:
                w = rnd.randint(5, 10)
                if x + w + 1 > b - 5:
                    break
                x += w + 1
                cuts.append(x)
            cuts.append(b)
            rows.append((y0, y1, a, b, cuts))
        sid = [None] * 1024
        info = {}
        for r, (y0, y1, a, b, cuts) in enumerate(rows):
            for y in range(y0, y1 + 1):
                for x in range(32):
                    if x in cuts:
                        continue
                    if x < a:
                        k = ("wL", r)
                    elif x > b:
                        k = ("wR", r)
                    else:
                        k = None
                        for ci in range(len(cuts) - 1):
                            if cuts[ci] < x < cuts[ci + 1]:
                                k = ("i", r, ci)
                                info[k] = ((cuts[ci] + cuts[ci + 1]) / 2.0 + 0.5, (y0 + y1) / 2.0 + 0.5)
                                break
                    sid[y * 32 + x] = k
        return sid, info, rows

    def stone_tile(self, c, lay_seed, full=False):
        sid, info, rows = self.layout(lay_seed)
        S, M, s = self.S, self.M, self.s + 600
        amp = self.stone_amp

        def phys(k):
            if k is None:
                return None
            return ("w", k[1]) if k[0] in ("wL", "wR") else k

        inc_cache = {}

        def incl(k):
            if k is None:
                return False
            if k in inc_cache:
                return inc_cache[k]
            if k[0] == "i":
                cx, cy = info[k]
                b = corner_blend(c, cx / 32.0, cy / 32.0)
                h = _hash(int(cx * 7 + k[1] * 131), int(cy * 3 + k[2] * 17), s + lay_seed)
                val = b + (h - 0.5) * amp
                ok = val > 0.5
                if full and h < self.holes:
                    ok = False
            else:
                y0, y1 = rows[k[1]][0], rows[k[1]][1]
                vv = sstep(((y0 + y1) / 2.0 + 0.5) / 32.0)
                if k[0] == "wL":
                    e0, e1 = c[0], c[2]
                else:
                    e0, e1 = c[1], c[3]
                b = e0 * (1 - vv) + e1 * vv
                h = _hash(k[1], int(e0 * 2 + e1), s + 7)
                ok = b + (h - 0.5) * amp > 0.5
            inc_cache[k] = ok
            return ok

        def sid_at(x, y):
            if y < 0 or y > 31:
                return None
            if x < 0:
                k = sid[y * 32 + 31]
                return ("wL", k[1]) if k else None
            if x > 31:
                k = sid[y * 32]
                return ("wR", k[1]) if k else None
            return sid[y * 32 + x]

        # inclusion grid incl. grout (x,y in -1..32)
        def stone_in(x, y):
            return incl(sid_at(x, y))

        def any_in(x, y):
            if stone_in(x, y):
                return True
            if sid_at(x, y) is not None or y < 0 or y > 31:
                return False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if stone_in(x + dx, y + dy):
                        return True
            return False

        G1 = (34, 34)
        grid = {}
        for y in range(-1, 33):
            for x in range(-1, 33):
                grid[(x, y)] = any_in(x, y)
        px, cls = [], []
        for y in range(32):
            for x in range(32):
                k = sid[y * 32 + x]
                if not grid[(x, y)]:
                    if grid[(x - 1, y)] or grid[(x, y - 1)] or grid[(x - 1, y - 1)]:
                        sh = mix(S[0], INK, 0.3)
                        a = 110 if (grid[(x, y - 1)] or grid[(x - 1, y)]) else 70
                        px.append(rgba(sh, a))
                    else:
                        px.append((0, 0, 0, 0))
                    cls.append(0)
                    continue
                cls.append(3)
                bcen = corner_blend(c, (x + 0.5) / 32, (y + 0.5) / 32)
                mn = vnoise(x, y, 4, s + 9, 32) * 0.7 + vnoise(x, y, 2, s + 10, 32) * 0.3
                if k is None:  # grout
                    col = S[1]
                    if mn > 0.60 - (1 - bcen) * 0.25:
                        col = M[2] if bay(x, y) < 0.1 else M[3]
                    px.append(rgba(col))
                    continue
                pk = phys(k)
                hv = _hash(hash(pk) & 0xFFFF, lay_seed if pk[0] == "i" else 0, s + 3)
                base = 3
                if hv < 0.22:
                    base = 2
                elif hv > 0.85:
                    base = 4
                tex = vnoise(x, y, 4, s + 4, 32) * 0.6 + vnoise(x, y, 2, s + 5, 32) * 0.4
                t = base
                if tex < 0.33:
                    t = max(1, base - 1)
                elif tex > 0.74 and bay(x, y) > 0:
                    t = min(4, base + 1)
                up, lf = phys(sid_at(x, y - 1)), phys(sid_at(x - 1, y))
                dn, rt = phys(sid_at(x, y + 1)), phys(sid_at(x + 1, y))
                if y == 31 or y == 0:
                    pass
                if up != pk or lf != pk:
                    t = 5 if (up != pk and lf != pk) else 4
                elif dn != pk or rt != pk:
                    t = 2
                # kerb on the plaza edge
                if not grid.get((x, y - 1), True) or not grid.get((x - 1, y), True):
                    t = 4
                if not grid.get((x, y + 1), True) or not grid.get((x + 1, y), True):
                    t = 1
                col = S[t]
                # moss creeping onto stones near the edge
                if t in (2, 3) and mn > 0.70 - (1 - bcen) * 0.3 and (dn != pk or rt != pk or hp(x, y, s + 11) < 0.3):
                    col = M[3] if t == 3 else M[2]
                px.append(rgba(col))
        # cracks on some interior stones
        rnd = random.Random(lay_seed * 13 + int(sum(c) * 7))
        for k, (cx, cy) in info.items():
            if rnd.random() > 0.10 or not incl(k):
                continue
            x, y = int(cx) - 2, int(cy) - 2
            for _ in range(rnd.randint(3, 5)):
                if 0 <= x < 32 and 0 <= y < 32 and sid[y * 32 + x] == k:
                    pp = px[y * 32 + x]
                    if pp[3] == 255:
                        px[y * 32 + x] = rgba(S[1])
                        if x + 1 < 32 and sid[y * 32 + x + 1] == k:
                            px[y * 32 + x + 1] = rgba(S[4])
                x += rnd.choice((0, 1, 1))
                y += 1
        return px, cls

    # ---- build atlas ----
    def build_tiles(self):
        tiles = {}
        classes = {}

        def put(i, pc):
            tiles[i], classes[i] = pc

        for k, i in enumerate(GRASS):
            put(i, self.grass_tile(0 if k == 0 else self.s + 40 + k * 101))
        for k, i in enumerate(LUSH_FULL):
            put(i, self.lush_tile(self.s + 70 + k * 103))
        for k, i in enumerate(PATH_FULL):
            put(i, self.path_tile(self.s + 90 + k * 107))
        for m in range(16):
            c = (m & 1, (m >> 1) & 1, (m >> 2) & 1, (m >> 3) & 1)
            if m == 0:
                put(PATH_WANG_A, self.grass_tile(0))
                put(PATH_WANG_B, self.grass_tile(0))
                put(LUSH_WANG, self.grass_tile(0))
                tiles[STONE_WANG] = [(0, 0, 0, 0)] * 1024
                classes[STONE_WANG] = [0] * 1024
                continue
            put(PATH_WANG_A + m, self.wang_tile("path", c, self.s + 500 + m * 11))
            put(PATH_WANG_B + m, self.wang_tile("path", c, self.s + 700 + m * 13))
            put(LUSH_WANG + m, self.wang_tile("lush", c, self.s + 900 + m * 17))
            put(STONE_WANG + m, self.stone_tile(c, 1 + (m % 4)))
        for k, i in enumerate(STONE_FULL):
            put(i, self.stone_tile((1, 1, 1, 1), 1 + k, full=True))
        self.tiles, self.classes = tiles, classes
        return tiles, classes


# ========================================================================================
# GROUND DECALS (flat, no outline)
# ========================================================================================
def decal_tuft(G, seed, big=False):
    rnd = random.Random(seed)
    W, H = (13, 9) if big else (9, 7)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = im.load()
    n = rnd.randint(5, 7) if big else rnd.randint(3, 5)
    cx = W // 2
    for k in range(n):
        bx = cx + int(round((k - (n - 1) / 2) * (1.5 if big else 1.4))) + rnd.choice((0, 0, 1))
        hh = rnd.randint(H - 4, H - 1)
        lean = (bx - cx) / 3.0
        for t in range(hh):
            yy = H - 1 - t
            xx = int(round(bx + lean * t / hh))
            if not (0 <= xx < W):
                continue
            tone = 2 if t < hh * 0.34 else (3 if t < hh * 0.72 else 4)
            if t == hh - 1 and rnd.random() < 0.4:
                tone = 5
            p[xx, yy] = rgba(G[tone])
    for x in range(1, W - 1):
        if p[x, H - 1][3]:
            p[x, H - 1] = rgba(G[1])
    return im


def decal_flowers(G, petal, seed, n=None):
    rnd = random.Random(seed)
    W, H = 14, 11
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = im.load()
    n = n or rnd.randint(2, 4)
    spots = []
    for _ in range(n):
        for _t in range(20):
            fx, fy = rnd.randint(2, W - 3), rnd.randint(2, H - 4)
            if all(abs(fx - a) + abs(fy - b) > 3 for a, b in spots):
                spots.append((fx, fy))
                break
    for (fx, fy) in spots:
        # stem + leaf
        p[fx, fy + 2] = rgba(G[2])
        p[fx, fy + 1] = rgba(G[3])
        if rnd.random() < 0.6:
            p[fx + rnd.choice((-1, 1)), fy + 2] = rgba(G[3])
    for (fx, fy) in spots:
        for (dx, dy, t) in ((0, -1, 4), (-1, 0, 4), (1, 0, 3), (0, 1, 2)):
            p[fx + dx, fy + dy] = rgba(petal[t])
        p[fx, fy] = rgba(ramp("#ffd23f", contrast=0.8)[4] if petal[3][2] > 150 or petal[3][0] < 200 else petal[5])
    return im


def decal_pebbles(S, G, seed):
    rnd = random.Random(seed)
    W, H = 10, 7
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = im.load()
    for _ in range(rnd.randint(1, 3)):
        w, h = rnd.randint(2, 4), rnd.randint(2, 3)
        x0, y0 = rnd.randint(0, W - w - 1), rnd.randint(0, H - h - 1)
        for y in range(h + 1):
            for x in range(w + 1):
                xx, yy = x0 + x, y0 + y
                if y == h or x == w:
                    if not p[xx, yy][3]:
                        p[xx, yy] = rgba(G[1], 150)
                    continue
                if (x == 0 or x == w - 1) and (y == 0 or y == h - 1) and w > 2 and h > 2:
                    continue
                t = 4 if (y == 0 or x == 0) else (2 if (y == h - 1) else 3)
                if x == 0 and y == 0:
                    t = 5
                p[xx, yy] = rgba(S[t])
    return im


def decal_leaf(Lf, seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (6, 5), (0, 0, 0, 0))
    p = im.load()
    shapes = [[(1, 1), (2, 1), (3, 2), (2, 2), (1, 2), (4, 3)], [(2, 0), (2, 1), (3, 1), (1, 2), (2, 2), (2, 3)],
              [(1, 2), (2, 2), (3, 2), (2, 1), (4, 2), (0, 3)]]
    sh = shapes[seed % 3]
    for i, (x, y) in enumerate(sh):
        t = 4 if i < 2 else (3 if i < 4 else 2)
        p[x, y] = rgba(Lf[t])
    return im


def decal_clover(G, seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (11, 8), (0, 0, 0, 0))
    p = im.load()
    for _ in range(rnd.randint(2, 4)):
        cx, cy = rnd.randint(1, 8), rnd.randint(1, 5)
        for (dx, dy, t) in ((0, 0, 4), (1, 0, 4), (0, 1, 3), (1, 1, 2), (-1, 1, 4), (2, 1, 3)):
            x, y = cx + dx, cy + dy
            if 0 <= x < 11 and 0 <= y < 8:
                p[x, y] = rgba(G[t])
    return im


def decal_glowdot(Rn, seed):
    im = Image.new("RGBA", (5, 5), (0, 0, 0, 0))
    p = im.load()
    for (x, y, t, a) in ((2, 2, 5, 255), (1, 2, 3, 150), (3, 2, 3, 150), (2, 1, 3, 150), (2, 3, 3, 150)):
        p[x, y] = rgba(Rn[t], a)
    return im


def decal_shard(Gm, G, seed):
    im = Image.new("RGBA", (7, 8), (0, 0, 0, 0))
    p = im.load()
    pts = [(3, 1, 5), (3, 2, 4), (2, 3, 4), (3, 3, 3), (4, 3, 2), (2, 4, 4), (3, 4, 3), (4, 4, 2), (3, 5, 2),
           (2, 5, 3)] if seed % 2 == 0 else [(2, 2, 5), (2, 3, 4), (3, 3, 3), (2, 4, 3), (3, 4, 2), (4, 4, 4), (4, 5, 2),
                                            (2, 5, 2)]
    for (x, y, t) in pts:
        p[x, y] = rgba(Gm[t])
    for x in range(1, 6):
        if p[x, 5][3] or p[x, 4][3]:
            if not p[x, 6][3]:
                p[x, 6] = rgba(G[1], 140)
    return im


def build_decals(gr):
    sp = gr.sp
    G, S = gr.G, gr.S
    d = {}
    for k in range(4):
        d["tuft_%d" % k] = decal_tuft(G, gr.s + k * 3, big=(k >= 2))
    for k in range(2):
        d["tuft_lush_%d" % k] = decal_tuft(gr.L, gr.s + 40 + k, big=True)
    fl = [ramp(h, contrast=0.85, sat=0.85) for h in sp["flowers"]]
    for k in range(6):
        d["flower_%d" % k] = decal_flowers(G, fl[k % len(fl)], gr.s + 100 + k)
    for k in range(3):
        d["pebble_%d" % k] = decal_pebbles(ramp(sp["prop_stone"], contrast=0.75, sat=0.8), G, gr.s + 200 + k)
    lf = ramp(sp["leaf_a"], contrast=0.8, sat=0.85)
    lf2 = ramp(sp["leaf_b"], contrast=0.8, sat=0.85)
    for k in range(4):
        d["leaf_%d" % k] = decal_leaf(lf if k < 2 else lf2, k)
    for k in range(2):
        d["clover_%d" % k] = decal_clover(G, gr.s + 300 + k)
    if gr.b == 1:
        rn = ramp(sp["glow"], contrast=0.9)
        for k in range(3):
            d["glow_%d" % k] = decal_glowdot(rn, k)
        for k in range(2):
            d["shard_%d" % k] = decal_shard(ramp(("#8fe6ff", "#c79bff")[k], contrast=0.9), G, k)
    if gr.b == 2:
        rubble = ramp(sp["prop_stone"], contrast=0.75, sat=0.8)
        for k in range(3):
            d["rubble_%d" % k] = decal_pebbles(rubble, G, gr.s + 400 + k)
    return d


# ========================================================================================
# PROPS (engine, outlined)
# ========================================================================================
class PropSet:
    def __init__(self, b):
        sp = SPECS[b]
        self.b, self.sp = b, sp
        self.gr_G = ramp(sp["grass"], contrast=0.70, sat=0.80)
        self.gr_L = ramp(sp["lush"], contrast=0.74, sat=0.80)
        self.leaf_a = ramp(sp["leaf_a"])
        self.leaf_b = ramp(sp["leaf_b"])
        self.bush_ramp = ramp(sp["bush"])
        self.berry = ramp(sp["berry"])
        self.bark = ramp(sp["bark"])
        self.wood = ramp(sp["wood"])
        self.wood_l = ramp(sp["wood_l"])
        self.metal = ramp(sp["metal"])
        self.stone = ramp(sp["prop_stone"], hue_shift=1.2)
        self.moss = ramp(sp["moss"])
        self.glow = ramp(sp["glow"], contrast=0.9)
        self.rune = ramp(sp["rune"], contrast=0.9)
        self.gold = ramp("#f0b432", contrast=1.1)
        self.red = ramp("#d93a4b")
        self.cream = ramp("#f2e6cf", hue_shift=1.3, contrast=0.62)
        self.flower = [ramp(h) for h in sp["flowers"]]
        self.mush = ramp(sp["mush"])

    # ---------------- trees ----------------
    def _canopy_clumps(self, cv, cx, cy, leaf, clumps, seed, bias=0.0, sparkle=True):
        for i, (dx, dy, rx, ry) in enumerate(clumps):
            p = cv.ellipsoid(cx + dx, cy + dy, rx, ry, leaf, "leaf", tex="leaf", seed=seed + i * 7, shade_bias=bias,
                             crease_below=cy + dy + ry * 0.45)
            if sparkle:
                rnd = random.Random(seed + i)
                for _ in range(int(rx * ry / 30) + 1):
                    hx_ = cx + dx - rx * 0.35 + rnd.uniform(-rx * 0.3, rx * 0.3)
                    hy_ = cy + dy - ry * 0.45 + rnd.uniform(-ry * 0.2, ry * 0.25)
                    cv.tone_px(hx_, hy_, 5, p)
                    cv.tone_px(hx_ + 1, hy_, 5, p)
                    cv.tone_px(hx_ + 1, hy_ + 1, 4, p)

    def _bumpy(self, cv, cx, cy, rx, ry, leaf, part, seed, n=16, r=8, bias=0.0, crease=None):
        cv.ellipsoid(cx, cy, rx, ry, leaf, "leaf", part=part, tex="leaf", seed=seed, shade_bias=bias,
                     crease_below=crease)
        rnd = random.Random(seed)
        for k in range(n):
            a = 2 * math.pi * k / n + rnd.uniform(-0.12, 0.12)
            rr = r * rnd.uniform(0.75, 1.1)
            cv.ellipsoid(cx + math.cos(a) * (rx - rr * 0.45), cy + math.sin(a) * (ry - rr * 0.45), rr, rr * 0.88, leaf,
                         "leaf", part=part, tex="leaf", seed=seed + k, shade_bias=bias, crease_below=crease)

    def tree_round(self, seed, leaf=None):
        leaf = leaf or self.leaf_a
        W, H = 108, 128
        cv = Canvas(W, H)
        fx, fy = 54, 118
        trunk = cv.ribbon([(fx, fy + 1), (fx - 1, fy - 18), (fx + 1, fy - 38)], [7.5, 5.8, 4.8], self.bark, "wood",
                          tex="wood", seed=seed)
        for ex, ey in ((-12, 1), (11, 1), (-5, 3), (5, 3)):
            cv.ribbon([(fx + ex * 0.2, fy - 6), (fx + ex * 0.7, fy - 1), (fx + ex, fy + ey)], [3.2, 2.4, 1.3], self.bark,
                      "wood", part=trunk, tex="wood", seed=seed)
        cv.ribbon([(fx, fy - 30), (fx - 9, fy - 42), (fx - 16, fy - 52)], [3.2, 2.6, 2.0], self.bark, "wood", part=trunk)
        cv.ribbon([(fx + 1, fy - 32), (fx + 9, fy - 44), (fx + 15, fy - 54)], [3.2, 2.6, 2.0], self.bark, "wood",
                  part=trunk)
        cy = fy - 70
        back = cv.part()
        for (dx, dy, rx, ry) in [(-28, -2, 16, 14), (28, -4, 15, 13), (-14, -24, 17, 13), (14, -26, 17, 13),
                                 (0, -32, 14, 10)]:
            cv.ellipsoid(fx + dx, cy + dy, rx, ry, leaf, "leaf", part=back, tex="leaf", seed=seed + 1, shade_bias=-0.16)
        main = cv.part()
        self._bumpy(cv, fx, cy, 38, 28, leaf, main, seed + 2, n=18, r=9, crease=cy + 14)
        self._canopy_clumps(cv, fx, cy, leaf, [(-22, 10, 14, 11), (2, 16, 16, 11), (24, 7, 13, 10), (-11, -11, 14, 10),
                                               (13, -14, 13, 9), (-26, -10, 9, 8)], seed + 3)
        if self.sp["fruit"] or self.b == 0:
            fr = ramp(self.sp["fruit"]) if self.sp["fruit"] else self.berry
            mat = "glow" if self.sp["fruit"] else "jelly"
            rnd = random.Random(seed + 9)
            for _ in range(7):
                a = rnd.uniform(0, 2 * math.pi)
                rr = rnd.uniform(0.3, 0.85)
                cv.ellipsoid(fx + math.cos(a) * 30 * rr, cy + 4 + math.sin(a) * 20 * rr, 2.4, 2.4, fr, mat)
        img = cv.bake(line_drop=2, shadow_strength=0.34)
        return dict(img=img, anchor=(fx, fy), radius=28, shadow=[(5, -2, 34, 11), (1, 0, 12, 5)],
                    tufts=[(-13, 2, 4, 6, 3), (12, 2, 4, 5, 3), (0, 3, 3, 4, 2)])

    def tree_pine(self, seed):
        leaf = self.leaf_b
        W, H = 84, 136
        cv = Canvas(W, H)
        fx, fy = 42, 126
        trunk = cv.ribbon([(fx, fy + 1), (fx, fy - 30)], [6.0, 4.5], self.bark, "wood", tex="wood", seed=seed)
        for ex in (-9, 8):
            cv.ribbon([(fx, fy - 5), (fx + ex * 0.6, fy - 1), (fx + ex, fy + 1)], [3, 2, 1.2], self.bark, "wood", part=trunk)
        tiers = [(fy - 34, 32, 15), (fy - 54, 27, 14), (fy - 72, 21, 12), (fy - 88, 15, 10), (fy - 100, 9, 8)]
        rnd = random.Random(seed)
        for i, (ty, rx, ry) in enumerate(tiers):
            p = cv.part()
            cv.ellipsoid(fx, ty, rx, ry, leaf, "leaf", part=p, pear=0.35, tex="leaf", seed=seed + i,
                         crease_below=ty + ry * 0.3)
            nb = max(3, int(rx / 6))
            for k in range(nb):
                bx = fx - rx + 4 + (2 * rx - 8) * k / max(1, nb - 1)
                cv.ellipsoid(bx, ty + ry * 0.55 + rnd.uniform(-1, 1), 5.5, 4.5, leaf, "leaf", part=p, tex="leaf",
                             seed=seed + k, crease_below=ty + ry * 0.3)
            for _ in range(int(rx / 5)):
                hx_ = fx - rx * 0.45 + rnd.uniform(-rx * 0.25, rx * 0.25)
                hy_ = ty - ry * 0.35 + rnd.uniform(-2, 2)
                cv.tone_px(hx_, hy_, 5, p)
                cv.tone_px(hx_ + 1, hy_, 4, p)
        img = cv.bake(line_drop=2, shadow_strength=0.34)
        return dict(img=img, anchor=(fx, fy), radius=24, shadow=[(5, -1, 28, 9), (1, 0, 10, 4)],
                    tufts=[(-10, 2, 4, 6, 3), (10, 2, 3, 5, 2)])

    def tree_poplar(self, seed):
        leaf = self.leaf_b
        W, H = 84, 140
        cv = Canvas(W, H)
        fx, fy = 42, 130
        trunk = cv.ribbon([(fx, fy + 1), (fx, fy - 20), (fx + 1, fy - 40)], [6.5, 5.0, 4.0], self.bark, "wood",
                          tex="wood", seed=seed)
        for ex in (-10, 9, -3):
            cv.ribbon([(fx, fy - 5), (fx + ex * 0.6, fy - 1), (fx + ex, fy + 1)], [3, 2.2, 1.2], self.bark, "wood",
                      part=trunk)
        cy = fy - 76
        back = cv.part()
        for (dx, dy, rx, ry) in [(-16, -20, 13, 16), (16, -24, 13, 16), (0, -44, 13, 12), (-14, 10, 12, 12),
                                 (15, 8, 12, 12)]:
            cv.ellipsoid(fx + dx, cy + dy, rx, ry, leaf, "leaf", part=back, tex="leaf", seed=seed + 1, shade_bias=-0.16)
        main = cv.part()
        self._bumpy(cv, fx, cy, 26, 44, leaf, main, seed + 2, n=20, r=8, crease=cy + 26)
        self._canopy_clumps(cv, fx, cy, leaf, [(-12, 26, 12, 10), (10, 30, 13, 10), (14, 6, 11, 10), (-13, -2, 11, 10),
                                               (2, -24, 12, 10), (-6, -40, 9, 8)], seed + 3)
        if self.sp["fruit"]:
            fr = ramp(self.sp["fruit"])
            rnd = random.Random(seed + 9)
            for _ in range(8):
                cv.ellipsoid(fx + rnd.uniform(-18, 18), cy + rnd.uniform(-30, 34), 2.2, 2.2, fr, "glow")
        img = cv.bake(line_drop=2, shadow_strength=0.34)
        return dict(img=img, anchor=(fx, fy), radius=24, shadow=[(6, -2, 26, 9), (1, 0, 10, 4)],
                    tufts=[(-11, 2, 4, 6, 3), (10, 2, 3, 5, 2)])

    # ---------------- bush / rocks / stump ----------------
    def bush(self, seed):
        leaf = self.bush_ramp
        W, H = 60, 48
        cv = Canvas(W, H)
        fx, fy = 30, 41
        cy = fy - 13
        back = cv.part()
        for (dx, dy, rx, ry) in [(-11, -6, 11, 9), (11, -7, 11, 9), (0, -11, 11, 8)]:
            cv.ellipsoid(fx + dx, cy + dy, rx, ry, leaf, "leaf", part=back, tex="leaf", seed=seed, shade_bias=-0.15)
        main = cv.part()
        self._bumpy(cv, fx, cy, 21, 13, leaf, main, seed + 1, n=12, r=6, crease=cy + 6)
        self._canopy_clumps(cv, fx, cy, leaf, [(-12, 4, 10, 8), (3, 6, 11, 8), (15, 2, 8, 7), (-4, -6, 9, 7)], seed + 2)
        rnd = random.Random(seed + 5)
        mat = "glow" if self.b == 1 else "jelly"
        for _ in range(7):
            cv.ellipsoid(fx + rnd.uniform(-17, 17), cy + rnd.uniform(-8, 8), 1.9, 1.9, self.berry, mat)
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(fx, fy), radius=22, shadow=[(3, -1, 24, 7)],
                    tufts=[(-15, 1, 4, 5, 3), (14, 1, 3, 5, 2), (0, 2, 3, 4, 3)])

    def rock_a(self, seed):
        st = self.stone
        W, H = 52, 44
        cv = Canvas(W, H)
        fx, fy = 25, 37
        main = cv.ellipsoid(fx, fy - 11, 18, 12.5, st, "stone", pear=0.28, bulge=0.9, tex="stone", seed=seed)
        cv.ellipsoid(fx - 3, fy - 17, 11, 5.5, st, "stone", clip=main, shade_bias=0.12, tex="stone", seed=seed + 1)
        cv.ellipsoid(fx - 4, fy - 19, 11, 5, self.moss, "leaf", clip=main, keep_normal=True, tex="leaf", seed=seed)
        side = cv.ellipsoid(fx + 14, fy - 5, 8, 6, st, "stone", pear=0.2, tex="stone", seed=seed + 2)
        cv.ellipsoid(fx - 15, fy - 3, 5, 3.5, st, "stone", tex="stone", seed=seed + 3)
        for i in range(5):
            cv.tone_px(fx + 3 + i // 2, fy - 13 + i, 1, main)
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=20, shadow=[(3, -1, 22, 6)],
                    tufts=[(-11, 1, 3, 4, 2), (8, 1, 3, 4, 2), (20, 0, 2, 4, 1)])

    def rock_b(self, seed):
        st = self.stone
        W, H = 46, 34
        cv = Canvas(W, H)
        fx, fy = 22, 28
        cv.ellipsoid(fx - 8, fy - 8, 9, 7.5, st, "stone", pear=0.25, tex="stone", seed=seed)
        cv.ellipsoid(fx + 8, fy - 6, 8, 6, st, "stone", pear=0.25, tex="stone", seed=seed + 1)
        p = cv.ellipsoid(fx, fy - 3, 6, 4.5, st, "stone", pear=0.2, tex="stone", seed=seed + 2)
        cv.ellipsoid(fx - 1, fy - 5, 4, 2, self.moss, "leaf", clip=p, keep_normal=True)
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=14, shadow=[(2, -1, 18, 5)],
                    tufts=[(-12, 1, 3, 4, 2), (6, 1, 3, 4, 2)])

    def stump(self, seed):
        W, H = 40, 36
        cv = Canvas(W, H)
        fx, fy = 20, 29
        body = cv.ribbon([(fx, fy - 2), (fx, fy - 11)], [10, 9.5], self.bark, "wood", tex="wood", seed=seed, cap=False)
        for ex in (-12, 11):
            cv.ribbon([(fx + ex * 0.5, fy - 4), (fx + ex, fy + 1)], [3.2, 1.5], self.bark, "wood", part=body)
        top = cv.ellipsoid(fx, fy - 12, 9.5, 4.6, self.wood_l, "wood", bulge=0.25)
        for a in range(0, 360, 12):
            r = math.radians(a)
            cv.tone_px(fx + math.cos(r) * 6, fy - 12 + math.sin(r) * 2.8, 2, top)
        for a in range(0, 360, 30):
            r = math.radians(a)
            cv.tone_px(fx + math.cos(r) * 3, fy - 12 + math.sin(r) * 1.4, 2, top)
        cv.tone_px(fx, fy - 12, 2, top)
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=12, shadow=[(3, -1, 14, 5)],
                    tufts=[(-9, 1, 3, 4, 2), (8, 1, 3, 4, 2)])

    def flowers(self, seed):
        W, H = 36, 30
        cv = Canvas(W, H)
        fx, fy = 18, 25
        rnd = random.Random(seed)
        lf = self.leaf_a if self.b != 2 else ramp("#7aa04a")
        for k in range(5):
            a = -2.4 + k * 0.6
            cv.ellipsoid(fx + math.cos(a) * 7, fy - 3 + math.sin(a) * 2, 4.5, 2, lf, "leaf", rot=a)
        if self.b == 1:
            for k, (dx, h) in enumerate(((-7, 13), (0, 18), (7, 12), (-2, 9), (4, 8))):
                g = ramp(("#8fe6ff", "#c79bff", "#a6f0ff")[k % 3], contrast=1.0)
                x0 = fx + dx
                cv.poly([(x0, fy - 2 - h), (x0 + 3, fy - 2 - h * 0.55), (x0, fy - 2), (x0 - 3, fy - 2 - h * 0.55)], g, "gem",
                        facets=True)
        else:
            for k, (dx, dy) in enumerate(((-8, -11), (0, -16), (8, -10), (-3, -7), (5, -6))):
                x0, y0 = fx + dx, fy + dy
                cv.capsule(x0, y0, fx + dx * 0.5, fy - 2, 0.8, 0.8, lf, "leaf")
                fl = self.flower[(k + seed) % 3]
                p = cv.part()
                for j in range(5):
                    a = j * 2 * math.pi / 5 - 0.3
                    cv.ellipsoid(x0 + math.cos(a) * 2.2, y0 + math.sin(a) * 1.8, 2.0, 1.7, fl, "cloth", part=p)
                cv.ellipsoid(x0, y0, 1.3, 1.2, ramp("#ffd23f"), "cloth")
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(fx, fy), radius=0, shadow=[(2, -1, 11, 3)], tufts=[(-6, 1, 2, 4, 1), (6, 1, 2, 3, 1)])

    def fence(self, seed):
        W, H = 60, 40
        cv = Canvas(W, H)
        fx, fy = 30, 34
        for px_ in (fx - 21, fx + 21):
            p = cv.box(px_, fy - 11, 3.5, 11, self.wood, "wood", rad=1.2, bevel=1.5, tex="wood", seed=seed)
            cv.poly([(px_ - 3.5, fy - 21), (px_, fy - 25), (px_ + 3.5, fy - 21)], self.wood, "wood", part=p, bevel=1.5)
        for ry_ in (fy - 17, fy - 9):
            cv.box(fx, ry_, 27, 2.3, self.wood_l, "wood", rad=1, bevel=1.2, tex="wood", seed=seed + 1)
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=0, shadow=[(2, -1, 27, 4)],
                    tufts=[(-21, 1, 3, 5, 2), (21, 1, 3, 5, 2), (-4, 1, 2, 4, 2), (9, 1, 2, 3, 1)])

    def lantern(self, seed):
        W, H = 30, 66
        cv = Canvas(W, H)
        fx, fy = 15, 60
        cv.box(fx, fy - 2, 5.5, 3, self.stone, "stone", rad=1.5, bevel=1.5)
        cv.ribbon([(fx, fy - 4), (fx, fy - 38)], [2.2, 1.8], self.metal, "metal")
        cv.box(fx, fy - 44, 6.5, 7.5, self.metal, "metal", rad=1.5, bevel=1.5)
        cv.box(fx, fy - 44, 4.2, 5.3, self.glow, "glow", rad=1, bevel=0)
        cv.poly([(fx - 8, fy - 51), (fx, fy - 58), (fx + 8, fy - 51)], self.metal, "metal", bevel=2)
        cv.ellipsoid(fx, fy - 59, 1.8, 1.8, self.gold, "metal")
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=8, shadow=[(2, 0, 9, 3)], tufts=[(-6, 1, 3, 4, 2), (6, 1, 2, 4, 1)])

    def pillar(self, seed, broken=True):
        st = self.stone
        W, H = 44, 84
        cv = Canvas(W, H)
        fx, fy = 22, 77
        cv.box(fx, fy - 4, 14, 5, st, "stone", rad=1.5, bevel=2.2, tex="stone", seed=seed)
        cv.box(fx, fy - 10, 12, 2.5, st, "stone", rad=1, bevel=1.5)
        top = fy - 54 if broken else fy - 60
        shaft = cv.ribbon([(fx, fy - 11), (fx, top + 3)], [9.5, 9], st, "stone", tex="stone", seed=seed, cap=False)
        for ddx in (-5, -1, 3, 7):
            for y in range(int(top + 6), fy - 12):
                cv.tone_px(fx + ddx, y, 2 if ddx < 4 else 1, shaft)
        if broken:
            pts = [(fx - 9.5, top + 4), (fx - 6, top - 1), (fx - 2, top + 2), (fx + 2, top - 4), (fx + 6, top + 1),
                   (fx + 9.5, top - 1), (fx + 9.5, top + 6), (fx - 9.5, top + 6)]
            cv.poly(pts, st, "stone", part=shaft, bevel=2.5, tex="stone", seed=seed)
        else:
            cv.box(fx, top, 13, 3.5, st, "stone", rad=1, bevel=2)
            cv.box(fx, top - 5, 11, 2.5, st, "stone", rad=1, bevel=1.5)
        if self.b == 2:
            cv.box(fx, fy - 26, 10, 2.2, self.gold, "metal", rad=0.5, bevel=0, clip=shaft, keep_normal=True)
            cv.box(fx, top + 10, 10, 1.6, self.gold, "metal", rad=0.5, bevel=0, clip=shaft, keep_normal=True)
        # ivy
        rnd = random.Random(seed)
        iv = self.leaf_b if self.b != 2 else ramp("#7aa04a")
        y = fy - 12
        x = fx - 6
        ivp = cv.part()
        while y > top + 14:
            cv.ellipsoid(x, y, 2.6, 2.0, iv, "leaf", part=ivp, rot=rnd.uniform(-0.5, 0.5))
            y -= rnd.uniform(2.5, 4.0)
            x += rnd.uniform(-2.0, 2.4)
            x = clamp(x, fx - 8, fx + 4)
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(fx, fy), radius=14, shadow=[(5, -1, 16, 5)],
                    tufts=[(-12, 1, 3, 5, 2), (11, 1, 3, 4, 2), (0, 2, 2, 3, 2)])

    def pad(self, seed):
        st = self.stone
        W, H = 76, 76
        cv = Canvas(W, H)
        cx, cy = 38, 36
        cv.ellipsoid(cx, cy + 4, 32, 29, st, "stone", bulge=0.35, shade_bias=-0.22, tex="stone", seed=seed)
        top = cv.ellipsoid(cx, cy, 32, 29, st, "stone", bulge=0.22, tex="stone", seed=seed + 1)
        inner = cv.ellipsoid(cx, cy, 24, 21.5, st, "stone", bulge=-0.25, shade_bias=-0.08, clip=top)
        for a in range(0, 360, 4):
            r = math.radians(a)
            cv.tone_px(cx + math.cos(r) * 24.5, cy + math.sin(r) * 22, 1, top)
        # glowing rune: ring of chevrons + centre gem
        for k in range(8):
            a = k * math.pi / 4
            x0, y0 = cx + math.cos(a) * 17, cy + math.sin(a) * 15.3
            tx, ty = math.cos(a), math.sin(a)
            nx_, ny_ = -ty, tx
            pts = [(x0 + tx * 3.5, y0 + ty * 3.2), (x0 + nx_ * 3 - tx * 0.5, y0 + ny_ * 2.7 - ty * 0.5),
                   (x0 - tx * 1.0, y0 - ty * 0.9), (x0 - nx_ * 3 - tx * 0.5, y0 - ny_ * 2.7 - ty * 0.5)]
            cv.poly(pts, self.rune, "glow", bevel=0, clip=top)
        cv.poly([(cx, cy - 8), (cx + 7, cy), (cx, cy + 7), (cx - 7, cy)], self.rune, "gem", facets=True)
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(cx, cy), radius=0, shadow=[(2, 5, 34, 10)], tufts=[(-28, 14, 3, 4, 2),
                                                                                       (27, 12, 3, 4, 2)],
                    layer="ground")

    def signpost(self, seed):
        W, H = 44, 54
        cv = Canvas(W, H)
        fx, fy = 18, 48
        cv.box(fx, fy - 19, 2.6, 19, self.wood, "wood", rad=1, bevel=1.5, tex="wood", seed=seed)
        b1 = cv.poly([(fx - 12, fy - 38), (fx + 15, fy - 38), (fx + 21, fy - 33), (fx + 15, fy - 28), (fx - 12, fy - 28)],
                     self.wood_l, "wood", bevel=2, tex="wood", seed=seed)
        b2 = cv.poly([(fx + 11, fy - 25), (fx - 10, fy - 25), (fx - 15, fy - 21), (fx - 10, fy - 17), (fx + 11, fy - 17)],
                     self.wood_l, "wood", bevel=2, tex="wood", seed=seed + 1)
        for (x, y) in ((fx - 9, fy - 33), (fx + 12, fy - 33), (fx + 8, fy - 21), (fx - 7, fy - 21)):
            cv.tone_px(x, y, 1)
        for x in range(fx - 5, fx + 10, 2):
            cv.tone_px(x, fy - 33, 2, b1)
        for x in range(fx - 6, fx + 7, 2):
            cv.tone_px(x, fy - 21, 2, b2)
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=8, shadow=[(3, -1, 9, 3)], tufts=[(-5, 1, 3, 5, 2), (5, 1, 2, 4, 1)])

    def mushroom(self, seed):
        W, H = 40, 36
        cv = Canvas(W, H)
        fx, fy = 20, 30
        glow = self.b == 1
        for (dx, sh, cr) in ((-8, 8, 6.5), (6, 13, 8.5), (12, 5, 4.5), (-2, 4, 4)):
            x0 = fx + dx
            cv.ribbon([(x0, fy - 1), (x0 + 0.5, fy - sh)], [cr * 0.42, cr * 0.36], self.cream, "fur")
            cap = cv.ellipsoid(x0, fy - sh - cr * 0.25, cr, cr * 0.7, self.mush, "glow" if glow else "jelly", pear=-0.35,
                               crease_below=fy - sh + cr * 0.1)
            for (ddx, ddy) in ((-0.4, -0.25), (0.3, -0.4), (0.1, 0.1)):
                cv.ellipsoid(x0 + ddx * cr, fy - sh - cr * 0.25 + ddy * cr, max(1.0, cr * 0.17), max(1.0, cr * 0.15),
                             self.cream if not glow else ramp("#efffff", contrast=0.6), "cloth", clip=cap, keep_normal=True)
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(fx, fy), radius=0, shadow=[(2, -1, 15, 4)], tufts=[(-12, 1, 3, 4, 2), (14, 1, 2, 4, 1)])

    def crystal(self, seed):
        W, H = 40, 50
        cv = Canvas(W, H)
        fx, fy = 20, 44
        cv.ellipsoid(fx, fy - 3, 11, 4, self.stone, "stone", tex="stone")
        for k, (dx, h, w, g) in enumerate(((-7, 20, 4.5, "#c79bff"), (6, 24, 5, "#8fe6ff"), (0, 33, 6, "#a6f0ff"),
                                           (11, 13, 3.5, "#c79bff"))):
            gr = ramp(g, contrast=1.0)
            x0 = fx + dx
            lean = dx * 0.25
            cv.poly([(x0 + lean, fy - 4 - h), (x0 + w, fy - 4 - h * 0.7), (x0 + w * 0.8, fy - 3), (x0 - w * 0.8, fy - 3),
                     (x0 - w, fy - 4 - h * 0.7)], gr, "gem", facets=True)
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=12, shadow=[(3, -1, 14, 4)], tufts=[(-11, 1, 3, 4, 2), (12, 1, 2, 4, 1)])

    def banner(self, seed):
        W, H = 36, 84
        cv = Canvas(W, H)
        fx, fy = 12, 78
        cv.box(fx, fy - 2, 5, 2.5, self.stone, "stone", rad=1, bevel=1.5)
        cv.ribbon([(fx, fy - 3), (fx, fy - 70)], [1.8, 1.6], self.gold, "metal")
        cv.capsule(fx, fy - 66, fx + 18, fy - 66, 1.4, 1.4, self.gold, "metal")
        cl = cv.ribbon([(fx + 9, fy - 65), (fx + 10, fy - 45), (fx + 8, fy - 28)], [8, 8, 7], self.red, "cloth", flat=0.85,
                       tex="cloth")
        cv.ribbon([(fx + 9, fy - 65), (fx + 10, fy - 45), (fx + 8, fy - 28)], [8, 8, 7], self.gold, "metal", clip=cl,
                  keep_normal=True, flat=0.85)
        cv.ribbon([(fx + 9, fy - 64), (fx + 10, fy - 45), (fx + 8, fy - 30)], [6, 6, 5], self.red, "cloth", clip=cl,
                  keep_normal=True, flat=0.85)
        # crown emblem
        cv.poly([(fx + 5, fy - 46), (fx + 6, fy - 52), (fx + 8, fy - 48), (fx + 10, fy - 53), (fx + 12, fy - 48),
                 (fx + 14, fy - 52), (fx + 15, fy - 46)], self.gold, "metal", bevel=1, clip=cl)
        cv.ellipsoid(fx, fy - 72, 2.6, 2.6, self.gold, "metal")
        img = cv.bake()
        return dict(img=img, anchor=(fx, fy), radius=6, shadow=[(6, 0, 12, 3)], tufts=[(-4, 1, 3, 4, 2), (4, 1, 2, 3, 1)])

    # ---------------- ground-level specials ----------------
    def plaza_center(self, seed):
        """Inlaid rune medallion for the plaza centre (ground layer, no outline)."""
        S = ramp(self.sp["stone"], contrast=0.72, sat=0.78)
        Rn = self.rune
        Wd = 124
        im = Image.new("RGBA", (Wd, Wd), (0, 0, 0, 0))
        c = Wd / 2.0
        ids = {}
        for y in range(Wd):
            for x in range(Wd):
                dx, dy = x + 0.5 - c, y + 0.5 - c
                r = math.hypot(dx, dy)
                a = (math.atan2(dy, dx) + math.pi) / (2 * math.pi)
                if r > 60:
                    continue
                if r > 51:
                    ids[(x, y)] = ("o", int(a * 24))
                elif r > 49:
                    ids[(x, y)] = None
                elif r > 38:
                    ids[(x, y)] = ("m", int(a * 18 + 0.5) % 18)
                elif r > 36:
                    ids[(x, y)] = None
                elif r > 22:
                    ids[(x, y)] = ("n", int(a * 12) % 12)
                elif r > 20:
                    ids[(x, y)] = None
                else:
                    ids[(x, y)] = ("c", 0)
        p = im.load()
        for (x, y), k in ids.items():
            if k is None:
                p[x, y] = rgba(S[1])
                continue
            # grout between radial segments
            nb_up, nb_lf = ids.get((x, y - 1), "X"), ids.get((x - 1, y), "X")
            nb_dn, nb_rt = ids.get((x, y + 1), "X"), ids.get((x + 1, y), "X")
            base = {"o": 3, "m": 4, "n": 3, "c": 2}[k[0]]
            if k[0] == "n" and k[1] % 2:
                base = 2
            t = base
            if nb_up != k or nb_lf != k:
                t = min(5, base + 1)
            elif nb_dn != k or nb_rt != k:
                t = max(1, base - 1)
            col = S[t]
            if k[0] == "c":
                col = mix(S[t], Rn[2], 0.25)
            if k[0] in ("o", "m") and (nb_up not in (k, "X") and nb_up is not None and nb_up[0] == k[0] and
                                         nb_lf not in (k,)):
                col = S[1]
            p[x, y] = rgba(col)
        # radial grout lines inside rings
        for (x, y), k in ids.items():
            if k is None:
                continue
            for (dx, dy) in ((1, 0), (0, 1)):
                k2 = ids.get((x + dx, y + dy), "X")
                if k2 not in ("X", None) and k2 != k and k2[0] == k[0]:
                    p[x, y] = rgba(S[1])
        # glowing rune star + 8 inlaid gems
        for y in range(Wd):
            for x in range(Wd):
                dx, dy = x + 0.5 - c, y + 0.5 - c
                ad = abs(dx) + abs(dy)
                st4 = min(abs(dx) * 3 + abs(dy), abs(dy) * 3 + abs(dx))
                if st4 < 17 and math.hypot(dx, dy) < 19:
                    t = 5 if st4 < 6 else (4 if st4 < 12 else 3)
                    p[x, y] = rgba(Rn[t])
                elif 13.5 < math.hypot(dx, dy) < 15 and ad > 10:
                    p[x, y] = rgba(Rn[3], 230)
        for k in range(8):
            a = k * math.pi / 4 + math.pi / 8
            gx, gy = c + math.cos(a) * 43.5, c + math.sin(a) * 43.5
            for (ddx, ddy, t) in ((0, -1, 5), (-1, 0, 4), (0, 0, 4), (1, 0, 3), (0, 1, 2)):
                p[int(gx) + ddx, int(gy) + ddy] = rgba(Rn[t])
        return dict(img=im, anchor=(Wd // 2, Wd // 2), radius=0, shadow=None, tufts=[], layer="ground", raw=True)

    def gate(self, seed, label="1-1"):
        W, H = 84, 100
        cv = Canvas(W, H)
        fx, fy = 42, 94
        red = ramp("#c8483a")
        roof = ramp("#3d6fd1") if seed % 3 == 1 else (ramp("#4f9b45") if seed % 3 == 2 else ramp("#d93a4b"))
        for px_ in (fx - 28, fx + 28):
            cv.box(px_, fy - 3, 6.5, 3, self.stone, "stone", rad=1.5, bevel=1.5)
            cv.box(px_, fy - 34, 4.5, 30, red, "wood", rad=1.5, bevel=2, tex="wood", seed=seed)
        cv.box(fx, fy - 56, 32, 2.8, red, "wood", rad=1, bevel=1.5)
        cv.box(fx, fy - 66, 37, 3.5, self.wood, "wood", rad=1, bevel=1.5, tex="wood")
        cv.poly([(fx - 42, fy - 69), (fx + 42, fy - 69), (fx + 36, fy - 80), (fx - 36, fy - 80)], roof, "cloth", bevel=3,
                dome=0.3)
        rp = cv.poly([(fx - 33, fy - 80), (fx + 33, fy - 80), (fx + 28, fy - 86), (fx - 28, fy - 86)], roof, "cloth",
                     bevel=2.5)
        for x in range(fx - 38, fx + 38, 5):
            for y in range(fy - 79, fy - 69):
                cv.tone_px(x + (y - fy) * 0.15, y, 2)
        cv.ellipsoid(fx, fy - 88, 3, 3, self.gold, "metal")
        cv.box(fx, fy - 46, 13, 8, self.wood_l, "wood", rad=1.5, bevel=2, tex="wood", seed=seed + 1)
        cv.box(fx, fy - 46, 11, 6, self.cream, "cloth", rad=1, bevel=0)
        # pixel label
        FONT = {"1": ["010", "110", "010", "010", "111"], "2": ["111", "001", "111", "100", "111"],
                "3": ["111", "001", "111", "001", "111"], "-": ["000", "000", "111", "000", "000"]}
        lx = fx - (len(label) * 4 - 1) // 2
        for ch in label:
            g = FONT[ch]
            for yy in range(5):
                for xx in range(3):
                    if g[yy][xx] == "1":
                        cv.px(lx + xx, fy - 48 + yy, INK)
            lx += 4
        # little lanterns hanging from the beam
        for px_ in (fx - 20, fx + 20):
            cv.ribbon([(px_, fy - 54), (px_, fy - 50)], [0.6, 0.6], self.metal, "metal")
            cv.ellipsoid(px_, fy - 46, 3.2, 4, self.glow, "glow")
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(fx, fy), radius=10, shadow=[(-26, -1, 10, 3), (30, -1, 10, 3), (4, 3, 30, 4)],
                    tufts=[(-34, 1, 3, 5, 2), (-22, 1, 2, 4, 1), (22, 1, 2, 4, 1), (34, 1, 3, 5, 2)])

    def podium(self, seed):
        st = ramp(self.sp["stone"], hue_shift=1.2)
        W, H = 312, 100
        cv = Canvas(W, H)
        cx, cy = 156, 46
        cv.ellipsoid(cx, cy + 9, 146, 38, st, "stone", bulge=0.5, shade_bias=-0.25, tex="stone", seed=seed)
        top = cv.ellipsoid(cx, cy, 146, 38, st, "stone", bulge=0.12, tex="stone", seed=seed + 1)
        cv.ellipsoid(cx, cy, 138, 33, self.gold, "metal", bulge=0.1, clip=top)
        cv.ellipsoid(cx, cy, 135, 31, st, "stone", bulge=0.1, clip=top, tex="stone", seed=seed + 2, shade_bias=0.05)
        for k in range(36):
            a = k * 2 * math.pi / 36
            x0, y0 = cx + math.cos(a) * 135, cy + math.sin(a) * 31
            x1, y1 = cx + math.cos(a) * 100, cy + math.sin(a) * 23
            for t in range(0, 11):
                f = t / 10
                cv.tone_px(x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, 2, top)
        for a in range(0, 360, 1):
            r = math.radians(a)
            cv.tone_px(cx + math.cos(r) * 100, cy + math.sin(r) * 23, 2, top)
        img = cv.bake(line_drop=2)
        return dict(img=img, anchor=(cx, cy), radius=0, shadow=[(6, 14, 150, 30)],
                    tufts=[(-140, 14, 4, 6, 3), (-110, 30, 4, 5, 3), (120, 26, 4, 6, 3), (146, 10, 3, 5, 2),
                           (-40, 46, 3, 4, 2), (60, 46, 3, 4, 2)], layer="ground")

    # ---------------- finishing ----------------
    def finish(self, d, seed):
        img = d["img"]
        ax, ay = d["anchor"]
        G = self.gr_G
        if not d.get("raw"):
            # expand canvas so tufts / no clipping
            pad = 6
            big = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
            big.paste(img, (pad, pad))
            img = big
            ax, ay = ax + pad, ay + pad
            p = img.load()
            rnd = random.Random(seed)
            for (dx, dy, n, h, spread) in d.get("tufts", []):
                bx, by = ax + dx, ay + dy
                for k in range(n):
                    x0 = bx + rnd.randint(-spread, spread)
                    hh = rnd.randint(max(2, h // 2), h)
                    lean = rnd.choice((-1, 0, 0, 1))
                    for t in range(hh):
                        xx = x0 + (lean * t) // 3
                        yy = by - t
                        if 0 <= xx < img.width and 0 <= yy < img.height:
                            tone = 2 if t < hh * 0.34 else (3 if t < hh * 0.72 else 4)
                            if t == hh - 1 and rnd.random() < 0.35:
                                tone = 5
                            p[xx, yy] = rgba(G[tone])
                    if 0 <= x0 < img.width and 0 <= by + 1 < img.height and rnd.random() < 0.5:
                        p[x0, by + 1] = rgba(G[1])
            bb = img.getbbox()
            if bb:
                img = img.crop(bb)
                ax, ay = ax - bb[0], ay - bb[1]
        out = dict(img=img, anchor=(ax, ay), radius=d["radius"], layer=d.get("layer", "ysort"))
        if d.get("shadow"):
            out["shadow"] = self.shadow(d["shadow"])
        return out

    def shadow(self, ells):
        """Flat contact shadow in the ground's deep tone: solid core + 2x2 dithered rim. Returns (img, anchor)."""
        G = self.gr_G
        x0 = min(dx - rx for dx, dy, rx, ry in ells) - 1
        x1 = max(dx + rx for dx, dy, rx, ry in ells) + 1
        y0 = min(dy - ry for dx, dy, rx, ry in ells) - 1
        y1 = max(dy + ry for dx, dy, rx, ry in ells) + 1
        W, H = int(math.ceil(x1 - x0)) + 1, int(math.ceil(y1 - y0)) + 1
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        p = im.load()
        core = mix(G[1], G[0], 0.35)
        for y in range(H):
            for x in range(W):
                wx, wy = x + x0 + 0.5, y + y0 + 0.5
                best = 9.0
                for (dx, dy, rx, ry) in ells:
                    dd = ((wx - dx) / rx) ** 2 + ((wy - dy) / ry) ** 2
                    best = min(best, dd)
                if best <= 0.55:
                    p[x, y] = rgba(core, 150)
                elif best <= 1.0:
                    if best <= 0.78 or bay(x, y) < 0:
                        p[x, y] = rgba(core, 96)
        return im, (int(-x0), int(-y0))


PROP_LIST = ["tree_a", "tree_b", "bush", "rock_a", "rock_b", "stump", "flowers", "fence", "lantern", "pillar",
             "pillar_broken", "pad", "signpost", "mushroom", "plaza_center"]
EXTRA = {1: ["crystal"], 2: ["banner"]}


def build_props(b):
    ps = PropSet(b)
    s = 300 + b * 31
    raw = {
        "tree_a": lambda: ps.tree_round(s + 1),
        "tree_b": (lambda: ps.tree_pine(s + 2)) if SPECS[b]["tree_b"] == "pine" else (lambda: ps.tree_poplar(s + 2)),
        "bush": lambda: ps.bush(s + 3),
        "rock_a": lambda: ps.rock_a(s + 4),
        "rock_b": lambda: ps.rock_b(s + 5),
        "stump": lambda: ps.stump(s + 6),
        "flowers": lambda: ps.flowers(s + 7),
        "fence": lambda: ps.fence(s + 8),
        "lantern": lambda: ps.lantern(s + 9),
        "pillar": lambda: ps.pillar(s + 10, broken=False),
        "pillar_broken": lambda: ps.pillar(s + 11, broken=True),
        "pad": lambda: ps.pad(s + 12),
        "signpost": lambda: ps.signpost(s + 13),
        "mushroom": lambda: ps.mushroom(s + 14),
        "plaza_center": lambda: ps.plaza_center(s + 15),
        "crystal": lambda: ps.crystal(s + 16),
        "banner": lambda: ps.banner(s + 17),
    }
    names = PROP_LIST + EXTRA.get(b, [])
    if b == 0:
        raw["gate_1"] = lambda: ps.gate(1, "1-1")
        raw["gate_2"] = lambda: ps.gate(2, "1-2")
        raw["gate_3"] = lambda: ps.gate(3, "1-3")
        raw["podium"] = lambda: ps.podium(s + 20)
        names += ["gate_1", "gate_2", "gate_3", "podium"]
    out = {}
    for i, n in enumerate(names):
        out[n] = ps.finish(raw[n](), s + 50 + i)
    return out


# ========================================================================================
# ATLAS PACKING
# ========================================================================================
def shelf_pack(items, width, y0=0, pad=2):
    """items: list of (name, img). Returns dict name->(x,y,w,h) and total height."""
    x, y, rowh = pad, y0 + pad, 0
    rects = {}
    for name, im in sorted(items, key=lambda it: -it[1].height):
        if x + im.width + pad > width:
            x = pad
            y += rowh + pad
            rowh = 0
        rects[name] = (x, y, im.width, im.height)
        x += im.width + pad
        rowh = max(rowh, im.height)
    return rects, y + rowh + pad


# ========================================================================================
# MAP LAYOUT
# ========================================================================================
TREE_SPOTS = [(450, 440), (990, 440), (450, 1000), (990, 1000), (210, 230), (540, 210), (900, 210), (1230, 230),
              (210, 520), (1230, 520), (210, 920), (1230, 920), (220, 1210), (540, 1230), (900, 1230), (1220, 1210)]
BUSH_SPOTS = [(560, 560), (880, 560), (560, 880), (880, 880), (360, 290), (1080, 290), (360, 1150), (1080, 1150)]
ROCK_SPOTS = [(330, 560), (1110, 560), (330, 880), (1110, 880)]
PADS = [(312, 720), (1128, 720), (720, 312), (720, 1128)]
C = 720.0
PLAZA_R = 170.0


class MapBuilder:
    def __init__(self, b, gr, tiles_classes):
        self.b, self.gr = b, gr
        self.classes = tiles_classes
        self.s = 5000 + b * 101
        self.rnd = random.Random(self.s)

    def road_dist(self, x, y):
        s = self.s
        mh = 9 * math.sin(x / 140.0 + s) + 6 * (vnoise(x, 0, 96, s) - 0.5)
        mv = 9 * math.sin(y / 150.0 + s * 0.7) + 6 * (vnoise(0, y, 96, s + 1) - 0.5)
        dh = abs(y - (C + mh))
        dv = abs(x - (C + mv))
        return min(dh, dv)

    def build_corners(self):
        n1 = N + 1
        s = self.s
        path = [[0] * n1 for _ in range(n1)]
        stone = [[0] * n1 for _ in range(n1)]
        lush = [[0] * n1 for _ in range(n1)]
        rnd = self.rnd
        patches = []
        for _ in range(7):
            for _t in range(40):
                px_, py_ = rnd.uniform(140, WORLD - 140), rnd.uniform(140, WORLD - 140)
                if self.road_dist(px_, py_) > 150 and math.hypot(px_ - C, py_ - C) > 320 and \
                        all(math.hypot(px_ - a, py_ - b_) > 200 for a, b_ in patches):
                    patches.append((px_, py_))
                    break
        self.patches = patches
        for j in range(n1):
            for i in range(n1):
                x, y = i * T, j * T
                hw = 44 + 16 * vnoise(x, y, 160, s + 3)
                d = self.road_dist(x, y)
                r = math.hypot(x - C, y - C)
                if d < hw or r < PLAZA_R + 36:
                    path[j][i] = 1
                for (px_, py_) in patches:
                    if math.hypot(x - px_, y - py_) < 34 + 22 * vnoise(x, y, 48, s + 5):
                        path[j][i] = 1
                if r < PLAZA_R + 14 * (vnoise(x, y, 64, s + 7) - 0.5):
                    stone[j][i] = 1
        for j in range(n1):
            for i in range(n1):
                x, y = i * T, j * T
                f = vnoise(x, y, 200, s + 9) * 0.65 + vnoise(x, y, 90, s + 10) * 0.35
                edge = min(i, j, N - i, N - j)
                thr = 0.56 if edge > 3 else 0.30
                if f > thr and math.hypot(x - C, y - C) > 260:
                    ok = True
                    for dj in (-1, 0, 1):
                        for di in (-1, 0, 1):
                            jj, ii = j + dj, i + di
                            if 0 <= jj < n1 and 0 <= ii < n1 and path[jj][ii]:
                                ok = False
                    if ok:
                        lush[j][i] = 1
        self.path, self.stone, self.lush = path, stone, lush

    def build_grids(self):
        rnd = self.rnd
        g0 = [[0] * N for _ in range(N)]
        g1 = [[-1] * N for _ in range(N)]
        wts = [5, 5, 4, 4, 2, 2, 1, 1]
        for j in range(N):
            for i in range(N):
                def mask(cg):
                    return cg[j][i] | (cg[j][i + 1] << 1) | (cg[j + 1][i] << 2) | (cg[j + 1][i + 1] << 3)
                m = mask(self.path)
                if m == 15:
                    t = rnd.choice(PATH_FULL)
                elif m:
                    t = (PATH_WANG_A if rnd.random() < 0.5 else PATH_WANG_B) + m
                else:
                    lm = mask(self.lush)
                    if lm == 15:
                        t = rnd.choice(LUSH_FULL)
                    elif lm:
                        t = LUSH_WANG + lm
                    else:
                        t = rnd.choices(GRASS, weights=wts)[0]
                g0[j][i] = t
                sm = mask(self.stone)
                if sm == 15:
                    g1[j][i] = rnd.choice(STONE_FULL)
                elif sm:
                    g1[j][i] = STONE_WANG + sm
        self.g0, self.g1 = g0, g1

    def cls_at(self, x, y):
        x, y = int(x), int(y)
        if not (0 <= x < WORLD and 0 <= y < WORLD):
            return -1
        i, j = x // T, y // T
        lx, ly = x - i * T, y - j * T
        o = self.g1[j][i]
        if o >= 0 and self.classes[o][ly * T + lx] == 3:
            return 3
        return self.classes[self.g0[j][i]][ly * T + lx]

    def near_cls(self, x, y, r, cl):
        for (dx, dy) in ((r, 0), (-r, 0), (0, r), (0, -r), (r, r), (-r, -r), (r, -r), (-r, r)):
            if self.cls_at(x + dx, y + dy) == cl:
                return True
        return False

    # ------------------------------------------------------------------
    def place_props(self):
        b = self.b
        rnd = random.Random(self.s + 1)
        props = []

        def free(x, y, r, pad=10):
            for p in props:
                if math.hypot(p["x"] - x, p["y"] - y) < r + max(p["r"], 6) + pad:
                    return False
            return True

        def add(name, x, y, r, force=False):
            x, y = int(round(x)), int(round(y))
            if not force and not free(x, y, max(r, 6)):
                return False
            props.append(dict(name=name, x=x, y=y, r=r))
            return True

        tb = "tree_b"
        for k, (x, y) in enumerate(TREE_SPOTS):
            add("tree_a" if k % 3 != 1 else tb, x, y, 28, force=True)
        for (x, y) in BUSH_SPOTS:
            add("bush", x, y, 22, force=True)
        for (x, y) in ROCK_SPOTS:
            add("rock_a", x, y, 20, force=True)
        # plaza dressing
        for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            add("lantern", C + sx * 104, C + sy * 104, 8, force=True)
        if b == 2:
            for k in range(8):
                a = k * math.pi / 4 + math.pi / 8
                name = "pillar" if k % 3 != 2 else "pillar_broken"
                add(name, C + math.cos(a) * 196, C + math.sin(a) * 196, 14)
            for (x, y) in ((C - 84, C - 150), (C + 84, C - 150), (C - 84, C + 214), (C + 84, C + 214)):
                add("banner", x, y, 6)
        else:
            for (x, y) in ((C + 205, C - 175), (C - 225, C + 190)):
                add("pillar_broken", x, y, 14)
            add("pillar", C + 245, C - 150, 14)
        add("signpost", C + 92, C - 232, 8)
        add("signpost", C - 92, C + 236, 8)
        # border forest wall (leave road openings)
        for side in range(4):
            t = 30.0
            while t < WORLD - 20:
                along = t + rnd.uniform(-10, 10)
                depth = rnd.uniform(18, 46)
                if abs(along - C) > 110:
                    if side == 0:
                        x, y = along, depth
                    elif side == 1:
                        x, y = along, WORLD - depth + 10
                    elif side == 2:
                        x, y = depth, along
                    else:
                        x, y = WORLD - depth, along
                    nm = "tree_a" if rnd.random() < 0.6 else tb
                    add(nm, x, y, 26)
                t += rnd.uniform(62, 84)
        # second row: bushes / rocks / stumps along the border
        for side in range(4):
            t = 60.0
            while t < WORLD - 60:
                along = t + rnd.uniform(-20, 20)
                depth = rnd.uniform(92, 120)
                if abs(along - C) > 120:
                    if side == 0:
                        x, y = along, depth
                    elif side == 1:
                        x, y = along, WORLD - depth + 16
                    elif side == 2:
                        x, y = depth, along
                    else:
                        x, y = WORLD - depth, along
                    nm = rnd.choice(["bush", "bush", "rock_b", "stump", "flowers", "mushroom"])
                    if self.cls_at(x, y) in (0, 2):
                        add(nm, x, y, {"bush": 22, "rock_b": 14, "stump": 12}.get(nm, 0))
                t += rnd.uniform(110, 170)
        # scattered small props in open grass
        want = {"flowers": 14, "stump": 4, "rock_b": 5, "mushroom": 6 if b != 1 else 14}
        if b == 1:
            want["crystal"] = 7
        if b == 2:
            want["pillar_broken"] = 4
            want["flowers"] = 9
        for nm, cnt in want.items():
            r = {"stump": 12, "rock_b": 14, "crystal": 12, "pillar_broken": 14}.get(nm, 0)
            placed, tries = 0, 0
            while placed < cnt and tries < 600:
                tries += 1
                x, y = rnd.uniform(150, WORLD - 150), rnd.uniform(150, WORLD - 150)
                if math.hypot(x - C, y - C) < PLAZA_R + 70:
                    continue
                if self.cls_at(x, y) not in (0, 2) or self.near_cls(x, y, 16, 1):
                    continue
                if nm == "mushroom" and b != 1:
                    # mushrooms like the shade of trees
                    if not any(p["name"].startswith("tree") and 30 < math.hypot(p["x"] - x, p["y"] - y) < 80
                               for p in props):
                        continue
                if add(nm, x, y, r):
                    placed += 1
        # fences along roads (meadow farm feel)
        if b == 0:
            for (x0, y0, n) in ((380, 652, 3), (930, 795, 3), (785, 400, 0), (640, 1030, 0)):
                for k in range(n):
                    add("fence", x0 + k * 52, y0, 0, force=True)
        self.props = sorted(props, key=lambda p: (p["y"], p["x"]))

    def place_decals(self, decal_names):
        b = self.b
        rnd = random.Random(self.s + 2)
        out = []
        occ = {}

        def ok(x, y, d=7):
            k = (int(x) // 16, int(y) // 16)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    for (ox, oy) in occ.get((k[0] + dx, k[1] + dy), ()):
                        if abs(ox - x) + abs(oy - y) < d:
                            return False
            return True

        def add(name, x, y, d=7):
            if not ok(x, y, d):
                return False
            occ.setdefault((int(x) // 16, int(y) // 16), []).append((x, y))
            out.append(dict(s=name, x=int(x), y=int(y)))
            return True

        tufts = [n for n in decal_names if n.startswith("tuft_") and "lush" not in n]
        ltufts = [n for n in decal_names if n.startswith("tuft_lush")]
        flowers = [n for n in decal_names if n.startswith("flower_")]
        pebbles = [n for n in decal_names if n.startswith("pebble_")]
        leaves = [n for n in decal_names if n.startswith("leaf_")]
        clovers = [n for n in decal_names if n.startswith("clover_")]
        # tufts: dense along path / lush borders, sparse elsewhere
        for _ in range(9000):
            x, y = rnd.uniform(4, WORLD - 16), rnd.uniform(4, WORLD - 12)
            cl = self.cls_at(x + 5, y + 6)
            if cl != 0:
                continue
            edge = self.near_cls(x + 5, y + 6, 7, 1) or self.near_cls(x + 5, y + 6, 6, 3)
            ledge = self.near_cls(x + 5, y + 6, 6, 2)
            pr = 0.55 if edge else (0.30 if ledge else 0.03)
            if rnd.random() < pr:
                add(rnd.choice(ltufts if (ledge and rnd.random() < 0.5) else tufts), x, y, 9)
        # flower meadows (clustered)
        nclust = (26, 30, 18)[b]
        for _ in range(nclust):
            for _t in range(30):
                cx, cy = rnd.uniform(80, WORLD - 80), rnd.uniform(80, WORLD - 80)
                if self.cls_at(cx, cy) == 0 and math.hypot(cx - C, cy - C) > PLAZA_R + 40:
                    break
            for _k in range(rnd.randint(4, 9)):
                x, y = cx + rnd.gauss(0, 22), cy + rnd.gauss(0, 14)
                if self.cls_at(x + 7, y + 8) == 0 and self.cls_at(x + 2, y + 9) == 0 and self.cls_at(x + 12, y + 9) == 0:
                    add(rnd.choice(flowers), x, y, 10)
        # clovers
        for _ in range(140):
            x, y = rnd.uniform(10, WORLD - 20), rnd.uniform(10, WORLD - 20)
            if self.cls_at(x + 5, y + 4) == 0 and self.cls_at(x, y) == 0 and self.cls_at(x + 10, y + 7) == 0:
                add(rnd.choice(clovers), x, y, 12)
        # pebbles on paths + a few in grass
        for _ in range(700):
            x, y = rnd.uniform(10, WORLD - 20), rnd.uniform(10, WORLD - 20)
            cl = self.cls_at(x + 4, y + 3)
            if (cl == 1 and rnd.random() < 0.35) or (cl == 0 and rnd.random() < 0.02):
                add(rnd.choice(pebbles), x, y, 12)
        # fallen leaves under trees
        nleaf = (5, 6, 12)[b]
        for p in self.props:
            if not p["name"].startswith("tree"):
                continue
            for _ in range(nleaf):
                x, y = p["x"] + rnd.gauss(4, 26), p["y"] + rnd.gauss(-6, 12)
                if self.cls_at(x, y) in (0, 1, 2):
                    add(rnd.choice(leaves), x, y, 5)
        if b == 2:
            for _ in range(160):
                x, y = rnd.uniform(10, WORLD - 20), rnd.uniform(10, WORLD - 20)
                if self.cls_at(x, y) in (0, 1):
                    add(rnd.choice(leaves), x, y, 6)
            rub = [n for n in decal_names if n.startswith("rubble_")]
            for _ in range(500):
                a = rnd.uniform(0, 2 * math.pi)
                r = rnd.uniform(PLAZA_R - 30, PLAZA_R + 60)
                x, y = C + math.cos(a) * r, C + math.sin(a) * r
                if self.cls_at(x + 4, y + 3) in (0, 1):
                    add(rnd.choice(rub), x, y, 9)
        if b == 1:
            glows = [n for n in decal_names if n.startswith("glow_")]
            shards = [n for n in decal_names if n.startswith("shard_")]
            for _ in range(220):
                x, y = rnd.uniform(10, WORLD - 20), rnd.uniform(10, WORLD - 20)
                if self.cls_at(x, y) in (0, 2):
                    add(rnd.choice(glows), x, y, 10)
            for _ in range(60):
                x, y = rnd.uniform(10, WORLD - 20), rnd.uniform(10, WORLD - 20)
                if self.cls_at(x + 3, y + 6) == 0:
                    add(rnd.choice(shards), x, y, 14)
        self.decals = out


# ========================================================================================
# RENDERING FROM THE EXPORTED DATA (the same way GDScript will draw it)
# ========================================================================================
def render_map(b, view_out=True):
    with open(os.path.join(OUT, "map_%d.json" % b)) as f:
        mp = json.load(f)
    with open(os.path.join(OUT, "tiles_%d.json" % b)) as f:
        tj = json.load(f)
    with open(os.path.join(OUT, "props.json")) as f:
        pj = json.load(f)["biomes"][str(b)]
    tiles = Image.open(os.path.join(OUT, tj["atlas"])).convert("RGBA")
    patlas = Image.open(os.path.join(OUT, pj["atlas"])).convert("RGBA")
    W = mp["cols"] * mp["tile"]
    im = Image.new("RGBA", (W, W), (0, 0, 0, 255))
    t = mp["tile"]
    cache = {}

    def tile_img(idx):
        if idx not in cache:
            cache[idx] = tiles.crop(((idx % tj["cols"]) * t, (idx // tj["cols"]) * t,
                                     (idx % tj["cols"]) * t + t, (idx // tj["cols"]) * t + t))
        return cache[idx]

    for j, row in enumerate(mp["ground"]):
        for i, idx in enumerate(row):
            im.paste(tile_img(idx), (i * t, j * t))
    for j, row in enumerate(mp["overlay"]):
        for i, idx in enumerate(row):
            if idx >= 0:
                im.alpha_composite(tile_img(idx), (i * t, j * t))
    dcache = {}
    for d in mp["decals"]:
        r = tj["decals"][d["s"]]
        if d["s"] not in dcache:
            dcache[d["s"]] = tiles.crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
        im.alpha_composite(dcache[d["s"]], (d["x"], d["y"]), ) if 0 <= d["x"] <= W - r[2] and 0 <= d["y"] <= W - r[3] \
            else None
    pc = {}

    def pimg(key, rect):
        if key not in pc:
            pc[key] = patlas.crop((rect[0], rect[1], rect[0] + rect[2], rect[1] + rect[3]))
        return pc[key]

    def blit(src, x, y):
        # alpha_composite with clipping
        x, y = int(x), int(y)
        sx0, sy0 = max(0, -x), max(0, -y)
        sx1, sy1 = min(src.width, W - x), min(src.height, W - y)
        if sx1 <= sx0 or sy1 <= sy0:
            return
        im.alpha_composite(src.crop((sx0, sy0, sx1, sy1)), (x + sx0, y + sy0))

    ground_props = [p for p in mp["props"] if pj["props"][p["name"]]["layer"] == "ground"]
    ys_props = [p for p in mp["props"] if pj["props"][p["name"]]["layer"] != "ground"]
    for p in ground_props:
        pd = pj["props"][p["name"]]
        if "shadow" in pd:
            sh = pd["shadow"]
            blit(pimg(p["name"] + "#s", sh["rect"]), p["x"] - sh["anchor"][0], p["y"] - sh["anchor"][1])
        blit(pimg(p["name"], pd["rect"]), p["x"] - pd["anchor"][0], p["y"] - pd["anchor"][1])
    for p in ys_props:
        pd = pj["props"][p["name"]]
        if "shadow" in pd:
            sh = pd["shadow"]
            blit(pimg(p["name"] + "#s", sh["rect"]), p["x"] - sh["anchor"][0], p["y"] - sh["anchor"][1])
    for p in sorted(ys_props, key=lambda p: (p["y"], p["x"])):
        pd = pj["props"][p["name"]]
        blit(pimg(p["name"], pd["rect"]), p["x"] - pd["anchor"][0], p["y"] - pd["anchor"][1])
    im.save(os.path.join(OUT, "map_%d_full.png" % b))
    if view_out:
        cx, cy = mp["plaza"]["x"], mp["plaza"]["y"]
        im.crop((cx - 270, cy - 480, cx + 270, cy + 480)).save(os.path.join(OUT, "map_%d_view.png" % b))
    return im


# ========================================================================================
# PER-BIOME PIPELINE
# ========================================================================================
def run_biome(b):
    t0 = time.time()
    gr = Ground(b)
    tiles, classes = gr.build_tiles()
    decals = build_decals(gr)
    drects, dh = shelf_pack(list(decals.items()), ACOLS * T, DECAL_Y0)
    atlas = Image.new("RGBA", (ACOLS * T, dh), (0, 0, 0, 0))
    for idx, pxs in tiles.items():
        tim = Image.new("RGBA", (T, T))
        tim.putdata(pxs)
        atlas.paste(tim, ((idx % ACOLS) * T, (idx // ACOLS) * T))
    for n, r in drects.items():
        atlas.paste(decals[n], (r[0], r[1]))
    atlas.save(os.path.join(OUT, "tiles_%d.png" % b))
    tj = dict(atlas="tiles_%d.png" % b, tile=T, cols=ACOLS,
              groups=dict(grass=GRASS, lush_full=LUSH_FULL, path_full=PATH_FULL, path_wang_a=PATH_WANG_A,
                          path_wang_b=PATH_WANG_B, lush_wang=LUSH_WANG, stone_wang=STONE_WANG, stone_full=STONE_FULL),
              wang_mask="index = base + TL*1 + TR*2 + BL*4 + BR*8 (corner set = 'path'/'lush'/'stone')",
              decals={n: list(r) for n, r in drects.items()})
    with open(os.path.join(OUT, "tiles_%d.json" % b), "w") as f:
        json.dump(tj, f, indent=1)
    t1 = time.time()
    # props
    props = build_props(b)
    items = [(n, d["img"]) for n, d in props.items()]
    items += [(n + "#s", d["shadow"][0]) for n, d in props.items() if "shadow" in d]
    prects, ph = shelf_pack(items, 512)
    patlas = Image.new("RGBA", (512, ph), (0, 0, 0, 0))
    for n, im in items:
        patlas.paste(im, prects[n][:2])
    patlas.save(os.path.join(OUT, "props_%d.png" % b))
    pmeta = {}
    for n, d in props.items():
        e = dict(rect=list(prects[n]), anchor=list(d["anchor"]), radius=d["radius"], layer=d["layer"])
        if "shadow" in d:
            e["shadow"] = dict(rect=list(prects[n + "#s"]), anchor=list(d["shadow"][1]))
        pmeta[n] = e
    t2 = time.time()
    # map
    mb = MapBuilder(b, gr, classes)
    mb.build_corners()
    mb.build_grids()
    mb.place_props()
    mb.place_decals(list(decals.keys()))
    plist = [dict(name="plaza_center", x=int(C), y=int(C), r=0)]
    plist += [dict(name="pad", x=x, y=y, r=0) for (x, y) in PADS]
    plist += mb.props
    mp = dict(biome=b, name=SPECS[b]["name"], tile=T, cols=N, rows=N, world=WORLD,
              tiles_atlas="tiles_%d.png" % b, props_atlas="props_%d.png" % b,
              outer_tile=LUSH_FULL[0], outer_color="#%02x%02x%02x" % gr.L[2],
              plaza=dict(x=int(C), y=int(C), r=PLAZA_R),
              pads=[dict(x=x, y=y) for (x, y) in PADS],
              ground=mb.g0, overlay=mb.g1, decals=mb.decals, props=plist)
    with open(os.path.join(OUT, "map_%d.json" % b), "w") as f:
        json.dump(mp, f, separators=(",", ":"))
    return b, dict(atlas="props_%d.png" % b, props=pmeta), (t1 - t0, t2 - t1, time.time() - t2)


# ========================================================================================
# HOME DIORAMA (540x480)
# ========================================================================================
def home_diorama():
    b = 0
    with open(os.path.join(OUT, "tiles_%d.json" % b)) as f:
        tj = json.load(f)
    with open(os.path.join(OUT, "props.json")) as f:
        pj = json.load(f)["biomes"]["0"]
    tiles = Image.open(os.path.join(OUT, tj["atlas"])).convert("RGBA")
    patlas = Image.open(os.path.join(OUT, pj["atlas"])).convert("RGBA")
    W, H = 540, 480
    cols, rows = 18, 16  # 576 x 512, cropped with offset
    ox, oy = 18, 16      # crop offset so the diorama is centred on the grid
    s = 777
    rnd = random.Random(s)
    pc = [[0] * (cols + 1) for _ in range(rows + 1)]
    sc = [[0] * (cols + 1) for _ in range(rows + 1)]
    lc = [[0] * (cols + 1) for _ in range(rows + 1)]
    # path polyline (diorama coords)
    junction = (270, 262)
    segs = [((270, 400), junction), (junction, (96, 236)), (junction, (270, 214)), (junction, (444, 236))]

    def segd(px_, py_, a, b_):
        dx, dy = b_[0] - a[0], b_[1] - a[1]
        L2 = dx * dx + dy * dy
        h = clamp(((px_ - a[0]) * dx + (py_ - a[1]) * dy) / L2, 0, 1)
        return math.hypot(px_ - a[0] - dx * h, py_ - a[1] - dy * h)

    for j in range(rows + 1):
        for i in range(cols + 1):
            x, y = i * T - ox, j * T - oy
            d = min(segd(x, y, a, b_) for a, b_ in segs)
            e = ((x - 270) / 196.0) ** 2 + ((y - 392) / 104.0) ** 2
            if d < 38 + 10 * vnoise(x, y, 64, s) or e < 1.15:
                pc[j][i] = 1
            if e < 0.86:
                sc[j][i] = 1
            if (y < 96 or x < 40 or x > 500) and d > 70:
                lc[j][i] = 1
    for j in range(rows + 1):
        for i in range(cols + 1):
            if lc[j][i]:
                for dj in (-1, 0, 1):
                    for di in (-1, 0, 1):
                        if 0 <= j + dj <= rows and 0 <= i + di <= cols and pc[j + dj][i + di]:
                            lc[j][i] = 0
    big = Image.new("RGBA", (cols * T, rows * T), (0, 0, 0, 255))

    def tile_img(idx):
        return tiles.crop(((idx % 16) * T, (idx // 16) * T, (idx % 16) * T + T, (idx // 16) * T + T))

    wts = [5, 5, 4, 4, 2, 2, 1, 1]
    for j in range(rows):
        for i in range(cols):
            def mask(cg):
                return cg[j][i] | (cg[j][i + 1] << 1) | (cg[j + 1][i] << 2) | (cg[j + 1][i + 1] << 3)
            m = mask(pc)
            if m == 15:
                t = rnd.choice(PATH_FULL)
            elif m:
                t = (PATH_WANG_A if rnd.random() < 0.5 else PATH_WANG_B) + m
            else:
                lm = mask(lc)
                t = rnd.choice(LUSH_FULL) if lm == 15 else (LUSH_WANG + lm if lm else rnd.choices(GRASS, weights=wts)[0])
            big.paste(tile_img(t), (i * T, j * T))
            sm = mask(sc)
            if sm:
                big.alpha_composite(tile_img(rnd.choice(STONE_FULL) if sm == 15 else STONE_WANG + sm), (i * T, j * T))
    im = big.crop((ox, oy, ox + W, oy + H))

    def blit(src, x, y):
        x, y = int(x), int(y)
        sx0, sy0 = max(0, -x), max(0, -y)
        sx1, sy1 = min(src.width, W - x), min(src.height, H - y)
        if sx1 > sx0 and sy1 > sy0:
            im.alpha_composite(src.crop((sx0, sy0, sx1, sy1)), (x + sx0, y + sy0))

    def crop(rect):
        return patlas.crop((rect[0], rect[1], rect[0] + rect[2], rect[1] + rect[3]))

    # decals
    tufts = [n for n in tj["decals"] if n.startswith("tuft_") and "lush" not in n]
    flowers = [n for n in tj["decals"] if n.startswith("flower_")]

    def gpx(x, y):
        x, y = int(x), int(y)
        return 0 <= x < W and 0 <= y < H

    for _ in range(140):
        x, y = rnd.uniform(0, W - 12), rnd.uniform(100, H - 10)
        if math.hypot((x - 270) / 200, (y - 392) / 110) < 1.0:
            continue
        if min(segd(x, y, a, b_) for a, b_ in segs) < 44:
            continue
        n = rnd.choice(tufts if rnd.random() < 0.7 else flowers)
        r = tj["decals"][n]
        blit(tiles.crop((r[0], r[1], r[0] + r[2], r[1] + r[3])), x, y)
    plist = []
    plist.append(("podium", 270, 404))
    plist += [("gate_1", 96, 232), ("gate_2", 270, 210), ("gate_3", 444, 232)]
    plist += [("lantern", 112, 352), ("lantern", 428, 352), ("signpost", 322, 288)]
    plist += [("tree_a", 22, 330), ("tree_b", 520, 318), ("tree_a", 506, 470), ("tree_b", 30, 486),
              ("tree_a", 180, 96), ("tree_b", 362, 92), ("tree_a", 40, 120), ("tree_a", 500, 128),
              ("tree_b", 270, 70), ("tree_a", 120, 60), ("tree_a", 430, 60)]
    plist += [("bush", 60, 250), ("bush", 486, 248), ("bush", 168, 160), ("bush", 378, 162), ("bush", 64, 420),
              ("bush", 478, 410)]
    plist += [("flowers", 186, 252), ("flowers", 360, 254), ("flowers", 40, 378), ("flowers", 500, 372),
              ("stump", 150, 300), ("rock_b", 404, 300), ("mushroom", 72, 300), ("fence", 172, 330),
              ("fence", 372, 330), ("rock_a", 520, 200)]
    ground = [p for p in plist if pj["props"][p[0]]["layer"] == "ground"]
    ysort = [p for p in plist if pj["props"][p[0]]["layer"] != "ground"]
    for (n, x, y) in ground + ysort:
        pd = pj["props"][n]
        if "shadow" in pd and (n, x, y) in ground:
            sh = pd["shadow"]
            blit(crop(sh["rect"]), x - sh["anchor"][0], y - sh["anchor"][1])
        if (n, x, y) in ground:
            blit(crop(pd["rect"]), x - pd["anchor"][0], y - pd["anchor"][1])
    for (n, x, y) in ysort:
        pd = pj["props"][n]
        if "shadow" in pd:
            sh = pd["shadow"]
            blit(crop(sh["rect"]), x - sh["anchor"][0], y - sh["anchor"][1])
    for (n, x, y) in sorted(ysort, key=lambda p: p[2]):
        pd = pj["props"][n]
        blit(crop(pd["rect"]), x - pd["anchor"][0], y - pd["anchor"][1])
    # mood: darken the HUD band (0..110) with a stepped dithered cool shade, warm morning light elsewhere
    p = im.load()
    shade = ramp("#2a3a4a")[0]
    warm = ramp("#ffd27a", contrast=0.8)[5]
    for y in range(H):
        for x in range(W):
            c = p[x, y]
            if y < 124:
                f = clamp((124 - y) / 124.0, 0, 1)
                f = f * 0.62 + bay(x, y) * 0.06
                f = round(f * 6) / 6.0
                if f > 0:
                    m = mix(c[:3], shade, f)
                    p[x, y] = (m[0], m[1], m[2], 255)
            else:
                # soft warm sunlight from the top-left, stepped (4 levels) so it stays pixel-crisp
                d = (x * 0.55 + (y - 124) * 0.9) / 520.0
                f = clamp(0.16 - d * 0.18, 0, 0.16)
                f = round(f * 25) / 25.0
                if f > 0:
                    m = mix(c[:3], warm, f)
                    p[x, y] = (m[0], m[1], m[2], 255)
    im.save(os.path.join(OUT, "home_diorama.png"))
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    t0 = time.time()
    only = [int(a) for a in sys.argv[1:] if a.isdigit()]
    biomes = only or [0, 1, 2]
    from multiprocessing import Pool
    with Pool(min(3, len(biomes))) as pool:
        res = pool.map(run_biome, biomes)
    pj_path = os.path.join(OUT, "props.json")
    pj = {"version": 1, "biomes": {}}
    if os.path.exists(pj_path):
        with open(pj_path) as f:
            pj = json.load(f)
    pj["doc"] = ("rect=[x,y,w,h] in props_<b>.png; anchor=[x,y] foot point inside the sprite (draw at foot_pos - anchor); "
                 "radius=collision circle centred on the foot point (0 = walk-through decor); layer 'ground' = draw "
                 "in the ground pass (no y-sort), 'ysort' = y-sort by foot y; shadow = flat contact shadow sprite, "
                 "draw in the ground pass at foot_pos - shadow.anchor before any y-sorted sprite.")
    for b, meta, tm in res:
        pj["biomes"][str(b)] = meta
        print("biome %d: tiles %.1fs props %.1fs map %.1fs" % (b, tm[0], tm[1], tm[2]))
    with open(pj_path, "w") as f:
        json.dump(pj, f, indent=1)
    for b in biomes:
        render_map(b)
    if 0 in biomes:
        home_diorama()
    print("total %.1fs" % (time.time() - t0))


if __name__ == "__main__":
    main()
