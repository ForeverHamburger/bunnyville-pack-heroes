#!/usr/bin/env python3
"""v4 calibration: Bunny Knight 128x128 (render + 4x preview next to the v3 sprite)."""
import os
import sys
import math
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from engine import Canvas  # noqa: E402
from palette import R, ramp, hx  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/v4_calib"
os.makedirs(OUT, exist_ok=True)


def pose(frame):
    """Shared hero kinematics. frame: 0 idle,1 idle-breathe/blink,2/3/4 run,5 strike."""
    p = dict(dx=0.0, dy=0.0, lf=0.0, rf=0.0, sway=0.0, wrot=0.0, blink=False, lean=0.0, squash=0.0)
    if frame == 1:
        p.update(dy=1.0, sway=1.5, blink=True, squash=1.0)
    elif frame == 2:
        p.update(dy=-3.0, lf=-5.0, rf=1.0, sway=-4.0, wrot=-0.12, lean=0.06)
    elif frame == 3:
        p.update(dy=0.0, lf=0.0, rf=0.0, sway=1.0, wrot=0.0, lean=0.04, squash=1.0)
    elif frame == 4:
        p.update(dy=-3.0, lf=1.0, rf=-5.0, sway=4.0, wrot=0.10, lean=0.06)
    elif frame == 5:
        p.update(dx=4.0, dy=-1.0, rf=-3.0, sway=-7.0, wrot=1.05, lean=0.10)
    return p


