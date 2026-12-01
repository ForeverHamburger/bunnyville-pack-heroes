extends CharacterBody2D
class_name HeroPlayer

signal stats_changed(hp: int, max_hp: int, stamina: float, max_stamina: float)
signal interact_requested(target_node: Node)

const MOVE_SPEED := 82.0
const DASH_SPEED := 205.0
const DASH_DURATION := 0.16
const DASH_COST := 26.0
const ATTACK_DURATION := 0.24
const ATTACK_COOLDOWN := 0.27

var max_hp: int = 100
var hp: int = 100
var max_stamina: float = 100.0
var stamina: float = 100.0

var facing_dir: Vector2 = Vector2.DOWN
var facing_x: int = 1 # 1 right, -1 left

var _sprite: Sprite2D
var _slash_sprite: Sprite2D
var _hit_mat: ShaderMaterial
var _anim_time: float = 0.0
var _dust_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _attack_timer: float = 0.0
var _attack_cd: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _hurt_timer: float = 0.0
var _invuln_timer: float = 0.0
var _afterimage_timer: float = 0.0
var _hit_this_swing: Array = []

var fx_parent: Node2D = null
var enemies_provider: Callable = Callable()

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10, 6)
	col.shape = shape
	col.position = Vector2(0, -3)
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/hero_sheet.png")
	_sprite.hframes = 6
	_sprite.vframes = 6
	_sprite.centered = true
	_sprite.position = Vector2(0, -14)
	_hit_mat = ShaderMaterial.new()
	_hit_mat.shader = load("res://shaders/hit_flash.gdshader")
	_sprite.material = _hit_mat
	add_child(_sprite)

	_slash_sprite = Sprite2D.new()
	_slash_sprite.texture = load("res://assets/sprites/slash_arc.png")
	_slash_sprite.hframes = 4
	_slash_sprite.vframes = 1
	_slash_sprite.visible = false
	_slash_sprite.z_index = 8
	add_child(_slash_sprite)

	_emit_stats()

func heal_full() -> void:
	hp = max_hp
	stamina = max_stamina
	_emit_stats()

func _emit_stats() -> void:
	stats_changed.emit(hp, max_hp, stamina, max_stamina)

func _physics_process(delta: float) -> void:
	_anim_time += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
	if _combo_reset_timer <= 0.0:
		_combo_step = 0

	# Stamina regeneration
	if _dash_timer <= 0.0 and stamina < max_stamina:
		stamina = minf(max_stamina, stamina + 28.0 * delta)
		_emit_stats()

	# Read movement vector
	var input_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()

	# Trigger Dash
	if Input.is_action_just_pressed("dash") and _dash_timer <= 0.0 and stamina >= DASH_COST:
		_start_dash(input_vec)

	# Trigger Attack
	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0 and _dash_timer <= 0.0:
		_start_attack()

	# Trigger Interact
	if Input.is_action_just_pressed("interact"):
		interact_requested.emit(self)

	# Velocity state machine
	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * DASH_SPEED
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = 0.045
			_spawn_afterimage()
	elif _attack_timer > 0.0:
		_attack_timer -= delta
		var progress := 1.0 - clampf(_attack_timer / ATTACK_DURATION, 0.0, 1.0)
		velocity = facing_dir * (38.0 if progress < 0.45 else 4.0)
		_update_attack_visuals(progress)
		if progress >= 0.22 and progress <= 0.65:
			_check_slash_hits()
		if _attack_timer <= 0.0:
			_slash_sprite.visible = false
	elif _hurt_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 360.0 * delta)
	else:
		velocity = input_vec * MOVE_SPEED
		if input_vec.length() > 0.1:
			facing_dir = input_vec.normalized()
			if absf(input_vec.x) > 0.15:
				facing_x = 1 if input_vec.x > 0.0 else -1
			_dust_timer -= delta
			if _dust_timer <= 0.0:
				_dust_timer = 0.22
				_spawn_foot_dust()

	move_and_slide()
	_update_animation(input_vec)

func _start_dash(input_vec: Vector2) -> void:
	stamina = maxf(0.0, stamina - DASH_COST)
	_emit_stats()
	_dash_dir = input_vec.normalized() if input_vec.length() > 0.1 else facing_dir
	if absf(_dash_dir.x) > 0.1:
		facing_x = 1 if _dash_dir.x > 0.0 else -1
	_dash_timer = DASH_DURATION
	_invuln_timer = maxf(_invuln_timer, DASH_DURATION + 0.08)
	_afterimage_timer = 0.0
	_spawn_foot_dust()
	_spawn_foot_dust()

