#!/usr/bin/env python3
"""
Upgrade assets/sprites/packs_atlas.png (660x336 = 3 x 220x336) with richer
metallic aluminum foil shading, crisp sawtooth heat-seal crimps, embossed seals,
and unified warm Sephiria #382117 pixel outlines.
"""

from pathlib import Path
from PIL import Image

ATLAS_PATH = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "packs_atlas.png"
SEPHIRIA_INK = (56, 33, 23)  # #382117

# Pack-specific metallic palettes for crimp highlights, valleys, and foil sheen
PACK_THEMES = [
    {
        "name": "meadow",
        "crimp_hi": (255, 241, 206),
        "crimp_mid": (236, 201, 148),
        "crimp_lo": (184, 138, 86),
        "sheen": (255, 248, 224),
        "rivet_hi": (255, 245, 198),
        "rivet_lo": (162, 114, 62),
        "glint_pts": [(110, 128), (110, 146), (114, 166)],
    },
    {
        "name": "dewdrop",
        "crimp_hi": (228, 250, 255),
        "crimp_mid": (152, 214, 248),
        "crimp_lo": (84, 152, 198),
        "sheen": (240, 253, 255),
        "rivet_hi": (255, 232, 244),
        "rivet_lo": (118, 166, 206),
        "glint_pts": [(104, 154), (100, 166), (86, 128)],
    },
    {
        "name": "sunlit",
        "crimp_hi": (255, 246, 214),
        "crimp_mid": (252, 196, 142),
        "crimp_lo": (204, 126, 78),
        "sheen": (255, 250, 228),
        "rivet_hi": (255, 244, 174),
        "rivet_lo": (196, 122, 42),
        "glint_pts": [(110, 126), (116, 130), (98, 154)],
    },
]


def clamp(v: float) -> int:
    return max(0, min(255, int(round(v))))


def lerp_rgb(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        clamp(c1[0] + (c2[0] - c1[0]) * t),
        clamp(c1[1] + (c2[1] - c1[1]) * t),
        clamp(c1[2] + (c2[2] - c1[2]) * t),
    )


def lum(rgb: tuple[int, int, int]) -> float:
    return 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]


def put_pixel_block(px, x0: int, y0: int, sz: int, col: tuple[int, int, int, int], min_x: int, max_x: int) -> None:
    for dy in range(sz):
        for dx in range(sz):
            xx = x0 + dx
            yy = y0 + dy
            if min_x <= xx < max_x and 0 <= yy < 336:
                px[xx, yy] = col


def draw_pixel_sparkle(px, cx: int, cy: int, min_x: int, max_x: int) -> None:
    # Crisp 2px-cell Sephiria diamond highlight glint
    bright = (255, 254, 244, 255)
    soft = (255, 244, 196, 255)
    put_pixel_block(px, cx - 1, cy - 1, 2, bright, min_x, max_x)
    for ox, oy in [(-3, -1), (1, -1), (-1, -3), (-1, 1)]:
        put_pixel_block(px, cx + ox, cy + oy, 2, soft, min_x, max_x)


def draw_embossed_rivet(px, cx: int, cy: int, theme: dict, min_x: int, max_x: int) -> None:
    # Subtle 6x6 embossed foil corner seal stud
    for dy in range(-3, 3):
        for dx in range(-3, 3):
            xx = cx + dx
            yy = cy + dy
            if not (min_x <= xx < max_x and 0 <= yy < 336):
                continue
            if abs(dx) == 3 or abs(dy) == 3:
                continue
            if dx in (-2, 2) and dy in (-2, 2):
                continue
            if dx == -2 or dy == -2 or dx == 2 or dy == 2:
                px[xx, yy] = (*SEPHIRIA_INK, 255)
            elif dx <= 0 and dy <= 0:
                px[xx, yy] = (*theme["rivet_hi"], 255)
            else:
                px[xx, yy] = (*theme["rivet_lo"], 255)


