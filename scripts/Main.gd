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

var _vfx_warm_tick: int = 0

func _ready() -> void:
	_build_persistent_chrome()
	GameState.state_changed.connect(_refresh_chrome)
	_switch_to("hub")
	_refresh_chrome()

func _process(_delta: float) -> void:
	_vfx_warm_tick += 1
	if _vfx_warm_tick < 8 or (_vfx_warm_tick % 5) != 0:
		return
	if not BunnyUI.preload_one_vfx():
		set_process(false)

func _make_small_btn(txt: String, bg: Color, hover_bg: Color, col: Color = Color("#fffef8")) -> Button:
	var b := BunnyUI.make_button(txt, bg, hover_bg, 12, col, true)
	var prefix := BunnyUI._color_to_btn_prefix(bg)
	b.add_theme_stylebox_override("normal", BunnyUI.make_v4_box(prefix + "_normal", Color.WHITE, Vector4(6, 3, 6, 5)))
	b.add_theme_stylebox_override("hover", BunnyUI.make_v4_box(prefix + "_hover", Color.WHITE, Vector4(6, 3, 6, 5)))
	b.add_theme_stylebox_override("pressed", BunnyUI.make_v4_box(prefix + "_pressed", Color.WHITE, Vector4(6, 5, 6, 3)))
	b.add_theme_stylebox_override("focus", BunnyUI.make_v4_box(prefix + "_normal", Color.WHITE, Vector4(6, 3, 6, 5)))
	return b

