class_name PackOpener
extends Control

## Complete holo.yashb.xyz-inspired 3D Foil Booster Pack Ripping,
## Stacked Card-by-Card Swipe Reveal, and Unified SubViewport 3D Holographic Card Viewer!
## ZERO white-block mosaic bugs — entire card (border, portrait, name, stars, skill)
## tilts as one true 3D perspective object with physical specular glare & fine stardust!

signal modal_active_changed(active: bool)
signal request_battle

enum State { SHOP, TEAR, EJECTING, STACK, SUMMARY }

const VIEW_W := 540.0
const VIEW_H := 960.0
const PACK_SRC_W := 220.0
const PACK_SRC_H := 336.0
const SEAM_RATIO := 0.145
const HERO_SRC_SIZE := 128.0

# SubViewport padded canvas (400x560) with card body at (48, 56, 304, 448)
# so dramatic 3D perspective tilts NEVER clip rounded card corners!
const CARD_VP_W := 400
const CARD_VP_H := 560

var _state: State = State.SHOP
var _selected_pack: int = 0
var _packs_tex: Texture2D
var _heroes_tex: Texture2D
var _foil_shader: Shader
var _holo_shader: Shader

var _pointer_pos: Vector2 = Vector2(270.0, 480.0)
var _time: float = 0.0
var _shake_t: float = 0.0
var _confetti: Array[Dictionary] = []

# Shop 3D Pack tilt
var _shop_rot: Vector2 = Vector2.ZERO

# Tear & Eject state
var _tearing: bool = false
var _tear_progress: float = 0.0
var _last_rip_sfx_p: float = 0.0
var _tear_rot: Vector2 = Vector2.ZERO
var _eject_t: float = 0.0
var _cap_fly_pos: Vector2 = Vector2.ZERO
var _cap_fly_vel: Vector2 = Vector2.ZERO
var _cap_fly_rot: float = 0.0
var _best_pack_rarity: String = "common"

# Stacked Cards state (holo.yashb.xyz core interaction!)
var _rolled_cards: Array[Dictionary] = []
var _card_entries: Array[Dictionary] = [] # Holds SubViewport, TextureRect, ShaderMaterial, fly-out physics
var _stack_index: int = 0
var _dragging_card: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_offset: Vector2 = Vector2.ZERO
var _drag_vel: Vector2 = Vector2.ZERO
var _last_drag_pos: Vector2 = Vector2.ZERO
var _top_card_rot: Vector2 = Vector2.ZERO

# Inspect single card from SUMMARY
var _inspect_idx: int = -1
var _inspect_rot: Vector2 = Vector2.ZERO

# UI Containers
var _shop_root: Control
var _shop_tab_btns: Array[Button] = []
var _shop_tab_prices: Array[Label] = []
var _shop_pack_rect: TextureRect
var _shop_pack_mat: ShaderMaterial
var _shop_pack_title: Label
var _shop_pack_sub: Label
var _shop_pack_guarantee: Label
var _shop_pity_lbl: Label
var _shop_odds_bars: Dictionary = {}
var _shop_odds_lbls: Dictionary = {}
var _shop_buy_btn: Button
var _shop_go_battle_btn: Button

var _stage_root: Control
var _stage_title: Label
var _stage_sub: Label
var _stage_badge_pill: Panel
var _stage_badge_lbl: Label

# Tear / Eject Pack Visuals
var _pack_stage: Control
var _peek_stack_back: Panel
var _peek_stack_mid: Panel
var _peek_stack_top: Panel
var _tear_pack_rect: TextureRect
var _tear_pack_mat: ShaderMaterial
var _tear_peel_strip: TextureRect
var _tear_skip_btn: Button
var _tear_back_btn: Button

# Card Stack & Summary Layer
var _cards_layer: Control
var _stack_next_btn: Button
var _summary_again_btn: Button
var _summary_done_btn: Button
var _inspect_backdrop: ColorRect
var _inspect_card_rect: TextureRect
var _inspect_card_mat: ShaderMaterial
var _inspect_close_btn: Button

var _pack_textures: Array[ImageTexture] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_packs_tex = load("res://assets/sprites/packs_atlas.png")
	_heroes_tex = load("res://assets/sprites/heroes_atlas.png")
	_foil_shader = load("res://shaders/foil_pack.gdshader")
	_holo_shader = load("res://shaders/holo_card.gdshader")
	_build_standalone_pack_textures()

	_build_shop_ui()
	_build_stage_ui()
	_build_inspect_overlay()

	GameState.state_changed.connect(_refresh_shop)
	_set_state(State.SHOP)

func _build_standalone_pack_textures() -> void:
	_pack_textures.clear()
	var src_img: Image = _packs_tex.get_image()
	# Pad each 220x336 pack into 282x420 (x=[31..251] => [0.11..0.89], y=[42..378] => [0.10..0.90])
	for i in range(3):
		var padded := Image.create(282, 420, false, Image.FORMAT_RGBA8)
		padded.fill(Color(0, 0, 0, 0))
		padded.blit_rect(src_img, Rect2i(i * 220, 0, 220, 336), Vector2i(31, 42))
		_pack_textures.append(ImageTexture.create_from_image(padded))

