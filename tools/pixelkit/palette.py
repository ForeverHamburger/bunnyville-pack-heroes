#!/usr/bin/env python3
"""
Bunnyville v4 master palette.

Every colour ramp in the game is produced by ONE function (`ramp()`), so heroes,
monsters, boss, ground tiles, props, UI frames and VFX all share the same
hue-shift language:
  * shadows rotate toward cool violet-blue (hue 255deg), gain saturation, lose value
  * highlights rotate toward warm sunlight yellow (hue 55deg), lose saturation, gain value
Ramps have 6 tones: [0]=line/ink, [1]=deep shadow, [2]=shadow, [3]=base, [4]=lit, [5]=highlight.
"""
import colorsys


def hx(h: str):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def to_hex(c) -> str:
    return "#%02x%02x%02x" % (c[0], c[1], c[2])


def _rot_toward(h: float, target: float, amt: float) -> float:
    """Rotate hue h (0..1) toward target (0..1) by amt (0..1 of a full turn), along the shortest arc."""
    d = (target - h + 0.5) % 1.0 - 0.5
    step = max(-abs(amt), min(abs(amt), d))
    return (h + step) % 1.0


def ramp(base_hex: str, hue_shift: float = 1.0, contrast: float = 1.0, sat: float = 1.0):
    """6-tone hue-shifted ramp from a single base colour."""
    r, g, b = [v / 255.0 for v in hx(base_hex)]
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    s = min(1.0, s * sat)
    cool, warm = 255.0 / 360.0, 55.0 / 360.0
    # (hue rotation amount, sat multiplier, value multiplier/offset)
    spec = [
        (0.085, 1.30, 0.30),   # 0 line / ink
        (0.060, 1.22, 0.52),   # 1 deep shadow
        (0.032, 1.10, 0.74),   # 2 shadow
        (0.000, 1.00, 1.00),   # 3 base
        (-0.028, 0.82, 1.14),  # 4 lit
        (-0.050, 0.55, 1.30),  # 5 highlight
    ]
    out = []
    for i, (rot, sm, vm) in enumerate(spec):
        rot *= hue_shift
        hh = _rot_toward(h, cool, rot) if rot >= 0 else _rot_toward(h, warm, -rot)
        # low-saturation colours (whites/greys) get a gentle tint so shadows are never dead grey
        ss = s * sm
        if s < 0.18:
            ss = s * sm + (0.10 if i <= 2 else 0.0)
        vm = 1.0 + (vm - 1.0) * contrast
        vv = v * vm
        if vv > 1.0:  # push overflow into desaturation (keeps highlights bright but not neon)
            ss *= max(0.25, 1.0 - (vv - 1.0) * 1.6)
            vv = 1.0
        ss = max(0.0, min(1.0, ss))
        rr, gg, bb = colorsys.hsv_to_rgb(hh, ss, max(0.0, min(1.0, vv)))
        out.append((int(round(rr * 255)), int(round(gg * 255)), int(round(bb * 255))))
    return tuple(out)


def mix(c1, c2, t: float):
    t = max(0.0, min(1.0, t))
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3))


# ---------------------------------------------------------------------------
# Global ink: deep warm plum. Outer outlines blend toward this.
INK = hx("#1c1220")
WHITE = hx("#fffbef")
SPARK = hx("#ffffff")

# ---------------------------------------------------------------------------
# Master ramps (characters / props / UI all pick from here)
R = {
    # fur & skin
    "fur_white": ramp("#f6efe8", hue_shift=1.3, contrast=0.62),
    "fur_cream": ramp("#f2d6a8"),
    "fur_orange": ramp("#ef8a3c"),
    "fur_redpanda": ramp("#d9622b"),
    "fur_brown": ramp("#8a5a3c"),
    "fur_lilac": ramp("#a58ad6"),
    "fur_grey": ramp("#a7a2ae"),
    "ear_pink": ramp("#f6a5b5"),
    "blush": ramp("#ff8fa6"),
    "owl_brown": ramp("#9b6b4a"),
    "owl_cream": ramp("#ecd5b0"),
    "wool": ramp("#f7efe0", hue_shift=1.3, contrast=0.62),
    # cloth
    "cloth_red": ramp("#d93a4b"),
    "cloth_blue": ramp("#3d6fd1"),
    "cloth_navy": ramp("#2c3f86"),
    "cloth_green": ramp("#4f9b45"),
    "cloth_forest": ramp("#3d7a3c"),
    "cloth_purple": ramp("#7a4cc2"),
    "cloth_teal": ramp("#2f9e9a"),
    "cloth_pink": ramp("#e86f9e"),
    "cloth_cream": ramp("#efe1c0"),
    "leather": ramp("#93583a"),
    "leather_dark": ramp("#5e3a2c"),
    # metals & gems
    "steel": ramp("#b3c0d2", contrast=1.0),
    "gold": ramp("#f0b432", contrast=1.1),
    "bronze": ramp("#c27a3a"),
    "ruby": ramp("#e8304f"),
    "sapphire": ramp("#2f8ff0"),
    "emerald": ramp("#2fc47a"),
    "amethyst": ramp("#a35cf0"),
    "ice": ramp("#8fe6ff", contrast=0.9),
    # nature / monsters
    "jelly_green": ramp("#4fd98c"),
    "jelly_mint": ramp("#7ef0b0"),
    "leaf": ramp("#58b04a"),
    "leaf_dark": ramp("#3a8a44"),
    "moss": ramp("#86c247"),
    "stone": ramp("#9aa0a8", hue_shift=1.2),
    "stone_warm": ramp("#b5a48f"),
    "wood": ramp("#a8693d"),
    "wood_light": ramp("#d49a5c"),
    "bark": ramp("#7a4e33"),
    "mush_red": ramp("#e8434e"),
    "mush_cap_dot": ramp("#fff3e2"),
    "bat_purple": ramp("#8a63d6"),
    "acorn_cap": ramp("#8b5a35"),
    "acorn_nut": ramp("#c98b4e"),
    "potion_pink": ramp("#ff6fb0"),
    "flower_yellow": ramp("#ffd23f"),
    "flower_pink": ramp("#ff9ec4"),
    "flower_blue": ramp("#7ec8ff"),
    "water": ramp("#4aa8e0"),
    "dirt": ramp("#b98552"),
    "sand": ramp("#e3c27a"),
}
