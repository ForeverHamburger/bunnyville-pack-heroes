#!/usr/bin/env python3
"""
Builds 100% Unified 32x32 Pixel-Art Battle Tiles & Environment Props!
1) assets/sprites/battle_tiles.png (512x192 = 8 cols x 3 rows of 64x64 @ 16x16 logical x4 Nearest!)
   Rows = 3 Selectable Home Chapters:
     Row 0: 1-1 晨曦草地 (Sunlit Meadow)
     Row 1: 1-2 露珠花林 (Dewdrop Blossom Grove)
     Row 2: 1-3 史莱姆王座 (Golden Slime Throne)
   Cols (each 64x64):
     0: Turf A (clean rich grass/ground with subtle pixel texture)
     1: Turf B (tufted grass blades + clover/pebble detail)
     2: Turf C (sunlit floral/petal accent turf)
     3: Path Horizontal/Crossroad (stepped cobblestone / warm sandstone bricks!)
     4: Path Edge/Border (pebble trim brick)
     5: Plaza Core Tile (ornate carved stone tile)
     6: Plaza Gold Rune Center Tile (sacred golden inlaid emblem)
     7: Deep Perimeter Forest/Citadel Tile
2) assets/sprites/env_atlas.png (512x64 = 8 crisp 32x32 @ 2x Nearest props matching #2b1812 palette!)
"""
from PIL import Image

OUT = "/home/antigravity/PixelPackGodot/assets/sprites"

def hc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

INK = hc("#2b1812")
WHT = hc("#fffef7")

def pset(px, x, y, c, sz=16):
    if 0 <= x < sz and 0 <= y < sz:
        px[x, y] = c

def rect(px, x0, y0, x1, y1, c, sz=16):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            pset(px, x, y, c, sz)

def add_outline(im, outline_col=INK):
    w, h = im.size
    src = im.copy()
    sp = src.load()
    dp = im.load()
    for y in range(h):
        for x in range(w):
            if sp[x, y][3] > 0:
                continue
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and sp[nx, ny][3] > 0:
                    dp[x, y] = outline_col
                    break

