extends Node

## Headless CI Verification Gate (run via: godot4 --headless --path . res://tests/HeadlessCI.tscn)
## Runs with full Godot project autoloads (GameFeel) exactly matching runtime & WebGL.

func _ready() -> void:
	call_deferred("_run_checks")

func _fail(msg: String) -> void:
	printerr("[CI FAIL] ", msg)
	get_tree().quit(1)

func _run_checks() -> void:
	# 1. Verify Visual Bible display & pixel settings
	var vw: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var vh: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	var tf: int = ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")
	if vw != 480 or vh != 270 or tf != 0:
		_fail("Viewport/Filter mismatch: %dx%d filter=%d" % [vw, vh, tf])
		return

	# 2. Load & mount Main scene
	var packed: PackedScene = load("res://scenes/Main.tscn")
	if packed == null:
		_fail("Failed to load res://scenes/Main.tscn")
		return
	var world: TownWorld = packed.instantiate() as TownWorld
	if world == null:
		_fail("Main.tscn root is not TownWorld")
		return
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	if world.player == null or world.hud == null:
		_fail("Player or HUD failed to initialize")
		return

	# 3. Verify all 3 lighting modes switch cleanly
	for mode_idx in [0, 1, 2, 0]:
		world.set_lighting_mode(mode_idx)
		await get_tree().process_frame

	# 4. Verify tiered hit-stop activates AND strictly recovers Engine.time_scale to 1.0!
	GameFeel.feedback("crit", Vector2(700, 220), 34)
	if Engine.time_scale >= 0.99:
		_fail("Hit-stop failed to slow Engine.time_scale")
		return

	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 140:
		await get_tree().process_frame

	if not is_equal_approx(Engine.time_scale, 1.0):
		_fail("CRITICAL: Engine.time_scale did NOT recover to 1.0! Got: %f" % Engine.time_scale)
		return

	# 5. Exercise player scripted attack in Moonlit Forest clearing
	world.qa_move_player(Vector2(698, 214), Vector2.RIGHT)
	await get_tree().process_frame
	await get_tree().process_frame

	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 160:
		await get_tree().process_frame
	if not is_equal_approx(Engine.time_scale, 1.0):
		_fail("Post-attack Engine.time_scale stuck at %f" % Engine.time_scale)
		return

	print("[CI PASS] All Visual Bible viewport, scene, lighting, combat & hit-stop recovery checks passed (time_scale=1.0).")
	get_tree().quit(0)
