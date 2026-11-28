#!/usr/bin/env python3
"""Slice Sephiria-style cozy pixel art sheets into crisp transparent Godot 4 PNG atlases."""
import glob
import os
from collections import deque
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "assets", "raw")
OUT_DIR = os.path.join(ROOT, "assets", "sprites")
os.makedirs(OUT_DIR, exist_ok=True)


def find_sheet(prefix: str) -> str:
    matches = sorted(glob.glob(os.path.join(RAW_DIR, f"{prefix}*.jpg")))
    if not matches:
        raise FileNotFoundError(f"Missing raw sheet {prefix}")
    return matches[-1]


def remove_black_bg(img: Image.Image, thresh: int = 26, feather: int = 40) -> Image.Image:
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

    # Crisp 1px JPEG fringe cleanup while preserving warm dark-brown outlines (#3d261c -> r~61)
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


def fit_sprite(sprite: Image.Image, cw: int, ch: int, pad: int = 2, bottom_align: bool = True) -> Image.Image:
    bbox = sprite.getbbox()
    if not bbox:
        return Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    cropped = sprite.crop(bbox)
    sw, sh = cropped.size
    scale = min((cw - pad * 2) / sw, (ch - pad * 2) / sh)
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    out = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    ox = (cw - nw) // 2
    oy = (ch - pad - nh) if bottom_align else (ch - nh) // 2
    out.paste(resized, (ox, oy), resized)
    return out


def slice_grid(prefix: str, out_name: str, cols: int, rows: int, cell_w: int, cell_h: int, bottom_align: bool):
    img = Image.open(find_sheet(prefix))
    w, h = img.size
    atlas = Image.new("RGBA", (cell_w * cols * rows, cell_h), (0, 0, 0, 0))
    idx = 0
    for r in range(rows):
        for c in range(cols):
            sub = img.crop((int(w * c / cols), int(h * r / rows), int(w * (c + 1) / cols), int(h * (r + 1) / rows)))
            clean = remove_black_bg(sub)
            fitted = fit_sprite(clean, cell_w, cell_h, pad=2, bottom_align=bottom_align)
            atlas.paste(fitted, (idx * cell_w, 0), fitted)
            idx += 1
    out_path = os.path.join(OUT_DIR, out_name)
    atlas.save(out_path, optimize=True)
    print(f"Saved {out_path} ({atlas.size[0]}x{atlas.size[1]}, {os.path.getsize(out_path)} bytes)")


if __name__ == "__main__":
    slice_grid("sephiria_packs_sheet", "packs_atlas.png", 3, 1, 76, 116, bottom_align=False)
    slice_grid("sephiria_heroes_sheet", "heroes_atlas.png", 3, 2, 48, 48, bottom_align=True)
    slice_grid("sephiria_enemies_sheet", "enemies_atlas.png", 3, 2, 48, 48, bottom_align=True)