def make_biome_tiles():
    # 3 rows x 8 cols of 64x64 (each drawn at 16x16 logical and upscaled 4x Nearest)
    biomes = [
        # 0: 1-1 晨曦草地 (Sunlit Meadow)
        {
            "g_hi": hc("#9ee36b"), "g_mid": hc("#76c456"), "g_lo": hc("#54a142"), "g_dk": hc("#3a7a36"),
            "fl1": hc("#fff7c2"), "fl2": hc("#ff9ec4"), "fl_c": hc("#f2a629"),
            "rd_hi": hc("#f7e3ba"), "rd_mid": hc("#e0c18d"), "rd_lo": hc("#b5905c"), "rd_ln": hc("#8a683e"),
            "pl_hi": hc("#fff2d4"), "pl_mid": hc("#ebd3a7"), "pl_lo": hc("#c4a370"),
            "rune": hc("#f5b832"), "rune_hi": hc("#fff5a8"),
        },
        # 1: 1-2 露珠花林 (Dewdrop Blossom Grove)
        {
            "g_hi": hc("#7ce8b8"), "g_mid": hc("#4cc494"), "g_lo": hc("#2f9674"), "g_dk": hc("#1e6e59"),
            "fl1": hc("#ffd1e8"), "fl2": hc("#b8f3ff"), "fl_c": hc("#ff78b4"),
            "rd_hi": hc("#f2eafc"), "rd_mid": hc("#d4c4eb"), "rd_lo": hc("#9d8ab8"), "rd_ln": hc("#6d5c8a"),
            "pl_hi": hc("#eefaff"), "pl_mid": hc("#cce8f5"), "pl_lo": hc("#8bb4cc"),
            "rune": hc("#42c5f5"), "rune_hi": hc("#e3fbff"),
        },
        # 2: 1-3 史莱姆王座 (Golden Slime Throne)
        {
            "g_hi": hc("#e8c868"), "g_mid": hc("#c79d46"), "g_lo": hc("#99702d"), "g_dk": hc("#69461d"),
            "fl1": hc("#ffe875"), "fl2": hc("#ff7a7a"), "fl_c": hc("#fff8cc"),
            "rd_hi": hc("#fce4c2"), "rd_mid": hc("#d9b184"), "rd_lo": hc("#a87b52"), "rd_ln": hc("#6e492e"),
            "pl_hi": hc("#fff0c7"), "pl_mid": hc("#e8c072"), "pl_lo": hc("#b37f36"),
            "rune": hc("#e63e5c"), "rune_hi": hc("#ffe066"),
        },
    ]

    sheet = Image.new("RGBA", (512, 192), (0, 0, 0, 0))

    for r_idx, pal in enumerate(biomes):
        def put_t(col, im16):
            sheet.paste(im16.resize((64, 64), Image.NEAREST), (col * 64, r_idx * 64))

        # Col 0: Turf A (subtle sunlit pixel patches)
        t0 = Image.new("RGBA", (16, 16), pal["g_mid"])
        p = t0.load()
        for (x, y) in [(2, 3), (3, 3), (11, 5), (12, 5), (5, 11), (6, 11), (13, 13)]:
            pset(p, x, y, pal["g_hi"])
        for (x, y) in [(1, 8), (8, 2), (9, 2), (14, 9), (4, 14)]:
            pset(p, x, y, pal["g_lo"])
        put_t(0, t0)

        # Col 1: Turf B (crisp pixel grass blades!)
        t1 = t0.copy()
        p = t1.load()
        for (bx, by) in [(3, 6), (10, 12), (12, 4)]:
            pset(p, bx, by, pal["g_lo"])
            pset(p, bx - 1, by - 1, pal["g_hi"])
            pset(p, bx + 1, by - 1, pal["g_hi"])
            pset(p, bx, by - 2, pal["g_hi"])
        put_t(1, t1)

        # Col 2: Turf C (pixel clover & tiny blossoms!)
        t2 = t0.copy()
        p = t2.load()
        # Blossom 1
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            pset(p, 5 + dx, 5 + dy, pal["fl1"])
        pset(p, 5, 5, pal["fl_c"])
        # Blossom 2
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            pset(p, 11 + dx, 11 + dy, pal["fl2"])
        pset(p, 11, 11, pal["fl_c"])
        put_t(2, t2)

        # Col 3: Stepped Cobblestone Brick Path!
        t3 = Image.new("RGBA", (16, 16), pal["rd_ln"])
        p = t3.load()
        # Brick stones in staggered 2-row cobblestone layout
        bricks = [
            (1, 1, 6, 6), (8, 1, 14, 6),
            (0, 8, 3, 14), (5, 8, 11, 14), (13, 8, 15, 14),
        ]
        for x0, y0, x1, y1 in bricks:
            rect(p, x0, y0, x1, y1, pal["rd_mid"])
            rect(p, x0, y0, x1 - 1, y0, pal["rd_hi"])
            pset(p, x0, y0 + 1, pal["rd_hi"])
            rect(p, x0, y1, x1, y1, pal["rd_lo"])
        put_t(3, t3)

        # Col 4: Path Stone Border / Curb
        t4 = Image.new("RGBA", (16, 16), pal["g_lo"])
        p = t4.load()
        rect(p, 1, 1, 14, 14, pal["rd_lo"])
        rect(p, 2, 2, 13, 13, pal["rd_mid"])
        rect(p, 2, 2, 12, 3, pal["rd_hi"])
        # Tiny corner moss tufts
        pset(p, 1, 1, pal["g_hi"]); pset(p, 14, 14, pal["g_hi"])
        put_t(4, t4)

        # Col 5: Ornate Plaza Flagstone Tile
        t5 = Image.new("RGBA", (16, 16), pal["pl_lo"])
        p = t5.load()
        rect(p, 1, 1, 14, 14, pal["pl_mid"])
        rect(p, 1, 1, 13, 2, pal["pl_hi"])
        rect(p, 1, 1, 2, 13, pal["pl_hi"])
        rect(p, 4, 4, 11, 11, pal["pl_lo"])
        rect(p, 5, 5, 10, 10, pal["pl_mid"])
        pset(p, 5, 5, pal["pl_hi"])
        put_t(5, t5)

        # Col 6: Plaza Golden Inlaid Emblem Tile
        t6 = t5.copy()
        p = t6.load()
        rect(p, 3, 3, 12, 12, pal["rune"])
        rect(p, 4, 4, 11, 11, pal["pl_hi"])
        # Pixel star diamond in center!
        rect(p, 6, 7, 9, 8, pal["rune"])
        rect(p, 7, 6, 8, 9, pal["rune"])
        rect(p, 7, 7, 8, 8, pal["rune_hi"])
        put_t(6, t6)

        # Col 7: Deep Perimeter Forest/Border Tile
        t7 = Image.new("RGBA", (16, 16), pal["g_dk"])
        p = t7.load()
        for (x, y) in [(2, 2), (3, 2), (9, 5), (10, 5), (4, 11), (12, 12)]:
            pset(p, x, y, pal["g_lo"])
        for (x, y) in [(6, 7), (13, 3), (2, 13)]:
            pset(p, x, y, pal["g_mid"])
        put_t(7, t7)

    sheet.save(f"{OUT}/battle_tiles.png")
    print("Generated 3-biome 100% pixel-art battle_tiles.png (512x192)!")

