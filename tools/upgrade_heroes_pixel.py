#!/usr/bin/env python3
"""
Upgrades hero pixel art & builds cohesive World Flipper x Sephiria hub diorama props:
1. assets/sprites/heroes_atlas.png (768x128: 6 heroes @ 128x128, crisp 64x64 logical x2 Nearest)
   Order: 0=bunny_knight, 1=owl_mage, 2=fox_ranger, 3=red_panda, 4=cat_rogue, 5=lamb_oracle
2. assets/sprites/heroes_anim.png  (768x768: 6 cols x 6 rows @ 128x128)
   Row 0: Idle / breath base
   Row 1: Cute blink + cozy squash breath + blush
   Row 2: Cheerful hop / stride 1 + scarf/weapon lift
   Row 3: Bouncy landing cushion squash
   Row 4: Opposite stride / coiled attack windup + weapon charge glint
   Row 5: Heroic strike lunge + elemental weapon flare & sparkles
3. assets/sprites/hub_props.png    (512x256: floating islands, windmill, flags, lanterns, clouds, islets)
"""
import math
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = "/home/antigravity/PixelPackGodot"
RAW_HEROES = os.path.join(ROOT, "assets", "raw", "sephiria_heroes_sheet_1795881366913.jpg")
OUT_DIR = os.path.join(ROOT, "assets", "sprites")

# Warm Sephiria / World Flipper espresso ink (never harsh pure black!)
INK = (56, 33, 23, 255)        # #382117
INK_SOFT = (88, 54, 38, 255)   # #583626
WHITE = (255, 254, 248, 255)


def clamp_byte(v: float) -> int:
    return max(0, min(255, int(round(v))))


def lerp_rgb(c1, c2, t: float):
    return (
        clamp_byte(c1[0] + (c2[0] - c1[0]) * t),
        clamp_byte(c1[1] + (c2[1] - c1[1]) * t),
        clamp_byte(c1[2] + (c2[2] - c1[2]) * t),
        255,
    )


def boost_warm_vibrance(r: int, g: int, b: int):
    """Give cozy Sephiria / World Flipper warmth & clean saturation without clipping whites."""
    mx = max(r, g, b)
    mn = min(r, g, b)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Snap muddy blackish/dark-brown pixels to clean warm espresso ink
    if lum < 54 and mx < 76:
        return INK[:3]
    if lum < 78 and (mx - mn) < 30:
        return INK_SOFT[:3]

    # Gentle vibrance boost on mid-saturation colors
    avg = (r + g + b) / 3.0
    sat_boost = 1.13 if lum < 225 else 1.04
    nr = avg + (r - avg) * sat_boost
    ng = avg + (g - avg) * sat_boost
    nb = avg + (b - avg) * sat_boost

    # Slight warm sunlight lift on highlights
    if lum > 185:
        nr += 4
        ng += 2
    return (clamp_byte(nr), clamp_byte(ng), clamp_byte(nb))


def remove_black_bg(img: Image.Image, thresh: int = 28, feather: int = 44) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = bytearray(w * h)
    q = deque()

    def is_bg(r, g, b):
        return max(r, g, b) <= thresh

    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*px[x, y][:3]):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg(*px[x, y][:3]):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx] and is_bg(*px[nx, ny][:3]):
                    visited[idx] = 1
                    q.append((nx, ny))

    # Strip 1-2px dark JPEG halo around transparent edge
    for _ in range(2):
        to_clear = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if max(r, g, b) <= feather:
                    if (
                        px[x - 1, y][3] == 0
                        or px[x + 1, y][3] == 0
                        or px[x, y - 1][3] == 0
                        or px[x, y + 1][3] == 0
                    ):
                        to_clear.append((x, y))
        for x, y in to_clear:
            px[x, y] = (0, 0, 0, 0)

    return rgba


def sample_to_64(sub: Image.Image, pad: int = 3) -> Image.Image:
    """Downsample cleaned raw hero into a super-crisp 64x64 logical pixel sprite (bottom-aligned)."""
    bbox = sub.getbbox()
    if not bbox:
        return Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    cropped = sub.crop(bbox)
    sw, sh = cropped.size
    target = 64 - pad * 2
    scale = min(target / sw, target / sh)
    nw = max(8, int(round(sw * scale)))
    nh = max(8, int(round(sh * scale)))

    # Box downsampling averages out JPEG speckle, then threshold alpha cleanly
    small = cropped.resize((nw, nh), Image.Resampling.BOX)
    spx = small.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = spx[x, y]
            if a < 130:
                spx[x, y] = (0, 0, 0, 0)
            else:
                nr, ng, nb = boost_warm_vibrance(r, g, b)
                spx[x, y] = (nr, ng, nb, 255)

    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ox = (64 - nw) // 2
    oy = 64 - pad - nh
    out.paste(small, (ox, oy), small)
    return out


def clean_stray_pixels(img: Image.Image) -> Image.Image:
    """Remove isolated 1-pixel specks in transparent space."""
    w, h = img.size
    out = img.copy()
    px = img.load()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                continue
            nbrs = 0
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 200:
                    nbrs += 1
            if nbrs == 0:
                opx[x, y] = (0, 0, 0, 0)
    return out


def add_outline(img: Image.Image, col=INK, overwrite_dark_edge: bool = False) -> Image.Image:
    """Add crisp 4-connected 1px warm-espresso outline."""
    w, h = img.size
    px = img.load()
    out = img.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 200:
                if overwrite_dark_edge:
                    r, g, b, _ = px[x, y]
                    lum = 0.299 * r + 0.587 * g + 0.114 * b
                    if lum < 64:
                        opx[x, y] = col
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 200:
                    opx[x, y] = col
                    break
    return out


