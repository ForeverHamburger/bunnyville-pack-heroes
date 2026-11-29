#!/usr/bin/env python3
"""
Builds seamless Soul Knight Prequel x Sephiria style pixel-perfect animation atlases:
1. assets/sprites/heroes_anim.png  (768x768: 6 heroes x 6 frames @ 128x128, ZERO seams!)
2. assets/sprites/enemies_anim.png (768x512: 6 enemies x 4 frames @ 128x128, ZERO seams!)
3. assets/sprites/weapons_atlas.png (384x64: 6 crisp pixel weapons @ 64x64)
4. assets/sprites/vfx_atlas.png    (480x768: 8 high-contrast pixel VFX rows x 5 frames @ 96x96)
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = "/home/antigravity/PixelPackGodot"
OUT_DIR = os.path.join(ROOT, "assets", "sprites")
OUTLINE = (61, 38, 28, 255)


def nearest_squash_anchor_bottom(tile: Image.Image, sx: float, sy: float, dx: int = 0, dy: int = 0, rot_deg: float = 0.0) -> Image.Image:
    """Pixel-perfect Nearest squash/stretch anchored to foot baseline."""
    w, h = tile.size
    arr = np.array(tile)
    ys, xs = np.where(arr[:, :, 3] > 20)
    if len(ys) == 0:
        return tile.copy()
    foot_y = int(ys.max())
    cx = int((xs.min() + xs.max()) * 0.5)

    nw = max(8, int(round(w * sx)))
    nh = max(8, int(round(h * sy)))
    scaled = tile.resize((nw, nh), Image.NEAREST)
    if abs(rot_deg) > 0.1:
        scaled = scaled.rotate(rot_deg, resample=Image.NEAREST, expand=True)

    sarr = np.array(scaled)
    sys_, sxs_ = np.where(sarr[:, :, 3] > 20)
    if len(sys_) == 0:
        return tile.copy()
    s_foot = int(sys_.max())
    s_cx = int((sxs_.min() + sxs_.max()) * 0.5)

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = cx - s_cx + dx
    py = foot_y - s_foot + dy
    out.paste(scaled, (px, py), scaled)
    return out


def make_blink(tile: Image.Image, eye_boxes: list) -> Image.Image:
    """Replace dark eye pixels inside eye_boxes with a cute warm-brown closed-eye line."""
    arr = np.array(tile).copy()
    for (x0, y0, x1, y1) in eye_boxes:
        patch = arr[y0:y1, x0:x1]
        lum = 0.299 * patch[:, :, 0] + 0.587 * patch[:, :, 1] + 0.114 * patch[:, :, 2]
        is_dark = (patch[:, :, 3] > 180) & (lum < 85)
        bright_mask = (patch[:, :, 3] > 200) & (lum > 110)
        if np.any(bright_mask):
            skin = np.median(patch[bright_mask], axis=0).astype(np.uint8)
        else:
            skin = np.array([250, 235, 215, 255], dtype=np.uint8)
        patch[is_dark] = skin
        ey = (y1 - y0) // 2 + 1
        ex0 = 1
        ex1 = max(2, (x1 - x0) - 1)
        if ey + 2 <= (y1 - y0):
            patch[ey:ey + 2, ex0:ex1] = np.array([61, 38, 28, 255], dtype=np.uint8)
        arr[y0:y1, x0:x1] = patch
    return Image.fromarray(arr, "RGBA")


def seamless_step_warp(tile: Image.Image, lift_left: bool, amp_px: float = 6.5, waist_y: float = 76.0) -> Image.Image:
    """
    Inverse-mapped seamless pixel-art leg stride warp!
    Because we sample source(sx, sy) for every destination(x, y) continuously,
    there are ZERO tears, ZERO gaps, and crisp Nearest pixels!
    """
    arr = np.array(tile)
    h, w = arr.shape[:2]
    ys, xs = np.where(arr[:, :, 3] > 20)
    mid_x = float((xs.min() + xs.max()) * 0.5)
    half_w = max(16.0, float(xs.max() - xs.min()) * 0.5)

    out = np.zeros_like(arr)
    for y in range(h):
        # Smooth ramp from 0 at waist to 1 at feet (no discontinuity!)
        lower_t = max(0.0, min(1.0, (y - waist_y) / max(1.0, 120.0 - waist_y)))
        # Slight upper ear/hat bounce counter-sway
        upper_t = max(0.0, min(1.0, (waist_y - y) / max(1.0, waist_y)))
        for x in range(w):
            # Signed horizontal factor [-1..+1] around center
            nx = max(-1.0, min(1.0, (x - mid_x) / (half_w * 0.65)))
            side_sign = -nx if lift_left else nx  # positive on lifted leg side
            # Destination y pulls pixels UP on lifted leg side -> sample from slightly LOWER sy
            dy = side_sign * amp_px * lower_t
            # Gentle horizontal swing of upper ears/cape/tail
            dx = (2.2 if lift_left else -2.2) * (upper_t ** 1.4) + side_sign * 2.0 * lower_t
            sy = int(round(y + dy))
            sx = int(round(x - dx))
            if 0 <= sx < w and 0 <= sy < h:
                out[y, x] = arr[sy, sx]
    return Image.fromarray(out, "RGBA")


def seamless_bat_flap(tile: Image.Image, flap_amp: float, body_dy: float) -> Image.Image:
    """
    Inverse-mapped seamless wing-flap warp for Berry Bat!
    Wings smoothly bend up/down from shoulder line (|x - cx| > 18) with ZERO seams!
    """
    arr = np.array(tile)
    h, w = arr.shape[:2]
    cx = 64.0
    out = np.zeros_like(arr)
    for y in range(h):
        for x in range(w):
            dist_x = abs(x - cx)
            # Wing flex ramps smoothly from 0 at body edge (dist_x=20) to 1 at wingtips (dist_x=58)
            wt = max(0.0, min(1.0, (dist_x - 20.0) / 38.0))
            wing_dy = flap_amp * (wt ** 1.35)
            # Subtle wing horizontal tuck when flapping high or low
            wing_dx = (1.0 if x > cx else -1.0) * abs(flap_amp) * 0.14 * wt
            sy = int(round(y - body_dy - wing_dy))
            sx = int(round(x + wing_dx))
            if 0 <= sx < w and 0 <= sy < h:
                out[y, x] = arr[sy, sx]
    return Image.fromarray(out, "RGBA")


def add_pixel_sparkle(img: Image.Image, cx: int, cy: int, rad: int, col=(255, 240, 120, 255)):
    d = ImageDraw.Draw(img)
    d.rectangle([cx - rad, cy - 1, cx + rad, cy + 1], fill=OUTLINE)
    d.rectangle([cx - 1, cy - rad, cx + 1, cy + rad], fill=OUTLINE)
    d.rectangle([cx - rad + 1, cy - 1, cx + rad - 1, cy + 1], fill=col)
    d.rectangle([cx - 1, cy - rad + 1, cx + 1, cy + rad - 1], fill=col)
    d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=(255, 255, 255, 255))


def build_heroes_anim():
    src = Image.open(os.path.join(OUT_DIR, "heroes_atlas.png")).convert("RGBA")
    hero_eyes = {
        0: [(56, 53, 66, 63), (82, 53, 91, 63)],
        1: [(38, 46, 48, 56), (65, 46, 74, 56)],
        2: [(58, 52, 68, 61), (82, 52, 91, 61)],
        3: [(53, 55, 62, 64), (74, 55, 83, 64)],
        4: [(53, 46, 62, 55), (78, 46, 87, 55)],
        5: [(42, 46, 52, 55), (68, 46, 78, 55)],
    }

    sheet = Image.new("RGBA", (128 * 6, 128 * 6), (0, 0, 0, 0))
    for i in range(6):
        base = src.crop((i * 128, 0, (i + 1) * 128, 128))
        # Row 0: Idle 0
        f0 = base
        # Row 1: Idle 1 (cute blink + cozy squash breath)
        f1 = nearest_squash_anchor_bottom(make_blink(base, hero_eyes[i]), 1.03, 0.96, 0, 0, 0.0)
        # Row 2: Run 0 (seamless left stride + energetic hop + lean)
        f2 = nearest_squash_anchor_bottom(seamless_step_warp(base, True, amp_px=6.5), 0.97, 1.05, 0, -6, -3.5)
        # Row 3: Run 1 (bouncy landing squash)
        f3 = nearest_squash_anchor_bottom(base, 1.06, 0.92, 0, 1, 0.0)
        # Row 4: Run 2 (seamless right stride + energetic hop + opposite lean)
        f4 = nearest_squash_anchor_bottom(seamless_step_warp(base, False, amp_px=6.5), 0.97, 1.05, 0, -6, 3.5)
        # Row 5: Attack pose (forward lunge stretch + warm bright gleam)
        f5 = nearest_squash_anchor_bottom(base, 1.07, 1.03, 4, -5, -6.5)
        a5 = np.array(f5).astype(np.float32)
        mask = a5[:, :, 3] > 200
        a5[mask, 0] = np.clip(a5[mask, 0] + 20, 0, 255)
        a5[mask, 1] = np.clip(a5[mask, 1] + 18, 0, 255)
        a5[mask, 2] = np.clip(a5[mask, 2] + 12, 0, 255)
        f5 = Image.fromarray(a5.astype(np.uint8), "RGBA")

        for r, frame in enumerate([f0, f1, f2, f3, f4, f5]):
            sheet.paste(frame, (i * 128, r * 128), frame)

    out_path = os.path.join(OUT_DIR, "heroes_anim.png")
    sheet.save(out_path)
    print("Built seamless", out_path, sheet.size)


def build_enemies_anim():
    src = Image.open(os.path.join(OUT_DIR, "enemies_atlas.png")).convert("RGBA")
    sheet = Image.new("RGBA", (128 * 6, 128 * 4), (0, 0, 0, 0))

    for i in range(6):
        base = src.crop((i * 128, 0, (i + 1) * 128, 128))
        if i == 0:  # Slime: ultra-bouncy jelly squish & hop!
            frames = [
                nearest_squash_anchor_bottom(base, 1.13, 0.85, 0, 2, 0.0),
                nearest_squash_anchor_bottom(base, 0.89, 1.13, 0, -10, -2.5),
                nearest_squash_anchor_bottom(base, 0.96, 1.06, 0, -13, 2.5),
                nearest_squash_anchor_bottom(base, 1.07, 0.92, 0, 1, 0.0),
            ]
        elif i == 1:  # Mushroom: seamless bouncy hop + cap wobble
            frames = [
                nearest_squash_anchor_bottom(base, 1.09, 0.90, 0, 1, 0.0),
                nearest_squash_anchor_bottom(seamless_step_warp(base, True, 6.0, 74.0), 0.95, 1.07, -1, -8, -4.0),
                nearest_squash_anchor_bottom(base, 1.07, 0.92, 0, 1, 0.0),
                nearest_squash_anchor_bottom(seamless_step_warp(base, False, 6.0, 74.0), 0.95, 1.07, 1, -8, 4.0),
            ]
        elif i == 2:  # Berry Bat: seamless 4-frame wing-flap!
            frames = [
                seamless_bat_flap(base, -17.0, 3.0),
                seamless_bat_flap(base, -2.0, -1.0),
                seamless_bat_flap(base, 16.0, -7.0),
                seamless_bat_flap(base, 2.0, -3.0),
            ]
        elif i == 3:  # Moss Golem: seamless heavy stomping march
            frames = [
                nearest_squash_anchor_bottom(seamless_step_warp(base, True, 6.5, 72.0), 1.01, 1.02, -2, -4, -3.5),
                nearest_squash_anchor_bottom(base, 1.06, 0.94, 0, 1, 0.0),
                nearest_squash_anchor_bottom(seamless_step_warp(base, False, 6.5, 72.0), 1.01, 1.02, 2, -4, 3.5),
                nearest_squash_anchor_bottom(base, 1.06, 0.94, 0, 1, 0.0),
            ]
        elif i == 4:  # Acorn Turtle Knight: seamless march
            frames = [
                nearest_squash_anchor_bottom(seamless_step_warp(base, True, 6.0, 76.0), 0.99, 1.03, -1, -5, -3.0),
                nearest_squash_anchor_bottom(base, 1.05, 0.95, 0, 1, 0.0),
                nearest_squash_anchor_bottom(seamless_step_warp(base, False, 6.0, 76.0), 0.99, 1.03, 1, -5, 3.0),
                nearest_squash_anchor_bottom(base, 1.05, 0.95, 0, 1, 0.0),
            ]
        else:  # Golden Mimic: eager bounce + crisp outlined sparkles
            f0 = nearest_squash_anchor_bottom(base, 1.09, 0.89, 0, 2, 0.0)
            f1 = nearest_squash_anchor_bottom(base, 0.94, 1.09, 0, -10, -3.5)
            add_pixel_sparkle(f1, 24, 32, 7)
            add_pixel_sparkle(f1, 106, 26, 6)
            f2 = nearest_squash_anchor_bottom(base, 0.98, 1.05, 0, -13, 3.5)
            add_pixel_sparkle(f2, 30, 20, 8)
            add_pixel_sparkle(f2, 100, 38, 6)
            f3 = nearest_squash_anchor_bottom(base, 1.06, 0.93, 0, 1, 0.0)
            add_pixel_sparkle(f3, 18, 46, 5)
            frames = [f0, f1, f2, f3]

        for r, frame in enumerate(frames):
            sheet.paste(frame, (i * 128, r * 128), frame)

    out_path = os.path.join(OUT_DIR, "enemies_anim.png")
    sheet.save(out_path)
    print("Built seamless", out_path, sheet.size)


def add_outline(img: Image.Image, col=OUTLINE) -> Image.Image:
    arr = np.array(img)
    h, w = arr.shape[:2]
    a = arr[:, :, 3] > 20
    out = arr.copy()
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        shifted = np.zeros_like(a)
        ys0, ys1 = max(0, dy), min(h, h + dy)
        xs0, xs1 = max(0, dx), min(w, w + dx)
        shifted[ys0:ys1, xs0:xs1] = a[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
        edge = shifted & (~a)
        out[edge] = col
    return Image.fromarray(out, "RGBA")


def build_vfx_atlas():
    """
    High-contrast Soul Knight Prequel crisp pixel-art VFX sheet (480x768: 5 cols x 8 rows @ 96x96).
    Every VFX has saturated outer pixel rims + brilliant white core so it POPS on sunlit grass!
    """
    S = 32
    SCALE = 3
    COLS, ROWS = 5, 8
    sheet = Image.new("RGBA", (S * SCALE * COLS, S * SCALE * ROWS), (0, 0, 0, 0))

    def put(row, col, img32):
        up = img32.resize((S * SCALE, S * SCALE), Image.NEAREST)
        sheet.paste(up, (col * S * SCALE, row * S * SCALE), up)

    # ROW 0: Bunny Knight - Bold Sky Crescent Pixel Slash (thick white core + vivid cyan + deep azure rim)
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        t = f / 4.0
        r_out = 13.5 + t * 1.5
        r_in = 4.5 + t * 7.8
        ang_span = 1.55 - t * 0.22
        alpha = int(255 * (1.0 - t * 0.35))
        for y in range(S):
            for x in range(S):
                dx, dy = x - 10.5, y - 16.0
                dist = math.hypot(dx, dy)
                ang = math.atan2(dy, dx)
                if abs(ang) <= ang_span and r_in <= dist <= r_out:
                    end_f = max(0.0, 1.0 - (abs(ang) / ang_span) ** 1.8)
                    thick = max(1.5, (r_out - r_in) * end_f)
                    rel = (r_out - dist) / thick
                    if 0.0 <= rel <= 1.0:
                        if f >= 3 and ((x * 5 + y * 11 + f * 3) % 3 == 0):
                            continue
                        if rel < 0.34:
                            im.putpixel((x, y), (255, 255, 255, alpha))
                        elif rel < 0.72:
                            im.putpixel((x, y), (74, 198, 255, alpha))
                        else:
                            im.putpixel((x, y), (26, 118, 212, alpha))
        # Crisp trailing pixel sparks
        for k in range(7):
            a = -1.3 + k * 0.43 + t * 0.2
            rr = r_out - 0.5 + (k % 2) * 1.5
            sx, sy = int(10.5 + math.cos(a) * rr), int(16.0 + math.sin(a) * rr)
            if 1 <= sx < S - 1 and 1 <= sy < S - 1:
                im.putpixel((sx, sy), (255, 255, 255, alpha))
        put(0, f, im)

    # ROW 1: Fox Ranger - Mint Frostbloom Pixel Nova (vivid icy blue outline + white core)
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        t = f / 4.0
        rad = 4.5 + t * 10.2
        alpha = int(255 * (1.0 - t * 0.35))
        d.ellipse([16 - rad, 16 - rad, 16 + rad, 16 + rad], outline=(24, 138, 210, alpha), width=3 if f < 3 else 2)
        d.ellipse([16 - rad + 1, 16 - rad + 1, 16 + rad - 1, 16 + rad - 1], outline=(112, 232, 255, alpha), width=2 if f < 3 else 1)
        for k in range(6):
            ang = k * math.pi / 3.0 + t * 0.35
            x1, y1 = int(16 + math.cos(ang) * (rad * 0.25)), int(16 + math.sin(ang) * (rad * 0.25))
            x2, y2 = int(16 + math.cos(ang) * (rad + 1)), int(16 + math.sin(ang) * (rad + 1))
            d.line([(x1, y1), (x2, y2)], fill=(38, 166, 235, alpha), width=2 if f < 3 else 1)
            d.line([(x1, y1), (x2, y2)], fill=(255, 255, 255, alpha), width=1)
            if 2 <= x2 < S - 2 and 2 <= y2 < S - 2:
                d.rectangle([x2 - 1, y2 - 1, x2 + 1, y2 + 1], fill=(56, 200, 255, alpha))
                im.putpixel((x2, y2), (255, 255, 255, alpha))
        put(1, f, im)

    # ROW 2: Owl Mage - High-Contrast Mint/Teal Lightning Pixel Burst
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        t = f / 4.0
        alpha = int(255 * (1.0 - t * 0.35))
        if f < 3:
            cr = 6 - f
            d.ellipse([16 - cr, 16 - cr, 16 + cr, 16 + cr], fill=(18, 168, 148, alpha))
            d.ellipse([16 - cr + 2, 16 - cr + 2, 16 + cr - 2, 16 + cr - 2], fill=(245, 255, 252, alpha))
        for k in range(4):
            ang = k * math.pi * 0.5 + f * 0.45
            pts = [(16, 16)]
            for s in range(1, 5):
                dist = s * (2.8 + t * 1.0)
                j = ((k + s + f) % 2 * 2 - 1) * 2.5
                pts.append((16 + math.cos(ang) * dist - math.sin(ang) * j, 16 + math.sin(ang) * dist + math.cos(ang) * j))
            d.line(pts, fill=(18, 168, 148, alpha), width=3 if f < 3 else 2)
            d.line(pts, fill=(102, 248, 212, alpha), width=2 if f < 3 else 1)
            d.line(pts, fill=(255, 255, 255, alpha), width=1)
        put(2, f, im)

    # ROW 3: Cat Rogue - Deep Violet + Bright White Cross Slash
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        t = f / 4.0
        alpha = int(255 * (1.0 - t * 0.35))
        span = int(6 + t * 8.5)
        w_out = 4 if f < 2 else (3 if f < 4 else 2)
        d.line([(16 - span, 16 - span), (16 + span, 16 + span)], fill=(122, 58, 212, alpha), width=w_out)
        d.line([(16 - span, 16 + span), (16 + span, 16 - span)], fill=(166, 74, 235, alpha), width=w_out)
        d.line([(16 - span, 16 - span), (16 + span, 16 + span)], fill=(255, 255, 255, alpha), width=1)
        d.line([(16 - span, 16 + span), (16 + span, 16 - span)], fill=(255, 255, 255, alpha), width=1)
        if f < 4:
            sr = 5 - f
            d.rectangle([16 - sr, 15, 16 + sr, 17], fill=(255, 255, 255, alpha))
            d.rectangle([15, 16 - sr, 17, 16 + sr], fill=(255, 255, 255, alpha))
        put(3, f, im)

    # ROW 4: Red Panda - Sunfire Alchemy Pixel Explosion Cloud
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if f == 0:
            d.ellipse([5, 5, 27, 27], fill=(214, 62, 34, 255))
            d.ellipse([7, 7, 25, 25], fill=(255, 138, 46, 255))
            d.ellipse([10, 10, 22, 22], fill=(255, 226, 92, 255))
            d.ellipse([12, 12, 20, 20], fill=(255, 255, 240, 255))
        elif f in (1, 2):
            puffs = [(16, 16, 10), (9, 13, 6), (23, 13, 6), (11, 22, 5), (21, 22, 5), (16, 8, 6)]
            for (px, py, pr) in puffs:
                rr = pr + (f - 1) * 2
                d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=(198, 54, 34, 250))
            for (px, py, pr) in puffs:
                rr = max(2, pr - 2 + (f - 1))
                d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=(255, 168, 52, 255))
            if f == 1:
                d.ellipse([11, 11, 21, 21], fill=(255, 248, 180, 255))
        else:
            alpha = 230 if f == 3 else 155
            off = (f - 2) * 3
            puffs = [(16 - off, 12 - off // 2, 5), (16 + off, 12 - off // 2, 5), (16 - off, 20 + off // 2, 4), (16 + off, 20 + off // 2, 4), (16, 16 - off, 5)]
            for (px, py, pr) in puffs:
                d.ellipse([px - pr, py - pr, px + pr, py + pr], fill=(224, 96, 48, alpha) if f == 3 else (158, 126, 102, alpha))
                d.ellipse([px - pr + 2, py - pr + 2, px + pr - 2, py + pr - 2], fill=(255, 214, 102, alpha) if f == 3 else (238, 220, 192, alpha))
        put(4, f, im)

    # ROW 5: Lamb Oracle - Radiant Honey-Gold Dawn Starburst
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        t = f / 4.0
        alpha = int(255 * (1.0 - t * 0.35))
        rad = 5 + t * 9.5
        d.ellipse([16 - rad, 16 - rad, 16 + rad, 16 + rad], outline=(204, 126, 12, alpha), width=3 if f < 3 else 2)
        d.ellipse([16 - rad + 1, 16 - rad + 1, 16 + rad - 1, 16 + rad - 1], outline=(255, 214, 72, alpha), width=1)
        for k in range(8):
            ang = k * math.pi / 4.0 + t * 0.2
            ln = (rad + 2) if k % 2 == 0 else (rad * 0.72)
            x2, y2 = int(16 + math.cos(ang) * ln), int(16 + math.sin(ang) * ln)
            d.line([(16, 16), (x2, y2)], fill=(224, 146, 22, alpha), width=3 if k % 2 == 0 and f < 3 else 2)
            d.line([(16, 16), (x2, y2)], fill=(255, 252, 224, alpha), width=1)
        if f < 3:
            cr = 5 - f
            d.ellipse([16 - cr, 16 - cr, 16 + cr, 16 + cr], fill=(255, 255, 240, alpha))
        put(5, f, im)

    # ROW 6: Hit Sparks (0-2 Normal Gold/White Star, 3-4 Big Crit Orange-Red Sunburst)
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if f < 3:
            span = 5 + f * 3
            alpha = 255 - f * 45
            d.line([(16 - span, 16), (16 + span, 16)], fill=(224, 134, 16, alpha), width=4 - f)
            d.line([(16, 16 - span), (16, 16 + span)], fill=(224, 134, 16, alpha), width=4 - f)
            d.line([(16 - span + 1, 16), (16 + span - 1, 16)], fill=(255, 255, 235, alpha), width=2 if f == 0 else 1)
            d.line([(16, 16 - span + 1), (16, 16 + span - 1)], fill=(255, 255, 235, alpha), width=2 if f == 0 else 1)
            d.rectangle([14, 14, 18, 18], fill=(255, 255, 255, alpha))
        else:
            t = f - 3
            span = 10 + t * 4
            alpha = 255 - t * 50
            for k in range(8):
                ang = k * math.pi / 4.0 + 0.2
                ln = span if k % 2 == 0 else span * 0.72
                x2, y2 = int(16 + math.cos(ang) * ln), int(16 + math.sin(ang) * ln)
                d.line([(16, 16), (x2, y2)], fill=(226, 72, 32, alpha), width=4 - t)
                d.line([(16, 16), (x2, y2)], fill=(255, 224, 96, alpha), width=2 - t)
                d.line([(16, 16), (x2, y2)], fill=(255, 255, 245, alpha), width=1)
            d.ellipse([11, 11, 21, 21], fill=(255, 255, 245, alpha))
        put(6, f, im)

    # ROW 7: Enemy Pop Smoke Cloud (0-3 outlined cozy puffs) + Footstep Dust Puff (4)
    for f in range(5):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if f < 4:
            alpha = [250, 230, 195, 135][f]
            spread = f * 3
            r = [7, 6, 5, 3][f]
            for k in range(6):
                ang = k * math.pi / 3.0 + f * 0.25
                px = int(16 + math.cos(ang) * (2 + spread))
                py = int(16 + math.sin(ang) * (2 + spread))
                d.ellipse([px - r - 1, py - r - 1, px + r + 1, py + r + 1], fill=(168, 146, 118, alpha))
            for k in range(6):
                ang = k * math.pi / 3.0 + f * 0.25
                px = int(16 + math.cos(ang) * (2 + spread))
                py = int(16 + math.sin(ang) * (2 + spread))
                d.ellipse([px - r, py - r, px + r, py + r], fill=(255, 251, 238, alpha))
            if f < 2:
                d.ellipse([11, 11, 21, 21], fill=(255, 255, 255, alpha))
        else:
            # Cozy outlined footstep dust cloud
            d.ellipse([9, 11, 23, 25], fill=(176, 156, 128, 200))
            d.ellipse([10, 12, 22, 24], fill=(255, 250, 234, 235))
            d.ellipse([14, 9, 24, 19], fill=(255, 254, 246, 245))
        put(7, f, im)

    out_path = os.path.join(OUT_DIR, "vfx_atlas.png")
    sheet.save(out_path)
    print("Built high-contrast", out_path, sheet.size)


if __name__ == "__main__":
    build_heroes_anim()
    build_enemies_anim()
    build_vfx_atlas()
