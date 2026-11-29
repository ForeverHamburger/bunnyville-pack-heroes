class_name TalentTree
extends Control

## Sephiria Celestial Observatory Star Map (540x960) with Pack-Heroes-Style Hero Mechanic Keystones!
## Built 100% with BunnyUI + rotating astrolabe orbit rings, flowing constellation beams,
## hero portrait octagonal keystones, quick-jump branch tabs, and pixelfx ignition bursts.

const BunnyUI := preload("res://scripts/ui/BunnyUI.gd")

const VIEW_W := 540.0
const VIEW_H := 960.0
const MAP_RECT := Rect2(14.0, 138.0, 512.0, 492.0)
const NODE_RADIUS := 26.0
const KEYSTONE_RADIUS := 36.0
const HERO_SRC_SIZE := 128.0

const KEYSTONE_ORDER: Array[String] = [
	"mech_bunny_whirl",
	"mech_fox_shatter",
	"mech_owl_overload",
	"mech_cat_phantom",
	"mech_panda_lava",
	"mech_lamb_nova",
]

var _heroes_atlas: Texture2D
var _pan: Vector2 = Vector2.ZERO
var _pan_target: Vector2 = Vector2.ZERO
var _pan_gliding: bool = false
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _pan_start: Vector2 = Vector2.ZERO
var _selected_id: String = "core_spark"
var _active_tab: String = "all"
var _keystone_cycle_idx: int = 0
var _time: float = 0.0

var _bg_stars: Array[Dictionary] = []
var _nebulae: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []

var _tab_buttons: Dictionary = {}
var _map_frame: Panel
var _map_canvas: Control
var _lbl_map_status: Label

var _insp_panel: Panel
var _insp_portrait_box: Panel
var _insp_portrait_rect: TextureRect
var _insp_portrait_atlas: AtlasTexture
var _insp_type_pill: Panel
var _insp_type_lbl: Label
var _insp_hero_tag: Label
var _lbl_title: Label
var _lbl_lv: Label
var _lbl_next: Label
var _lbl_cur: Label
var _lbl_req: Label
var _btn_upgrade: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heroes_atlas = load("res://assets/sprites/heroes_atlas.png")
	_seed_observatory_sky()
	_build_ui()
	GameState.state_changed.connect(_on_state_changed)
	_refresh_tab_styles()
	_refresh_inspector()
	_refresh_map_status()

func _seed_observatory_sky() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424299
	# 3-layer parallax pixel stars
	for i in range(96):
		var layer_i := i % 3
		var parallax := 0.12 if layer_i == 0 else (0.26 if layer_i == 1 else 0.42)
		var sz := rng.randf_range(1.4, 2.2) if layer_i == 0 else (rng.randf_range(2.0, 3.0) if layer_i == 1 else rng.randf_range(2.6, 3.8))
		var col := Color("#fff5d6") if i % 4 != 0 else (Color("#a8e2ff") if i % 8 == 0 else Color("#ffd2ec"))
		_bg_stars.append({
			"pos": Vector2(rng.randf_range(0.0, MAP_RECT.size.x), rng.randf_range(0.0, MAP_RECT.size.y)),
			"sz": sz,
			"phase": rng.randf() * TAU,
			"parallax": parallax,
			"twinkle": (i % 7 == 0),
			"col": col,
		})

	# Soft celestial nebula washes
	_nebulae = [
		{ "pos": Vector2(120.0, 120.0), "r": 165.0, "col": Color(0.28, 0.18, 0.56, 0.17), "parallax": 0.18 },
		{ "pos": Vector2(390.0, 150.0), "r": 180.0, "col": Color(0.14, 0.36, 0.62, 0.16), "parallax": 0.15 },
		{ "pos": Vector2(260.0, 380.0), "r": 195.0, "col": Color(0.42, 0.28, 0.14, 0.14), "parallax": 0.20 },
		{ "pos": Vector2(110.0, 370.0), "r": 150.0, "col": Color(0.46, 0.16, 0.42, 0.15), "parallax": 0.22 },
	]