func _start_attack() -> void:
	_attack_timer = ATTACK_DURATION
	_attack_cd = ATTACK_COOLDOWN
	_combo_step = (_combo_step + 1) % 3
	_combo_reset_timer = 0.85
	_hit_this_swing.clear()
	_slash_sprite.visible = true
	_slash_sprite.flip_h = (facing_x < 0)
	_slash_sprite.position = Vector2(facing_x * 13.0, -11.0)
	_slash_sprite.modulate = Color("#FFE28A") if _combo_step == 2 else Color("#FFFFFF")

func trigger_scripted_attack(dir: Vector2) -> void:
	facing_dir = dir.normalized()
	if absf(facing_dir.x) > 0.1:
		facing_x = 1 if facing_dir.x > 0.0 else -1
	_start_attack()

func _update_attack_visuals(progress: float) -> void:
	var idx := mini(3, int(progress * 4.0))
	_slash_sprite.frame = idx
	_sprite.flip_h = (facing_x < 0)
	_sprite.frame = 4 * 6 + idx

func _check_slash_hits() -> void:
	if not enemies_provider.is_valid():
		return
	var enemies: Array = enemies_provider.call()
	var center := global_position + Vector2(facing_x * 16.0, -8.0)
	var is_crit := (_combo_step == 2)
	var dmg := 34 if is_crit else 18
	for raw_e in enemies:
		var e: Node2D = raw_e as Node2D
		if e == null or not is_instance_valid(e) or e.is_dead:
			continue
		if _hit_this_swing.has(e):
			continue
		if center.distance_to(e.global_position + Vector2(0, -8)) <= 28.0:
			_hit_this_swing.append(e)
			var push_dir: Vector2 = (e.global_position - global_position).normalized()
			if push_dir.length() < 0.05:
				push_dir = Vector2(facing_x, 0.0)
			e.take_damage(dmg, push_dir, is_crit)

func take_damage(amount: int, knock_dir: Vector2) -> void:
	if _invuln_timer > 0.0:
		return
	hp = maxi(1, hp - amount) # Keep alive in Visual Slice exploration demo (healable at campfire/settings)
	_invuln_timer = 0.65
	_hurt_timer = 0.18
	velocity = knock_dir.normalized() * 125.0
	_emit_stats()
	GameFeel.feedback("player_hurt", global_position, amount)
	_hit_mat.set_shader_parameter("flash_amount", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): _hit_mat.set_shader_parameter("flash_amount", v), 1.0, 0.0, 0.12)

func _update_animation(input_vec: Vector2) -> void:
	if _attack_timer > 0.0:
		return
	if _hurt_timer > 0.0:
		_sprite.flip_h = (facing_x < 0)
		_sprite.frame = 5 * 6 + (0 if _hurt_timer > 0.09 else 1)
		return
	if input_vec.length() > 0.1:
		var idx := int(_anim_time * 9.5) % 6
		if absf(input_vec.x) >= absf(input_vec.y) * 0.85:
			_sprite.flip_h = (facing_x < 0)
			_sprite.frame = 1 * 6 + idx
		elif input_vec.y > 0.0:
			_sprite.flip_h = false
			_sprite.frame = 2 * 6 + idx
		else:
			_sprite.flip_h = false
			_sprite.frame = 3 * 6 + idx
	else:
		_sprite.flip_h = false
		# 4-frame idle with natural blink on frame 3
		var cycle := fmod(_anim_time, 3.2)
		var f := 0
		if cycle > 3.05:
			f = 3
		elif cycle > 1.6:
			f = 1
		elif cycle > 0.8:
			f = 2
		_sprite.frame = f

func _spawn_foot_dust() -> void:
	if not fx_parent or not is_instance_valid(fx_parent):
		return
	var d := ColorRect.new()
	d.size = Vector2(2, 2)
	d.color = Color("#CFC8B8", 0.55)
	d.position = global_position + Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 0.0))
	d.z_index = 2
	fx_parent.add_child(d)
	var tw := d.create_tween()
	tw.set_parallel(true)
	tw.tween_property(d, "position:y", d.position.y - 4.0, 0.28)
	tw.tween_property(d, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(d.queue_free)

func _spawn_afterimage() -> void:
	if not fx_parent or not is_instance_valid(fx_parent):
		return
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.texture
	ghost.hframes = _sprite.hframes
	ghost.vframes = _sprite.vframes
	ghost.frame = _sprite.frame
	ghost.flip_h = _sprite.flip_h
	ghost.position = global_position + _sprite.position
	ghost.modulate = Color("#A8F5FF", 0.45)
	ghost.z_index = 1
	fx_parent.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tw.tween_callback(ghost.queue_free)

func get_sprite_frame() -> int:
	return _sprite.frame if _sprite else 0

func is_sprite_flipped() -> bool:
	return _sprite.flip_h if _sprite else false
