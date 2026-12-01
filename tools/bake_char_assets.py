#!/usr/bin/env python3
"""
Bake hand-crafted 24x32 true-keyframe pixel characters, living town NPCs,
critters, animated moonlit forest enemies, and crisp crescent slash VFX.

Strictly adheres to docs/VISUAL_BIBLE.md:
- 2.2-2.3 heads tall (24x32 canvas, ~27-29px tall), 1x2px eyes + 1px blush
- ZERO #000000 pure black outlines (warm #3A3530 / cool #1F2233 + Sel-out)
- Genuine per-frame keyframe poses (stepping legs, cloak wave, blinking, lunging slash)
"""

import math
import os
from PIL import Image
from bake_env_assets import Canvas, PAL, hx, OUT_SPR

# Character-specific palette extensions (low-sat, hue-shifted, ZERO #000000)
CPAL = {
    "skin_sh": hx("#C99A7E"),
    "skin_0": hx("#E6C2A3"),
    "skin_hi": hx("#F2D8BE"),
    "blush": hx("#D99184"),
    "eye": hx("#362820"),
    "hair_dk": hx("#252D46"),
    "hair_0": hx("#394668"),
    "hair_1": hx("#51628C"),
    "cloak_dk": hx("#7A2E27"),
    "cloak_0": hx("#B24637"),
    "cloak_1": hx("#D1614E"),
    "tunic_sh": hx("#A69E8E"),
    "tunic_0": hx("#CEC7B6"),
    "tunic_hi": hx("#DFD9C9"),
    "boot_dk": hx("#3B2D26"),
    "boot_0": hx("#574236"),
    "steel_dk": hx("#6A7A94"),
    "steel_0": hx("#A6B8CC"),
    "steel_hi": hx("#E8F4FA"),
    # NPC clothes
    "npc_blue_dk": hx("#32455E"),
    "npc_blue_0": hx("#4C6687"),
    "npc_blue_1": hx("#6784A6"),
    "npc_ochre_dk": hx("#785532"),
    "npc_ochre_0": hx("#A87A45"),
    "npc_ochre_1": hx("#CCA062"),
    "npc_green_dk": hx("#354F44"),
    "npc_green_0": hx("#4D6E5C"),
    "npc_green_1": hx("#6B8F78"),
    # Enemies
    "shroom_dk": hx("#32574C"),
    "shroom_0": hx("#487A68"),
    "shroom_1": hx("#6BA389"),
    "gel_dk": hx("#4E888C"),
    "gel_0": hx("#77B8B8"),
    "gel_1": hx("#B3E3DC"),
    "imp_dk": hx("#2B2A42"),
    "imp_0": hx("#423F5E"),
    "imp_1": hx("#5E5A80"),
}


def outline_cell(sheet: Canvas, ox: int, oy: int, cw: int, ch: int, dark_col, top_col):
    """Apply crisp 1px Sel-out outline strictly inside a single sprite cell."""
    sub = sheet.img.crop((ox, oy, ox + cw, oy + ch))
    src = sub.load()
    for y in range(ch):
        for x in range(cw):
            if src[x, y][3] == 0:
                hd = y + 1 < ch and src[x, y + 1][3] > 180
                hu = y - 1 >= 0 and src[x, y - 1][3] > 180
                hl = x - 1 >= 0 and src[x - 1, y][3] > 180
                hr = x + 1 < cw and src[x + 1, y][3] > 180
                if hd or hu or hl or hr:
                    col = top_col if (hd and not hu) else dark_col
                    sheet.px[ox + x, oy + y] = col


