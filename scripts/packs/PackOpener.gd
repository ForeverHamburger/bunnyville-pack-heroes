class_name PackOpener
extends Control

## True 3D Inflated Pillow Aluminum Foil Booster Pack + True 5-Layer Parallax 3D Holo Cards
## + Unified BunnyUI Sephiria Cozy Pixel-Fantasy Chrome + pixelfx-godot Dual-Buffer Pixel VFX!

signal modal_active_changed(active: bool)
signal request_battle

enum State { SHOP, TEAR, EJECTING, STACK, SUMMARY }

const BunnyUI := preload("res://scripts/ui/BunnyUI.gd")
const HoloStage3DScript := preload("res://scripts/packs/HoloStage3D.gd")

const VIEW_W := 540.0
const VIEW_H := 960.0
const PACK_SRC_W := 220.0
const PACK_SRC_H := 336.0

# Exact world-to-screen mapping for _main_stage_3d (540x960, fov=34, cam_dist=7.2)
const MAIN_CAM_DIST := 7.2
const WORLD_H := 4.402
const WORLD_W := 2.476
const TEAR_SEAM_Y := 316.0

var _state: State = State.SHOP
var _selected_pack: int = 0
var _packs_tex: Texture2D

var _pointer_pos: Vector2 = Vector2(270.0, 480.0)
var _time: float = 0.0
var _shake_t: float = 0.0
var _confetti: Array[Dictionary] = []

# Shop 3D Pack spotlight
var _shop_stage_3d: HoloStage3DScript
var _shop_booth_fx: Control
var _shop_rot: Vector2 = Vector2(0.08, -0.28)

# Main 3D Stage (Pack + 5-Layer Cards)
var _main_stage_3d: HoloStage3DScript
var _vfx_layer: Node2D
var _fx_overlay: Control

# Tear & 3D Pack Inspect state
var _tearing: bool = false
var _spinning_pack: bool = false
var _pack_spin_last: Vector2 = Vector2.ZERO
var _pack_user_yaw: float = 0.0
var _pack_user_pitch: float = 0.0
var _tear_progress: float = 0.0
var _last_rip_sfx_p: float = 0.0
var _tear_rot: Vector2 = Vector2.ZERO
var _eject_t: float = 0.0
var _cap_vel_3d: Vector3 = Vector3.ZERO
var _cap_spin_3d: Vector3 = Vector3.ZERO
var _best_pack_rarity: String = "common"

# Stacked 3D 5-Layer Cards state
var _rolled_cards: Array[Dictionary] = []
var _stack_index: int = 0
var _dragging_card: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_offset: Vector2 = Vector2.ZERO
var _drag_vel: Vector2 = Vector2.ZERO
var _last_drag_pos: Vector2 = Vector2.ZERO
var _top_card_rot: Vector2 = Vector2.ZERO
var _flip_back_mode: bool = false
var _flip_yaw_cur: float = 0.0

# Inspect single 3D card from SUMMARY
var _inspect_idx: int = -1
var _inspect_rot: Vector2 = Vector2.ZERO
var _inspect_flip_back: bool = false
var _inspect_flip_cur: float = 0.0

# UI Containers (100% BunnyUI)
var _shop_root: Control
var _shop_tab_btns: Array[Button] = []
var _shop_tab_prices: Array[Label] = []
var _shop_tab_price_pills: Array[Panel] = []
var _shop_pack_title: Label
var _shop_pack_sub: Label
var _shop_guarantee_pill: Panel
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
var _layer_tag_pill: Panel
var _layer_tag_lbl: Label
var _tear_spin_hint_pill: Panel

var _tear_skip_btn: Button
var _tear_back_btn: Button
var _stack_flip_btn: Button
var _stack_next_btn: Button
var _summary_again_btn: Button
var _summary_done_btn: Button
var _inspect_flip_btn: Button
var _inspect_close_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_packs_tex = load("res://assets/sprites/packs_atlas.png")

	_build_shop_ui()
	_build_stage_ui()

	GameState.state_changed.connect(_refresh_shop)
	_set_state(State.SHOP)