func _build_ui() -> void:
	# ==========================================================================
	# 1. QUICK-JUMP BRANCH TAB BAR (y: 94..132)
	# ==========================================================================
	var tabs: Array[Dictionary] = [
		{ "id": "all", "label": "总览", "w": 82.0 },
		{ "id": "keystone", "label": "★ 英雄机制", "w": 128.0 },
		{ "id": "war", "label": "战意", "w": 96.0 },
		{ "id": "chronos", "label": "时光", "w": 96.0 },
		{ "id": "greed", "label": "财富", "w": 96.0 },
	]
	var cur_x := 13.0
	for tb in tabs:
		var tab_id: String = String(tb["id"])
		var btn := Button.new()
		btn.text = String(tb["label"])
		btn.position = Vector2(cur_x, 94.0)
		btn.size = Vector2(float(tb["w"]), 38.0)
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_on_branch_tab_pressed(tab_id)
		)
		add_child(btn)
		_tab_buttons[tab_id] = btn
		cur_x += float(tb["w"]) + 4.0

	# ==========================================================================
	# 2. ORNATE CELESTIAL OBSERVATORY STAR MAP FRAME (y: 138..630)
	# ==========================================================================
	_map_frame = Panel.new()
	_map_frame.position = MAP_RECT.position
	_map_frame.size = MAP_RECT.size
	_map_frame.clip_contents = true
	_map_frame.add_theme_stylebox_override("panel", BunnyUI.make_celestial_panel(16))
	add_child(_map_frame)

	_map_canvas = Control.new()
	_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_draw_map)
	_map_canvas.gui_input.connect(_on_map_input)
	_map_frame.add_child(_map_canvas)

	BunnyUI.add_corner_rivets(_map_frame, BunnyUI.GOLD_BRIGHT, 7.0, 5.0)

	# Floating top-left observatory status badge
	var status_pill := Panel.new()
	status_pill.position = Vector2(12.0, 10.0)
	status_pill.size = Vector2(288.0, 34.0)
	status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color(0.08, 0.12, 0.24, 0.97), BunnyUI.NIGHT_BORDER, 11))
	_map_frame.add_child(status_pill)

	_lbl_map_status = BunnyUI.make_label("★ 观星台 · 机制觉醒 0/6 · 星辰 0/25", 13, Color("#fff3cf"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	_lbl_map_status.position = Vector2(6.0, 6.0)
	_lbl_map_status.size = Vector2(276.0, 22.0)
	_lbl_map_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_pill.add_child(_lbl_map_status)

	# Floating top-right recenter button
	var recenter := BunnyUI.make_button("回中心", Color("#334a7d"), Color("#4664a3"), 13, Color("#fffef8"), true)
	recenter.position = Vector2(414.0, 10.0)
	recenter.size = Vector2(86.0, 34.0)
	recenter.pressed.connect(func() -> void:
		AudioManager.play_click()
		_active_tab = "all"
		_refresh_tab_styles()
		_glide_to(Vector2.ZERO)
	)
	_map_frame.add_child(recenter)

	# ==========================================================================
	# 3. BOTTOM PARCHMENT + GOLD-RIVET INSPECTOR PANEL (y: 636..864)
	# ==========================================================================
	_insp_panel = Panel.new()
	_insp_panel.position = Vector2(14.0, 636.0)
	_insp_panel.size = Vector2(512.0, 228.0)
	_insp_panel.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, false))
	add_child(_insp_panel)
	BunnyUI.add_corner_rivets(_insp_panel, BunnyUI.GOLD, 7.0, 5.0)

	# Optional Hero Portrait Crest (visible when inspecting a Hero Mechanic Keystone)
	_insp_portrait_box = Panel.new()
	_insp_portrait_box.position = Vector2(16.0, 12.0)
	_insp_portrait_box.size = Vector2(54.0, 54.0)
	_insp_portrait_box.visible = false
	_insp_portrait_box.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#1d284d"), BunnyUI.GOLD, 10))
	_insp_panel.add_child(_insp_portrait_box)

	_insp_portrait_atlas = AtlasTexture.new()
	_insp_portrait_atlas.atlas = _heroes_atlas
	_insp_portrait_atlas.region = Rect2(0.0, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE)

	_insp_portrait_rect = TextureRect.new()
	_insp_portrait_rect.position = Vector2(3.0, 3.0)
	_insp_portrait_rect.size = Vector2(48.0, 48.0)
	_insp_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_insp_portrait_rect.texture = _insp_portrait_atlas
	_insp_portrait_box.add_child(_insp_portrait_rect)

	# Node Type Badge Pill (★ 英雄机制觉醒 vs ❖ 星空祝福)
	_insp_type_pill = Panel.new()
	_insp_type_pill.position = Vector2(16.0, 12.0)
	_insp_type_pill.size = Vector2(126.0, 24.0)
	_insp_type_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(BunnyUI.SKY, BunnyUI.INK, 9))
	_insp_panel.add_child(_insp_type_pill)

	_insp_type_lbl = BunnyUI.make_label("❖ 星空祝福", 12, Color("#fffef8"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	_insp_type_lbl.position = Vector2(4.0, 2.0)
	_insp_type_lbl.size = Vector2(118.0, 18.0)
	_insp_type_pill.add_child(_insp_type_lbl)

	# Hero Owner Tag (shown beside type pill for Keystones)
	_insp_hero_tag = BunnyUI.make_label("", 13, BunnyUI.GOLD_DEEP)
	_insp_hero_tag.position = Vector2(210.0, 14.0)
	_insp_hero_tag.size = Vector2(166.0, 22.0)
	_insp_panel.add_child(_insp_hero_tag)

	# Star Title & Level
	_lbl_title = BunnyUI.make_label("★ 晨曦星核", 21, BunnyUI.INK)
	_lbl_title.position = Vector2(16.0, 38.0)
	_lbl_title.size = Vector2(340.0, 28.0)
	_insp_panel.add_child(_lbl_title)

	_lbl_lv = BunnyUI.make_label("Lv.0 / 3", 17, BunnyUI.GOLD_DEEP, HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_lv.position = Vector2(368.0, 16.0)
	_lbl_lv.size = Vector2(128.0, 26.0)
	_insp_panel.add_child(_lbl_lv)

	# Effect Inset Well
	var effect_well := Panel.new()
	effect_well.position = Vector2(16.0, 72.0)
	effect_well.size = Vector2(480.0, 92.0)
	effect_well.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(BunnyUI.PARCHMENT_DEEP, Color("#c7a875"), 10))
	_insp_panel.add_child(effect_well)

	_lbl_next = BunnyUI.make_label("", 14, Color("#246e30"))
	_lbl_next.position = Vector2(10.0, 6.0)
	_lbl_next.size = Vector2(460.0, 44.0)
	_lbl_next.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	effect_well.add_child(_lbl_next)

	_lbl_cur = BunnyUI.make_label("", 12, BunnyUI.INK_SOFT)
	_lbl_cur.position = Vector2(10.0, 50.0)
	_lbl_cur.size = Vector2(460.0, 20.0)
	_lbl_cur.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	effect_well.add_child(_lbl_cur)

	_lbl_req = BunnyUI.make_label("", 12, BunnyUI.CORAL)
	_lbl_req.position = Vector2(10.0, 70.0)
	_lbl_req.size = Vector2(460.0, 18.0)
	_lbl_req.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	effect_well.add_child(_lbl_req)

	# Upgrade / Ignite Button (3D tactile BunnyUI press)
	_btn_upgrade = BunnyUI.make_button("★ 点亮星辰 (消耗 3 魔晶)", BunnyUI.SKY, BunnyUI.SKY_HI, 18, Color("#fffef8"), true)
	_btn_upgrade.position = Vector2(16.0, 170.0)
	_btn_upgrade.size = Vector2(480.0, 48.0)
	_btn_upgrade.pressed.connect(_on_upgrade_pressed)
	_insp_panel.add_child(_btn_upgrade)

func _on_state_changed() -> void:
	_refresh_inspector()
	_refresh_map_status()
	if _map_canvas != null:
		_map_canvas.queue_redraw()

func _refresh_map_status() -> void:
	if _lbl_map_status == null:
		return
	var mech_cnt := GameState.get_unlocked_mechanics().size()
	var lit_cnt := 0
	for t in GameState.TALENT_DEFS:
		var tid: String = String(t["id"])
		if GameState.get_talent_level(tid) > 0:
			lit_cnt += 1
	_lbl_map_status.text = "★ 机制觉醒 %d/6 · 已点亮 %d/%d" % [mech_cnt, lit_cnt, GameState.TALENT_DEFS.size()]

func _refresh_tab_styles() -> void:
	for tab_id_v in _tab_buttons.keys():
		var tab_id: String = String(tab_id_v)
		var btn: Button = _tab_buttons[tab_id]
		var is_act := (tab_id == _active_tab)
		var is_ks := (tab_id == "keystone")
		var bg := BunnyUI.GOLD if is_act else (Color("#273561") if is_ks else BunnyUI.WOOD_MID)
		var hover_bg := BunnyUI.GOLD_BRIGHT if is_act else (Color("#364a85") if is_ks else BunnyUI.WOOD_LIGHT)
		var border := BunnyUI.INK if is_act else (BunnyUI.NIGHT_BORDER if is_ks else BunnyUI.INK)
		var tcol := BunnyUI.INK if is_act else (BunnyUI.GOLD_BRIGHT if is_ks else Color("#fff8e7"))

		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(k, tcol)
		if is_act:
			btn.add_theme_constant_override("outline_size", 0)
		else:
			btn.add_theme_color_override("font_outline_color", BunnyUI.INK)
			btn.add_theme_constant_override("outline_size", 2)

		var n := BunnyUI.make_panel_box(bg, border, 2, 4, 10, is_act)
		n.content_margin_left = 4; n.content_margin_right = 4; n.content_margin_top = 3; n.content_margin_bottom = 5
		var h := BunnyUI.make_panel_box(hover_bg, border, 2, 4, 10, is_act)
		h.content_margin_left = 4; h.content_margin_right = 4; h.content_margin_top = 3; h.content_margin_bottom = 5
		var p := BunnyUI.make_panel_box(bg.darkened(0.08), border, 2, 2, 10, false)
		p.content_margin_left = 4; p.content_margin_right = 4; p.content_margin_top = 5; p.content_margin_bottom = 3
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("pressed", p)
		btn.add_theme_stylebox_override("focus", n)

func _on_branch_tab_pressed(tab_id: String) -> void:
	var already_active := (_active_tab == tab_id)
	_active_tab = tab_id
	_refresh_tab_styles()
	match tab_id:
		"all":
			_glide_to(Vector2.ZERO)
		"keystone":
			var target_tid := ""
			if not already_active:
				# Prefer first affordable or unawakened keystone on initial click
				for i in range(KEYSTONE_ORDER.size()):
					var kid: String = KEYSTONE_ORDER[i]
					if GameState.can_upgrade_talent(kid):
						target_tid = kid
						_keystone_cycle_idx = i
						break
				if target_tid.is_empty():
					for i in range(KEYSTONE_ORDER.size()):
						var kid: String = KEYSTONE_ORDER[i]
						if not GameState.has_mechanic(kid):
							target_tid = kid
							_keystone_cycle_idx = i
							break
				if target_tid.is_empty():
					_keystone_cycle_idx = 0
					target_tid = KEYSTONE_ORDER[0]
			else:
				_keystone_cycle_idx = (_keystone_cycle_idx + 1) % KEYSTONE_ORDER.size()
				target_tid = KEYSTONE_ORDER[_keystone_cycle_idx]
			_focus_node(target_tid)
		"war":
			_glide_to(Vector2(-300.0, 0.0))
			_selected_id = "mech_bunny_whirl"
			_refresh_inspector()
		"chronos":
			_glide_to(Vector2(0.0, 215.0))
			_selected_id = "mech_fox_shatter"
			_refresh_inspector()
		"greed":
			_glide_to(Vector2(0.0, -240.0))
			_selected_id = "mech_lamb_nova"
			_refresh_inspector()

func _focus_node(tid: String) -> void:
	if not GameState.talent_map.has(tid):
		return
	var t: Dictionary = GameState.talent_map[tid]
	_selected_id = tid
	_glide_to(Vector2(-float(t["x"]), -float(t["y"])))
	_refresh_inspector()

func _glide_to(target_pan: Vector2) -> void:
	_pan_target = Vector2(
		clampf(target_pan.x, -490.0, 490.0),
		clampf(target_pan.y, -430.0, 340.0)
	)
	_pan_gliding = true

func _node_screen_pos(t: Dictionary) -> Vector2:
	return MAP_RECT.size * 0.5 + _pan + Vector2(float(t["x"]), float(t["y"]))

func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_drag_moved = false
			_pan_gliding = false
			_drag_start = event.position
			_pan_start = _pan
		else:
			if _dragging and not _drag_moved:
				_try_select_node(event.position)
			_dragging = false
	elif event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_drag_moved = false
			_pan_gliding = false
			_drag_start = event.position
			_pan_start = _pan
		else:
			if _dragging and not _drag_moved:
				_try_select_node(event.position)
			_dragging = false
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _dragging:
		var delta: Vector2 = event.position - _drag_start
		if delta.length() > 7.0:
			_drag_moved = true
		_pan = Vector2(
			clampf(_pan_start.x + delta.x, -490.0, 490.0),
			clampf(_pan_start.y + delta.y, -430.0, 340.0)
		)
		_map_canvas.queue_redraw()

func _try_select_node(local_pos: Vector2) -> void:
	var best_id := ""
	var best_dist := 9999.0
	for t in GameState.TALENT_DEFS:
		var p := _node_screen_pos(t)
		var is_ks := bool(t.get("is_keystone", false))
		var hit_r := (KEYSTONE_RADIUS if is_ks else NODE_RADIUS) + 12.0
		var d := local_pos.distance_to(p)
		if d <= hit_r and d < best_dist:
			best_dist = d
			best_id = String(t["id"])
	if not best_id.is_empty():
		_selected_id = best_id
		AudioManager.play_click()
		_refresh_inspector()
		_map_canvas.queue_redraw()

func _on_upgrade_pressed() -> void:
	if not GameState.can_upgrade_talent(_selected_id):
		return
	if GameState.upgrade_talent(_selected_id):
		AudioManager.play_talent()
		var t: Dictionary = GameState.talent_map[_selected_id]
		var origin := _node_screen_pos(t)
		var col: Color = t["color"]
		var is_ks := bool(t.get("is_keystone", false))

		# PixelFX burst right at the ignited star (deduplicated via slot_tag so rapid upgrades never stack!)
		if is_ks:
			BunnyUI.spawn_pixelfx(_map_canvas, "holy/sunburst", origin, 2.3, "gold", 1.2, "talent_sun")
			BunnyUI.spawn_pixelfx(_map_canvas, "pickups/power-star", origin, 2.4, "holy", 1.15, "talent_star")
			BunnyUI.spawn_pixelfx(_map_canvas, "holy/feather-burst", origin, 2.0, "gold", 1.2, "talent_feather")
			_shockwaves.append({ "pos": origin, "r": 16.0, "max_r": 115.0, "life": 0.55, "max_life": 0.55, "col": BunnyUI.GOLD_BRIGHT })
		else:
			BunnyUI.spawn_pixelfx(_map_canvas, "pickups/power-star", origin, 2.0, "", 1.25, "talent_star")
			_shockwaves.append({ "pos": origin, "r": 12.0, "max_r": 74.0, "life": 0.38, "max_life": 0.38, "col": col })

		var spark_cnt := 36 if is_ks else 22
		for _i in range(spark_cnt):
			var a := randf() * TAU
			var spd := randf_range(80.0, 270.0 if is_ks else 210.0)
			_sparks.append({
				"pos": origin,
				"vel": Vector2.from_angle(a) * spd,
				"col": BunnyUI.GOLD_BRIGHT if (is_ks and randf() > 0.45) else (col if randf() > 0.35 else Color("#fff9d6")),
				"life": randf_range(0.38, 0.80),
				"sz": randf_range(4.0, 9.0 if is_ks else 7.0),
			})
		_refresh_inspector()
		_refresh_map_status()
		_map_canvas.queue_redraw()

func _style_upgrade_button(bg: Color, hover_bg: Color) -> void:
	var n := BunnyUI.make_panel_box(bg, BunnyUI.INK, 3, 6, 11, true)
	n.content_margin_left = 12; n.content_margin_right = 12; n.content_margin_top = 6; n.content_margin_bottom = 8
	var h := BunnyUI.make_panel_box(hover_bg, BunnyUI.INK, 3, 6, 11, true)
	h.content_margin_left = 12; h.content_margin_right = 12; h.content_margin_top = 6; h.content_margin_bottom = 8
	var p := BunnyUI.make_panel_box(bg.darkened(0.08), BunnyUI.INK, 3, 3, 11, false)
	p.content_margin_left = 12; p.content_margin_right = 12; p.content_margin_top = 9; p.content_margin_bottom = 5
	var d := BunnyUI.make_panel_box(Color("#d8cbb5"), Color("#8a7968"), 3, 4, 11, false)
	d.content_margin_left = 12; d.content_margin_right = 12; d.content_margin_top = 6; d.content_margin_bottom = 8
	_btn_upgrade.add_theme_stylebox_override("normal", n)
	_btn_upgrade.add_theme_stylebox_override("hover", h)
	_btn_upgrade.add_theme_stylebox_override("pressed", p)
	_btn_upgrade.add_theme_stylebox_override("focus", n)
	_btn_upgrade.add_theme_stylebox_override("disabled", d)

func _refresh_inspector() -> void:
	if not is_node_ready() or not GameState.talent_map.has(_selected_id):
		return
	var t: Dictionary = GameState.talent_map[_selected_id]
	var lv := GameState.get_talent_level(_selected_id)
	var max_lv := int(t["max"])
	var unlocked := GameState.is_talent_unlocked(_selected_id)
	var cost := GameState.get_talent_cost(_selected_id)
	var crystals := int(GameState.save_data.get("crystals", 0))
	var is_ks := bool(t.get("is_keystone", false))
	var hero_id := String(t.get("hero_id", ""))

	# Update Inspector Frame trim & Keystone Hero Crest
	_insp_panel.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, is_ks))

	if is_ks and GameState.HERO_DEFS.has(hero_id):
		var hdef: Dictionary = GameState.HERO_DEFS[hero_id]
		var h_idx := int(hdef["idx"])
		var h_name := String(hdef["name"])
		var hero_owned := bool(GameState.save_data["heroes"][hero_id]["unlocked"])

		_insp_portrait_box.visible = true
		_insp_portrait_atlas.region = Rect2(float(h_idx) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE)
		_insp_portrait_rect.modulate = Color.WHITE if (lv > 0 or unlocked) else Color(0.70, 0.78, 0.94, 0.92)

		_insp_type_pill.position = Vector2(78.0, 12.0)
		_insp_type_pill.size = Vector2(132.0, 24.0)
		_insp_type_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(BunnyUI.GOLD, BunnyUI.INK, 9))
		_insp_type_lbl.size = Vector2(124.0, 18.0)
		_insp_type_lbl.text = "★ 英雄机制觉醒"

		_insp_hero_tag.visible = true
		_insp_hero_tag.position = Vector2(218.0, 14.0)
		_insp_hero_tag.text = "%s专属%s" % [h_name, "" if hero_owned else " (未招募)"]
		_insp_hero_tag.add_theme_color_override("font_color", BunnyUI.GOLD_DEEP if hero_owned else Color("#946a4a"))

		_lbl_title.position = Vector2(78.0, 38.0)
		_lbl_title.size = Vector2(300.0, 28.0)
		_lbl_title.text = "★ %s" % String(t["name"])
		_lbl_lv.text = "★ 已觉醒" if lv > 0 else "未觉醒 (0/1)"
		_lbl_lv.add_theme_color_override("font_color", Color("#c97600") if lv > 0 else BunnyUI.INK_SOFT)
	else:
		_insp_portrait_box.visible = false
		_insp_type_pill.position = Vector2(16.0, 12.0)
		_insp_type_pill.size = Vector2(110.0, 24.0)
		_insp_type_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(BunnyUI.SKY, BunnyUI.INK, 9))
		_insp_type_lbl.size = Vector2(102.0, 18.0)
		_insp_type_lbl.text = "❖ 星空祝福"
		_insp_hero_tag.visible = false

		_lbl_title.position = Vector2(16.0, 38.0)
		_lbl_title.size = Vector2(340.0, 28.0)
		_lbl_title.text = "%s %s" % [String(t["icon"]), String(t["name"])]
		_lbl_lv.text = "Lv.%d / %d" % [lv, max_lv]
		_lbl_lv.add_theme_color_override("font_color", BunnyUI.GOLD_DEEP)

	# Effect & Button state
	if lv >= max_lv:
		_lbl_next.text = ("★ 机制已永久激活: %s" if is_ks else "★ 已达满级: %s") % GameState.get_talent_desc(_selected_id, lv)
		_lbl_next.add_theme_color_override("font_color", Color("#b86b00"))
		if is_ks and GameState.HERO_DEFS.has(hero_id):
			var hero_owned2 := bool(GameState.save_data["heroes"][hero_id]["unlocked"])
			_lbl_cur.text = "该英雄出战时即刻触发觉醒机制！" if hero_owned2 else "提示：去卡包招募该伙伴后，战斗中将立即生效！"
		else:
			_lbl_cur.text = "该星辰能量已完全贯通！"
		_lbl_req.text = ""
		_btn_upgrade.disabled = true
		_btn_upgrade.text = "★ 英雄机制已觉醒 ★" if is_ks else "★ 已满级 ★"
		_style_upgrade_button(BunnyUI.GOLD, BunnyUI.GOLD_BRIGHT)
	else:
		var desc_next := GameState.get_talent_desc(_selected_id, lv + 1)
		_lbl_next.text = ("觉醒效果: %s" % desc_next) if is_ks else ("下一级 (Lv.%d): %s" % [lv + 1, desc_next])
		_lbl_next.add_theme_color_override("font_color", Color("#944e00") if is_ks else Color("#246e30"))
		if is_ks:
			_lbl_cur.text = "点亮后永久解锁该英雄的全新战斗机制，无需重复升级！"
		else:
			_lbl_cur.text = ("当前效果: " + GameState.get_talent_desc(_selected_id, lv)) if lv > 0 else "当前效果: 尚未点亮"

		if not unlocked:
			var pnames: Array[String] = []
			for pid in t["parents"]:
				var pt: Dictionary = GameState.talent_map[String(pid)]
				pnames.append(String(pt["name"]))
			_lbl_req.text = "需先点亮前置星辰: %s" % " 或 ".join(pnames)
			_btn_upgrade.disabled = true
			_btn_upgrade.text = "前置星辰未点亮"
			_style_upgrade_button(BunnyUI.GOLD if is_ks else BunnyUI.SKY, BunnyUI.GOLD_BRIGHT if is_ks else BunnyUI.SKY_HI)
		else:
			_lbl_req.text = "" if crystals >= cost else ("露珠魔晶不足 (当前 %d / 需要 %d)" % [crystals, cost])
			_btn_upgrade.disabled = crystals < cost
			if is_ks:
				_btn_upgrade.text = "★ 觉醒英雄机制 (消耗 %d 魔晶)" % cost
				_style_upgrade_button(BunnyUI.GOLD, BunnyUI.GOLD_BRIGHT)
			else:
				_btn_upgrade.text = "★ 点亮星辰 (消耗 %d 魔晶)" % cost
				_style_upgrade_button(BunnyUI.SKY, BunnyUI.SKY_HI)