def quantize_palette(img: Image.Image, max_colors: int = 34) -> Image.Image:
    """Crisp pixel-art palette consolidation while preserving exact transparency & INK."""
    w, h = img.size
    px = img.load()
    rgb_canvas = Image.new("RGB", (w, h), (255, 0, 255))
    rpx = rgb_canvas.load()
    mask = [[False] * w for _ in range(h)]
    is_ink = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 200:
                mask[y][x] = True
                if (r, g, b) == INK[:3] or (0.299 * r + 0.587 * g + 0.114 * b) < 58:
                    is_ink[y][x] = True
                    rpx[x, y] = INK[:3]
                else:
                    rpx[x, y] = (r, g, b)
    q = rgb_canvas.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    qpx = q.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            if is_ink[y][x]:
                opx[x, y] = INK
            else:
                r, g, b = qpx[x, y]
                opx[x, y] = (r, g, b, 255)
    return out


def apply_thick_paint_lighting(img: Image.Image) -> Image.Image:
    """
    Add World Flipper / Sephiria 3D pixel shading:
    - Top-left sunlit rim highlight just inside upper edges
    - Bottom-right warm shadow depth just inside lower edges
    """
    w, h = img.size
    px = img.load()
    out = img.copy()
    opx = out.load()

    def is_ink_or_empty(x, y):
        if x < 0 or x >= w or y < 0 or y >= h:
            return True
        r, g, b, a = px[x, y]
        if a < 200:
            return True
        return (0.299 * r + 0.587 * g + 0.114 * b) < 62

    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if lum < 66:
                continue  # Keep ink lines intact

            above_edge = is_ink_or_empty(x, y - 1)
            left_edge = is_ink_or_empty(x - 1, y)
            below_edge = is_ink_or_empty(x, y + 1)
            right_edge = is_ink_or_empty(x + 1, y)

            # Top-left sunlight rim highlight
            if (above_edge or (above_edge and left_edge)) and not below_edge and lum < 245:
                opx[x, y] = lerp_rgb((r, g, b), (255, 250, 224), 0.24)
            # Bottom-right warm shadow volume
            elif (below_edge and not above_edge) or (right_edge and below_edge):
                # Warm shadow tint (deep cozy umber-plum instead of dull grey)
                opx[x, y] = lerp_rgb((r, g, b), (92, 54, 46), 0.20)

    return out


def detect_eye_centers_64(img: Image.Image, search_boxes: list):
    """Find dark eye cluster center inside each search box on 64x64 sprite."""
    px = img.load()
    centers = []
    for (x0, y0, x1, y1) in search_boxes:
        pts = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                r, g, b, a = px[x, y]
                if a > 200 and (0.299 * r + 0.587 * g + 0.114 * b) < 88:
                    pts.append((x, y))
        if pts:
            xs = [p[0] for p in pts]
            ys = [p[1] for p in pts]
            centers.append((min(xs), min(ys), max(xs), max(ys)))
        else:
            centers.append((x0 + 1, y0 + 1, x1 - 2, y1 - 2))
    return centers


def polish_eyes_and_blush(img: Image.Image, eye_boxes_64: list, blush_col=(255, 148, 162, 255)) -> Image.Image:
    """
    Give every hero sparkling World Flipper eyes:
    - Crisp #382117 eye pixels
    - 1-logical-pixel gleaming white specular dot in upper-left of each eye
    - Soft warm rosy cheek blush right below outer edge of each eye
    """
    out = img.copy()
    px = out.load()
    w, h = out.size
    rects = detect_eye_centers_64(out, eye_boxes_64)
    for idx, (ex0, ey0, ex1, ey1) in enumerate(rects):
        # Ensure solid clean 2x3 or 2x2 eye core in warm espresso
        cx = (ex0 + ex1) // 2
        cy = (ey0 + ey1) // 2
        for y in range(max(0, ey0), min(h, ey1 + 1)):
            for x in range(max(0, ex0), min(w, ex1 + 1)):
                r, g, b, a = px[x, y]
                if a > 200 and (0.299 * r + 0.587 * g + 0.114 * b) < 105:
                    px[x, y] = INK
        # Gleaming top-left eye specular sparkle!
        gx = ex0
        gy = ey0
        if 0 <= gx < w and 0 <= gy < h and px[gx, gy][3] > 200:
            px[gx, gy] = (255, 255, 252, 255)

        # Cute rosy pixel blush beneath outer cheek
        bx = (ex0 - 2) if idx == 0 else (ex1 + 1)
        by = ey1 + 1
        for dx in (0, 1):
            tx = bx + dx
            if 0 <= tx < w and 0 <= by < h and px[tx, by][3] > 200:
                r, g, b, _ = px[tx, by]
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if lum > 95:  # Don't paint over dark outlines
                    px[tx, by] = lerp_rgb((r, g, b), blush_col[:3], 0.52)
    return out


