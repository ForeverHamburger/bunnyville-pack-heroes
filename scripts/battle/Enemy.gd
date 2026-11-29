class_name BattleEnemy
extends Node2D

## Soul Knight Prequel x Sephiria HD-Pixel monster with 4-frame seamless pixel animation,
## height-reactive ground shadow, directional hit-squash, frost crystal shell, and hit-flash!

signal died(enemy: BattleEnemy)

const ENEMY_CONFIGS := {
	"slime":    { "idx": 0, "hp": 26,  "speed": 60.0,  "radius": 22.0, "scale": 0.48, "fps": 6.8,  "gold": 3,  "crystal_chance": 0.16, "crystals": 1, "elite": false, "mimic": false, "accent": Color("#5be3a6") },
	"mushroom": { "idx": 1, "hp": 42,  "speed": 76.0,  "radius": 22.0, "scale": 0.50, "fps": 7.6,  "gold": 5,  "crystal_chance": 0.24, "crystals": 1, "elite": false, "mimic": false, "accent": Color("#f06565") },
	"bat":      { "idx": 2, "hp": 32,  "speed": 108.0, "radius": 20.0, "scale": 0.48, "fps": 13.5, "gold": 5,  "crystal_chance": 0.26, "crystals": 1, "elite": false, "mimic": false, "accent": Color("#a996ff") },
	"golem":    { "idx": 3, "hp": 115, "speed": 46.0,  "radius": 30.0, "scale": 0.62, "fps": 5.4,  "gold": 13, "crystal_chance": 0.85, "crystals": 2, "elite": true,  "mimic": false, "accent": Color("#8bd46e") },
	"acorn":    { "idx": 4, "hp": 175, "speed": 64.0,  "radius": 30.0, "scale": 0.62, "fps": 6.6,  "gold": 22, "crystal_chance": 1.0,  "crystals": 3, "elite": true,  "mimic": false, "accent": Color("#d99a5b") },
	"mimic":    { "idx": 5, "hp": 125, "speed": 74.0,  "radius": 30.0, "scale": 0.62, "fps": 8.8,  "gold": 58, "crystal_chance": 1.0,  "crystals": 6, "elite": true,  "mimic": true,  "accent": Color("#ffca4b") },
}

var enemy_id: int = 0
var enemy_type: String = "slime"
var max_hp: int = 26
var hp: int = 26
var speed: float = 60.0
var radius: float = 22.0
var is_elite: bool = false
var is_mimic: bool = false
var gold_drop: int = 3
var crystal_chance: float = 0.16
var crystal_amount: int = 1
var accent_color: Color = Color("#5be3a6")

var knockback_vel: Vector2 = Vector2.ZERO
var slow_timer: float = 0.0
var _flash_timer: float = 0.0
var _anim_time: float = 0.0
var _anim_fps: float = 7.0
var _cur_frame: int = 0
var _col_idx: int = 0
var _mimic_dir_timer: float = 0.9
var _mimic_angle: float = 0.0
var _base_scale: float = 0.48
var _squash: Vector2 = Vector2.ONE
var _facing: float = 1.0
var _target_facing: float = 1.0
var _hit_wobble: float = 0.0

var _sprite: Sprite2D
var _atlas: AtlasTexture
var _shader_mat: ShaderMaterial

func setup(uid: int, type_id: String, anim_tex: Texture2D, hit_shader: Shader, time_scale: float = 1.0) -> void:
	enemy_id = uid
	enemy_type = type_id if ENEMY_CONFIGS.has(type_id) else "slime"
	var cfg: Dictionary = ENEMY_CONFIGS[enemy_type]
	_col_idx = int(cfg["idx"])
	max_hp = maxi(1, int(round(float(cfg["hp"]) * time_scale)))
	hp = max_hp
	speed = float(cfg["speed"])
	radius = float(cfg["radius"])
	is_elite = bool(cfg["elite"])
	is_mimic = bool(cfg["mimic"])
	gold_drop = int(cfg["gold"])
	crystal_chance = float(cfg["crystal_chance"])
	crystal_amount = int(cfg["crystals"])
	accent_color = cfg["accent"]
	_base_scale = float(cfg["scale"])
	_anim_fps = float(cfg["fps"])
	_anim_time = randf() * 4.0
	_mimic_angle = randf() * TAU

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_atlas = AtlasTexture.new()
	_atlas.atlas = anim_tex
	_atlas.region = Rect2(_col_idx * 128, 0, 128, 128)
	_sprite.texture = _atlas
	_sprite.scale = Vector2(_base_scale, _base_scale)
	if hit_shader != null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = hit_shader
		_sprite.material = _shader_mat
	add_child(_sprite)

func apply_slow(dur: float) -> void:
	slow_timer = maxf(slow_timer, dur)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("freeze_amount", 1.0)

