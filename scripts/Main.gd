extends Node

## Complete HD (540x960) Main Shell for Bunnyville Pack Heroes!
## Persistent Top Resource Bar (Gold, Crystals, Run#, Sound, +500G Demo Boost, Reset)
## + Persistent Cozy Wooden 4-Tab Bottom Nav (Meadow / Packs / Talents / Codex) with live badges!

const HubSceneScript := preload("res://scripts/ui/HubScene.gd")
const BattleArenaScript := preload("res://scripts/battle/BattleArena.gd")
const PackOpenerScript := preload("res://scripts/packs/PackOpener.gd")
const TalentTreeScript := preload("res://scripts/talents/TalentTree.gd")
const HeroCodexScript := preload("res://scripts/ui/HeroCodex.gd")

var _current_view: Node = null
var _current_tab: String = ""
var _pack_modal_active: bool = false

var _ui_layer: CanvasLayer
var _top_bar: Panel
var _lbl_gold: Label
var _lbl_crystal: Label
var _lbl_run: Label
var _btn_sound: Button

var _bottom_nav: Panel
var _tab_buttons: Dictionary = {}
var _tab_badges: Dictionary = {}

func _ready() -> void:
	_build_persistent_chrome()
	GameState.state_changed.connect(_refresh_chrome)
	_switch_to("hub")
	_refresh_chrome()

func _make_style(bg: Color, border: Color, bw: int = 3, radius: int = 10, px: int = 8, py: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb

func _make_label(txt: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _make_small_btn(txt: String, bg: Color, hover_bg: Color, col: Color = Color("#fffef8")) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	var n := _make_style(bg, Color("#3d261c"), 2, 8, 6, 4)
	var h := _make_style(hover_bg, Color("#3d261c"), 2, 8, 6, 4)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	return b

func _build_persistent_chrome() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 20
	add_child(_ui_layer)

	# ==========================================================================
	# TOP RESOURCE BAR (y: 8..88)
	# ==========================================================================
	_top_bar = Panel.new()
	_top_bar.position = Vector2(10, 8)
	_top_bar.size = Vector2(520, 78)
	_top_bar.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 3, 14, 0, 0))
	_ui_layer.add_child(_top_bar)

	# Row 1: Gold & Crystals & Run Count
	var gold_pill := Panel.new()
	gold_pill.position = Vector2(10, 8)
	gold_pill.size = Vector2(150, 32)
	gold_pill.add_theme_stylebox_override("panel", _make_style(Color("#fff0c2"), Color("#c98a1c"), 2, 8, 0, 0))
	_top_bar.add_child(gold_pill)
	_lbl_gold = _make_label("● 50 金币", 16, Color("#7a4a00"))
	_lbl_gold.position = Vector2(10, 4)
	_lbl_gold.size = Vector2(130, 24)
	gold_pill.add_child(_lbl_gold)

	var crys_pill := Panel.new()
	crys_pill.position = Vector2(168, 8)
	crys_pill.size = Vector2(142, 32)
	crys_pill.add_theme_stylebox_override("panel", _make_style(Color("#e0f4ff"), Color("#3b95d6"), 2, 8, 0, 0))
	_top_bar.add_child(crys_pill)
	_lbl_crystal = _make_label("◆ 5 魔晶", 16, Color("#175c8c"))
	_lbl_crystal.position = Vector2(10, 4)
	_lbl_crystal.size = Vector2(122, 24)
	crys_pill.add_child(_lbl_crystal)

	_lbl_run = _make_label("第 0 局", 14, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_run.position = Vector2(320, 12)
	_lbl_run.size = Vector2(188, 22)
	_top_bar.add_child(_lbl_run)

	# Row 2: Sound Toggle + Demo Boost + Reset
	_btn_sound = _make_small_btn("音效: 开", Color("#739c58"), Color("#86b368"))
	_btn_sound.position = Vector2(10, 44)
	_btn_sound.size = Vector2(114, 28)
	_btn_sound.pressed.connect(func() -> void:
		GameState.save_data["sound_enabled"] = not bool(GameState.save_data.get("sound_enabled", true))
		GameState.save_game()
		AudioManager.play_click()
	)
	_top_bar.add_child(_btn_sound)

	var btn_boost := _make_small_btn("❖ 试玩补给 (+500G / +60魔晶)", Color("#e59d23"), Color("#f2ad35"))
	btn_boost.position = Vector2(132, 44)
	btn_boost.size = Vector2(288, 28)
	btn_boost.pressed.connect(func() -> void:
		GameState.grant_demo_boost()
		AudioManager.play_mimic()
	)
	_top_bar.add_child(btn_boost)

	var btn_reset := _make_small_btn("重置", Color("#b86b5c"), Color("#cc7b6c"))
	btn_reset.position = Vector2(428, 44)
	btn_reset.size = Vector2(82, 28)
	btn_reset.pressed.connect(func() -> void:
		GameState.reset_save()
		AudioManager.play_click()
	)
	_top_bar.add_child(btn_reset)

	# ==========================================================================
	# BOTTOM 4-TAB NAVIGATION BAR (y: 874..952)
	# ==========================================================================
	_bottom_nav = Panel.new()
	_bottom_nav.position = Vector2(10, 874)
	_bottom_nav.size = Vector2(520, 78)
	_bottom_nav.add_theme_stylebox_override("panel", _make_style(Color("#7d5434"), Color("#3d261c"), 4, 16, 0, 0))
	_ui_layer.add_child(_bottom_nav)

	var tabs := [
		{ "id": "hub", "label": "▶ 草地" },
		{ "id": "packs", "label": "❖ 卡包" },
		{ "id": "talents", "label": "★ 星盘" },
		{ "id": "codex", "label": "♥ 伙伴" },
	]
	for i in range(tabs.size()):
		var t: Dictionary = tabs[i]
		var tid: String = t["id"]
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.position = Vector2(10 + i * 126, 9)
		btn.size = Vector2(120, 60)
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_switch_to(tid)
		)
		_bottom_nav.add_child(btn)
		_tab_buttons[tid] = btn

		# Notification badge dot
		var dot := Panel.new()
		dot.position = Vector2(96, 4)
		dot.size = Vector2(18, 18)
		dot.visible = false
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", _make_style(Color("#ff5252"), Color("#fffef8"), 2, 9, 0, 0))
		btn.add_child(dot)
		_tab_badges[tid] = dot

