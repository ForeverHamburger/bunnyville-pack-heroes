class_name PackOpener
extends Control

## Complete HD (540x960) Holo Foil Booster Pack Shop, Swipe-to-Rip, 3-Card Reveal,
## and Giant Close-Up 3D Holographic Card Inspector!

signal modal_active_changed(active: bool)
signal request_battle

enum State { SHOP, TEAR, REVEAL }

const VIEW_W := 540.0
const VIEW_H := 960.0
const PACK_SRC_W := 220.0
const PACK_SRC_H := 336.0
const SEAM_RATIO := 0.16
const HERO_SRC_SIZE := 128.0

var _state: State = State.SHOP
var _selected_pack: int = 0
var _packs_tex: Texture2D
var _heroes_tex: Texture2D
var _foil_shader: Shader
var _holo_shader: Shader

var _pointer_pos: Vector2 = Vector2(270.0, 480.0)
var _tilt: Vector2 = Vector2.ZERO
var _time: float = 0.0

# Tear state
var _tearing: bool = false
var _tear_progress: float = 0.0
var _last_rip_sfx_p: float = 0.0
var _tear_burst: bool = false
var _burst_timer: float = 0.0
var _cap_offset: Vector2 = Vector2.ZERO
var _cap_vel: Vector2 = Vector2.ZERO
var _cap_rot: float = 0.0
var _shake_t: float = 0.0
var _confetti: Array[Dictionary] = []

# Reveal state
var _rolled_cards: Array[Dictionary] = []
var _inspect_idx: int = -1
var _inspect_tilt: Vector2 = Vector2.ZERO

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

var _tear_root: Control
var _tear_title: Label
var _tear_hint: Label
var _tear_pack_holder: Control
var _tear_body_rect: TextureRect
var _tear_cap_rect: TextureRect
var _tear_body_mat: ShaderMaterial
var _tear_cap_mat: ShaderMaterial
var _tear_peek_card: Panel
var _tear_skip_btn: Button
var _tear_back_btn: Button

var _reveal_root: Control
var _reveal_title: Label
var _reveal_sub: Label
var _reveal_cards_layer: Control
var _reveal_card_nodes: Array[Dictionary] = []
var _reveal_flip_all_btn: Button
var _reveal_again_btn: Button
var _reveal_done_btn: Button

var _inspect_backdrop: ColorRect
var _inspect_card: Panel
var _inspect_foil_rect: ColorRect
var _inspect_foil_mat: ShaderMaterial
var _inspect_hero_rect: TextureRect
var _inspect_rarity_lbl: Label
var _inspect_name_lbl: Label
var _inspect_title_lbl: Label
var _inspect_stars_lbl: Label
var _inspect_skill_lbl: Label
var _inspect_desc_lbl: Label
var _inspect_evolve_lbl: Label

var _white_tex: ImageTexture

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_packs_tex = load("res://assets/sprites/packs_atlas.png")
	_heroes_tex = load("res://assets/sprites/heroes_atlas.png")
	_foil_shader = load("res://shaders/foil_pack.gdshader")
	_holo_shader = load("res://shaders/holo_card.gdshader")

	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white_tex = ImageTexture.create_from_image(img)

	_build_shop_ui()
	_build_tear_ui()
	_build_reveal_ui()
	_build_inspect_modal()

	GameState.state_changed.connect(_refresh_shop)
	_set_state(State.SHOP)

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

