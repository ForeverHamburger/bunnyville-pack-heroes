extends CharacterBody2D
class_name ForestEnemy

signal defeated(enemy_node: Node2D, world_pos: Vector2)

@export var kind: String = "shroom" # "shroom" or "imp"
var max_hp: int = 54
var hp: int = 54
var is_dead: bool = false

var _sprite: Sprite2D
var _hit_mat: ShaderMaterial
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _lantern_glow: Sprite2D = null
var _home_pos: Vector2 = Vector2.ZERO
var _state: String = "patrol" # patrol, windup, lunge, cooldown, hurt
var _state_timer: float = 0.0
var _anim_time: float = 0.0
var _patrol_dir: Vector2 = Vector2.RIGHT
var _lunge_dir: Vector2 = Vector2.LEFT
var _hurt_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

var target_player: HeroPlayer = null
var fx_parent: Node2D = null

func setup(enemy_kind: String, start_pos: Vector2, player: HeroPlayer, fx: Node2D) -> void:
	kind = enemy_kind
	position = start_pos
	_home_pos = start_pos
	target_player = player
	fx_parent = fx
	if kind == "shroom":
		max_hp = 52
	else:
		max_hp = 68
	hp = max_hp

func _ready() -> void:
	_rng.randomize()
	collision_layer = 4
	collision_mask = 1

	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(10, 6)
	col.shape = sh
	col.position = Vector2(0, -3)
	add_child(col)

	_sprite = Sprite2D.new()
	if kind == "shroom":
		_sprite.texture = load("res://assets/sprites/enemy_shroom.png")
		_sprite.hframes = 6
		_sprite.position = Vector2(0, -9)
	else:
		_sprite.texture = load("res://assets/sprites/enemy_imp.png")
		_sprite.hframes = 6
		_sprite.position = Vector2(0, -13)
		# Imp carries a real glowing warm amber lantern halo!
		_lantern_glow = Sprite2D.new()
		_lantern_glow.texture = load("res://assets/sprites/light_disc.png")
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/pixel_glow.gdshader")
		gm.set_shader_parameter("glow_color", Color("#F7A94B", 0.36))
		gm.set_shader_parameter("pulse_speed", 4.5)
		_lantern_glow.material = gm
		_lantern_glow.scale = Vector2(0.32, 0.32)
		_lantern_glow.position = Vector2(8, -11)
		_lantern_glow.z_index = 2
		add_child(_lantern_glow)

	_hit_mat = ShaderMaterial.new()
	_hit_mat.shader = load("res://shaders/hit_flash.gdshader")
	_sprite.material = _hit_mat
	add_child(_sprite)

	# Ultra-clean miniature pixel HP bar (hidden until first damaged)
	_hp_bg = ColorRect.new()
	_hp_bg.size = Vector2(16, 3)
	_hp_bg.position = Vector2(-8, -24 if kind == "imp" else -20)
	_hp_bg.color = Color("#1F2233", 0.85)
	_hp_bg.visible = false
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(14, 1)
	_hp_fill.position = Vector2(1, 1)
	_hp_fill.color = Color("#D1614E")
	_hp_bg.add_child(_hp_fill)

	_state_timer = _rng.randf_range(0.6, 1.5)
	_pick_patrol_dir()

