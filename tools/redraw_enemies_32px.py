#!/usr/bin/env python3
"""
Ground-up 32x32 Soul Knight Prequel Pixel-Art Monsters & Slime King!
Generates:
  - assets/sprites/enemies_atlas.png (768x128: 6 x 128x128 = 4x Nearest of 32x32)
  - assets/sprites/enemies_anim.png  (768x512: 6 cols x 4 rows x 128x128)
Columns:
  0: Sprout Slime (草芽史莱姆 / also Giant Slime King with golden crown!)
  1: Toadstool Imp (蘑菇小怪)
  2: Twilight Bat (暮光蝙蝠)
  3: Mossy Golem (苔藓石魔)
  4: Acorn Knight (橡果骑士)
  5: Golden Mimic (眨眼宝箱怪)
Shared #2b1812 1px warm-cocoa outline + 3-tone cel shading matching redraw_heroes_32px.py!
"""
import math
from PIL import Image

OUT = "/home/antigravity/PixelPackGodot/assets/sprites"

def hc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

INK = hc("#2b1812")
WHT = hc("#fffef7")

def new_c():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))

def pset(px, x, y, c):
    if 0 <= x < 32 and 0 <= y < 32:
        px[x, y] = c

def rect(px, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            pset(px, x, y, c)

def ellipse_fill(px, cx, cy, rx, ry, c):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                pset(px, x, y, c)

def add_outline(im, outline_col=INK):
    src = im.copy()
    sp = src.load()
    dp = im.load()
    for y in range(32):
        for x in range(32):
            if sp[x, y][3] > 0:
                continue
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < 32 and sp[nx, ny][3] > 0:
                    dp[x, y] = outline_col
                    break

def draw_enemy_frame(e_idx, row):
    im = new_c()
    px = im.load()
    cx = 16

    # =========================================================================
    # 0: SPROUT SLIME (草芽史莱姆 — also Giant Slime King!)
    # =========================================================================
    if e_idx == 0:
        g_hi, g_mid, g_lo = hc("#9ef7b0"), hc("#42d68a"), hc("#1f9465")
        lf_hi, lf_mid = hc("#c8ff66"), hc("#55ba3f")
        chk = hc("#ff94b2")

        # 4-frame bouncy jelly squash-stretch cycle
        if row == 0:
            cy, rx, ry = 21, 9.2, 6.8
        elif row == 1:
            cy, rx, ry = 17, 7.6, 8.2
        elif row == 2:
            cy, rx, ry = 19, 8.2, 7.6
        else:
            cy, rx, ry = 22, 10.2, 5.6

        # Jelly dome body
        ellipse_fill(px, cx, cy, rx, ry, g_mid)
        rect(px, int(cx - rx + 1), int(cy + ry - 2), int(cx + rx - 1), int(cy + ry), g_lo)
        ellipse_fill(px, cx, cy + 2, rx - 1.4, ry - 2.0, g_mid)
        # Bottom shading crescent
        for x in range(int(cx - rx + 1), int(cx + rx)):
            pset(px, x, int(cy + ry - 1), g_lo)
            pset(px, x, int(cy + ry), g_lo)
        # Glossy jelly top highlight & specular bubble!
        ellipse_fill(px, cx - 2, cy - ry * 0.45, rx * 0.55, ry * 0.30, g_hi)
        rect(px, cx - 5, int(cy - ry + 2), cx - 3, int(cy - ry + 3), WHT)
        pset(px, cx - 6, int(cy - ry + 4), WHT)

        # Cute swaying leaf sprout on top!
        sy = int(cy - ry)
        sw = -1 if row == 1 else (1 if row == 3 else 0)
        rect(px, cx, sy - 3, cx, sy, lf_mid)
        rect(px, cx - 3 + sw, sy - 5, cx - 1 + sw, sy - 4, lf_hi)
        rect(px, cx + 1 + sw, sy - 6, cx + 4 + sw, sy - 4, lf_mid)
        pset(px, cx + 2 + sw, sy - 6, lf_hi)

        # Expressive cute slime face
        ey = int(cy)
        rect(px, cx - 4, ey - 1, cx - 3, ey + 1, INK)
        pset(px, cx - 4, ey - 1, WHT)
        rect(px, cx + 3, ey - 1, cx + 4, ey + 1, INK)
        pset(px, cx + 3, ey - 1, WHT)
        pset(px, cx - 6, ey + 1, chk)
        pset(px, cx + 6, ey + 1, chk)
        # Tiny smile
        pset(px, cx - 1, ey + 2, INK)
        pset(px, cx, ey + 2, INK)
        pset(px, cx + 1, ey + 2, INK)

    # =========================================================================
    # 1: TOADSTOOL IMP (蘑菇小怪)
    # =========================================================================
    elif e_idx == 1:
        cap_hi, cap_mid, cap_lo = hc("#ff6b6b"), hc("#db3545"), hc("#8f1c32")
        st_hi, st_mid, st_lo = hc("#fff7e0"), hc("#ecd6b0"), hc("#bfa17a")
        dy = -2 if row == 1 else (1 if row == 3 else 0)
        fl = -1 if row == 1 else (1 if row == 2 else 0)
        fr = 1 if row == 1 else (-1 if row == 2 else 0)

        # Little stubby mushroom feet
        by = 22 + dy
        rect(px, cx - 4, by + 5 + min(0, fl), cx - 2, by + 6 + min(0, fl), st_lo)
        rect(px, cx + 2, by + 5 + min(0, fr), cx + 4, by + 6 + min(0, fr), st_lo)

        # Plump cream mushroom stem body
        ellipse_fill(px, cx, by + 1, 5.4, 5.2, st_mid)
        ellipse_fill(px, cx - 1, by, 3.6, 3.4, st_hi)
        rect(px, cx - 4, by + 4, cx + 4, by + 5, st_lo)

        # Oversized Polka-Dot Scarlet Cap!
        cy = 13 + dy
        ellipse_fill(px, cx, cy, 10.6, 6.4, cap_mid)
        ellipse_fill(px, cx - 1, cy - 2, 7.6, 3.6, cap_hi)
        rect(px, cx - 9, cy + 4, cx + 9, cy + 5, cap_lo)
        # Big crisp cream polka dots
        rect(px, cx - 6, cy - 2, cx - 4, cy, WHT)
        rect(px, cx + 3, cy - 3, cx + 5, cy - 1, WHT)
        rect(px, cx - 1, cy - 5, cx + 1, cy - 4, WHT)
        pset(px, cx + 7, cy + 1, st_hi)
        pset(px, cx - 8, cy + 1, st_hi)

        # Cute determined eyes on stem
        rect(px, cx - 3, by, cx - 2, by + 1, INK)
        pset(px, cx - 3, by, WHT)
        rect(px, cx + 2, by, cx + 3, by + 1, INK)
        pset(px, cx + 2, by, WHT)
        pset(px, cx - 4, by + 2, hc("#ff94a8"))
        pset(px, cx + 4, by + 2, hc("#ff94a8"))

    # =========================================================================
    # 2: TWILIGHT BAT (暮光蝙蝠)
    # =========================================================================
    elif e_idx == 2:
        b_hi, b_mid, b_lo = hc("#b89eff"), hc("#7d5ce6"), hc("#4b2e9c")
        w_mid, w_lo = hc("#5a3ec2"), hc("#372178")
        gold = hc("#ffe55c")
        dy = -2 if row in (1, 2) else 1
        cy = 16 + dy

        # Crisp flapping pixel bat wings!
        if row == 0:  # level spread
            for k in range(8):
                rect(px, cx - 5 - k, cy - 3 + k // 3, cx - 5 - k, cy + 2 - k // 4, w_mid if k < 5 else w_lo)
                rect(px, cx + 5 + k, cy - 3 + k // 3, cx + 5 + k, cy + 2 - k // 4, w_mid if k < 5 else w_lo)
        elif row == 1:  # wings UP!
            for k in range(8):
                rect(px, cx - 5 - k, cy - 2 - k // 2, cx - 5 - k, cy + 1 - k // 3, w_mid if k < 5 else w_lo)
                rect(px, cx + 5 + k, cy - 2 - k // 2, cx + 5 + k, cy + 1 - k // 3, w_mid if k < 5 else w_lo)
        elif row == 2:  # wings DOWN!
            for k in range(8):
                rect(px, cx - 5 - k, cy - 1 + k // 2, cx - 5 - k, cy + 3 + k // 3, w_mid if k < 5 else w_lo)
                rect(px, cx + 5 + k, cy - 1 + k // 2, cx + 5 + k, cy + 3 + k // 3, w_mid if k < 5 else w_lo)
        else:  # mid-glide
            for k in range(7):
                rect(px, cx - 5 - k, cy - 2, cx - 5 - k, cy + 2, w_mid if k < 4 else w_lo)
                rect(px, cx + 5 + k, cy - 2, cx + 5 + k, cy + 2, w_mid if k < 4 else w_lo)

        # Round fluffy purple bat body + pointy ears
        ellipse_fill(px, cx, cy, 5.4, 5.2, b_mid)
        ellipse_fill(px, cx - 1, cy - 2, 3.6, 2.2, b_hi)
        rect(px, cx - 4, cy + 3, cx + 4, cy + 4, b_lo)
        # Pointed ears
        rect(px, cx - 5, cy - 7, cx - 3, cy - 4, b_mid)
        pset(px, cx - 4, cy - 6, hc("#ff9ec7"))
        rect(px, cx + 3, cy - 7, cx + 5, cy - 4, b_mid)
        pset(px, cx + 4, cy - 6, hc("#ff9ec7"))

        # Glowing golden bat eyes + tiny white fangs!
        rect(px, cx - 3, cy - 1, cx - 2, cy, gold)
        pset(px, cx - 3, cy - 1, WHT)
        rect(px, cx + 2, cy - 1, cx + 3, cy, gold)
        pset(px, cx + 2, cy - 1, WHT)
        rect(px, cx - 2, cy + 2, cx + 2, cy + 2, INK)
        pset(px, cx - 2, cy + 3, WHT)
        pset(px, cx + 2, cy + 3, WHT)

    # =========================================================================
    # 3: MOSSY GOLEM (苔藓石魔)
    # =========================================================================
    elif e_idx == 3:
        st_hi, st_mid, st_lo = hc("#c7d1d6"), hc("#8e9ba6"), hc("#5a6573")
        ms_hi, ms_mid, ms_lo = hc("#a8eb65"), hc("#58b349"), hc("#2d7335")
        rn_hi, rn_mid = hc("#e6fffb"), hc("#3df0c8")
        dy = -1 if row == 1 else (1 if row == 3 else 0)
        l_arm = -2 if row == 1 else (1 if row == 2 else 0)
        r_arm = 1 if row == 1 else (-2 if row == 2 else 0)

        by = 17 + dy
        # Heavy stone feet
        rect(px, cx - 6, by + 8, cx - 2, by + 11, st_lo)
        rect(px, cx + 2, by + 8, cx + 6, by + 11, st_lo)
        # Chunky granite torso
        rect(px, cx - 7, by - 6, cx + 7, by + 8, st_mid)
        rect(px, cx - 6, by - 6, cx + 4, by - 1, st_hi)
        rect(px, cx - 7, by + 5, cx + 7, by + 8, st_lo)
        # Cracks & bevel lines
        rect(px, cx - 1, by - 4, cx, by + 1, st_lo)
        # Heavy stone fists swinging on sides
        rect(px, cx - 12, by - 2 + l_arm, cx - 8, by + 6 + l_arm, st_mid)
        rect(px, cx - 12, by - 2 + l_arm, cx - 9, by + l_arm, st_hi)
        rect(px, cx - 12, by + 4 + l_arm, cx - 8, by + 6 + l_arm, st_lo)
        rect(px, cx + 8, by - 2 + r_arm, cx + 12, by + 6 + r_arm, st_mid)
        rect(px, cx + 8, by - 2 + r_arm, cx + 11, by + r_arm, st_hi)
        rect(px, cx + 8, by + 4 + r_arm, cx + 12, by + 6 + r_arm, st_lo)

        # Lush Moss Cap on top of Golem head & shoulders!
        rect(px, cx - 8, by - 9, cx + 8, by - 5, ms_mid)
        rect(px, cx - 7, by - 9, cx + 5, by - 7, ms_hi)
        rect(px, cx - 6, by - 5, cx - 4, by - 3, ms_lo)
        rect(px, cx + 3, by - 5, cx + 6, by - 4, ms_lo)
        pset(px, cx - 2, by - 8, hc("#ffe875"))

        # Glowing Mint Ancient Rune Eyes + Chest Core!
        rect(px, cx - 4, by - 3, cx - 2, by - 2, rn_mid)
        pset(px, cx - 4, by - 3, rn_hi)
        rect(px, cx + 2, by - 3, cx + 4, by - 2, rn_mid)
        pset(px, cx + 2, by - 3, rn_hi)
        # Chest rune core
        rect(px, cx - 2, by + 1, cx + 2, by + 4, rn_mid)
        rect(px, cx - 1, by + 2, cx + 1, by + 3, rn_hi)

    # =========================================================================
    # 4: ACORN KNIGHT (橡果骑士)
    # =========================================================================
    elif e_idx == 4:
        ac_hi, ac_mid, ac_lo = hc("#e6a25c"), hc("#ba7134"), hc("#7d421a")
        cp_hi, cp_mid, cp_lo = hc("#8c522d"), hc("#5e3319"), hc("#3d1f0e")
        lf = hc("#64c44b")
        sw_hi, sw_mid = hc("#fff7db"), hc("#c99d66")
        dy = -2 if row == 1 else (1 if row == 3 else 0)
        by = 20 + dy
        hy = 13 + dy

        # Feet
        rect(px, cx - 4, by + 6, cx - 2, by + 8, cp_lo)
        rect(px, cx + 2, by + 6, cx + 4, by + 8, cp_lo)

        # Armored acorn nut body
        ellipse_fill(px, cx, by, 6.2, 6.0, ac_mid)
        ellipse_fill(px, cx - 1, by - 2, 4.2, 3.2, ac_hi)
        rect(px, cx - 5, by + 4, cx + 5, by + 5, ac_lo)

        # Textured Acorn Cap Helmet + Stem + Green Leaf!
        ellipse_fill(px, cx, hy - 1, 7.6, 5.2, cp_mid)
        ellipse_fill(px, cx - 1, hy - 3, 5.4, 2.8, cp_hi)
        rect(px, cx - 7, hy + 2, cx + 7, hy + 3, cp_lo)
        # Crosshatch cap pattern
        for kx in range(-5, 6, 3):
            pset(px, cx + kx, hy - 2, cp_lo)
            pset(px, cx + kx + 1, hy, cp_hi)
        # Acorn stem + tiny leaf
        rect(px, cx - 1, hy - 8, cx + 1, hy - 6, cp_mid)
        rect(px, cx + 2, hy - 8, cx + 4, hy - 7, lf)

        # Determined Knight Eyes peeking under helmet brim!
        rect(px, cx - 4, hy + 4, cx + 4, hy + 6, INK)
        rect(px, cx - 3, hy + 4, cx - 2, hy + 5, hc("#ffe866"))
        rect(px, cx + 2, hy + 4, cx + 3, hy + 5, hc("#ffe866"))

        # Tiny Wood Buckler (left) + Oak Spear (right)
        ellipse_fill(px, cx - 7, by + 1, 3.0, 3.4, cp_hi)
        pset(px, cx - 7, by + 1, hc("#ffd84d"))
        sx = cx + 8 + (1 if row == 2 else 0)
        rect(px, sx, by - 7, sx + 1, by + 6, cp_hi)
        rect(px, sx - 1, by - 10, sx + 2, by - 7, sw_mid)
        pset(px, sx, by - 10, sw_hi)

    # =========================================================================
    # 5: GOLDEN MIMIC (眨眼宝箱怪)
    # =========================================================================
    else:
        wd_hi, wd_mid, wd_lo = hc("#cf8342"), hc("#995324"), hc("#613012")
        gd_hi, gd_mid, gd_lo = hc("#fff28c"), hc("#f0b129"), hc("#b06c10")
        tng = hc("#ff5c8a")
        dy = -2 if row == 1 else (0 if row in (0, 2) else 1)
        mouth_open = 4 if row in (1, 2) else 1
        by = 20 + dy

        # Base wooden chest box
        rect(px, cx - 9, by - 2, cx + 9, by + 7, wd_mid)
        rect(px, cx - 8, by - 2, cx + 8, by + 1, wd_hi)
        rect(px, cx - 9, by + 5, cx + 9, by + 7, wd_lo)
        # Gold vertical corner straps & bottom trim
        rect(px, cx - 9, by - 2, cx - 7, by + 7, gd_mid)
        rect(px, cx + 7, by - 2, cx + 9, by + 7, gd_mid)
        rect(px, cx - 9, by + 6, cx + 9, by + 7, gd_lo)
        pset(px, cx - 8, by - 1, gd_hi)
        pset(px, cx + 8, by - 1, gd_hi)

        # Chomp Mouth Gap (with teeth, playful tongue & sparkling coins!)
        my = by - 2 - mouth_open
        rect(px, cx - 8, my, cx + 8, by - 2, INK)
        if mouth_open >= 3:
            # Cute pixel teeth + pink tongue!
            for tx in [-6, -2, 2, 6]:
                pset(px, cx + tx, my + 1, WHT)
                pset(px, cx + tx, by - 3, WHT)
            rect(px, cx - 3, by - 4, cx + 2, by - 2, tng)
            pset(px, cx - 1, by - 3, hc("#ffa8c2"))
            # Gleaming gold coins inside!
            pset(px, cx - 5, by - 3, gd_hi)
            pset(px, cx + 5, by - 3, gd_hi)

        # Hinged Arched Chest Lid
        ly = my - 6
        rect(px, cx - 9, ly, cx + 9, my - 1, wd_mid)
        rect(px, cx - 8, ly - 1, cx + 8, ly + 1, wd_hi)
        # Gold bands on lid
        rect(px, cx - 9, ly, cx - 7, my - 1, gd_mid)
        rect(px, cx + 7, ly, cx + 9, my - 1, gd_mid)
        rect(px, cx - 9, ly, cx + 9, ly, gd_hi)
        # Central golden lock clasp
        rect(px, cx - 2, by - 3, cx + 2, by + 1, gd_mid)
        rect(px, cx - 1, by - 2, cx + 1, by, gd_hi)
        pset(px, cx, by - 1, INK)

        # Winking mischievous golden eyes on the lid!
        if row == 3:
            rect(px, cx - 5, ly + 3, cx - 3, ly + 3, gd_hi)
            rect(px, cx + 3, ly + 3, cx + 5, ly + 3, gd_hi)
        else:
            rect(px, cx - 5, ly + 2, cx - 3, ly + 4, INK)
            rect(px, cx - 4, ly + 2, cx - 3, ly + 3, gd_hi)
            pset(px, cx - 4, ly + 2, WHT)
            rect(px, cx + 3, ly + 2, cx + 5, ly + 4, INK)
            rect(px, cx + 3, ly + 2, cx + 4, ly + 3, gd_hi)
            pset(px, cx + 3, ly + 2, WHT)

    add_outline(im, INK)
    return im

atlas = Image.new("RGBA", (768, 128), (0, 0, 0, 0))
anim = Image.new("RGBA", (768, 512), (0, 0, 0, 0))

for e_idx in range(6):
    for row in range(4):
        f32 = draw_enemy_frame(e_idx, row)
        f128 = f32.resize((128, 128), Image.NEAREST)
        anim.paste(f128, (e_idx * 128, row * 128))
        if row == 0:
            atlas.paste(f128, (e_idx * 128, 0))

atlas.save(f"{OUT}/enemies_atlas.png")
anim.save(f"{OUT}/enemies_anim.png")
print("Generated ground-up 32x32 Soul Knight Prequel enemies_atlas.png & enemies_anim.png!")