def polish_hero_accessories(img: Image.Image, hero_idx: int) -> Image.Image:
    """Add crisp hand-crafted weapon gleams, sparkles, and vibrant highlights on 64x64 canvas."""
    out = img.copy()
    px = out.load()
    w, h = out.size

    def set_if_opaque(x, y, col, blend=1.0):
        if 0 <= x < w and 0 <= y < h and px[x, y][3] > 200:
            if blend >= 0.99:
                px[x, y] = col
            else:
                px[x, y] = lerp_rgb(px[x, y][:3], col[:3], blend)

    def draw_tiny_star(cx, cy, core, glow):
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                px[nx, ny] = glow
        if 0 <= cx < w and 0 <= cy < h:
            px[cx, cy] = core

    if hero_idx == 0:  # Bunny Knight: golden-sky blade glint + shield polish
        set_if_opaque(7, 29, WHITE, 0.9)
        set_if_opaque(9, 31, (255, 245, 165, 255), 0.85)
        set_if_opaque(11, 33, WHITE, 0.85)
        draw_tiny_star(5, 25, WHITE, (140, 232, 255, 255))
        # Shield metallic rim specular
        set_if_opaque(46, 39, (255, 238, 192, 255), 0.75)
        set_if_opaque(48, 38, WHITE, 0.65)
    elif hero_idx == 1:  # Owl Mage: glowing mint-cyan lightning wand sparkles
        draw_tiny_star(50, 12, WHITE, (92, 246, 212, 255))
        draw_tiny_star(57, 22, WHITE, (118, 250, 224, 255))
        set_if_opaque(53, 18, WHITE, 0.9)
        set_if_opaque(52, 21, (148, 255, 232, 255), 0.9)
    elif hero_idx == 2:  # Fox Ranger: sparkling crystal frost bow glints
        draw_tiny_star(57, 25, WHITE, (124, 232, 255, 255))
        draw_tiny_star(56, 48, WHITE, (132, 238, 255, 255))
        set_if_opaque(52, 34, WHITE, 0.85)
        set_if_opaque(50, 44, (176, 246, 255, 255), 0.85)
    elif hero_idx == 3:  # Red Panda: bubbling sunlit alchemy flask
        draw_tiny_star(55, 16, WHITE, (255, 184, 72, 255))
        set_if_opaque(52, 27, WHITE, 0.92)
        set_if_opaque(53, 28, (255, 244, 178, 255), 0.88)
        set_if_opaque(56, 31, (255, 230, 118, 255), 0.85)
    elif hero_idx == 4:  # Cat Rogue: gleaming violet-silver twin daggers
        draw_tiny_star(58, 26, WHITE, (206, 160, 255, 255))
        set_if_opaque(54, 33, WHITE, 0.9)
        set_if_opaque(56, 30, WHITE, 0.9)
        set_if_opaque(26, 46, WHITE, 0.85)
        set_if_opaque(29, 46, (226, 206, 255, 255), 0.8)
    elif hero_idx == 5:  # Lamb Oracle: radiant honey-gold star staff sparkles
        draw_tiny_star(58, 6, WHITE, (255, 224, 96, 255))
        draw_tiny_star(51, 16, WHITE, (255, 232, 128, 255))
        set_if_opaque(55, 13, WHITE, 0.95)
        set_if_opaque(56, 14, (255, 244, 152, 255), 0.88)

    return out


