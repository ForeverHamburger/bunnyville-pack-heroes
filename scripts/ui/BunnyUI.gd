class_name BunnyUI
extends RefCounted

## Unified 100% Pure Pixel-Art 9-Slice UI Design System (32x32 @ 3x Integer Pixel Grid)!
## Powered by StyleBoxTexture 9-slice patches from res://assets/ui/pixel_ui_atlas.png
## + Fusion Pixel 12px Chinese Font + Pre-Baked GPU BakedFx2D (pixelfx-godot)!

const BakedFx2DScript := preload("res://scripts/ui/BakedFx2D.gd")
const UI_ATLAS_PATH := "res://assets/ui/pixel_ui_atlas.png"
const ICON_ATLAS_PATH := "res://assets/ui/pixel_icons.png"

# Core Palette Tokens (Warm High-Contrast Pixel Fantasy)
const INK := Color("#2b1812")
const INK_SOFT := Color("#5c3a26")
const PARCHMENT := Color("#fff6df")
const PARCHMENT_DEEP := Color("#edd8ab")
const PARCHMENT_INSET := Color("#e2c792")
const WOOD_LIGHT := Color("#9c6b43")
const WOOD_MID := Color("#7d4f2c")
const WOOD_DARK := Color("#54321a")
const GOLD := Color("#eba224")
const GOLD_BRIGHT := Color("#ffe278")
const GOLD_DEEP := Color("#a86314")
const EMERALD := Color("#4ca83b")
const EMERALD_HI := Color("#65c950")
const SKY := Color("#2e94d9")
const SKY_HI := Color("#4eb2f2")
const BERRY := Color("#d9538f")
const BERRY_HI := Color("#f06ea8")
const CORAL := Color("#cc594b")
const CORAL_HI := Color("#e37062")
const NIGHT_BG := Color("#141e3b")
const NIGHT_BORDER := Color("#eba92a")

# Patch indices in 4x4 grid (each cell 72x72 = 24x24 logical @ 3x)
const P_PARCHMENT := 0
const P_PARCHMENT_GOLD := 1
const P_WOOD := 2
const P_CELESTIAL := 3
const P_INSET := 4
const P_EMERALD := 5
const P_GOLD := 6
const P_SKY := 7
const P_BERRY := 8
const P_CORAL := 9
const P_WOOD_BTN := 10
const P_TAB_ACTIVE := 11
const P_EMERALD_P := 12
const P_GOLD_P := 13
const P_SKY_P := 14
const P_DISABLED := 15

static var _ui_atlas_tex: Texture2D = null
static var _icon_atlas_tex: Texture2D = null
static var _vfx_manifest: Dictionary = {}
static var _vfx_textures: Dictionary = {}
static var _vfx_loaded: bool = false

static func _get_ui_atlas() -> Texture2D:
	if _ui_atlas_tex == null:
		_ui_atlas_tex = load(UI_ATLAS_PATH)
	return _ui_atlas_tex

static func _get_icon_atlas() -> Texture2D:
	if _icon_atlas_tex == null:
		_icon_atlas_tex = load(ICON_ATLAS_PATH)
	return _icon_atlas_tex

