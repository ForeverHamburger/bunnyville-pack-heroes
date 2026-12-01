extends Node

## Global combat game-feel manager (Visual Bible Red Line #6).
## Uses wall-clock Time.get_ticks_msec() so Engine.time_scale ALWAYS returns to 1.0.

var shake_scale: float = 1.0
var _hitstop_end_ms: int = 0
var _hitstop_active: bool = false
var _camera: Camera2D = null
var _world_fx_parent: Node2D = null
var _trauma: float = 0.0
var _shake_max_px: float = 5.5
var _rng := RandomNumberGenerator.new()
var _font: Font = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if ResourceLoader.exists("res://assets/fonts/pixel_zh.otf"):
		_font = load("res://assets/fonts/pixel_zh.otf")

func register_scene(cam: Camera2D, fx_parent: Node2D) -> void:
	_camera = cam
	_world_fx_parent = fx_parent

func is_hitstop_active() -> bool:
	return _hitstop_active

func trigger_hitstop(duration_sec: float, scale_val: float = 0.05) -> void:
	if duration_sec <= 0.0:
		return
	var now_ms := Time.get_ticks_msec()
	var end_ms := now_ms + int(round(duration_sec * 1000.0))
	if not _hitstop_active or end_ms > _hitstop_end_ms:
		_hitstop_end_ms = end_ms
	_hitstop_active = true
	Engine.time_scale = clampf(scale_val, 0.02, 1.0)

func force_clear_hitstop() -> void:
	_hitstop_active = false
	_hitstop_end_ms = 0
	Engine.time_scale = 1.0

func add_shake(pixels: float) -> void:
	if shake_scale <= 0.0:
		return
	var added := clampf(pixels / _shake_max_px, 0.0, 1.0) * shake_scale
	_trauma = clampf(_trauma + added, 0.0, 1.0)

func feedback(tier: String, world_pos: Vector2, damage: int = 0) -> void:
	match tier:
		"light":
			trigger_hitstop(0.035, 0.05)
			add_shake(2.0)
			if damage > 0:
				_spawn_damage_number(world_pos, str(damage), Color("#F2ECE0"), 10, false)
			_spawn_hit_sparks(world_pos, 5, Color("#A8F5FF"), Color("#FFF0C2"))
		"crit":
			trigger_hitstop(0.065, 0.05)
			add_shake(4.0)
			if damage > 0:
				_spawn_damage_number(world_pos, str(damage) + "!", Color("#FFE28A"), 12, true)
			_spawn_hit_sparks(world_pos, 10, Color("#FFE28A"), Color("#A8F5FF"))
		"kill":
			trigger_hitstop(0.095, 0.05)
			add_shake(5.5)
			if damage > 0:
				_spawn_damage_number(world_pos, str(damage) + "!", Color("#FFE28A"), 12, true)
			_spawn_hit_sparks(world_pos, 14, Color("#A8F5FF"), Color("#F7A94B"))
		"player_hurt":
			trigger_hitstop(0.045, 0.08)
			add_shake(3.5)
			if damage > 0:
				_spawn_damage_number(world_pos, "-" + str(damage), Color("#E06D5E"), 10, false)

func _process(delta: float) -> void:
	if _hitstop_active:
		if Time.get_ticks_msec() >= _hitstop_end_ms:
			force_clear_hitstop()

	# Real-time trauma decay (independent of Engine.time_scale)
	var real_dt := delta / maxf(Engine.time_scale, 0.02)
	if _camera and is_instance_valid(_camera):
		if _trauma > 0.001:
			var amt := _trauma * _trauma * _shake_max_px
			_camera.offset = Vector2(
				roundf(_rng.randf_range(-amt, amt)),
				roundf(_rng.randf_range(-amt, amt))
			)
			_trauma = maxf(0.0, _trauma - real_dt * 3.6)
		else:
			_camera.offset = Vector2.ZERO

func _spawn_damage_number(world_pos: Vector2, text: String, col: Color, font_sz: int, is_crit: bool) -> void:
	if not _world_fx_parent or not is_instance_valid(_world_fx_parent):
		return
	var holder := Node2D.new()
	holder.position = world_pos + Vector2(_rng.randf_range(-4.0, 4.0), -14.0)
	holder.z_index = 40

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#1F2233"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.position = Vector2(-18.0, -8.0)
	lbl.custom_minimum_size = Vector2(36.0, 14.0)
	holder.add_child(lbl)
	_world_fx_parent.add_child(holder)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	holder.scale = Vector2(1.35, 1.35) if is_crit else Vector2(1.15, 1.15)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", holder.position.y - (18.0 if is_crit else 13.0), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.25).set_delay(0.32)
	tw.chain().tween_callback(holder.queue_free)

func _spawn_hit_sparks(world_pos: Vector2, count: int, c1: Color, c2: Color) -> void:
	if not _world_fx_parent or not is_instance_valid(_world_fx_parent):
		return
	for i in range(count):
		var px := ColorRect.new()
		var sz := 2.0 if (i % 2 == 0) else 1.0
		px.size = Vector2(sz, sz)
		px.color = c1 if (i % 2 == 0) else c2
		px.position = world_pos + Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-10.0, -2.0))
		px.z_index = 35
		_world_fx_parent.add_child(px)
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(8.0, 22.0)
		var target := px.position + Vector2(cos(ang), sin(ang)) * dist
		var tw := px.create_tween()
		tw.set_parallel(true)
		tw.tween_property(px, "position", target, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(px, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(px.queue_free)
