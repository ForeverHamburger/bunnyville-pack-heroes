#!/usr/bin/env python3
"""
v4 overall look-dev mockup compositor (pure code, exact 1x game pixels).

Assembles the staged v4 outputs (build/v4/**) into:
  * mock_battle.png  540x960  - battle screen: map + y-sorted actors w/ contact shadows + VFX + HUD
  * mock_home.png    540x960  - home screen: village diorama + hero squad + UI kit
  * mock_compare.png          - Before (live v3 QA screenshots) vs After (v4) + full cast lineup
Every element is pasted at integer positions with 1:1 scale (the lineup strip adds an explicit 2x zoom).
"""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/antigravity/PixelPackGodot"
V4 = os.path.join(ROOT, "build/v4")
FONT = os.path.join(ROOT, "tools/fusion_pixel_12px_full.otf")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(V4, "mockup")
QA = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/42156ff5-ba75-48a1-a3b8-7db306fa298f/scratch"
os.makedirs(OUT, exist_ok=True)


def load(path, fallback=None):
    for p in (path, fallback):
        if p and os.path.exists(p):
            return Image.open(p).convert("RGBA")
    return None


def font(sz):
    return ImageFont.truetype(FONT, sz)


def text(img, xy, s, sz=12, col=(255, 251, 239), shadow=(28, 18, 32), anchor="la"):
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    f = font(sz)
    if shadow:
        d.text((xy[0] + 1, xy[1] + 1), s, font=f, fill=shadow, anchor=anchor)
    d.text(xy, s, font=f, fill=col, anchor=anchor)