def draw_hero_head(c: Canvas, cx: int, ty: int, facing: str = "down", blink: bool = False):
    """Draw 11px-tall rounded chibi head (2.25 heads tall proportion) with 1x2px pixel eyes."""
    if facing == "up":
        # Rounded crown + deep indigo tousled hair back
        c.rect(cx - 4, ty, 8, 2, CPAL["hair_1"])
        c.rect(cx - 5, ty + 2, 10, 7, CPAL["hair_0"])
        c.rect(cx - 4, ty + 8, 8, 2, CPAL["hair_dk"])
        c.rect(cx - 2, ty - 1, 4, 1, CPAL["hair_1"])
        c.p(cx + 4, ty + 3, CPAL["hair_1"])
        return

    if facing == "side":
        # Rounded crown + windswept back hair lock
        c.rect(cx - 4, ty, 7, 2, CPAL["hair_1"])
        c.rect(cx - 5, ty + 2, 9, 7, CPAL["hair_0"])
        c.rect(cx - 6, ty + 4, 2, 4, CPAL["hair_dk"])
        c.p(cx - 7, ty + 6, CPAL["hair_dk"])
        c.rect(cx - 2, ty - 1, 4, 1, CPAL["hair_1"])
        # Rounded cheek profile on right
        c.rect(cx - 1, ty + 4, 6, 5, CPAL["skin_0"])
        c.rect(cx, ty + 9, 4, 1, CPAL["skin_sh"])
        c.rect(cx + 3, ty + 4, 2, 4, CPAL["skin_hi"])
        # Soft bangs
        c.rect(cx - 1, ty + 3, 5, 2, CPAL["hair_0"])
        c.p(cx + 2, ty + 5, CPAL["hair_dk"])
        if not blink:
            c.rect(cx + 3, ty + 6, 1, 2, CPAL["eye"])
        else:
            c.hline(cx + 2, ty + 7, 2, CPAL["eye"])
        c.p(cx + 2, ty + 8, CPAL["blush"])
        return

    # Facing down (rounded crown, soft chin, lively tousled hair)
    c.rect(cx - 4, ty, 8, 2, CPAL["hair_1"])
    c.rect(cx - 5, ty + 2, 10, 6, CPAL["hair_0"])
    c.rect(cx - 2, ty - 1, 4, 1, CPAL["hair_1"])
    c.p(cx + 4, ty + 2, CPAL["hair_1"])
    # Face with tapered chin (1px shaved on bottom corners)
    c.rect(cx - 4, ty + 4, 8, 5, CPAL["skin_0"])
    c.rect(cx - 3, ty + 5, 6, 4, CPAL["skin_hi"])
    c.hline(cx - 3, ty + 9, 6, CPAL["skin_sh"])
    # Tousled front bangs
    c.rect(cx - 4, ty + 3, 8, 2, CPAL["hair_0"])
    c.p(cx - 2, ty + 5, CPAL["hair_0"])
    c.p(cx + 1, ty + 5, CPAL["hair_dk"])
    # Side hair locks framing cheeks
    c.rect(cx - 5, ty + 4, 1, 4, CPAL["hair_dk"])
    c.rect(cx + 4, ty + 4, 1, 4, CPAL["hair_dk"])
    # Crisp 1x2px eyes + 1px soft rose blush
    if not blink:
        c.rect(cx - 2, ty + 6, 1, 2, CPAL["eye"])
        c.rect(cx + 2, ty + 6, 1, 2, CPAL["eye"])
    else:
        c.hline(cx - 3, ty + 7, 2, CPAL["eye"])
        c.hline(cx + 1, ty + 7, 2, CPAL["eye"])
    c.p(cx - 3, ty + 8, CPAL["blush"])
    c.p(cx + 3, ty + 8, CPAL["blush"])