def make_env_props():
    # Regenerate env_atlas.png (512x64 = 8 x 64x64 @ 32x32 logical x2 Nearest) with unified #2b1812 outline!
    sheet = Image.new("RGBA", (512, 64), (0, 0, 0, 0))

    def put_p(idx, im32, outline=True):
        if outline:
            add_outline(im32, INK)
        sheet.paste(im32.resize((64, 64), Image.NEAREST), (idx * 64, 0))

    def ell(px, cx, cy, rx, ry, c):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    pset(px, x, y, c, 32)

    # 0: Crisp Pixel Sunlit Oak Tree
    t0 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t0.load()
    rect(p, 13, 19, 18, 29, hc("#8c4f28"), 32)
    rect(p, 14, 20, 16, 28, hc("#b8713d"), 32)
    rect(p, 11, 27, 20, 29, hc("#6b391a"), 32)
    ell(p, 16, 16, 11.2, 7.6, hc("#2d7536"))
    ell(p, 16, 13, 10.2, 7.4, hc("#4eb046"))
    ell(p, 15, 9, 7.8, 5.4, hc("#7fd656"))
    ell(p, 10, 13, 5.2, 4.4, hc("#64c44b"))
    ell(p, 21, 13, 5.2, 4.4, hc("#53b548"))
    for (x, y) in [(11, 6), (14, 5), (17, 7), (10, 11), (19, 10)]:
        rect(p, x, y, x + 1, y + 1, hc("#b8f272"), 32)
    for (x, y) in [(9, 14), (21, 13), (15, 8)]:
        pset(p, x, y, hc("#fff085"), 32)
    put_p(0, t0)

    # 1: Crisp Pixel Berry Bush
    t1 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t1.load()
    ell(p, 16, 20, 11.0, 8.0, hc("#2d7536"))
    ell(p, 16, 17, 10.0, 7.4, hc("#52b348"))
    ell(p, 15, 13, 6.8, 5.2, hc("#85db5a"))
    for (x, y, c) in [(9, 16, hc("#ff5e8c")), (19, 14, hc("#ff5e8c")), (15, 20, hc("#ffd447")), (22, 19, hc("#ff5e8c")), (12, 12, hc("#fff08c"))]:
        rect(p, x, y, x + 1, y + 1, c, 32)
        pset(p, x, y, WHT, 32)
    put_p(1, t1)

    # 2: Crisp Wooden Fence Pillar
    t2 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t2.load()
    rect(p, 11, 8, 20, 28, hc("#8c4f28"), 32)
    rect(p, 12, 9, 16, 27, hc("#ba733e"), 32)
    rect(p, 10, 6, 21, 10, hc("#d99252"), 32)
    rect(p, 4, 14, 27, 19, hc("#a86231"), 32)
    rect(p, 5, 15, 26, 16, hc("#d99252"), 32)
    put_p(2, t2)

    # 3: Swaying Pixel Grass Tuft
    t3 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t3.load()
    for (x0, y0, dx, h) in [(16, 27, -1, 14), (16, 27, 0, 17), (16, 27, 1, 14), (13, 27, -1, 9), (19, 27, 1, 9)]:
        for k in range(h):
            bx = x0 + (dx * k) // 2
            by = y0 - k
            pset(p, bx, by, hc("#8be05a") if k > h // 2 else hc("#49a642"), 32)
            pset(p, bx + 1, by, hc("#367d36"), 32)
    rect(p, 12, 26, 20, 28, hc("#367d36"), 32)
    put_p(3, t3, outline=False)

    # 4: Wildflower Grass Tuft
    t4 = t3.copy()
    p = t4.load()
    for (fx, fy, fc) in [(9, 13, hc("#fffef0")), (22, 13, hc("#ff9ec4")), (16, 9, hc("#ffe866"))]:
        rect(p, fx - 2, fy, fx + 2, fy, fc, 32)
        rect(p, fx, fy - 2, fx, fy + 2, fc, 32)
        pset(p, fx, fy, hc("#f09a1a"), 32)
    put_p(4, t4, outline=False)

    # 5: Mossy Meadow Stone Cluster
    t5 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t5.load()
    ell(p, 16, 21, 10.0, 6.8, hc("#7d858c"))
    ell(p, 15, 19, 8.6, 5.4, hc("#b0b8bf"))
    ell(p, 13, 16, 4.8, 2.8, hc("#dde4e8"))
    ell(p, 18, 15, 5.8, 2.8, hc("#54b346"))
    ell(p, 18, 14, 3.6, 1.6, hc("#94e362"))
    put_p(5, t5)

    # 6: Crisp Pixel Breeze Speed Rune Pad!
    t6 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t6.load()
    for y in range(32):
        for x in range(32):
            d = ((x - 15.5) ** 2 + (y - 15.5) ** 2) ** 0.5
            if 11.2 <= d <= 14.2:
                pset(p, x, y, hc("#29b89c"), 32)
            elif 9.6 <= d < 11.2:
                pset(p, x, y, hc("#c2fff0"), 32)
    # Crisp pixel double chevron arrows pointing up!
    for k in range(7):
        rect(p, 15 - k, 10 + k, 16 - k, 11 + k, hc("#fff799"), 32)
        rect(p, 15 + k, 10 + k, 16 + k, 11 + k, hc("#fff799"), 32)
    for k in range(5):
        rect(p, 15 - k, 17 + k, 16 - k, 18 + k, hc("#8cffdf"), 32)
        rect(p, 15 + k, 17 + k, 16 + k, 18 + k, hc("#8cffdf"), 32)
    put_p(6, t6, outline=False)

    # 7: Royal Golden Slime King Crown!
    t7 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = t7.load()
    rect(p, 5, 18, 26, 25, hc("#f0a81a"), 32)
    rect(p, 5, 22, 26, 25, hc("#b86b0e"), 32)
    rect(p, 6, 19, 25, 20, hc("#fff085"), 32)
    # 3 Crown Spires
    for k in range(8):
        rect(p, 5, 18 - k, 8 - k // 3, 18 - k, hc("#ffd23f"), 32)
        rect(p, 23 + k // 3, 18 - k, 26, 18 - k, hc("#ffd23f"), 32)
    for k in range(11):
        w = max(0, 4 - k // 2)
        rect(p, 15 - w, 18 - k, 16 + w, 18 - k, hc("#ffe052") if k < 7 else hc("#fff7b2"), 32)
    # Royal Ruby & Sapphire Gems!
    rect(p, 14, 15, 17, 19, hc("#ff3d6e"), 32)
    pset(p, 15, 16, WHT, 32)
    rect(p, 8, 19, 10, 21, hc("#42c5ff"), 32)
    pset(p, 8, 19, WHT, 32)
    rect(p, 21, 19, 23, 21, hc("#42c5ff"), 32)
    pset(p, 21, 19, WHT, 32)
    put_p(7, t7)

    sheet.save(f"{OUT}/env_atlas.png")
    print("Generated unified 32x32 pixel-art env_atlas.png (512x64)!")

if __name__ == "__main__":
    make_biome_tiles()
    make_env_props()