func _make_style(bg: Color, border: Color, bw: int = 3, radius: int = 10, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _make_label(txt: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _make_button(txt: String, bg: Color, hover_bg: Color, size: int = 19, col: Color = Color("#fffef8")) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	b.add_theme_color_override("font_disabled_color", Color("#8a7968"))
	var n := _make_style(bg, Color("#3d261c"), 3, 12, 14, 10)
	var h := _make_style(hover_bg, Color("#3d261c"), 3, 12, 14, 10)
	var d := _make_style(Color("#d9ccb8"), Color("#8a7968"), 3, 12, 14, 10)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", d)
	return b

func _make_atlas(tex: Texture2D, region: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = region
	return at

func _rarity_to_tier(rkey: String) -> int:
	match rkey:
		"rare": return 1
		"epic": return 2
		"legendary": return 3
		_: return 0

# ==============================================================================
# BUILD UI: SHOP
# ==============================================================================
func _build_shop_ui() -> void:
	_shop_root = Control.new()
	_shop_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_shop_root)

	var hdr := _make_label("❖ 兔村全息卡包屋 ❖", 26, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	hdr.position = Vector2(20, 100)
	hdr.size = Vector2(500, 34)
	_shop_root.add_child(hdr)

	var sub := _make_label("3D 立体铝箔撕包 · 叠牌逐张滑动全息把玩", 14, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(20, 134)
	sub.size = Vector2(500, 22)
	_shop_root.add_child(sub)

	for i in range(GameState.PACK_DEFS.size()):
		var pdef: Dictionary = GameState.PACK_DEFS[i]
		var btn := Button.new()
		btn.position = Vector2(18 + i * 172, 164)
		btn.size = Vector2(160, 128)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_selected_pack = i
			_refresh_shop()
		)
		_shop_root.add_child(btn)
		_shop_tab_btns.append(btn)

		var mini := TextureRect.new()
		mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mini.texture = _make_atlas(_packs_tex, Rect2(float(pdef["idx"]) * PACK_SRC_W, 0.0, PACK_SRC_W, PACK_SRC_H))
		mini.position = Vector2(46, 8)
		mini.size = Vector2(68, 72)
		mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(mini)

		var nm := _make_label(String(pdef["name"]), 14, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(4, 80)
		nm.size = Vector2(152, 20)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(nm)

		var pr := _make_label("45 金币", 15, Color("#b86b00"), HORIZONTAL_ALIGNMENT_CENTER)
		pr.position = Vector2(4, 101)
		pr.size = Vector2(152, 22)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(pr)
		_shop_tab_prices.append(pr)

	var spot := Panel.new()
	spot.position = Vector2(18, 304)
	spot.size = Vector2(504, 396)
	spot.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 4, 16, 0, 0))
	_shop_root.add_child(spot)

	var stage_bg := Panel.new()
	stage_bg.position = Vector2(14, 14)
	stage_bg.size = Vector2(214, 368)
	stage_bg.add_theme_stylebox_override("panel", _make_style(Color("#f3e6cb"), Color("#c7a87c"), 3, 12, 0, 0))
	spot.add_child(stage_bg)

	_shop_pack_rect = TextureRect.new()
	_shop_pack_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shop_pack_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shop_pack_rect.position = Vector2(4, 10)
	_shop_pack_rect.size = Vector2(206, 314)
	_shop_pack_mat = ShaderMaterial.new()
	_shop_pack_mat.shader = _foil_shader
	_shop_pack_mat.set_shader_parameter("tear_progress", 0.0)
	_shop_pack_mat.set_shader_parameter("pack_scale", 1.0)
	_shop_pack_rect.material = _shop_pack_mat
	stage_bg.add_child(_shop_pack_rect)

	var foil_tag := _make_label("★ 每包含 3 张全息伙伴卡", 13, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	foil_tag.position = Vector2(8, 330)
	foil_tag.size = Vector2(198, 22)
	stage_bg.add_child(foil_tag)

	var rx := 242.0
	_shop_pack_title = _make_label("草地冒险包", 23, Color("#3d261c"))
	_shop_pack_title.position = Vector2(rx, 20)
	_shop_pack_title.size = Vector2(248, 32)
	spot.add_child(_shop_pack_title)

	_shop_pack_sub = _make_label("轻松起步·快速升星", 15, Color("#7a5c44"))
	_shop_pack_sub.position = Vector2(rx, 54)
	_shop_pack_sub.size = Vector2(248, 22)
	spot.add_child(_shop_pack_sub)

	_shop_pack_guarantee = _make_label("❖ 轻松集齐基础伙伴", 14, Color("#2f7a38"))
	_shop_pack_guarantee.position = Vector2(rx, 82)
	_shop_pack_guarantee.size = Vector2(248, 24)
	spot.add_child(_shop_pack_guarantee)

	var odds_hdr := _make_label("实时出货概率 (受星盘加成)", 14, Color("#5c4330"))
	odds_hdr.position = Vector2(rx, 118)
	odds_hdr.size = Vector2(248, 22)
	spot.add_child(odds_hdr)

	var rarities := ["common", "rare", "epic", "legendary"]
	for idx in range(rarities.size()):
		var rkey: String = rarities[idx]
		var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
		var ry := 148.0 + idx * 48.0

		var rname := _make_label(String(rtheme["label"]), 15, Color(rtheme["color"]))
		rname.position = Vector2(rx, ry)
		rname.size = Vector2(80, 22)
		spot.add_child(rname)

		var rpct := _make_label("0.0%", 15, Color("#3d261c"), HORIZONTAL_ALIGNMENT_RIGHT)
		rpct.position = Vector2(rx + 140, ry)
		rpct.size = Vector2(104, 22)
		spot.add_child(rpct)
		_shop_odds_lbls[rkey] = rpct

		var bar := ProgressBar.new()
		bar.position = Vector2(rx, ry + 24)
		bar.size = Vector2(244, 14)
		bar.max_value = 100.0
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", _make_style(Color("#ebe0ca"), Color("#c7b393"), 2, 6, 0, 0))
		bar.add_theme_stylebox_override("fill", _make_style(Color(rtheme["color"]), Color(rtheme["color"]), 0, 5, 0, 0))
		spot.add_child(bar)
		_shop_odds_bars[rkey] = bar

	_shop_pity_lbl = _make_label("传说递增保底: 0/10", 13, Color("#8a6845"))
	_shop_pity_lbl.position = Vector2(rx, 348)
	_shop_pity_lbl.size = Vector2(248, 24)
	spot.add_child(_shop_pity_lbl)

	_shop_buy_btn = _make_button("❖ 购买并撕开卡包 (45 金币)", Color("#e59d23"), Color("#f2ad35"), 22, Color("#fffef8"))
	_shop_buy_btn.position = Vector2(22, 718)
	_shop_buy_btn.size = Vector2(496, 66)
	_shop_buy_btn.pressed.connect(_on_buy_pack)
	_shop_root.add_child(_shop_buy_btn)

	_shop_go_battle_btn = _make_button("▶ 金币不够？去草地 20 秒赚金币!", Color("#59ab46"), Color("#6abf56"), 17, Color("#fffef8"))
	_shop_go_battle_btn.position = Vector2(82, 796)
	_shop_go_battle_btn.size = Vector2(376, 52)
	_shop_go_battle_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_battle.emit()
	)
	_shop_root.add_child(_shop_go_battle_btn)

# ==============================================================================
# BUILD UI: HOLO.YASHB.XYZ TEAR -> EJECT -> CARD STACK -> SUMMARY STAGE
# ==============================================================================
func _build_stage_ui() -> void:
	_stage_root = Control.new()
	_stage_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage_root.visible = false
	add_child(_stage_root)

	_stage_title = _make_label("❖ 晨曦兔冠包 ❖", 26, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	_stage_title.position = Vector2(20, 102)
	_stage_title.size = Vector2(500, 34)
	_stage_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_stage_title)

	_stage_sub = _make_label("沿顶部虚线向右划动撕开铝箔包 · 移动倾斜观赏金属折光", 14, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	_stage_sub.position = Vector2(20, 138)
	_stage_sub.size = Vector2(500, 22)
	_stage_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_stage_sub)

	# Status Badge Pill (shows "NEW 新伙伴!" / "★ 升星进化! ★" / "+1 碎片 (1/2)" during STACK!)
	_stage_badge_pill = Panel.new()
	_stage_badge_pill.position = Vector2(110, 168)
	_stage_badge_pill.size = Vector2(320, 38)
	_stage_badge_pill.visible = false
	_stage_badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_badge_pill.add_theme_stylebox_override("panel", _make_style(Color("#fff9e3"), Color("#e59d23"), 3, 18, 0, 0))
	_stage_root.add_child(_stage_badge_pill)

	_stage_badge_lbl = _make_label("", 16, Color("#b86b00"), HORIZONTAL_ALIGNMENT_CENTER)
	_stage_badge_lbl.position = Vector2(8, 6)
	_stage_badge_lbl.size = Vector2(304, 24)
	_stage_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_badge_pill.add_child(_stage_badge_lbl)

	# Card Stack & Summary Container (behind pack during eject, on top during stack!)
	_cards_layer = Control.new()
	_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage_root.add_child(_cards_layer)

	# 3D Foil Booster Pack Holder (centered at 270, 468)
	_pack_stage = Control.new()
	_pack_stage.position = Vector2(100, 224)
	_pack_stage.size = Vector2(340, 504)
	_pack_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_pack_stage)

	# Stacked card top-edges peeking strictly INSIDE the foil wrapper width as you tear!
	_peek_stack_back = Panel.new()
	_peek_stack_back.position = Vector2(78, 120)
	_peek_stack_back.size = Vector2(184, 240)
	_peek_stack_back.visible = false
	_peek_stack_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek_stack_back.add_theme_stylebox_override("panel", _make_style(Color("#efe2c6"), Color("#c7a675"), 3, 14, 0, 0))
	_pack_stage.add_child(_peek_stack_back)

	_peek_stack_mid = Panel.new()
	_peek_stack_mid.position = Vector2(74, 126)
	_peek_stack_mid.size = Vector2(192, 240)
	_peek_stack_mid.visible = false
	_peek_stack_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek_stack_mid.add_theme_stylebox_override("panel", _make_style(Color("#f7ebd2"), Color("#d4b483"), 3, 14, 0, 0))
	_pack_stage.add_child(_peek_stack_mid)

	_peek_stack_top = Panel.new()
	_peek_stack_top.position = Vector2(70, 132)
	_peek_stack_top.size = Vector2(200, 240)
	_peek_stack_top.visible = false
	_peek_stack_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek_stack_top.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#f0b132"), 4, 14, 0, 0))
	_pack_stage.add_child(_peek_stack_top)

	# True 3D Tilting Foil Pack TextureRect
	_tear_pack_rect = TextureRect.new()
	_tear_pack_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tear_pack_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tear_pack_rect.position = Vector2.ZERO
	_tear_pack_rect.size = Vector2(340, 504)
	_tear_pack_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_pack_mat = ShaderMaterial.new()
	_tear_pack_mat.shader = _foil_shader
	_tear_pack_mat.set_shader_parameter("seam_y", SEAM_RATIO)
	_tear_pack_mat.set_shader_parameter("pack_scale", 1.0)
	_tear_pack_rect.material = _tear_pack_mat
	_pack_stage.add_child(_tear_pack_rect)

	# Peeling foil top-cap strip that curls & flies away on rip!
	_tear_peel_strip = TextureRect.new()
	_tear_peel_strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tear_peel_strip.stretch_mode = TextureRect.STRETCH_SCALE
	_tear_peel_strip.position = Vector2(38, 50)
	_tear_peel_strip.size = Vector2(264, 58)
	_tear_peel_strip.pivot_offset = Vector2(264, 29)
	_tear_peel_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_peel_strip.visible = false
	_pack_stage.add_child(_tear_peel_strip)

	# Bottom action buttons
	_tear_skip_btn = _make_button("❖ 直接撕开铝箔包 ❖", Color("#e59d23"), Color("#f2ad35"), 21, Color("#fffef8"))
	_tear_skip_btn.position = Vector2(96, 766)
	_tear_skip_btn.size = Vector2(348, 62)
	_tear_skip_btn.pressed.connect(_trigger_eject)
	_stage_root.add_child(_tear_skip_btn)

	_tear_back_btn = _make_button("暂缓（退还金币）", Color("#b89c78"), Color("#c9ad88"), 15, Color("#3d261c"))
	_tear_back_btn.position = Vector2(168, 842)
	_tear_back_btn.size = Vector2(204, 44)
	_tear_back_btn.pressed.connect(_cancel_tear_refund)
	_stage_root.add_child(_tear_back_btn)

	_stack_next_btn = _make_button("划走看下一张 →", Color("#e59d23"), Color("#f2ad35"), 21, Color("#fffef8"))
	_stack_next_btn.position = Vector2(106, 788)
	_stack_next_btn.size = Vector2(328, 62)
	_stack_next_btn.visible = false
	_stack_next_btn.pressed.connect(func() -> void: _swipe_top_card(Vector2(1.0, -0.18)))
	_stage_root.add_child(_stack_next_btn)

	_summary_again_btn = _make_button("❖ 再撕一包", Color("#59ab46"), Color("#6abf56"), 20, Color("#fffef8"))
	_summary_again_btn.position = Vector2(24, 786)
	_summary_again_btn.size = Vector2(248, 64)
	_summary_again_btn.visible = false
	_summary_again_btn.pressed.connect(_on_buy_pack)
	_stage_root.add_child(_summary_again_btn)

	_summary_done_btn = _make_button("返回卡包屋", Color("#d9a441"), Color("#e8b654"), 20, Color("#3d261c"))
	_summary_done_btn.position = Vector2(284, 786)
	_summary_done_btn.size = Vector2(232, 64)
	_summary_done_btn.visible = false
	_summary_done_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_state(State.SHOP)
	)
	_stage_root.add_child(_summary_done_btn)

