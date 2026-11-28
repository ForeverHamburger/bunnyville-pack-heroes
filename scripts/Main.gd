extends Node

## Root scene switcher connecting Step 2 (Sunlit Meadow Battle) and Step 3 (Holo Pack Opener).

var _current: Node = null

func _ready() -> void:
	_show_battle()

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

	# Add quick Pack Shop button to Battle summary popup cleanly
	var packs_btn := Button.new()
	packs_btn.text = "去撕卡包! 🃏"
	packs_btn.custom_minimum_size = Vector2(0, 32)
	packs_btn.add_theme_font_size_override("font_size", 10)
	packs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_show_packs()
	)
	if arena._summary_panel != null and arena._summary_panel.get_child_count() > 0:
		arena._summary_panel.get_child(0).add_child(packs_btn)

func _show_packs() -> void:
	_clear_current()
	var opener := PackOpener.new()
	opener.name = "PackOpener"
	opener.request_battle.connect(_show_battle)
	add_child(opener)
	_current = opener