func _make_atlas(tex: Texture2D, region: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = region
	return at

# ==============================================================================
# BUILD UI: SHOP (UNIFIED BUNNYUI + STARLIGHT VELVET 3D FOIL PACK SHOWCASE!)
# ==============================================================================
func _build_shop_ui() -> void:
	_shop_root = Control.new()
	_shop_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_shop_root)

	# Carved Parchment Header Banner
	var hdr_card := Panel.new()
	hdr_card.position = Vector2(18, 94)
	hdr_card.size = Vector2(504, 58)
	hdr_card.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(12, true))
	_shop_root.add_child(hdr_card)
	BunnyUI.add_corner_rivets(hdr_card, BunnyUI.GOLD_BRIGHT, 6.0, 4.0)

	var hdr := BunnyUI.make_label("❖ 兔村全息卡包屋 ❖", 22, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	hdr.position = Vector2(12, 4)
	hdr.size = Vector2(480, 28)
	hdr_card.add_child(hdr)

	var sub := BunnyUI.make_label("真 3D 鼓包立体铝箔撕包 · 5 层视差全息闪卡", 12, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(12, 33)
	sub.size = Vector2(480, 18)
	hdr_card.add_child(sub)

	# 3 Tactile Pack Selector Cards
	for i in range(GameState.PACK_DEFS.size()):
		var pdef: Dictionary = GameState.PACK_DEFS[i]
		var btn := Button.new()
		btn.position = Vector2(18 + i * 172, 160)
		btn.size = Vector2(160, 134)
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
		mini.position = Vector2(46, 6)
		mini.size = Vector2(68, 72)
		mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(mini)

		var nm := BunnyUI.make_label(String(pdef["name"]), 14, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(4, 78)
		nm.size = Vector2(152, 20)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(nm)

		var pr_pill := Panel.new()
		pr_pill.position = Vector2(28, 100)
		pr_pill.size = Vector2(104, 24)
		pr_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#fff0c2"), Color("#c98a1c"), 8))
		btn.add_child(pr_pill)
		_shop_tab_price_pills.append(pr_pill)

		var pr := BunnyUI.make_label("45 金币", 13, Color("#8a4f00"), HORIZONTAL_ALIGNMENT_CENTER)
		pr.position = Vector2(2, 2)
		pr.size = Vector2(100, 19)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr_pill.add_child(pr)
		_shop_tab_prices.append(pr)

	# Main Parchment + Gold-Rivet Showcase Cabinet
	var spot := Panel.new()
	spot.position = Vector2(18, 304)
	spot.size = Vector2(504, 404)
	spot.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(16, true))
	_shop_root.add_child(spot)
	BunnyUI.add_corner_rivets(spot, BunnyUI.GOLD_BRIGHT, 7.0, 5.0)

	# Left: Deep Celestial Velvet & Gold-Trimmed 3D Booster Pack Showcase Booth!
	var stage_bg := Panel.new()
	stage_bg.position = Vector2(14, 14)
	stage_bg.size = Vector2(214, 372)
	stage_bg.clip_contents = true
	stage_bg.add_theme_stylebox_override("panel", BunnyUI.make_celestial_panel(14))
	spot.add_child(stage_bg)
	BunnyUI.add_corner_rivets(stage_bg, BunnyUI.GOLD_BRIGHT, 6.0, 4.0)

	# Warm starlight glow & velvet pedestal halo drawn behind the 3D pack!
	_shop_booth_fx = Control.new()
	_shop_booth_fx.position = Vector2(4, 4)
	_shop_booth_fx.size = Vector2(206, 364)
	_shop_booth_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_booth_fx.draw.connect(_draw_shop_booth_fx)
	stage_bg.add_child(_shop_booth_fx)

	# True 3D Inflated Pillow Booster Pack inside Shop Spotlight!
	_shop_stage_3d = HoloStage3DScript.new()
	_shop_stage_3d.position = Vector2(0, 6)
	_shop_stage_3d.size = Vector2(214, 326)
	stage_bg.add_child(_shop_stage_3d)
	_shop_stage_3d.setup(Vector2i(268, 408), 5.25)
	_shop_stage_3d.cards_root.visible = false
	_shop_stage_3d.set_pack_tear(0.0)

	var foil_pill := Panel.new()
	foil_pill.position = Vector2(14, 336)
	foil_pill.size = Vector2(186, 26)
	foil_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foil_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#25335c"), BunnyUI.NIGHT_BORDER, 11))
	stage_bg.add_child(foil_pill)

	var foil_tag := BunnyUI.make_label("★ 含 3 张 5 层全息厚卡", 12, Color("#ffe9a6"), HORIZONTAL_ALIGNMENT_CENTER)
	foil_tag.position = Vector2(2, 3)
	foil_tag.size = Vector2(182, 18)
	foil_pill.add_child(foil_tag)

	# Right: Pack Name, Guarantee Pill, Live Odds Progress Bars & Pity Well
	var rx := 240.0
	_shop_pack_title = BunnyUI.make_label("草地冒险包", 22, BunnyUI.INK)
	_shop_pack_title.position = Vector2(rx, 16)
	_shop_pack_title.size = Vector2(250, 30)
	spot.add_child(_shop_pack_title)

	_shop_pack_sub = BunnyUI.make_label("轻松起步·快速升星", 14, BunnyUI.INK_SOFT)
	_shop_pack_sub.position = Vector2(rx, 48)
	_shop_pack_sub.size = Vector2(250, 20)
	spot.add_child(_shop_pack_sub)

	_shop_guarantee_pill = Panel.new()
	_shop_guarantee_pill.position = Vector2(rx, 74)
	_shop_guarantee_pill.size = Vector2(248, 30)
	_shop_guarantee_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#eaf8e6"), BunnyUI.EMERALD, 10))
	spot.add_child(_shop_guarantee_pill)

	_shop_pack_guarantee = BunnyUI.make_label("❖ 轻松集齐基础伙伴", 13, Color("#246b2b"), HORIZONTAL_ALIGNMENT_CENTER)
	_shop_pack_guarantee.position = Vector2(4, 4)
	_shop_pack_guarantee.size = Vector2(240, 20)
	_shop_guarantee_pill.add_child(_shop_pack_guarantee)

	var odds_hdr := BunnyUI.make_label("❖ 实时出货概率 (含星盘幸运加成)", 13, BunnyUI.INK_SOFT)
	odds_hdr.position = Vector2(rx, 114)
	odds_hdr.size = Vector2(248, 20)
	spot.add_child(odds_hdr)

	var rarities: Array[String] = ["common", "rare", "epic", "legendary"]
	for idx in range(rarities.size()):
		var rkey: String = rarities[idx]
		var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
		var rcol: Color = Color(rtheme["color"])
		var ry := 142.0 + float(idx) * 48.0

		var rname := BunnyUI.make_label("● " + String(rtheme["label"]), 14, rcol)
		rname.position = Vector2(rx, ry)
		rname.size = Vector2(90, 20)
		spot.add_child(rname)

		var rpct := BunnyUI.make_label("0.0%", 14, BunnyUI.INK, HORIZONTAL_ALIGNMENT_RIGHT)
		rpct.position = Vector2(rx + 144, ry)
		rpct.size = Vector2(102, 20)
		spot.add_child(rpct)
		_shop_odds_lbls[rkey] = rpct

		var bar := BunnyUI.make_progress_bar(rcol, BunnyUI.PARCHMENT_DEEP)
		bar.position = Vector2(rx, ry + 23)
		bar.size = Vector2(246, 15)
		spot.add_child(bar)
		_shop_odds_bars[rkey] = bar

	var pity_well := Panel.new()
	pity_well.position = Vector2(rx, 344)
	pity_well.size = Vector2(248, 38)
	pity_well.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#f7e7c2"), Color("#c99c58"), 10))
	spot.add_child(pity_well)

	_shop_pity_lbl = BunnyUI.make_label("★ 传说递增保底: 0/10", 12, Color("#7a4a12"), HORIZONTAL_ALIGNMENT_CENTER)
	_shop_pity_lbl.position = Vector2(6, 9)
	_shop_pity_lbl.size = Vector2(236, 20)
	pity_well.add_child(_shop_pity_lbl)

	# Bottom Tactile Action CTAs
	_shop_buy_btn = BunnyUI.make_button("❖ 购买并撕开卡包 (45 金币)", BunnyUI.GOLD, Color("#f7be45"), 21, Color("#fffef8"), true)
	_shop_buy_btn.position = Vector2(20, 720)
	_shop_buy_btn.size = Vector2(500, 68)
	_shop_buy_btn.pressed.connect(_on_buy_pack)
	_shop_root.add_child(_shop_buy_btn)

	_shop_go_battle_btn = BunnyUI.make_button("▶ 金币不够？去草地 20 秒赚金币!", BunnyUI.EMERALD, BunnyUI.EMERALD_HI, 17, Color("#fffef8"), true)
	_shop_go_battle_btn.position = Vector2(72, 798)
	_shop_go_battle_btn.size = Vector2(396, 54)
	_shop_go_battle_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_battle.emit()
	)
	_shop_root.add_child(_shop_go_battle_btn)

func _draw_shop_booth_fx() -> void:
	if _shop_booth_fx == null:
		return
	var sz := _shop_booth_fx.size
	var cx := sz.x * 0.5
	var cy := sz.y * 0.45
	var sel_def: Dictionary = GameState.PACK_DEFS[_selected_pack]
	var accent: Color = sel_def["accent"]

	# Layered soft radial velvet spotlight behind the 3D inflated foil pack
	_shop_booth_fx.draw_circle(Vector2(cx, cy), 118.0, Color(accent.r, accent.g, accent.b, 0.12))
	_shop_booth_fx.draw_circle(Vector2(cx, cy), 84.0, Color(1.0, 0.94, 0.72, 0.14))
	_shop_booth_fx.draw_circle(Vector2(cx, cy), 52.0, Color(1.0, 0.98, 0.88, 0.12))

	# Gentle twinkling Sephiria pixel stars inside the dark celestial showcase
	var star_pts: Array[Vector2] = [
		Vector2(26, 34), Vector2(180, 42), Vector2(32, 146), Vector2(182, 168),
		Vector2(24, 266), Vector2(178, 252), Vector2(104, 24), Vector2(54, 298), Vector2(158, 294),
	]
	for i in range(star_pts.size()):
		var pt: Vector2 = star_pts[i]
		var tw := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(_time * 2.4 + float(i) * 1.7), 2.0)
		var scol := Color(1.0, 0.95, 0.72, tw * 0.85)
		_shop_booth_fx.draw_rect(Rect2(pt.x - 1.5, pt.y - 1.5, 3.0, 3.0), scol)
		if i % 3 == 0:
			_shop_booth_fx.draw_rect(Rect2(pt.x - 4.0, pt.y - 0.5, 8.0, 1.0), Color(1.0, 0.96, 0.78, tw * 0.55))
			_shop_booth_fx.draw_rect(Rect2(pt.x - 0.5, pt.y - 4.0, 1.0, 8.0), Color(1.0, 0.96, 0.78, tw * 0.55))

	# Soft layered velvet shadow under the floating 3D booster pack
	_shop_booth_fx.draw_set_transform(Vector2(cx, sz.y - 44.0), 0.0, Vector2(1.0, 0.22))
	_shop_booth_fx.draw_circle(Vector2.ZERO, 74.0, Color(0.02, 0.04, 0.10, 0.24))
	_shop_booth_fx.draw_circle(Vector2.ZERO, 54.0, Color(0.01, 0.02, 0.08, 0.44))
	_shop_booth_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ==============================================================================
