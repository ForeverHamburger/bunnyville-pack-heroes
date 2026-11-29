extends Node

## Complete HD (540x960) Main Shell for Bunnyville Pack Heroes!
## Persistent Top Resource Bar (Gold, Crystals, Run#, Sound, +500G Demo Boost, Reset)
## + Persistent Cozy Wooden 4-Tab Bottom Nav (Meadow / Packs / Talents / Codex) with live badges!

const BunnyUI := preload("res://scripts/ui/BunnyUI.gd")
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
	BunnyUI.preload_all_vfx()
	_build_persistent_chrome()
	GameState.state_changed.connect(_refresh_chrome)
	_switch_to("hub")
	_refresh_chrome()

func _make_small_btn(txt: String, bg: Color, hover_bg: Color, col: Color = Color("#fffef8")) -> Button:
	var b := BunnyUI.make_button(txt, bg, hover_bg, 13, col, true)
	var n := BunnyUI.make_panel_box(bg, BunnyUI.INK, 2, 4, 8, false)
	n.content_margin_left = 6; n.content_margin_right = 6; n.content_margin_top = 2; n.content_margin_bottom = 4
	var h := BunnyUI.make_panel_box(hover_bg, BunnyUI.INK, 2, 4, 8, false)
	h.content_margin_left = 6; h.content_margin_right = 6; h.content_margin_top = 2; h.content_margin_bottom = 4
	var p := BunnyUI.make_panel_box(bg.darkened(0.08), BunnyUI.INK, 2, 2, 8, false)
	p.content_margin_left = 6; p.content_margin_right = 6; p.content_margin_top = 4; p.content_margin_bottom = 2
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", n)
	return b

func _build_persistent_chrome() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 20
	add_child(_ui_layer)

	# ==========================================================================
	# TOP RESOURCE BAR (y: 8..88) — Carved Parchment & Gold Rivet Crest
	# ==========================================================================
	_top_bar = Panel.new()
	_top_bar.position = Vector2(10, 6)
	_top_bar.size = Vector2(520, 82)
	_top_bar.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, false))
	_ui_layer.add_child(_top_bar)
	BunnyUI.add_corner_rivets(_top_bar, BunnyUI.GOLD, 6.0, 4.0)

	# Row 1: Gold & Crystals & Run Count
	var gold_pill := Panel.new()
	gold_pill.position = Vector2(14, 8)
	gold_pill.size = Vector2(154, 32)
	gold_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#fff0c2"), Color("#c98a1c"), 9))
	_top_bar.add_child(gold_pill)
	_lbl_gold = BunnyUI.make_label("● 50 金币", 15, Color("#7a4a00"))
	_lbl_gold.position = Vector2(10, 4)
	_lbl_gold.size = Vector2(134, 24)
	gold_pill.add_child(_lbl_gold)

	var crys_pill := Panel.new()
	crys_pill.position = Vector2(176, 8)
	crys_pill.size = Vector2(148, 32)
	crys_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#dff3ff"), Color("#3b95d6"), 9))
	_top_bar.add_child(crys_pill)
	_lbl_crystal = BunnyUI.make_label("◆ 5 魔晶", 15, Color("#175c8c"))
	_lbl_crystal.position = Vector2(10, 4)
	_lbl_crystal.size = Vector2(128, 24)
	crys_pill.add_child(_lbl_crystal)

	var run_pill := Panel.new()
	run_pill.position = Vector2(332, 8)
	run_pill.size = Vector2(174, 32)
	run_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(BunnyUI.PARCHMENT_DEEP, Color("#c7a875"), 9))
	_top_bar.add_child(run_pill)
	_lbl_run = BunnyUI.make_label("已完成 0 局", 14, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_run.position = Vector2(6, 5)
	_lbl_run.size = Vector2(162, 22)
	run_pill.add_child(_lbl_run)

	# Row 2: Sound Toggle + Demo Boost + Reset
	_btn_sound = _make_small_btn("音效: 开", Color("#59a34c"), Color("#6ebb5f"))
	_btn_sound.position = Vector2(14, 44)
	_btn_sound.size = Vector2(110, 30)
	_btn_sound.pressed.connect(func() -> void:
		GameState.save_data["sound_enabled"] = not bool(GameState.save_data.get("sound_enabled", true))
		GameState.save_game()
		AudioManager.play_click()
	)
	_top_bar.add_child(_btn_sound)

	var btn_boost := _make_small_btn("❖ 试玩补给 (+500G / +60魔晶)", BunnyUI.GOLD, Color("#f7be45"))
	btn_boost.position = Vector2(132, 44)
	btn_boost.size = Vector2(286, 30)
	btn_boost.pressed.connect(func() -> void:
		GameState.grant_demo_boost()
		AudioManager.play_mimic()
	)
	_top_bar.add_child(btn_boost)

	var btn_reset := _make_small_btn("重置", BunnyUI.CORAL, BunnyUI.CORAL_HI)
	btn_reset.position = Vector2(426, 44)
	btn_reset.size = Vector2(80, 30)
	btn_reset.pressed.connect(func() -> void:
		GameState.reset_save()
		AudioManager.play_click()
	)
	_top_bar.add_child(btn_reset)

	# ==========================================================================
	# BOTTOM 4-TAB NAVIGATION BAR (y: 872..954) — Carved Oak & Gold Planks
	# ==========================================================================
	_bottom_nav = Panel.new()
	_bottom_nav.position = Vector2(10, 872)
	_bottom_nav.size = Vector2(520, 82)
	_bottom_nav.add_theme_stylebox_override("panel", BunnyUI.make_wood_panel(16))
	_ui_layer.add_child(_bottom_nav)
	BunnyUI.add_corner_rivets(_bottom_nav, BunnyUI.GOLD_BRIGHT, 6.0, 4.0)

	var tabs := [
		{ "id": "hub", "label": "▶ 冒险" },
		{ "id": "packs", "label": "❖ 卡包" },
		{ "id": "talents", "label": "★ 星盘" },
		{ "id": "codex", "label": "♥ 伙伴" },
	]
	for i in range(tabs.size()):
		var t: Dictionary = tabs[i]
		var tid: String = t["id"]
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.position = Vector2(12 + i * 125, 10)
		btn.size = Vector2(119, 60)
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_switch_to(tid)
		)
		_bottom_nav.add_child(btn)
		_tab_buttons[tid] = btn

		var dot := Panel.new()
		dot.position = Vector2(95, 4)
		dot.size = Vector2(18, 18)
		dot.visible = false
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color("#ff5252"), Color("#fffef8"), 9))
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
		var bg := Color("#fff3c2") if active else Color("#a17045")
		var hbg := Color("#fff8db") if active else Color("#b58152")
		var fcol := BunnyUI.INK if active else Color("#fff9ea")
		var bcol := BunnyUI.GOLD_DEEP if active else BunnyUI.INK
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(k, fcol)
		var n := BunnyUI.make_panel_box(bg, bcol, 3, 6 if active else 5, 11, active)
		var h := BunnyUI.make_panel_box(hbg, bcol, 3, 6 if active else 5, 11, active)
		var p := BunnyUI.make_panel_box(bg.darkened(0.06), bcol, 3, 2, 11, false)
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("pressed", p)
		btn.add_theme_stylebox_override("focus", n)

	_tab_badges["packs"].visible = GameState.can_afford_any_pack()
	_tab_badges["talents"].visible = GameState.can_afford_any_talent()