func step_enemy(dt: float, target_pos: Vector2, arena_rect: Rect2) -> void:
	if hp <= 0:
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - dt)
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("flash_amount", 1.0 if _flash_timer > 0.0 else 0.0)

	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - dt)
		if _shader_mat != null and slow_timer <= 0.0:
			_shader_mat.set_shader_parameter("freeze_amount", 0.0)

	if _hit_wobble > 0.0:
		_hit_wobble = maxf(0.0, _hit_wobble - dt * 7.0)

	_squash = _squash.lerp(Vector2.ONE, minf(1.0, dt * 15.0))
	var anim_rate := _anim_fps * (0.45 if slow_timer > 0.0 else 1.0)
	_anim_time += dt * anim_rate
	var frame := int(floor(_anim_time)) % 4
	if frame != _cur_frame:
		_cur_frame = frame
		if _atlas != null:
			_atlas.region = Rect2(_col_idx * 128, _cur_frame * 128, 128, 128)

	var move_sp := speed * (0.45 if slow_timer > 0.0 else 1.0)

	if is_mimic:
		_mimic_dir_timer -= dt
		if _mimic_dir_timer <= 0.0:
			var to_center := (arena_rect.get_center() - position).angle()
			_mimic_angle = to_center + randf_range(-1.1, 1.1)
			_mimic_dir_timer = randf_range(0.75, 1.35)
		var v := Vector2.from_angle(_mimic_angle) * move_sp
		position += v * dt
		if absf(v.x) > 4.0:
			_target_facing = -1.0 if v.x < 0.0 else 1.0
	else:
		var delta := target_pos - position
		var dist := delta.length()
		if absf(delta.x) > 4.0:
			_target_facing = -1.0 if delta.x < 0.0 else 1.0
		if dist > 26.0:
			position += (delta / dist) * move_sp * dt

	# Elastic Soul Knight Prequel horizontal flip!
	_facing = lerpf(_facing, _target_facing, minf(1.0, dt * 18.0))
	var flip_mag := maxf(0.28, absf(_facing))
	var flip_sign := -1.0 if _facing < 0.0 else 1.0

	position += knockback_vel * dt
	knockback_vel *= exp(-9.5 * dt)
	position.x = clampf(position.x, arena_rect.position.x + 24.0, arena_rect.end.x - 24.0)
	position.y = clampf(position.y, arena_rect.position.y + 24.0, arena_rect.end.y - 24.0)

	if _sprite != null:
		var float_y := sin(_anim_time * 1.57) * (5.0 if enemy_type == "bat" else 1.5)
		var wx := sin(_hit_wobble * 36.0) * _hit_wobble * 4.0
		_sprite.position = Vector2(wx, float_y)
		_sprite.scale = Vector2(_base_scale * _squash.x * flip_mag * flip_sign, _base_scale * _squash.y)
		_sprite.rotation = sin(_anim_time * 1.57) * 0.045 + _hit_wobble * 0.16 * flip_sign

	queue_redraw()

func take_damage(amount: int, from_pos: Vector2) -> bool:
	if hp <= 0:
		return false
	hp -= maxi(1, amount)
	_flash_timer = 0.095
	_hit_wobble = 1.0
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("flash_amount", 1.0)
	_squash = Vector2(1.38, 0.66)

	var push := (position - from_pos).normalized()
	if push == Vector2.ZERO:
		push = Vector2.RIGHT
	knockback_vel += push * (84.0 if is_elite else 185.0)

	if hp <= 0:
		died.emit(self)
		queue_free()
		return true
	return false

func _draw() -> void:
	# Height-reactive cozy shadow (shrinks when jumping on frames 1 & 2)
	var airborne := (_cur_frame == 1 or _cur_frame == 2)
	var sh_scale := 0.80 if airborne else 1.0
	var shadow_col := Color(1.0, 0.82, 0.3, 0.45) if is_mimic else Color(0.18, 0.32, 0.14, 0.36 if not airborne else 0.25)
	draw_set_transform(Vector2(0.0, 23.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, radius * 0.92 * sh_scale, shadow_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Pixel frost crystal brackets when slowed!
	if slow_timer > 0.0:
		var r := radius * 0.85
		draw_rect(Rect2(-r, -r * 0.5, 6.0, 14.0), Color("#7ce8ff", 0.82))
		draw_rect(Rect2(r - 6.0, -r * 0.4, 6.0, 12.0), Color("#7ce8ff", 0.82))
		draw_rect(Rect2(-8.0, 12.0, 16.0, 6.0), Color("#d6f9ff", 0.85))

	if hp < max_hp or is_elite:
		var bw := 52.0 if is_elite else 38.0
		var bx := -bw * 0.5
		var by := -40.0
		draw_rect(Rect2(bx - 2.0, by - 2.0, bw + 4.0, 8.0), Color("#3d261c"))
		draw_rect(Rect2(bx, by, bw, 4.0), Color("#f6ead2"))
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var fill_col := Color("#ffca4b") if is_mimic else Color("#f06565")
		draw_rect(Rect2(bx, by, ceilf(bw * ratio), 4.0), fill_col)