# BUILD UI: TRUE 3D STAGE (TEAR -> EJECT -> 5-LAYER STACK -> SUMMARY + INSPECT)
# ==============================================================================
func _build_stage_ui() -> void:
	_stage_root = Control.new()
	_stage_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage_root.visible = false
	add_child(_stage_root)

	# PixelFX2D burst layer behind / around 3D stage
	_vfx_layer = Node2D.new()
	_vfx_layer.z_index = 2
	_stage_root.add_child(_vfx_layer)

	# Full-screen True 3D SubViewport Stage (Inflated Pillow Pack + 5-Layer Thick Holo Cards!)
	_main_stage_3d = HoloStage3DScript.new()
	_main_stage_3d.position = Vector2.ZERO
	_main_stage_3d.size = Vector2(VIEW_W, VIEW_H)
	_main_stage_3d.z_index = 5
	_stage_root.add_child(_main_stage_3d)
	_main_stage_3d.setup(Vector2i(540, 960), MAIN_CAM_DIST)

	# Foreground UI Labels & Buttons (always crisp on top!)
	var ui_front := Control.new()
	ui_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_front.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_front.z_index = 20
	_stage_root.add_child(ui_front)

	_fx_overlay = Control.new()
	_fx_overlay.name = "FxOverlay"
	_fx_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.draw.connect(_draw_fx_overlay)
	ui_front.add_child(_fx_overlay)

	# Carved Parchment Stage Title Card
	var st_hdr := Panel.new()
	st_hdr.position = Vector2(18, 94)
	st_hdr.size = Vector2(504, 62)
	st_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hdr.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(12, true))
	ui_front.add_child(st_hdr)
	BunnyUI.add_corner_rivets(st_hdr, BunnyUI.GOLD_BRIGHT, 6.0, 4.0)

	_stage_title = BunnyUI.make_label("❖ 晨曦兔冠包 ❖", 22, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_stage_title.position = Vector2(10, 5)
	_stage_title.size = Vector2(484, 28)
	_stage_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hdr.add_child(_stage_title)

	_stage_sub = BunnyUI.make_label("沿顶部虚线向右划撕开 3D 铝箔包 · 拖动卡包下半部可 360° 旋转", 12, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_stage_sub.position = Vector2(10, 35)
	_stage_sub.size = Vector2(484, 18)
	_stage_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hdr.add_child(_stage_sub)

	# Rarity / NEW / Star-Up Announcement Pill
	_stage_badge_pill = Panel.new()
	_stage_badge_pill.position = Vector2(96, 164)
	_stage_badge_pill.size = Vector2(348, 38)
	_stage_badge_pill.visible = false
	_stage_badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_badge_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#fff9e3"), BunnyUI.GOLD, 16))
	ui_front.add_child(_stage_badge_pill)

	_stage_badge_lbl = BunnyUI.make_label("", 15, Color("#b86b00"), HORIZONTAL_ALIGNMENT_CENTER)
	_stage_badge_lbl.position = Vector2(8, 6)
	_stage_badge_lbl.size = Vector2(332, 24)
	_stage_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_badge_pill.add_child(_stage_badge_lbl)

	# Tear 360° Spin Hint Pill (visible in TEAR mode)
	_tear_spin_hint_pill = Panel.new()
	_tear_spin_hint_pill.position = Vector2(128, 722)
	_tear_spin_hint_pill.size = Vector2(284, 28)
	_tear_spin_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_spin_hint_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#f7e9cb"), Color("#c7a875"), 12))
	ui_front.add_child(_tear_spin_hint_pill)

	var spin_lbl := BunnyUI.make_label("⇄ 拖动卡包下半部可 360° 欣赏立折铝箔背鳍", 11, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	spin_lbl.position = Vector2(4, 5)
	spin_lbl.size = Vector2(276, 18)
	spin_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_spin_hint_pill.add_child(spin_lbl)

	# 5-Layer Depth Tag Pill (visible in STACK & INSPECT modes)
	_layer_tag_pill = Panel.new()
	_layer_tag_pill.position = Vector2(22, 722)
	_layer_tag_pill.size = Vector2(496, 26)
	_layer_tag_pill.visible = false
	_layer_tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer_tag_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#f7e9cb"), Color("#c7a875"), 11))
	ui_front.add_child(_layer_tag_pill)

	_layer_tag_lbl = BunnyUI.make_label("5层视差: 深景箱庭 · 彩虹蚀刻箔 · 悬浮立绘 · 浮雕卡框 · 前景星尘", 11, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_layer_tag_lbl.position = Vector2(6, 4)
	_layer_tag_lbl.size = Vector2(484, 18)
	_layer_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer_tag_pill.add_child(_layer_tag_lbl)

	# TEAR buttons
	_tear_skip_btn = BunnyUI.make_button("❖ 直接撕开 3D 铝箔包 ❖", BunnyUI.GOLD, Color("#f7be45"), 20, Color("#fffef8"), true)
	_tear_skip_btn.position = Vector2(76, 762)
	_tear_skip_btn.size = Vector2(388, 64)
	_tear_skip_btn.pressed.connect(_trigger_eject)
	ui_front.add_child(_tear_skip_btn)

	_tear_back_btn = BunnyUI.make_button("暂缓（退还金币）", BunnyUI.WOOD_LIGHT, Color("#bc8757"), 15, Color("#fffef8"), true)
	_tear_back_btn.position = Vector2(166, 838)
	_tear_back_btn.size = Vector2(208, 46)
	_tear_back_btn.pressed.connect(_cancel_tear_refund)
	ui_front.add_child(_tear_back_btn)

	# STACK buttons: Flip 180° to inspect ornate card back + 3D metallic rim, and Next Card!
	_stack_flip_btn = BunnyUI.make_button("⇄ 翻看卡背", BunnyUI.WOOD_MID, BunnyUI.WOOD_LIGHT, 17, Color("#fffef8"), true)
	_stack_flip_btn.position = Vector2(24, 762)
	_stack_flip_btn.size = Vector2(158, 62)
	_stack_flip_btn.visible = false
	_stack_flip_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_flip_back_mode = not _flip_back_mode
		_stack_flip_btn.text = "⇄ 翻回正面" if _flip_back_mode else "⇄ 翻看卡背"
	)
	ui_front.add_child(_stack_flip_btn)

	_stack_next_btn = BunnyUI.make_button("划走看下一张 →", BunnyUI.GOLD, Color("#f7be45"), 20, Color("#fffef8"), true)
	_stack_next_btn.position = Vector2(194, 762)
	_stack_next_btn.size = Vector2(322, 62)
	_stack_next_btn.visible = false
	_stack_next_btn.pressed.connect(func() -> void: _swipe_top_card(Vector2(1.0, -0.18)))
	ui_front.add_child(_stack_next_btn)

	# SUMMARY buttons
	_summary_again_btn = BunnyUI.make_button("❖ 再撕一包", BunnyUI.EMERALD, BunnyUI.EMERALD_HI, 20, Color("#fffef8"), true)
	_summary_again_btn.position = Vector2(24, 782)
	_summary_again_btn.size = Vector2(250, 66)
	_summary_again_btn.visible = false
	_summary_again_btn.pressed.connect(_on_buy_pack)
	ui_front.add_child(_summary_again_btn)

	_summary_done_btn = BunnyUI.make_button("返回卡包屋", BunnyUI.GOLD, Color("#f7be45"), 20, Color("#fffef8"), true)
	_summary_done_btn.position = Vector2(286, 782)
	_summary_done_btn.size = Vector2(230, 66)
	_summary_done_btn.visible = false
	_summary_done_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_state(State.SHOP)
	)
	ui_front.add_child(_summary_done_btn)

	# INSPECT buttons (when zooming a card from SUMMARY!)
	_inspect_flip_btn = BunnyUI.make_button("⇄ 翻看卡背", BunnyUI.WOOD_MID, BunnyUI.WOOD_LIGHT, 17, Color("#fffef8"), true)
	_inspect_flip_btn.position = Vector2(34, 782)
	_inspect_flip_btn.size = Vector2(182, 62)
	_inspect_flip_btn.visible = false
	_inspect_flip_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_inspect_flip_back = not _inspect_flip_back
		_inspect_flip_btn.text = "⇄ 翻回正面" if _inspect_flip_back else "⇄ 翻看卡背"
	)
	ui_front.add_child(_inspect_flip_btn)

	_inspect_close_btn = BunnyUI.make_button("收起鉴赏", BunnyUI.GOLD, Color("#f7be45"), 20, Color("#fffef8"), true)
	_inspect_close_btn.position = Vector2(228, 782)
	_inspect_close_btn.size = Vector2(278, 62)
	_inspect_close_btn.visible = false
	_inspect_close_btn.pressed.connect(_close_inspect)
	ui_front.add_child(_inspect_close_btn)

# ==============================================================================
# STATE MACHINE
# ==============================================================================
func _set_state(new_state: State) -> void:
	_state = new_state
	_shop_root.visible = (_state == State.SHOP)
	_stage_root.visible = (_state != State.SHOP)
	_tear_skip_btn.visible = (_state == State.TEAR)
	_tear_back_btn.visible = (_state == State.TEAR)
	_tear_spin_hint_pill.visible = (_state == State.TEAR)
	_stack_flip_btn.visible = (_state == State.STACK)
	_stack_next_btn.visible = (_state == State.STACK)
	_stage_badge_pill.visible = (_state == State.STACK)
	_layer_tag_pill.visible = (_state == State.STACK or _inspect_idx >= 0)
	_summary_again_btn.visible = (_state == State.SUMMARY and _inspect_idx < 0)
	_summary_done_btn.visible = (_state == State.SUMMARY and _inspect_idx < 0)
	_inspect_flip_btn.visible = (_state == State.SUMMARY and _inspect_idx >= 0)
	_inspect_close_btn.visible = (_state == State.SUMMARY and _inspect_idx >= 0)

	if _shop_stage_3d != null and _shop_stage_3d.viewport != null:
		_shop_stage_3d.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if (_state == State.SHOP) else SubViewport.UPDATE_DISABLED
	if _main_stage_3d != null:
		_main_stage_3d.pack_root.visible = (_state == State.TEAR or _state == State.EJECTING)
		_main_stage_3d.cards_root.visible = (_state != State.SHOP)
		if _main_stage_3d.viewport != null:
			_main_stage_3d.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if (_state == State.SHOP) else SubViewport.UPDATE_ALWAYS

	modal_active_changed.emit(_state != State.SHOP)

	if _state == State.SHOP:
		_inspect_idx = -1
		if _main_stage_3d != null:
			_main_stage_3d.clear_cards()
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
		var bg := Color("#fffaf0") if is_sel else BunnyUI.PARCHMENT_DEEP
		var hbg := Color("#fffef7") if is_sel else Color("#f8ebd0")
		var border := accent if is_sel else Color("#8f6f4c")
		var bw := 4 if is_sel else 2
		var lip := 7 if is_sel else 4
		var st := BunnyUI.make_panel_box(bg, border, bw, lip, 12, is_sel)
		var sth := BunnyUI.make_panel_box(hbg, border, bw, lip, 12, is_sel)
		var stp := BunnyUI.make_panel_box(bg.darkened(0.04), border, bw, 3, 12, false)
		_shop_tab_btns[i].add_theme_stylebox_override("normal", st)
		_shop_tab_btns[i].add_theme_stylebox_override("hover", sth)
		_shop_tab_btns[i].add_theme_stylebox_override("pressed", stp)
		_shop_tab_btns[i].add_theme_stylebox_override("focus", st)

		var afford := gold >= cost
		_shop_tab_prices[i].text = "● %dG" % cost
		_shop_tab_prices[i].add_theme_color_override("font_color", Color("#7a4a00") if afford else Color("#9e3838"))
		_shop_tab_price_pills[i].add_theme_stylebox_override(
			"panel",
			BunnyUI.make_inset_well(Color("#fff0c2") if afford else Color("#f7dfdf"), Color("#c98a1c") if afford else Color("#c97272"), 8)
		)

	var sel_def: Dictionary = GameState.PACK_DEFS[_selected_pack]
	var sel_cost := GameState.get_effective_pack_cost(_selected_pack)
	var accent_col: Color = sel_def["accent"]
	_shop_stage_3d.set_pack_visual(int(sel_def["idx"]), accent_col)
	_shop_pack_title.text = String(sel_def["name"])
	_shop_pack_sub.text = String(sel_def["sub"])
	match String(sel_def["id"]):
		"meadow":
			_shop_pack_guarantee.text = "❖ 性价比最高 · 快速升星主力"
			_shop_pack_guarantee.add_theme_color_override("font_color", Color("#246b2b"))
			_shop_guarantee_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#eaf8e6"), BunnyUI.EMERALD, 10))
		"dewdrop":
			_shop_pack_guarantee.text = "❖ 第 3 张必出【稀有】及以上"
			_shop_pack_guarantee.add_theme_color_override("font_color", Color("#175c8c"))
			_shop_guarantee_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#e2f4ff"), BunnyUI.SKY, 10))
		_:
			_shop_pack_guarantee.text = "❖ 第 3 张必出【史诗】及以上!"
			_shop_pack_guarantee.add_theme_color_override("font_color", Color("#8a4f00"))
			_shop_guarantee_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#fff3c9"), BunnyUI.GOLD, 10))

	var odds: Dictionary = GameState.get_effective_pack_odds(_selected_pack)
	for rkey in ["common", "rare", "epic", "legendary"]:
		var pct := float(odds[rkey])
		var bar: ProgressBar = _shop_odds_bars[rkey]
		var lbl: Label = _shop_odds_lbls[rkey]
		bar.value = pct
		lbl.text = "%.1f%%" % pct

	var pity := int(GameState.save_data.get("pity_legend", 0))
	_shop_pity_lbl.text = "★ 传说递增保底: %d/10 (满10大幅提升)" % mini(10, pity)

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
	_main_stage_3d.clear_cards()
	_rolled_cards = GameState.roll_pack_cards(pack_idx)
	var order_val := { "common": 0, "rare": 1, "epic": 2, "legendary": 3 }
	_rolled_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(order_val[String(a["rarity"])]) < int(order_val[String(b["rarity"])])
	)
	_best_pack_rarity = String(_rolled_cards[_rolled_cards.size() - 1]["rarity"])
	var best_theme: Dictionary = GameState.RARITY_THEMES[_best_pack_rarity]
	var best_col: Color = Color(best_theme["border"])

	var pdef: Dictionary = GameState.PACK_DEFS[pack_idx]
	_main_stage_3d.set_pack_visual(int(pdef["idx"]), best_col)
	_main_stage_3d.set_pack_tear(0.0)
	_main_stage_3d.pack_root.position = Vector3(0.0, -0.10, 0.0)
	_main_stage_3d.pack_root.rotation = Vector3(0.06, -0.24, 0.0)
	_main_stage_3d.pack_body_mesh.position = Vector3.ZERO
	_main_stage_3d.pack_body_mesh.rotation = Vector3.ZERO
	_main_stage_3d.pack_cap_mesh.position = Vector3.ZERO
	_main_stage_3d.pack_cap_mesh.rotation = Vector3.ZERO
	_main_stage_3d.pack_cap_mesh.visible = true

	_stage_title.text = "❖ %s ❖" % String(pdef["name"])
	_stage_sub.text = "沿顶部虚线向右划撕开 3D 铝箔顶封 (0%)"

	_tearing = false
	_spinning_pack = false
	_pack_user_yaw = -0.24
	_pack_user_pitch = 0.06
	_tear_progress = 0.0
	_last_rip_sfx_p = 0.0
	_eject_t = 0.0
	_inspect_idx = -1
	_flip_back_mode = false
	_flip_yaw_cur = 0.0
	_confetti.clear()

	# PRE-BUILD & SHADER-WARM the 3 5-layer cards while the pack is still sealed
	# so the exact tear-open moment (_trigger_eject) has ZERO SubViewport creation or shader compile stutter!
	var preview_results := GameState.preview_pack_pulls(_rolled_cards)
	_main_stage_3d.spawn_5layer_cards(_rolled_cards, preview_results)
	for i in range(_main_stage_3d.card_nodes.size()):
		var cn: Dictionary = _main_stage_3d.card_nodes[i]
		var n: Node3D = cn["node"]
		# Tucked tiny inside the opaque sealed pouch -> WebGL2 compiles shader & draws UPDATE_ONCE frames immediately!
		n.position = Vector3(0.0, -0.18, -0.05)
		n.scale = Vector3(0.01, 0.01, 0.01)
		n.rotation = Vector3.ZERO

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
	_main_stage_3d.set_pack_tear(1.0)
	_eject_t = 0.0
	_cap_vel_3d = Vector3(2.4, 3.8, 1.6)
	_cap_spin_3d = Vector3(-5.2, 4.6, -6.8)
	_shake_t = 0.28
	AudioManager.play_pack_burst()

	# Batched commit (1 save_game instead of 3!) — cards are ALREADY built & shader-warmed!
	var results := GameState.apply_pack_pulls(_rolled_cards)
	for i in range(mini(_main_stage_3d.card_nodes.size(), results.size())):
		var cn: Dictionary = _main_stage_3d.card_nodes[i]
		cn["res"] = results[i]
		var n: Node3D = cn["node"]
		n.position = Vector3(0.0, -0.35 - float(i) * 0.04, -0.10 - float(i) * 0.12)
		n.scale = Vector3(0.76, 0.76, 0.76)
		n.rotation = Vector3.ZERO

	# Authentic pre-baked GPU pixel art bursts (0ms CPU bake, preloaded in RAM!)
	var pal := "gold" if _best_pack_rarity == "legendary" else ("arcane" if _best_pack_rarity == "epic" else "ice")
	BunnyUI.spawn_pixelfx(_vfx_layer, "holy/sunburst", Vector2(270.0, 320.0), 3.6, pal, 1.1)
	BunnyUI.spawn_pixelfx(_vfx_layer, "explosions/firework-burst", Vector2(270.0, 300.0), 3.0, pal, 1.2)
	BunnyUI.spawn_pixelfx(_vfx_layer, "holy/feather-burst", Vector2(270.0, 340.0), 2.8, pal, 1.1)

	# Crisp fine celebratory pixel confetti particles
	var cols: Array[Color] = [Color("#ffca4b"), Color("#5cc8ff"), Color("#eb7fb0"), Color("#79d46e"), Color("#fff9e3")]
	for i in range(36):
		var ang := randf_range(-PI * 0.92, -PI * 0.08)
		var spd := randf_range(220.0, 520.0)
		_confetti.append({
			"pos": Vector2(270.0 + randf_range(-92.0, 92.0), TEAR_SEAM_Y),
			"vel": Vector2.from_angle(ang) * spd,
			"col": cols[i % cols.size()],
			"size": randf_range(4.0, 7.0),
			"life": randf_range(0.55, 1.05),
		})

	_stage_sub.text = "❖ 铝箔裂开! 3 张 5 层全息厚卡弹出! ❖"
	_set_state(State.EJECTING)

