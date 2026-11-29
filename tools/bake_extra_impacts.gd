extends SceneTree

const Baker := preload("res://addons/pixelfx/bake/baker.gd")
const Px := preload("res://addons/pixelfx/core/px.gd")

const EXTRA_EFFECTS := [
	["impacts/hit-spark", "gold"],
	["impacts/crit-hit", "gold"],
	["impacts/ground-slam", "fire"],
]

func _init() -> void:
	var out_dir := "res://assets/vfx_baked"
	var raw_dir := ProjectSettings.globalize_path(out_dir + "/_tmp_impacts")
	DirAccess.make_dir_recursive_absolute(raw_dir)
	var meta := {}
	for entry in EXTRA_EFFECTS:
		var eid: String = entry[0]
		var pal_name: String = entry[1]
		var script_path := "res://addons/pixelfx/fx/%s.gd" % eid
		var mod: Script = load(script_path)
		if mod == null:
			push_error("Missing pixelfx script: " + script_path)
			continue
		var opts := {}
		if not pal_name.is_empty() and Px.PAL.has(pal_name):
			opts["palette"] = Px.PAL[pal_name]
		var baked: Dictionary = Baker.bake(mod, opts, "")
		var n: int = int(baked["n"])
		var sz: Vector2i = baked["size"]
		var orig: Vector2i = baked["origin"]
		var fps: float = float(baked["fps"])
		var frames: Array = baked["combined"]

		var strip := Image.create(sz.x * n, sz.y, false, Image.FORMAT_RGBA8)
		strip.fill(Color(0, 0, 0, 0))
		for i in range(n):
			var fim: Image = frames[i]
			strip.blit_rect(fim, Rect2i(0, 0, sz.x, sz.y), Vector2i(i * sz.x, 0))

		var key := eid.replace("/", "__")
		var png_path := "%s/%s.png" % [raw_dir, key]
		strip.save_png(png_path)
		meta[eid] = {
			"raw_path": png_path,
			"key": key,
			"n": n,
			"fps": fps,
			"w": sz.x,
			"h": sz.y,
			"ox": orig.x,
			"oy": orig.y,
		}
		print("Baked raw impact %s (%d frames @ %dx%d, %.0ffps)" % [eid, n, sz.x, sz.y, fps])

	var mf := FileAccess.open(raw_dir + "/raw_meta.json", FileAccess.WRITE)
	mf.store_string(JSON.stringify(meta, "\t"))
	mf.close()
	quit(0)