def bunny_knight(frame=0):
    cv = Canvas(128)
    P = pose(frame)
    cx = 62 + P["dx"]
    hy = 50 + P["dy"] + P["squash"] * 0.5      # head centre
    by = 92 + P["dy"] * 0.6 + P["squash"] * 0.5  # torso centre
    fy = 116                                    # feet baseline
    sw = P["sway"]
    fur, pink = R["fur_white"], R["ear_pink"]
    steel, gold, red, blue = R["steel"], R["gold"], R["cloth_red"], R["cloth_blue"]
    leather, wood = R["leather"], R["wood"]

    # --- back layer -------------------------------------------------------
    # cape flowing behind (flat cloth strip)
    cv.ribbon([(cx - 6, by - 12), (cx - 24 + sw, by - 2), (cx - 30 + sw * 1.4, by + 16)], [7, 10, 8], red, "cloth",
              flat=0.7, tex="cloth")
    # back ear (screen-left), leaning back
    ear_b = cv.ribbon([(cx - 10, hy - 14), (cx - 20 + sw * 0.3, hy - 32), (cx - 16 + sw * 0.5, hy - 46)], [6.5, 7.0, 4.0],
                      fur, "fur", tex="fur", seed=3, shade_bias=-0.06)
    cv.ribbon([(cx - 11, hy - 18), (cx - 18 + sw * 0.3, hy - 32), (cx - 15 + sw * 0.5, hy - 41)], [2.6, 3.2, 1.6],
              pink, "skin", clip=ear_b, keep_normal=True)
    # back boot
    cv.ellipsoid(cx - 9, fy - 4 + P["lf"], 8, 6.5, steel, "metal", pear=0.15)
    cv.box(cx - 9, fy + 1 + P["lf"], 8, 2, R["leather_dark"], "matte", rad=1.5, bevel=1.5)

    # --- torso -------------------------------------------------------------
    torso = cv.ellipsoid(cx + 1, by, 17, 16, steel, "metal", pear=0.18)
    # blue tabard (decal keeps the breastplate's 3D normals)
    cv.poly([(cx - 1, by - 13), (cx + 8, by - 13), (cx + 10, by + 16), (cx - 3, by + 16)], blue, "cloth", bevel=0,
            clip=torso, keep_normal=True)
    cv.poly([(cx + 2, by - 9), (cx + 4, by - 9), (cx + 5, by + 12), (cx + 1, by + 12)], R["gold"], "metal", bevel=0,
            clip=torso, keep_normal=True)
    # leather belt + gold buckle
    cv.box(cx + 1, by + 7, 18, 2.6, leather, "cloth", rad=1, bevel=0, clip=torso, keep_normal=True)
    cv.box(cx + 4, by + 7, 3.2, 3.2, gold, "metal", rad=1, bevel=1.5)
    # front boot
    cv.ellipsoid(cx + 10, fy - 4 + P["rf"], 8.5, 6.5, steel, "metal", pear=0.15)
    cv.box(cx + 10, fy + 1 + P["rf"], 8.5, 2, R["leather_dark"], "matte", rad=1.5, bevel=1.5)
    # pauldrons
    cv.ellipsoid(cx - 14, by - 11, 7.5, 6.5, gold, "metal", rot=-0.3)
    # scarf (neck wrap + trailing knot)
    cv.ribbon([(cx - 17, hy + 17), (cx, hy + 23), (cx + 17, hy + 17)], [5.5, 6.5, 5.5], red, "cloth", flat=0.3, tex="cloth")
    cv.ribbon([(cx + 10, hy + 21), (cx + 18, hy + 28), (cx + 21 + sw * 0.4, hy + 36)], [3.5, 3.2, 2.6], red, "cloth", flat=0.5)

    # --- head --------------------------------------------------------------
    head = cv.ellipsoid(cx + 1, hy, 24, 20.5, fur, "fur", pear=0.14, tex="fur", seed=1)
    # cheek fluff tufts (same part -> no inner line)
    cv.ellipsoid(cx - 21, hy + 11, 4, 3.5, fur, "fur", part=head, tex="fur", seed=5)
    cv.ellipsoid(cx + 23, hy + 11, 4, 3.5, fur, "fur", part=head, tex="fur", seed=6)
    # forehead fluff tuft
    cv.ribbon([(cx - 4, hy - 19), (cx + 1, hy - 24), (cx + 6, hy - 19)], [3, 3.5, 3], fur, "fur", part=head)
    # front ear (screen-right), perky with a soft bend
    ear_f = cv.ribbon([(cx + 9, hy - 15), (cx + 15 + sw * 0.3, hy - 34), (cx + 24 + sw * 0.5, hy - 46)], [7.0, 7.2, 4.2],
                      fur, "fur", tex="fur", seed=4)
    cv.ribbon([(cx + 10, hy - 19), (cx + 15 + sw * 0.3, hy - 33), (cx + 22 + sw * 0.5, hy - 42)], [2.8, 3.4, 1.6],
              pink, "skin", clip=ear_f, keep_normal=True)

    # face (3/4 to the right: eyes shifted right)
    ey = hy + 3
    cv.anime_eye(cx - 6, ey, 4, 6, R["sapphire"], outer=-1, closed=P["blink"])
    cv.anime_eye(cx + 13, ey, 4, 6, R["sapphire"], outer=1, closed=P["blink"])
    cv.tint(cx - 12, ey + 9, 4.5, 2.6, R["blush"][3], 0.55, part=head)
    cv.tint(cx + 20, ey + 9, 4.0, 2.6, R["blush"][3], 0.55, part=head)
    # tiny nose + :3 mouth
    cv.px(cx + 4, ey + 6, R["ear_pink"][2])
    cv.px(cx + 5, ey + 6, R["ear_pink"][2])
    for (mx, my) in ((cx + 2, ey + 9), (cx + 3, ey + 10), (cx + 4, ey + 9), (cx + 5, ey + 10), (cx + 6, ey + 9)):
        cv.px(mx, my, R["fur_white"][0])

    # --- shield arm (screen-left, held in front of body) -------------------
    sx, sy = cx - 18, by + 4
    shield = cv.ellipsoid(sx, sy, 12, 13, wood, "wood", bulge=0.55, tex="wood", seed=8)
    cv.ellipsoid(sx, sy, 12, 13, steel, "metal", bulge=0.55, clip=shield, keep_normal=True)  # steel rim
    cv.ellipsoid(sx, sy, 9.5, 10.5, wood, "wood", bulge=0.55, clip=shield, keep_normal=True, tex="wood", seed=8)
    cv.box(sx, sy, 2, 10, R["cloth_red"], "cloth", rad=1, bevel=0, clip=shield, keep_normal=True)
    cv.box(sx, sy, 10, 2, R["cloth_red"], "cloth", rad=1, bevel=0, clip=shield, keep_normal=True)
    cv.ellipsoid(sx, sy, 4, 4, gold, "metal")

    # --- sword arm (screen-right) -----------------------------------------
    hx_, hy_ = cx + 20, by + 2
    ang = -0.95 + P["wrot"]  # blade direction (radians, 0 = right)
    L = 46
    bx1, by1 = hx_ + math.cos(ang) * L, hy_ + math.sin(ang) * L
    # blade first (behind the fist), crossguard, grip, pommel
    cv.blade(hx_ + math.cos(ang) * 6, hy_ + math.sin(ang) * 6, bx1, by1, 4.2, ramp("#cfe6ff", contrast=1.2), "metal")
    gx, gy = hx_ + math.cos(ang) * 6, hy_ + math.sin(ang) * 6
    px_, py_ = -math.sin(ang), math.cos(ang)
    cv.capsule(gx - px_ * 8, gy - py_ * 8, gx + px_ * 8, gy + py_ * 8, 2.4, 2.4, gold, "metal")
    cv.ellipsoid(gx, gy, 2.5, 2.5, R["sapphire"], "gem")
    cv.capsule(hx_ - math.cos(ang) * 6, hy_ - math.sin(ang) * 6, hx_ + math.cos(ang) * 2, hy_ + math.sin(ang) * 2, 2, 2,
               R["leather_dark"], "cloth")
    cv.ellipsoid(hx_ - math.cos(ang) * 8, hy_ - math.sin(ang) * 8, 2.6, 2.6, gold, "metal")
    # paw gripping the hilt
    cv.ellipsoid(hx_, hy_, 6, 5.5, fur, "fur", tex="fur", seed=9)
    return cv.bake()


def main():
    frames = [bunny_knight(f) for f in range(6)]
    sheet = Image.new("RGBA", (128 * 6, 128), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 128, 0))
    sheet.save(os.path.join(OUT, "bunny_v4_frames.png"))
    # preview: old v3 vs new v4, on a mid-tone ground, 4x
    old = Image.open("/home/antigravity/PixelPackGodot/assets/sprites/heroes_anim.png").crop((0, 0, 128, 128))
    pv = Image.new("RGBA", (128 * 2 + 16, 128), (58, 92, 70, 255))
    pv.alpha_composite(old, (0, 0))
    pv.alpha_composite(frames[0], (128 + 16, 0))
    pv = pv.resize((pv.width * 4, pv.height * 4), Image.NEAREST)
    pv.save(os.path.join(OUT, "bunny_compare_4x.png"))
    s2 = Image.new("RGBA", sheet.size, (58, 92, 70, 255))
    s2.alpha_composite(sheet)
    s2.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(os.path.join(OUT, "bunny_frames_2x.png"))


if __name__ == "__main__":
    main()