func _enter_stack_mode() -> void:
	_stack_index = 0
	_dragging_card = false
	_drag_offset = Vector2.ZERO
	_top_card_rot = Vector2(-0.08, 0.24)
	_flip_back_mode = false
	_flip_yaw_cur = 0.0
	_stack_flip_btn.text = "⇄ 翻看卡背"
	_set_state(State.STACK)
	_announce_current_stack_card()

func _announce_current_stack_card() -> void:
	var cnodes: Array[Dictionary] = _main_stage_3d.card_nodes
	if _stack_index >= cnodes.size():
		_enter_summary_mode()
		return
	var cn: Dictionary = cnodes[_stack_index]
	var pull: Dictionary = cn["pull"]
	var res: Dictionary = cn["res"]
	var rkey: String = String(pull["rarity"])
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]

	_flip_back_mode = false
	_flip_yaw_cur = 0.0
	_stack_flip_btn.text = "⇄ 翻看卡背"

	_stage_title.text = "❖ 第 %d / %d 张 · %s ❖" % [_stack_index + 1, cnodes.size(), String(rtheme["label"])]
	_stage_sub.text = "移动倾斜体验 5 层裸眼 3D 视差 · 划走或点按钮切下一张"
	_stack_next_btn.text = ("划走看下一张 (%d/%d) →" % [_stack_index + 1, cnodes.size()]) if _stack_index < cnodes.size() - 1 else "查看本包 3 张总览 →"

	if bool(res["is_new"]):
		_stage_badge_lbl.text = "❖ NEW 解锁新伙伴! ❖"
		_stage_badge_lbl.add_theme_color_override("font_color", Color("#b83a74"))
		_stage_badge_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#ffeef5"), BunnyUI.BERRY, 16))
		BunnyUI.spawn_pixelfx(_vfx_layer, "holy/feather-burst", Vector2(270.0, 420.0), 2.6, "gold", 1.15, "card_badge_fx")
	elif int(res["star_ups"]) > 0:
		_stage_badge_lbl.text = "★ 伙伴升星进化! (%d★) ★" % int(res["stars"])
		_stage_badge_lbl.add_theme_color_override("font_color", Color("#a66000"))
		_stage_badge_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#fff6d4"), BunnyUI.GOLD, 16))
		AudioManager.play_star_up()
		BunnyUI.spawn_pixelfx(_vfx_layer, "holy/sunburst", Vector2(270.0, 440.0), 3.2, "gold", 1.15, "card_badge_fx")
		BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/power-star", Vector2(270.0, 210.0), 2.3, "gold", 1.2, "card_star_fx")
	else:
		var dbl := " (双倍!)" if bool(pull["doubled"]) else ""
		if int(res["needed"]) > 0:
			_stage_badge_lbl.text = "+%d 碎片%s · 升星进度 (%d/%d)" % [int(pull["shards"]), dbl, int(res["copies"]), int(res["needed"])]
		else:
			_stage_badge_lbl.text = "★ 该伙伴已达满星 ★"
		_stage_badge_lbl.add_theme_color_override("font_color", Color("#246b2b"))
		_stage_badge_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#eefae9"), BunnyUI.EMERALD, 16))

	AudioManager.play_card_flip(rkey)
	if rkey == "legendary":
		_shake_t = 0.26
		BunnyUI.spawn_pixelfx(_vfx_layer, "holy/holy-pillar", Vector2(270.0, 560.0), 3.6, "gold", 1.15, "card_rar_pillar")
		BunnyUI.spawn_pixelfx(_vfx_layer, "arcane/star-fall", Vector2(270.0, 440.0), 3.2, "gold", 1.15, "card_rar_fx")
		BunnyUI.spawn_pixelfx(_vfx_layer, "holy/sunburst", Vector2(270.0, 440.0), 3.0, "gold", 1.2, "card_rar_sun")
	elif rkey == "epic":
		_shake_t = 0.16
		BunnyUI.spawn_pixelfx(_vfx_layer, "arcane/star-fall", Vector2(270.0, 440.0), 3.0, "arcane", 1.15, "card_rar_fx")
	elif rkey == "rare":
		BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/power-star", Vector2(270.0, 440.0), 2.6, "ice", 1.25, "card_rar_fx")