func _build_persistent_chrome() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 20
	add_child(_ui_layer)

	# ==========================================================================
	# TOP RESOURCE BAR (y: 6..88) — V4 Dark Wood & Gold Rivet HUD
	# ==========================================================================
	_top_bar = Panel.new()
	_top_bar.position = Vector2(10, 6)
	_top_bar.size = Vector2(520, 82)
	_top_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_top_bar.add_theme_stylebox_override("panel", BunnyUI.make_hud_panel())
	_ui_layer.add_child(_top_bar)

	# Row 1: Gold & Crystals & Run Count in dark recessed capsules with V4 24x24 Pixel Icons!
	var gold_pill := Panel.new()
	gold_pill.position = Vector2(12, 9)
	gold_pill.size = Vector2(160, 28)
	gold_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gold_pill.add_theme_stylebox_override("panel", BunnyUI.make_dark_pill())
	_top_bar.add_child(gold_pill)
	var ico_gold := BunnyUI.make_v4_icon("coin", 24.0)
	ico_gold.position = Vector2(4, 2)
	gold_pill.add_child(ico_gold)
	_lbl_gold = BunnyUI.make_label("50 金币", 14, Color("#ffe88a"), HORIZONTAL_ALIGNMENT_LEFT, 2, BunnyUI.INK)
	_lbl_gold.position = Vector2(32, 4)
	_lbl_gold.size = Vector2(122, 20)
	gold_pill.add_child(_lbl_gold)

	var crys_pill := Panel.new()
	crys_pill.position = Vector2(178, 9)
	crys_pill.size = Vector2(154, 28)
	crys_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crys_pill.add_theme_stylebox_override("panel", BunnyUI.make_dark_pill())
	_top_bar.add_child(crys_pill)
	var ico_crys := BunnyUI.make_v4_icon("crystal", 24.0)
	ico_crys.position = Vector2(4, 2)
	crys_pill.add_child(ico_crys)
	_lbl_crystal = BunnyUI.make_label("5 魔晶", 14, Color("#8ce4ff"), HORIZONTAL_ALIGNMENT_LEFT, 2, BunnyUI.INK)
	_lbl_crystal.position = Vector2(32, 4)
	_lbl_crystal.size = Vector2(116, 20)
	crys_pill.add_child(_lbl_crystal)

	var run_pill := Panel.new()
	run_pill.position = Vector2(338, 9)
	run_pill.size = Vector2(170, 28)
	run_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	run_pill.add_theme_stylebox_override("panel", BunnyUI.make_dark_well())
	_top_bar.add_child(run_pill)
	_lbl_run = BunnyUI.make_label("已完成 0 局", 13, Color("#f7ebd0"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	_lbl_run.position = Vector2(6, 5)
	_lbl_run.size = Vector2(158, 18)
	run_pill.add_child(_lbl_run)

	# Row 2: Sound Toggle + Demo Boost + Reset
	_btn_sound = _make_small_btn("   音效:开", BunnyUI.EMERALD, BunnyUI.EMERALD_HI)
	_btn_sound.position = Vector2(12, 43)
	_btn_sound.size = Vector2(114, 30)
	var ico_snd := BunnyUI.make_v4_icon("sound_on", 16.0)
	ico_snd.position = Vector2(10, 6)
	_btn_sound.add_child(ico_snd)
	_btn_sound.pressed.connect(func() -> void:
		GameState.save_data["sound_enabled"] = not bool(GameState.save_data.get("sound_enabled", true))
		GameState.save_game()
		AudioManager.play_click()
	)
	_top_bar.add_child(_btn_sound)

	var btn_boost := _make_small_btn("   试玩补给 (+500G/+60晶)", BunnyUI.GOLD, Color("#f7be45"))
	btn_boost.position = Vector2(132, 43)
	btn_boost.size = Vector2(286, 30)
	var ico_gift := BunnyUI.make_v4_icon("gift", 16.0)
	ico_gift.position = Vector2(12, 6)
	btn_boost.add_child(ico_gift)
	btn_boost.pressed.connect(func() -> void:
		GameState.grant_demo_boost()
		AudioManager.play_mimic()
	)
	_top_bar.add_child(btn_boost)

	var btn_reset := _make_small_btn("重置", BunnyUI.CORAL, BunnyUI.CORAL_HI)
	btn_reset.position = Vector2(424, 43)
	btn_reset.size = Vector2(84, 30)
	btn_reset.pressed.connect(func() -> void:
		GameState.reset_save()
		AudioManager.play_click()
	)
	_top_bar.add_child(btn_reset)

	# ==========================================================================
	# BOTTOM 4-TAB NAVIGATION BAR (y: 872..954) — V4 Dark Oak & Gold Tabs
	# ==========================================================================
	_bottom_nav = Panel.new()
	_bottom_nav.position = Vector2(10, 872)
	_bottom_nav.size = Vector2(520, 82)
	_bottom_nav.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bottom_nav.add_theme_stylebox_override("panel", BunnyUI.make_wood_panel(16))
	_ui_layer.add_child(_bottom_nav)

	var tabs := [
		{ "id": "hub", "label": "冒险", "icon": "sword" },
		{ "id": "packs", "label": "卡包", "icon": "card_pack" },
		{ "id": "talents", "label": "星盘", "icon": "star" },
		{ "id": "codex", "label": "伙伴", "icon": "heart" },
	]
	for i in range(tabs.size()):
		var t: Dictionary = tabs[i]
		var tid: String = t["id"]
		var btn := Button.new()
		btn.text = "    " + String(t["label"])
		btn.position = Vector2(12 + i * 125, 11)
		btn.size = Vector2(119, 60)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_switch_to(tid)
		)
		_bottom_nav.add_child(btn)
		_tab_buttons[tid] = btn

		var t_ico := BunnyUI.make_v4_icon(String(t["icon"]), 24.0)
		t_ico.position = Vector2(14, 17)
		btn.add_child(t_ico)

		var dot := ColorRect.new()
		dot.position = Vector2(99, 5)
		dot.size = Vector2(12, 12)
		dot.color = Color("#ff4757")
		dot.visible = false
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot_in := ColorRect.new()
		dot_in.position = Vector2(3, 3)
		dot_in.size = Vector2(6, 6)
		dot_in.color = Color("#fff3a0")
		dot_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_child(dot_in)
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

	_lbl_gold.text = "%d 金币" % gold
	_lbl_crystal.text = "%d 魔晶" % crys
	_lbl_run.text = "已完成 %d 局" % runs
	_btn_sound.text = "  音效:开" if snd else "  音效:关"

	for tid in _tab_buttons.keys():
		var active: bool = (tid == _current_tab)
		var btn: Button = _tab_buttons[tid]
		var fcol := BunnyUI.INK if active else Color("#fff9ea")
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(k, fcol)
		if active:
			btn.add_theme_constant_override("outline_size", 0)
		else:
			btn.add_theme_color_override("font_outline_color", BunnyUI.INK)
			btn.add_theme_constant_override("outline_size", 2)
		var pidx := BunnyUI.P_TAB_ACTIVE if active else BunnyUI.P_WOOD_BTN
		var n := BunnyUI.make_9slice(pidx, 15.0, 8.0, 8.0, 4.0, 8.0, Color.WHITE)
		var h := BunnyUI.make_9slice(pidx, 15.0, 8.0, 8.0, 4.0, 8.0, Color(1.07, 1.07, 1.03, 1.0))
		var p := BunnyUI.make_9slice(pidx, 15.0, 8.0, 8.0, 7.0, 5.0, Color(0.92, 0.92, 0.92, 1.0))
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("pressed", p)
		btn.add_theme_stylebox_override("focus", n)

	_tab_badges["packs"].visible = GameState.can_afford_any_pack()
	_tab_badges["talents"].visible = GameState.can_afford_any_talent()
