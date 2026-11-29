class_name BattleEnemy
extends Node2D

## Soul Knight Prequel x Sephiria HD-Pixel monster & Giant Sprout Slime King Boss!
## Features 4-frame seamless pixel animations, obstacle collision sliding,
## Boss golden crown + charge-up jump slam, height-reactive shadows, and frost crystals.

signal died(enemy: BattleEnemy)
signal boss_slammed(pos: Vector2, slam_radius: float)

const BOSS_TEX_PATH := "res://assets/sprites/boss_slime_king.png"

const ENEMY_CONFIGS := {
	"slime":      { "idx": 0, "hp": 26,  "speed": 64.0,  "radius": 28.0, "scale": 1.0, "fps": 6.8,  "gold": 3,   "crystal_chance": 0.16, "crystals": 1, "elite": false, "mimic": false, "boss": false, "accent": Color("#5be3a6") },
	"mushroom":   { "idx": 1, "hp": 42,  "speed": 80.0,  "radius": 28.0, "scale": 1.0, "fps": 7.6,  "gold": 5,   "crystal_chance": 0.24, "crystals": 1, "elite": false, "mimic": false, "boss": false, "accent": Color("#f06565") },
	"bat":        { "idx": 2, "hp": 32,  "speed": 112.0, "radius": 26.0, "scale": 1.0, "fps": 13.5, "gold": 5,   "crystal_chance": 0.26, "crystals": 1, "elite": false, "mimic": false, "boss": false, "accent": Color("#a996ff") },
	"golem":      { "idx": 3, "hp": 115, "speed": 50.0,  "radius": 36.0, "scale": 1.0, "fps": 5.4,  "gold": 13,  "crystal_chance": 0.85, "crystals": 2, "elite": true,  "mimic": false, "boss": false, "accent": Color("#8bd46e") },
	"acorn":      { "idx": 4, "hp": 175, "speed": 68.0,  "radius": 34.0, "scale": 1.0, "fps": 6.6,  "gold": 22,  "crystal_chance": 1.0,  "crystals": 3, "elite": true,  "mimic": false, "boss": false, "accent": Color("#d99a5b") },
	"mimic":      { "idx": 5, "hp": 125, "speed": 78.0,  "radius": 34.0, "scale": 1.0, "fps": 8.8,  "gold": 58,  "crystal_chance": 1.0,  "crystals": 6, "elite": true,  "mimic": true,  "boss": false, "accent": Color("#ffca4b") },
	"slime_king": { "idx": 0, "hp": 520, "speed": 54.0,  "radius": 58.0, "scale": 1.0, "fps": 5.5,  "gold": 120, "crystal_chance": 1.0,  "crystals": 7, "elite": true,  "mimic": false, "boss": true,  "accent": Color("#4ce89a") },
}

var enemy_id: int = 0
var enemy_type: String = "slime"
var max_hp: int = 26
var hp: int = 26
var speed: float = 64.0
var radius: float = 22.0
var is_elite: bool = false
var is_mimic: bool = false
var is_boss: bool = false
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

# Boss jump-slam state machine: 0=chase, 1=charge, 2=airborne
var _boss_cd: float = 2.4
var _boss_state: int = 0
var _boss_timer: float = 0.0
var _boss_jump_z: float = 0.0
var _boss_target: Vector2 = Vector2.ZERO

var _sprite: Sprite2D
var _crown_sprite: Sprite2D
var _atlas: AtlasTexture
var _shader_mat: ShaderMaterial

func setup(uid: int, type_id: String, anim_tex: Texture2D, hit_shader: Shader, time_scale: float = 1.0, env_tex: Texture2D = null) -> void:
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
	is_boss = bool(cfg["boss"])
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
	if is_boss:
		var btex: Texture2D = load(BOSS_TEX_PATH)
		_atlas.atlas = btex if btex != null else anim_tex
		_atlas.region = Rect2(0, 0, 160, 160)
		_sprite.offset = Vector2(0.0, -70.0)
	else:
		_atlas.atlas = anim_tex
		_atlas.region = Rect2(_col_idx * 128, 0, 128, 128)
		_sprite.offset = Vector2(0.0, -54.0)
	_sprite.texture = _atlas
	_sprite.scale = Vector2(_base_scale, _base_scale)
	if hit_shader != null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = hit_shader
		_sprite.material = _shader_mat
	add_child(_sprite)

func apply_slow(dur: float) -> void:
	slow_timer = maxf(slow_timer, dur * (0.45 if is_boss else 1.0))
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("freeze_amount", 1.0)