func _swipe_top_card(dir: Vector2) -> void:
	var cnodes: Array[Dictionary] = _main_stage_3d.card_nodes
	if _state != State.STACK or _stack_index >= cnodes.size():
		return
	var cn: Dictionary = cnodes[_stack_index]
	cn["swiped"] = true
	var d := dir.normalized() if dir.length() > 0.05 else Vector2(1.0, -0.15)
	cn["fly_vel"] = Vector3(d.x * 7.8, -d.y * 4.5 + 1.6, 1.8)
	cn["fly_spin"] = Vector3(randf_range(-3.0, 3.0), d.x * 6.5, -d.x * 5.2)
	_dragging_card = false
	_drag_offset = Vector2.ZERO
	_stack_index += 1
	if _stack_index < cnodes.size():
		_announce_current_stack_card()
	else:
		_enter_summary_mode()

func _enter_summary_mode() -> void:
	_inspect_idx = -1
	_inspect_flip_back = false
	_inspect_flip_cur = 0.0
	_set_state(State.SUMMARY)
	_stage_title.text = "❖ 本包 3 张 5 层全息卡总览 ❖"
	_stage_sub.text = "点击任意一张卡可放大 3D 旋转与 5 层视差鉴赏"

	var cost := GameState.get_effective_pack_cost(_selected_pack)
	var gold := int(GameState.save_data.get("gold", 0))
	_summary_again_btn.disabled = gold < cost
	_summary_again_btn.text = "❖ 再撕一包 (%dG)" % cost

	for i in range(_main_stage_3d.card_nodes.size()):
		var cn: Dictionary = _main_stage_3d.card_nodes[i]
		cn["swiped"] = false
		var n: Node3D = cn["node"]
		n.visible = true
		n.position = Vector3(-0.80 + float(i) * 0.80, -0.85, 0.0)
		n.rotation = Vector3.ZERO
		n.scale = Vector3(0.42, 0.42, 0.42)

