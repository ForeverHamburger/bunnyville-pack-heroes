class_name BunnyUI
extends RefCounted

## Unified 100% Pure-Code V4 Commercial Pixel-Art UI System (Soul Knight Prequel Spec)!
## Powered by crisp 1:1 StyleBoxTexture 9-slice patches from res://assets/ui/v4/
## + res://assets/ui/v4/icons.png (24x24 & 16x16 engine-rendered icons)
## + Fusion Pixel 12px Chinese Font + Pre-Baked GPU BakedFx2D!

const BakedFx2DScript := preload("res://scripts/ui/BakedFx2D.gd")
const V4_UI_DIR := "res://assets/ui/v4/"
const V4_KIT_JSON := "res://assets/ui/v4/ui_kit.json"
const V4_ICONS_PNG := "res://assets/ui/v4/icons.png"
const V4_ICONS_JSON := "res://assets/ui/v4/icons.json"

# Core Palette Tokens (Unified V4 Warm High-Contrast Pixel Fantasy)
const INK := Color("#1c1220")
const INK_SOFT := Color("#54382c")
const PARCHMENT := Color("#f7ebd0")
const PARCHMENT_DEEP := Color("#e8d3a8")
const PARCHMENT_INSET := Color("#dcc290")
const WOOD_LIGHT := Color("#8a5838")
const WOOD_MID := Color("#5c3624")
const WOOD_DARK := Color("#3d2219")
const GOLD := Color("#f0b432")
const GOLD_BRIGHT := Color("#ffe066")
const GOLD_DEEP := Color("#a86314")
const EMERALD := Color("#4fa845")
const EMERALD_HI := Color("#69c95a")
const SKY := Color("#3d78d8")
const SKY_HI := Color("#5ba0f7")
const BERRY := Color("#e05c94")
const BERRY_HI := Color("#f57ab0")
const CORAL := Color("#d9414e")
const CORAL_HI := Color("#f2616d")
const NIGHT_BG := Color("#1c172b")
const NIGHT_BORDER := Color("#f0b432")

# Legacy patch enum constants kept for 100% call-site compatibility (mapped to v4 textures)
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

const _PATCH_TO_V4 := {
	P_PARCHMENT: "panel_parchment",
	P_PARCHMENT_GOLD: "panel_parchment",
	P_WOOD: "panel_wood",
	P_CELESTIAL: "inset_dark",
	P_INSET: "inset_well",
	P_EMERALD: "btn_green_normal",
	P_GOLD: "btn_gold_normal",
	P_SKY: "btn_blue_normal",
	P_BERRY: "btn_pink_normal",
	P_CORAL: "btn_red_normal",
	P_WOOD_BTN: "tab_idle",
	P_TAB_ACTIVE: "tab_active",
	P_EMERALD_P: "btn_green_pressed",
	P_GOLD_P: "btn_gold_pressed",
	P_SKY_P: "btn_blue_pressed",
	P_DISABLED: "btn_green_disabled",
}

const _LEGACY_ICON_NAMES := [
	"coin", "crystal", "sword", "card_pack",
	"star", "heart", "sound_on", "crown",
]

static var _v4_kit_meta: Dictionary = {}
static var _v4_kit_loaded: bool = false
static var _v4_tex_cache: Dictionary = {}
static var _v4_icons_tex: Texture2D = null
static var _v4_icons_meta: Dictionary = {}
static var _vfx_manifest: Dictionary = {}
static var _vfx_textures: Dictionary = {}
static var _vfx_loaded: bool = false