def shadow_ellipse(img, cx, by, w, h=None, col=(22, 30, 26), alpha=92):
    h = h or max(4, w // 3)
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    p = lay.load()
    x0, y0 = int(cx - w / 2), int(by - h / 2)
    for y in range(h):
        for x in range(w):
            if ((x + 0.5 - w / 2) / (w / 2)) ** 2 + ((y + 0.5 - h / 2) / (h / 2)) ** 2 <= 1.0:
                X, Y = x0 + x, y0 + y
                if 0 <= X < img.width and 0 <= Y < img.height:
                    p[X, Y] = (col[0], col[1], col[2], alpha)
    img.alpha_composite(lay)


def frame(sheet, col, row, w, h):
    return sheet.crop((col * w, row * h, col * w + w, row * h + h))


def flip(im):
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def vfx_frame(key, idx):
    man = json.load(open(os.path.join(V4, "vfx/vfx_baked/manifest.json"))) if os.path.exists(
        os.path.join(V4, "vfx/vfx_baked/manifest.json")) else json.load(open(os.path.join(ROOT, "assets/vfx_baked/manifest.json")))
    info = man[key]
    fn = key.replace("/", "__") + ".png"
    sheet = load(os.path.join(V4, "vfx/vfx_baked", fn), os.path.join(ROOT, "assets/vfx_baked", fn))
    c, r = idx % info["cols"], idx // info["cols"]
    return frame(sheet, c, r, info["w"], info["h"]), (int(info["ox"]), int(info["oy"]))


# ---------------------------------------------------------------------------
def battle_mock():
    heroes = load(os.path.join(V4, "heroes/heroes_anim.png"), os.path.join(ROOT, "assets/sprites/heroes_anim.png"))
    mons = load(os.path.join(V4, "monsters/enemies_anim.png"), os.path.join(ROOT, "assets/sprites/enemies_anim.png"))
    boss = load(os.path.join(V4, "monsters/boss_slime_king.png"), os.path.join(ROOT, "assets/sprites/boss_slime_king.png"))
    base = load(os.path.join(V4, "env/map_0_view.png"))
    if base is None:
        base = Image.new("RGBA", (540, 960), (58, 92, 70, 255))
    img = base.copy()

    # actors: (kind, sheet col, frame row, centre x, baseline y, flip)
    actors = [
        ("boss", 0, 1, 280, 300, True),
        ("hero", 0, 5, 262, 560, False),   # bunny knight striking
        ("hero", 2, 2, 186, 610, False),   # fox ranger squad mate running
        ("hero", 1, 0, 344, 618, True),    # owl mage
        ("mon", 0, 0, 120, 470, False),
        ("mon", 0, 2, 418, 452, True),
        ("mon", 1, 1, 448, 560, True),
        ("mon", 2, 1, 96, 360, False),
        ("mon", 3, 0, 96, 700, False),
        ("mon", 4, 2, 440, 720, True),
        ("mon", 5, 1, 430, 380, True),
        ("mon", 0, 3, 300, 452, True),
    ]
    actors.sort(key=lambda a: a[4])
    # shadows first
    for kind, c, r, x, by, fl in actors:
        w = 132 if kind == "boss" else (54 if kind == "hero" else 50)
        if kind == "mon" and c == 2:
            shadow_ellipse(img, x, by + 18, 34, 10)
            continue
        shadow_ellipse(img, x, by, w)
    for kind, c, r, x, by, fl in actors:
        if kind == "boss":
            spr = frame(boss, r, 0, 160, 160)
            pos = (x - 80, by - 150)
        elif kind == "hero":
            spr = frame(heroes, c, r, 128, 128)
            pos = (x - 64, by - 118)
        else:
            spr = frame(mons, c, r, 128, 128)
            pos = (x - 64, by - 118)
        if fl:
            spr = flip(spr)
        img.alpha_composite(spr, pos)
    # VFX (1x)
    for key, idx, at in (("melee/sword-slash", 6, (300, 520)), ("impacts/hit-spark", 4, (300, 440)),
                         ("impacts/crit-hit", 5, (420, 520)), ("pickups/collect-burst", 6, (150, 640))):
        try:
            f, (ox, oy) = vfx_frame(key, idx)
            img.alpha_composite(f, (at[0] - ox, at[1] - oy))
        except Exception as e:  # noqa
            print("vfx skip", key, e)
    hud = load(os.path.join(V4, "ui/mock_battle_hud.png"))
    if hud is not None:
        img.alpha_composite(hud)
    img.save(os.path.join(OUT, "mock_battle.png"))
    return img


def home_mock():
    heroes = load(os.path.join(V4, "heroes/heroes_anim.png"), os.path.join(ROOT, "assets/sprites/heroes_anim.png"))
    img = Image.new("RGBA", (540, 960), (34, 24, 30, 255))
    dio = load(os.path.join(V4, "env/home_diorama.png"))
    if dio is not None:
        img.alpha_composite(dio, (0, 0))
    # hero squad on the podium (lower-middle of the diorama)
    for i, (hid, x, by) in enumerate(((2, 170, 420), (0, 270, 440), (1, 370, 420))):
        shadow_ellipse(img, x, by, 54)
        img.alpha_composite(frame(heroes, hid, 0, 128, 128), (x - 64, by - 118))
    ui = load(os.path.join(V4, "ui/mock_home_ui.png"))
    if ui is not None:
        img.alpha_composite(ui)
    img.save(os.path.join(OUT, "mock_home.png"))
    return img


def lineup():
    heroes = load(os.path.join(V4, "heroes/heroes_anim.png"), os.path.join(ROOT, "assets/sprites/heroes_anim.png"))
    mons = load(os.path.join(V4, "monsters/enemies_anim.png"), os.path.join(ROOT, "assets/sprites/enemies_anim.png"))
    boss = load(os.path.join(V4, "monsters/boss_slime_king.png"), os.path.join(ROOT, "assets/sprites/boss_slime_king.png"))
    W = 6 * 128 + 6 * 128 + 160 + 40
    strip = Image.new("RGBA", (W, 170), (40, 56, 50, 255))
    for i in range(6):
        strip.alpha_composite(frame(heroes, i, 0, 128, 128), (i * 128, 30))
    for i in range(6):
        strip.alpha_composite(flip(frame(mons, i, 0, 128, 128)), (6 * 128 + 20 + i * 128, 30))
    strip.alpha_composite(flip(frame(boss, 0, 0, 160, 160)), (12 * 128 + 40, 6))
    return strip


def compare(battle, home):
    b_home = load(os.path.join(QA, "qa_1_home.png"))
    b_battle = load(os.path.join(QA, "qa_3_boss.png"))
    gap, head = 24, 64
    lu = lineup()
    lu2 = lu.resize((lu.width, lu.height), Image.NEAREST)
    W = 4 * 540 + 5 * gap
    H = head + 960 + 70 + lu2.height + 40
    sheet = Image.new("RGBA", (W, H), (22, 18, 28, 255))
    text(sheet, (gap, 18), "\u5154\u6751\u5361\u5305\u82f1\u96c4 v4 \u00b7 \u5168\u7f8e\u672f\u91cd\u505a\u5bf9\u7167\uff08100% \u7eaf\u4ee3\u7801 \u00b7 1:1 \u5b9e\u673a\u50cf\u7d20\uff09", 24, (255, 214, 92))
    panels = [("\u65e7\u7248 \u00b7 \u9996\u9875", b_home), ("v4 \u00b7 \u9996\u9875", home), ("\u65e7\u7248 \u00b7 \u6218\u6597", b_battle), ("v4 \u00b7 \u6218\u6597", battle)]
    for i, (lbl, im) in enumerate(panels):
        x = gap + i * (540 + gap)
        if im is not None:
            sheet.alpha_composite(im.resize((540, 960), Image.NEAREST) if im.size != (540, 960) else im, (x, head))
        col = (150, 140, 160) if "\u65e7" in lbl else (120, 240, 170)
        text(sheet, (x, head + 960 + 14), lbl, 24, col)
    y = head + 960 + 70
    text(sheet, (gap, y - 4), "\u5168\u5458\u9635\u5bb9\uff08128\u00d7128 \u82f1\u96c4 / \u602a\u7269 + 160\u00d7160 Boss\uff0c1:1\uff09", 12, (220, 210, 230))
    sheet.alpha_composite(lu2, (gap, y + 14))
    sheet.save(os.path.join(OUT, "mock_compare.png"))


if __name__ == "__main__":
    b = battle_mock()
    h = home_mock()
    compare(b, h)
    print("ok", OUT)