func _open_inspect(idx: int) -> void:
	if idx < 0 or idx >= _main_stage_3d.card_nodes.size():
		return
	_inspect_idx = idx
	_inspect_rot = Vector2(-0.08, 0.22)
	_inspect_flip_back = false
	_inspect_flip_cur = 0.0
	_inspect_flip_btn.text = "⇄ 翻看卡背"
	var cn: Dictionary = _main_stage_3d.card_nodes[idx]
	var pull: Dictionary = cn["pull"]
	var rtheme: Dictionary = GameState.RARITY_THEMES[String(pull["rarity"])]
	_stage_title.text = "❖ 5 层全息鉴赏 · %s ❖" % String(rtheme["label"])
	_stage_sub.text = "拖动或移动倾斜观赏 5 层视差 · 点击「翻看卡背」查看 3D 金属边"
	_summary_again_btn.visible = false
	_summary_done_btn.visible = false
	_inspect_flip_btn.visible = true
	_inspect_close_btn.visible = true
	_layer_tag_pill.visible = true
	AudioManager.play_click()

func _close_inspect() -> void:
	if _inspect_idx < 0:
		return
	_inspect_idx = -1
	_inspect_flip_back = false
	_stage_title.text = "❖ 本包 3 张 5 层全息卡总览 ❖"
	_stage_sub.text = "点击任意一张卡可放大 3D 旋转与 5 层视差鉴赏"
	_summary_again_btn.visible = (_state == State.SUMMARY)
	_summary_done_btn.visible = (_state == State.SUMMARY)
	_inspect_flip_btn.visible = false
	_inspect_close_btn.visible = false
	_layer_tag_pill.visible = false
	AudioManager.play_click()

# ==============================================================================
# INPUT HANDLING (3D PACK TEAR + 360° PACK SPIN + 5-LAYER STACK SWIPE + INSPECT)
# ==============================================================================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_pointer_pos = event.position

	if _state == State.TEAR:
		var seam_zone := Rect2(70.0, 205.0, 400.0, 150.0)
		var body_zone := Rect2(84.0, 355.0, 372.0, 365.0)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if seam_zone.has_point(event.position):
					_tearing = true
					_spinning_pack = false
					_update_tear_from_x(event.position.x)
				elif body_zone.has_point(event.position):
					_spinning_pack = true
					_pack_spin_last = event.position
			else:
				_tearing = false
				_spinning_pack = false
		elif event is InputEventScreenTouch:
			if event.pressed:
				if seam_zone.has_point(event.position):
					_tearing = true
					_spinning_pack = false
					_update_tear_from_x(event.position.x)
				elif body_zone.has_point(event.position):
					_spinning_pack = true
					_pack_spin_last = event.position
			else:
				_tearing = false
				_spinning_pack = false
		elif event is InputEventMouseMotion or event is InputEventScreenDrag:
			if _tearing:
				_update_tear_from_x(event.position.x)
			elif _spinning_pack:
				var d: Vector2 = event.position - _pack_spin_last
				_pack_spin_last = event.position
				_pack_user_yaw += d.x * 0.015
				_pack_user_pitch = clampf(_pack_user_pitch + d.y * 0.010, -0.55, 0.55)

	elif _state == State.STACK and _stack_index < _main_stage_3d.card_nodes.size():
		var card_zone := Rect2(60.0, 195.0, 420.0, 540.0)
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
			var dm: Vector2 = event.position - _last_drag_pos
			_drag_vel = _drag_vel.lerp(dm * 60.0, 0.5)
			_last_drag_pos = event.position
			_drag_offset = event.position - _drag_start_pos

	elif _state == State.SUMMARY:
		if _inspect_idx >= 0:
			if event is InputEventMouseMotion or event is InputEventScreenDrag:
				var p: Vector2 = event.position
				_inspect_rot = Vector2(
					clampf((p.y - 460.0) / 240.0 * 0.48, -0.48, 0.48),
					clampf((p.x - 270.0) / 180.0 * 0.62, -0.62, 0.62)
				)
			elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				var card_hit := Rect2(88.0, 195.0, 364.0, 540.0)
				if not card_hit.has_point(event.position):
					_close_inspect()
		else:
			var clicked := false
			var cpos := Vector2.ZERO
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				clicked = true; cpos = event.position
			elif event is InputEventScreenTouch and event.pressed:
				clicked = true; cpos = event.position
			if clicked and cpos.y >= 300.0 and cpos.y <= 640.0:
				for i in range(_main_stage_3d.card_nodes.size()):
					var cx := 96.0 + float(i) * 174.0
					if absf(cpos.x - cx) <= 84.0:
						_open_inspect(i)
						return

