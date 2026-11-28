extends Node

## Root scene switcher with persistent cozy oak bottom navigation bar:
## Switch seamlessly between Step 2 (Sunlit Meadow Battle) and Step 3 (3D Holo Pack Opener) + Demo Boost.

var _current: Node = null
var _nav_layer: CanvasLayer
var _btn_battle: Button
var _btn_packs: Button

func _ready() -> void:
	_build_bottom_nav()
	_show_battle()

func _make_nav_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	return sb

func _build_bottom_nav() -> void:
	_nav_layer = CanvasLayer.new()
	_nav_layer.layer = 20
	add_child(_nav_layer)

	var bar := PanelContainer.new()
	bar.position = Vector2(0, 444)
	bar.size = Vector2(270, 36)
	bar.add_theme_stylebox_override("panel", _make_nav_style(Color("#6e452b"), Color("#3d261c")))
	_nav_layer.add_child(bar)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	bar.add_child(hb)

	_btn_battle = Button.new()
	_btn_battle.text = "⚔ 草地爽刷"
	_btn_battle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_battle.add_theme_font_size_override("font_size", 10)
	_btn_battle.add_theme_color_override("font_color", Color("#3d261c"))
	_btn_battle.pressed.connect(func() -> void:
		AudioManager.play_click()
		_show_battle()
	)
	hb.add_child(_btn_battle)

	_btn_packs = Button.new()
	_btn_packs.text = "✦ 全息卡包"
	_btn_packs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_packs.add_theme_font_size_override("font_size", 10)
	_btn_packs.add_theme_color_override("font_color", Color("#3d261c"))
	_btn_packs.add_theme_color_override("font_hover_color", Color("#3d261c"))
	_btn_packs.add_theme_color_override("font_pressed_color", Color("#3d261c"))
	_btn_packs.add_theme_color_override("font_focus_color", Color("#3d261c"))
	_btn_packs.pressed.connect(func() -> void:
		AudioManager.play_click()
		_show_packs()
	)
	hb.add_child(_btn_packs)

	_btn_battle.add_theme_color_override("font_hover_color", Color("#3d261c"))
	_btn_battle.add_theme_color_override("font_pressed_color", Color("#3d261c"))
	_btn_battle.add_theme_color_override("font_focus_color", Color("#3d261c"))

	var btn_boost := Button.new()
	btn_boost.text = "+500G"
	btn_boost.custom_minimum_size = Vector2(56, 0)
	btn_boost.add_theme_font_size_override("font_size", 10)
	btn_boost.add_theme_color_override("font_color", Color("#fffdf5"))
	var boost_sb := _make_nav_style(Color("#e89c1c"), Color("#3d261c"))
	btn_boost.add_theme_stylebox_override("normal", boost_sb)
	btn_boost.add_theme_stylebox_override("hover", _make_nav_style(Color("#f5b133"), Color("#3d261c")))
	btn_boost.add_theme_stylebox_override("pressed", boost_sb)
	btn_boost.add_theme_stylebox_override("focus", boost_sb)
	btn_boost.pressed.connect(func() -> void:
		GameState.save_data["gold"] = int(GameState.save_data["gold"]) + 500
		GameState.save_data["crystals"] = int(GameState.save_data["crystals"]) + 50
		GameState.save_game()
		AudioManager.play_crystal()
		if _current is PackOpener:
			(_current as PackOpener)._refresh_ui()
	)
	hb.add_child(btn_boost)

func _highlight_tab(mode: String) -> void:
	var active_sb := _make_nav_style(Color("#fff8e6"), Color("#5cb85c"))
	var idle_sb := _make_nav_style(Color("#e6d5b5"), Color("#8c583a"))
	for state in ["normal", "hover", "pressed", "focus"]:
		_btn_battle.add_theme_stylebox_override(state, active_sb if mode == "battle" else idle_sb)
		_btn_packs.add_theme_stylebox_override(state, active_sb if mode == "packs" else idle_sb)

func _clear_current() -> void:
	if _current != null and is_instance_valid(_current):
		_current.queue_free()
		_current = null

func _show_battle() -> void:
	_clear_current()
	var arena := BattleArena.new()
	arena.name = "BattleArena"
	add_child(arena)
	_current = arena
	_highlight_tab("battle")

func _show_packs() -> void:
	_clear_current()
	var opener := PackOpener.new()
	opener.name = "PackOpener"
	opener.request_battle.connect(_show_battle)
	add_child(opener)
	_current = opener
	_highlight_tab("packs")