static func make_9slice(patch_idx: int, margin: float = 21.0, pad_l: float = 10.0, pad_r: float = 10.0, pad_t: float = 6.0, pad_b: float = 8.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var sbt := StyleBoxTexture.new()
	sbt.texture = _get_ui_atlas()
	var col := patch_idx % 4
	var row := patch_idx / 4
	sbt.region_rect = Rect2(float(col) * 72.0, float(row) * 72.0, 72.0, 72.0)
	sbt.texture_margin_left = margin
	sbt.texture_margin_right = margin
	sbt.texture_margin_top = margin
	sbt.texture_margin_bottom = margin
	sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sbt.content_margin_left = pad_l
	sbt.content_margin_right = pad_r
	sbt.content_margin_top = pad_t
	sbt.content_margin_bottom = pad_b
	sbt.modulate_color = tint
	return sbt

static func _pick_patch_for_color(bg: Color) -> int:
	# Intelligently map any legacy color argument to the nearest hand-drawn 9-slice pixel patch!
	var r := bg.r; var g := bg.g; var b := bg.b
	if r < 0.25 and g < 0.30 and b > 0.20:
		return P_CELESTIAL
	if r > 0.88 and g > 0.84 and b > 0.70:
		return P_PARCHMENT
	if g > r * 1.15 and g > b * 1.15:
		return P_EMERALD
	if b > r * 1.25 and b > 0.55:
		return P_SKY
	if r > 0.70 and b > 0.42 and g < 0.55:
		return P_BERRY
	if r > 0.72 and g > 0.50 and b < 0.35:
		return P_GOLD
	if r > 0.65 and g < 0.45 and b < 0.40:
		return P_CORAL
	if r > 0.40 and g > 0.25 and b < 0.35:
		return P_WOOD_BTN
	return P_PARCHMENT

static func make_panel_box(bg: Color, border: Color = INK, _bw: int = 3, _bottom_lip: int = 6, _radius: int = 10, _shadow: bool = true) -> StyleBox:
	# Pure stepped pixel 9-slice panel (zero smooth anti-aliased vector corners!)
	if bg.a < 0.98 and bg.r < 0.25:
		return make_9slice(P_CELESTIAL, 12.0, 6.0, 6.0, 4.0, 6.0, Color(1, 1, 1, maxf(0.92, bg.a)))
	var pidx := _pick_patch_for_color(bg)
	var tint := Color.WHITE
	if pidx == P_PARCHMENT:
		if border.r > 0.80 and border.g > 0.55 and border.b < 0.35:
			pidx = P_PARCHMENT_GOLD
		elif bg.b > bg.r + 0.04 or bg.r > bg.g + 0.04 or bg.g > bg.r + 0.04:
			tint = bg.lerp(Color.WHITE, 0.35)
	return make_9slice(pidx, 12.0, 6.0, 6.0, 4.0, 6.0, tint)

static func make_parchment_panel(_radius: int = 12, gold_trim: bool = false) -> StyleBox:
	return make_9slice(P_PARCHMENT_GOLD if gold_trim else P_PARCHMENT, 18.0, 8.0, 8.0, 6.0, 8.0)

static func make_wood_panel(_radius: int = 14) -> StyleBox:
	return make_9slice(P_WOOD, 18.0, 8.0, 8.0, 6.0, 8.0)

static func make_inset_well(bg: Color = PARCHMENT_DEEP, _border: Color = Color("#c7a875"), _radius: int = 8) -> StyleBox:
	var tint := Color.WHITE
	if bg != PARCHMENT_DEEP:
		tint = bg.lerp(Color.WHITE, 0.25)
	return make_9slice(P_INSET, 9.0, 6.0, 6.0, 3.0, 3.0, tint)

static func make_celestial_panel(_radius: int = 14) -> StyleBox:
	return make_9slice(P_CELESTIAL, 18.0, 8.0, 8.0, 6.0, 8.0)

static func make_pill(bg: Color, border: Color, _radius: int = 14) -> StyleBox:
	var pidx := _pick_patch_for_color(bg)
	var tint := Color.WHITE
	if pidx == P_PARCHMENT:
		if border.r > 0.80 and border.g > 0.50 and border.b < 0.35:
			pidx = P_PARCHMENT_GOLD
		else:
			tint = bg.lerp(Color.WHITE, 0.35)
	return make_9slice(pidx, 9.0, 8.0, 8.0, 3.0, 4.0, tint)

static func add_corner_rivets(_panel: Control, _col: Color = GOLD_BRIGHT, _inset: float = 7.0, _sz: float = 5.0) -> void:
	# Pixel 9-slice frames in pixel_ui_atlas.png ALREADY have authentic baked 2x2 golden corner rivets!
	pass

static func make_pixel_icon(icon_idx: int, draw_size: float = 24.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var at := AtlasTexture.new()
	at.atlas = _get_icon_atlas()
	at.region = Rect2(float(clampi(icon_idx, 0, 7)) * 36.0, 0.0, 36.0, 36.0)
	tr.texture = at
	tr.size = Vector2(draw_size, draw_size)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func make_label(txt: String, font_size: int, col: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline_size: int = 0, outline_col: Color = INK) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	if outline_size > 0:
		l.add_theme_color_override("font_outline_color", outline_col)
		l.add_theme_constant_override("outline_size", outline_size)
	return l

static func make_button(txt: String, bg: Color, _hover_bg: Color, font_size: int = 18, text_col: Color = Color("#fffef8"), outlined: bool = true) -> Button:
	var b := Button.new()
	b.text = txt
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, text_col)
	b.add_theme_color_override("font_disabled_color", Color("#756858"))
	if outlined:
		b.add_theme_color_override("font_outline_color", INK)
		b.add_theme_constant_override("outline_size", 3)

	var pidx := _pick_patch_for_color(bg)
	var p_pressed := pidx
	match pidx:
		P_EMERALD: p_pressed = P_EMERALD_P
		P_GOLD: p_pressed = P_GOLD_P
		P_SKY: p_pressed = P_SKY_P

	var n := make_9slice(pidx, 15.0, 10.0, 10.0, 5.0, 9.0, Color.WHITE)
	var h := make_9slice(pidx, 15.0, 10.0, 10.0, 5.0, 9.0, Color(1.08, 1.08, 1.04, 1.0))
	var p := make_9slice(p_pressed, 15.0, 10.0, 10.0, 8.0, 6.0, Color(0.95, 0.95, 0.95, 1.0))
	var d := make_9slice(P_DISABLED, 15.0, 10.0, 10.0, 5.0, 9.0, Color.WHITE)

	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", d)
	return b

static func make_progress_bar(fill_col: Color, _bg_col: Color = Color("#e5d5b3")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bar.add_theme_stylebox_override("background", make_9slice(P_INSET, 9.0, 3.0, 3.0, 3.0, 3.0))
	# Crisp stepped pixel bar fill (zero rounded vector corners!)
	var f := StyleBoxFlat.new()
	f.bg_color = fill_col
	f.border_color = fill_col.lightened(0.35)
	f.border_width_top = 3
	f.border_width_bottom = 3
	f.set_corner_radius_all(0)
	bar.add_theme_stylebox_override("fill", f)
	return bar

static func _ensure_vfx_loaded() -> void:
	if _vfx_loaded:
		return
	_vfx_loaded = true
	var mpath := "res://assets/vfx_baked/manifest.json"
	if not FileAccess.file_exists(mpath):
		return
	var f := FileAccess.open(mpath, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		_vfx_manifest = parsed

static func preload_one_vfx() -> bool:
	_ensure_vfx_loaded()
	for key in _vfx_manifest.keys():
		if not _vfx_textures.has(key):
			var info: Dictionary = _vfx_manifest[key]
			var tex: Texture2D = load(String(info["path"]))
			if tex != null:
				_vfx_textures[key] = tex
			return true
	return false

static func preload_all_vfx() -> void:
	_ensure_vfx_loaded()
	for key in _vfx_manifest.keys():
		if not _vfx_textures.has(key):
			var info: Dictionary = _vfx_manifest[key]
			var tex: Texture2D = load(String(info["path"]))
			if tex != null:
				_vfx_textures[key] = tex

static func _palette_tint(palette_name: String) -> Color:
	match palette_name:
		"gold": return Color("#fff2c2")
		"holy": return Color("#fff8d6")
		"ice": return Color("#c9f2ff")
		"arcane": return Color("#eac7ff")
		"fire": return Color("#ffd0a8")
		_: return Color.WHITE

static func spawn_pixelfx(parent: Node, effect_id: String, pos: Vector2, scale_fac: float = 2.6, palette_name: String = "", speed: float = 1.0, slot_tag: String = "") -> Node2D:
	if parent == null:
		return null
	_ensure_vfx_loaded()
	var key := effect_id
	if not _vfx_manifest.has(key):
		key = "pickups/power-star"
	if not _vfx_manifest.has(key):
		return null

	for ch in parent.get_children():
		if not is_instance_valid(ch) or ch.is_queued_for_deletion():
			continue
		if not ch.has_meta("vfx_key"):
			continue
		var same_slot := (not slot_tag.is_empty()) and String(ch.get_meta("vfx_slot", "")) == slot_tag
		var same_spot := String(ch.get_meta("vfx_key", "")) == key and (ch is Node2D) and (ch as Node2D).position.distance_to(pos) <= 64.0
		if same_slot or same_spot:
			ch.queue_free()

	var info: Dictionary = _vfx_manifest[key]
	var tex: Texture2D = _vfx_textures.get(key, null)
	if tex == null:
		tex = load(String(info["path"]))
		if tex == null:
			return null
		_vfx_textures[key] = tex
	var fx: Sprite2D = BakedFx2DScript.new()
	fx.set_meta("vfx_key", key)
	if not slot_tag.is_empty():
		fx.set_meta("vfx_slot", slot_tag)
	var smul := float(info.get("scale_mul", 1.0))
	fx.call(
		"play_baked",
		tex,
		int(info["n"]),
		int(info.get("cols", int(info["n"]))),
		int(info.get("rows", 1)),
		float(info["fps"]),
		Vector2(float(info["ox"]), float(info["oy"])),
		speed,
		_palette_tint(palette_name)
	)
	fx.position = pos
	fx.scale = Vector2(scale_fac * smul, scale_fac * smul)
	parent.add_child(fx)
	return fx