func _build_inspect_overlay() -> void:
	_inspect_backdrop = ColorRect.new()
	_inspect_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_backdrop.color = Color(0.10, 0.08, 0.06, 0.80)
	_inspect_backdrop.visible = false
	_inspect_backdrop.z_index = 40
	_inspect_backdrop.gui_input.connect(_on_inspect_input)
	add_child(_inspect_backdrop)

	var hint := _make_label("❖ 自由拖动 / 倾斜卡面，3D 把玩全息折光 ❖", 16, Color("#fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	hint.position = Vector2(20, 108)
	hint.size = Vector2(500, 26)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_backdrop.add_child(hint)

	_inspect_card_rect = TextureRect.new()
	_inspect_card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect_card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inspect_card_rect.position = Vector2(50, 148)
	_inspect_card_rect.size = Vector2(440, 616)
	_inspect_card_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card_mat = ShaderMaterial.new()
	_inspect_card_mat.shader = _holo_shader
	_inspect_card_rect.material = _inspect_card_mat
	_inspect_backdrop.add_child(_inspect_card_rect)

	_inspect_close_btn = _make_button("收起鉴赏", Color("#e59d23"), Color("#f2ad35"), 20, Color("#fffef8"))
	_inspect_close_btn.position = Vector2(148, 796)
	_inspect_close_btn.size = Vector2(244, 58)
	_inspect_close_btn.pressed.connect(_close_inspect)
	_inspect_backdrop.add_child(_inspect_close_btn)

# ==============================================================================
# BUILD ONE UNIFIED HIGH-RES COLLECTOR CARD SUBVIEWPORT (400x560)
# ==============================================================================
func _create_collector_card_entry(idx: int, pull: Dictionary, pull_res: Dictionary) -> Dictionary:
	var rkey: String = pull["rarity"]
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
	var hdef: Dictionary = GameState.HERO_DEFS[pull["hero_id"]]
	var stars := maxi(1, int(pull_res["stars"]))
	var card_num := GameState.HERO_ORDER.find(String(pull["hero_id"])) + 1

	var vp := SubViewport.new()
	vp.size = Vector2i(CARD_VP_W, CARD_VP_H)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	# Card body sits cleanly inside [48..352] x [56..504] (304 x 448) for zero clipping on 3D tilt!
	var card := Panel.new()
	card.position = Vector2(48, 56)
	card.size = Vector2(304, 448)
	var border_col := Color(rtheme["border"])
	var bg_col := Color(rtheme["bg"])
	card.add_theme_stylebox_override("panel", _make_style(bg_col, border_col, 7, 20, 0, 0))
	vp.add_child(card)

	# Inner decorative filigree double border
	var inner := Panel.new()
	inner.position = Vector2(11, 11)
	inner.size = Vector2(282, 426)
	inner.add_theme_stylebox_override("panel", _make_style(bg_col.lightened(0.03), border_col.darkened(0.15), 2, 14, 0, 0))
	card.add_child(inner)

	# Top rarity banner + collector number
	var rlbl := _make_label("❖ %s ❖" % String(rtheme["label"]), 16, Color(rtheme["color"]))
	rlbl.position = Vector2(14, 10)
	rlbl.size = Vector2(140, 24)
	inner.add_child(rlbl)

	var num_lbl := _make_label("#00%d / 006" % card_num, 13, Color("#7a5c44"), HORIZONTAL_ALIGNMENT_RIGHT)
	num_lbl.position = Vector2(150, 12)
	num_lbl.size = Vector2(118, 22)
	inner.add_child(num_lbl)

	# Sunlit Woodland Portrait Window
	var pframe := Panel.new()
	pframe.position = Vector2(16, 40)
	pframe.size = Vector2(250, 188)
	var stage_tint := bg_col.darkened(0.06)
	pframe.add_theme_stylebox_override("panel", _make_style(stage_tint, Color("#3d261c"), 3, 14, 0, 0))
	inner.add_child(pframe)

	var hrect := TextureRect.new()
	hrect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hrect.texture = _make_atlas(_heroes_tex, Rect2(float(hdef["idx"]) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE))
	hrect.position = Vector2(43, 14)
	hrect.size = Vector2(164, 164)
	pframe.add_child(hrect)

	# Hero Name, Title, Stars
	var nm := _make_label(String(hdef["name"]), 24, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	nm.position = Vector2(10, 234)
	nm.size = Vector2(262, 32)
	inner.add_child(nm)

	var ttl := _make_label(String(hdef["title"]), 13, Color("#7a5c44"), HORIZONTAL_ALIGNMENT_CENTER)
	ttl.position = Vector2(10, 265)
	ttl.size = Vector2(262, 18)
	inner.add_child(ttl)

	var st_lbl := _make_label("★".repeat(stars) + "☆".repeat(maxi(0, GameState.MAX_STARS - stars)), 19, Color("#d98b12"), HORIZONTAL_ALIGNMENT_CENTER)
	st_lbl.position = Vector2(10, 284)
	st_lbl.size = Vector2(262, 26)
	inner.add_child(st_lbl)

	# Skill Parchment Box
	var sbox := Panel.new()
	sbox.position = Vector2(14, 316)
	sbox.size = Vector2(254, 96)
	sbox.add_theme_stylebox_override("panel", _make_style(Color(1.0, 0.99, 0.94, 0.92), Color("#c4a87d"), 2, 10, 0, 0))
	inner.add_child(sbox)

	var sk_name := _make_label("招牌技 · %s" % String(hdef["skill"]), 15, Color("#3d261c"))
	sk_name.position = Vector2(10, 6)
	sk_name.size = Vector2(234, 22)
	sbox.add_child(sk_name)

	var sk_desc := _make_label(String(hdef["desc"]), 13, Color("#5c4330"))
	sk_desc.position = Vector2(10, 30)
	sk_desc.size = Vector2(234, 38)
	sk_desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sbox.add_child(sk_desc)

	var sk_evo := _make_label(String(hdef["evolve"]), 11, Color("#b06500"))
	sk_evo.position = Vector2(10, 70)
	sk_evo.size = Vector2(234, 22)
	sbox.add_child(sk_evo)

	# Display TextureRect carrying the unified SubViewportTexture + true 3D holo shader!
	var disp := TextureRect.new()
	disp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	disp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	disp.texture = vp.get_texture()
	disp.size = Vector2(400, 560)
	disp.pivot_offset = Vector2(200, 280)
	disp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _holo_shader
	mat.set_shader_parameter("holo_tier", _rarity_to_tier(rkey))
	mat.set_shader_parameter("rarity_tint", border_col)
	mat.set_shader_parameter("time_offset", float(idx) * 1.4)
	mat.set_shader_parameter("rot", Vector2.ZERO)
	mat.set_shader_parameter("card_scale", 1.0)
	disp.material = mat
	_cards_layer.add_child(disp)

	return {
		"vp": vp,
		"disp": disp,
		"mat": mat,
		"pull": pull,
		"res": pull_res,
		"swiped": false,
		"fly_pos": Vector2.ZERO,
		"fly_vel": Vector2.ZERO,
		"fly_rot": 0.0,
		"fly_alpha": 1.0,
		"cur_pos": Vector2(70.0, 200.0),
		"cur_scale": 1.0,
		"cur_rot_z": 0.0,
	}

func _clear_card_entries() -> void:
	for entry in _card_entries:
		if is_instance_valid(entry["disp"]):
			entry["disp"].queue_free()
		if is_instance_valid(entry["vp"]):
			entry["vp"].queue_free()
	_card_entries.clear()

# ==============================================================================
# STATE MACHINE
# ==============================================================================
func _set_state(new_state: State) -> void:
	_state = new_state
	_shop_root.visible = (_state == State.SHOP)
	_stage_root.visible = (_state != State.SHOP)
	_pack_stage.visible = (_state == State.TEAR or _state == State.EJECTING)
	_tear_skip_btn.visible = (_state == State.TEAR)
	_tear_back_btn.visible = (_state == State.TEAR)
	_stack_next_btn.visible = (_state == State.STACK)
	_summary_again_btn.visible = (_state == State.SUMMARY)
	_summary_done_btn.visible = (_state == State.SUMMARY)
	_stage_badge_pill.visible = (_state == State.STACK)
	_close_inspect()
	modal_active_changed.emit(_state != State.SHOP)

	if _state == State.SHOP:
		_clear_card_entries()
		_refresh_shop()
	queue_redraw()

func _refresh_shop() -> void:
	if not is_node_ready():
		return
	var gold := int(GameState.save_data.get("gold", 0))
	for i in range(GameState.PACK_DEFS.size()):
		var cost := GameState.get_effective_pack_cost(i)
		var is_sel := (i == _selected_pack)
		var pdef: Dictionary = GameState.PACK_DEFS[i]
		var accent: Color = pdef["accent"]
		var bg := Color("#fff9e3") if is_sel else Color("#f2e4c8")
		var border := accent if is_sel else Color("#9e8364")
		var bw := 4 if is_sel else 2
		var st := _make_style(bg, border, bw, 12, 0, 0)
		_shop_tab_btns[i].add_theme_stylebox_override("normal", st)
		_shop_tab_btns[i].add_theme_stylebox_override("hover", _make_style(Color("#fffdf2"), border, bw, 12, 0, 0))
		_shop_tab_btns[i].add_theme_stylebox_override("pressed", st)
		_shop_tab_btns[i].add_theme_stylebox_override("focus", st)
		_shop_tab_prices[i].text = "%d 金币" % cost
		_shop_tab_prices[i].add_theme_color_override("font_color", Color("#b86b00") if gold >= cost else Color("#a35b5b"))

	var sel_def: Dictionary = GameState.PACK_DEFS[_selected_pack]
	var sel_cost := GameState.get_effective_pack_cost(_selected_pack)
	_shop_pack_rect.texture = _pack_textures[int(sel_def["idx"])]
	_shop_pack_title.text = String(sel_def["name"])
	_shop_pack_sub.text = String(sel_def["sub"])
	match String(sel_def["id"]):
		"meadow":
			_shop_pack_guarantee.text = "❖ 性价比最高 · 快速升星主力"
			_shop_pack_guarantee.add_theme_color_override("font_color", Color("#3b8a3b"))
		"dewdrop":
			_shop_pack_guarantee.text = "❖ 第 3 张必出【稀有】及以上"
			_shop_pack_guarantee.add_theme_color_override("font_color", Color("#257eb8"))
		_:
			_shop_pack_guarantee.text = "❖ 第 3 张必出【史诗】及以上!"
			_shop_pack_guarantee.add_theme_color_override("font_color", Color("#c97600"))

	var odds := GameState.get_effective_pack_odds(_selected_pack)
	for rkey in ["common", "rare", "epic", "legendary"]:
		var pct := float(odds[rkey])
		_shop_odds_bars[rkey].value = pct
		_shop_odds_lbls[rkey].text = "%.1f%%" % pct

	var pity := int(GameState.save_data.get("pity_legend", 0))
	_shop_pity_lbl.text = "传说递增保底: %d/10 (满10后大幅提升)" % mini(10, pity)

	var can_buy := gold >= sel_cost
	_shop_buy_btn.disabled = not can_buy
	if can_buy:
		_shop_buy_btn.text = "❖ 购买并撕开「%s」(%d 金币)" % [String(sel_def["name"]), sel_cost]
		_shop_go_battle_btn.visible = false
	else:
		_shop_buy_btn.text = "金币不足 (还差 %d 金币)" % [sel_cost - gold]
		_shop_go_battle_btn.visible = true

func _on_buy_pack() -> void:
	var cost := GameState.get_effective_pack_cost(_selected_pack)
	if int(GameState.save_data["gold"]) < cost:
		return
	AudioManager.play_click()
	GameState.save_data["gold"] = int(GameState.save_data["gold"]) - cost
	GameState.save_data["packs_opened"] = int(GameState.save_data.get("packs_opened", 0)) + 1
	GameState.save_game()
	_begin_tear(_selected_pack)

func _begin_tear(pack_idx: int) -> void:
	_clear_card_entries()
	_rolled_cards = GameState.roll_pack_cards(pack_idx)
	# Sort so rarest card sits at the bottom of the stack as the grand finale (like TCG Pocket!)
	var order_val := { "common": 0, "rare": 1, "epic": 2, "legendary": 3 }
	_rolled_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(order_val[String(a["rarity"])]) < int(order_val[String(b["rarity"])])
	)
	_best_pack_rarity = String(_rolled_cards[_rolled_cards.size() - 1]["rarity"])
	var best_col := Color(GameState.RARITY_THEMES[_best_pack_rarity]["border"])

	var pdef: Dictionary = GameState.PACK_DEFS[pack_idx]
	var pidx := int(pdef["idx"])
	var sx := float(pidx) * PACK_SRC_W
	_tear_pack_rect.texture = _pack_textures[pidx]
	_tear_peel_strip.texture = _make_atlas(_packs_tex, Rect2(sx, 0.0, PACK_SRC_W, roundf(PACK_SRC_H * SEAM_RATIO)))
	_tear_pack_mat.set_shader_parameter("tear_progress", 0.0)
	_tear_pack_mat.set_shader_parameter("seam_glow", best_col)
	_tear_pack_mat.set_shader_parameter("rot", Vector2.ZERO)

	_peek_stack_top.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), best_col, 4, 14, 0, 0))
	_peek_stack_back.position = Vector2(78, 120)
	_peek_stack_mid.position = Vector2(74, 126)
	_peek_stack_top.position = Vector2(70, 132)
	_peek_stack_back.visible = false
	_peek_stack_mid.visible = false
	_peek_stack_top.visible = false

	_stage_title.text = "❖ %s ❖" % String(pdef["name"])
	_stage_sub.text = "按住顶部虚线向右划开铝箔包 · 移动可 3D 观赏折光 (0%)"

	_tearing = false
	_tear_progress = 0.0
	_last_rip_sfx_p = 0.0
	_eject_t = 0.0
	_tear_peel_strip.visible = false
	_tear_peel_strip.position = Vector2(34, 48)
	_tear_peel_strip.rotation = 0.0
	_tear_peel_strip.modulate = Color.WHITE
	_pack_stage.position = Vector2(100, 224)
	_pack_stage.modulate = Color.WHITE
	_confetti.clear()

	_set_state(State.TEAR)

