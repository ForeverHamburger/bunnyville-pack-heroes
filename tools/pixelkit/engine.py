#!/usr/bin/env python3
"""
Bunnyville PixelKit v4: deferred-shading pixel-art engine (pure Python + Pillow, no numpy).

Why it beats raw rect()/ellipse() "programmer art":
  1. DEFERRED SHADING. Primitives only write a G-buffer (ramp, material, normal, texture offset, part id).
     Lighting, tone quantisation and every stylistic pass run once in bake(), so decals and recolours
     (belts, stripes, patterns) keep the 3D form underneath.
  2. CAST SHADOWS. Parts drawn later (in front) cast a 1-2px shadow down-right onto parts behind them
     (head onto neck, arm onto torso, hat brim onto face). This is the main cue hand-pixel artists use for depth.
  3. COLOURED LINE ART. Inner lines use the back part's own darkest tone, and the outer silhouette line
     blends that part's ink with the global plum INK. No dead black lines.
  4. CLUSTER CLEANUP. Orphan pixels (no same-tone 4-neighbour) get merged into the surrounding tone,
     so shading reads as clean, hand-placed clusters instead of noisy maths.
  5. ONE PALETTE LANGUAGE. Every ramp comes from palette.ramp(): 6 hue-shifted tones
     [0 line, 1 deep, 2 shadow, 3 base, 4 lit, 5 highlight].

Light: key light from top-left-front, cool bounce/rim from bottom-right. The same light is used for
heroes, monsters, boss, props, tiles and UI.
"""
import math
from PIL import Image

from palette import INK, WHITE, SPARK, mix, hx

# key light (top-left-front) and rim light (bottom-right-back)
_L = (-0.52, -0.66, 0.54)
_ln = math.sqrt(sum(c * c for c in _L))
LX, LY, LZ = (_L[0] / _ln, _L[1] / _ln, _L[2] / _ln)
RX, RY, RZ = (0.70, 0.55, 0.45)
# half vector for specular (viewer = +z)
_H = (LX, LY, LZ + 1.0)
_hn = math.sqrt(sum(c * c for c in _H))
HXv, HYv, HZv = (_H[0] / _hn, _H[1] / _hn, _H[2] / _hn)


# ---------------------------------------------------------------------------
# deterministic value noise (tile-periodic when `period` is given)
def _hash(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFF) / 65535.0


def vnoise(x: float, y: float, scale: float = 4.0, seed: int = 0, period: int = 0) -> float:
    """Smooth value noise in [0,1]. If period>0 the noise tiles every `period` source pixels."""
    fx, fy = x / scale, y / scale
    x0, y0 = int(math.floor(fx)), int(math.floor(fy))
    tx, ty = fx - x0, fy - y0
    tx = tx * tx * (3 - 2 * tx)
    ty = ty * ty * (3 - 2 * ty)
    if period:
        p = max(1, int(round(period / scale)))
        xa, xb, ya, yb = x0 % p, (x0 + 1) % p, y0 % p, (y0 + 1) % p
    else:
        xa, xb, ya, yb = x0, x0 + 1, y0, y0 + 1
    a = _hash(xa, ya, seed)
    b = _hash(xb, ya, seed)
    c = _hash(xa, yb, seed)
    d = _hash(xb, yb, seed)
    return (a + (b - a) * tx) + ((c + (d - c) * tx) - (a + (b - a) * tx)) * ty


def fbm(x, y, scale=8.0, seed=0, octaves=3, period=0):
    tot, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot += vnoise(x, y, scale / (2 ** o), seed + o * 31, period) * amp
        norm += amp
        amp *= 0.5
    return tot / norm


def _clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def _norm3(x, y, z):
    l = math.sqrt(x * x + y * y + z * z) or 1.0
    return x / l, y / l, z / l


def bezier(pts, t):
    """Quadratic (3 pts) or cubic (4 pts) Bezier point."""
    if len(pts) == 2:
        (a, b) = pts
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    if len(pts) == 3:
        mt = 1 - t
        return (mt * mt * pts[0][0] + 2 * mt * t * pts[1][0] + t * t * pts[2][0],
                mt * mt * pts[0][1] + 2 * mt * t * pts[1][1] + t * t * pts[2][1])
    mt = 1 - t
    return (mt ** 3 * pts[0][0] + 3 * mt * mt * t * pts[1][0] + 3 * mt * t * t * pts[2][0] + t ** 3 * pts[3][0],
            mt ** 3 * pts[0][1] + 3 * mt * mt * t * pts[1][1] + 3 * mt * t * t * pts[2][1] + t ** 3 * pts[3][1])