func _finish_stack_drag(end_pos: Vector2) -> void:
	var total := end_pos - _drag_start_pos
	_dragging_card = false
	if total.length() >= 76.0 or _drag_vel.length() >= 520.0:
		_swipe_top_card(total if total.length() > 16.0 else _drag_vel)
	elif total.length() <= 12.0:
		_swipe_top_card(Vector2(1.0, -0.18))
	else:
		_drag_offset = Vector2.ZERO

func _update_tear_from_x(x: float) -> void:
	var p := clampf((x - 118.0) / 304.0, 0.0, 1.0)
	if p > _tear_progress:
		_tear_progress = p
		_main_stage_3d.set_pack_tear(_tear_progress)
		_stage_sub.text = "继续向右划撕开 3D 铝箔顶封! (%d%%)" % int(_tear_progress * 100.0)
		if _tear_progress - _last_rip_sfx_p >= 0.09:
			_last_rip_sfx_p = _tear_progress
			AudioManager.play_foil_rip(_tear_progress)
			_shake_t = 0.07
			var tx := lerpf(118.0, 422.0, _tear_progress)
			BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/collect-burst", Vector2(tx, TEAR_SEAM_Y), 2.4, "gold", 1.4)
			for k in range(4):
				_confetti.append({
					"pos": Vector2(tx, TEAR_SEAM_Y),
					"vel": Vector2(randf_range(-100.0, 100.0), randf_range(-200.0, -60.0)),
					"col": Color("#fff8d6") if k % 2 == 0 else Color("#dce8f5"),
					"size": randf_range(3.5, 6.0),
					"life": 0.34,
				})
		if _tear_progress >= 0.86:
			_trigger_eject()

# ==============================================================================
# 60FPS TRUE 3D ANIMATION & RENDERING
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
		# Showcase the plump 3D inflated foil booster pack with expressive curved specular sweep!
		var target_r := Vector2(
			ptr_norm.y * 0.22 + sin(_time * 1.35) * 0.08,
			-0.24 + ptr_norm.x * 0.44 + sin(_time * 1.15) * 0.34
		)
		_shop_rot = _shop_rot.lerp(target_r, minf(1.0, delta * 8.0))
		_shop_stage_3d.pack_root.rotation = Vector3(_shop_rot.x, _shop_rot.y, sin(_time * 1.2) * 0.03)
		_shop_stage_3d.pack_root.position = Vector3(0.0, sin(_time * 2.1) * 0.06, 0.0)
		if _shop_booth_fx != null:
			_shop_booth_fx.queue_redraw()

	elif _state == State.TEAR:
		var target_pitch := _pack_user_pitch + (ptr_norm.y * 0.24 if not _spinning_pack else 0.0)
		var target_yaw := _pack_user_yaw + (ptr_norm.x * 0.38 if not _spinning_pack else 0.0)
		if _tearing:
			target_pitch = 0.10
			target_yaw = -0.26 + _tear_progress * 0.52
		_tear_rot = _tear_rot.lerp(Vector2(target_pitch, target_yaw), minf(1.0, delta * 10.0))
		var shake := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * (_shake_t * 0.14)
		_main_stage_3d.pack_root.position = Vector3(0.0, -0.10 + sin(_time * 2.2) * 0.032, 0.0) + shake
		_main_stage_3d.pack_root.rotation = Vector3(_tear_rot.x, _tear_rot.y, 0.0)

	elif _state == State.EJECTING:
		_eject_t = minf(1.0, _eject_t + delta / 0.68)
		var ease_out := 1.0 - pow(1.0 - _eject_t, 3.0)

		# 3D crimped top cap blasts up-right tumbling in space!
		_cap_vel_3d.y -= 9.5 * delta
		_main_stage_3d.pack_cap_mesh.position += _cap_vel_3d * delta
		_main_stage_3d.pack_cap_mesh.rotation += _cap_spin_3d * delta
		_main_stage_3d.pack_cap_mesh.visible = _eject_t < 0.72

		# Empty 3D foil pouch drops cleanly out of frame
		_main_stage_3d.pack_body_mesh.position = Vector3(0.0, lerpf(0.0, -4.4, _eject_t * _eject_t), -0.35 * _eject_t)
		_main_stage_3d.pack_root.rotation = _main_stage_3d.pack_root.rotation.lerp(Vector3(0.28, 0.0, 0.0), minf(1.0, delta * 8.0))

		# 3 thick 5-layer cards bloom out into a crisp 3D stack!
		var cnodes: Array[Dictionary] = _main_stage_3d.card_nodes
		for i in range(cnodes.size()):
			var cn: Dictionary = cnodes[i]
			var n: Node3D = cn["node"]
			var depth := float(i)
			var start_p := Vector3(0.0, -0.35 - depth * 0.04, -0.10 - depth * 0.30)
			var target_p := Vector3(depth * 0.05 * (1.0 if i % 2 == 1 else -1.0), 0.04 - depth * 0.08, -depth * 0.58)
			n.position = start_p.lerp(target_p, ease_out)
			var sc := lerpf(0.74, 1.06 - depth * 0.05, ease_out)
			n.scale = Vector3(sc, sc, sc)
			n.rotation = Vector3(0.0, lerpf(0.0, 0.20 if i == 0 else 0.0, ease_out), lerpf(0.0, depth * 0.035 * (1.0 if i % 2 == 1 else -1.0), ease_out))

		if _eject_t >= 1.0:
			_enter_stack_mode()

	elif _state == State.STACK:
		var desired_rot := Vector2(ptr_norm.y * 0.42, ptr_norm.x * 0.58)
		if _dragging_card:
			desired_rot = Vector2(
				clampf(_drag_offset.y / 240.0 * 0.42, -0.45, 0.45),
				clampf(_drag_offset.x / 180.0 * 0.62, -0.64, 0.64)
			)
		_top_card_rot = _top_card_rot.lerp(desired_rot, minf(1.0, delta * 11.0))
		_flip_yaw_cur = lerpf(_flip_yaw_cur, PI if _flip_back_mode else 0.0, minf(1.0, delta * 10.0))

		var cnodes: Array[Dictionary] = _main_stage_3d.card_nodes
		for i in range(cnodes.size()):
			var cn: Dictionary = cnodes[i]
			var n: Node3D = cn["node"]
			if bool(cn["swiped"]):
				cn["fly_vel"] = Vector3(cn["fly_vel"]) + Vector3(0.0, -11.0 * delta, 0.0)
				n.position += Vector3(cn["fly_vel"]) * delta
				n.rotation += Vector3(cn["fly_spin"]) * delta
				if n.position.length() > 6.5:
					n.visible = false
				continue

			var depth := i - _stack_index
			if depth < 0:
				continue
			var tuck_back := _flip_back_mode and depth > 0
			var target_sc := (0.80 if tuck_back else maxf(0.88, 1.06 - float(depth) * 0.06))
			var target_pos := Vector3(
				0.0 if tuck_back else float(depth) * 0.055 * (1.0 if i % 2 == 1 else -1.0),
				0.04 - (0.04 if tuck_back else float(depth) * 0.085) + sin(_time * 2.1 + float(i)) * 0.022,
				-float(depth) * 0.58 - (0.35 if tuck_back else 0.0)
			)
			var target_rz := 0.0 if tuck_back else float(depth) * 0.036 * (1.0 if i % 2 == 1 else -1.0)
			if depth == 0 and _dragging_card:
				target_pos.x += _drag_offset.x * (WORLD_W / VIEW_W)
				target_pos.y -= _drag_offset.y * (WORLD_H / VIEW_H)
				target_rz = clampf(-_drag_offset.x * 0.0014, -0.26, 0.26)

			n.position = n.position.lerp(target_pos, minf(1.0, delta * (22.0 if (depth == 0 and _dragging_card) else 12.0)))
			var cs := lerpf(n.scale.x, target_sc, minf(1.0, delta * 12.0))
			n.scale = Vector3(cs, cs, cs)
			if depth == 0:
				n.rotation = Vector3(_top_card_rot.x, _top_card_rot.y + _flip_yaw_cur, lerpf(n.rotation.z, target_rz, minf(1.0, delta * 14.0)))
			else:
				n.rotation = n.rotation.lerp(Vector3(0.04, sin(_time * 1.1 + float(i)) * 0.08, target_rz), minf(1.0, delta * 10.0))

	elif _state == State.SUMMARY:
		_inspect_flip_cur = lerpf(_inspect_flip_cur, PI if _inspect_flip_back else 0.0, minf(1.0, delta * 10.0))
		var sum_rot := Vector2(ptr_norm.y * 0.30, ptr_norm.x * 0.44)
		var cnodes: Array[Dictionary] = _main_stage_3d.card_nodes
		for i in range(cnodes.size()):
			var cn: Dictionary = cnodes[i]
			var n: Node3D = cn["node"]
			if _inspect_idx == i:
				var tp := Vector3(0.0, 0.08 + sin(_time * 2.0) * 0.02, 0.95)
				n.position = n.position.lerp(tp, minf(1.0, delta * 11.0))
				var cs := lerpf(n.scale.x, 0.92, minf(1.0, delta * 11.0))
				n.scale = Vector3(cs, cs, cs)
				var wobble := Vector2(sin(_time * 1.3) * 0.05, cos(_time * 1.0) * 0.07)
				n.rotation = n.rotation.lerp(Vector3(_inspect_rot.x + wobble.x, _inspect_rot.y + wobble.y + _inspect_flip_cur, 0.0), minf(1.0, delta * 12.0))
			elif _inspect_idx >= 0:
				var tp := Vector3(-0.80 + float(i) * 0.80, -0.35, -1.6)
				n.position = n.position.lerp(tp, minf(1.0, delta * 10.0))
				var cs := lerpf(n.scale.x, 0.34, minf(1.0, delta * 10.0))
				n.scale = Vector3(cs, cs, cs)
				n.rotation = n.rotation.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))
			else:
				var tp := Vector3(-0.80 + float(i) * 0.80, 0.06 + sin(_time * 2.1 + float(i) * 1.1) * 0.03, 0.0)
				n.position = n.position.lerp(tp, minf(1.0, delta * 10.0))
				var cs := lerpf(n.scale.x, 0.49, minf(1.0, delta * 10.0))
				n.scale = Vector3(cs, cs, cs)
				n.rotation = n.rotation.lerp(Vector3(sum_rot.x, sum_rot.y + sin(_time * 0.9 + float(i)) * 0.10, 0.0), minf(1.0, delta * 10.0))

	queue_redraw()
	if _fx_overlay != null:
		_fx_overlay.queue_redraw()

