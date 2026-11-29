#!/usr/bin/env python3
"""
Bunnyville v4 pixel UI kit (100% pure code, zero AI images).

Outputs (default build/v4/ui/):
  * <name>.png              9-slice textures (1 px = 1 screen px)
  * ui_kit_atlas.png        all 9-slice textures packed (regions in ui_kit.json)
  * ui_kit.json             name -> file / region / texture margins / suggested content margins
  * icons.png + icons.json  engine-rendered icon atlas (24x24 + *_16 variants)
  * font_check.png          Fusion Pixel 12px rendered at 12 / 24 / 36 (fontmode '1', no AA)
  * mock_home_ui.png        540x960 transparent home overlay built only from kit parts
  * mock_battle_hud.png     540x960 transparent battle HUD overlay
  * review_4x.png           4x contact sheet

Visual language: warm wood + parchment + gold trim, light from top-left, 1px plum-ink outline
(palette INK #1c1220 family), 2-step bevels, hard pixels only (no blur, no AA, no alpha ramps).
Every colour comes from palette.ramp() tones [0 line, 1 deep, 2 shadow, 3 base, 4 lit, 5 highlight].
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from palette import R, ramp, mix, INK, WHITE, SPARK  # noqa: E402
from engine import Canvas  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "v4", "ui")
FONT_PATH = os.path.join(ROOT, "tools", "fusion_pixel_12px_full.otf")

# ---------------------------------------------------------------------------
# UI ramps (all from palette.ramp)
U = {
    "parch": ramp("#f7e8c6", contrast=0.6),
    "parch_deep": ramp("#e8d0a0", contrast=0.62),
    "gold": R["gold"],
    "wood": R["wood"],
    "wood_light": R["wood_light"],
    "bark": R["bark"],
    "wood_dark": ramp("#5c3b2c"),
    "night": ramp("#4a3d5e"),
    "green": R["leaf"],
    "goldbtn": ramp("#f2b338", contrast=1.05),
    "pink": R["cloth_pink"],
    "blue": R["cloth_blue"],
    "red": R["cloth_red"],
    "grey": ramp("#a49a9a", contrast=0.85, sat=0.6),
    "steel": R["steel"],
    "sapphire": R["sapphire"],
    "amethyst": R["amethyst"],
    "ruby": R["ruby"],
    "emerald": R["emerald"],
    "cream": R["fur_white"],
    "hp": ramp("#5fd65a"),
    "boss": ramp("#e8394f"),
    "time": ramp("#f6c445", contrast=1.05),
    "xp": ramp("#44a8f0"),
}
INK_C = INK
CREAM = U["cream"][5]
TXT_DARK = mix(U["wood_dark"][0], INK, 0.4)   # body text on parchment
TXT_SOFT = U["wood"][1]                        # secondary text on parchment


def line_of(rp, amt=0.6):
    """Coloured outline: ramp ink blended toward global plum INK (same rule as engine)."""
    return mix(rp[0], INK, amt)


# ---------------------------------------------------------------------------
# pixel shape helpers
_CORNER = {0: [], 1: [1], 2: [2, 1], 3: [3, 1, 1], 4: [4, 2, 1, 1], 5: [5, 3, 2, 1, 1], 6: [6, 4, 3, 2, 1, 1]}


def corner_profile(r):
    if r in _CORNER:
        return _CORNER[r]
    prof = []
    for i in range(r):
        yy = r - i - 0.5
        prof.append(int(round(r - math.sqrt(max(0.0, r * r - yy * yy)))))
    return prof


def inside(x, y, x0, y0, x1, y1, r):
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    prof = corner_profile(max(0, r))
    dy = min(y - y0, y1 - y)
    if dy < len(prof):
        ins = prof[dy]
        if x < x0 + ins or x > x1 - ins:
            return False
    return True


class P:
    """Tiny RGBA pixel painter."""

    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px_ = self.im.load()
        self.W, self.H = w, h

    def put(self, x, y, c, a=255):
        if 0 <= x < self.W and 0 <= y < self.H and c is not None:
            self.px_[x, y] = (c[0], c[1], c[2], a)

    def clear(self, x, y):
        if 0 <= x < self.W and 0 <= y < self.H:
            self.px_[x, y] = (0, 0, 0, 0)

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)

    def hline(self, x0, x1, y, c):
        self.rect(x0, y, x1, y, c)

    def vline(self, x, y0, y1, c):
        self.rect(x, y0, x, y1, c)

    def shape(self, x0, y0, x1, y1, r, spec, inset=0):
        """Fill a rounded-rect ring/area. spec: colour | (light,dark) | dict(t,l,b,r)."""
        a0, b0, a1, b1 = x0 + inset, y0 + inset, x1 - inset, y1 - inset
        rr = max(0, r - inset)
        for y in range(b0, b1 + 1):
            for x in range(a0, a1 + 1):
                if not inside(x, y, a0, b0, a1, b1, rr):
                    continue
                self.put(x, y, _side_col(spec, x - a0, y - b0, a1 - x, b1 - y))

    def frame(self, x0, y0, x1, y1, r, rings, fill=None):
        for k, spec in enumerate(rings):
            self.shape(x0, y0, x1, y1, r, spec, inset=k)
        if fill is not None:
            self.shape(x0, y0, x1, y1, r, fill, inset=len(rings))

    def paste(self, im, x, y):
        self.im.alpha_composite(im, (x, y))


def _side_col(spec, dl, dt, dr, db):
    if spec is None or (isinstance(spec, tuple) and len(spec) == 3 and isinstance(spec[0], int)):
        return spec
    if isinstance(spec, dict):
        m = min(dt, dl, db, dr)
        for k, d in (("t", dt), ("l", dl), ("b", db), ("r", dr)):
            if d == m:
                return spec[k]
    light, dark = spec
    return light if min(dt, dl) <= min(db, dr) else dark


def rivet(p, x, y, g=None):
    """2x2 gold rivet with highlight + shade pixel."""
    g = g or U["gold"]
    p.put(x, y, g[5])
    p.put(x + 1, y, g[4])
    p.put(x, y + 1, g[4])
    p.put(x + 1, y + 1, g[2])
    p.put(x + 2, y + 1, line_of(g, 0.3))
    p.put(x + 1, y + 2, line_of(g, 0.3))
    p.put(x + 2, y + 2, line_of(g, 0.3))


# ---------------------------------------------------------------------------
# 9-slice registry
KIT = {}


def register(name, im, margins, content=None, note=""):
    l, t, r, b = margins
    w, h = im.size
    assert l + r < w and t + b < h, (name, margins, im.size)
    KIT[name] = dict(im=im, margin=dict(left=l, top=t, right=r, bottom=b),
                     content=dict(zip(("left", "top", "right", "bottom"), content or (l, t, r, b))), note=note)


def nine(src, margins, w, h):
    """Python mirror of Godot StyleBoxTexture (AXIS_STRETCH_MODE_STRETCH, nearest)."""
    l, t, r, b = margins
    sw, sh = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs = [(0, l, 0, l), (l, sw - r, l, w - r), (sw - r, sw, w - r, w)]
    ys = [(0, t, 0, t), (t, sh - b, t, h - b), (sh - b, sh, h - b, h)]
    for (sx0, sx1, dx0, dx1) in xs:
        for (sy0, sy1, dy0, dy1) in ys:
            if sx1 <= sx0 or sy1 <= sy0 or dx1 <= dx0 or dy1 <= dy0:
                continue
            piece = src.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.NEAREST)
            out.alpha_composite(piece, (dx0, dy0))
    return out


def kit_draw(canvas, name, x, y, w, h):
    k = KIT[name]
    m = k["margin"]
    canvas.alpha_composite(nine(k["im"], (m["left"], m["top"], m["right"], m["bottom"]), w, h), (x, y))


# ---------------------------------------------------------------------------
# PANELS
def make_panel_parchment():
    W, H, D = 36, 40, 3
    p = P(W, H)
    g, pa, wd = U["gold"], U["parch"], U["wood"]
    # depth slab
    p.frame(0, D, W - 1, H - 1, 5, [line_of(g)], g[1])
    p.frame(0, 0, W - 1, H - 1 - D, 5, [
        line_of(g),
        {"t": g[5], "l": g[4], "b": g[2], "r": g[3]},
        {"t": g[4], "l": g[3], "b": g[3], "r": g[2]},
        line_of(wd, 0.35),
        {"t": pa[2], "l": pa[2], "b": pa[4], "r": pa[4]},
    ], pa[3])
    for (x, y) in ((3, 3), (W - 6, 3), (3, H - 7 - D), (W - 6, H - 7 - D)):
        rivet(p, x, y)
    register("panel_parchment", p.im, (11, 11, 11, 13), (12, 10, 12, 12), "main content panel (stage info, dialogs)")


def make_panel_wood():
    W, H, D = 36, 40, 3
    p = P(W, H)
    wl, wd, bk = U["wood_light"], U["wood"], U["wood_dark"]
    p.frame(0, D, W - 1, H - 1, 5, [line_of(wd)], wd[1])
    p.frame(0, 0, W - 1, H - 1 - D, 5, [
        line_of(wd),
        {"t": wl[5], "l": wl[4], "b": wd[2], "r": wd[2]},
        {"t": wl[4], "l": wl[3], "b": wd[3], "r": wd[2]},
        line_of(bk, 0.5),
        {"t": bk[1], "l": bk[1], "b": bk[3], "r": bk[3]},
    ], bk[2])
    # plank seam hints in the corner caps (never in stretched slices)
    for (x, y) in ((3, 3), (W - 6, 3), (3, H - 7 - D), (W - 6, H - 7 - D)):
        rivet(p, x, y, U["steel"])
    register("panel_wood", p.im, (11, 11, 11, 13), (12, 10, 12, 12), "dark wood plate (bottom nav, HUD sub-panels)")


def make_panel_hud():
    W, H, D = 36, 36, 2
    p = P(W, H)
    g, bk, wd = U["gold"], U["wood_dark"], U["wood"]
    p.frame(0, D, W - 1, H - 1, 4, [line_of(wd)], wd[1])
    p.frame(0, 0, W - 1, H - 1 - D, 4, [
        line_of(g),
        {"t": g[5], "l": g[4], "b": g[2], "r": g[3]},
        line_of(wd, 0.45),
        {"t": bk[4], "l": bk[3], "b": bk[1], "r": bk[1]},
    ], bk[2])
    for (x, y) in ((3, 3), (W - 6, 3), (3, H - 6 - D), (W - 6, H - 6 - D)):
        rivet(p, x, y)
    register("panel_hud", p.im, (9, 9, 9, 11), (10, 7, 10, 9), "top HUD bar (home + battle)")


def make_inset_well():
    W, H = 16, 16
    p = P(W, H)
    pd, pa = U["parch_deep"], U["parch"]
    p.frame(0, 0, W - 1, H - 1, 2, [
        {"t": pd[1], "l": pd[1], "b": pa[5], "r": pa[5]},
        {"t": pd[2], "l": pd[2], "b": pd[4], "r": pd[4]},
    ], pd[3])
    register("inset_well", p.im, (4, 4, 4, 4), (6, 4, 6, 4), "carved well inside parchment panels")


def make_inset_dark():
    W, H = 16, 16
    p = P(W, H)
    n, bk = U["night"], U["wood_dark"]
    p.frame(0, 0, W - 1, H - 1, 2, [
        {"t": line_of(bk, 0.7), "l": line_of(bk, 0.7), "b": bk[4], "r": bk[3]},
        {"t": n[1], "l": n[1], "b": n[3], "r": n[2]},
    ], n[2])
    register("inset_dark", p.im, (4, 4, 4, 4), (6, 4, 6, 4), "dark recessed well on wood/HUD")


def make_pill():
    W, H, D = 24, 24, 2
    p = P(W, H)
    pa, g = U["parch"], U["gold"]
    r = (H - D) // 2
    p.frame(0, D, W - 1, H - 1, r, [line_of(g)], g[2])
    p.frame(0, 0, W - 1, H - 1 - D, r, [
        line_of(g),
        {"t": pa[5], "l": pa[5], "b": pa[2], "r": pa[2]},
    ], pa[3])
    register("pill", p.im, (11, 10, 11, 12), (12, 4, 12, 6), "parchment capsule (chapter header, info pills)")


def make_pill_dark():
    W, H = 24, 22
    p = P(W, H)
    n, wd = U["night"], U["wood"]
    r = H // 2
    p.frame(0, 0, W - 1, H - 1, r, [
        {"t": line_of(wd), "l": line_of(wd), "b": line_of(wd), "r": line_of(wd)},
        {"t": n[1], "l": n[1], "b": n[3], "r": n[3]},
    ], n[2])
    register("pill_dark", p.im, (11, 10, 11, 10), (8, 3, 10, 3), "dark currency counter capsule on HUD")


def make_tag(name, rp):
    W, H = 16, 16
    p = P(W, H)
    p.frame(0, 0, W - 1, H - 1, 3, [
        line_of(rp),
        {"t": rp[5], "l": rp[4], "b": rp[2], "r": rp[2]},
    ], rp[3])
    p.put(2, 2, rp[5])
    register(name, p.im, (5, 5, 5, 5), (6, 2, 6, 2), "small label chip")


def make_tab(active):
    W, H = 32, 36
    p = P(W, H)
    pa, g, wd, bk = U["parch"], U["gold"], U["wood"], U["wood_dark"]
    if active:
        D = 3
        p.frame(0, D, W - 1, H - 1, 4, [line_of(g)], g[1])
        p.frame(0, 0, W - 1, H - 1 - D, 4, [
            line_of(g),
            {"t": g[5], "l": g[4], "b": g[2], "r": g[3]},
            {"t": pa[5], "l": pa[5], "b": pa[2], "r": pa[2]},
        ], pa[3])
        p.put(3, 3, SPARK)
        p.put(4, 3, pa[5])
        register("tab_active", p.im, (8, 8, 8, 10), (8, 6, 8, 9), "bottom nav selected tab")
    else:
        top = 2
        bkr = U["bark"]
        p.frame(0, top, W - 1, H - 1, 4, [
            line_of(bk, 0.7),
            {"t": bk[1], "l": bk[1], "b": bkr[3], "r": bkr[3]},
            {"t": bk[2], "l": bkr[2], "b": bkr[2], "r": bkr[2]},
        ], bkr[2])
        register("tab_idle", p.im, (8, 8, 8, 8), (8, 8, 8, 7), "bottom nav idle tab (recessed, 2px lower)")


def make_progress():
    n, wd = U["night"], U["wood"]
    for suffix, H in (("", 12), ("_lg", 18)):
        W = 16
        p = P(W, H)
        p.frame(0, 0, W - 1, H - 1, 2, [
            line_of(wd),
            {"t": n[0], "l": n[1], "b": n[3], "r": n[2]},
        ], n[1])
        register("progress_bg" + suffix, p.im, (4, 4, 4, 4), (2, 2, 2, 2), "bar trough (ProgressBar 'background')")
        for col in ("hp", "boss", "time", "xp"):
            rp = U[col]
            q = P(W, H)
            ih = H - 4
            rows = _bar_rows(rp, ih)
            for i, c in enumerate(rows):
                q.hline(2, W - 3, 2 + i, c)
            # bright leading edge + darker start cap
            for i in range(ih):
                q.put(W - 3, 2 + i, rp[5] if i < ih - 2 else rp[3])
                q.put(2, 2 + i, rows[i] if i == 0 else rp[2])
            register("progress_fill_%s%s" % (col, suffix), q.im, (4, 4, 4, 4), (0, 0, 0, 0),
                     "bar fill (same height as trough, 2px transparent pad)")


def _bar_rows(rp, ih):
    if ih <= 8:
        pat = [5, 4, 4, 3, 3, 3, 2, 2][:ih]
    else:
        pat = [5, 4, 4, 4] + [3] * (ih - 7) + [2, 2, 1]
    return [rp[t] for t in pat]


BTN_COLS = {"green": "green", "gold": "goldbtn", "pink": "pink", "blue": "blue", "red": "red"}


def _button(rp, state):
    """Chunky 4-tone button: t5 rim, t4 gloss band, t3 face, t2 bottom band, t1 lip (front side), plum outline.
    Pressed = whole face 2px lower (lip 5 -> 3), so total height never changes."""
    W, H, LIP = 32, 36, 5
    p = P(W, H)
    disabled = state == "disabled"
    if disabled:
        rp = U["grey"]
    shift = 2 if state == "pressed" else 0
    lip = LIP - shift
    face_bot = H - 1 - lip
    ol = line_of(rp, 0.7)
    # silhouette (outline + lip)
    p.frame(0, shift, W - 1, H - 1, 4, [ol], rp[1])
    # lip: lit left end (light from top-left)
    for y in range(face_bot + 1, H - 1):
        if inside(1, y, 1, shift + 1, W - 2, H - 2, 3):
            p.put(1, y, rp[2])
    up = 1 if state == "hover" else 0
    t5, t4, t3, t2 = rp[5], rp[min(5, 4 + up)], rp[min(5, 3 + up)], rp[2 + up]
    if disabled:
        t5, t4, t3, t2 = rp[4], rp[4], rp[3], rp[2]
    p.frame(1, shift + 1, W - 2, face_bot, 3, [
        {"t": t5, "l": t4, "b": t2, "r": t2},
        {"t": t4, "l": t3, "b": t2, "r": t3},
    ], t3)
    # gloss band in the top slice (fixed height, never stretched)
    fy0 = shift + 3
    for y in range(fy0, fy0 + 5):
        for x in range(3, W - 3):
            if inside(x, y, 3, shift + 3, W - 4, face_bot - 2, 1):
                p.put(x, y, t4)
    if not disabled:
        # specular dash (corner slice)
        p.put(3, shift + 2, SPARK)
        p.put(4, shift + 2, SPARK)
        p.put(5, shift + 2, rp[5])
        p.put(2, shift + 3, SPARK)
        p.put(2, shift + 4, rp[5])
    return p.im


def make_buttons():
    for name, key in BTN_COLS.items():
        for st in ("normal", "hover", "pressed", "disabled"):
            im = _button(U[key], st)
            content = (12, 6, 12, 11) if st != "pressed" else (12, 8, 12, 9)
            register("btn_%s_%s" % (name, st), im, (9, 12, 9, 12), content,
                     "button %s; pressed = face 2px lower (lip 5->3)" % st)


def make_card_frames():
    spec = {
        "common": (U["grey"], None),
        "rare": (U["sapphire"], U["ice"] if "ice" in U else R["ice"]),
        "epic": (U["amethyst"], R["flower_pink"]),
        "legend": (U["gold"], U["ruby"]),
    }
    for name, (rp, gem) in spec.items():
        W, H = 40, 56
        p = P(W, H)
        p.frame(0, 0, W - 1, H - 1, 4, [
            line_of(rp),
            {"t": rp[5], "l": rp[4], "b": rp[2], "r": rp[3]},
            {"t": rp[4], "l": rp[3], "b": rp[3], "r": rp[2]},
            {"t": rp[3], "l": rp[3], "b": rp[2], "r": rp[2]},
            line_of(rp, 0.8),
        ], None)
        # transparent window
        p.shape(0, 0, W - 1, H - 1, 4, (0, 0, 0), inset=5)
        for y in range(H):
            for x in range(W):
                if inside(x, y, 5, 5, W - 6, H - 6, 0):
                    p.clear(x, y)
        # corner ornaments
        for (cx, cy) in ((4, 4), (W - 5, 4), (4, H - 5), (W - 5, H - 5)):
            _corner_gem(p, cx, cy, rp, gem, name == "legend")
        register("card_%s" % name, p.im, (10, 10, 10, 10), (6, 6, 6, 6),
                 "card frame overlay (transparent centre, draw art underneath)")


def _corner_gem(p, cx, cy, rp, gem, big):
    ol = line_of(rp, 0.8)
    if gem is None:
        rivet(p, cx - 1, cy - 1, U["steel"])
        return
    r = 3 if big else 2
    for dy in range(-r - 1, r + 2):
        for dx in range(-r - 1, r + 2):
            d = abs(dx) + abs(dy)
            if d == r + 1:
                p.put(cx + dx, cy + dy, ol)
            elif d <= r:
                if dx + dy < -0:
                    c = gem[5] if d >= r - 1 and dx <= 0 and dy <= 0 else gem[4]
                elif dx + dy == 0:
                    c = gem[3]
                else:
                    c = gem[2]
                p.put(cx + dx, cy + dy, c)
    p.put(cx - 1, cy - 1, SPARK)


def make_tooltip():
    W, H = 24, 24
    p = P(W, H)
    n, g = U["night"], U["gold"]
    p.frame(0, 0, W - 1, H - 1, 3, [
        line_of(n),
        {"t": g[4], "l": g[3], "b": g[2], "r": g[2]},
        {"t": n[3], "l": n[3], "b": n[1], "r": n[1]},
    ], n[2])
    register("tooltip", p.im, (6, 6, 6, 6), (8, 5, 8, 5), "dark tooltip / toast")
    a = P(11, 7)
    for i in range(6):
        for x in range(i, 11 - i):
            a.put(x, i, line_of(n) if x in (i, 10 - i) else (g[2] if i == 0 else n[1]))
    a.put(5, 6, line_of(n))
    KIT_EXTRA["tooltip_arrow"] = a.im


KIT_EXTRA = {}


def make_minimap_frame():
    W, H = 32, 32
    p = P(W, H)
    wl, wd, g = U["wood_light"], U["wood"], U["gold"]
    p.frame(0, 0, W - 1, H - 1, 3, [
        line_of(wd),
        {"t": wl[5], "l": wl[4], "b": wd[2], "r": wd[2]},
        {"t": wl[4], "l": wl[3], "b": wd[3], "r": wd[2]},
        {"t": wd[2], "l": wd[2], "b": wl[3], "r": wl[3]},
        line_of(wd, 0.8),
    ], None)
    for y in range(H):
        for x in range(W):
            if inside(x, y, 5, 5, W - 6, H - 6, 0):
                p.clear(x, y)
    # gold corner brackets
    for (sx, sy) in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        ox = 1 if sx > 0 else W - 2
        oy = 1 if sy > 0 else H - 2
        for i in range(7):
            for (x, y) in ((ox + sx * i, oy), (ox, oy + sy * i)):
                p.put(x, y, g[4] if i < 6 else line_of(g))
            for (x, y) in ((ox + sx * i, oy + sy), (ox + sx, oy + sy * i)):
                if i < 5:
                    p.put(x, y, g[2])
        p.put(ox, oy, g[5])
    register("minimap_frame", p.im, (9, 9, 9, 9), (5, 5, 5, 5), "minimap overlay frame (transparent centre)")


# ---------------------------------------------------------------------------
# FONT
_fonts = {}


def font(size):
    if size not in _fonts:
        _fonts[size] = ImageFont.truetype(FONT_PATH, size)
    return _fonts[size]


def text_w(s, size=12):
    return int(round(font(size).getlength(s)))


def glyph_h(size=12):
    return 11 * size // 12


def text(canvas, x, y, s, size=12, col=CREAM, outline=INK, shadow=None, bold=False):
    """Draw crisp pixel text; (x, y) = top-left of the 11px (x size/12) CJK glyph box."""
    f = font(size)
    k = size // 12
    w = text_w(s, size) + 6
    h = size + 8
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.fontmode = "1"
    d.text((3, 3 - 3 * k), s, font=f, fill=255)
    mp = m.load()
    if bold:
        m2 = m.copy()
        m2p = m2.load()
        for yy in range(h):
            for xx in range(w - 1, 0, -1):
                if mp[xx - 1, yy]:
                    m2p[xx, yy] = 255
        m, mp = m2, m2p
    layer = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    lp = layer.load()

    def stamp(offs, c):
        for yy in range(h):
            for xx in range(w):
                if mp[xx, yy]:
                    for (ox, oy) in offs:
                        lp[xx + 1 + ox, yy + 1 + oy] = (c[0], c[1], c[2], 255)

    if shadow is not None:
        stamp([(dx, dy + 1) for dx in (-1, 0, 1) for dy in (-1, 0, 1)] if outline else [(0, 1)], shadow)
    if outline is not None:
        stamp([(dx, dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy], outline)
    stamp([(0, 0)], col)
    canvas.alpha_composite(layer, (x - 4, y - 4), )
    return text_w(s, size)


def text_c(canvas, cx, cy, s, size=12, **kw):
    """Centered text (cx, cy = centre of glyph box)."""
    w = text_w(s, size)
    return text(canvas, int(cx - w // 2), int(cy - glyph_h(size) // 2), s, size, **kw)


def make_font_check():
    W, H = 540, 260
    im = Image.new("RGBA", (W, H), U["parch"][3] + (255,))
    text(im, 8, 8, "12px 正文 · 第1章 晨曦空岛大冒险 战力 120 / 推荐 100 ▶◆★", 12, TXT_DARK, None)
    text(im, 8, 26, "12px 描边 · 金币 +1,250  魔晶 38  击破 27  巨型草芽史莱姆王", 12, CREAM, INK)
    text(im, 8, 44, "12px 仿粗 · 掉落预览: 金币丰收 · 露珠魔晶 · 萌芽史莱姆", 12, TXT_DARK, None, bold=True)
    text(im, 8, 66, "24px 标题 ★ 1-1 晨曦草地", 24, TXT_DARK, None)
    text(im, 8, 100, "24px ▶ 出发! 20秒爽刷", 24, CREAM, INK, shadow=U["green"][0])
    text(im, 8, 140, "36px 大标题 胜利!", 36, U["gold"][4], INK, shadow=U["gold"][0])
    bad = font(16)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((8, 196), "16px (避免) 非整数倍 → 笔画断裂", font=bad, fill=U["red"][2])
    d.text((8, 220), "18px (避免) 非整数倍 → 笔画断裂", font=font(18), fill=U["red"][2])
    return im


# ---------------------------------------------------------------------------
# ICONS (engine-rendered)
def puff(cv, mask, ramp_, mat="metal", part=None, bevel=3.0, dome=0.15, shade_bias=0.0, tex=None):
    """Pillow-bevel any pixel mask (set of (x, y)) into the G-buffer: normals from distance-to-edge."""
    pid = cv.part() if part is None else part
    INF = 99
    dist = {}
    for (x, y) in mask:
        edge = any((x + dx, y + dy) not in mask for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        dist[(x, y)] = 1 if edge else INF
    changed = True
    while changed:
        changed = False
        for (x, y), d in dist.items():
            if d == 1:
                continue
            best = min(dist.get((x + dx, y + dy), INF) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) + 1
            if best < d:
                dist[(x, y)] = best
                changed = True
    xs = [p[0] for p in mask]
    ys = [p[1] for p in mask]
    cx, cy = (min(xs) + max(xs)) / 2.0, (min(ys) + max(ys)) / 2.0
    hw, hh = max(1.0, (max(xs) - min(xs)) / 2.0), max(1.0, (max(ys) - min(ys)) / 2.0)
    for (x, y), d in dist.items():
        if d <= bevel:
            gx = dist.get((x + 1, y), 0) - dist.get((x - 1, y), 0)
            gy = dist.get((x, y + 1), 0) - dist.get((x, y - 1), 0)
            l = math.hypot(gx, gy) or 1.0
            s = 1.0 - (d - 1) / bevel
            nx, ny = -gx / l * s * 0.9, -gy / l * s * 0.9
        else:
            nx, ny = (x + 0.5 - cx) / hw * dome, (y + 0.5 - cy) / hh * dome
        ln = math.sqrt(nx * nx + ny * ny + 1.0)
        off = cv._tex_off(tex, x, y, 0) + shade_bias
        cv._write(x, y, ramp_, mat, (nx / ln, ny / ln, 1.0 / ln), off, pid, None)
    return pid


def poly_mask(pts, s=1.0):
    pts = [(x * s, y * s) for x, y in pts]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    out = set()
    n = len(pts)
    for y in range(int(min(ys)) - 1, int(max(ys)) + 2):
        for x in range(int(min(xs)) - 1, int(max(xs)) + 2):
            px, py = x + 0.5, y + 0.5
            inside_ = False
            j = n - 1
            for i in range(n):
                xi, yi = pts[i]
                xj, yj = pts[j]
                if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / ((yj - yi) or 1e-9) + xi:
                    inside_ = not inside_
                j = i
            if inside_:
                out.add((x, y))
    return out


def circle_mask(cx, cy, r):
    return {(x, y) for y in range(int(cy - r - 1), int(cy + r + 2)) for x in range(int(cx - r - 1), int(cx + r + 2))
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r}


def rect_mask(x0, y0, x1, y1):
    return {(x, y) for y in range(int(x0 * 0 + y0), int(y1) + 1) for x in range(int(x0), int(x1) + 1)}


def star_pts(cx, cy, ro, ri, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        a = rot + i * math.pi / n
        r = ro if i % 2 == 0 else ri
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def ic_coin(cv, s):
    k = s / 24.0
    G = U["gold"]
    p = cv.ellipsoid(12 * k, 12 * k, 9.6 * k, 9.6 * k, G, "metal", bulge=0.75)
    cv.ellipsoid(12 * k, 12 * k, 6.4 * k, 6.4 * k, G, "metal", clip=p, bulge=-0.5)
    if s >= 24:
        puff(cv, poly_mask(star_pts(12, 12.2, 4.6, 2.0)), G, "metal", part=None, bevel=1.5)
    else:
        cv.rectf(7, 5, 8, 10, G[5])
        cv.rectf(9, 6, 9, 10, G[2])


def ic_crystal(cv, s):
    k = s / 24.0
    B = U["sapphire"]
    pts = [(5, 9.5), (9, 4), (15, 4), (19, 9.5), (12, 21)]
    cv.poly([(x * k, y * k) for x, y in pts], B, "gem", facets=True)
    if s >= 24:
        cv.line(9, 6, 7, 9, B[5])
        cv.px(10, 5, SPARK)
        cv.px(17, 3, SPARK)
        cv.px(18, 2, B[5])
        cv.px(19, 3, B[5])
        cv.px(18, 4, B[5])
    else:
        cv.px(6, 4, SPARK)


def ic_sword(cv, s):
    k = s / 24.0
    st, g, lt = U["steel"], U["gold"], R["leather"]
    cv.blade(7.5 * k, 16.5 * k, 20.5 * k, 3.5 * k, 2.3 * k + 0.2, st, "metal", tip=0.25, fuller=s >= 24)
    cv.capsule(5 * k, 19 * k, 2.8 * k, 21.2 * k, 1.3 * k + 0.3, 1.3 * k + 0.3, lt, "cloth")
    cv.capsule(3.6 * k, 14 * k, 10 * k, 20.4 * k, 1.4 * k + 0.2, 1.4 * k + 0.2, g, "metal")
    cv.ellipsoid(2.6 * k + 0.2, 21.4 * k, 1.7 * k + 0.2, 1.7 * k + 0.2, g, "metal")


def ic_card_pack(cv, s):
    k = s / 24.0
    cr, pu, g = U["parch"], R["cloth_purple"], U["gold"]
    cv.box(8.5 * k, 12.5 * k, 5.2 * k, 7.2 * k, cr, "matte", rot=-0.30, rad=1.5 * k, bevel=1.5)
    p = cv.box(13.5 * k, 12.5 * k, 6.2 * k, 8.4 * k, pu, "cloth", rot=0.10, rad=1.6 * k, bevel=2.0 * k)
    cv.box(13.5 * k, 5.0 * k, 7.0 * k, 1.4 * k + 0.3, g, "metal", rot=0.10, clip=p, keep_normal=True, bevel=1)
    cv.box(13.5 * k, 20.0 * k, 7.0 * k, 1.4 * k + 0.3, g, "metal", rot=0.10, clip=p, keep_normal=True, bevel=1)
    if s >= 24:
        puff(cv, poly_mask(star_pts(13.6, 12.6, 4.2, 1.8, rot=-math.pi / 2 + 0.1)), g, "metal", bevel=1.5)
    else:
        cv.px(9, 8, g[5])
        cv.px(8, 8, g[4])
        cv.px(10, 8, g[4])
        cv.px(9, 7, g[4])
        cv.px(9, 9, g[3])


def ic_star(cv, s):
    k = s / 24.0
    puff(cv, poly_mask(star_pts(12, 12.8, 11.2, 4.8), k), U["gold"], "metal", bevel=3.0 * k + 0.4)
    if s >= 24:
        cv.px(9, 9, SPARK)
        cv.px(10, 8, SPARK)


def ic_heart(cv, s):
    k = s / 24.0
    m = set()
    for y in range(s):
        for x in range(s):
            u = (x + 0.5 - 12 * k) / (10.6 * k)
            v = -(y + 0.5 - 11.2 * k) / (10.6 * k)
            # classic implicit heart curve
            a = u * u + v * v - 0.42
            if a * a * a - u * u * v * v * v * 1.15 <= 0:
                m.add((x, y))
    puff(cv, m, U["ruby"], "jelly", bevel=3.2 * k + 0.4)
    cv.px(round(6 * k), round(7 * k), SPARK)
    if s >= 24:
        cv.px(7, 6, SPARK)
        cv.px(6, 8, U["ruby"][5])


def _speaker(cv, k):
    m = rect_mask(round(3 * k), round(9 * k), round(7 * k), round(15 * k))
    m |= poly_mask([(6, 9), (13, 3.5), (13, 20.5), (6, 15)], k)
    puff(cv, m, U["cream"], "matte", bevel=2.0)


def ic_sound_on(cv, s):
    k = s / 24.0
    _speaker(cv, k)
    w = U["gold"]
    cv.ribbon([(15.5 * k, 8.5 * k), (18 * k, 12 * k), (15.5 * k, 15.5 * k)], [0.9 * k + 0.25], w, "metal", flat=0.6)
    if s >= 24:
        cv.ribbon([(18.5 * k, 5.5 * k), (22.5 * k, 12 * k), (18.5 * k, 18.5 * k)], [0.9 * k + 0.25], w, "metal", flat=0.6)


def ic_sound_off(cv, s):
    k = s / 24.0
    _speaker(cv, k)
    r = U["red"]
    a, b = (15.5 * k, 8 * k), (21.5 * k, 16 * k)
    cv.capsule(a[0], a[1], b[0], b[1], 1.0 * k + 0.25, 1.0 * k + 0.25, r, "cloth")
    cv.capsule(a[0], b[1], b[0], a[1], 1.0 * k + 0.25, 1.0 * k + 0.25, r, "cloth")


def ic_clock(cv, s):
    k = s / 24.0
    g = U["gold"]
    cv.ellipsoid(12 * k, 2.6 * k + 0.4, 2.2 * k + 0.3, 1.6 * k + 0.3, g, "metal")
    cv.ellipsoid(12 * k, 13 * k, 9.6 * k, 9.6 * k, g, "metal", bulge=0.8)
    cv.ellipsoid(12 * k, 13 * k, 7.0 * k, 7.0 * k, U["cream"], "matte", bulge=-0.4)
    c = (int(12 * k), int(13 * k))
    ink = mix(U["wood_dark"][0], INK, 0.5)
    cv.line(c[0], c[1], c[0], c[1] - round(5 * k), ink)
    cv.line(c[0], c[1], c[0] + round(3.5 * k), c[1], ink)
    cv.px(c[0], c[1], U["red"][3])


def ic_skull(cv, s):
    k = s / 24.0
    bone = U["cream"]
    p = cv.ellipsoid(12 * k, 10.5 * k, 8.8 * k, 8.2 * k, bone, "matte", bulge=0.9)
    cv.box(12 * k, 17.5 * k, 5.2 * k, 3.4 * k, bone, "matte", part=p, rad=1.5 * k, bevel=1.5)
    ink = INK
    cv.ovalf(8.2 * k, 11.5 * k, 2.4 * k, 2.6 * k, ink)
    cv.ovalf(15.8 * k, 11.5 * k, 2.4 * k, 2.6 * k, ink)
    cv.px(12 * k, 15 * k, ink)
    if s >= 24:
        cv.px(7, 10, U["red"][4])
        cv.px(15, 10, U["red"][4])
        for x in (10, 12, 14):
            cv.line(x, 18, x, 20, bone[1])
    else:
        cv.px(8, 13, bone[1])


def ic_crown(cv, s):
    k = s / 24.0
    g = U["gold"]
    for (x, y) in ((3, 6.2), (12, 3.4), (21, 6.2)):
        cv.ellipsoid(x * k, y * k, 1.7 * k + 0.3, 1.7 * k + 0.3, g, "metal")
    m = poly_mask([(2.5, 7.5), (8, 13), (12, 5), (16, 13), (21.5, 7.5), (20, 20), (4, 20)], k)
    p = puff(cv, m, g, "metal", bevel=2.2 * k + 0.4)
    cv.box(12 * k, 18 * k, 8.5 * k, 2.0 * k, g, "metal", clip=p, shade_bias=-0.15, bevel=1)
    cv.ovalf(12 * k, 15 * k, 1.6 * k + 0.2, 1.6 * k + 0.2, U["ruby"][3])
    cv.px(round(11.5 * k), round(14.3 * k), SPARK)
    if s >= 24:
        cv.px(7, 15, U["sapphire"][4])
        cv.px(17, 15, U["emerald"][4])


def ic_lock(cv, s):
    k = s / 24.0
    st, g = U["steel"], U["gold"]
    cv.ribbon([(7.5 * k, 12 * k), (7 * k, 2 * k), (17 * k, 2 * k), (16.5 * k, 12 * k)], [1.7 * k + 0.2], st, "metal")
    cv.box(12 * k, 15.5 * k, 8 * k, 6 * k, g, "metal", rad=2 * k, bevel=2.2 * k)
    cv.ovalf(12 * k, 14.5 * k, 1.5 * k, 1.5 * k, INK)
    cv.rectf(12 * k - 0.5, 15 * k, 12 * k, 18 * k, INK)


def ic_gift(cv, s):
    k = s / 24.0
    r, g = U["red"], U["gold"]
    cv.ellipsoid(8.6 * k, 5.5 * k, 3.4 * k, 2.4 * k, g, "metal", rot=0.5)
    cv.ellipsoid(15.4 * k, 5.5 * k, 3.4 * k, 2.4 * k, g, "metal", rot=-0.5)
    b = cv.box(12 * k, 16 * k, 8 * k, 5.6 * k, r, "cloth", rad=1.2, bevel=2)
    lid = cv.box(12 * k, 9.6 * k, 9.4 * k, 2.6 * k, r, "cloth", rad=1.2, bevel=1.6)
    for pid in (b, lid):
        cv.box(12 * k, 13 * k, 1.6 * k + 0.2, 10 * k, g, "metal", clip=pid, keep_normal=True)
    cv.ellipsoid(12 * k, 6.6 * k, 1.6 * k + 0.2, 1.4 * k + 0.2, g, "metal")


def ic_gear(cv, s):
    k = s / 24.0
    cx, cy = 12 * k, 12 * k
    m = set()
    for y in range(s):
        for x in range(s):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r = math.hypot(dx, dy)
            a = math.atan2(dy, dx)
            tooth = (math.cos(a * 8 + 0.4) > 0.25)
            ro = (10.4 if tooth else 7.8) * k
            if r <= ro and r >= 3.1 * k + 0.2:
                m.add((x, y))
    puff(cv, m, U["steel"], "metal", bevel=2.4 * k + 0.4)


def ic_arrow(cv, s):
    k = s / 24.0
    m = poly_mask([(2.5, 9), (12, 9), (12, 3.5), (21.5, 12), (12, 20.5), (12, 15), (2.5, 15)], k)
    puff(cv, m, U["green"], "cloth", bevel=2.4 * k + 0.4)


def ic_plus(cv, s):
    k = s / 24.0
    m = rect_mask(round(9 * k), round(3 * k), round(15 * k) - 1, round(21 * k) - 1)
    m |= rect_mask(round(3 * k), round(9 * k), round(21 * k) - 1, round(15 * k) - 1)
    puff(cv, m, U["green"], "cloth", bevel=2.4 * k + 0.4)


ICONS = [
    ("coin", ic_coin), ("crystal", ic_crystal), ("sword", ic_sword), ("card_pack", ic_card_pack),
    ("star", ic_star), ("heart", ic_heart), ("sound_on", ic_sound_on), ("sound_off", ic_sound_off),
    ("clock", ic_clock), ("skull", ic_skull), ("crown", ic_crown), ("lock", ic_lock),
    ("gift", ic_gift), ("gear", ic_gear), ("arrow", ic_arrow), ("plus", ic_plus),
]
ICON_IM = {}


def render_icon(fn, s):
    # draw on a 1px-padded canvas so the engine outline never clips
    cv = Canvas(s)
    fn(cv, s)
    return cv.bake(outline=True, inner_lines=True, cast_shadows=True, cleanup=True, outline_mix=0.75,
                   shadow_strength=0.22, line_drop=2)


def make_icons():
    cols = 8
    rows24 = (len(ICONS) + cols - 1) // cols
    W = cols * 24
    H = rows24 * 24 + rows24 * 16
    atlas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    meta = {}
    for i, (name, fn) in enumerate(ICONS):
        im24 = render_icon(fn, 24)
        im16 = render_icon(fn, 16)
        ICON_IM[name] = im24
        ICON_IM[name + "_16"] = im16
        x, y = (i % cols) * 24, (i // cols) * 24
        atlas.alpha_composite(im24, (x, y))
        meta[name] = [x, y, 24, 24]
        x2, y2 = (i % cols) * 16, rows24 * 24 + (i // cols) * 16
        atlas.alpha_composite(im16, (x2, y2))
        meta[name + "_16"] = [x2, y2, 16, 16]
    return atlas, meta


def icon(canvas, name, x, y):
    canvas.alpha_composite(ICON_IM[name], (int(x), int(y)))


# ---------------------------------------------------------------------------
# MOCKS
def btn(canvas, color, x, y, w, h, label=None, size=12, state="normal", icon_name=None, sub=None):
    name = "btn_%s_%s" % (color, state)
    kit_draw(canvas, name, x, y, w, h)
    rp = U["grey"] if state == "disabled" else U[BTN_COLS[color]]
    shift = 2 if state == "pressed" else 0
    face_h = h - 5
    cy = y + shift + face_h // 2
    if label is None:
        return
    gh = glyph_h(size)
    tw = text_w(label, size)
    sw = text_w(sub, 12) if sub else 0
    isz = 0
    if icon_name:
        isz = 16 if icon_name.endswith("_16") else 24
    gap = 6 if size >= 24 else 4
    col_w = max(tw, sw)
    total = col_w + (isz + gap if isz else 0)
    lx = x + (w - total) // 2
    block_h = gh + (5 + 11 if sub else 0)
    top = cy - block_h // 2
    if icon_name:
        icon(canvas, icon_name, lx, cy - isz // 2)
    tx = lx + (isz + gap if isz else 0)
    fg = CREAM if state != "disabled" else rp[5]
    text(canvas, tx, top, label, size, fg, INK, shadow=line_of(rp, 0.3) if size >= 24 else None)
    if sub:
        text(canvas, tx, top + gh + 5, sub, 12, line_of(rp, 0.25), None)


def counter_pill(canvas, x, y, w, ico, label, col=CREAM):
    kit_draw(canvas, "pill_dark", x, y, w, 22)
    icon(canvas, ico, x - 4, y - 1)
    text(canvas, x + 24, y + 6, label, 12, col, INK)


def mock_home():
    im = Image.new("RGBA", (540, 960), (0, 0, 0, 0))
    # --- top HUD (10,6 520x82) ---
    kit_draw(im, "panel_hud", 10, 6, 520, 82)
    counter_pill(im, 26, 15, 150, "coin", "50")
    counter_pill(im, 190, 15, 140, "crystal", "5")
    # chapter progress
    kit_draw(im, "inset_dark", 344, 14, 172, 24)
    text(im, 352, 21, "已完成", 12, U["parch"][4], INK)
    kit_draw(im, "progress_bg", 394, 20, 88, 12)
    kit_draw(im, "progress_fill_time", 394, 20, 30, 12)
    text(im, 488, 21, "0局", 12, CREAM, INK)
    # second row: small buttons
    btn(im, "green", 22, 46, 108, 32, "音效:开", 12, icon_name="sound_on_16")
    btn(im, "gold", 138, 46, 282, 32, "试玩补给 +500G / +60晶", 12, icon_name="gift_16")
    btn(im, "red", 428, 46, 90, 32, "重置", 12)
    # --- chapter pill (20,96 500x36) ---
    kit_draw(im, "pill", 20, 96, 500, 36)
    icon(im, "crown", 30, 100)
    text(im, 58, 107, "第1章 · 晨曦空岛大冒险", 12, TXT_DARK, None, bold=True)
    kit_draw(im, "inset_well", 352, 102, 154, 22)
    icon(im, "heart_16", 360, 105)
    text(im, 380, 108, "出战 1 / 6 伙伴", 12, U["green"][1], None)
    # --- stage deck (16,512 508x198) ---
    kit_draw(im, "panel_parchment", 16, 512, 508, 198)
    text(im, 34, 527, "★ 1-1 晨曦草地", 24, TXT_DARK, None)
    kit_draw(im, "tag_green", 226, 529, 46, 18)
    text_c(im, 249, 538, "推荐", 12, col=CREAM, outline=line_of(U["green"]))
    pw = text_w("战力 79 / 推荐 100", 12)
    icon(im, "sword_16", 504 - pw - 20, 529)
    text(im, 504 - pw, 532, "战力 79 / 推荐 100", 12, U["red"][1], None, bold=False)
    kit_draw(im, "inset_well", 32, 556, 476, 50)
    text(im, 44, 565, "掉落预览: 金币丰收 · 露珠魔晶 · 萌芽史莱姆", 12, TXT_SOFT, None)
    text(im, 44, 584, "首领预告: 萌芽史莱姆王 (连击高额金币)", 12, TXT_SOFT, None)
    stats = [("clock_16", "时长 20秒"), ("sword_16", "伤害 1.00x"), ("arrow_16", "攻速 1.00x"),
             ("star_16", "暴击 12%"), ("crown_16", "最高 0G"), ("card_pack_16", "拆包 0次")]
    for i, (ic, s) in enumerate(stats):
        cx, cy = 32 + (i % 3) * 161, 614 + (i // 3) * 42
        kit_draw(im, "inset_well", cx, cy, 154, 36)
        tw = text_w(s) + 20
        x0 = cx + (154 - tw) // 2
        icon(im, ic, x0, cy + 10)
        text(im, x0 + 20, cy + 13, s, 12, TXT_DARK, None)
    # --- CTA (18,720 504x72) ---
    btn(im, "green", 18, 720, 504, 72, "出发! 20秒晨曦草地爽刷", 24, icon_name="arrow")
    # --- secondary (18,802 / 276,802 246x56) ---
    btn(im, "gold", 18, 802, 246, 56, "撕卡包", 24, icon_name="card_pack", sub="金币够啦!")
    btn(im, "pink", 276, 802, 246, 56, "点星盘", 24, icon_name="star", sub="魔晶够啦!")
    # --- bottom nav (10,872 520x82) ---
    kit_draw(im, "panel_wood", 10, 872, 520, 82)
    tabs = [("sword", "冒险"), ("card_pack", "卡包"), ("star", "星盘"), ("heart", "伙伴")]
    for i, (ic, lbl) in enumerate(tabs):
        tx, ty = 22 + i * 125, 883
        act = i == 0
        kit_draw(im, "tab_active" if act else "tab_idle", tx, ty, 119, 60)
        oy = 0 if act else 2
        tw = text_w(lbl) + 28
        x0 = tx + (119 - tw) // 2
        icon(im, ic, x0, ty + 16 + oy)
        text(im, x0 + 28, ty + 23 + oy, lbl, 12, TXT_DARK if act else U["parch"][3], None if act else INK,
             bold=act)
        if i in (1, 2):
            _notify_dot(im, tx + 104, ty + 3 + oy)
    return im


def _notify_dot(im, x, y):
    p = P(10, 10)
    rp = U["red"]
    p.frame(0, 0, 9, 9, 3, [line_of(rp), {"t": rp[5], "l": rp[4], "b": rp[2], "r": rp[2]}], rp[3])
    p.put(3, 2, SPARK)
    im.alpha_composite(p.im, (x, y))


def mock_battle():
    im = Image.new("RGBA", (540, 960), (0, 0, 0, 0))
    kit_draw(im, "panel_hud", 10, 8, 520, 84)
    counter_pill(im, 26, 18, 118, "coin", "+3")
    counter_pill(im, 26, 50, 118, "crystal", "+0")
    # timer
    text_c(im, 270, 32, "15.1s", 24, col=CREAM, outline=INK, shadow=U["wood_dark"][0])
    icon(im, "clock_16", 182, 56)
    kit_draw(im, "progress_bg", 200, 58, 162, 12)
    kit_draw(im, "progress_fill_time", 200, 58, 120, 12)
    # stage + kills
    sname = "晨曦草地"
    sw = text_w(sname) + 20
    kit_draw(im, "inset_dark", 512 - sw - 14, 16, sw + 12, 24)
    icon(im, "star_16", 512 - sw - 8, 20)
    text(im, 512 - sw + 12, 23, sname, 12, U["parch"][4], INK)
    kit_draw(im, "inset_dark", 412, 48, 100, 26)
    icon(im, "skull", 410, 49)
    text(im, 438, 56, "击破", 12, U["parch"][4], INK)
    text(im, 472, 56, "27", 12, U["gold"][4], INK)
    # boss bar panel (12,100 398x58)
    kit_draw(im, "panel_wood", 12, 100, 398, 60)
    icon(im, "crown", 24, 110)
    text(im, 52, 115, "巨型草芽史莱姆王", 12, U["gold"][5], INK, bold=True)
    kit_draw(im, "tag_red", 340, 110, 58, 18)
    text_c(im, 369, 119, "BOSS", 12, col=CREAM, outline=line_of(U["red"]))
    kit_draw(im, "progress_bg_lg", 24, 132, 374, 18)
    kit_draw(im, "progress_fill_boss_lg", 24, 132, 262, 18)
    text_c(im, 211, 141, "7,420 / 10,600", 12, col=CREAM, outline=INK)
    # minimap (418,100 112x112) + name tag
    kit_draw(im, "minimap_frame", 418, 100, 112, 112)
    kit_draw(im, "tag_gold", 432, 206, 84, 18)
    text_c(im, 474, 215, "晨曦草地", 12, col=CREAM, outline=line_of(U["goldbtn"]))
    # bottom hint bar (0,924 540x36)
    kit_draw(im, "panel_hud", 4, 922, 532, 34)
    text_c(im, 270, 938, "拖动轮盘 / WASD 走位 · 踩风环加速 · 迎战大王", 12, col=U["parch"][4], outline=INK)
    return im


# ---------------------------------------------------------------------------
# ATLAS + JSON + REVIEW
def pack_atlas(items, width=256, pad=2):
    x = y = shelf = 0
    pos = {}
    for name, im in sorted(items, key=lambda t: -t[1].size[1]):
        w, h = im.size
        if x + w > width:
            x, y, shelf = 0, y + shelf + pad, 0
        pos[name] = (x, y)
        x += w + pad
        shelf = max(shelf, h)
    H = y + shelf
    atlas = Image.new("RGBA", (width, H), (0, 0, 0, 0))
    for name, im in items:
        atlas.alpha_composite(im, pos[name])
    return atlas, pos


def contact_sheet(icon_atlas):
    bg = (0x3a, 0x5c, 0x46, 255)
    names = list(KIT.keys())
    cell_w = 44 * 4
    cols = 6
    tiles = []
    for n in names:
        im = KIT[n]["im"]
        tiles.append((n, im.resize((im.size[0] * 4, im.size[1] * 4), Image.NEAREST)))
    rows = (len(tiles) + cols - 1) // cols
    cell_h = 60 * 4 + 20
    W = cols * cell_w + 20
    ia = icon_atlas.resize((icon_atlas.size[0] * 4, icon_atlas.size[1] * 4), Image.NEAREST)
    H = rows * cell_h + ia.size[1] + 40
    sheet = Image.new("RGBA", (W, H), bg)
    for i, (n, t) in enumerate(tiles):
        x, y = 10 + (i % cols) * cell_w, 10 + (i // cols) * cell_h
        sheet.alpha_composite(t, (x, y + 16))
        text(sheet, x, y + 2, n, 12, CREAM, INK)
    sheet.alpha_composite(ia, (10, rows * cell_h + 20))
    return sheet


def main():
    os.makedirs(OUT, exist_ok=True)
    make_panel_parchment()
    make_panel_wood()
    make_panel_hud()
    make_inset_well()
    make_inset_dark()
    make_pill()
    make_pill_dark()
    for nm, key in (("tag_green", "green"), ("tag_blue", "blue"), ("tag_pink", "pink"), ("tag_gold", "goldbtn"),
                    ("tag_red", "red")):
        make_tag(nm, U[key])
    make_tab(True)
    make_tab(False)
    make_progress()
    make_buttons()
    make_card_frames()
    make_tooltip()
    make_minimap_frame()

    atlas, pos = pack_atlas([(n, k["im"]) for n, k in KIT.items()] + list(KIT_EXTRA.items()))
    atlas.save(os.path.join(OUT, "ui_kit_atlas.png"))
    meta = {"atlas": "ui_kit_atlas.png", "pixel_scale": 1, "stretch": "AXIS_STRETCH_MODE_STRETCH", "items": {}}
    for n, k in KIT.items():
        k["im"].save(os.path.join(OUT, n + ".png"))
        w, h = k["im"].size
        meta["items"][n] = {"file": n + ".png", "region": [pos[n][0], pos[n][1], w, h],
                            "texture_margin": k["margin"], "content_margin": k["content"], "note": k["note"]}
    for n, im in KIT_EXTRA.items():
        im.save(os.path.join(OUT, n + ".png"))
        meta["items"][n] = {"file": n + ".png", "region": [pos[n][0], pos[n][1], im.size[0], im.size[1]],
                            "note": "plain sprite (not 9-slice)"}
    meta["alias"] = {"tag": "tag_green", "progress_fill": "progress_fill_hp"}
    meta["fonts"] = {"file": "tools/fusion_pixel_12px_full.otf", "crisp_sizes": [12, 24, 36],
                     "body": 12, "small": 12, "title": 24, "headline": 36}
    with open(os.path.join(OUT, "ui_kit.json"), "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)

    icons_atlas, icons_meta = make_icons()
    icons_atlas.save(os.path.join(OUT, "icons.png"))
    with open(os.path.join(OUT, "icons.json"), "w") as f:
        json.dump({"atlas": "icons.png", "icons": icons_meta}, f, indent=1)

    make_font_check().save(os.path.join(OUT, "font_check.png"))
    mock_home().save(os.path.join(OUT, "mock_home_ui.png"))
    mock_battle().save(os.path.join(OUT, "mock_battle_hud.png"))
    contact_sheet(icons_atlas).save(os.path.join(OUT, "review_4x.png"))
    print("kit items:", len(KIT), "icons:", len(icons_meta), "->", OUT)


if __name__ == "__main__":
    main()
