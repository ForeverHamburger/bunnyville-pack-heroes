extends SceneTree

const Baker := preload("res://addons/pixelfx/bake/baker.gd")
const Px := preload("res://addons/pixelfx/core/px.gd")

const EFFECTS := [
	["holy/sunburst", "gold"],
	["holy/holy-pillar", "gold"],
	["holy/heal-aoe", "gold"],
	["holy/feather-burst", "gold"],
	["pickups/collect-burst", "gold"],
	["pickups/power-star", "gold"],
	["explosions/firework-burst", "gold"],
	["explosions/small-explosion", "fire"],
	["arcane/star-fall", "arcane"],
	["arcane/mana-burst", "ice"],
	["melee/sword-slash", "ice"],
	["melee/spin-slash", "ice"],
	["melee/claw-swipe", "arcane"],
	["ice/frost-nova", "ice"],
]

func _init() -> void:
	var out_dir := "res://assets/vfx_baked"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var manifest := {}
	for entry in EFFECTS:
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

		# Cap max width if huge; pack into a clean horizontal strip!
		var strip := Image.create(sz.x * n, sz.y, false, Image.FORMAT_RGBA8)
		strip.fill(Color(0, 0, 0, 0))
		for i in range(n):
			var fim: Image = frames[i]
			strip.blit_rect(fim, Rect2i(0, 0, sz.x, sz.y), Vector2i(i * sz.x, 0))

		var key := eid.replace("/", "__")
		var png_path := "%s/%s.png" % [out_dir, key]
		strip.save_png(ProjectSettings.globalize_path(png_path))
		manifest[eid] = {
			"path": png_path,
			"n": n,
			"fps": fps,
			"w": sz.x,
			"h": sz.y,
			"ox": orig.x,
			"oy": orig.y,
		}
		print("Baked %s -> %s (%d frames @ %dx%d, %.0ffps)" % [eid, png_path, n, sz.x, sz.y, fps])

	var mf := FileAccess.open(ProjectSettings.globalize_path(out_dir + "/manifest.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify(manifest, "\t"))
	mf.close()
	print("All %d pixelfx sprite sheets baked cleanly!" % manifest.size())
	quit(0)