func _draw_fx_overlay() -> void:
	if _fx_overlay == null:
		return
	# Interactive 3D tear seam guide line drawn ON TOP of the 3D foil booster pack!
	if _state == State.TEAR:
		var sy := TEAR_SEAM_Y + sin(_time * 2.2) * 7.5
		var x0 := 118.0
		var x1 := 422.0
		# Subtle dark backing shadow behind dashes so it reads crisply over bright foil
		for seg in range(14):
			var f0 := float(seg) / 14.0
			var f1 := (float(seg) + 0.56) / 14.0
			var p0 := Vector2(lerpf(x0, x1, f0), sy)
			var p1 := Vector2(lerpf(x0, x1, f1), sy)
			_fx_overlay.draw_line(p0 + Vector2(0.0, 2.0), p1 + Vector2(0.0, 2.0), Color(0.22, 0.13, 0.09, 0.48), 5.0)
			var col := Color("#fff8c9") if f0 > _tear_progress else Color("#ff9f1c")
			_fx_overlay.draw_line(p0, p1, col, 3.6)

		# Glowing animated pull-tab handle along tear progress!
		var hx := lerpf(x0, x1, _tear_progress)
		var pulse := 16.0 + sin(_time * 8.0) * 3.5
		_fx_overlay.draw_circle(Vector2(hx, sy), pulse, Color(1.0, 0.88, 0.38, 0.46))
		_fx_overlay.draw_circle(Vector2(hx, sy), 10.0, Color("#fffdf2"))
		_fx_overlay.draw_arc(Vector2(hx, sy), 10.0, 0.0, TAU, 18, BunnyUI.INK, 3.0)
		# Small golden right-pointing arrow chevron next to handle when untouched
		if _tear_progress < 0.15:
			var ax := hx + 22.0 + sin(_time * 6.5) * 5.0
			var chev := PackedVector2Array([
				Vector2(ax - 5.0, sy - 6.0),
				Vector2(ax + 4.0, sy),
				Vector2(ax - 5.0, sy + 6.0),
			])
			_fx_overlay.draw_polyline(chev, BunnyUI.INK, 5.0)
			_fx_overlay.draw_polyline(chev, Color("#ffe680"), 2.8)

	# Celebratory pixel confetti on top
	for c in _confetti:
		var pos: Vector2 = c["pos"]
		var sz: float = float(c["size"])
		_fx_overlay.draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), Color(c["col"]))

func _draw() -> void:
	# Cozy sunlit Sephiria parchment studio backdrop
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f6ebd2"))
	draw_rect(Rect2(0.0, 0.0, VIEW_W, 240.0), Color("#fbf3de"))

	if _state != State.SHOP:
		var center := Vector2(270.0, 468.0)
		var ray_col := Color(1.0, 0.96, 0.78, 0.34)
		var cnodes: Array[Dictionary] = _main_stage_3d.card_nodes
		if _state == State.STACK and _stack_index < cnodes.size():
			var cur_pull: Dictionary = cnodes[_stack_index]["pull"]
			var rkey: String = String(cur_pull["rarity"])
			if rkey == "legendary":
				ray_col = Color(1.0, 0.86, 0.36, 0.42)
			elif rkey == "epic":
				ray_col = Color(0.96, 0.58, 0.78, 0.34)
			elif rkey == "rare":
				ray_col = Color(0.42, 0.82, 0.98, 0.30)
		for i in range(12):
			var a0 := float(i) * TAU / 12.0 + _time * 0.20
			var a1 := a0 + 0.22
			var pts := PackedVector2Array([
				center,
				center + Vector2.from_angle(a0) * 650.0,
				center + Vector2.from_angle(a1) * 650.0,
			])
			draw_colored_polygon(pts, ray_col)

		# Soft studio floor drop shadow under the 3D pack or 3D card stack!
		if _state == State.TEAR or _state == State.STACK or _inspect_idx >= 0:
			draw_set_transform(Vector2(270.0, 712.0), 0.0, Vector2(1.0, 0.19))
			draw_circle(Vector2.ZERO, 146.0, Color(0.28, 0.20, 0.14, 0.24))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