func _cancel_tear_refund() -> void:
	if _state != State.TEAR:
		return
	var cost := GameState.get_effective_pack_cost(_selected_pack)
	GameState.save_data["gold"] = int(GameState.save_data["gold"]) + cost
	GameState.save_data["packs_opened"] = maxi(0, int(GameState.save_data.get("packs_opened", 0)) - 1)
	GameState.save_game()
	AudioManager.play_click()
	_set_state(State.SHOP)

func _trigger_eject() -> void:
	if _state != State.TEAR:
		return
	_tear_progress = 1.0
	_tear_pack_mat.set_shader_parameter("tear_progress", 1.0)
	_eject_t = 0.0
	_cap_fly_pos = Vector2(34.0, 48.0)
	_cap_fly_vel = Vector2(180.0, -480.0)
	_cap_fly_rot = -0.25
	_tear_peel_strip.visible = true
	_shake_t = 0.24
	AudioManager.play_pack_burst()

	# Pre-build the 3 unified SubViewport 3D Holographic Collector Cards right now!
	_clear_card_entries()
	for i in range(_rolled_cards.size()):
		var pull: Dictionary = _rolled_cards[i]
		var res := GameState.apply_card_pull(String(pull["hero_id"]), int(pull["shards"]))
		var entry := _create_collector_card_entry(i, pull, res)
		# Put top card on top of Z-order (index 0 is front-most in stack!)
		entry["disp"].z_index = 20 - i
		entry["disp"].position = Vector2(70.0, 320.0 + float(i) * 10.0)
		entry["disp"].scale = Vector2(0.72, 0.72)
		entry["disp"].modulate = Color(1, 1, 1, 0.0)
		_card_entries.append(entry)

	# Burst celebratory foil confetti
	var cols := [Color("#ffca4b"), Color("#5cc8ff"), Color("#eb7fb0"), Color("#79d46e"), Color("#fff9e3")]
	for i in range(40):
		var ang := randf_range(-PI * 0.92, -PI * 0.08)
		var spd := randf_range(220.0, 540.0)
		_confetti.append({
			"pos": Vector2(270.0 + randf_range(-95.0, 95.0), 300.0),
			"vel": Vector2.from_angle(ang) * spd,
			"col": cols[i % cols.size()],
			"size": randf_range(5.0, 10.0),
			"life": randf_range(0.55, 1.05),
		})

	_stage_sub.text = "❖ 铝箔裂开! 全息卡堆弹出! ❖"
	_set_state(State.EJECTING)

