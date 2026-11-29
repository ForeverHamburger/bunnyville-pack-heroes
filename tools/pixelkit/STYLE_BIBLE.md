# Bunnyville v4 Style Bible (100% pure code, zero AI images)

Reference quality bar: *Soul Knight Prequel* / *Kai Shan Hai* finished commercial pixel art.
Everything is rendered by `tools/pixelkit/engine.py` (deferred-shading G-buffer pixel engine) with
ramps from `tools/pixelkit/palette.py`. Reference implementation: `tools/pixelkit/calib_bunny.py`.

## 1. Pixel density (hard rule)
* 1 asset pixel = 1 screen pixel in the 540x960 game. No asset is ever scaled by a non-integer.
* Heroes 128x128 per frame, monsters 128x128, boss 160x160, tiles 32x32, props native size, UI 1x.

## 2. Light & palette (hard rule)
* Key light from **top-left-front**, cool rim/bounce from bottom-right. Never light from another side.
* Only use ramps produced by `palette.ramp()` (6 tones: 0 line, 1 deep, 2 shadow, 3 base, 4 lit, 5 highlight).
  Add new colours with `ramp("#hex")` in your own module; do not hand-pick unrelated RGB values.
* Whites/creams use `contrast≈0.6` so shadows stay light lavender, never dirty grey.

## 3. Line art
* Actors & props: engine outer outline (coloured, blended to plum INK `#1c1220`), inner lines + cast shadows ON.
* Ground tiles & ground decals: **no outline**, lower contrast (`contrast 0.7-0.85`), saturation ~15-25% below actors,
  so actors/VFX pop. Ground may use ordered 2x2 dithering for soft transitions; actors may NOT use dithering.
* Props must sit in the ground: a flat contact shadow (ground's own tone 1/2, not black) under every prop
  and 1-3 ground grass tufts overlapping the prop base. This is what fixes the "stickers on a map" look.

## 4. Characters
* Chibi: head ≈ 45-50% of total height, big expressive `anime_eye` eyes, blush via `tint`.
* 3/4 view facing screen-right. Weapon hand on screen-right, off-hand/shield on screen-left.
* 128 canvas: tallest point (ear/hat tip) ≥ y 6, **feet baseline y = 118** for every hero frame, horizontal centre x≈64.
  Keep 2px margin to canvas edges incl. outline in ALL frames (strike weapons too).
* Heroes: rows 0 idle, 1 idle-breathe (blink), 2/3/4 run cycle (used as 2,3,4,3), 5 strike (big readable smear allowed
  in glow material). Monsters: 4 frames (bob/squash loop). Boss: 4 frames, baseline y = 150 in 160 canvas.
* Each character needs ≥3 distinct materials, one clear silhouette accent (ears/hat/crown/wings) and a
  readable signature colour different from all other characters.

## 5. Materials (engine `mat`)
`fur`/`skin` soft wrap; `cloth` (+`tex="cloth"`), `metal` (sky-band reflection + spec), `jelly` (subsurface + spec),
`gem` (facets), `wood` (`tex="wood"`), `leaf` (`tex="leaf"` clumps), `stone` (`tex="stone"`), `glow` (emissive), `matte`.
Use `clip=part, keep_normal=True` to paint decals (belts, stripes, patterns, inner ears) onto an existing form.

## 6. Review loop (mandatory)
Render → save a 2x/4x preview on a mid-tone ground (`#3a5c46`) → `view_file` it → fix → repeat. Iterate until it
looks like finished commercial art, not "programmer art". Check: silhouette readability at 1x, no orphan noise,
consistent light side, eyes alive (not sleepy), no clipping at canvas edges.