func _switch_to(target: String) -> void:
	if _current_view != null:
		_current_view.queue_free()
		_current_view = null

	_current_tab = target
	_pack_modal_active = false

	match target:
		"hub":
			var v: HubScene = HubSceneScript.new()
			v.request_battle.connect(func() -> void: _switch_to("battle"))
			v.request_packs.connect(func() -> void: _switch_to("packs"))
			v.request_talents.connect(func() -> void: _switch_to("talents"))
			_current_view = v
		"battle":
			var b: BattleArena = BattleArenaScript.new()
			b.request_packs.connect(func() -> void: _switch_to("packs"))
			b.request_talents.connect(func() -> void: _switch_to("talents"))
			b.request_hub.connect(func() -> void: _switch_to("hub"))
			_current_view = b
		"packs":
			var p: PackOpener = PackOpenerScript.new()
			p.modal_active_changed.connect(func(active: bool) -> void:
				_pack_modal_active = active
				_update_chrome_visibility()
			)
			p.request_battle.connect(func() -> void: _switch_to("battle"))
			_current_view = p
		"talents":
			var t: TalentTree = TalentTreeScript.new()
			_current_view = t
		"codex":
			var c: HeroCodex = HeroCodexScript.new()
			c.request_packs.connect(func() -> void: _switch_to("packs"))
			_current_view = c

	if _current_view != null:
		add_child(_current_view)
	AudioManager.play_bgm("battle" if target == "battle" else "hub")
	_update_chrome_visibility()
	_refresh_chrome()

func _update_chrome_visibility() -> void:
	var in_battle := (_current_tab == "battle")
	_top_bar.visible = not in_battle
	_bottom_nav.visible = (not in_battle) and (not _pack_modal_active)

func _refresh_chrome() -> void:
	if not is_node_ready():
		return
	var gold := int(GameState.save_data.get("gold", 0))
	var crys := int(GameState.save_data.get("crystals", 0))
	var runs := int(GameState.save_data.get("run_count", 0))
	var snd := bool(GameState.save_data.get("sound_enabled", true))

	_lbl_gold.text = "● %d 金币" % gold
	_lbl_crystal.text = "◆ %d 魔晶" % crys
	_lbl_run.text = "已完成 %d 局" % runs
	_btn_sound.text = "音效: 开" if snd else "音效: 关"

	for tid in _tab_buttons.keys():
		var active: bool = (tid == _current_tab)
		var btn: Button = _tab_buttons[tid]
		var bg := Color("#fff5cf") if active else Color("#a6764c")
		var hbg := Color("#fff9e3") if active else Color("#ba8759")
		var fcol := Color("#3d261c") if active else Color("#fff9ea")
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(k, fcol)
		var n := _make_style(bg, Color("#3d261c"), 3, 12, 4, 4)
		var h := _make_style(hbg, Color("#3d261c"), 3, 12, 4, 4)
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("pressed", h)
		btn.add_theme_stylebox_override("focus", n)

	_tab_badges["packs"].visible = GameState.can_afford_any_pack()
	_tab_badges["talents"].visible = GameState.can_afford_any_talent()