def _interp_r(radii, t):
    if len(radii) == 1:
        return radii[0]
    seg = t * (len(radii) - 1)
    i = min(len(radii) - 2, int(seg))
    f = seg - i
    return radii[i] + (radii[i + 1] - radii[i]) * f


# ---------------------------------------------------------------------------
# material response: returns continuous value (0..1+) and optional forced tone
def _shade(mat, nx, ny, nz, x, y):
    # d0 = lambert relative to a viewer-facing normal (front face -> 0, top-left rim -> ~+0.42, bottom-right -> ~-1.2)
    d = nx * LX + ny * LY + nz * LZ
    d0 = d - LZ
    rim = max(0.0, nx * RX + ny * RY + nz * RZ) * (1.0 - _clamp(nz, 0.0, 1.0))
    spec = max(0.0, nx * HXv + ny * HYv + nz * HZv)
    force = None
    if mat == "fur" or mat == "skin":
        v = 0.60 + d0 * 0.62 + rim * 0.22
    elif mat == "cloth":
        v = 0.58 + d0 * 0.66 + rim * 0.18
    elif mat == "metal":
        # sky-reflection banding: bright top, dark horizon band, warm ground bounce
        v = 0.56 + d0 * 0.70
        if -0.05 < ny < 0.32 and nz < 0.93:
            v -= 0.18
        if spec ** 16 > 0.55:
            force = 5
        v += rim * 0.30
    elif mat == "jelly":
        v = 0.62 + d0 * 0.50 + max(0.0, ny) * (1.0 - nz) * 0.30
        if spec ** 28 > 0.60:
            force = 5
    elif mat == "gem":
        v = 0.56 + d0 * 0.80
        if spec ** 10 > 0.65:
            force = 5
    elif mat == "wood":
        v = 0.58 + d0 * 0.62
    elif mat == "leaf":
        v = 0.58 + d0 * 0.70
    elif mat == "stone":
        v = 0.58 + d0 * 0.62
    elif mat == "glow":
        v = 0.90 + d0 * 0.15
    elif mat == "matte":  # flat-ish shading (UI plates, ground decals)
        v = 0.60 + d0 * 0.40
    else:
        v = 0.58 + d0 * 0.64
    return v, force


# thresholds -> tone 1..5
_TH = {
    "default": (0.20, 0.42, 0.68, 0.90),
    "metal": (0.20, 0.40, 0.62, 0.84),
    "gem": (0.20, 0.40, 0.62, 0.86),
    "jelly": (0.22, 0.44, 0.68, 0.92),
    "glow": (0.0, 0.0, 0.50, 0.85),
}


def _tone(mat, v):
    t1, t2, t3, t4 = _TH.get(mat, _TH["default"])
    if v < t1:
        return 1
    if v < t2:
        return 2
    if v < t3:
        return 3
    if v < t4:
        return 4
    return 5


class Part:
    __slots__ = ("pid", "order", "cast", "line", "cleanup")

    def __init__(self, pid, order, cast, line, cleanup):
        self.pid, self.order, self.cast, self.line, self.cleanup = pid, order, cast, line, cleanup