def make_blink_64(img: Image.Image, eye_boxes_64: list) -> Image.Image:
    """Replace eyes with adorable curved happy blink lines (^ ^ / - -) & rosy blush!"""
    out = img.copy()
    px = out.load()
    w, h = out.size
    rects = detect_eye_centers_64(out, eye_boxes_64)

    for idx, (ex0, ey0, ex1, ey1) in enumerate(rects):
        # Sample surrounding skin color cleanly
        skin_samples = []
        for y in range(max(0, ey0 - 2), min(h, ey1 + 3)):
            for x in range(max(0, ex0 - 2), min(w, ex1 + 3)):
                if ex0 <= x <= ex1 and ey0 <= y <= ey1:
                    continue
                r, g, b, a = px[x, y]
                if a > 200 and (0.299 * r + 0.587 * g + 0.114 * b) > 135:
                    skin_samples.append((r, g, b))
        if skin_samples:
            skin_samples.sort()
            skin = skin_samples[len(skin_samples) // 2] + (255,)
        else:
            skin = (255, 242, 224, 255)

        # Fill ONLY the dark eye pixels (and never touch face outline!)
        for y in range(max(0, ey0), min(h, ey1 + 1)):
            for x in range(max(0, ex0), min(w, ex1 + 1)):
                r, g, b, a = px[x, y]
                if a > 200 and (0.299 * r + 0.587 * g + 0.114 * b) < 110:
                    px[x, y] = skin

        # Draw adorable warm-espresso closed eyelid curve
        mid_y = (ey0 + ey1) // 2 + 1
        span_x0 = ex0
        span_x1 = max(ex0 + 2, ex1)
        for x in range(max(0, span_x0), min(w, span_x1 + 1)):
            cy = mid_y - (1 if (x > span_x0 and x < span_x1) else 0)
            if 0 <= cy < h and px[x, cy][3] > 200:
                px[x, cy] = INK

        # Extra-warm blush when blinking!
        bx = (ex0 - 2) if idx == 0 else (ex1 + 1)
        by = ey1 + 1
        for dx in (0, 1):
            tx = bx + dx
            if 0 <= tx < w and 0 <= by < h and px[tx, by][3] > 200:
                r, g, b, _ = px[tx, by]
                if (0.299 * r + 0.587 * g + 0.114 * b) > 95:
                    px[tx, by] = lerp_rgb((r, g, b), (255, 128, 152), 0.62)

    return out


def nearest_squash_64(tile: Image.Image, sx: float, sy: float, dx: int = 0, dy: int = 0, rot_deg: float = 0.0) -> Image.Image:
    """Pixel-perfect Nearest squash/stretch anchored to foot baseline on 64x64 grid (clamped so top never clips!)."""
    w, h = tile.size
    bbox = tile.getbbox()
    if not bbox:
        return tile.copy()
    foot_y = bbox[3] - 1
    cx = (bbox[0] + bbox[2]) // 2

    nw = max(8, int(round(w * sx)))
    nh = max(8, int(round(h * sy)))
    scaled = tile.resize((nw, nh), Image.Resampling.NEAREST)
    if abs(rot_deg) > 0.1:
        scaled = scaled.rotate(rot_deg, resample=Image.Resampling.NEAREST, expand=True)

    sbbox = scaled.getbbox()
    if not sbbox:
        return tile.copy()
    s_top = sbbox[1]
    s_foot = sbbox[3] - 1
    s_cx = (sbbox[0] + sbbox[2]) // 2

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = cx - s_cx + dx
    py = foot_y - s_foot + dy
    # Ensure head/ears never clip above y=1!
    if py + s_top < 1:
        py = 1 - s_top
    out.paste(scaled, (px, py), scaled)
    return out


def seamless_step_warp_64(tile: Image.Image, lift_left: bool, amp_px: float = 3.2, waist_y: float = 38.0) -> Image.Image:
    """Inverse-mapped seamless stride + subtle scarf/ear sway on 64x64 grid (ZERO seams!)."""
    w, h = tile.size
    px = tile.load()
    bbox = tile.getbbox()
    if not bbox:
        return tile.copy()
    mid_x = (bbox[0] + bbox[2]) * 0.5
    half_w = max(8.0, (bbox[2] - bbox[0]) * 0.5)

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for y in range(h):
        lower_t = max(0.0, min(1.0, (y - waist_y) / max(1.0, 60.0 - waist_y)))
        upper_t = max(0.0, min(1.0, (waist_y - y) / max(1.0, waist_y)))
        for x in range(w):
            nx = max(-1.0, min(1.0, (x - mid_x) / (half_w * 0.65)))
            side_sign = -nx if lift_left else nx
            dy = side_sign * amp_px * lower_t
            dx = (1.3 if lift_left else -1.3) * (upper_t ** 1.4) + side_sign * 1.1 * lower_t
            sy = int(round(y + dy))
            sx = int(round(x - dx))
            if 0 <= sx < w and 0 <= sy < h:
                opx[x, y] = px[sx, sy]
    return out


def add_attack_elemental_flare_64(img: Image.Image, hero_idx: int, is_windup: bool = False) -> Image.Image:
    """
    Add vibrant, hero-specific pixel-art elemental weapon flare on Row 4 (charge glint) and Row 5 (burst strike!).
    """
    out = img.copy()
    d = ImageDraw.Draw(out)
    px = out.load()
    w, h = out.size

    def star(cx, cy, rad, col_outer, col_core=WHITE):
        for t in range(-rad, rad + 1):
            if 0 <= cx + t < w and 0 <= cy < h:
                px[cx + t, cy] = col_outer if abs(t) > 1 else col_core
            if 0 <= cx < w and 0 <= cy + t < h:
                px[cx, cy + t] = col_outer if abs(t) > 1 else col_core
        if rad >= 3:
            for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
                if 0 <= cx + dx < w and 0 <= cy + dy < h:
                    px[cx + dx, cy + dy] = col_outer

    if is_windup:
        charge_spots = [
            (8, 27, (112, 224, 255, 255)),   # Bunny sword
            (53, 15, (86, 246, 210, 255)),   # Owl wand
            (55, 31, (112, 232, 255, 255)),  # Fox bow
            (54, 21, (255, 178, 64, 255)),   # Red panda flask
            (55, 28, (200, 146, 255, 255)),  # Cat dagger
            (56, 11, (255, 216, 78, 255)),   # Lamb star wand
        ]
        cx, cy, col = charge_spots[hero_idx]
        star(cx, cy, 3, col)
        return out

    # Row 5: Bright warm rim flash on hero body + heroic elemental weapon burst!
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 200 and (0.299 * r + 0.587 * g + 0.114 * b) > 66:
                px[x, y] = lerp_rgb((r, g, b), (255, 250, 224), 0.14)

    if hero_idx == 0:  # Bunny Knight: Sky-cyan crescent sword glint!
        d.arc([1, 12, 26, 46], 115, 250, fill=(44, 168, 244, 255), width=3)
        d.arc([2, 13, 25, 45], 125, 240, fill=(138, 236, 255, 255), width=2)
        d.arc([3, 14, 24, 44], 135, 230, fill=WHITE, width=1)
        star(6, 18, 3, (96, 226, 255, 255))
        star(4, 34, 2, (255, 232, 120, 255))
    elif hero_idx == 1:  # Owl Mage: Mint-teal lightning crackle!
        d.line([(46, 6), (53, 11), (49, 15), (58, 21), (53, 26)], fill=(24, 178, 156, 255), width=3)
        d.line([(46, 6), (53, 11), (49, 15), (58, 21), (53, 26)], fill=(120, 255, 226, 255), width=1)
        star(56, 10, 4, (86, 246, 212, 255))
        star(48, 22, 2, (124, 255, 230, 255))
    elif hero_idx == 2:  # Fox Ranger: Icy frost-crystal burst on bow!
        d.arc([42, 18, 62, 50], -70, 75, fill=(42, 164, 236, 255), width=2)
        d.arc([43, 19, 61, 49], -60, 65, fill=(154, 242, 255, 255), width=1)
        star(58, 24, 4, (108, 230, 255, 255))
        star(57, 42, 3, (148, 244, 255, 255))
    elif hero_idx == 3:  # Red Panda: Organic rising sunfire alchemy flames & sparks!
        d.polygon([(53, 18), (56, 7), (59, 18)], fill=(242, 92, 38, 255))
        d.polygon([(54, 17), (56, 10), (58, 17)], fill=(255, 206, 74, 255))
        d.line([(56, 12), (56, 16)], fill=WHITE, width=1)
        star(51, 13, 3, (255, 164, 52, 255))
        star(60, 15, 2, (255, 224, 96, 255))
        star(58, 23, 2, (255, 134, 46, 255))
    elif hero_idx == 4:  # Cat Rogue: Violet twin-dagger cross flash!
        d.line([(48, 20), (61, 33)], fill=(152, 86, 240, 255), width=2)
        d.line([(61, 20), (48, 33)], fill=(208, 156, 255, 255), width=2)
        d.line([(50, 22), (59, 31)], fill=WHITE, width=1)
        d.line([(59, 22), (50, 31)], fill=WHITE, width=1)
        star(57, 22, 3, (192, 134, 255, 255))
    elif hero_idx == 5:  # Lamb Oracle: Radiant honey-gold starlight rays!
        for dx, dy in [(-6, -6), (6, -6), (-7, 4), (7, 4)]:
            d.line([(55, 12), (55 + dx, 12 + dy)], fill=(255, 212, 72, 255), width=1)
        star(55, 11, 5, (255, 204, 54, 255))
        star(47, 17, 3, (255, 232, 118, 255))
        star(60, 21, 2, (255, 220, 92, 255))

    return out


def build_upgraded_heroes():
    raw = Image.open(RAW_HEROES).convert("RGBA")
    rw, rh = raw.size
    cols, rows = 3, 2

    # Tight eye boxes on 64x64 logical grid so outlines are NEVER touched during blink
    eye_boxes_64 = {
        0: [(28, 26, 33, 32), (40, 26, 44, 32)],  # Bunny Knight
        1: [(19, 22, 24, 28), (32, 22, 37, 28)],  # Owl Mage
        2: [(29, 26, 34, 31), (41, 25, 45, 31)],  # Fox Ranger
        3: [(27, 27, 32, 33), (36, 27, 41, 33)],  # Red Panda
        4: [(26, 22, 31, 28), (38, 22, 43, 28)],  # Cat Rogue
        5: [(21, 23, 26, 28), (34, 23, 39, 28)],  # Lamb Oracle
    }

    blush_colors = [
        (255, 146, 166, 255),  # Bunny: soft berry pink
        (255, 162, 142, 255),  # Owl: warm peach
        (255, 142, 138, 255),  # Fox: coral blush
        (255, 152, 136, 255),  # Red panda: rosy peach
        (255, 144, 186, 255),  # Cat: sakura pink
        (255, 150, 164, 255),  # Lamb: blossom pink
    ]

    atlas = Image.new("RGBA", (128 * 6, 128), (0, 0, 0, 0))
    anim = Image.new("RGBA", (128 * 6, 128 * 6), (0, 0, 0, 0))

    idx = 0
    for r in range(rows):
        for c in range(cols):
            sub = raw.crop((int(rw * c / cols), int(rh * r / rows), int(rw * (c + 1) / cols), int(rh * (r + 1) / rows)))
            clean = remove_black_bg(sub)
            pad = 4 if idx == 0 else 3
            base64 = sample_to_64(clean, pad=pad)
            base64 = clean_stray_pixels(base64)
            base64 = quantize_palette(base64, max_colors=36)
            base64 = add_outline(base64, INK, overwrite_dark_edge=True)
            base64 = apply_thick_paint_lighting(base64)
            base64 = polish_eyes_and_blush(base64, eye_boxes_64[idx], blush_colors[idx])
            base64 = polish_hero_accessories(base64, idx)

            up_idle = base64.resize((128, 128), Image.Resampling.NEAREST)
            atlas.paste(up_idle, (idx * 128, 0), up_idle)

            # Build 6 silky pixel-perfect animation rows on 64x64 grid, then upscale 2x Nearest
            f0 = base64
            f1 = nearest_squash_64(make_blink_64(base64, eye_boxes_64[idx]), 1.03, 0.96, 0, 0, 0.0)
            f2 = nearest_squash_64(seamless_step_warp_64(base64, True, amp_px=3.4), 0.97, 1.05, 0, -3, -3.5)
            f3 = nearest_squash_64(base64, 1.07, 0.92, 0, 1, 0.0)
            f4 = nearest_squash_64(seamless_step_warp_64(base64, False, amp_px=3.2), 0.97, 1.04, -1, -2, 4.0)
            f4 = add_attack_elemental_flare_64(f4, idx, is_windup=True)
            f5 = nearest_squash_64(base64, 1.07, 1.03, 2, -2, -6.5)
            f5 = add_attack_elemental_flare_64(f5, idx, is_windup=False)

            for row_i, fr64 in enumerate([f0, f1, f2, f3, f4, f5]):
                up = fr64.resize((128, 128), Image.Resampling.NEAREST)
                anim.paste(up, (idx * 128, row_i * 128), up)

            idx += 1

    atlas_path = os.path.join(OUT_DIR, "heroes_atlas.png")
    anim_path = os.path.join(OUT_DIR, "heroes_anim.png")
    atlas.save(atlas_path)
    anim.save(anim_path)
    print("Saved upgraded", atlas_path, atlas.size)
    print("Saved upgraded", anim_path, anim.size)


# ==============================================================================
# COHESIVE WORLD FLIPPER x SEPHIRIA FLOATING ISLAND & HUB PROPS ATLAS (512x256)
# ==============================================================================
def draw_floating_island_64(theme: str) -> Image.Image:
    """
    Draw a lush 64x64 floating pixel island (upscaled x2 to 128x128):
    theme = 'meadow' | 'blossom' | 'royal'
    """
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    if theme == "meadow":
        rock_deep = (132, 82, 52, 255)
        rock_mid = (168, 110, 68, 255)
        rock_lit = (204, 146, 94, 255)
        grass_deep = (64, 142, 66, 255)
        grass_mid = (102, 188, 78, 255)
        grass_top = (146, 222, 98, 255)
        grass_hi = (192, 244, 134, 255)
    elif theme == "blossom":
        rock_deep = (102, 82, 108, 255)
        rock_mid = (138, 112, 142, 255)
        rock_lit = (176, 152, 180, 255)
        grass_deep = (46, 148, 116, 255)
        grass_mid = (78, 194, 144, 255)
        grass_top = (122, 228, 168, 255)
        grass_hi = (182, 250, 206, 255)
    else:  # royal boss island
        rock_deep = (106, 74, 64, 255)
        rock_mid = (146, 104, 86, 255)
        rock_lit = (188, 144, 114, 255)
        grass_deep = (168, 116, 44, 255)
        grass_mid = (214, 166, 74, 255)
        grass_top = (242, 206, 112, 255)
        grass_hi = (255, 240, 174, 255)

    # Tapered stratified rocky underside
    d.polygon([(8, 26), (55, 26), (50, 39), (42, 48), (34, 57), (29, 57), (21, 48), (13, 39)], fill=rock_deep)
    d.polygon([(11, 26), (52, 26), (46, 38), (38, 46), (32, 53), (26, 46), (17, 38)], fill=rock_mid)
    # Sunlit rock facets on left/center
    d.polygon([(14, 28), (30, 28), (27, 41), (18, 36)], fill=rock_lit)
    d.polygon([(33, 29), (45, 29), (41, 37), (35, 39)], fill=rock_lit)
    # Stratified shadow ledges
    d.line([(16, 37), (46, 37)], fill=rock_deep, width=1)
    d.line([(23, 45), (39, 45)], fill=rock_deep, width=1)

    # Floating satellite pebbles below the cliff
    d.rectangle([10, 48, 13, 51], fill=rock_mid)
    d.point((11, 49), fill=rock_lit)
    d.rectangle([49, 46, 52, 49], fill=rock_mid)
    d.point((50, 47), fill=rock_lit)
    d.rectangle([24, 56, 26, 58], fill=rock_mid)

    # Lush turf / platform top oval
    d.ellipse([4, 15, 59, 34], fill=grass_deep)
    d.ellipse([5, 13, 58, 30], fill=grass_mid)
    d.ellipse([9, 14, 54, 27], fill=grass_top)
    d.ellipse([14, 15, 42, 22], fill=grass_hi)

    # Overhanging grassy fringe tufts / trim along rim
    for gx in (9, 16, 24, 33, 42, 50):
        h_tuft = 4 if gx in (16, 33, 50) else 3
        d.rectangle([gx, 27, gx + 3, 27 + h_tuft], fill=grass_deep)
        d.rectangle([gx, 26, gx + 2, 26 + h_tuft - 1], fill=grass_mid)

    # Theme-specific signature details!
    if theme == "meadow":
        # Hanging pixel vines
        d.line([(13, 30), (13, 41)], fill=(76, 162, 68, 255), width=1)
        d.point((12, 35), fill=(116, 206, 92, 255))
        d.point((14, 39), fill=(116, 206, 92, 255))
        d.line([(48, 30), (48, 39)], fill=(76, 162, 68, 255), width=1)
        # Tiny meadow daisies on turf
        for (fx, fy, fc) in [(14, 21, WHITE), (46, 20, (255, 210, 224, 255)), (37, 24, (255, 240, 142, 255)), (22, 18, WHITE)]:
            d.rectangle([fx - 1, fy, fx + 1, fy], fill=fc)
            d.rectangle([fx, fy - 1, fx, fy + 1], fill=fc)
            d.point((fx, fy), fill=(245, 178, 42, 255))
    elif theme == "blossom":
        # Protruding glowing dewdrop crystals underneath!
        d.polygon([(18, 40), (21, 49), (24, 41)], fill=(62, 198, 248, 255))
        d.line([(20, 41), (21, 47)], fill=(204, 250, 255, 255), width=1)
        d.polygon([(40, 39), (44, 48), (46, 40)], fill=(62, 198, 248, 255))
        d.line([(42, 40), (44, 46)], fill=(204, 250, 255, 255), width=1)
        # Sakura blossoms & crystal buds on turf
        for (fx, fy, fc) in [(13, 20, (255, 174, 208, 255)), (47, 21, (255, 174, 208, 255)), (25, 23, (124, 232, 255, 255)), (39, 18, (255, 218, 234, 255))]:
            d.rectangle([fx - 1, fy, fx + 1, fy], fill=fc)
            d.rectangle([fx, fy - 1, fx, fy + 1], fill=fc)
            d.point((fx, fy), fill=WHITE)
    else:  # royal
        # Carved temple stone border tiles + crimson-gold carpet runner
        d.ellipse([10, 15, 53, 27], fill=(246, 234, 204, 255))
        d.ellipse([13, 16, 50, 25], fill=(255, 246, 224, 255))
        # Royal crimson carpet center
        d.rectangle([25, 16, 38, 26], fill=(208, 62, 82, 255))
        d.rectangle([27, 17, 36, 25], fill=(236, 92, 108, 255))
        d.line([(26, 17), (26, 25)], fill=(255, 214, 82, 255), width=1)
        d.line([(37, 17), (37, 25)], fill=(255, 214, 82, 255), width=1)
        # Golden ruins runes on cliff
        d.rectangle([29, 34, 34, 40], fill=(242, 182, 46, 255))
        d.rectangle([30, 35, 33, 38], fill=(255, 238, 136, 255))

    im = add_outline(im, INK)
    return im


def draw_windmill_house_64() -> Image.Image:
    """Cozy Sephiria wooden windmill cottage (64x64 logical -> 128x128)."""
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Stone foundation
    d.rectangle([18, 48, 45, 57], fill=(154, 146, 138, 255))
    d.rectangle([19, 49, 43, 55], fill=(186, 178, 168, 255))
    # Tapered cream-plaster tower
    d.polygon([(20, 49), (43, 49), (40, 22), (23, 22)], fill=(246, 234, 206, 255))
    d.polygon([(20, 49), (32, 49), (31, 22), (23, 22)], fill=(255, 246, 224, 255))
    # Timber framing beams
    d.rectangle([20, 47, 43, 49], fill=(138, 86, 52, 255))
    d.rectangle([22, 34, 41, 36], fill=(138, 86, 52, 255))
    d.line([(22, 48), (24, 23)], fill=(138, 86, 52, 255), width=2)
    d.line([(41, 48), (39, 23)], fill=(122, 74, 44, 255), width=2)
    # Warm glowing cottage door & upper window
    d.rectangle([28, 42, 35, 53], fill=(146, 86, 48, 255))
    d.rectangle([29, 43, 34, 52], fill=(182, 114, 66, 255))
    d.point((33, 48), fill=(255, 218, 92, 255))
    d.rectangle([29, 27, 34, 32], fill=(255, 224, 108, 255))
    d.point((30, 28), fill=WHITE)
    # Terracotta shingled conical roof
    d.polygon([(16, 24), (32, 8), (47, 24)], fill=(202, 84, 64, 255))
    d.polygon([(19, 23), (32, 10), (35, 23)], fill=(228, 108, 82, 255))
    d.rectangle([15, 23, 48, 25], fill=(168, 64, 52, 255))
    # Roof golden finial
    d.rectangle([31, 5, 32, 9], fill=(246, 192, 54, 255))
    d.point((31, 5), fill=WHITE)
    # Hub circle for sails at (32, 23)
    d.ellipse([29, 20, 34, 25], fill=(138, 86, 52, 255))
    d.ellipse([30, 21, 33, 24], fill=(246, 192, 54, 255))
    return add_outline(im, INK)


def build_hub_props():
    sheet = Image.new("RGBA", (512, 256), (0, 0, 0, 0))

    # Top row (y=0..128): 4 slots of 128x128 (from 64x64 logical x2 Nearest)
    top_items = [
        draw_floating_island_64("meadow"),
        draw_floating_island_64("blossom"),
        draw_floating_island_64("royal"),
        draw_windmill_house_64(),
    ]
    for i, im64 in enumerate(top_items):
        up = im64.resize((128, 128), Image.Resampling.NEAREST)
        sheet.paste(up, (i * 128, 0), up)

    def put_32(slot_idx: int, im32: Image.Image, outline=True, ocol=INK):
        if outline:
            im32 = add_outline(im32, ocol)
        up = im32.resize((64, 64), Image.Resampling.NEAREST)
        sheet.paste(up, (slot_idx * 64, 128), up)

    # Middle row (y=128..192): 8 slots of 64x64 (32x32 logical x2 Nearest)
    # 0: Emerald-Gold Stage Adventure Flag
    f0 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f0)
    d.rectangle([10, 6, 12, 28], fill=(156, 98, 56, 255))
    d.line([(11, 7), (11, 27)], fill=(198, 138, 86, 255), width=1)
    d.rectangle([9, 4, 13, 7], fill=(248, 196, 54, 255))
    d.polygon([(13, 7), (27, 11), (24, 14), (27, 17), (13, 19)], fill=(66, 176, 72, 255))
    d.polygon([(13, 8), (24, 11), (21, 14), (13, 15)], fill=(110, 214, 96, 255))
    d.rectangle([16, 11, 18, 13], fill=(255, 232, 108, 255))
    put_32(0, f0)

    # 1: Royal Boss Crimson-Gold Flag
    f1 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f1)
    d.rectangle([10, 6, 12, 28], fill=(142, 86, 48, 255))
    d.rectangle([9, 4, 13, 7], fill=(255, 212, 68, 255))
    d.polygon([(13, 7), (28, 10), (25, 14), (28, 18), (13, 20)], fill=(208, 58, 76, 255))
    d.polygon([(13, 8), (25, 11), (22, 14), (13, 15)], fill=(240, 92, 104, 255))
    # Tiny pixel gold crown on flag
    d.polygon([(16, 16), (16, 11), (18, 13), (20, 10), (22, 13), (24, 11), (24, 16)], fill=(255, 222, 82, 255))
    put_32(1, f1)

    # 2: Wooden RPG Adventure Signpost
    f2 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f2)
    d.rectangle([14, 10, 17, 28], fill=(146, 92, 52, 255))
    d.line([(15, 11), (15, 27)], fill=(184, 122, 74, 255), width=1)
    # Arrow sign plank pointing right
    d.polygon([(6, 11), (23, 11), (27, 14), (23, 17), (6, 17)], fill=(186, 124, 72, 255))
    d.line([(7, 12), (23, 12)], fill=(224, 166, 108, 255), width=1)
    d.line([(10, 14), (20, 14)], fill=(116, 68, 38, 255), width=1)
    # Second small plank pointing left
    d.polygon([(24, 19), (9, 19), (6, 21), (9, 23), (24, 23)], fill=(166, 106, 60, 255))
    d.line([(10, 20), (23, 20)], fill=(208, 148, 92, 255), width=1)
    put_32(2, f2)

    # 3: Cozy Glowing Meadow Street Lantern
    f3 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f3)
    d.rectangle([13, 8, 15, 28], fill=(116, 86, 68, 255))
    d.rectangle([11, 26, 17, 28], fill=(142, 108, 86, 255))
    d.rectangle([13, 7, 23, 9], fill=(116, 86, 68, 255))
    # Hanging honey-gold lantern
    d.rectangle([19, 10, 23, 12], fill=(116, 86, 68, 255))
    d.rectangle([18, 12, 24, 18], fill=(246, 186, 56, 255))
    d.rectangle([19, 13, 23, 17], fill=(255, 242, 154, 255))
    d.rectangle([20, 14, 22, 16], fill=WHITE)
    d.rectangle([19, 18, 23, 19], fill=(116, 86, 68, 255))
    put_32(3, f3)

    # 4: Rotating Windmill Sails (centered at 16, 16!)
    f4 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f4)
    # 4 wooden blades + warm linen sails
    # Up blade
    d.rectangle([15, 3, 16, 15], fill=(138, 86, 52, 255))
    d.rectangle([17, 4, 21, 13], fill=(250, 238, 210, 255))
    d.line([(17, 7), (21, 7)], fill=(198, 166, 122, 255), width=1)
    d.line([(17, 10), (21, 10)], fill=(198, 166, 122, 255), width=1)
    # Down blade
    d.rectangle([15, 16, 16, 28], fill=(138, 86, 52, 255))
    d.rectangle([10, 18, 14, 27], fill=(250, 238, 210, 255))
    d.line([(10, 21), (14, 21)], fill=(198, 166, 122, 255), width=1)
    d.line([(10, 24), (14, 24)], fill=(198, 166, 122, 255), width=1)
    # Right blade
    d.rectangle([16, 15, 28, 16], fill=(138, 86, 52, 255))
    d.rectangle([18, 17, 27, 21], fill=(250, 238, 210, 255))
    d.line([(21, 17), (21, 21)], fill=(198, 166, 122, 255), width=1)
    d.line([(24, 17), (24, 21)], fill=(198, 166, 122, 255), width=1)
    # Left blade
    d.rectangle([3, 15, 15, 16], fill=(138, 86, 52, 255))
    d.rectangle([4, 10, 13, 14], fill=(250, 238, 210, 255))
    d.line([(7, 10), (7, 14)], fill=(198, 166, 122, 255), width=1)
    d.line([(10, 10), (10, 14)], fill=(198, 166, 122, 255), width=1)
    # Center wooden hub
    d.ellipse([13, 13, 18, 18], fill=(246, 192, 54, 255))
    d.point((15, 15), fill=WHITE)
    put_32(4, f4)

    # 5: Floating Pixel Gold Star Badge (World Flipper style!)
    f5 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f5)
    pts = []
    for k in range(10):
        ang = -math.pi * 0.5 + k * math.pi / 5.0
        rad = 12.0 if k % 2 == 0 else 5.4
        pts.append((16 + math.cos(ang) * rad, 16 + math.sin(ang) * rad))
    d.polygon(pts, fill=(244, 176, 34, 255))
    inner_pts = []
    for k in range(10):
        ang = -math.pi * 0.5 + k * math.pi / 5.0
        rad = 9.0 if k % 2 == 0 else 4.0
        inner_pts.append((16 + math.cos(ang) * rad, 15.5 + math.sin(ang) * rad))
    d.polygon(inner_pts, fill=(255, 224, 92, 255))
    d.rectangle([14, 11, 16, 14], fill=WHITE)
    put_32(5, f5)

    # 6: Dewdrop Crystal Cluster
    f6 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f6)
    d.polygon([(16, 5), (21, 14), (19, 26), (13, 26), (11, 14)], fill=(46, 172, 238, 255))
    d.polygon([(16, 7), (18, 14), (16, 24), (13, 14)], fill=(142, 234, 255, 255))
    d.polygon([(9, 13), (13, 18), (12, 26), (7, 25), (6, 18)], fill=(38, 150, 222, 255))
    d.polygon([(23, 14), (26, 19), (24, 26), (19, 26), (20, 19)], fill=(68, 198, 248, 255))
    d.line([(15, 8), (15, 16)], fill=WHITE, width=1)
    put_32(6, f6)

    # 7: Sunlit Pixel Oak Tree
    f7 = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(f7)
    d.rectangle([13, 19, 18, 28], fill=(138, 86, 52, 255))
    d.rectangle([14, 20, 16, 27], fill=(178, 118, 72, 255))
    d.ellipse([5, 9, 26, 23], fill=(58, 138, 66, 255))
    d.ellipse([6, 5, 25, 20], fill=(92, 182, 80, 255))
    d.ellipse([9, 3, 22, 15], fill=(134, 216, 98, 255))
    for (lx, ly) in [(11, 6), (15, 5), (18, 7), (10, 11), (19, 11)]:
        d.rectangle([lx, ly, lx + 1, ly + 1], fill=(184, 242, 128, 255))
    put_32(7, f7)

    # Bottom row (y=192..256): 4 wide slots of 128x64 (64x32 logical x2 Nearest)
    def put_64x32(slot_idx: int, im64: Image.Image, ocol=None):
        if ocol is not None:
            im64 = add_outline(im64, ocol)
        up = im64.resize((128, 64), Image.Resampling.NEAREST)
        sheet.paste(up, (slot_idx * 128, 192), up)

    # Wide 0: Large Fluffy Pixel Cumulus Cloud A
    c0 = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(c0)
    # Soft lavender-sky underside
    d.ellipse([6, 14, 57, 27], fill=(208, 232, 250, 255))
    d.ellipse([12, 9, 34, 25], fill=(232, 244, 255, 255))
    d.ellipse([24, 5, 48, 24], fill=(232, 244, 255, 255))
    d.ellipse([36, 10, 56, 25], fill=(232, 244, 255, 255))
    # Sunlit warm cream-white puffs
    d.ellipse([10, 12, 53, 24], fill=(252, 253, 255, 255))
    d.ellipse([15, 8, 33, 21], fill=(255, 254, 248, 255))
    d.ellipse([26, 4, 46, 20], fill=(255, 254, 248, 255))
    d.ellipse([39, 10, 53, 21], fill=(255, 254, 248, 255))
    put_64x32(0, c0, ocol=(128, 178, 218, 255))

    # Wide 1: Medium Drifting Pixel Cloud B
    c1 = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(c1)
    d.ellipse([12, 15, 52, 26], fill=(212, 236, 252, 255))
    d.ellipse([17, 10, 38, 24], fill=(255, 254, 250, 255))
    d.ellipse([28, 12, 48, 24], fill=(255, 254, 250, 255))
    d.ellipse([14, 15, 49, 23], fill=(255, 254, 250, 255))
    put_64x32(1, c1, ocol=(136, 186, 224, 255))

    # Wide 2: Distant Parallax Mini Floating Island A (with sparkling sky waterfall!)
    i0 = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(i0)
    d.polygon([(14, 15), (49, 15), (42, 23), (33, 28), (28, 28), (20, 23)], fill=(128, 148, 186, 255))
    d.polygon([(17, 15), (44, 15), (37, 22), (31, 26), (24, 22)], fill=(154, 176, 210, 255))
    d.ellipse([12, 10, 51, 19], fill=(110, 188, 148, 255))
    d.ellipse([15, 9, 48, 16], fill=(146, 218, 168, 255))
    d.ellipse([18, 5, 26, 12], fill=(102, 182, 134, 255))
    d.ellipse([37, 4, 46, 12], fill=(102, 182, 134, 255))
    d.rectangle([29, 15, 32, 30], fill=(168, 232, 255, 220))
    d.line([(30, 15), (30, 30)], fill=(232, 252, 255, 245), width=1)
    put_64x32(2, i0, ocol=(92, 126, 168, 255))

    # Wide 3: Distant Parallax Mini Floating Island B
    i1 = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(i1)
    d.polygon([(19, 15), (45, 15), (39, 24), (32, 29), (25, 24)], fill=(134, 152, 190, 255))
    d.polygon([(22, 15), (41, 15), (35, 23), (31, 26), (26, 22)], fill=(162, 182, 216, 255))
    d.ellipse([17, 11, 47, 18], fill=(116, 194, 154, 255))
    d.ellipse([20, 10, 44, 16], fill=(156, 224, 176, 255))
    d.rectangle([30, 5, 34, 12], fill=(224, 216, 206, 255))
    d.polygon([(28, 6), (32, 2), (36, 6)], fill=(208, 132, 138, 255))
    put_64x32(3, i1, ocol=(92, 126, 168, 255))

    out_path = os.path.join(OUT_DIR, "hub_props.png")
    sheet.save(out_path)
    print("Saved hub props", out_path, sheet.size)


if __name__ == "__main__":
    build_upgraded_heroes()
    build_hub_props()