func _pick_patrol_dir() -> void:
	var to_home := _home_pos - global_position
	if to_home.length() > 42.0:
		_patrol_dir = to_home.normalized()
	else:
		var ang := _rng.randf_range(0.0, TAU)
		_patrol_dir = Vector2(cos(ang), sin(ang))

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_anim_time += delta
	_state_timer -= delta

	if _hurt_timer > 0.0:
		_hurt_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 340.0 * delta)
		_sprite.frame = 5
		move_and_slide()
		return

	var dist_to_player := 999.0
	var dir_to_player := Vector2.LEFT
	if target_player and is_instance_valid(target_player):
		var diff := target_player.global_position - global_position
		dist_to_player = diff.length()
		if dist_to_player > 0.1:
			dir_to_player = diff / dist_to_player

	match _state:
		"patrol":
			var spd := 22.0 if kind == "shroom" else 26.0
			velocity = _patrol_dir * spd
			if _state_timer <= 0.0:
				_pick_patrol_dir()
				_state_timer = _rng.randf_range(1.1, 2.2)
			var aggro := 90.0 if kind == "shroom" else 108.0
			if dist_to_player < aggro:
				_state = "windup"
				_lunge_dir = dir_to_player
				_state_timer = 0.34 if kind == "shroom" else 0.42
				velocity = Vector2.ZERO
			# Animate patrol
			if kind == "shroom":
				_sprite.frame = 0 if int(_anim_time * 3.2) % 2 == 0 else 1
			else:
				_sprite.frame = int(_anim_time * 5.0) % 3
			if absf(velocity.x) > 2.0:
				_sprite.flip_h = (velocity.x < 0.0)
		"windup":
			velocity = Vector2.ZERO
			_sprite.flip_h = (_lunge_dir.x < 0.0)
			if kind == "shroom":
				_sprite.frame = 1 # Squash windup
			else:
				_sprite.frame = 3 # Raised lantern telegraph glow!
				if _lantern_glow:
					_lantern_glow.scale = Vector2(0.46, 0.46)
			if _state_timer <= 0.0:
				_state = "lunge"
				_state_timer = 0.34 if kind == "shroom" else 0.28
				velocity = _lunge_dir * (105.0 if kind == "shroom" else 128.0)
		"lunge":
			_sprite.flip_h = (_lunge_dir.x < 0.0)
			if kind == "shroom":
				_sprite.frame = 2 if _state_timer > 0.16 else 3
			else:
				_sprite.frame = 4
			if dist_to_player < 15.0 and target_player:
				target_player.take_damage(10 if kind == "shroom" else 14, _lunge_dir)
			if _state_timer <= 0.0:
				_state = "cooldown"
				_state_timer = 0.55 if kind == "shroom" else 0.65
				velocity = Vector2.ZERO
				if _lantern_glow:
					_lantern_glow.scale = Vector2(0.32, 0.32)
		"cooldown":
			velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
			_sprite.frame = 4 if (kind == "shroom" and _state_timer > 0.35) else 0
			if _state_timer <= 0.0:
				_state = "patrol"
				_pick_patrol_dir()
				_state_timer = _rng.randf_range(0.8, 1.6)

	if _lantern_glow:
		_lantern_glow.position.x = -8.0 if _sprite.flip_h else 8.0

	move_and_slide()

func take_damage(amount: int, knock_dir: Vector2, is_crit: bool) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_hp_bg.visible = true
	_hp_fill.size.x = maxf(1.0, 14.0 * (float(hp) / float(max_hp)))

	# Hit flash shader
	var flash_dur := 0.11 if is_crit else 0.08
	_hit_mat.set_shader_parameter("flash_amount", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): _hit_mat.set_shader_parameter("flash_amount", v), 1.0, 0.0, flash_dur)

	if hp <= 0:
		is_dead = true
		GameFeel.feedback("kill", global_position, amount)
		_spawn_dissolve_burst()
		defeated.emit(self, global_position)
		queue_free()
		return

	_hurt_timer = 0.18
	_state = "cooldown"
	_state_timer = 0.35
	var push := 210.0 if is_crit else 140.0
	velocity = knock_dir.normalized() * push
	GameFeel.feedback("crit" if is_crit else "light", global_position, amount)

func _spawn_dissolve_burst() -> void:
	if not fx_parent or not is_instance_valid(fx_parent):
		return
	var cols := [Color("#A8F5FF"), Color("#FFE28A"), Color("#6BA389")] if kind == "shroom" else [Color("#F7A94B"), Color("#A8F5FF"), Color("#5E5A80")]
	for i in range(12):
		var p := ColorRect.new()
		p.size = Vector2(2, 2)
		p.color = cols[i % cols.size()]
		p.position = global_position + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-14.0, -2.0))
		p.z_index = 25
		fx_parent.add_child(p)
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(10.0, 26.0)
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + Vector2(cos(ang) * dist, sin(ang) * dist - 6.0), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, 0.42)
		tw.chain().tween_callback(p.queue_free)