func _enter_stack_mode() -> void:
	_stack_index = 0
	_dragging_card = false
	_drag_offset = Vector2.ZERO
	_top_card_rot = Vector2(-0.08, 0.14)
	_set_state(State.STACK)
	_announce_current_stack_card()

func _announce_current_stack_card() -> void:
	if _stack_index >= _card_entries.size():
		_enter_summary_mode()
		return
	var entry: Dictionary = _card_entries[_stack_index]
	var pull: Dictionary = entry["pull"]
	var res: Dictionary = entry["res"]
	var rkey: String = pull["rarity"]
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]

	_stage_title.text = "❖ 第 %d / %d 张 · %s ❖" % [_stack_index + 1, _card_entries.size(), String(rtheme["label"])]
	_stage_sub.text = "倾斜卡面欣赏 3D 全息折光 · 左右划走或点击切下一张"
	_stack_next_btn.text = ("划走看下一张 (%d/%d) →" % [_stack_index + 1, _card_entries.size()]) if _stack_index < _card_entries.size() - 1 else "收起并查看本包总览 →"

	if bool(res["is_new"]):
		_stage_badge_lbl.text = "❖ NEW 解锁新伙伴! ❖"
		_stage_badge_lbl.add_theme_color_override("font_color", Color("#c9528b"))
		_stage_badge_pill.add_theme_stylebox_override("panel", _make_style(Color("#ffeef5"), Color("#eb7fb0"), 3, 18, 0, 0))
	elif int(res["star_ups"]) > 0:
		_stage_badge_lbl.text = "★ 伙伴升星进化! (%d★) ★" % int(res["stars"])
		_stage_badge_lbl.add_theme_color_override("font_color", Color("#c97600"))
		_stage_badge_pill.add_theme_stylebox_override("panel", _make_style(Color("#fff7de"), Color("#f0b132"), 3, 18, 0, 0))
		AudioManager.play_star_up()
	else:
		var dbl := " (双倍!)" if bool(pull["doubled"]) else ""
		if int(res["needed"]) > 0:
			_stage_badge_lbl.text = "+%d 碎片%s · 升星进度 (%d/%d)" % [int(pull["shards"]), dbl, int(res["copies"]), int(res["needed"])]
		else:
			_stage_badge_lbl.text = "★ 该伙伴已达满星 ★"
		_stage_badge_lbl.add_theme_color_override("font_color", Color("#2f7a38"))
		_stage_badge_pill.add_theme_stylebox_override("panel", _make_style(Color("#f2faee"), Color("#79b86c"), 3, 18, 0, 0))

	AudioManager.play_card_flip(rkey)
	if rkey == "epic" or rkey == "legendary":
		_shake_t = 0.24 if rkey == "legendary" else 0.15
		var bcol := Color(rtheme["border"])
		for _k in range(32 if rkey == "legendary" else 18):
			var a := randf() * TAU
			var spd := randf_range(160.0, 420.0)
			_confetti.append({
				"pos": Vector2(270.0, 460.0),
				"vel": Vector2.from_angle(a) * spd + Vector2(0.0, -80.0),
				"col": bcol if _k % 2 == 0 else Color("#fff9dc"),
				"size": randf_range(6.0, 11.0),
				"life": randf_range(0.5, 0.9),
			})

