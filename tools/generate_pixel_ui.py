import os
from PIL import Image, ImageDraw

OUT_UI = "/home/antigravity/PixelPackGodot/assets/ui"
OUT_SP = "/home/antigravity/PixelPackGodot/assets/sprites"
os.makedirs(OUT_UI, exist_ok=True)

def hex_c(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

INK = hex_c("#2b1812")
INK_SOFT = hex_c("#4d2e20")
GOLD = hex_c("#eba92a")
GOLD_HI = hex_c("#ffe885")
GOLD_LO = hex_c("#a86314")

def draw_pixel_9slice(size, fill, hi, lo, border=INK, rim=None, lip_h=2, pressed=False, rivets=False, wood_grain=False, inset=False):
    """Draw a crisp 1x logical pixel RPG 9-slice patch (24x24) with stepped pixel corners."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    w = h = size
    # Stepped pixel corner mask (notched 2px outer corners for authentic 16-bit RPG silhouette)
    def in_box(x, y):
        if (x == 0 or x == w - 1) and (y < 2 or y >= h - 2):
            return False
        if (y == 0 or y == h - 1) and (x < 2 or x >= w - 2):
            return False
        if (x == 1 or x == w - 2) and (y == 0 or y == h - 1):
            return False
        return True

    y_off = 1 if pressed else 0
    for y in range(h):
        for x in range(w):
            if not in_box(x, y):
                continue
            # Check if on outer 1px stepped outline
            is_edge = (
                x == 0 or x == w - 1 or y == 0 or y == h - 1
                or not in_box(x - 1, y) or not in_box(x + 1, y)
                or not in_box(x, y - 1) or not in_box(x, y + 1)
            )
            if is_edge:
                px[x, y] = border
            else:
                px[x, y] = fill

    # Inner bevels & 3D pixel bottom lip
    if inset:
        # Carved-in recessed well: dark shadow along top/left, bright catch-light at bottom
        for x in range(2, w - 2):
            px[x, 1] = lo
            px[x, 2] = lo
            px[x, h - 2] = hi
        for y in range(2, h - 2):
            px[1, y] = lo
            px[w - 2, y] = hi
    else:
        lip = 1 if pressed else lip_h
        # Optional colored rim ring right inside dark outline (e.g. gold trim)
        inner_start = 1
        if rim is not None:
            for x in range(2, w - 2):
                px[x, 1] = rim[0]
                px[x, h - 2] = rim[1]
            for y in range(2, h - 2):
                px[1, y] = rim[0]
                px[w - 2, y] = rim[1]
            # Corner rim pixels
            for cx, cy in [(2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)]:
                px[cx, cy] = rim[0]
            inner_start = 2

        # Top highlight band
        for x in range(inner_start + 1, w - inner_start - 1):
            px[x, inner_start] = hi
        for y in range(inner_start + 1, h - inner_start - lip - 1):
            px[inner_start, y] = hi

        # Bottom chunky pixel 3D shadow lip
        for dy in range(lip):
            yy = h - 1 - inner_start - dy
            for x in range(inner_start + 1, w - inner_start - 1):
                px[x, yy] = lo
        for y in range(inner_start + 1, h - inner_start - lip):
            px[w - 1 - inner_start, y] = lo

        # Subtle wood grain horizontal pixel streaks
        if wood_grain:
            for y in range(4, h - 5, 3):
                for x in range(4, w - 4):
                    if (x + y * 3) % 5 != 0:
                        px[x, y] = lo if (y % 2 == 0) else hi

        # Handcrafted pixel corner rivets (2x2 stepped gold stud)
        if rivets:
            for rx, ry in [(3, 3), (w - 5, 3), (3, h - 5 - (lip - 1)), (w - 5, h - 5 - (lip - 1))]:
                px[rx, ry] = GOLD_HI
                px[rx + 1, ry] = GOLD
                px[rx, ry + 1] = GOLD
                px[rx + 1, ry + 1] = GOLD_LO

    return im

# Build 4x4 grid of 24x24 logical patches -> scale 3x Nearest to 288x288!
CELL = 24
SCALE = 3
patches = [
    # Row 0: Panels & Frames
    draw_pixel_9slice(CELL, hex_c("#fff6df"), hex_c("#fffdf5"), hex_c("#e3cb9d"), INK, None, 2, False, True, False, False),  # 0: Parchment Panel
    draw_pixel_9slice(CELL, hex_c("#fff8e6"), hex_c("#fffef7"), hex_c("#e6cb94"), INK, (GOLD, GOLD_LO), 2, False, True, False, False),  # 1: Gold-Trim Parchment
    draw_pixel_9slice(CELL, hex_c("#7d4f2c"), hex_c("#9e683d"), hex_c("#593419"), INK, (GOLD_LO, hex_c("#40230f")), 2, False, True, True, False),  # 2: Carved Oak Wood
    draw_pixel_9slice(CELL, hex_c("#141e3b"), hex_c("#263869"), hex_c("#0b1124"), INK, (GOLD, GOLD_LO), 2, False, True, False, False),  # 3: Celestial Observatory
    # Row 1: Wells & Primary Buttons (Normal)
    draw_pixel_9slice(CELL, hex_c("#edd8ab"), hex_c("#faf0d4"), hex_c("#cca974"), hex_c("#7a5538"), None, 1, False, False, False, True),  # 4: Recessed Inset Well
    draw_pixel_9slice(CELL, hex_c("#4ca83b"), hex_c("#7be060"), hex_c("#2d7522"), INK, None, 3, False, False, False, False),  # 5: Emerald Btn Normal
    draw_pixel_9slice(CELL, hex_c("#eba224"), hex_c("#ffe278"), hex_c("#b56a0d"), INK, None, 3, False, False, False, False),  # 6: Gold Btn Normal
    draw_pixel_9slice(CELL, hex_c("#2e94d9"), hex_c("#6cc9ff"), hex_c("#1b5f94"), INK, None, 3, False, False, False, False),  # 7: Sky Btn Normal
    # Row 2: Secondary Buttons (Normal)
    draw_pixel_9slice(CELL, hex_c("#d9538f"), hex_c("#ff8cc0"), hex_c("#99295c"), INK, None, 3, False, False, False, False),  # 8: Berry Btn Normal
    draw_pixel_9slice(CELL, hex_c("#cc594b"), hex_c("#f28b7e"), hex_c("#8c2f24"), INK, None, 3, False, False, False, False),  # 9: Coral Btn Normal
    draw_pixel_9slice(CELL, hex_c("#9c6b43"), hex_c("#c28b5b"), hex_c("#694224"), INK, None, 3, False, False, True, False),   # 10: Wood Btn Normal
    draw_pixel_9slice(CELL, hex_c("#fff3c2"), hex_c("#fffef5"), hex_c("#e3be68"), INK, (GOLD, GOLD_LO), 2, False, False, False, False),  # 11: Active Tab Parchment
    # Row 3: Pressed / Disabled / Pills
    draw_pixel_9slice(CELL, hex_c("#3b8a2c"), hex_c("#5ec248"), hex_c("#255e1c"), INK, None, 1, True, False, False, False),   # 12: Emerald Pressed
    draw_pixel_9slice(CELL, hex_c("#cf8815"), hex_c("#f2c249"), hex_c("#995808"), INK, None, 1, True, False, False, False),   # 13: Gold Pressed
    draw_pixel_9slice(CELL, hex_c("#227ab5"), hex_c("#52b0eb"), hex_c("#164c78"), INK, None, 1, True, False, False, False),   # 14: Sky Pressed
    draw_pixel_9slice(CELL, hex_c("#cfc1a8"), hex_c("#e3d8c3"), hex_c("#a3947c"), hex_c("#6e604f"), None, 2, False, False, False, False),  # 15: Disabled Stone
]

atlas_1x = Image.new("RGBA", (CELL * 4, CELL * 4), (0, 0, 0, 0))
for i, p in enumerate(patches):
    atlas_1x.paste(p, ((i % 4) * CELL, (i // 4) * CELL))
atlas_3x = atlas_1x.resize((CELL * 4 * SCALE, CELL * 4 * SCALE), Image.NEAREST)
atlas_3x.save(f"{OUT_UI}/pixel_ui_atlas.png")
print("Saved pixel_ui_atlas.png:", atlas_3x.size)

# ==============================================================================
# PIXEL ICONS SHEET (8 icons @ 12x12 logical -> 3x Nearest = 288x36)
# 0:Coin, 1:Crystal, 2:Sword, 3:Pack, 4:Star, 5:Heart, 6:Speaker, 7:Crown
# ==============================================================================
ICON_MAPS = [
    # 0: Gold Coin
    [
        "....OOOO....",
        "..OOYYYYOO..",
        ".OYWWYYYYYO.",
        ".OYWYYOYYYO.",
        "OYYWYYOYYGGO",
        "OYYYYYOYYGGO",
        "OYYYYYOYYGGO",
        "OYYYYYOYYGGO",
        ".OYYYYYYGGO.",
        ".OYYGGGGGO..",
        "..OOGGGGOO..",
        "....OOOO....",
    ],
    # 1: Blue Dewdrop Crystal
    [
        ".....OO.....",
        "....OSSO....",
        "...OSWWBO...",
        "..OSWBBBBO..",
        ".OSWBBBBBBO.",
        ".OSBBBBBBDO.",
        "OSBBBBBBBBDO",
        "OBBBBBBBBBDO",
        ".OBBBBBBDD..",
        "..OBBBBDD...",
        "...OOBDO....",
        ".....OO.....",
    ],
    # 2: Adventure Sword
    [
        ".........OOO",
        "........OWBO",
        ".......OWBBO",
        "......OWBBO.",
        ".....OWBBO..",
        "..OOOWBBO...",
        "..OGYBBO....",
        "...OGYO.....",
        "..OOGYGO....",
        ".ORRO.OO....",
        ".ORRO.......",
        "..OO........",
    ],
    # 3: Booster Pack
    [
        "..O.O..O.O..",
        ".OYYYYYYYYO.",
        ".OWWWWWWWGO.",
        ".OWWWYYWWGO.",
        ".OWWYYYYWGO.",
        ".OWWYWWYWGO.",
        ".OWWYYYYWGO.",
        ".OWWWYYWWGO.",
        ".OWWWWWWWGO.",
        ".OYYYYYYYYO.",
        "..O.O..O.O..",
        "............",
    ],
    # 4: Golden Star
    [
        ".....OO.....",
        "....OYYO....",
        "....OWYO....",
        ".OOOWYYGOOO.",
        "OYYWWYYYYGGO",
        ".OYYYYYYGGO.",
        "..OYYYYGGO..",
        "..OYYGGYGO..",
        ".OYYGOOGYGO.",
        ".OYYO..OGGO.",
        "..OO....OO..",
        "............",
    ],
    # 5: Pixel Heart
    [
        "............",
        "..OOO..OOO..",
        ".OPPPOPPPPO.",
        "OPWWPPPPPPPO",
        "OPWPPPPPPPDO",
        "OPPPPPPPPPDO",
        ".OPPPPPPPDO.",
        "..OPPPPPDO..",
        "...OPPPDO...",
        "....OPDO....",
        ".....OO.....",
        "............",
    ],
    # 6: Speaker Sound
    [
        "......OO....",
        ".....OYYO.O.",
        "....OWYYO..O",
        ".OOOWYYYO.O.",
        "OGGGWYYYO..O",
        "OGGGYYYYO.O.",
        "OGGGYYYYO.O.",
        ".OOOGGGYO..O",
        "....OGGYO.O.",
        ".....OGGO.O.",
        "......OO....",
        "............",
    ],
    # 7: Boss Crown
    [
        "............",
        ".OO..OO..OO.",
        "OYYOOYYOOYYO",
        "OWYOOWYOOWYO",
        "OYYYOYYYOYYO",
        "OYYYYYYYYGGO",
        "OYRYYYYRGGGO",
        "OYYYYYYYYGGO",
        ".OGGGGGGGGO.",
        ".OOOOOOOOOO.",
        "............",
        "............",
    ],
]
PAL_MAP = {
    "O": INK, "Y": hex_c("#ffd447"), "W": hex_c("#fffef5"), "G": hex_c("#c97e12"),
    "S": hex_c("#a8ecff"), "B": hex_c("#3ea8f5"), "D": hex_c("#1a63a8"),
    "R": hex_c("#e34646"), "P": hex_c("#f26398"),
}
ic_1x = Image.new("RGBA", (12 * len(ICON_MAPS), 12), (0, 0, 0, 0))
ipx = ic_1x.load()
for idx, rows in enumerate(ICON_MAPS):
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in PAL_MAP:
                ipx[idx * 12 + x, y] = PAL_MAP[ch]
ic_3x = ic_1x.resize((12 * len(ICON_MAPS) * 3, 36), Image.NEAREST)
ic_3x.save(f"{OUT_UI}/pixel_icons.png")
print("Saved pixel_icons.png:", ic_3x.size)

# ==============================================================================
# TRUE PIXEL-ART FLOATING VANGUARD ISLAND (3 Stage Themes @ 180x64 -> 3x = 540x576)
# Replaces the smooth vector ellipse on HubScene with 100% stepped pixel art!
# ==============================================================================
THEMES = [
    # 0: 1-1 Meadow
    {"top": hex_c("#9ee864"), "mid": hex_c("#69bf47"), "deep": hex_c("#438f34"), "rock_hi": hex_c("#b57a4c"), "rock_mid": hex_c("#8c5632"), "rock_lo": hex_c("#61381e"), "accent": hex_c("#fff394"), "accent2": hex_c("#ffadc4")},
    # 1: 1-2 Dewdrop Forest
    {"top": hex_c("#82edb2"), "mid": hex_c("#48bf8c"), "deep": hex_c("#298a67"), "rock_hi": hex_c("#8d79a3"), "rock_mid": hex_c("#68577d"), "rock_lo": hex_c("#473959"), "accent": hex_c("#8ce8ff"), "accent2": hex_c("#ffb8d4")},
    # 2: 1-3 Slime Boss Throne
    {"top": hex_c("#ffe38a"), "mid": hex_c("#e3b54f"), "deep": hex_c("#b5822b"), "rock_hi": hex_c("#b37846"), "rock_mid": hex_c("#875229"), "rock_lo": hex_c("#593217"), "accent": hex_c("#ff6b78"), "accent2": hex_c("#fff9d6")},
]

W1, H1 = 180, 64
isl_1x = Image.new("RGBA", (W1, H1 * 3), (0, 0, 0, 0))
for ti, th in enumerate(THEMES):
    sub = Image.new("RGBA", (W1, H1), (0, 0, 0, 0))
    p = sub.load()
    cx = W1 // 2
    cy_deck = 24
    rx_deck = 78
    ry_deck = 15

    # 1. Stepped rocky underside cliff (inverted pixel pyramid with stratified rock ledges)
    for y in range(28, 60):
        t = (y - 28) / 31.0
        half_w = int(rx_deck * (1.0 - t * 0.58))
        # Pixel rock crag jagged silhouette
        jagged = ((y * 7) % 5) - 2
        xl = cx - half_w + jagged
        xr = cx + half_w - ((y * 11) % 4)
        for x in range(max(2, xl), min(W1 - 2, xr)):
            if x == xl or x == xr - 1 or y == 59:
                p[x, y] = INK
            else:
                # Stratified pixel cliff bricks + shading left-to-right
                shade = (x - cx) / max(1, half_w)
                band = (y // 5 + x // 12) % 3
                if shade < -0.25 and band != 2:
                    p[x, y] = th["rock_hi"]
                elif shade > 0.35 or y > 51:
                    p[x, y] = th["rock_lo"]
                else:
                    p[x, y] = th["rock_mid"]
                # Pixel vertical crack detail
                if (x + y * 2) % 19 == 0 and y < 54:
                    p[x, y] = th["rock_lo"]
                # Stage 2 crystals / Stage 3 gold masonry rivets embedded in cliff!
                if ti == 1 and (x in (56, 92, 124)) and y in (40, 41, 42):
                    p[x, y] = th["accent"]
                elif ti == 2 and y == 42 and (x % 14 == 0):
                    p[x, y] = GOLD_HI

    # 2. Stepped pixel meadow turf ellipse + overhanging scalloped grass rim!
    for y in range(6, 44):
        for x in range(8, W1 - 8):
            dx = (x - cx) / float(rx_deck)
            dy = (y - cy_deck) / float(ry_deck)
            d2 = dx * dx + dy * dy
            if d2 <= 1.05:
                # Overhanging grass scallops along front edge
                rim_scallop = ((x // 3) % 3 == 0) and (y > cy_deck) and d2 > 0.78 and d2 <= 1.12
                if d2 > 0.94:
                    p[x, y] = INK
                elif d2 > 0.78 and y > cy_deck:
                    p[x, y] = th["deep"]
                else:
                    # Pixel checkerboard + sunlight pool on top-left
                    hi_d2 = ((x - (cx - 10)) / 62.0) ** 2 + ((y - (cy_deck - 3)) / 10.5) ** 2
                    if hi_d2 < 0.78:
                        p[x, y] = th["top"]
                    elif ((x // 4 + y // 3) % 2 == 0) and d2 < 0.65:
                        p[x, y] = th["top"]
                    else:
                        p[x, y] = th["mid"]
                    # Stage 3 royal crimson pixel carpet runner in center!
                    if ti == 2 and abs(x - cx) <= 18 and abs(y - cy_deck) <= 8:
                        if abs(x - cx) == 18 or abs(y - cy_deck) == 8:
                            p[x, y] = GOLD_HI
                        else:
                            p[x, y] = hex_c("#c43b4e")
            elif y > cy_deck and d2 <= 1.18 and ((x % 5) in (0, 1)):
                # Hanging pixel grass tooth over cliff!
                p[x, y] = th["deep"]
                if y + 1 < H1:
                    p[x, y + 1] = INK

    # 3. Tiny pixel flowers, grass blades & pebbles scattered on turf
    for fx, fy in [(38, 22), (54, 18), (66, 29), (118, 19), (132, 27), (144, 21), (82, 16), (104, 30)]:
        p[fx, fy] = th["accent"] if (fx % 2 == 0) else th["accent2"]
        p[fx + 1, fy] = hex_c("#fffef5")
        p[fx, fy + 1] = th["deep"]
    for gx, gy in [(32, 26), (48, 30), (74, 33), (108, 32), (126, 30), (148, 25)]:
        p[gx, gy] = th["deep"]
        p[gx, gy - 1] = th["deep"]
        p[gx + 1, gy] = th["mid"]

    isl_1x.paste(sub, (0, ti * H1))

isl_3x = isl_1x.resize((W1 * 3, H1 * 3 * 3), Image.NEAREST)
isl_3x.save(f"{OUT_SP}/hub_vanguard_island.png")
print("Saved hub_vanguard_island.png:", isl_3x.size)