func _process(delta: float) -> void:
	_time += delta

	if _pan_gliding:
		_pan = _pan.lerp(_pan_target, 1.0 - exp(-10.5 * delta))
		if _pan.distance_to(_pan_target) < 0.8:
			_pan = _pan_target
			_pan_gliding = false

	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			_sparks.remove_at(i)
			continue
		s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
		s["vel"] = Vector2(s["vel"]) * 0.91

	for i in range(_shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = _shockwaves[i]
		sw["life"] = float(sw["life"]) - delta
		if float(sw["life"]) <= 0.0:
			_shockwaves.remove_at(i)
			continue
		var frac := 1.0 - float(sw["life"]) / maxf(0.01, float(sw["max_life"]))
		sw["r"] = lerpf(14.0, float(sw["max_r"]), 1.0 - pow(1.0 - frac, 3.0))

	_map_canvas.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f6ebd2"))

func _make_polygon_points(center: Vector2, radius: float, sides: int, angle_offset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(sides):
		var a := angle_offset + float(i) * TAU / float(sides)
		pts.append(center + Vector2.from_angle(a) * radius)
	return pts

func _draw_astrolabe_ring(center: Vector2, radius: float, rot: float, tick_count: int, col: Color) -> void:
	_map_canvas.draw_arc(center, radius, 0.0, TAU, 64, col, 1.5)
	var tick_col := Color(col.r, col.g, col.b, col.a * 1.45)
	for i in range(tick_count):
		var a := rot + float(i) * TAU / float(tick_count)
		var is_major := (i % 4 == 0)
		var r0 := radius - (8.0 if is_major else 4.0)
		var r1 := radius + (6.0 if is_major else 3.0)
		_map_canvas.draw_line(center + Vector2.from_angle(a) * r0, center + Vector2.from_angle(a) * r1, tick_col, 2.0 if is_major else 1.2)
		if is_major:
			var dm := center + Vector2.from_angle(a) * (radius + 11.0)
			var dpts := _make_polygon_points(dm, 4.0, 4, a)
			_map_canvas.draw_colored_polygon(dpts, tick_col)

func _draw_map() -> void:
	var font := ThemeDB.fallback_font
	var sz := MAP_RECT.size
	var origin := sz * 0.5 + _pan

	# 1. Deep Celestial Observatory Sky Gradient Bands
	_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0f1730"))
	_map_canvas.draw_rect(Rect2(0.0, sz.y * 0.30, sz.x, sz.y * 0.42), Color(0.12, 0.19, 0.38, 0.52))
	_map_canvas.draw_rect(Rect2(0.0, sz.y * 0.68, sz.x, sz.y * 0.32), Color(0.16, 0.21, 0.40, 0.48))

	# 2. Multi-Layer Parallax Nebulae
	for nb in _nebulae:
		var np: Vector2 = Vector2(nb["pos"]) + _pan * float(nb["parallax"])
		var r := float(nb["r"])
		var col: Color = nb["col"]
		_map_canvas.draw_circle(np, r, Color(col.r, col.g, col.b, col.a * 0.45))
		_map_canvas.draw_circle(np, r * 0.62, col)

	# 3. Twinkling 3-Layer Parallax Pixel Stars
	for st in _bg_stars:
		var p: Vector2 = Vector2(st["pos"]) + _pan * float(st["parallax"])
		p.x = fposmod(p.x, sz.x)
		p.y = fposmod(p.y, sz.y)
		var a := 0.28 + 0.65 * absf(sin(_time * 1.9 + float(st["phase"])))
		var ss := float(st["sz"])
		var scol: Color = st["col"]
		_map_canvas.draw_rect(Rect2(p.x - ss * 0.5, p.y - ss * 0.5, ss, ss), Color(scol.r, scol.g, scol.b, a))
		if bool(st["twinkle"]) and a > 0.72:
			_map_canvas.draw_line(p - Vector2(ss * 1.8, 0.0), p + Vector2(ss * 1.8, 0.0), Color(scol.r, scol.g, scol.b, a * 0.65), 1.2)
			_map_canvas.draw_line(p - Vector2(0.0, ss * 1.8), p + Vector2(0.0, ss * 1.8), Color(scol.r, scol.g, scol.b, a * 0.65), 1.2)

	# 4. Rotating Pale-Gold Celestial Astrolabe Orbit Rings
	_draw_astrolabe_ring(origin, 154.0, _time * 0.14, 24, Color(0.96, 0.82, 0.46, 0.18))
	_draw_astrolabe_ring(origin, 308.0, -_time * 0.09, 32, Color(0.96, 0.82, 0.46, 0.15))
	_draw_astrolabe_ring(origin, 464.0, _time * 0.06, 40, Color(0.96, 0.82, 0.46, 0.12))
	# Faint cardinal compass lines
	var axis_col := Color(0.96, 0.82, 0.46, 0.10)
	_map_canvas.draw_line(origin + Vector2(-500.0, 0.0), origin + Vector2(500.0, 0.0), axis_col, 1.5)
	_map_canvas.draw_line(origin + Vector2(0.0, -380.0), origin + Vector2(0.0, 460.0), axis_col, 1.5)

	# 5. Branch Compass Titles in World Space
	var branches: Array[Dictionary] = [
		{ "txt": "❖ 时光星轨 · 微风与极霜", "pos": Vector2(0.0, -364.0), "col": Color("#8ce0ff") },
		{ "txt": "❖ 战意星轨 · 旋风与熔岩", "pos": Vector2(365.0, -206.0), "col": Color("#ffb08a") },
		{ "txt": "❖ 财富星轨 · 磁核与圣光", "pos": Vector2(0.0, 488.0), "col": Color("#ffe285") },
		{ "txt": "❖ 星运星轨 · 影刃与天命", "pos": Vector2(-365.0, -206.0), "col": Color("#f5a6d8") },
	]
	for br in branches:
		var bp := origin + Vector2(br["pos"])
		var bcol: Color = br["col"]
		_map_canvas.draw_string(font, bp - Vector2(96.0, 0.0), String(br["txt"]), HORIZONTAL_ALIGNMENT_CENTER, 192.0, 14, bcol)

	# 6. Animated Flowing Starlight Constellation Energy Beams
	for t in GameState.TALENT_DEFS:
		var tid: String = String(t["id"])
		var child_pos := _node_screen_pos(t)
		var child_lv := GameState.get_talent_level(tid)
		var child_ks := bool(t.get("is_keystone", false))
		var child_col: Color = t["color"]
		for pid_v in t["parents"]:
			var pid: String = String(pid_v)
			var pt: Dictionary = GameState.talent_map[pid]
			var parent_pos := _node_screen_pos(pt)
			var parent_lv := GameState.get_talent_level(pid)
			if child_lv > 0 and parent_lv > 0:
				var glow_col := Color(child_col.r, child_col.g, child_col.b, 0.36) if child_ks else Color(1.0, 0.85, 0.38, 0.32)
				var core_col := BunnyUI.GOLD_BRIGHT if child_ks else Color("#ffd466")
				_map_canvas.draw_line(parent_pos, child_pos, glow_col, 11.0 if child_ks else 8.5)
				_map_canvas.draw_line(parent_pos, child_pos, core_col, 4.0 if child_ks else 3.2)
				# Flowing starlight energy packets traveling parent -> child
				for k in range(3):
					var f_t := fposmod(_time * 0.65 + float(k) / 3.0, 1.0)
					var dot_p := parent_pos.lerp(child_pos, f_t)
					_map_canvas.draw_circle(dot_p, 4.2 if child_ks else 3.2, Color(1.0, 0.99, 0.88, 0.95))
			elif parent_lv > 0:
				var unlock_col := Color(0.95, 0.82, 0.42, 0.62) if child_ks else Color(0.55, 0.80, 1.0, 0.56)
				_map_canvas.draw_line(parent_pos, child_pos, unlock_col, 3.4 if child_ks else 2.8)
				var f_t2 := fposmod(_time * 0.45, 1.0)
				var dot_p2 := parent_pos.lerp(child_pos, f_t2)
				_map_canvas.draw_circle(dot_p2, 3.0, Color(unlock_col.r, unlock_col.g, unlock_col.b, 0.90))
			else:
				_map_canvas.draw_line(parent_pos, child_pos, Color(0.32, 0.40, 0.58, 0.38), 2.2)

	# 7. Constellation Nodes (Regular Medallions + Hero Portrait Octagonal Keystones)
	for t in GameState.TALENT_DEFS:
		var tid: String = String(t["id"])
		var p := _node_screen_pos(t)
		# Cull far off-screen nodes
		if p.x < -80.0 or p.x > sz.x + 80.0 or p.y < -80.0 or p.y > sz.y + 80.0:
			continue
		var is_ks := bool(t.get("is_keystone", false))
		if is_ks:
			_draw_keystone_node(font, t, p)
		else:
			_draw_regular_node(font, t, p)

	# 8. Ignition Shockwave Rings & Pixel Sparks
	for sw in _shockwaves:
		var a := clampf(float(sw["life"]) / maxf(0.01, float(sw["max_life"])), 0.0, 1.0)
		var sc: Color = sw["col"]
		_map_canvas.draw_arc(Vector2(sw["pos"]), float(sw["r"]), 0.0, TAU, 36, Color(sc.r, sc.g, sc.b, a * 0.85), 4.5 * a + 1.0)

	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var ss: float = float(s["sz"])
		_map_canvas.draw_rect(Rect2(sp.x - ss * 0.5, sp.y - ss * 0.5, ss, ss), Color(s["col"]))

func _draw_keystone_node(font: Font, t: Dictionary, p: Vector2) -> void:
	var tid: String = String(t["id"])
	var lv := GameState.get_talent_level(tid)
	var unlocked := GameState.is_talent_unlocked(tid)
	var can_up := GameState.can_upgrade_talent(tid)
	var is_sel := (tid == _selected_id)
	var col: Color = t["color"]
	var r := KEYSTONE_RADIUS
	var ks_spotlight := (_active_tab == "keystone")

	# Outer pulsing celestial radiance (affordable, awakened, or keystone tab spotlight)
	if can_up or lv > 0 or ks_spotlight:
		var pulse := sin(_time * 4.6) * 4.5
		var halo_r := r + 10.0 + pulse
		var halo_col := BunnyUI.GOLD_BRIGHT if lv > 0 else col
		_map_canvas.draw_circle(p, halo_r, Color(halo_col.r, halo_col.g, halo_col.b, 0.24 if lv > 0 else 0.20))
		if can_up or ks_spotlight:
			var rot_oct := _make_polygon_points(p, halo_r, 8, _time * 0.55)
			rot_oct.append(rot_oct[0])
			_map_canvas.draw_polyline(rot_oct, Color(1.0, 0.94, 0.66, 0.78), 2.2)

	# Selection diamond bracket
	if is_sel:
		var sel_pts := _make_polygon_points(p, r + 11.0, 8, PI / 8.0)
		sel_pts.append(sel_pts[0])
		_map_canvas.draw_polyline(sel_pts, Color("#fffef8"), 3.6)

	# Ornate Golden Octagonal Star Frame
	var outer_oct := _make_polygon_points(p, r, 8, PI / 8.0)
	var inner_oct := _make_polygon_points(p, r - 4.5, 8, PI / 8.0)
	var rim_col := BunnyUI.GOLD_BRIGHT if lv > 0 else (BunnyUI.GOLD if unlocked else Color("#6e7ba0"))
	var bg_col := Color("#2a1e0e") if lv > 0 else (Color("#1d2b52") if unlocked else Color("#151c33"))
	_map_canvas.draw_colored_polygon(outer_oct, rim_col)
	_map_canvas.draw_colored_polygon(inner_oct, bg_col)
	var closed_outer := PackedVector2Array(outer_oct)
	closed_outer.append(outer_oct[0])
	_map_canvas.draw_polyline(closed_outer, BunnyUI.INK, 2.2)

	# 4 Cardinal Golden Stud Diamonds
	for k in range(4):
		var a := float(k) * PI * 0.5
		var stud_p := p + Vector2.from_angle(a) * (r + 1.0)
		var stud_pts := _make_polygon_points(stud_p, 4.5, 4, 0.0)
		_map_canvas.draw_colored_polygon(stud_pts, BunnyUI.GOLD_BRIGHT if (lv > 0 or unlocked) else Color("#7d8bb0"))

	# Hero Pixel Portrait cropped directly from assets/sprites/heroes_atlas.png!
	var hero_id := String(t.get("hero_id", ""))
	if _heroes_atlas != null and GameState.HERO_DEFS.has(hero_id):
		var hdef: Dictionary = GameState.HERO_DEFS[hero_id]
		var h_idx := int(hdef["idx"])
		var src := Rect2(float(h_idx) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE)
		var portrait_sz := 50.0
		var dst := Rect2(p.x - portrait_sz * 0.5, p.y - portrait_sz * 0.5 - 1.0, portrait_sz, portrait_sz)
		var tint := Color.WHITE if (lv > 0 or unlocked) else Color(0.55, 0.64, 0.84, 0.78)
		_map_canvas.draw_texture_rect_region(_heroes_atlas, dst, src, tint)

	# Top Star Crown Emblem
	var crown_col := BunnyUI.GOLD_BRIGHT if lv > 0 else (col if unlocked else Color("#8391b5"))
	_map_canvas.draw_string(font, Vector2(p.x - 12.0, p.y - r + 2.0), "★", HORIZONTAL_ALIGNMENT_CENTER, 24.0, 15, crown_col)

	# Status Pill Below Octagon
	var pill_w := 56.0
	var pill_rect := Rect2(p.x - pill_w * 0.5, p.y + r - 8.0, pill_w, 18.0)
	var pill_bg := BunnyUI.GOLD if lv > 0 else Color("#18213d")
	var pill_txt := "已觉醒" if lv > 0 else "★觉醒"
	var pill_txt_col := BunnyUI.INK if lv > 0 else (BunnyUI.GOLD_BRIGHT if unlocked else Color("#9ba8cc"))
	_map_canvas.draw_rect(pill_rect, pill_bg)
	_map_canvas.draw_rect(pill_rect, rim_col, false, 2.0)
	_map_canvas.draw_string(font, Vector2(p.x - pill_w * 0.5, p.y + r + 6.0), pill_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 11, pill_txt_col)

	# Keystone Name Label
	var name_col := BunnyUI.GOLD_BRIGHT if (lv > 0 or unlocked) else Color("#8f9ec4")
	_map_canvas.draw_string(font, Vector2(p.x - 58.0, p.y + r + 25.0), String(t["name"]), HORIZONTAL_ALIGNMENT_CENTER, 116.0, 13, name_col)

func _draw_regular_node(font: Font, t: Dictionary, p: Vector2) -> void:
	var tid: String = String(t["id"])
	var lv := GameState.get_talent_level(tid)
	var max_lv := int(t["max"])
	var unlocked := GameState.is_talent_unlocked(tid)
	var can_up := GameState.can_upgrade_talent(tid)
	var is_sel := (tid == _selected_id)
	var col: Color = t["color"]
	var r := NODE_RADIUS

	if can_up:
		var pr := r + 5.5 + sin(_time * 5.2) * 3.5
		_map_canvas.draw_circle(p, pr, Color(col.r, col.g, col.b, 0.28))
		_map_canvas.draw_arc(p, pr, 0.0, TAU, 24, Color("#fff5b8"), 2.2)

	if is_sel:
		_map_canvas.draw_arc(p, r + 8.5, 0.0, TAU, 28, Color("#fffef8"), 3.2)

	var fill := col if lv > 0 else (Color("#273861") if unlocked else Color("#182038"))
	var ring := Color("#fff5c0") if lv >= max_lv else (col if unlocked else Color("#4a577a"))
	_map_canvas.draw_circle(p, r, fill)
	_map_canvas.draw_arc(p, r, 0.0, TAU, 24, ring, 3.2)

	# Center glyph
	var icon_col := Color("#2b1c12") if lv > 0 else (Color("#e6f0ff") if unlocked else Color("#6e7a9c"))
	_map_canvas.draw_string(font, p + Vector2(-14.0, 7.0), String(t["icon"]), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 20, icon_col)

	# Level pill below node
	var lv_txt := "%d/%d" % [lv, max_lv]
	var pill_rect := Rect2(p.x - 20.0, p.y + r - 7.0, 40.0, 16.0)
	_map_canvas.draw_rect(pill_rect, Color("#131a30"))
	_map_canvas.draw_rect(pill_rect, ring, false, 1.8)
	_map_canvas.draw_string(font, Vector2(p.x - 20.0, p.y + r + 5.0), lv_txt, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 11, Color("#fff8dc"))

	# Node name
	var name_col := Color("#fff9e3") if unlocked else Color("#7d8bb0")
	_map_canvas.draw_string(font, Vector2(p.x - 50.0, p.y + r + 23.0), String(t["name"]), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 12, name_col)