func _swipe_top_card(dir: Vector2) -> void:
	if _state != State.STACK or _stack_index >= _card_entries.size():
		return
	var entry: Dictionary = _card_entries[_stack_index]
	entry["swiped"] = true
	var d := dir.normalized() if dir.length() > 0.05 else Vector2(1.0, -0.15)
	entry["fly_pos"] = entry["disp"].position
	entry["fly_vel"] = d * 1450.0 + Vector2(0.0, -140.0)
	entry["fly_rot"] = d.x * 5.2
	entry["fly_alpha"] = 1.0
	_dragging_card = false
	_drag_offset = Vector2.ZERO
	_stack_index += 1
	if _stack_index < _card_entries.size():
		_announce_current_stack_card()
	else:
		# Brief beat for last card to fly out, then reveal clean 3-card holo summary!
		_enter_summary_mode()

func _enter_summary_mode() -> void:
	_set_state(State.SUMMARY)
	_stage_title.text = "❖ 本包 3 张全息伙伴总览 ❖"
	_stage_sub.text = "点击任意一张卡可重新拿起 3D 全息把玩"

	var cost := GameState.get_effective_pack_cost(_selected_pack)
	var gold := int(GameState.save_data.get("gold", 0))
	_summary_again_btn.disabled = gold < cost
	_summary_again_btn.text = "❖ 再撕一包 (%dG)" % cost

	# Reset all 3 unified SubViewport cards into a clean 3-across showcase row!
	for i in range(_card_entries.size()):
		var e: Dictionary = _card_entries[i]
		e["swiped"] = false
		e["fly_alpha"] = 1.0
		var disp: TextureRect = e["disp"]
		disp.visible = true
		disp.z_index = 10 + i
		disp.modulate = Color.WHITE
		disp.rotation = 0.0
		# Centered at x = 96, 270, 444 with clean scale 0.54 (card body 164x242, crisp & readable!)
		e["sum_pos"] = Vector2(96.0 + float(i) * 174.0 - 200.0, 452.0 - 280.0)
		disp.position = Vector2(96.0 + float(i) * 174.0 - 200.0, 620.0 - 280.0)
		disp.scale = Vector2(0.42, 0.42)

func _open_inspect(idx: int) -> void:
	if idx < 0 or idx >= _card_entries.size():
		return
	_inspect_idx = idx
	_inspect_rot = Vector2(-0.08, 0.14)
	var e: Dictionary = _card_entries[idx]
	var pull: Dictionary = e["pull"]
	var rkey: String = pull["rarity"]
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
	_inspect_card_rect.texture = e["vp"].get_texture()
	_inspect_card_mat.set_shader_parameter("holo_tier", _rarity_to_tier(rkey))
	_inspect_card_mat.set_shader_parameter("rarity_tint", Color(rtheme["border"]))
	_inspect_card_mat.set_shader_parameter("time_offset", float(idx) * 1.4)
	_inspect_backdrop.visible = true
	AudioManager.play_click()

func _close_inspect() -> void:
	_inspect_idx = -1
	if _inspect_backdrop != null:
		_inspect_backdrop.visible = false

func _on_inspect_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var p: Vector2 = event.position
		var center := Vector2(270.0, 456.0)
		_inspect_rot = Vector2(
			clampf(-(p.y - center.y) / 240.0 * 0.44, -0.44, 0.44),
			clampf((p.x - center.x) / 180.0 * 0.50, -0.50, 0.50)
		)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var card_hit := Rect2(105.0, 195.0, 330.0, 510.0)
		if not card_hit.has_point(event.position):
			_close_inspect()