# ==============================================================================
# BUILD UI: SHOP
# ==============================================================================
func _build_shop_ui() -> void:
	_shop_root = Control.new()
	_shop_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_shop_root)

	# Title header
	var hdr := _make_label("❖ 兔村全息卡包屋 ❖", 26, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	hdr.position = Vector2(20, 100)
	hdr.size = Vector2(500, 34)
	_shop_root.add_child(hdr)

	var sub := _make_label("选好卡包后横划锡箔撕开 · 翻卡支持 3D 彩虹全息鉴赏", 14, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(20, 134)
	sub.size = Vector2(500, 22)
	_shop_root.add_child(sub)

	# 3 Pack Selector Tabs (y: 164..294)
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
		mini.texture = _make_atlas(_packs_tex, Rect2(float(pdef["idx"]) * PACK_SRC_W, 0.0, PACK_SRC_W, PACK_SRC_H))
		mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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

	# Spotlight Card Panel (y: 304..702)
	var spot := Panel.new()
	spot.position = Vector2(18, 304)
	spot.size = Vector2(504, 396)
	spot.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 4, 16, 0, 0))
	_shop_root.add_child(spot)

	# Left showcase area with 3D tilting foil pack
	var stage_bg := Panel.new()
	stage_bg.position = Vector2(14, 14)
	stage_bg.size = Vector2(214, 368)
	stage_bg.add_theme_stylebox_override("panel", _make_style(Color("#f3e6cb"), Color("#c7a87c"), 3, 12, 0, 0))
	spot.add_child(stage_bg)

	_shop_pack_rect = TextureRect.new()
	_shop_pack_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shop_pack_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shop_pack_rect.position = Vector2(16, 26)
	_shop_pack_rect.size = Vector2(182, 278)
	_shop_pack_rect.pivot_offset = Vector2(91, 139)
	_shop_pack_mat = ShaderMaterial.new()
	_shop_pack_mat.shader = _foil_shader
	_shop_pack_mat.set_shader_parameter("tear_progress", 0.0)
	_shop_pack_rect.material = _shop_pack_mat
	stage_bg.add_child(_shop_pack_rect)

	var foil_tag := _make_label("★ 每包含 3 张伙伴卡", 14, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	foil_tag.position = Vector2(8, 326)
	foil_tag.size = Vector2(198, 24)
	stage_bg.add_child(foil_tag)

	# Right details & live rarity odds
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

	_shop_pity_lbl = _make_label("传说保底计数: 0/10", 13, Color("#8a6845"))
	_shop_pity_lbl.position = Vector2(rx, 348)
	_shop_pity_lbl.size = Vector2(248, 24)
	spot.add_child(_shop_pity_lbl)

	# Bottom CTA Buttons (y: 716..856)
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
# BUILD UI: TEAR FOIL PACK
# ==============================================================================
func _build_tear_ui() -> void:
	_tear_root = Control.new()
	_tear_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tear_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_tear_root.visible = false
	add_child(_tear_root)

	_tear_title = _make_label("草地冒险包", 28, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	_tear_title.position = Vector2(20, 114)
	_tear_title.size = Vector2(500, 38)
	_tear_root.add_child(_tear_title)

	_tear_hint = _make_label("按住顶部虚线向右划动，撕开锡箔包装! (0%)", 17, Color("#7a4a1a"), HORIZONTAL_ALIGNMENT_CENTER)
	_tear_hint.position = Vector2(20, 158)
	_tear_hint.size = Vector2(500, 28)
	_tear_root.add_child(_tear_hint)

	# Pack holder centered at (270, 480)
	_tear_pack_holder = Control.new()
	_tear_pack_holder.position = Vector2(138, 266)
	_tear_pack_holder.size = Vector2(264, 404)
	_tear_pack_holder.pivot_offset = Vector2(132, 202)
	_tear_pack_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_root.add_child(_tear_pack_holder)

	# Peeking glowing golden card inside pack
	_tear_peek_card = Panel.new()
	_tear_peek_card.position = Vector2(26, 54)
	_tear_peek_card.size = Vector2(212, 280)
	_tear_peek_card.add_theme_stylebox_override("panel", _make_style(Color("#fff6d4"), Color("#f5b83d"), 4, 12, 0, 0))
	_tear_peek_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_pack_holder.add_child(_tear_peek_card)

	var cap_h := roundf(404.0 * SEAM_RATIO)
	var body_h := 404.0 - cap_h

	_tear_body_rect = TextureRect.new()
	_tear_body_rect.position = Vector2(0, cap_h)
	_tear_body_rect.size = Vector2(264, body_h)
	_tear_body_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tear_body_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_tear_body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_body_mat = ShaderMaterial.new()
	_tear_body_mat.shader = _foil_shader
	_tear_body_mat.set_shader_parameter("seam_y", 0.02)
	_tear_body_rect.material = _tear_body_mat
	_tear_pack_holder.add_child(_tear_body_rect)

	_tear_cap_rect = TextureRect.new()
	_tear_cap_rect.position = Vector2(0, 0)
	_tear_cap_rect.size = Vector2(264, cap_h)
	_tear_cap_rect.pivot_offset = Vector2(132, cap_h * 0.5)
	_tear_cap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tear_cap_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_tear_cap_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_cap_mat = ShaderMaterial.new()
	_tear_cap_mat.shader = _foil_shader
	_tear_cap_mat.set_shader_parameter("seam_y", 0.96)
	_tear_cap_rect.material = _tear_cap_mat
	_tear_pack_holder.add_child(_tear_cap_rect)

	_tear_skip_btn = _make_button("❖ 直接撕开 ❖", Color("#e59d23"), Color("#f2ad35"), 22, Color("#fffef8"))
	_tear_skip_btn.position = Vector2(100, 746)
	_tear_skip_btn.size = Vector2(340, 64)
	_tear_skip_btn.pressed.connect(_trigger_pack_burst)
	_tear_root.add_child(_tear_skip_btn)

	_tear_back_btn = _make_button("暂缓（退还金币）", Color("#b89c78"), Color("#c9ad88"), 16, Color("#3d261c"))
	_tear_back_btn.position = Vector2(165, 826)
	_tear_back_btn.size = Vector2(210, 46)
	_tear_back_btn.pressed.connect(_cancel_tear_refund)
	_tear_root.add_child(_tear_back_btn)

# ==============================================================================
# BUILD UI: 3-CARD HOLO REVEAL
# ==============================================================================
func _build_reveal_ui() -> void:
	_reveal_root = Control.new()
	_reveal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reveal_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_reveal_root.visible = false
	add_child(_reveal_root)

	_reveal_title = _make_label("❖ 点击卡牌翻开伙伴! ❖", 26, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	_reveal_title.position = Vector2(20, 116)
	_reveal_title.size = Vector2(500, 36)
	_reveal_root.add_child(_reveal_title)

	_reveal_sub = _make_label("翻开后再次点击任意卡牌，可放大 3D 彩虹全息鉴赏", 15, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	_reveal_sub.position = Vector2(20, 156)
	_reveal_sub.size = Vector2(500, 24)
	_reveal_root.add_child(_reveal_sub)

	_reveal_cards_layer = Control.new()
	_reveal_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reveal_cards_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_reveal_root.add_child(_reveal_cards_layer)

	_reveal_flip_all_btn = _make_button("❖ 一键全部翻开 ❖", Color("#e59d23"), Color("#f2ad35"), 22, Color("#fffef8"))
	_reveal_flip_all_btn.position = Vector2(90, 748)
	_reveal_flip_all_btn.size = Vector2(360, 64)
	_reveal_flip_all_btn.pressed.connect(_flip_all_cards)
	_reveal_root.add_child(_reveal_flip_all_btn)

	_reveal_again_btn = _make_button("❖ 再抽一包", Color("#59ab46"), Color("#6abf56"), 20, Color("#fffef8"))
	_reveal_again_btn.position = Vector2(26, 748)
	_reveal_again_btn.size = Vector2(246, 64)
	_reveal_again_btn.visible = false
	_reveal_again_btn.pressed.connect(_on_buy_pack)
	_reveal_root.add_child(_reveal_again_btn)

	_reveal_done_btn = _make_button("返回卡包屋", Color("#d9a441"), Color("#e8b654"), 20, Color("#3d261c"))
	_reveal_done_btn.position = Vector2(284, 748)
	_reveal_done_btn.size = Vector2(230, 64)
	_reveal_done_btn.visible = false
	_reveal_done_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_state(State.SHOP)
	)
	_reveal_root.add_child(_reveal_done_btn)

# ==============================================================================
# BUILD UI: CLOSE-UP 3D HOLO INSPECTION MODAL
# ==============================================================================
func _build_inspect_modal() -> void:
	_inspect_backdrop = ColorRect.new()
	_inspect_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_backdrop.color = Color(0.11, 0.08, 0.06, 0.82)
	_inspect_backdrop.visible = false
	_inspect_backdrop.z_index = 40
	_inspect_backdrop.gui_input.connect(_on_inspect_backdrop_input)
	add_child(_inspect_backdrop)

	var top_hint := _make_label("❖ 3D 全息伙伴鉴赏 · 拖动倾斜卡面欣赏折光 ❖", 16, Color("#fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	top_hint.position = Vector2(20, 108)
	top_hint.size = Vector2(500, 26)
	top_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_backdrop.add_child(top_hint)

	_inspect_card = Panel.new()
	_inspect_card.position = Vector2(106, 152)
	_inspect_card.size = Vector2(328, 548)
	_inspect_card.pivot_offset = Vector2(164, 274)
	_inspect_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_backdrop.add_child(_inspect_card)

	# Full-card holo shader layer behind crisp foreground details
	_inspect_foil_rect = ColorRect.new()
	_inspect_foil_rect.position = Vector2(6, 6)
	_inspect_foil_rect.size = Vector2(316, 536)
	_inspect_foil_rect.color = Color("#fff9ea")
	_inspect_foil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_foil_mat = ShaderMaterial.new()
	_inspect_foil_mat.shader = _holo_shader
	_inspect_foil_rect.material = _inspect_foil_mat
	_inspect_card.add_child(_inspect_foil_rect)

	_inspect_rarity_lbl = _make_label("❖ 传说 ❖", 18, Color("#d98b12"), HORIZONTAL_ALIGNMENT_CENTER)
	_inspect_rarity_lbl.position = Vector2(16, 18)
	_inspect_rarity_lbl.size = Vector2(296, 26)
	_inspect_rarity_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(_inspect_rarity_lbl)

	# Hero portrait stage
	var frame := Panel.new()
	frame.position = Vector2(34, 54)
	frame.size = Vector2(260, 234)
	frame.add_theme_stylebox_override("panel", _make_style(Color(1.0, 0.99, 0.95, 0.55), Color("#3d261c"), 3, 14, 0, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(frame)

	_inspect_hero_rect = TextureRect.new()
	_inspect_hero_rect.position = Vector2(68, 72)
	_inspect_hero_rect.size = Vector2(192, 192)
	_inspect_hero_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect_hero_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inspect_hero_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(_inspect_hero_rect)

	_inspect_name_lbl = _make_label("花冠小羊", 28, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	_inspect_name_lbl.position = Vector2(16, 298)
	_inspect_name_lbl.size = Vector2(296, 36)
	_inspect_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(_inspect_name_lbl)

	_inspect_title_lbl = _make_label("晨曦圣女", 15, Color("#7a5c44"), HORIZONTAL_ALIGNMENT_CENTER)
	_inspect_title_lbl.position = Vector2(16, 334)
	_inspect_title_lbl.size = Vector2(296, 22)
	_inspect_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(_inspect_title_lbl)

	_inspect_stars_lbl = _make_label("★☆☆☆☆", 22, Color("#d98b12"), HORIZONTAL_ALIGNMENT_CENTER)
	_inspect_stars_lbl.position = Vector2(16, 358)
	_inspect_stars_lbl.size = Vector2(296, 28)
	_inspect_stars_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(_inspect_stars_lbl)

	var skill_box := Panel.new()
	skill_box.position = Vector2(20, 396)
	skill_box.size = Vector2(288, 132)
	skill_box.add_theme_stylebox_override("panel", _make_style(Color(1.0, 0.98, 0.93, 0.88), Color("#b59872"), 2, 10, 0, 0))
	skill_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_card.add_child(skill_box)

	_inspect_skill_lbl = _make_label("技能: 晨曦星柱", 17, Color("#3d261c"))
	_inspect_skill_lbl.position = Vector2(12, 8)
	_inspect_skill_lbl.size = Vector2(264, 24)
	skill_box.add_child(_inspect_skill_lbl)

	_inspect_desc_lbl = _make_label("", 14, Color("#5c4330"))
	_inspect_desc_lbl.position = Vector2(12, 36)
	_inspect_desc_lbl.size = Vector2(264, 48)
	_inspect_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_box.add_child(_inspect_desc_lbl)

	_inspect_evolve_lbl = _make_label("", 13, Color("#a35f00"))
	_inspect_evolve_lbl.position = Vector2(12, 86)
	_inspect_evolve_lbl.size = Vector2(264, 40)
	_inspect_evolve_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_box.add_child(_inspect_evolve_lbl)

	var close_btn := _make_button("收起 3D 鉴赏", Color("#e59d23"), Color("#f2ad35"), 20, Color("#fffef8"))
	close_btn.position = Vector2(145, 736)
	close_btn.size = Vector2(250, 58)
	close_btn.pressed.connect(_close_inspect)
	_inspect_backdrop.add_child(close_btn)

# ==============================================================================
# STATE & LOGIC
# ==============================================================================
func _set_state(new_state: State) -> void:
	_state = new_state
	_shop_root.visible = (_state == State.SHOP)
	_tear_root.visible = (_state == State.TEAR)
	_reveal_root.visible = (_state == State.REVEAL)
	_close_inspect()
	modal_active_changed.emit(_state != State.SHOP)
	if _state == State.SHOP:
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
	_shop_pack_rect.texture = _make_atlas(_packs_tex, Rect2(float(sel_def["idx"]) * PACK_SRC_W, 0.0, PACK_SRC_W, PACK_SRC_H))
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
	var pdef: Dictionary = GameState.PACK_DEFS[pack_idx]
	var sx := float(pdef["idx"]) * PACK_SRC_W
	var seam_px := roundf(PACK_SRC_H * SEAM_RATIO)
	_tear_cap_rect.texture = _make_atlas(_packs_tex, Rect2(sx, 0.0, PACK_SRC_W, seam_px))
	_tear_body_rect.texture = _make_atlas(_packs_tex, Rect2(sx, seam_px, PACK_SRC_W, PACK_SRC_H - seam_px))
	_tear_title.text = "❖ %s ❖" % String(pdef["name"])
	_tear_hint.text = "按住顶部虚线向右划动，撕开锡箔包装! (0%)"

	_tearing = false
	_tear_progress = 0.0
	_last_rip_sfx_p = 0.0
	_tear_burst = false
	_burst_timer = 0.0
	_cap_offset = Vector2.ZERO
	_cap_vel = Vector2.ZERO
	_cap_rot = 0.0
	_confetti.clear()

	_tear_cap_rect.position = Vector2.ZERO
	_tear_cap_rect.rotation = 0.0
	_tear_cap_rect.modulate = Color.WHITE
	_tear_body_mat.set_shader_parameter("tear_progress", 0.0)
	_tear_cap_mat.set_shader_parameter("tear_progress", 0.0)
	_tear_peek_card.position = Vector2(26, 54)
	_tear_skip_btn.disabled = false
	_tear_back_btn.visible = true

	_set_state(State.TEAR)

func _cancel_tear_refund() -> void:
	if _tear_burst:
		return
	var cost := GameState.get_effective_pack_cost(_selected_pack)
	GameState.save_data["gold"] = int(GameState.save_data["gold"]) + cost
	GameState.save_data["packs_opened"] = maxi(0, int(GameState.save_data.get("packs_opened", 0)) - 1)
	GameState.save_game()
	AudioManager.play_click()
	_set_state(State.SHOP)

func _trigger_pack_burst() -> void:
	if _tear_burst:
		return
	_tear_burst = true
	_tear_progress = 1.0
	_burst_timer = 0.42
	_cap_vel = Vector2(120.0, -520.0)
	_shake_t = 0.28
	_tear_skip_btn.disabled = true
	_tear_back_btn.visible = false
	_tear_hint.text = "❖ 锡箔裂开! 伙伴卡牌飞出! ❖"
	AudioManager.play_pack_burst()

	var cols := [Color("#ffca4b"), Color("#5cc8ff"), Color("#eb7fb0"), Color("#79d46e"), Color("#fff9e3")]
	for i in range(44):
		var ang := randf_range(-PI * 0.92, -PI * 0.08)
		var spd := randf_range(220.0, 560.0)
		_confetti.append({
			"pos": Vector2(270.0 + randf_range(-90.0, 90.0), 330.0),
			"vel": Vector2.from_angle(ang) * spd,
			"col": cols[i % cols.size()],
			"size": randf_range(6.0, 12.0),
			"life": randf_range(0.6, 1.15),
		})

func _enter_reveal() -> void:
	_rolled_cards.clear()
	for child in _reveal_cards_layer.get_children():
		child.queue_free()
	_reveal_card_nodes.clear()

	var pulls := GameState.roll_pack_cards(_selected_pack)
	for i in range(pulls.size()):
		var p: Dictionary = pulls[i]
		p["flipped"] = false
		p["flip_anim"] = 0.0
		p["launch_delay"] = float(i) * 0.11
		p["launch_t"] = 0.0
		p["suspense_t"] = 0.0
		p["suspense_active"] = false
		p["result"] = {}
		_rolled_cards.append(p)
		_spawn_reveal_card_ui(i, p)

	_reveal_title.text = "❖ 点击卡牌翻开伙伴! ❖"
	_reveal_sub.text = "翻开后再次点击卡牌，可放大 3D 彩虹全息鉴赏"
	_reveal_flip_all_btn.visible = true
	_reveal_again_btn.visible = false
	_reveal_done_btn.visible = false
	_set_state(State.REVEAL)

func _spawn_reveal_card_ui(idx: int, pull: Dictionary) -> void:
	var rkey: String = pull["rarity"]
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
	var hdef: Dictionary = GameState.HERO_DEFS[pull["hero_id"]]

	var card_w := 162.0
	var card_h := 292.0
	var cx := 16.0 + idx * 173.0
	var cy := 288.0

	var root := Control.new()
	# Start tucked inside pack mouth for dramatic staggered arc fan-out!
	root.position = Vector2(189.0, 620.0)
	root.size = Vector2(card_w, card_h)
	root.pivot_offset = Vector2(card_w * 0.5, card_h * 0.5)
	root.scale = Vector2(0.35, 0.35)
	_reveal_cards_layer.add_child(root)

	# Back face
	var back := Panel.new()
	back.size = Vector2(card_w, card_h)
	var border_col: Color = rtheme["border"]
	back.add_theme_stylebox_override("panel", _make_style(Color("#f4e3c1"), border_col, 4, 14, 0, 0))
	root.add_child(back)

	var inner_back := Panel.new()
	inner_back.position = Vector2(10, 10)
	inner_back.size = Vector2(card_w - 20, card_h - 20)
	inner_back.add_theme_stylebox_override("panel", _make_style(Color("#e8cf9d"), Color("#b8915a"), 2, 10, 0, 0))
	inner_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(inner_back)

	var crest := _make_label("❖", 44, border_col, HORIZONTAL_ALIGNMENT_CENTER)
	crest.position = Vector2(0, 82)
	crest.size = Vector2(card_w - 20, 56)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_back.add_child(crest)

	var tap_lbl := _make_label("点按翻开", 16, Color("#5c4330"), HORIZONTAL_ALIGNMENT_CENTER)
	tap_lbl.position = Vector2(0, 168)
	tap_lbl.size = Vector2(card_w - 20, 26)
	tap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_back.add_child(tap_lbl)

	var hint_rar := _make_label(String(rtheme["label"]) + "灵光", 13, Color(rtheme["color"]), HORIZONTAL_ALIGNMENT_CENTER)
	hint_rar.position = Vector2(0, 204)
	hint_rar.size = Vector2(card_w - 20, 22)
	hint_rar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_back.add_child(hint_rar)

	# Front face (visible after flip)
	var front := Panel.new()
	front.size = Vector2(card_w, card_h)
	front.visible = false
	front.add_theme_stylebox_override("panel", _make_style(Color(rtheme["bg"]), border_col, 4, 14, 0, 0))
	root.add_child(front)

	var holo_rect := ColorRect.new()
	holo_rect.position = Vector2(4, 4)
	holo_rect.size = Vector2(card_w - 8, card_h - 8)
	holo_rect.color = Color(rtheme["bg"])
	holo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hmat := ShaderMaterial.new()
	hmat.shader = _holo_shader
	hmat.set_shader_parameter("foil_strength", float(rtheme["foil"]))
	hmat.set_shader_parameter("sparkle_strength", 0.35 + float(rtheme["foil"]) * 0.7)
	hmat.set_shader_parameter("rarity_tint", Color(rtheme["border"]))
	hmat.set_shader_parameter("time_offset", float(idx) * 1.3)
	holo_rect.material = hmat
	front.add_child(holo_rect)

	var rar_lbl := _make_label("❖ %s ❖" % String(rtheme["label"]), 14, Color(rtheme["color"]), HORIZONTAL_ALIGNMENT_CENTER)
	rar_lbl.position = Vector2(6, 10)
	rar_lbl.size = Vector2(card_w - 12, 20)
	rar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(rar_lbl)

	var hero_frame := Panel.new()
	hero_frame.position = Vector2(14, 34)
	hero_frame.size = Vector2(card_w - 28, 126)
	hero_frame.add_theme_stylebox_override("panel", _make_style(Color(1.0, 0.99, 0.95, 0.52), Color("#3d261c"), 2, 10, 0, 0))
	hero_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(hero_frame)

	var hero_rect := TextureRect.new()
	hero_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_rect.texture = _make_atlas(_heroes_tex, Rect2(float(hdef["idx"]) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE))
	hero_rect.position = Vector2(23, 41)
	hero_rect.size = Vector2(116, 116)
	hero_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(hero_rect)

	var name_lbl := _make_label(String(hdef["name"]), 17, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	name_lbl.position = Vector2(6, 166)
	name_lbl.size = Vector2(card_w - 12, 24)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(name_lbl)

	var stars_lbl := _make_label("★☆☆☆☆", 15, Color("#d98b12"), HORIZONTAL_ALIGNMENT_CENTER)
	stars_lbl.position = Vector2(6, 192)
	stars_lbl.size = Vector2(card_w - 12, 22)
	stars_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(stars_lbl)

	var badge_lbl := _make_label("", 13, Color("#2f7a38"), HORIZONTAL_ALIGNMENT_CENTER)
	badge_lbl.position = Vector2(6, 218)
	badge_lbl.size = Vector2(card_w - 12, 38)
	badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(badge_lbl)

	var zoom_hint := _make_label("点按 3D 放大", 12, Color("#7a5c44"), HORIZONTAL_ALIGNMENT_CENTER)
	zoom_hint.position = Vector2(6, 262)
	zoom_hint.size = Vector2(card_w - 12, 20)
	zoom_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(zoom_hint)

	# Transparent click catcher
	var click_btn := Button.new()
	click_btn.size = Vector2(card_w, card_h)
	click_btn.flat = true
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus"]:
		click_btn.add_theme_stylebox_override(s, empty)
	click_btn.pressed.connect(func() -> void: _on_card_clicked(idx))
	root.add_child(click_btn)

	_reveal_card_nodes.append({
		"root": root,
		"back": back,
		"front": front,
		"holo_mat": hmat,
		"hero_rect": hero_rect,
		"stars_lbl": stars_lbl,
		"badge_lbl": badge_lbl,
		"base_x": cx,
		"base_y": cy,
	})

func _on_card_clicked(idx: int) -> void:
	if idx < 0 or idx >= _rolled_cards.size():
		return
	var pull: Dictionary = _rolled_cards[idx]
	if bool(pull["suspense_active"]):
		return
	if not bool(pull["flipped"]):
		var rkey: String = pull["rarity"]
		if rkey == "epic" or rkey == "legendary":
			pull["suspense_active"] = true
			pull["suspense_t"] = 0.34 if rkey == "legendary" else 0.24
			AudioManager.play_suspense()
		else:
			_flip_card(idx)
	else:
		_open_inspect(idx)

func _flip_card(idx: int) -> void:
	var pull: Dictionary = _rolled_cards[idx]
	if bool(pull["flipped"]):
		return
	pull["suspense_active"] = false
	pull["flipped"] = true
	pull["flip_anim"] = 0.01
	var res := GameState.apply_card_pull(String(pull["hero_id"]), int(pull["shards"]))
	pull["result"] = res

	var cn: Dictionary = _reveal_card_nodes[idx]
	var stars := int(res["stars"])
	cn["stars_lbl"].text = "★".repeat(stars) + "☆".repeat(maxi(0, GameState.MAX_STARS - stars))
	var badge: Label = cn["badge_lbl"]
	if bool(res["is_new"]):
		badge.text = "❖ NEW 新伙伴!"
		badge.add_theme_color_override("font_color", Color("#c9528b"))
	elif int(res["star_ups"]) > 0:
		badge.text = "★ 升星进化! ★"
		badge.add_theme_color_override("font_color", Color("#c97600"))
		AudioManager.play_star_up()
	else:
		var double_txt := "(双倍!)" if bool(pull["doubled"]) else ""
		if int(res["needed"]) > 0:
			badge.text = "+%d 碎片%s\n(%d/%d)" % [int(pull["shards"]), double_txt, int(res["copies"]), int(res["needed"])]
		else:
			badge.text = "★ 已满星 ★"
		badge.add_theme_color_override("font_color", Color("#3b8a3b"))

	var rkey: String = pull["rarity"]
	AudioManager.play_card_flip(rkey)
	if rkey == "legendary" or rkey == "epic":
		_shake_t = 0.24 if rkey == "legendary" else 0.16
		var cx := float(cn["base_x"]) + 81.0
		var cy := float(cn["base_y"]) + 146.0
		var burst_col := Color("#ffca4b") if rkey == "legendary" else Color("#eb7fb0")
		for _k in range(28 if rkey == "legendary" else 16):
			var a := randf() * TAU
			var spd := randf_range(140.0, 380.0)
			_confetti.append({
				"pos": Vector2(cx, cy),
				"vel": Vector2.from_angle(a) * spd + Vector2(0.0, -90.0),
				"col": burst_col if _k % 2 == 0 else Color("#fff9dc"),
				"size": randf_range(6.0, 11.0),
				"life": randf_range(0.45, 0.85),
			})
	_check_all_flipped()

func _flip_all_cards() -> void:
	for i in range(_rolled_cards.size()):
		if not bool(_rolled_cards[i]["flipped"]):
			_flip_card(i)

func _check_all_flipped() -> void:
	for p in _rolled_cards:
		if not bool(p["flipped"]):
			return
	_reveal_title.text = "❖ 开包完成! 点击卡牌可 3D 鉴赏 ❖"
	_reveal_flip_all_btn.visible = false
	var cost := GameState.get_effective_pack_cost(_selected_pack)
	var gold := int(GameState.save_data.get("gold", 0))
	_reveal_again_btn.visible = true
	_reveal_again_btn.disabled = gold < cost
	_reveal_again_btn.text = "❖ 再抽一包 (%dG)" % cost
	_reveal_done_btn.visible = true

func _open_inspect(idx: int) -> void:
	_inspect_idx = idx
	_inspect_tilt = Vector2(0.18, -0.12)
	var pull: Dictionary = _rolled_cards[idx]
	var rkey: String = pull["rarity"]
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
	var hdef: Dictionary = GameState.HERO_DEFS[pull["hero_id"]]
	var prog: Dictionary = GameState.save_data["heroes"][pull["hero_id"]]
	var stars := maxi(1, int(prog["stars"]))

	_inspect_card.add_theme_stylebox_override("panel", _make_style(Color(rtheme["bg"]), Color(rtheme["border"]), 5, 18, 0, 0))
	_inspect_foil_rect.color = Color(rtheme["bg"])
	_inspect_foil_mat.set_shader_parameter("foil_strength", maxf(0.58, float(rtheme["foil"]) * 1.15))
	_inspect_foil_mat.set_shader_parameter("sparkle_strength", 0.55 + float(rtheme["foil"]) * 0.75)
	_inspect_foil_mat.set_shader_parameter("rarity_tint", Color(rtheme["border"]))

	_inspect_rarity_lbl.text = "❖ %s伙伴 · 3D全息 ❖" % String(rtheme["label"])
	_inspect_rarity_lbl.add_theme_color_override("font_color", Color(rtheme["color"]))
	_inspect_hero_rect.texture = _make_atlas(_heroes_tex, Rect2(float(hdef["idx"]) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE))
	_inspect_name_lbl.text = String(hdef["name"])
	_inspect_title_lbl.text = String(hdef["title"])
	_inspect_stars_lbl.text = "★".repeat(stars) + "☆".repeat(maxi(0, GameState.MAX_STARS - stars))
	_inspect_skill_lbl.text = "招牌技能 · %s" % String(hdef["skill"])
	_inspect_desc_lbl.text = String(hdef["desc"])
	_inspect_evolve_lbl.text = "升星进化: %s" % String(hdef["evolve"])

	_inspect_backdrop.visible = true
	AudioManager.play_click()

func _close_inspect() -> void:
	_inspect_idx = -1
	if _inspect_backdrop != null:
		_inspect_backdrop.visible = false

func _on_inspect_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var p: Vector2 = event.position
		var card_center := _inspect_card.position + _inspect_card.size * 0.5
		_inspect_tilt = Vector2(
			clampf((p.x - card_center.x) / 180.0, -1.0, 1.0),
			clampf((p.y - card_center.y) / 240.0, -1.0, 1.0)
		)
	elif event is InputEventMouseButton and event.pressed:
		var r := Rect2(_inspect_card.position, _inspect_card.size)
		if not r.has_point(event.position):
			_close_inspect()

# ==============================================================================
# INPUT & UPDATE & BACKGROUND DRAWING
# ==============================================================================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer_pos = event.position
	elif event is InputEventScreenDrag:
		_pointer_pos = event.position

	if _state == State.TEAR and not _tear_burst:
		var seam_rect := Rect2(70.0, 220.0, 400.0, 260.0)
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed and seam_rect.has_point(event.position):
					_tearing = true
					_update_tear_from_x(event.position.x)
				elif not event.pressed:
					_tearing = false
		elif event is InputEventScreenTouch:
			if event.pressed and seam_rect.has_point(event.position):
				_tearing = true
				_update_tear_from_x(event.position.x)
			elif not event.pressed:
				_tearing = false
		elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _tearing:
			_update_tear_from_x(event.position.x)

func _update_tear_from_x(x: float) -> void:
	var p := clampf((x - 148.0) / 236.0, 0.0, 1.0)
	if p > _tear_progress:
		_tear_progress = p
		_tear_body_mat.set_shader_parameter("tear_progress", _tear_progress)
		_tear_cap_mat.set_shader_parameter("tear_progress", _tear_progress)
		_tear_hint.text = "继续向右撕开锡箔包装! (%d%%)" % int(_tear_progress * 100.0)
		if _tear_progress - _last_rip_sfx_p >= 0.09:
			_last_rip_sfx_p = _tear_progress
			AudioManager.play_foil_rip(_tear_progress)
			_shake_t = 0.06
			# Foil spark at tear edge
			var tx := 138.0 + _tear_progress * 264.0
			for _k in range(3):
				_confetti.append({
					"pos": Vector2(tx, 330.0),
					"vel": Vector2(randf_range(-90.0, 90.0), randf_range(-190.0, -60.0)),
					"col": Color("#fff2a8"),
					"size": randf_range(4.0, 7.0),
					"life": 0.35,
				})
		if _tear_progress >= 0.88:
			_trigger_pack_burst()

func _process(delta: float) -> void:
	_time += delta
	var target_tilt := Vector2(
		clampf((_pointer_pos.x - VIEW_W * 0.5) / 240.0, -1.0, 1.0),
		clampf((_pointer_pos.y - VIEW_H * 0.5) / 360.0, -1.0, 1.0)
	)
	_tilt = _tilt.lerp(target_tilt, minf(1.0, delta * 9.0))

	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)

	# Update confetti
	for i in range(_confetti.size() - 1, -1, -1):
		var c: Dictionary = _confetti[i]
		c["life"] = float(c["life"]) - delta
		if float(c["life"]) <= 0.0:
			_confetti.remove_at(i)
			continue
		c["vel"] = Vector2(c["vel"]) + Vector2(0.0, 680.0 * delta)
		c["pos"] = Vector2(c["pos"]) + Vector2(c["vel"]) * delta

	if _state == State.SHOP:
		_shop_pack_mat.set_shader_parameter("tilt", _tilt)
		_shop_pack_rect.position.y = 26.0 + sin(_time * 2.4) * 5.0
		_shop_pack_rect.rotation = _tilt.x * 0.055
		_shop_pack_rect.scale = Vector2(1.0 - absf(_tilt.x) * 0.04, 1.0)

	elif _state == State.TEAR:
		var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (_shake_t * 28.0)
		_tear_pack_holder.position = Vector2(138.0, 266.0 + sin(_time * 2.6) * 4.0) + shake
		_tear_pack_holder.rotation = _tilt.x * 0.045
		_tear_body_mat.set_shader_parameter("tilt", _tilt)
		_tear_cap_mat.set_shader_parameter("tilt", _tilt)
		_tear_peek_card.position.y = 54.0 - _tear_progress * 26.0

		if not _tear_burst:
			_tear_cap_rect.position = Vector2(_tear_progress * 10.0, -_tear_progress * 14.0)
			_tear_cap_rect.rotation = -_tear_progress * 0.16
		else:
			_cap_vel.y += 1100.0 * delta
			_cap_offset += _cap_vel * delta
			_cap_rot += delta * 7.5
			_tear_cap_rect.position = _cap_offset
			_tear_cap_rect.rotation = _cap_rot
			_tear_cap_rect.modulate.a = clampf(_burst_timer / 0.42, 0.0, 1.0)
			_burst_timer -= delta
			if _burst_timer <= 0.0:
				_enter_reveal()

	elif _state == State.REVEAL:
		for i in range(_rolled_cards.size()):
			var pull: Dictionary = _rolled_cards[i]
			var cn: Dictionary = _reveal_card_nodes[i]
			var root: Control = cn["root"]
			var target_pos := Vector2(float(cn["base_x"]), float(cn["base_y"]) + sin(_time * 2.2 + float(i) * 1.1) * 4.5)

			# Staggered elastic arc ejection from pack mouth!
			if float(pull["launch_delay"]) > 0.0:
				pull["launch_delay"] = maxf(0.0, float(pull["launch_delay"]) - delta)
				root.position = Vector2(189.0, 620.0)
				root.scale = Vector2(0.35, 0.35)
				continue
			var lt := float(pull["launch_t"])
			if lt < 1.0:
				lt = minf(1.0, lt + delta * 3.1)
				pull["launch_t"] = lt
				var ease_out := 1.0 - pow(1.0 - lt, 3.0)
				var start_p := Vector2(189.0, 600.0)
				var cur_p := start_p.lerp(target_pos, ease_out)
				cur_p.y -= sin(ease_out * PI) * 95.0
				root.position = cur_p
				var sc_e := lerpf(0.38, 1.0, ease_out)
				root.scale = Vector2(sc_e, sc_e)
				root.rotation = lerpf((float(i) - 1.0) * 0.32, _tilt.x * 0.035, ease_out)
				continue

			# Epic / Legendary suspense charge-up rumble!
			if bool(pull["suspense_active"]):
				pull["suspense_t"] = float(pull["suspense_t"]) - delta
				var jib := Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))
				root.position = target_pos + jib
				root.scale = Vector2(1.07, 1.07)
				if float(pull["suspense_t"]) <= 0.0:
					_flip_card(i)
				continue

			var anim := float(pull["flip_anim"])
			if bool(pull["flipped"]) and anim < 1.0:
				anim = minf(1.0, anim + delta * 3.8)
				pull["flip_anim"] = anim
				var sx := absf(cos(anim * PI))
				root.scale = Vector2(maxf(0.04, sx), 1.0 + sin(anim * PI) * 0.08)
				var show_front := anim >= 0.5
				cn["back"].visible = not show_front
				cn["front"].visible = show_front
			else:
				root.scale = Vector2(1.0 - absf(_tilt.x) * 0.03, 1.0)

			root.position = target_pos
			root.rotation = _tilt.x * 0.035
			if bool(pull["flipped"]):
				var hmat: ShaderMaterial = cn["holo_mat"]
				hmat.set_shader_parameter("tilt", _tilt)
				var hrect: TextureRect = cn["hero_rect"]
				hrect.position = Vector2(23.0 - _tilt.x * 6.0, 41.0 - _tilt.y * 5.0)

		if _inspect_idx >= 0 and _inspect_backdrop.visible:
			var auto_wobble := Vector2(sin(_time * 1.4) * 0.15, cos(_time * 1.1) * 0.1)
			var t := _inspect_tilt + auto_wobble * 0.35
			_inspect_foil_mat.set_shader_parameter("tilt", t)
			_inspect_card.rotation = t.x * 0.06
			_inspect_card.scale = Vector2(1.0 - absf(t.x) * 0.045, 1.0 - absf(t.y) * 0.03)
			_inspect_hero_rect.position = Vector2(68.0 - t.x * 12.0, 72.0 - t.y * 10.0)

	queue_redraw()

func _draw() -> void:
	# Warm sunlit cozy parchment backdrop
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f6ebd2"))
	draw_rect(Rect2(0.0, 0.0, VIEW_W, 240.0), Color("#fbf3de"))

	# Subtle sunburst stripes in TEAR / REVEAL
	if _state == State.TEAR or _state == State.REVEAL:
		var center := Vector2(270.0, 450.0)
		for i in range(12):
			var a0 := float(i) * TAU / 12.0 + _time * 0.22
			var a1 := a0 + 0.22
			var pts := PackedVector2Array([
				center,
				center + Vector2.from_angle(a0) * 650.0,
				center + Vector2.from_angle(a1) * 650.0,
			])
			draw_colored_polygon(pts, Color(1.0, 0.96, 0.78, 0.28))

	# Draw tear guide seam line & progress indicator in TEAR state
	if _state == State.TEAR and not _tear_burst:
		var sy := _tear_pack_holder.position.y + roundf(404.0 * SEAM_RATIO)
		var x0 := _tear_pack_holder.position.x + 8.0
		var x1 := _tear_pack_holder.position.x + 256.0
		for seg in range(12):
			var sx0 := lerpf(x0, x1, float(seg) / 12.0)
			var sx1 := lerpf(x0, x1, (float(seg) + 0.55) / 12.0)
			var col := Color("#fff3a8") if (float(seg) / 12.0) > _tear_progress else Color("#ff9f1c")
			draw_line(Vector2(sx0, sy), Vector2(sx1, sy), col, 4.0)
		# Moving rip handle dot
		var hx := lerpf(x0, x1, _tear_progress)
		var pulse := 14.0 + sin(_time * 8.0) * 3.0
		draw_circle(Vector2(hx, sy), pulse, Color(1.0, 0.88, 0.4, 0.45))
		draw_circle(Vector2(hx, sy), 9.0, Color("#fffdf2"))
		draw_arc(Vector2(hx, sy), 9.0, 0.0, TAU, 16, Color("#3d261c"), 3.0)

	# Vertical rarity light pillars & Suspense Charge Rings in REVEAL state
	if _state == State.REVEAL:
		for i in range(_rolled_cards.size()):
			var pull: Dictionary = _rolled_cards[i]
			var rkey: String = pull["rarity"]
			var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
			var cx := 16.0 + i * 173.0 + 81.0
			var col := Color(rtheme["border"])
			var alpha := 0.16 if not bool(pull["flipped"]) else (0.36 if rkey == "legendary" else 0.24)
			if rkey == "epic" or rkey == "legendary" or bool(pull["flipped"]):
				draw_rect(Rect2(cx - 56.0, 180.0, 112.0, 560.0), Color(col.r, col.g, col.b, alpha * 0.55))
				draw_rect(Rect2(cx - 28.0, 180.0, 56.0, 560.0), Color(col.r, col.g, col.b, alpha))
			if bool(pull["suspense_active"]):
				var ring_r := 76.0 + sin(_time * 28.0) * 14.0
				draw_arc(Vector2(cx, 434.0), ring_r, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.88), 6.0)
				draw_arc(Vector2(cx, 434.0), ring_r * 0.72, 0.0, TAU, 24, Color(1.0, 0.98, 0.85, 0.92), 3.0)

	# Draw confetti particles on top
	for c in _confetti:
		var pos: Vector2 = c["pos"]
		var sz: float = c["size"]
		draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), Color(c["col"]))