func step_enemy(dt: float, target_pos: Vector2, map_rect: Rect2, obstacles: Array = []) -> void:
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

	_squash = _squash.lerp(Vector2.ONE, minf(1.0, dt * 14.0))
	var anim_rate := _anim_fps * (0.45 if slow_timer > 0.0 else 1.0)
	_anim_time += dt * anim_rate
	var frame := int(floor(_anim_time)) % 4
	if frame != _cur_frame:
		_cur_frame = frame
		if _atlas != null:
			if is_boss:
				_atlas.region = Rect2(_cur_frame * 160, 0, 160, 160)
			else:
				_atlas.region = Rect2(_col_idx * 128, _cur_frame * 128, 128, 128)

	var move_sp := speed * (0.50 if slow_timer > 0.0 else 1.0)

	# Boss Charge-Up Jump Slam State Machine!
	if is_boss:
		_boss_jump_z = 0.0
		if _boss_state == 0:
			_boss_cd -= dt
			var delta := target_pos - position
			var dist := delta.length()
			if absf(delta.x) > 6.0:
				_target_facing = -1.0 if delta.x < 0.0 else 1.0
			if dist > 48.0:
				position += (delta / dist) * move_sp * dt
			if _boss_cd <= 0.0 and dist < 290.0:
				_boss_state = 1
				_boss_timer = 0.72
				_boss_target = position.lerp(target_pos, 0.55)
		elif _boss_state == 1:
			_boss_timer -= dt
			_squash = Vector2(1.26, 0.72)
			if _boss_timer <= 0.0:
				_boss_state = 2
				_boss_timer = 0.46
		elif _boss_state == 2:
			_boss_timer -= dt
			var p := clampf(1.0 - _boss_timer / 0.46, 0.0, 1.0)
			_boss_jump_z = sin(p * PI) * 74.0
			position = position.lerp(_boss_target, minf(1.0, dt * 5.0))
			_squash = Vector2(0.88, 1.18)
			if _boss_timer <= 0.0:
				_boss_state = 0
				_boss_cd = 2.8
				_boss_jump_z = 0.0
				_squash = Vector2(1.42, 0.62)
				boss_slammed.emit(position, 126.0)
	elif is_mimic:
		_mimic_dir_timer -= dt
		if _mimic_dir_timer <= 0.0:
			var to_center := (map_rect.get_center() - position).angle()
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
		if dist > 44.0:
			position += (delta / dist) * move_sp * dt

	_facing = lerpf(_facing, _target_facing, minf(1.0, dt * 18.0))
	var flip_mag := maxf(0.28, absf(_facing))
	var flip_sign := -1.0 if _facing < 0.0 else 1.0

	position += knockback_vel * dt
	knockback_vel *= exp(-9.5 * dt)

	# Smooth slide around solid woodland obstacles (trees/boulders)
	if not is_boss or _boss_state != 2:
		for obs in obstacles:
			var op: Vector2 = obs["pos"]
			var min_d := float(obs["radius"]) + radius * 0.72
			var diff := position - op
			var d := diff.length()
			if d > 0.01 and d < min_d:
				position = op + (diff / d) * min_d

	var pad := radius + 16.0
	position.x = clampf(position.x, map_rect.position.x + pad, map_rect.end.x - pad)
	position.y = clampf(position.y, map_rect.position.y + pad, map_rect.end.y - pad)

	if _sprite != null:
		var float_y := sin(_anim_time * 1.57) * (5.0 if enemy_type == "bat" else 1.5) - _boss_jump_z
		var wx := sin(_hit_wobble * 36.0) * _hit_wobble * (2.5 if is_boss else 4.0)
		_sprite.position = Vector2(wx, float_y)
		_sprite.scale = Vector2(_base_scale * _squash.x * flip_mag * flip_sign, _base_scale * _squash.y)
		_sprite.rotation = sin(_anim_time * 1.57) * 0.045 + _hit_wobble * 0.14 * flip_sign

	if _crown_sprite != null:
		_crown_sprite.position = Vector2(0.0, -76.0 - _boss_jump_z + (10.0 if _boss_state == 1 else 0.0) + sin(_anim_time * 3.0) * 3.0)
		_crown_sprite.rotation = sin(_anim_time * 2.2) * 0.12

	queue_redraw()

func take_damage(amount: int, from_pos: Vector2) -> bool:
	if hp <= 0:
		return false
	hp -= maxi(1, amount)
	_flash_timer = 0.095
	_hit_wobble = 1.0
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("flash_amount", 1.0)
	_squash = Vector2(1.22, 0.80) if is_boss else Vector2(1.38, 0.66)

	var push := (position - from_pos).normalized()
	if push == Vector2.ZERO:
		push = Vector2.RIGHT
	knockback_vel += push * (24.0 if is_boss else (84.0 if is_elite else 185.0))

	if hp <= 0:
		died.emit(self)
		queue_free()
		return true
	return false