# ==============================================================================
# INPUT HANDLING (TEAR SWIPE + STACK 3D TILT & SWIPE + SUMMARY TAP)
# ==============================================================================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_pointer_pos = event.position

	if _state == State.TEAR:
		var seam_zone := Rect2(56.0, 210.0, 428.0, 230.0)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and seam_zone.has_point(event.position):
				_tearing = true
				_update_tear_from_x(event.position.x)
			elif not event.pressed:
				_tearing = false
		elif event is InputEventScreenTouch:
			if event.pressed and seam_zone.has_point(event.position):
				_tearing = true
				_update_tear_from_x(event.position.x)
			elif not event.pressed:
				_tearing = false
		elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _tearing:
			_update_tear_from_x(event.position.x)

	elif _state == State.STACK and _stack_index < _card_entries.size():
		var card_zone := Rect2(60.0, 190.0, 420.0, 565.0)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and card_zone.has_point(event.position):
				_dragging_card = true
				_drag_start_pos = event.position
				_last_drag_pos = event.position
				_drag_offset = Vector2.ZERO
				_drag_vel = Vector2.ZERO
			elif not event.pressed and _dragging_card:
				_finish_stack_drag(event.position)
		elif event is InputEventScreenTouch:
			if event.pressed and card_zone.has_point(event.position):
				_dragging_card = true
				_drag_start_pos = event.position
				_last_drag_pos = event.position
				_drag_offset = Vector2.ZERO
				_drag_vel = Vector2.ZERO
			elif not event.pressed and _dragging_card:
				_finish_stack_drag(event.position)
		elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _dragging_card:
			var delta_m: Vector2 = event.position - _last_drag_pos
			_drag_vel = _drag_vel.lerp(delta_m * 60.0, 0.5)
			_last_drag_pos = event.position
			_drag_offset = event.position - _drag_start_pos

	elif _state == State.SUMMARY and _inspect_idx < 0:
		var clicked := false
		var cpos := Vector2.ZERO
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			clicked = true
			cpos = event.position
		elif event is InputEventScreenTouch and event.pressed:
			clicked = true
			cpos = event.position
		if clicked and cpos.y >= 290.0 and cpos.y <= 640.0:
			for i in range(_card_entries.size()):
				var cx := 96.0 + float(i) * 174.0
				if absf(cpos.x - cx) <= 84.0:
					_open_inspect(i)
					return

func _finish_stack_drag(end_pos: Vector2) -> void:
	var total := end_pos - _drag_start_pos
	_dragging_card = false
	if total.length() >= 68.0 or _drag_vel.length() >= 480.0:
		_swipe_top_card(total if total.length() > 16.0 else _drag_vel)
	elif total.length() <= 14.0:
		# Crisp tap also advances smoothly to next card!
		_swipe_top_card(Vector2(1.0, -0.18))
	else:
		_drag_offset = Vector2.ZERO

func _update_tear_from_x(x: float) -> void:
	var p := clampf((x - 142.0) / 256.0, 0.0, 1.0)
	if p > _tear_progress:
		_tear_progress = p
		_tear_pack_mat.set_shader_parameter("tear_progress", _tear_progress)
		_stage_sub.text = "继续向右撕开铝箔顶封! (%d%%)" % int(_tear_progress * 100.0)

		# Peeling strip curls up and right with finger!
		_tear_peel_strip.visible = _tear_progress > 0.04
		_tear_peel_strip.position = Vector2(34.0 + _tear_progress * 42.0, 48.0 - _tear_progress * 38.0)
		_tear_peel_strip.rotation = -_tear_progress * 0.42
		_tear_peel_strip.scale = Vector2(maxf(0.2, 1.0 - _tear_progress * 0.55), 1.0)

		# Inner stacked cards peek cleanly out of the torn top edge!
		var show_peek := _tear_progress > 0.08
		_peek_stack_back.visible = show_peek
		_peek_stack_mid.visible = show_peek
		_peek_stack_top.visible = show_peek
		_peek_stack_top.position.y = 128.0 - _tear_progress * 34.0
		_peek_stack_mid.position.y = 122.0 - _tear_progress * 26.0
		_peek_stack_back.position.y = 116.0 - _tear_progress * 18.0

		if _tear_progress - _last_rip_sfx_p >= 0.08:
			_last_rip_sfx_p = _tear_progress
			AudioManager.play_foil_rip(_tear_progress)
			_shake_t = 0.06
			var tx := 140.0 + _tear_progress * 260.0
			for _k in range(4):
				_confetti.append({
					"pos": Vector2(tx, 316.0),
					"vel": Vector2(randf_range(-100.0, 100.0), randf_range(-210.0, -60.0)),
					"col": Color("#fff8d6") if _k % 2 == 0 else Color("#e6edf5"),
					"size": randf_range(3.5, 6.5),
					"life": 0.36,
				})
		if _tear_progress >= 0.86:
			_trigger_eject()