def enhance_pack(img: Image.Image, pack_idx: int) -> None:
    px = img.load()
    x_off = pack_idx * 220
    theme = PACK_THEMES[pack_idx]

    # Pass 1: Clean alpha cutoff & normalize dark outlines to warm Sephiria #382117
    for y in range(336):
        for lx in range(220):
            x = x_off + lx
            r, g, b, a = px[x, y]
            if a < 155 or y < 4 or y > 330 or lx < 14 or lx > 205:
                px[x, y] = (0, 0, 0, 0)
                continue
            # Snap alpha to crisp pixel-art 255
            a = 255
            l = lum((r, g, b))
            if l < 84.0:
                # Warm Sephiria espresso outline instead of harsh black/gray
                blend = max(0.0, min(1.0, (84.0 - l) / 48.0))
                nr, ng, nb = lerp_rgb((r, g, b), SEPHIRIA_INK, blend * 0.88)
                px[x, y] = (nr, ng, nb, a)
            else:
                px[x, y] = (r, g, b, a)

    # Pass 2: Crisp metallic aluminum foil crimp ribs (top y=12..35, bottom y=303..323)
    for y in range(336):
        is_top_crimp = 12 <= y <= 35
        is_bot_crimp = 303 <= y <= 323
        if not (is_top_crimp or is_bot_crimp):
            continue
        for lx in range(17, 203):
            x = x_off + lx
            r, g, b, a = px[x, y]
            if a < 200 or lum((r, g, b)) < 92.0:
                continue
            # 12px periodic metallic aluminum crimp groove matching the sawtooth teeth
            phase = ((lx - 17) % 12) / 12.0
            if phase < 0.25:
                rib = theme["crimp_hi"]
            elif phase < 0.58:
                rib = theme["crimp_mid"]
            elif phase < 0.82:
                rib = theme["crimp_lo"]
            else:
                rib = theme["crimp_mid"]

            # Horizontal specular glint band across center of crimp flange
            if (18 <= y <= 23) or (311 <= y <= 315):
                rib = lerp_rgb(rib, (255, 253, 245), 0.38)
            # Crisp recessed heat-seal crease shadow right where the pillow inflates
            if y in (33, 34, 35) or y in (303, 304, 305):
                rib = lerp_rgb(rib, SEPHIRIA_INK, 0.34 if y in (34, 304) else 0.18)

            # Blend strongly with existing palette so pack identity stays 100% authentic
            nr, ng, nb = lerp_rgb((r, g, b), rib, 0.62)
            px[x, y] = (nr, ng, nb, 255)

    # Pass 3: Subtle cylindrical aluminum pillow shading & crisp diagonal foil sheen on body
    for y in range(36, 303):
        # Soft drop shadow right under the top crimp & above bottom crimp
        v_shadow = 0.0
        if 36 <= y <= 44:
            v_shadow = (45 - y) / 9.0 * 0.14
        elif 294 <= y <= 302:
            v_shadow = (y - 293) / 9.0 * 0.15

        for lx in range(21, 199):
            x = x_off + lx
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            l = lum((r, g, b))
            if l < 96.0:
                continue  # Protect dark pixel outlines!

            # Normalized horizontal coordinate across body [-1..1]
            u = (lx - 110.0) / 89.0
            # Left & right foil edge rolloff + metallic specular crest at u ~ -0.58 and +0.62
            edge_shade = max(0.0, (abs(u) - 0.78) / 0.22) ** 1.6 * 0.22
            rim_shine = max(0.0, 1.0 - abs(u + 0.64) / 0.14) * 0.16 + max(0.0, 1.0 - abs(u - 0.72) / 0.11) * 0.11

            # Subtle pixel-stepped diagonal foil sheen ribbon (classic trading card pack look)
            diag = ((lx // 3) * 3 + (y // 3) * 2) % 132
            foil_streak = 0.0
            if 18 <= diag <= 30:
                foil_streak = 0.10
            elif 34 <= diag <= 39:
                foil_streak = 0.06

            # Keep center artwork crisp by toning down sheen near center emblem
            center_dist = ((lx - 110.0) / 62.0) ** 2 + ((y - 168.0) / 88.0) ** 2
            emblem_protect = min(1.0, max(0.28, (center_dist - 0.35) * 0.9))

            nr, ng, nb = r, g, b
            if edge_shade + v_shadow > 0.0:
                nr, ng, nb = lerp_rgb((nr, ng, nb), SEPHIRIA_INK, min(0.32, edge_shade + v_shadow))
            shine_amt = (rim_shine + foil_streak * emblem_protect)
            if shine_amt > 0.0:
                nr, ng, nb = lerp_rgb((nr, ng, nb), theme["sheen"], min(0.34, shine_amt))
            px[x, y] = (nr, ng, nb, 255)

    # Pass 4: Embossed foil micro-rivets in the 4 inner corners (away from sakura/ribbons)
    if pack_idx == 0:
        for rx, ry in [(34, 52), (186, 52), (34, 286), (186, 286)]:
            draw_embossed_rivet(px, x_off + rx, ry, theme, x_off, x_off + 220)
    elif pack_idx == 2:
        for rx, ry in [(34, 48), (186, 48), (34, 290), (186, 290)]:
            draw_embossed_rivet(px, x_off + rx, ry, theme, x_off, x_off + 220)

    # Pass 5: Crisp pixel sparkle glints on each pack's centerpiece emblem
    for gx, gy in theme["glint_pts"]:
        draw_pixel_sparkle(px, x_off + gx, gy, x_off, x_off + 220)


def main() -> None:
    if not ATLAS_PATH.exists():
        raise FileNotFoundError(f"Missing {ATLAS_PATH}")
    img = Image.open(ATLAS_PATH).convert("RGBA")
    if img.size != (660, 336):
        raise ValueError(f"Expected 660x336, got {img.size}")

    for idx in range(3):
        enhance_pack(img, idx)

    img.save(ATLAS_PATH)
    print(f"Upgraded {ATLAS_PATH} successfully ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