func _draw() -> void:
	# Stepped Pixel Boss Jump-Slam Warning Ring on Ground!
	if is_boss and (_boss_state == 1 or _boss_state == 2):
		var pulse := 1.0 - clampf(_boss_timer / 0.72, 0.0, 1.0) if _boss_state == 1 else 1.0
		var wr := 126.0
		var fill_r := floorf((wr * (0.35 + pulse * 0.65)) / 4.0) * 4.0
		var rows := int(wr / 6.0)
		for ri in range(-rows, rows + 1):
			var yn := float(ri) / maxf(1.0, float(rows))
			var hw := floorf((wr * sqrt(maxf(0.0, 1.0 - yn * yn))) / 4.0) * 4.0
			var yy := float(ri) * 6.0
			if absf(yy) <= fill_r:
				var fhw := floorf((fill_r * sqrt(maxf(0.0, 1.0 - (yy / maxf(4.0, fill_r)) * (yy / maxf(4.0, fill_r))))) / 4.0) * 4.0
				if fhw >= 4.0:
					draw_rect(Rect2(-fhw, yy, fhw * 2.0, 6.0), Color(0.98, 0.30, 0.22, 0.22))
			if hw >= 4.0:
				if abs(ri) == rows:
					draw_rect(Rect2(-hw, yy, hw * 2.0, 6.0), Color(1.0, 0.38, 0.24, 0.88))
				else:
					draw_rect(Rect2(-hw, yy, 6.0, 6.0), Color(1.0, 0.38, 0.24, 0.88))
					draw_rect(Rect2(hw - 6.0, yy, 6.0, 6.0), Color(1.0, 0.38, 0.24, 0.88))

	# Height-reactive stepped pixel ground shadow at exact foot baseline (y=0)
	var airborne := (_cur_frame == 1 or _cur_frame == 2) or _boss_jump_z > 8.0
	var sh_scale := clampf(1.0 - _boss_jump_z * 0.005, 0.55, 1.0) * (0.88 if airborne else 1.0)
	var shadow_col := Color(1.0, 0.82, 0.30, 0.45) if is_mimic else Color(0.10, 0.11, 0.13, 0.36 if not airborne else 0.24)
	var sy := 2.0 if is_boss else (10.0 if enemy_type == "bat" else 0.0)
	var sw := floorf((radius * (2.2 if is_boss else 1.85) * sh_scale) / 3.0) * 3.0
	draw_rect(Rect2(-sw * 0.5 + 6.0, sy - 5.0, maxf(6.0, sw - 12.0), 3.0), shadow_col)
	draw_rect(Rect2(-sw * 0.5, sy - 2.0, sw, 5.0), shadow_col)
	draw_rect(Rect2(-sw * 0.5 + 6.0, sy + 3.0, maxf(6.0, sw - 12.0), 3.0), shadow_col)

	# Pixel frost crystal brackets when slowed
	if slow_timer > 0.0:
		var r := floorf((radius * 0.90) / 3.0) * 3.0
		var cy := -54.0 if is_boss else -36.0
		draw_rect(Rect2(-r, cy - 8.0, 6.0, 15.0), Color("#7ce8ff", 0.85))
		draw_rect(Rect2(r - 6.0, cy - 6.0, 6.0, 12.0), Color("#7ce8ff", 0.85))
		draw_rect(Rect2(-9.0, -4.0, 18.0, 6.0), Color("#d6f9ff", 0.88))

	# Crisp pixel HP bar cleanly above 128x128 monster head (Boss uses dedicated top HUD bar!)
	if not is_boss and (hp < max_hp or is_elite):
		var bw := 54.0 if is_elite else 39.0
		var bx := -bw * 0.5
		var by := -114.0 if enemy_type == "acorn" else (-96.0 if enemy_type == "golem" else -88.0)
		draw_rect(Rect2(bx - 3.0, by - 3.0, bw + 6.0, 12.0), Color("#1c1220"))
		draw_rect(Rect2(bx, by, bw, 6.0), Color("#2a1e33"))
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var fill_col := Color("#ffca4b") if is_mimic else Color("#eb4d55")
		var fw := ceilf((bw * ratio) / 3.0) * 3.0
		draw_rect(Rect2(bx, by, minf(bw, fw), 6.0), fill_col)
		draw_rect(Rect2(bx, by, minf(bw, fw), 3.0), fill_col.lightened(0.25))