# ==============================================================================
# 60FPS PHYSICS, 3D PERSPECTIVE TILT & RENDERING
# ==============================================================================
func _process(delta: float) -> void:
	_time += delta
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)

	for i in range(_confetti.size() - 1, -1, -1):
		var c: Dictionary = _confetti[i]
		c["life"] = float(c["life"]) - delta
		if float(c["life"]) <= 0.0:
			_confetti.remove_at(i)
			continue
		c["vel"] = Vector2(c["vel"]) + Vector2(0.0, 680.0 * delta)
		c["pos"] = Vector2(c["pos"]) + Vector2(c["vel"]) * delta

	var ptr_norm := Vector2(
		clampf((_pointer_pos.x - VIEW_W * 0.5) / 220.0, -1.0, 1.0),
		clampf((_pointer_pos.y - VIEW_H * 0.5) / 340.0, -1.0, 1.0)
	)

	if _state == State.SHOP:
		var target_r := Vector2(-ptr_norm.y * 0.30 + sin(_time * 1.4) * 0.05, ptr_norm.x * 0.36 + cos(_time * 1.1) * 0.06)
		_shop_rot = _shop_rot.lerp(target_r, minf(1.0, delta * 9.0))
		_shop_pack_mat.set_shader_parameter("rot", _shop_rot)
		_shop_pack_rect.position.y = 10.0 + sin(_time * 2.2) * 5.0

	elif _state == State.TEAR:
		var target_r := Vector2(-ptr_norm.y * 0.32, ptr_norm.x * 0.38)
		if _tearing:
			target_r = Vector2(-0.10, -0.18 + _tear_progress * 0.36)
		_tear_rot = _tear_rot.lerp(target_r, minf(1.0, delta * 10.0))
		_tear_pack_mat.set_shader_parameter("rot", _tear_rot)
		var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (_shake_t * 24.0)
		_pack_stage.position = Vector2(100.0, 224.0 + sin(_time * 2.3) * 4.0) + shake

	elif _state == State.EJECTING:
		_eject_t = minf(1.0, _eject_t + delta / 0.62)
		var ease_out := 1.0 - pow(1.0 - _eject_t, 3.0)

		# Cap flies up & spins off
		_cap_fly_vel.y += 1200.0 * delta
		_cap_fly_pos += _cap_fly_vel * delta
		_cap_fly_rot += delta * 8.0
		_tear_peel_strip.position = _cap_fly_pos
		_tear_peel_strip.rotation = _cap_fly_rot
		_tear_peel_strip.modulate.a = clampf(1.0 - _eject_t * 1.8, 0.0, 1.0)

		# Empty foil pack slides down & fades out gracefully!
		_pack_stage.position = Vector2(100.0, lerpf(224.0, 760.0, _eject_t * _eject_t))
		_pack_stage.modulate.a = clampf(1.0 - _eject_t * 1.35, 0.0, 1.0)
		_tear_pack_mat.set_shader_parameter("rot", Vector2(0.18 * _eject_t, 0.0))

		# Card stack rises & blooms into center hero showcase!
		for i in range(_card_entries.size()):
			var e: Dictionary = _card_entries[i]
			var disp: TextureRect = e["disp"]
			var depth := float(i)
			var target_p := Vector2(70.0, 208.0 + depth * 16.0)
			var start_p := Vector2(70.0, 360.0 + depth * 8.0)
			disp.position = start_p.lerp(target_p, ease_out)
			var sc := lerpf(0.72, 1.0 - depth * 0.06, ease_out)
			disp.scale = Vector2(sc, sc)
			disp.rotation = lerpf(0.0, (depth * 0.025) * (1.0 if i % 2 == 1 else -1.0), ease_out)
			disp.modulate = Color(1, 1, 1, clampf(_eject_t * 2.2, 0.0, 1.0))

		if _eject_t >= 1.0:
			_enter_stack_mode()

	elif _state == State.STACK:
		var desired_rot := Vector2(-ptr_norm.y * 0.36, ptr_norm.x * 0.42)
		if _dragging_card:
			desired_rot = Vector2(clampf(-_drag_offset.y / 260.0 * 0.38, -0.40, 0.40), clampf(_drag_offset.x / 180.0 * 0.48, -0.48, 0.48))
		_top_card_rot = _top_card_rot.lerp(desired_rot, minf(1.0, delta * 12.0))

		for i in range(_card_entries.size()):
			var e: Dictionary = _card_entries[i]
			var disp: TextureRect = e["disp"]
			var mat: ShaderMaterial = e["mat"]
			if bool(e["swiped"]):
				e["fly_pos"] = Vector2(e["fly_pos"]) + Vector2(e["fly_vel"]) * delta
				e["fly_vel"] = Vector2(e["fly_vel"]) + Vector2(0.0, 920.0 * delta)
				e["fly_alpha"] = maxf(0.0, float(e["fly_alpha"]) - delta * 2.6)
				disp.position = Vector2(e["fly_pos"])
				disp.rotation += float(e["fly_rot"]) * delta
				disp.modulate.a = float(e["fly_alpha"])
				disp.visible = float(e["fly_alpha"]) > 0.02
				continue

			var depth := i - _stack_index
			if depth < 0:
				continue
			var target_sc := maxf(0.84, 1.0 - float(depth) * 0.065)
			var target_pos := Vector2(70.0, 208.0 + float(depth) * 18.0 + sin(_time * 2.1 + float(i)) * 3.5)
			var target_rz := (float(depth) * 0.032) * (1.0 if i % 2 == 1 else -1.0)
			if depth == 0 and _dragging_card:
				target_pos += _drag_offset
				target_rz = clampf(_drag_offset.x * 0.0014, -0.26, 0.26)

			disp.position = disp.position.lerp(target_pos, minf(1.0, delta * (22.0 if (depth == 0 and _dragging_card) else 12.0)))
			var cur_sc := lerpf(disp.scale.x, target_sc, minf(1.0, delta * 12.0))
			disp.scale = Vector2(cur_sc, cur_sc)
			disp.rotation = lerpf(disp.rotation, target_rz, minf(1.0, delta * 14.0))
			disp.modulate = Color.WHITE if depth == 0 else Color(0.95, 0.93, 0.90, 1.0)

			if depth == 0:
				mat.set_shader_parameter("rot", _top_card_rot)
			else:
				mat.set_shader_parameter("rot", Vector2(0.05, sin(_time + float(i)) * 0.06))

	elif _state == State.SUMMARY:
		var sum_rot := Vector2(-ptr_norm.y * 0.28, ptr_norm.x * 0.34)
		for i in range(_card_entries.size()):
			var e: Dictionary = _card_entries[i]
			var disp: TextureRect = e["disp"]
			var mat: ShaderMaterial = e["mat"]
			var tp: Vector2 = e["sum_pos"] + Vector2(0.0, sin(_time * 2.1 + float(i) * 1.1) * 4.0)
			disp.position = disp.position.lerp(tp, minf(1.0, delta * 10.0))
			var sc := lerpf(disp.scale.x, 0.54, minf(1.0, delta * 10.0))
			disp.scale = Vector2(sc, sc)
			mat.set_shader_parameter("rot", sum_rot)

		if _inspect_idx >= 0 and _inspect_backdrop.visible:
			var wobble := Vector2(sin(_time * 1.2) * 0.06, cos(_time * 0.9) * 0.07)
			_inspect_card_mat.set_shader_parameter("rot", _inspect_rot + wobble)

	queue_redraw()

func _draw() -> void:
	# Cozy sunlit parchment studio background
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f6ebd2"))
	draw_rect(Rect2(0.0, 0.0, VIEW_W, 240.0), Color("#fbf3de"))

	if _state != State.SHOP:
		# Soft rotating radial studio sunburst
		var center := Vector2(270.0, 468.0)
		var ray_col := Color(1.0, 0.96, 0.78, 0.32)
		if _state == State.STACK and _stack_index < _card_entries.size():
			var rkey: String = _card_entries[_stack_index]["pull"]["rarity"]
			if rkey == "legendary":
				ray_col = Color(1.0, 0.86, 0.38, 0.36)
			elif rkey == "epic":
				ray_col = Color(0.96, 0.62, 0.78, 0.30)
			elif rkey == "rare":
				ray_col = Color(0.45, 0.82, 0.98, 0.26)
		for i in range(12):
			var a0 := float(i) * TAU / 12.0 + _time * 0.20
			var a1 := a0 + 0.22
			var pts := PackedVector2Array([
				center,
				center + Vector2.from_angle(a0) * 650.0,
				center + Vector2.from_angle(a1) * 650.0,
			])
			draw_colored_polygon(pts, ray_col)

	# Interactive tear seam guide line in TEAR state
	if _state == State.TEAR:
		var sy := _pack_stage.position.y + 104.0
		var x0 := 142.0
		var x1 := 398.0
		for seg in range(12):
			var f0 := float(seg) / 12.0
			var f1 := (float(seg) + 0.56) / 12.0
			var col := Color("#fff6bd") if f0 > _tear_progress else Color("#ff9f1c")
			draw_line(Vector2(lerpf(x0, x1, f0), sy), Vector2(lerpf(x0, x1, f1), sy), col, 4.0)
		var hx := lerpf(x0, x1, _tear_progress)
		var pulse := 15.0 + sin(_time * 8.0) * 3.0
		draw_circle(Vector2(hx, sy), pulse, Color(1.0, 0.88, 0.4, 0.48))
		draw_circle(Vector2(hx, sy), 9.0, Color("#fffdf2"))
		draw_arc(Vector2(hx, sy), 9.0, 0.0, TAU, 16, Color("#3d261c"), 3.0)

	# Soft floor shadow beneath active card stack
	if _state == State.STACK and _stack_index < _card_entries.size():
		draw_set_transform(Vector2(270.0, 742.0), 0.0, Vector2(1.0, 0.20))
		draw_circle(Vector2.ZERO, 136.0, Color(0.28, 0.20, 0.14, 0.22))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Confetti bursts on top
	for c in _confetti:
		var pos: Vector2 = c["pos"]
		var sz: float = c["size"]
		draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), Color(c["col"]))
