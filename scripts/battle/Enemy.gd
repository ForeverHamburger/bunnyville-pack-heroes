class_name BattleEnemy
extends Node2D

## HD-Pixel (540x960) Sephiria woodland monster with 128x128 sprite atlas, hit-flash & frost shader,
## elastic squash-stretch, knockback, and cozy HP bar.

signal died(enemy: BattleEnemy)

const ENEMY_CONFIGS := {
	"slime":    { "idx": 0, "hp": 26,  "speed": 60.0,  "radius": 22.0, "scale": 0.48, "gold": 3,  "crystal_chance": 0.16, "crystals": 1, "elite": false, "mimic": false, "accent": Color("#5be3a6") },
	"mushroom": { "idx": 1, "hp": 42,  "speed": 76.0,  "radius": 22.0, "scale": 0.50, "gold": 5,  "crystal_chance": 0.24, "crystals": 1, "elite": false, "mimic": false, "accent": Color("#f06565") },
	"bat":      { "idx": 2, "hp": 32,  "speed": 108.0, "radius": 20.0, "scale": 0.48, "gold": 5,  "crystal_chance": 0.26, "crystals": 1, "elite": false, "mimic": false, "accent": Color("#a996ff") },
	"golem":    { "idx": 3, "hp": 115, "speed": 46.0,  "radius": 30.0, "scale": 0.62, "gold": 13, "crystal_chance": 0.85, "crystals": 2, "elite": true,  "mimic": false, "accent": Color("#8bd46e") },
	"acorn":    { "idx": 4, "hp": 175, "speed": 64.0,  "radius": 30.0, "scale": 0.62, "gold": 22, "crystal_chance": 1.0,  "crystals": 3, "elite": true,  "mimic": false, "accent": Color("#d99a5b") },
	"mimic":    { "idx": 5, "hp": 125, "speed": 74.0,  "radius": 30.0, "scale": 0.62, "gold": 58, "crystal_chance": 1.0,  "crystals": 6, "elite": true,  "mimic": true,  "accent": Color("#ffca4b") },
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
var _hop_phase: float = 0.0
var _mimic_dir_timer: float = 0.9
var _mimic_angle: float = 0.0
var _base_scale: float = 0.48
var _squash: Vector2 = Vector2.ONE

var _sprite: Sprite2D
var _shader_mat: ShaderMaterial

func setup(uid: int, type_id: String, atlas_tex: Texture2D, hit_shader: Shader, time_scale: float = 1.0) -> void:
	enemy_id = uid
	enemy_type = type_id if ENEMY_CONFIGS.has(type_id) else "slime"
	var cfg: Dictionary = ENEMY_CONFIGS[enemy_type]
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
	_hop_phase = randf() * TAU
	_mimic_angle = randf() * TAU

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var atlas := AtlasTexture.new()
	atlas.atlas = atlas_tex
	atlas.region = Rect2(int(cfg["idx"]) * 128, 0, 128, 128)
	_sprite.texture = atlas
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

	_squash = _squash.lerp(Vector2.ONE, minf(1.0, dt * 14.0))
	_hop_phase += dt * (4.2 if slow_timer > 0.0 else 8.5)
	var move_sp := speed * (0.45 if slow_timer > 0.0 else 1.0)

	if is_mimic:
		_mimic_dir_timer -= dt
		if _mimic_dir_timer <= 0.0:
			var to_center := (arena_rect.get_center() - position).angle()
			_mimic_angle = to_center + randf_range(-1.1, 1.1)
			_mimic_dir_timer = randf_range(0.75, 1.35)
		position += Vector2.from_angle(_mimic_angle) * move_sp * dt
	else:
		var delta := target_pos - position
		var dist := delta.length()
		if _sprite != null:
			_sprite.flip_h = delta.x < 0.0
		if dist > 26.0:
			position += (delta / dist) * move_sp * dt

	position += knockback_vel * dt
	knockback_vel *= exp(-9.0 * dt)
	position.x = clampf(position.x, arena_rect.position.x + 24.0, arena_rect.end.x - 24.0)
	position.y = clampf(position.y, arena_rect.position.y + 24.0, arena_rect.end.y - 24.0)

	if _sprite != null:
		var hop := absf(sin(_hop_phase)) * 5.0
		_sprite.position = Vector2(0.0, -hop)
		_sprite.scale = Vector2(_base_scale * _squash.x, _base_scale * _squash.y)

	queue_redraw()

func take_damage(amount: int, from_pos: Vector2) -> bool:
	if hp <= 0:
		return false
	hp -= maxi(1, amount)
	_flash_timer = 0.095
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("flash_amount", 1.0)
	_squash = Vector2(1.34, 0.70)

	var push := (position - from_pos).normalized()
	if push == Vector2.ZERO:
		push = Vector2.RIGHT
	knockback_vel += push * (76.0 if is_elite else 165.0)

	if hp <= 0:
		died.emit(self)
		queue_free()
		return true
	return false

func _draw() -> void:
	var shadow_col := Color(1.0, 0.82, 0.3, 0.42) if is_mimic else Color(0.18, 0.32, 0.14, 0.36)
	draw_circle(Vector2(0.0, 22.0), radius * 0.78, shadow_col)

	if hp < max_hp or is_elite:
		var bw := 50.0 if is_elite else 38.0
		var bx := -bw * 0.5
		var by := -38.0
		draw_rect(Rect2(bx - 2.0, by - 2.0, bw + 4.0, 8.0), Color("#3d261c"))
		draw_rect(Rect2(bx, by, bw, 4.0), Color("#f6ead2"))
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var fill_col := Color("#ffca4b") if is_mimic else Color("#f06565")
		draw_rect(Rect2(bx, by, ceilf(bw * ratio), 4.0), fill_col)
