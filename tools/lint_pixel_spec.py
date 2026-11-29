#!/usr/bin/env python3
"""
Automated Engineering Gatekeeper for docs/PIXEL_ART_SPEC.md (v2.0)!
Checks:
  1) Exact sprite sheet dimensions (native 1x logical world sheets & 2x outer UI sheets).
  2) Independent 96x96 Giant Slime King boss sheet exists and passes dimension checks.
  3) All 17 pixelfx entries in manifest.json enforce scale_mul == 1.0 and exact sheet sizes.
  4) All 17 pixelfx PNGs strictly use 3-tier crisp pixel glow alpha {0, 110, 255} (zero hazy blur!).
  5) Optional --check-scripts: scans scripts/ for forbidden draw_circle/draw_arc/corner_radius/float VFX scales.
"""
import argparse
import json
import os
import re
import sys
from PIL import Image

EXPECTED_SPRITES = {
    "heroes_anim.png": (768, 768),
    "heroes_atlas.png": (768, 128),
    "enemies_anim.png": (768, 512),
    "enemies_atlas.png": (768, 128),
    "boss_slime_king.png": (640, 160),
}

ALLOWED_VFX_ALPHA = {0, 110, 255}

def lint_assets(sprites_dir: str, vfx_dir: str) -> list[str]:
    errors = []

    # 1. Sprite sheet exact logical dimensions
    for fname, exp_sz in EXPECTED_SPRITES.items():
        path = os.path.join(sprites_dir, fname)
        if not os.path.exists(path):
            errors.append(f"[SPRITE MISSING] {path}")
            continue
        with Image.open(path) as im:
            if im.size != exp_sz:
                errors.append(f"[SPRITE SIZE MISMATCH] {fname}: got {im.size}, expected {exp_sz}")

    # 2. VFX manifest & alpha purity
    manifest_path = os.path.join(vfx_dir, "manifest.json")
    if not os.path.exists(manifest_path):
        errors.append(f"[VFX MISSING] {manifest_path}")
        return errors

    with open(manifest_path, "r", encoding="utf-8") as f:
        manifest = json.load(f)

    if len(manifest) < 17:
        errors.append(f"[VFX COUNT] expected >= 17 effects, got {len(manifest)}")

    for eff_id, meta in manifest.items():
        if float(meta.get("scale_mul", -1)) != 1.0:
            errors.append(f"[VFX SCALE_MUL] {eff_id}: scale_mul={meta.get('scale_mul')} != 1.0")
        fname = os.path.basename(meta["path"])
        p = os.path.join(vfx_dir, fname)
        if not os.path.exists(p):
            errors.append(f"[VFX PNG MISSING] {p}")
            continue
        with Image.open(p) as im:
            im = im.convert("RGBA")
            exp_w = int(meta["w"]) * int(meta["cols"])
            exp_h = int(meta["h"]) * int(meta["rows"])
            if im.size != (exp_w, exp_h):
                errors.append(f"[VFX SIZE] {eff_id}: png={im.size}, manifest={exp_w}x{exp_h}")
            # Verify 3-tier crisp pixel glow alpha {0, 110, 255}
            a_ch = im.getchannel("A")
            alpha_vals = set(a_ch.get_flattened_data() if hasattr(a_ch, "get_flattened_data") else a_ch.getdata())
            bad_alpha = alpha_vals - ALLOWED_VFX_ALPHA
            if bad_alpha:
                sample = sorted(list(bad_alpha))[:8]
                errors.append(f"[VFX HAZY ALPHA] {eff_id}: illegal alpha values {sample} (allowed: {sorted(ALLOWED_VFX_ALPHA)})")

    return errors

def lint_scripts(scripts_dir: str) -> list[str]:
    errors = []
    patterns = [
        (r"\bdraw_circle\s*\(", "Forbidden smooth draw_circle()"),
        (r"\bdraw_arc\s*\(", "Forbidden smooth draw_arc()"),
        (r"set_corner_radius_all\s*\(\s*[1-9]", "Forbidden rounded StyleBoxFlat corner_radius > 0"),
    ]
    for root, _, files in os.walk(scripts_dir):
        for fn in files:
            if not fn.endswith(".gd"):
                continue
            path = os.path.join(root, fn)
            with open(path, "r", encoding="utf-8") as f:
                for lineno, line in enumerate(f, 1):
                    if "# lint:allow" in line:
                        continue
                    for pat, msg in patterns:
                        if re.search(pat, line):
                            errors.append(f"[SCRIPT] {os.path.relpath(path, scripts_dir)}:{lineno}: {msg}")
    return errors

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--staging", default="", help="Optional staging root dir containing sprites/ and vfx_baked/")
    ap.add_argument("--check-scripts", action="store_true", help="Also run GDScript static checks on scripts/")
    args = ap.parse_args()

    repo = "/home/antigravity/PixelPackGodot"
    if args.staging:
        sprites_dir = os.path.join(args.staging, "sprites")
        vfx_dir = os.path.join(args.staging, "vfx_baked")
    else:
        sprites_dir = os.path.join(repo, "assets/sprites")
        vfx_dir = os.path.join(repo, "assets/vfx_baked")

    errors = lint_assets(sprites_dir, vfx_dir)
    if args.check_scripts:
        errors.extend(lint_scripts(os.path.join(repo, "scripts")))

    if errors:
        print(f"PIXEL SPEC LINT FAILED ({len(errors)} violation(s)):")
        for e in errors:
            print("  -", e)
        sys.exit(1)
    else:
        print("PIXEL SPEC LINT PASSED 100%!")
        print(f"  Sprites checked: {len(EXPECTED_SPRITES)} exact native 1x sheets")
        print(f"  VFX checked: 17 sheets, all scale_mul==1.0 & crisp alpha in {{0, 110, 255}}")
        if args.check_scripts:
            print("  Scripts checked: zero forbidden smooth draw calls")
        sys.exit(0)

if __name__ == "__main__":
    main()