def bake_hero_sheet():
    """
    144x192 (6 cols x 6 rows of 24x32 cells):
    Row 0: idle_down (4f)
    Row 1: walk_side (6f, facing right)
    Row 2: walk_down (6f)
    Row 3: walk_up   (6f)
    Row 4: attack_side (4f, facing right)
    Row 5: hurt (2f)
    """
    c = Canvas(144, 192)

    def draw_ground_shadow(ox, oy, w=10):
        c.ellipse(ox + 12, oy + 29, w * 0.5, 2.0, hx("#1F2233", 105))

    # --- ROW 0: idle_down (4 frames: subtle breathing + frame 3 blink) ---
    for f in range(4):
        ox, oy = f * 24, 0
        bob = 1 if f in (1, 2) else 0
        draw_ground_shadow(ox, oy)
        # Boots
        c.rect(ox + 8, oy + 25, 3, 4, CPAL["boot_0"])
        c.rect(ox + 13, oy + 25, 3, 4, CPAL["boot_0"])
        c.hline(ox + 8, oy + 28, 3, CPAL["boot_dk"])
        c.hline(ox + 13, oy + 28, 3, CPAL["boot_dk"])
        # Traveler tunic + belt
        c.rect(ox + 8, oy + 17 + bob, 8, 8, CPAL["tunic_0"])
        c.rect(ox + 9, oy + 17 + bob, 6, 5, CPAL["tunic_hi"])
        c.hline(ox + 8, oy + 22 + bob, 8, CPAL["boot_0"])
        c.p(ox + 11, oy + 22 + bob, PAL["amb_2"])  # belt buckle
        # Iconic warm terracotta-red short cloak draped over shoulders
        c.rect(ox + 6, oy + 15 + bob, 12, 5, CPAL["cloak_0"])
        c.rect(ox + 7, oy + 15 + bob, 10, 2, CPAL["cloak_1"])
        c.rect(ox + 6, oy + 19 + bob, 3, 4, CPAL["cloak_dk"])
        c.rect(ox + 15, oy + 19 + bob, 3, 4, CPAL["cloak_dk"])
        # Mithril sword pommel peeking on right hip
        c.line(ox + 16, oy + 21 + bob, ox + 19, oy + 24 + bob, CPAL["steel_0"])
        c.p(ox + 16, oy + 20 + bob, PAL["amb_2"])
        # Head
        draw_hero_head(c, ox + 12, oy + 5 + bob, "down", blink=(f == 3))
        outline_cell(c, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # --- ROW 1: walk_side (6 frames: genuine alternating leg stride + fluttering cloak!) ---
    stride_l = [-3, -2, 0, 3, 2, 0]
    stride_r = [3, 2, 0, -3, -2, 0]
    bob_seq = [0, -1, 0, 0, -1, 0]
    cloak_wave = [-2, -3, -1, -2, -3, -1]
    for f in range(6):
        ox, oy = f * 24, 32
        bob = bob_seq[f]
        draw_ground_shadow(ox, oy, 11)
        # Back leg (darker)
        blx = ox + 11 + stride_l[f]
        c.rect(blx, oy + 24, 3, 5, CPAL["boot_dk"])
        # Front leg
        flx = ox + 11 + stride_r[f]
        c.rect(flx, oy + 24 + (0 if stride_r[f] == 0 else -1), 3, 5, CPAL["boot_0"])
        # Trailing fluttering red cloak behind torso
        cw = cloak_wave[f]
        c.rect(ox + 5 + cw // 2, oy + 16 + bob, 7, 6, CPAL["cloak_dk"])
        c.rect(ox + 6 + cw // 2, oy + 15 + bob, 8, 5, CPAL["cloak_0"])
        c.rect(ox + 7, oy + 15 + bob, 7, 2, CPAL["cloak_1"])
        # Tunic torso
        c.rect(ox + 9, oy + 17 + bob, 6, 8, CPAL["tunic_0"])
        c.rect(ox + 11, oy + 17 + bob, 4, 5, CPAL["tunic_hi"])
        c.hline(ox + 9, oy + 22 + bob, 6, CPAL["boot_0"])
        # Swinging front arm holding mithril sword at ready angle
        arm_dx = 1 if f in (0, 1) else (-1 if f in (3, 4) else 0)
        c.rect(ox + 12 + arm_dx, oy + 19 + bob, 3, 4, CPAL["skin_0"])
        c.line(ox + 14 + arm_dx, oy + 21 + bob, ox + 19 + arm_dx, oy + 18 + bob, CPAL["steel_hi"])
        c.line(ox + 14 + arm_dx, oy + 22 + bob, ox + 19 + arm_dx, oy + 19 + bob, CPAL["steel_0"])
        c.p(ox + 13 + arm_dx, oy + 21 + bob, PAL["amb_2"])
        # Head (side profile)
        draw_hero_head(c, ox + 12, oy + 5 + bob, "side")
        outline_cell(c, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # --- ROW 2: walk_down (6 frames: genuine alternating stepping feet!) ---
    l_foot_y = [24, 23, 25, 25, 25, 25]
    r_foot_y = [25, 25, 25, 24, 23, 25]
    for f in range(6):
        ox, oy = f * 24, 64
        bob = -1 if f in (1, 4) else 0
        draw_ground_shadow(ox, oy)
        c.rect(ox + 8, oy + l_foot_y[f], 3, 4, CPAL["boot_0"])
        c.rect(ox + 13, oy + r_foot_y[f], 3, 4, CPAL["boot_0"])
        c.rect(ox + 8, oy + 17 + bob, 8, 8, CPAL["tunic_0"])
        c.rect(ox + 9, oy + 17 + bob, 6, 5, CPAL["tunic_hi"])
        c.hline(ox + 8, oy + 22 + bob, 8, CPAL["boot_0"])
        # Swaying cloak sides
        sway = -1 if f in (0, 1) else (1 if f in (3, 4) else 0)
        c.rect(ox + 6 + sway, oy + 15 + bob, 12, 5, CPAL["cloak_0"])
        c.rect(ox + 7 + sway, oy + 15 + bob, 10, 2, CPAL["cloak_1"])
        c.rect(ox + 6 + sway, oy + 19 + bob, 3, 4, CPAL["cloak_dk"])
        c.rect(ox + 15 + sway, oy + 19 + bob, 3, 4, CPAL["cloak_dk"])
        draw_hero_head(c, ox + 12, oy + 5 + bob, "down")
        outline_cell(c, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # --- ROW 3: walk_up (6 frames: back view with rippling terracotta cloak!) ---
    for f in range(6):
        ox, oy = f * 24, 96
        bob = -1 if f in (1, 4) else 0
        draw_ground_shadow(ox, oy)
        c.rect(ox + 8, oy + l_foot_y[f], 3, 4, CPAL["boot_dk"])
        c.rect(ox + 13, oy + r_foot_y[f], 3, 4, CPAL["boot_dk"])
        # Full billowing back cloak
        sway = -1 if f in (0, 1) else (1 if f in (3, 4) else 0)
        c.rect(ox + 6, oy + 15 + bob, 12, 9, CPAL["cloak_0"])
        c.rect(ox + 7, oy + 15 + bob, 10, 4, CPAL["cloak_1"])
        c.rect(ox + 6 + sway, oy + 22 + bob, 12, 3, CPAL["cloak_dk"])
        # Sword scabbard diagonally across back
        c.line(ox + 8, oy + 15 + bob, ox + 15, oy + 24 + bob, CPAL["boot_dk"])
        c.p(ox + 8, oy + 14 + bob, PAL["amb_2"])
        draw_hero_head(c, ox + 12, oy + 5 + bob, "up")
        outline_cell(c, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # --- ROW 4: attack_side (4 frames: wind-up -> forward lunge -> follow-through -> recover) ---
    for f in range(4):
        ox, oy = f * 24, 128
        draw_ground_shadow(ox, oy, 13 if f in (1, 2) else 10)
        if f == 0:
            # Frame 0: Coiled wind-up leaning back, sword drawn behind shoulder
            c.rect(ox + 7, oy + 25, 3, 4, CPAL["boot_dk"])
            c.rect(ox + 12, oy + 25, 3, 4, CPAL["boot_0"])
            c.rect(ox + 8, oy + 17, 6, 8, CPAL["tunic_0"])
            c.rect(ox + 5, oy + 16, 8, 6, CPAL["cloak_0"])
            # Sword raised behind head
            c.line(ox + 7, oy + 15, ox + 2, oy + 9, CPAL["steel_hi"])
            c.line(ox + 8, oy + 16, ox + 3, oy + 10, CPAL["steel_0"])
            draw_hero_head(c, ox + 10, oy + 6, "side")
        elif f == 1:
            # Frame 1: Explosive forward lunge! Cape snapped back, sword thrust forward!
            c.rect(ox + 5, oy + 25, 4, 4, CPAL["boot_dk"])
            c.rect(ox + 14, oy + 25, 4, 4, CPAL["boot_0"])
            # Flying cloak snapping back
            c.rect(ox + 2, oy + 15, 10, 5, CPAL["cloak_0"])
            c.rect(ox + 3, oy + 14, 8, 2, CPAL["cloak_1"])
            c.rect(ox + 10, oy + 17, 7, 8, CPAL["tunic_hi"])
            # Extended forward mithril blade glowing bright!
            c.rect(ox + 16, oy + 18, 7, 2, PAL["cyan_hi"])
            c.hline(ox + 16, oy + 20, 7, PAL["cyan_0"])
            c.p(ox + 15, oy + 19, PAL["amb_2"])
            draw_hero_head(c, ox + 14, oy + 6, "side")
        elif f == 2:
            # Frame 2: Wide follow-through sweep
            c.rect(ox + 6, oy + 25, 3, 4, CPAL["boot_dk"])
            c.rect(ox + 14, oy + 25, 3, 4, CPAL["boot_0"])
            c.rect(ox + 3, oy + 16, 9, 5, CPAL["cloak_dk"])
            c.rect(ox + 5, oy + 15, 9, 5, CPAL["cloak_0"])
            c.rect(ox + 10, oy + 17, 6, 8, CPAL["tunic_0"])
            c.line(ox + 15, oy + 21, ox + 21, oy + 24, CPAL["steel_hi"])
            draw_hero_head(c, ox + 13, oy + 6, "side")
        else:
            # Frame 3: Clean recovery stance
            c.rect(ox + 8, oy + 25, 3, 4, CPAL["boot_dk"])
            c.rect(ox + 13, oy + 25, 3, 4, CPAL["boot_0"])
            c.rect(ox + 6, oy + 15, 8, 6, CPAL["cloak_0"])
            c.rect(ox + 9, oy + 17, 6, 8, CPAL["tunic_0"])
            c.line(ox + 14, oy + 20, ox + 19, oy + 17, CPAL["steel_0"])
            draw_hero_head(c, ox + 12, oy + 5, "side")
        outline_cell(c, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # --- ROW 5: hurt (2 frames: sharp recoil) ---
    for f in range(2):
        ox, oy = f * 24, 160
        dx = -2 if f == 0 else -1
        draw_ground_shadow(ox, oy)
        c.rect(ox + 9 + dx, oy + 25, 3, 4, CPAL["boot_0"])
        c.rect(ox + 14 + dx, oy + 25, 3, 4, CPAL["boot_0"])
        c.rect(ox + 8 + dx, oy + 17, 7, 8, CPAL["tunic_0"])
        c.rect(ox + 5 + dx, oy + 16, 10, 5, CPAL["cloak_0"])
        draw_hero_head(c, ox + 10 + dx, oy + 6, "side", blink=True)
        outline_cell(c, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    c.save(os.path.join(OUT_SPR, "hero_sheet.png"))


def bake_slash_arc():
    """160x32 (4 frames of 40x32) high-luminance pixel crescent sword slash VFX."""
    c = Canvas(160, 32)
    for f in range(4):
        ox = f * 40
        cx, cy = ox + 10, 16
        # Crescent sweep angle & radius progression
        if f == 0:
            a0, a1, r_out, thick = -78, 18, 22, 5.5
        elif f == 1:
            a0, a1, r_out, thick = -62, 72, 25, 7.5
        elif f == 2:
            a0, a1, r_out, thick = -12, 86, 26, 4.5
        else:
            a0, a1, r_out, thick = 18, 92, 26, 3.0

        for y in range(32):
            for x in range(40):
                dx = (ox + x) - cx
                dy = y - cy
                dist = math.sqrt(dx * dx + dy * dy)
                ang = math.degrees(math.atan2(dy, dx))
                if a0 <= ang <= a1:
                    t = (ang - a0) / max(1.0, a1 - a0)
                    cur_thick = thick * math.sin(t * math.pi) ** 0.7
                    r_in = r_out - cur_thick
                    if r_in <= dist <= r_out:
                        rel = (dist - r_in) / max(0.5, cur_thick)
                        if f <= 1 and rel > 0.58:
                            col = PAL["cyan_hi"]
                        elif f < 3 and rel > 0.35:
                            col = PAL["cyan_1"]
                        else:
                            col = PAL["cyan_0"]
                        c.p(ox + x, y, col)
        # Trailing crisp 1px magic sparks
        if f in (1, 2, 3):
            for sx, sy in ((30, 8), (34, 15), (28, 24), (22, 6), (24, 27)):
                c.p(ox + sx, sy, PAL["amb_hi"] if (sx + f) % 2 == 0 else PAL["cyan_hi"])
    c.save(os.path.join(OUT_SPR, "slash_arc.png"))


def bake_npcs_and_critters():
    """
    1) npcs_sheet.png (96x96 = 4 cols x 3 rows of 24x32):
       Row 0: Fireside Traveler (sitting, warming hands toward campfire!)
       Row 1: Porch Mercenary (leaning, sharpening sword with metallic glint!)
       Row 2: Bookstall Scholar (hat + robe, flipping glowing parchment page!)
    2) critters_sheet.png (72x36 = 4 cols x 2 rows of 18x18):
       Row 0: Sleeping Roof Cat (curled up blinking + wagging tail!)
       Row 1: Riverside White Goose (waddling + dipping head!)
    """
    n = Canvas(96, 96)

    # Row 0: Fireside Traveler (sitting facing right, rubbing warm hands)
    for f in range(4):
        ox, oy = f * 24, 0
        bob = 1 if f in (1, 2) else 0
        n.ellipse(ox + 11, oy + 28, 7, 2.5, hx("#1F2233", 100))
        # Sitting legs tucked forward
        n.rect(ox + 8, oy + 23, 8, 4, CPAL["boot_0"])
        n.rect(ox + 14, oy + 25, 4, 3, CPAL["boot_dk"])
        # Cozy muted-blue hooded traveler cloak
        n.rect(ox + 6, oy + 16 + bob, 9, 8, CPAL["npc_blue_0"])
        n.rect(ox + 8, oy + 16 + bob, 6, 4, CPAL["npc_blue_1"])
        n.rect(ox + 6, oy + 21 + bob, 4, 3, CPAL["npc_blue_dk"])
        # Hands extended toward campfire rubbing together!
        hand_y = oy + 19 + (0 if f % 2 == 0 else 1)
        n.rect(ox + 14, hand_y, 5, 3, CPAL["skin_0"])
        n.p(ox + 18, hand_y, PAL["amb_2"])  # warm firelight rim on fingertips!
        # Head with cozy hood + warm amber rim highlight on cheek
        n.rect(ox + 6, oy + 7 + bob, 10, 9, CPAL["npc_blue_0"])
        n.rect(ox + 7, oy + 6 + bob, 8, 3, CPAL["npc_blue_1"])
        n.rect(ox + 11, oy + 10 + bob, 5, 5, CPAL["skin_0"])
        n.p(ox + 15, oy + 11 + bob, PAL["amb_hi"])
        if f != 3:
            n.rect(ox + 14, oy + 11 + bob, 1, 2, CPAL["eye"])
        else:
            n.hline(ox + 13, oy + 12 + bob, 2, CPAL["eye"])
        outline_cell(n, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # Row 1: Porch Mercenary (leaning, sharpening broadsword with whetstone + glint)
    for f in range(4):
        ox, oy = f * 24, 32
        n.ellipse(ox + 12, oy + 29, 6, 2, hx("#1F2233", 100))
        # Sturdy stance boots
        n.rect(ox + 8, oy + 24, 3, 5, CPAL["boot_0"])
        n.rect(ox + 13, oy + 24, 3, 5, CPAL["boot_0"])
        # Ochre leather vest over dark shirt
        n.rect(ox + 7, oy + 16, 10, 9, CPAL["npc_ochre_0"])
        n.rect(ox + 8, oy + 16, 8, 4, CPAL["npc_ochre_1"])
        n.hline(ox + 7, oy + 22, 10, CPAL["boot_dk"])
        # Head (brown messy hair + red bandana)
        n.rect(ox + 7, oy + 6, 10, 9, PAL["wood_0"])
        n.rect(ox + 8, oy + 9, 8, 6, CPAL["skin_0"])
        n.hline(ox + 7, oy + 8, 10, CPAL["cloak_0"])  # bandana
        n.rect(ox + 10, oy + 11, 1, 2, CPAL["eye"])
        n.rect(ox + 14, oy + 11, 1, 2, CPAL["eye"])
        # Diagonal sword held across front + moving whetstone hand!
        n.line(ox + 5, oy + 23, ox + 18, oy + 16, CPAL["steel_0"])
        n.line(ox + 6, oy + 22, ox + 17, oy + 16, CPAL["steel_hi"])
        slide = (0, 2, 4, 2)[f]
        n.rect(ox + 9 + slide, oy + 19 - slide // 2, 3, 3, CPAL["skin_0"])
        if f == 2:
            # Crisp 1px whetstone spark!
            n.p(ox + 15, oy + 15, PAL["amb_hi"])
            n.p(ox + 16, oy + 14, PAL["cyan_hi"])
        outline_cell(n, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    # Row 2: Bookstall Scholar (sage green robe + scholar cap, flipping book page!)
    for f in range(4):
        ox, oy = f * 24, 64
        bob = 1 if f == 2 else 0
        n.ellipse(ox + 12, oy + 29, 6, 2, hx("#1F2233", 100))
        # Long sage-green scholar robe
        n.rect(ox + 7, oy + 16 + bob, 10, 12, CPAL["npc_green_0"])
        n.rect(ox + 8, oy + 16 + bob, 8, 5, CPAL["npc_green_1"])
        n.rect(ox + 7, oy + 25 + bob, 10, 3, CPAL["npc_green_dk"])
        # Head + scholar beret hat
        n.rect(ox + 6, oy + 5 + bob, 12, 4, CPAL["npc_green_dk"])
        n.rect(ox + 8, oy + 4 + bob, 8, 3, CPAL["npc_green_1"])
        n.rect(ox + 8, oy + 9 + bob, 8, 6, CPAL["skin_0"])
        n.rect(ox + 10, oy + 11 + bob, 1, 2, CPAL["eye"])
        n.rect(ox + 14, oy + 11 + bob, 1, 2, CPAL["eye"])
        # Open book held in front with flipping page animation!
        n.rect(ox + 7, oy + 19 + bob, 10, 5, PAL["wall_2"])
        n.vline(ox + 12, oy + 19 + bob, 5, PAL["wood_0"])
        if f == 1:
            n.line(ox + 12, oy + 19, ox + 15, oy + 16, PAL["amb_hi"])
        elif f == 2:
            n.line(ox + 12, oy + 19, ox + 9, oy + 16, PAL["amb_hi"])
        outline_cell(n, ox, oy, 24, 32, PAL["ol_warm"], PAL["ol_soft"])

    n.save(os.path.join(OUT_SPR, "npcs_sheet.png"))

    # --- CRITTERS (72x36 = 4 cols x 2 rows of 18x18) ---
    cr = Canvas(72, 36)
    # Row 0: Sleeping Roof Cat (curled dark indigo kitty, yellow eye peek + tail wag)
    for f in range(4):
        ox, oy = f * 18, 0
        cr.ellipse(ox + 9, oy + 12, 5.5, 3.8, CPAL["hair_dk"])
        cr.ellipse(ox + 8, oy + 11, 4.5, 3.0, CPAL["hair_0"])
        # Cat head & pointed ears on left
        cr.rect(ox + 4, oy + 7, 5, 5, CPAL["hair_0"])
        cr.p(ox + 4, oy + 6, CPAL["hair_1"])
        cr.p(ox + 8, oy + 6, CPAL["hair_1"])
        # Blinking warm amber cat eyes (peeks open on frame 2!)
        if f == 2:
            cr.p(ox + 5, oy + 9, PAL["amb_2"])
            cr.p(ox + 7, oy + 9, PAL["amb_2"])
        # Wagging curled tail on right
        ty = (12, 10, 9, 11)[f]
        cr.line(ox + 13, oy + 13, ox + 15, oy + ty, CPAL["hair_1"])
        outline_cell(cr, ox, oy, 18, 18, PAL["ol_cool"], PAL["ol_mid"])

    # Row 1: Riverside White Goose (waddling + dipping neck!)
    for f in range(4):
        ox, oy = f * 18, 18
        cr.ellipse(ox + 9, oy + 15, 5, 1.8, hx("#1F2233", 90))
        # Orange webbed feet stepping
        lf = 0 if f in (0, 2) else -1
        rf = 0 if f in (0, 2) else 1
        cr.rect(ox + 7 + lf, oy + 13, 2, 3, PAL["amb_0"])
        cr.rect(ox + 10 + rf, oy + 13, 2, 3, PAL["amb_0"])
        # Plump cream-white body
        cr.ellipse(ox + 9, oy + 11, 5.0, 3.2, CPAL["tunic_0"])
        cr.ellipse(ox + 8, oy + 10, 3.8, 2.2, CPAL["tunic_hi"])
        # Neck & head (dips curiously forward on frame 3!)
        if f == 3:
            cr.rect(ox + 12, oy + 9, 4, 3, CPAL["tunic_hi"])
            cr.rect(ox + 15, oy + 11, 2, 2, PAL["amb_1"])
            cr.p(ox + 14, oy + 10, CPAL["eye"])
        else:
            dy = -1 if f == 1 else 0
            cr.rect(ox + 11, oy + 5 + dy, 3, 6, CPAL["tunic_hi"])
            cr.rect(ox + 14, oy + 6 + dy, 2, 2, PAL["amb_1"])
            cr.p(ox + 13, oy + 6 + dy, CPAL["eye"])
        outline_cell(cr, ox, oy, 18, 18, PAL["ol_warm"], PAL["ol_soft"])

    cr.save(os.path.join(OUT_SPR, "critters_sheet.png"))


def bake_enemies():
    """
    1) enemy_shroom.png (120x20 = 6 frames of 20x20): 苔藓史莱姆菇
       0: idle1, 1: idle2/squash windup, 2: stretch leap, 3: midair float, 4: squish land, 5: hurt
    2) enemy_imp.png (144x28 = 6 frames of 24x28): 幽林提灯小鬼
       0..2: patrol lantern swing, 3: raised-lantern telegraph flash, 4: forward lunge, 5: hurt
    """
    # 1. 苔藓史莱姆菇 (20x20 x 6)
    sh = Canvas(120, 20)
    poses = [
        # (cx, cy, cap_rx, cap_ry, body_w, body_h, eye_y, squished)
        (10, 10, 7.2, 4.4, 8, 6, 13, False),   # 0: idle
        (10, 12, 8.2, 3.6, 10, 4, 14, True),   # 1: squash windup
        (10, 6, 6.0, 5.2, 6, 7, 10, False),    # 2: stretch leap up
        (10, 7, 6.8, 4.6, 7, 6, 11, False),    # 3: midair
        (10, 13, 8.5, 3.3, 11, 4, 15, True),   # 4: squish land
        (9, 10, 7.0, 4.2, 8, 5, 13, False),    # 5: hurt recoil
    ]
    for f, (cx, cy, crx, cry, bw, bh, ey, sq) in enumerate(poses):
        ox = f * 20
        sh.ellipse(ox + 10, 17, 6.5 if f not in (2, 3) else 4.5, 1.8, hx("#1F2233", 100))
        # Translucent mossy-aqua gelatin slime stem/body
        sh.rect(ox + cx - bw // 2, cy + 2, bw, bh, CPAL["gel_0"])
        sh.rect(ox + cx - bw // 2 + 1, cy + 2, max(2, bw - 3), max(2, bh - 2), CPAL["gel_1"])
        # Cute 1x2 dark dot eyes (or X/closed on hurt)
        if f == 5:
            sh.hline(ox + cx - 3, ey, 2, CPAL["eye"])
            sh.hline(ox + cx + 1, ey, 2, CPAL["eye"])
        else:
            sh.rect(ox + cx - 2, ey, 1, 2, CPAL["eye"])
            sh.rect(ox + cx + 2, ey, 1, 2, CPAL["eye"])
            sh.p(ox + cx - 3, ey + 1, CPAL["blush"])
            sh.p(ox + cx + 3, ey + 1, CPAL["blush"])
        # Spotted woodland moss-mushroom cap
        sh.ellipse(ox + cx, cy + 1, crx, cry, CPAL["shroom_dk"])
        sh.ellipse(ox + cx, cy, crx - 0.5, cry - 0.4, CPAL["shroom_0"])
        sh.ellipse(ox + cx - 1, cy - 1.2, crx * 0.68, cry * 0.58, CPAL["shroom_1"])
        # Pale glowing moss spots on cap
        sh.rect(ox + cx - 3, cy - 1, 2, 1, PAL["amb_hi"])
        sh.rect(ox + cx + 2, cy, 2, 1, PAL["cyan_1"])
        sh.p(ox + cx, cy - 2, PAL["amb_hi"])
        outline_cell(sh, ox, 0, 20, 20, PAL["ol_cool"], CPAL["shroom_dk"])
    sh.save(os.path.join(OUT_SPR, "enemy_shroom.png"))

    # 2. 幽林提灯小鬼 (24x28 x 6)
    im = Canvas(144, 28)
    for f in range(6):
        ox = f * 24
        bob = -1 if f in (1, 4) else 0
        lean = 2 if f == 4 else (-2 if f == 5 else 0)
        im.ellipse(ox + 11, 25, 6, 2, hx("#1F2233", 105))

        # Tiny dark feet stepping
        lf = -2 if f == 0 else (2 if f == 2 else 0)
        im.rect(ox + 8 + lf // 2, 22, 3, 3, PAL["ol_cool"])
        im.rect(ox + 12 - lf // 2, 22, 3, 3, PAL["ol_cool"])

        # Pointed hooded twilight-violet cloak
        im.rect(ox + 6 + lean, 12 + bob, 10, 11, CPAL["imp_0"])
        im.rect(ox + 7 + lean, 11 + bob, 8, 5, CPAL["imp_1"])
        im.rect(ox + 5 + lean, 20 + bob, 12, 3, CPAL["imp_dk"])
        # Pointed hood peak drooping slightly
        im.rect(ox + 7 + lean, 6 + bob, 8, 6, CPAL["imp_0"])
        im.rect(ox + 8 + lean, 4 + bob, 5, 3, CPAL["imp_1"])
        im.rect(ox + 6 + lean, 4 + bob, 3, 2, CPAL["imp_dk"])

        # Deep hood face shadow + 2 expressive glowing cyan eyes!
        im.rect(ox + 9 + lean, 9 + bob, 6, 5, PAL["ol_cool"])
        eye_col = PAL["amb_hi"] if f == 3 else PAL["cyan_1"]
        if f != 5:
            im.rect(ox + 10 + lean, 11 + bob, 1, 2, eye_col)
            im.rect(ox + 13 + lean, 11 + bob, 1, 2, eye_col)
        else:
            im.hline(ox + 10 + lean, 12 + bob, 4, PAL["cyan_0"])

        # Crooked twig & dangling warm amber lantern!
        if f == 3:
            # Telegraph frame: raises lantern high & flashes bright!
            im.line(ox + 14, 13, ox + 19, 5, PAL["wood_2"])
            im.rect(ox + 17, 6, 5, 6, PAL["amb_1"])
            im.rect(ox + 18, 7, 3, 4, PAL["amb_hi"])
            im.p(ox + 19, 4, PAL["amb_hi"])
        elif f == 4:
            # Forward lunge thrusting lantern ahead
            im.line(ox + 15, 14, ox + 21, 12, PAL["wood_2"])
            im.rect(ox + 19, 13, 4, 5, PAL["amb_1"])
            im.rect(ox + 20, 14, 2, 3, PAL["amb_hi"])
        else:
            swing = (-1, 0, 1, 0, 0, -1)[f]
            im.line(ox + 14 + lean, 15 + bob, ox + 19 + swing, 12 + bob, PAL["wood_2"])
            im.rect(ox + 17 + swing, 13 + bob, 4, 6, PAL["amb_0"])
            im.rect(ox + 18 + swing, 14 + bob, 2, 4, PAL["amb_2"])
            im.p(ox + 18 + swing, 15 + bob, PAL["amb_hi"])

        outline_cell(im, ox, 0, 24, 28, PAL["ol_cool"], CPAL["imp_dk"])
    im.save(os.path.join(OUT_SPR, "enemy_imp.png"))


if __name__ == "__main__":
    bake_hero_sheet()
    bake_slash_arc()
    bake_npcs_and_critters()
    bake_enemies()
    print("Baked all character, NPC, critter, enemy, and slash VFX sheets successfully.")