class Canvas:
    """G-buffer canvas. Draw back-to-front (painter's order); every primitive creates or reuses a part."""

    def __init__(self, w: int, h: int = None):
        self.W = w
        self.H = h or w
        n = self.W * self.H
        self.ramp = [None] * n
        self.mat = [None] * n
        self.nrm = [None] * n
        self.off = [0.0] * n
        self.pid = [0] * n
        self.flat = [None] * n
        self.forcet = [None] * n
        self.parts = {0: Part(0, 10 ** 9, False, False, False)}
        self._next = 1

    # ---------------- parts ----------------
    def part(self, cast=True, line=True, cleanup=True) -> int:
        p = self._next
        self._next += 1
        self.parts[p] = Part(p, p, cast, line, cleanup)
        return p

    def _resolve(self, part):
        return part if part is not None else self.part()

    def _write(self, x, y, ramp, mat, n, off, pid, clip, keep_normal=False, force=None):
        if x < 0 or y < 0 or x >= self.W or y >= self.H:
            return
        i = y * self.W + x
        if clip is not None:
            if self.pid[i] != clip:
                return
            if keep_normal and self.nrm[i] is not None:
                n = self.nrm[i]
        self.ramp[i] = ramp
        self.mat[i] = mat
        self.nrm[i] = n
        self.off[i] = off
        self.pid[i] = pid if clip is None else clip
        self.flat[i] = None
        self.forcet[i] = force

    def _tex_off(self, tex, x, y, seed):
        if not tex:
            return 0.0
        if tex == "fur":
            return (vnoise(x, y, 3.0, seed) - 0.5) * 0.20
        if tex == "fluff":
            return (vnoise(x, y, 4.5, seed) - 0.5) * 0.34
        if tex == "leaf":
            return (vnoise(x, y, 3.5, seed) - 0.5) * 0.42
        if tex == "stone":
            return (vnoise(x, y, 2.5, seed) - 0.5) * 0.22
        if tex == "wood":
            return -0.10 if (int(x * 0.35 + vnoise(x, y, 6, seed) * 3) % 4 == 0) else 0.0
        if tex == "cloth":
            return (vnoise(x, y, 5.0, seed) - 0.5) * 0.10
        return 0.0

    # ---------------- primitives ----------------
    def ellipsoid(self, cx, cy, rx, ry, ramp, mat="cloth", part=None, pear=0.0, rot=0.0, bulge=1.0,
                  tex=None, seed=0, clip=None, keep_normal=False, crease_below=None, shade_bias=0.0):
        """2.5D ellipsoid. pear>0 widens the lower half (chibi cheeks/bellies). rot in radians.
        bulge<1 flattens the form (less edge shading), >1 makes it rounder."""
        pid = self._resolve(part) if clip is None else clip
        ext = max(rx, ry) * (1.0 + abs(pear)) + 2
        x0, x1 = int(math.floor(cx - ext)), int(math.ceil(cx + ext))
        y0, y1 = int(math.floor(cy - ext)), int(math.ceil(cy + ext))
        cr, sr = math.cos(rot), math.sin(rot)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + 0.5 - cx, y + 0.5 - cy
                lx = px * cr + py * sr
                ly = -px * sr + py * cr
                v = ly / max(0.5, ry)
                if abs(v) > 1.0:
                    continue
                erx = max(0.5, rx * (1.0 + pear * max(-0.4, v)))
                u = lx / erx
                r2 = u * u + v * v
                if r2 > 1.0:
                    continue
                nz = math.sqrt(max(0.0, 1.0 - r2))
                nxl, nyl = u * bulge, v * bulge
                nx = nxl * cr - nyl * sr
                ny = nxl * sr + nyl * cr
                n = _norm3(nx, ny, nz)
                off = self._tex_off(tex, x, y, seed) + shade_bias
                if crease_below is not None and y > crease_below:
                    off -= _clamp((y - crease_below) / 5.0, 0.0, 0.35)
                self._write(x, y, ramp, mat, n, off, pid, clip, keep_normal)
        return pid

    def ribbon(self, pts, radii, ramp, mat="cloth", part=None, flat=0.0, tex=None, seed=0, clip=None,
               keep_normal=False, steps=None, shade_bias=0.0, cap=True):
        """Tapered tube along a polyline/Bezier (2, 3 or 4 control points). radii: list interpolated along t.
        flat in 0..1 flattens the cross-section (1 = paper-flat strip: ribbons, scarves, capes)."""
        pid = self._resolve(part) if clip is None else clip
        if steps is None:
            approx = sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1))
            steps = max(6, int(approx / 2.0))
        samples = []
        for i in range(steps + 1):
            t = i / steps
            p = bezier(pts, t)
            samples.append((p[0], p[1], _interp_r(radii, t), t))
        rmax = max(radii) + 2
        xs = [s[0] for s in samples]
        ys = [s[1] for s in samples]
        x0, x1 = int(math.floor(min(xs) - rmax)), int(math.ceil(max(xs) + rmax))
        y0, y1 = int(math.floor(min(ys) - rmax)), int(math.ceil(max(ys) + rmax))
        segs = []
        for i in range(len(samples) - 1):
            a, b = samples[i], samples[i + 1]
            segs.append((a[0], a[1], b[0] - a[0], b[1] - a[1], a[2], b[2], (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2, a[3], b[3]))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + 0.5, y + 0.5
                best = 9.0
                bnx = bny = 0.0
                for (ax, ay, dx, dy, ra, rb, l2, ta, tb) in segs:
                    if l2 > 1e-9:
                        h = ((px - ax) * dx + (py - ay) * dy) / l2
                        if h < 0.0:
                            if not cap and ta == 0.0:
                                continue
                            h = 0.0
                        elif h > 1.0:
                            if not cap and tb == 1.0:
                                continue
                            h = 1.0
                    else:
                        h = 0.0
                    qx, qy = ax + dx * h, ay + dy * h
                    r = ra + (rb - ra) * h
                    ddx, ddy = px - qx, py - qy
                    if abs(ddx) > r + 1 or abs(ddy) > r + 1:
                        continue
                    u = math.sqrt(ddx * ddx + ddy * ddy) / max(0.5, r)
                    if u < best:
                        best = u
                        bnx, bny = ddx / max(0.5, r), ddy / max(0.5, r)
                if best <= 1.0:
                    nz = math.sqrt(max(0.0, 1.0 - best * best))
                    k = 1.0 - flat * 0.75
                    n = _norm3(bnx * k, bny * k, nz + flat * 0.6)
                    off = self._tex_off(tex, x, y, seed) + shade_bias
                    self._write(x, y, ramp, mat, n, off, pid, clip, keep_normal)
        return pid

    def capsule(self, x0, y0, x1, y1, r0, r1, ramp, mat="cloth", **kw):
        return self.ribbon([(x0, y0), (x1, y1)], [r0, r1], ramp, mat, **kw)

    def box(self, cx, cy, hw, hh, ramp, mat="wood", part=None, rad=2.0, bevel=3.0, rot=0.0, tex=None, seed=0,
            clip=None, keep_normal=False, dome=0.0, shade_bias=0.0):
        """Beveled rounded rectangle: flat face + sloped bevel rim (chests, shields, plaques, blocks, UI)."""
        pid = self._resolve(part) if clip is None else clip
        ext = math.hypot(hw, hh) + 2
        cr, sr = math.cos(rot), math.sin(rot)
        ihw, ihh = max(0.0, hw - rad), max(0.0, hh - rad)
        for y in range(int(cy - ext), int(cy + ext) + 2):
            for x in range(int(cx - ext), int(cx + ext) + 2):
                px, py = x + 0.5 - cx, y + 0.5 - cy
                lx = px * cr + py * sr
                ly = -px * sr + py * cr
                qx, qy = abs(lx) - ihw, abs(ly) - ihh
                ox, oy = max(qx, 0.0), max(qy, 0.0)
                d = math.hypot(ox, oy) + min(max(qx, qy), 0.0) - rad  # signed distance (neg inside)
                if d > 0.0:
                    continue
                depth = -d
                if depth < bevel:
                    s = 1.0 - depth / max(0.5, bevel)
                    # bevel normal points outward from the nearest edge
                    if qx > qy:
                        gx, gy = (1.0 if lx > 0 else -1.0), 0.0
                    else:
                        gx, gy = 0.0, (1.0 if ly > 0 else -1.0)
                    if ox > 0 and oy > 0:
                        l = math.hypot(ox, oy) or 1.0
                        gx, gy = (ox / l) * (1 if lx > 0 else -1), (oy / l) * (1 if ly > 0 else -1)
                    nxl, nyl = gx * s * 0.85, gy * s * 0.85
                else:
                    nxl = (lx / max(1.0, hw)) * dome
                    nyl = (ly / max(1.0, hh)) * dome
                nx = nxl * cr - nyl * sr
                ny = nxl * sr + nyl * cr
                n = _norm3(nx, ny, 1.0)
                off = self._tex_off(tex, x, y, seed) + shade_bias
                self._write(x, y, ramp, mat, n, off, pid, clip, keep_normal)
        return pid

    def poly(self, pts, ramp, mat="gem", part=None, bevel=2.5, facets=False, dome=0.25, tex=None, seed=0,
             clip=None, keep_normal=False, shade_bias=0.0):
        """Filled polygon with bevelled (or faceted, gem-like) normals. pts in canvas coordinates."""
        pid = self._resolve(part) if clip is None else clip
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        cxp, cyp = sum(xs) / len(xs), sum(ys) / len(ys)
        n_pts = len(pts)
        for y in range(int(math.floor(min(ys))) - 1, int(math.ceil(max(ys))) + 2):
            for x in range(int(math.floor(min(xs))) - 1, int(math.ceil(max(xs))) + 2):
                px, py = x + 0.5, y + 0.5
                inside = False
                j = n_pts - 1
                for i in range(n_pts):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / ((yj - yi) or 1e-9) + xi:
                        inside = not inside
                    j = i
                if not inside:
                    continue
                if facets:
                    # normal of the fan triangle containing the pixel (gem facets)
                    ang = math.atan2(py - cyp, px - cxp)
                    k = int(((ang + math.pi) / (2 * math.pi)) * n_pts) % n_pts
                    a0 = (k + 0.5) / n_pts * 2 * math.pi - math.pi
                    dist = math.hypot(px - cxp, py - cyp)
                    tilt = 0.25 if dist < 2.5 else 0.75
                    n = _norm3(math.cos(a0) * tilt, math.sin(a0) * tilt, 1.0)
                else:
                    best, gx, gy = 1e9, 0.0, 0.0
                    j = n_pts - 1
                    for i in range(n_pts):
                        ax, ay = pts[j]
                        bx, by = pts[i]
                        dx, dy = bx - ax, by - ay
                        l2 = dx * dx + dy * dy or 1e-9
                        h = _clamp(((px - ax) * dx + (py - ay) * dy) / l2, 0.0, 1.0)
                        qx, qy = ax + dx * h, ay + dy * h
                        dd = math.hypot(px - qx, py - qy)
                        if dd < best:
                            best = dd
                            gx, gy = px - qx, py - qy
                        j = i
                    if best < bevel:
                        l = math.hypot(gx, gy) or 1.0
                        s = 1.0 - best / bevel
                        n = _norm3(-gx / l * s * 0.85 + (px - cxp) * 0.0, -gy / l * s * 0.85, 1.0)
                    else:
                        n = _norm3((px - cxp) / 30.0 * dome, (py - cyp) / 30.0 * dome, 1.0)
                off = self._tex_off(tex, x, y, seed) + shade_bias
                self._write(x, y, ramp, mat, n, off, pid, clip, keep_normal)
        return pid

    def blade(self, x0, y0, x1, y1, hw, ramp, mat="metal", part=None, tip=0.28, fuller=True):
        """Diamond-section sword blade: lit left bevel, shaded right bevel, bright ridge, pointed tip."""
        pid = self._resolve(part)
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy) or 1.0
        ux, uy = dx / L, dy / L
        vx, vy = -uy, ux
        for y in range(int(min(y0, y1) - hw - 2), int(max(y0, y1) + hw + 3)):
            for x in range(int(min(x0, x1) - hw - 2), int(max(x0, x1) + hw + 3)):
                rx, ry = x + 0.5 - x0, y + 0.5 - y0
                al = rx * ux + ry * uy
                if al < 0 or al > L:
                    continue
                t = al / L
                w = hw * (1.0 - max(0.0, (t - (1 - tip)) / tip))
                ac = rx * vx + ry * vy
                if abs(ac) > max(0.5, w):
                    continue
                side = ac / max(0.5, w)
                s = 0.75 if side < 0 else -0.75
                n = _norm3(vx * s, vy * s, 0.75)
                i = y * self.W + x
                self._write(x, y, ramp, mat, n, 0.0, pid, None)
                if fuller and abs(side) < 0.22 and 0.08 < t < 0.8 and 0 <= x < self.W and 0 <= y < self.H:
                    self.forcet[i] = 5
        return pid

    # ---------------- flat details (eyes, mouths, sparkles) ----------------
    def px(self, x, y, col, part=0):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.W and 0 <= y < self.H:
            i = y * self.W + x
            self.flat[i] = col
            if self.ramp[i] is None:
                self.ramp[i] = (INK, INK, INK, INK, INK, INK)
                self.pid[i] = part
            if part:
                self.pid[i] = part

    def tone_px(self, x, y, tone, part=None):
        """Force a tone on an existing shaded pixel (hand-placed accents)."""
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.W and 0 <= y < self.H:
            i = y * self.W + x
            if self.ramp[i] is not None and (part is None or self.pid[i] == part):
                self.forcet[i] = tone

    def line(self, x0, y0, x1, y1, col, part=0):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, col, part)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def rectf(self, x0, y0, x1, y1, col, part=0):
        for y in range(int(round(y0)), int(round(y1)) + 1):
            for x in range(int(round(x0)), int(round(x1)) + 1):
                self.px(x, y, col, part)

    def ovalf(self, cx, cy, rx, ry, col, part=0):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x + 0.5 - cx) / max(0.5, rx)) ** 2 + ((y + 0.5 - cy) / max(0.5, ry)) ** 2 <= 1.0:
                    self.px(x, y, col, part)

    def tint(self, cx, cy, rx, ry, col, amt, part=None):
        """Blend a colour into existing pixels (blush) - stored as flat colours after bake-time shading."""
        self._tints = getattr(self, "_tints", [])
        self._tints.append((cx, cy, rx, ry, col, amt, part))

    def anime_eye(self, cx, cy, w, h, iris, look=(0, 0), lash=1, outer=1, glint=True, closed=False, part=0,
                  angry=False):
        """Chibi eye: tall rounded oval, ink top -> saturated iris -> bright iris bottom, arched lash that
        follows the eye contour with a small outer flick, 2 glints. outer=+1 if the outer corner is screen-right."""
        ink = INK
        cx, cy = int(round(cx)) + look[0], int(round(cy)) + look[1]
        if closed:
            # happy closed eye: upward arch
            for dx in range(-w, w + 1):
                dy = -1 if abs(dx) < w - 1 else 0
                self.px(cx + dx, cy + dy, ink, part)
                self.px(cx + dx, cy + dy + 1, ink, part)
            self.px(cx + outer * (w + 1), cy - 1, ink, part)
            return
        hw, hh = w + 0.35, h + 0.35
        top_y = {}
        for dy in range(-h, h + 1):
            for dx in range(-w, w + 1):
                if (dx / hw) ** 2 + (dy / hh) ** 2 > 1.0:
                    continue
                top_y[dx] = min(top_y.get(dx, 99), dy)
                rel = (dy + h) / (2 * h)  # 0 top .. 1 bottom
                if rel < 0.30:
                    col = ink
                elif rel < 0.50:
                    col = iris[1]
                elif rel < 0.70:
                    col = iris[3]
                elif rel < 0.86:
                    col = iris[4]
                else:
                    col = iris[5]
                self.px(cx + dx, cy + dy, col, part)
        # arched lash hugging the top contour (+ thicker toward the outer corner)
        for dx, ty in top_y.items():
            for k in range(1, lash + 1):
                self.px(cx + dx, cy + ty - k, ink, part)
            if dx * outer >= w - 1:
                self.px(cx + dx, cy + ty - lash - 1, ink, part)
        self.px(cx + outer * (w + 1), cy - h + 1, ink, part)
        self.px(cx + outer * (w + 2), cy - h, ink, part)
        if angry:
            for dx in range(-w, w + 2):
                self.px(cx + dx * outer, cy - h - 3 + (dx + w) // 3, ink, part)
        if glint:
            gx, gy = cx - w + 1, cy - h + 2
            self.rectf(gx, gy, gx + 1, gy + 2, SPARK, part)
            self.px(gx + 2, gy, SPARK, part)
            self.px(cx + w - 1, cy + h - 3, SPARK, part)

    # ---------------- bake ----------------
    def bake(self, outline=True, inner_lines=True, cast_shadows=True, cleanup=True, outline_mix=0.6,
             shadow_strength=0.30, line_drop=3, rim_light=True) -> Image.Image:
        W, H = self.W, self.H
        N = W * H
        tone = [0] * N
        # 1) shading -> continuous value
        val = [0.0] * N
        for i in range(N):
            if self.ramp[i] is None or self.flat[i] is not None:
                continue
            n = self.nrm[i]
            if n is None:
                continue
            v, f = _shade(self.mat[i], n[0], n[1], n[2], i % W, i // W)
            val[i] = v + self.off[i]
            if f is not None and self.forcet[i] is None:
                self.forcet[i] = f
        # 2) cast shadows from parts in front
        if cast_shadows:
            offs = ((1, 1), (1, 2), (2, 2), (0, 2), (2, 3))
            parts = self.parts
            for y in range(H):
                for x in range(W):
                    i = y * W + x
                    if self.ramp[i] is None or self.flat[i] is not None:
                        continue
                    my = parts[self.pid[i]].order
                    for (dx, dy) in offs:
                        sx, sy = x - dx, y - dy
                        if sx < 0 or sy < 0:
                            continue
                        j = sy * W + sx
                        pj = self.pid[j]
                        if self.ramp[j] is None or pj == self.pid[i]:
                            continue
                        pp = parts[pj]
                        if pp.cast and pp.order > my:
                            val[i] -= shadow_strength
                            break
        # 3) tone quantisation
        for i in range(N):
            if self.ramp[i] is None or self.flat[i] is not None:
                continue
            t = self.forcet[i] if self.forcet[i] is not None else _tone(self.mat[i], val[i])
            tone[i] = t
        # 4) cluster cleanup (orphan pixels merge into dominant neighbour tone, same part only)
        if cleanup:
            for _ in range(2):
                changes = []
                for y in range(1, H - 1):
                    for x in range(1, W - 1):
                        i = y * W + x
                        if self.ramp[i] is None or self.flat[i] is not None or self.forcet[i] is not None:
                            continue
                        if not self.parts[self.pid[i]].cleanup:
                            continue
                        t = tone[i]
                        nb = []
                        same = 0
                        for j in (i - 1, i + 1, i - W, i + W):
                            if self.ramp[j] is None or self.flat[j] is not None or self.pid[j] != self.pid[i]:
                                continue
                            nb.append(tone[j])
                            if tone[j] == t:
                                same += 1
                        if same == 0 and len(nb) >= 3:
                            best = max(set(nb), key=nb.count)
                            if nb.count(best) >= 2:
                                changes.append((i, best))
                for i, t in changes:
                    tone[i] = t
        # 5) inner lines: back-part pixels touching a front part get darkened
        if inner_lines:
            parts = self.parts
            line_set = []
            for y in range(H):
                for x in range(W):
                    i = y * W + x
                    if self.ramp[i] is None or self.flat[i] is not None:
                        continue
                    my = parts[self.pid[i]].order
                    for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        sx, sy = x + dx, y + dy
                        if sx < 0 or sy < 0 or sx >= W or sy >= H:
                            continue
                        j = sy * W + sx
                        if self.ramp[j] is None or self.pid[j] == self.pid[i]:
                            continue
                        pp = parts[self.pid[j]]
                        if pp.line and pp.order > my and self.flat[j] is None:
                            line_set.append(i)
                            break
            for i in line_set:
                tone[i] = max(0, min(tone[i], 3) - line_drop)
        # 6) compose colours
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        pxl = im.load()
        for i in range(N):
            if self.ramp[i] is None:
                continue
            c = self.flat[i] if self.flat[i] is not None else self.ramp[i][tone[i]]
            pxl[i % W, i // W] = (c[0], c[1], c[2], 255)
        for (cx, cy, rx, ry, col, amt, part) in getattr(self, "_tints", []):
            for y in range(int(cy - ry - 1), int(cy + ry + 2)):
                for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                    if not (0 <= x < W and 0 <= y < H):
                        continue
                    if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 > 1.0:
                        continue
                    i = y * W + x
                    if self.ramp[i] is None or self.flat[i] is not None:
                        continue
                    if part is not None and self.pid[i] != part:
                        continue
                    c = pxl[x, y]
                    m = mix(c[:3], col, amt)
                    pxl[x, y] = (m[0], m[1], m[2], 255)
        # 7) outer silhouette outline (coloured: neighbour's ink blended into global plum INK)
        if outline:
            out = []
            for y in range(H):
                for x in range(W):
                    i = y * W + x
                    if self.ramp[i] is not None:
                        continue
                    src = None
                    for (dx, dy) in ((0, 1), (1, 0), (-1, 0), (0, -1)):
                        sx, sy = x + dx, y + dy
                        if 0 <= sx < W and 0 <= sy < H:
                            j = sy * W + sx
                            if self.ramp[j] is not None:
                                src = j
                                break
                    if src is not None:
                        base = self.ramp[src][0] if self.flat[src] is None else INK
                        out.append((x, y, mix(base, INK, outline_mix)))
            for (x, y, c) in out:
                pxl[x, y] = (c[0], c[1], c[2], 255)
        return im


def contact_shadow(w, h, col=(20, 14, 30), alpha=96):
    """Flat pixel ellipse shadow (game draws it under actors; used by mockups)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    p = im.load()
    for y in range(h):
        for x in range(w):
            if ((x + 0.5 - w / 2) / (w / 2)) ** 2 + ((y + 0.5 - h / 2) / (h / 2)) ** 2 <= 1.0:
                p[x, y] = (col[0], col[1], col[2], alpha)
    return im
