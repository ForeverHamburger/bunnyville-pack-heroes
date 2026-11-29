class_name BunnyUI
extends RefCounted

## Unified Sephiria / World Flipper Cozy Pixel-Fantasy UI Design System!
## Shared across Main chrome, Hub Stage Select, 3D Pack Opener, Constellation Talent Tree & Hero Codex.

const PixelFx2DScript := preload("res://addons/pixelfx/nodes/pixel_fx_2d.gd")

# Core Palette Tokens (Warm Cozy Sephiria + World Flipper Vibrance)
const INK := Color("#382117")
const INK_SOFT := Color("#6b4934")
const PARCHMENT := Color("#fff8e7")
const PARCHMENT_DEEP := Color("#f2e2be")
const PARCHMENT_INSET := Color("#e8d3a5")
const WOOD_LIGHT := Color("#a87447")
const WOOD_MID := Color("#7d4f2c")
const WOOD_DARK := Color("#54321a")
const GOLD := Color("#f0b132")
const GOLD_BRIGHT := Color("#ffe074")
const GOLD_DEEP := Color("#b86b00")
const EMERALD := Color("#4ca83b")
const EMERALD_HI := Color("#62c24e")
const SKY := Color("#2f94d6")
const SKY_HI := Color("#48aeef")
const BERRY := Color("#d9538f")
const BERRY_HI := Color("#ee6ca6")
const CORAL := Color("#cc5a4b")
const CORAL_HI := Color("#e06d5e")
const NIGHT_BG := Color("#141d38")
const NIGHT_BORDER := Color("#d9a441")

static func make_panel_box(bg: Color, border: Color = INK, bw: int = 3, bottom_lip: int = 6, radius: int = 10, shadow: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = maxi(bw, bottom_lip)
	sb.set_corner_radius_all(radius)
	if shadow:
		sb.shadow_color = Color(0.20, 0.11, 0.06, 0.28)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 4)
	return sb

static func make_parchment_panel(radius: int = 12, gold_trim: bool = false) -> StyleBoxFlat:
	var bcol := GOLD_DEEP if gold_trim else INK
	return make_panel_box(PARCHMENT, bcol, 3, 6, radius, true)

static func make_wood_panel(radius: int = 14) -> StyleBoxFlat:
	return make_panel_box(WOOD_MID, INK, 4, 7, radius, true)

static func make_inset_well(bg: Color = PARCHMENT_DEEP, border: Color = Color("#c7a875"), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 3
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(radius)
	return sb

static func make_celestial_panel(radius: int = 14) -> StyleBoxFlat:
	return make_panel_box(NIGHT_BG, NIGHT_BORDER, 4, 7, radius, true)

static func make_pill(bg: Color, border: Color, radius: int = 14) -> StyleBoxFlat:
	return make_panel_box(bg, border, 2, 4, radius, false)

static func add_corner_rivets(panel: Control, col: Color = GOLD_BRIGHT, inset: float = 7.0, sz: float = 5.0) -> void:
	# Decorative pixel gold corner studs for handcrafted RPG frame feel
	var w := panel.size.x
	var h := panel.size.y
	if w <= 24.0 or h <= 24.0:
		return
	var pts := [
		Vector2(inset, inset),
		Vector2(w - inset - sz, inset),
		Vector2(inset, h - inset - sz - 2.0),
		Vector2(w - inset - sz, h - inset - sz - 2.0),
	]
	for p in pts:
		var r := ColorRect.new()
		r.position = p
		r.size = Vector2(sz, sz)
		r.color = col
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(r)

static func make_label(txt: String, font_size: int, col: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline_size: int = 0, outline_col: Color = INK) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	if outline_size > 0:
		l.add_theme_color_override("font_outline_color", outline_col)
		l.add_theme_constant_override("outline_size", outline_size)
	return l

static func make_button(txt: String, bg: Color, hover_bg: Color, font_size: int = 18, text_col: Color = Color("#fffef8"), outlined: bool = true) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, text_col)
	b.add_theme_color_override("font_disabled_color", Color("#8a7968"))
	if outlined:
		b.add_theme_color_override("font_outline_color", INK)
		b.add_theme_constant_override("outline_size", 3)

	var n := make_panel_box(bg, INK, 3, 6, 11, true)
	n.content_margin_left = 12; n.content_margin_right = 12; n.content_margin_top = 6; n.content_margin_bottom = 8
	var h := make_panel_box(hover_bg, INK, 3, 6, 11, true)
	h.content_margin_left = 12; h.content_margin_right = 12; h.content_margin_top = 6; h.content_margin_bottom = 8
	var p := make_panel_box(bg.darkened(0.08), INK, 3, 3, 11, false)
	p.content_margin_left = 12; p.content_margin_right = 12; p.content_margin_top = 9; p.content_margin_bottom = 5
	var d := make_panel_box(Color("#d8cbb5"), Color("#8a7968"), 3, 4, 11, false)
	d.content_margin_left = 12; d.content_margin_right = 12; d.content_margin_top = 6; d.content_margin_bottom = 8

	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", d)
	return b

static func make_progress_bar(fill_col: Color, bg_col: Color = Color("#e5d5b3")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", make_inset_well(bg_col, Color("#b89c70"), 6))
	var f := StyleBoxFlat.new()
	f.bg_color = fill_col
	f.border_color = fill_col.lightened(0.32)
	f.border_width_top = 2
	f.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", f)
	return bar

static func spawn_pixelfx(parent: Node, effect_id: String, pos: Vector2, scale_fac: float = 2.6, palette_name: String = "", speed: float = 1.0) -> Node2D:
	if parent == null:
		return null
	var fx: Node2D = PixelFx2DScript.new()
	fx.set("effect", effect_id)
	fx.set("mode", 0) # Mode.BAKED
	fx.set("free_when_done", true)
	fx.set("speed_scale", speed)
	if not palette_name.is_empty():
		fx.set("palette_preset", palette_name)
	fx.position = pos
	fx.scale = Vector2(scale_fac, scale_fac)
	parent.add_child(fx)
	return fx