static func _ensure_v4_loaded() -> void:
	if _v4_kit_loaded:
		return
	_v4_kit_loaded = true
	if FileAccess.file_exists(V4_KIT_JSON):
		var f := FileAccess.open(V4_KIT_JSON, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				_v4_kit_meta = parsed.get("items", {})
	if FileAccess.file_exists(V4_ICONS_JSON):
		var fi := FileAccess.open(V4_ICONS_JSON, FileAccess.READ)
		if fi != null:
			var pi: Variant = JSON.parse_string(fi.get_as_text())
			if typeof(pi) == TYPE_DICTIONARY:
				_v4_icons_meta = pi.get("icons", {})
	_v4_icons_tex = load(V4_ICONS_PNG)

static func _get_v4_tex(item_name: String) -> Texture2D:
	_ensure_v4_loaded()
	if _v4_tex_cache.has(item_name):
		return _v4_tex_cache[item_name]
	var path := V4_UI_DIR + item_name + ".png"
	var tex: Texture2D = load(path)
	if tex != null:
		_v4_tex_cache[item_name] = tex
	return tex

static func make_v4_box(item_name: String, tint: Color = Color.WHITE, pad_override: Vector4 = Vector4(-1, -1, -1, -1)) -> StyleBoxTexture:
	_ensure_v4_loaded()
	var sbt := StyleBoxTexture.new()
	var tex := _get_v4_tex(item_name)
	if tex == null:
		tex = _get_v4_tex("panel_parchment")
	sbt.texture = tex
	var meta: Dictionary = _v4_kit_meta.get(item_name, {})
	var tm: Dictionary = meta.get("texture_margin", {})
	sbt.texture_margin_left = float(tm.get("left", 8))
	sbt.texture_margin_top = float(tm.get("top", 8))
	sbt.texture_margin_right = float(tm.get("right", 8))
	sbt.texture_margin_bottom = float(tm.get("bottom", 8))
	sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	var cm: Dictionary = meta.get("content_margin", {})
	sbt.content_margin_left = pad_override.x if pad_override.x >= 0.0 else float(cm.get("left", 6))
	sbt.content_margin_top = pad_override.y if pad_override.y >= 0.0 else float(cm.get("top", 4))
	sbt.content_margin_right = pad_override.z if pad_override.z >= 0.0 else float(cm.get("right", 6))
	sbt.content_margin_bottom = pad_override.w if pad_override.w >= 0.0 else float(cm.get("bottom", 6))
	sbt.modulate_color = tint
	return sbt

static func make_9slice(patch_idx: int, _margin: float = 12.0, pad_l: float = 8.0, pad_r: float = 8.0, pad_t: float = 4.0, pad_b: float = 6.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var key := String(_PATCH_TO_V4.get(patch_idx, "panel_parchment"))
	return make_v4_box(key, tint, Vector4(pad_l, pad_t, pad_r, pad_b))

static func _pick_patch_for_color(bg: Color) -> int:
	var r := bg.r; var g := bg.g; var b := bg.b
	if r < 0.25 and g < 0.30 and b > 0.16:
		return P_CELESTIAL
	if r > 0.88 and g > 0.82 and b > 0.68:
		return P_PARCHMENT
	if g > r * 1.15 and g > b * 1.12:
		return P_EMERALD
	if b > r * 1.22 and b > 0.52:
		return P_SKY
	if r > 0.68 and b > 0.42 and g < 0.58:
		return P_BERRY
	if r > 0.72 and g > 0.50 and b < 0.36:
		return P_GOLD
	if r > 0.65 and g < 0.48 and b < 0.42:
		return P_CORAL
	if r > 0.24 and g > 0.14 and b < 0.30:
		return P_WOOD_BTN
	return P_PARCHMENT

static func _color_to_btn_prefix(bg: Color) -> String:
	match _pick_patch_for_color(bg):
		P_EMERALD: return "btn_green"
		P_GOLD: return "btn_gold"
		P_SKY: return "btn_blue"
		P_BERRY: return "btn_pink"
		P_CORAL: return "btn_red"
		_: return "btn_gold"

static func make_panel_box(bg: Color, _border: Color = INK, _bw: int = 3, _bottom_lip: int = 6, _radius: int = 10, _shadow: bool = true) -> StyleBox:
	if bg.r < 0.25 and bg.g < 0.28:
		return make_v4_box("panel_hud", Color(1, 1, 1, maxf(0.95, bg.a)))
	var pidx := _pick_patch_for_color(bg)
	if pidx == P_PARCHMENT:
		return make_v4_box("panel_parchment")
	if pidx == P_WOOD_BTN:
		return make_v4_box("panel_wood")
	return make_v4_box(String(_PATCH_TO_V4.get(pidx, "panel_parchment")))

static func make_parchment_panel(_radius: int = 12, _gold_trim: bool = false) -> StyleBox:
	return make_v4_box("panel_parchment")

static func make_wood_panel(_radius: int = 14) -> StyleBox:
	return make_v4_box("panel_wood")

static func make_hud_panel() -> StyleBox:
	return make_v4_box("panel_hud")

static func make_inset_well(bg: Color = PARCHMENT_DEEP, _border: Color = Color("#c7a875"), _radius: int = 8) -> StyleBox:
	if bg.r < 0.30 and bg.g < 0.30:
		return make_v4_box("inset_dark")
	var tint := Color.WHITE
	if bg != PARCHMENT_DEEP and (bg.r < 0.85 or bg.g < 0.85 or bg.b < 0.85):
		tint = bg.lerp(Color.WHITE, 0.45)
	return make_v4_box("inset_well", tint)

static func make_dark_well() -> StyleBox:
	return make_v4_box("inset_dark")

static func make_dark_pill() -> StyleBox:
	return make_v4_box("pill_dark")

static func make_celestial_panel(_radius: int = 14) -> StyleBox:
	return make_v4_box("panel_hud", Color("#d8d6ff"))

static func make_minimap_frame() -> StyleBox:
	return make_v4_box("minimap_frame")

static func make_tag(color_name: String = "green") -> StyleBox:
	return make_v4_box("tag_" + color_name)

static func make_card_frame(rarity: String = "common") -> StyleBox:
	return make_v4_box("card_" + rarity)

static func make_pill(bg: Color, _border: Color = INK, _radius: int = 14) -> StyleBox:
	var pidx := _pick_patch_for_color(bg)
	match pidx:
		P_EMERALD: return make_v4_box("tag_green")
		P_SKY: return make_v4_box("tag_blue")
		P_BERRY: return make_v4_box("tag_pink")
		P_GOLD: return make_v4_box("tag_gold")
		P_CORAL: return make_v4_box("tag_red")
		P_CELESTIAL: return make_v4_box("pill_dark")
		_: return make_v4_box("pill")

static func add_corner_rivets(_panel: Control, _col: Color = GOLD_BRIGHT, _inset: float = 7.0, _sz: float = 5.0) -> void:
	# V4 9-slice frames already include crisp baked gold corner rivets & 2-step bevels!
	pass

static func make_v4_icon(icon_name: String, draw_size: float = 24.0) -> TextureRect:
	_ensure_v4_loaded()
	var tr := TextureRect.new()
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var key := icon_name
	if draw_size <= 16.0 and _v4_icons_meta.has(icon_name + "_16"):
		key = icon_name + "_16"
	var rect_arr: Array = _v4_icons_meta.get(key, _v4_icons_meta.get("star", [0, 0, 24, 24]))
	var at := AtlasTexture.new()
	at.atlas = _v4_icons_tex
	at.region = Rect2(float(rect_arr[0]), float(rect_arr[1]), float(rect_arr[2]), float(rect_arr[3]))
	tr.texture = at
	tr.size = Vector2(draw_size, draw_size)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func make_pixel_icon(icon_idx: int, draw_size: float = 24.0) -> TextureRect:
	var nm: String = String(_LEGACY_ICON_NAMES[clampi(icon_idx, 0, _LEGACY_ICON_NAMES.size() - 1)])
	return make_v4_icon(nm, draw_size)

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

	var prefix := _color_to_btn_prefix(bg)
	var n := make_v4_box(prefix + "_normal")
	var h := make_v4_box(prefix + "_hover")
	var p := make_v4_box(prefix + "_pressed")
	var d := make_v4_box(prefix + "_disabled")

	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", d)
	return b

static func make_progress_bar(fill_col: Color, _bg_col: Color = Color("#241b30")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fill_key := "progress_fill_hp"
	if fill_col.r > 0.72 and fill_col.g < 0.48:
		fill_key = "progress_fill_boss"
	elif fill_col.r > 0.75 and fill_col.g > 0.55 and fill_col.b < 0.40:
		fill_key = "progress_fill_time"
	elif fill_col.b > 0.65 and fill_col.r < 0.50:
		fill_key = "progress_fill_xp"
	bar.add_theme_stylebox_override("background", make_v4_box("progress_bg"))
	bar.add_theme_stylebox_override("fill", make_v4_box(fill_key))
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
	var locked_s := 2.0 if scale_fac >= 3.0 else 1.0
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
	fx.position = Vector2(roundf(pos.x), roundf(pos.y))
	fx.scale = Vector2(locked_s * smul, locked_s * smul)
	parent.add_child(fx)
	return fx
