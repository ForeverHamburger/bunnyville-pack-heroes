class_name BattleArena
extends Node2D

## Step 2 Playable Prototype: 20-second Sephiria-style sunlit meadow farm loop!
## Features smooth single-finger/mouse cursor control, auto-cast Bunny Knight slashes,
## knockback + white hit flash + screen shake + magnet loot vacuum + post-run summary.

const VIEW_W := 270.0
const VIEW_H := 480.0
const ARENA_RECT := Rect2(8.0, 56.0, 254.0, 382.0)

var _heroes_tex: Texture2D
var _enemies_tex: Texture2D
var _hit_shader: Shader

var _stats: Dictionary = {}
var _elapsed: float = 0.0
var _duration: float = 20.0
var _running: bool = false
var _vacuum_triggered: bool = false

var _cursor_pos: Vector2 = Vector2(135.0, 250.0)
var _target_pos: Vector2 = Vector2(135.0, 250.0)
var _pointer_down: bool = false

var _attack_cd: float = 0.2
var _spawn_timer: float = 0.1
var _mimic_timer: float = 5.5
var _shake_trauma: float = 0.0

var _gold_earned: int = 0
var _crystals_earned: int = 0
var _kills: int = 0
var _combo: int = 0
var _combo_timer: float = 0.0
var _max_combo: int = 0

var _enemies: Array[BattleEnemy] = []
var _orbs: Array[LootOrb] = []
var _slash_fx: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _float_texts: Array[Dictionary] = []
var _daisies: Array[Dictionary] = []
var _pollen: Array[Dictionary] = []

var _camera: Camera2D
var _hero_sprite: Sprite2D
var _hero_bounce: float = 0.0

# Cozy Parchment HUD Nodes
var _hud_layer: CanvasLayer
var _lbl_gold: Label
var _lbl_crystal: Label
var _lbl_timer: Label
var _lbl_kills: Label
var _lbl_banner: Label
var _banner_timer: float = 0.0
var _summary_panel: PanelContainer
var _summary_body: Label

func _ready() -> void:
	_heroes_tex = load("res://assets/sprites/heroes_atlas.png")
	_enemies_tex = load("res://assets/sprites/enemies_atlas.png")
	_hit_shader = load("res://shaders/hit_flash.gdshader")

	_camera = Camera2D.new()
	_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	add_child(_camera)

	_seed_meadow_decor()
	_build_hero_sprite()
	_build_cozy_hud()
	start_run()

func _seed_meadow_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260731
	for i in range(36):
		_daisies.append({
			"pos": Vector2(rng.randf_range(16.0, 254.0), rng.randf_range(68.0, 448.0)),
			"color": Color("#fffdf2") if i % 3 != 0 else (Color("#ffd1dc") if i % 2 == 0 else Color("#fff099")),
			"kind": i % 4,
		})
	for i in range(18):
		_pollen.append({
			"pos": Vector2(rng.randf_range(10.0, 260.0), rng.randf_range(60.0, 455.0)),
			"speed": rng.randf_range(6.0, 14.0),
			"phase": rng.randf() * TAU,
		})

func _build_hero_sprite() -> void:
	_hero_sprite = Sprite2D.new()
	_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var atlas := AtlasTexture.new()
	atlas.atlas = _heroes_tex
	atlas.region = Rect2(0, 0, 48, 48) # Bunny Knight!
	_hero_sprite.texture = atlas
	_hero_sprite.scale = Vector2(0.62, 0.62)
	_hero_sprite.z_index = 10
	add_child(_hero_sprite)

func _make_parchment_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

func _build_cozy_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	# Top Warm Oak & Cream Parchment HUD Bar
	var top_bar := PanelContainer.new()
	top_bar.position = Vector2(6, 6)
	top_bar.size = Vector2(VIEW_W - 12, 44)
	top_bar.add_theme_stylebox_override("panel", _make_parchment_style(Color("#f6ead2"), Color("#7c4b2d"), 2))
	_hud_layer.add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(hbox)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(left_col)

	_lbl_gold = _make_label("G +0", 10, Color("#b86b14"))
	_lbl_crystal = _make_label("◆ +0", 10, Color("#2a82b5"))
	left_col.add_child(_lbl_gold)
	left_col.add_child(_lbl_crystal)

	_lbl_timer = _make_label("20.0s", 14, Color("#3d261c"))
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_timer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(_lbl_timer)

	_lbl_kills = _make_label("击破 0", 10, Color("#5c3a25"))
	_lbl_kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_kills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(_lbl_kills)

	# Floating Alert Banner
	_lbl_banner = _make_label("", 10, Color("#3d261c"))
	_lbl_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banner.position = Vector2(20, 62)
	_lbl_banner.size = Vector2(VIEW_W - 40, 22)
	_lbl_banner.add_theme_stylebox_override("normal", _make_parchment_style(Color(0.98, 0.94, 0.84, 0.92), Color("#d99a41"), 2))
	_lbl_banner.visible = false
	_hud_layer.add_child(_lbl_banner)

	# Post-Run Summary Popup (Cream Parchment + Warm Wood)
	_summary_panel = PanelContainer.new()
	_summary_panel.position = Vector2(22, 118)
	_summary_panel.size = Vector2(VIEW_W - 44, 228)
	_summary_panel.add_theme_stylebox_override("panel", _make_parchment_style(Color("#faf1dc"), Color("#7c4b2d"), 3))
	_summary_panel.visible = false
	_hud_layer.add_child(_summary_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_summary_panel.add_child(vbox)

	var title := _make_label("✦ 兔村草地收割结算 ✦", 13, Color("#7c4b2d"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_summary_body = _make_label("", 10, Color("#3d261c"))
	_summary_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_summary_body)

	var retry_btn := Button.new()
	retry_btn.text = "再刷一局! (20s)"
	retry_btn.custom_minimum_size = Vector2(0, 36)
	retry_btn.add_theme_font_size_override("font_size", 11)
	retry_btn.add_theme_color_override("font_color", Color("#fffdf5"))
	retry_btn.add_theme_stylebox_override("normal", _make_parchment_style(Color("#5fb353"), Color("#3d261c"), 2))
	retry_btn.add_theme_stylebox_override("hover", _make_parchment_style(Color("#73c765"), Color("#3d261c"), 2))
	retry_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		start_run()
	)
	vbox.add_child(retry_btn)

func _make_label(txt: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func start_run() -> void:
	for e in _enemies:
		if is_instance_valid(e):
			e.queue_free()
	for o in _orbs:
		if is_instance_valid(o):
			o.queue_free()
	_enemies.clear()
	_orbs.clear()
	_slash_fx.clear()
	_particles.clear()
	_float_texts.clear()

	_stats = GameState.compute_stats()
	_duration = float(_stats["run_duration"])
	_elapsed = 0.0
	_running = true
	_vacuum_triggered = false
	_summary_panel.visible = false

	_cursor_pos = ARENA_RECT.get_center()
	_target_pos = _cursor_pos
	_gold_earned = 0
	_crystals_earned = 0
	_kills = 0
	_combo = 0
	_combo_timer = 0.0
	_max_combo = 0
	_attack_cd = 0.12
	_spawn_timer = 0.1
	_mimic_timer = 5.5
	_shake_trauma = 0.0

	for i in range(6):
		_spawn_enemy("slime")
	_show_banner("滑动控制白兔骑士 · 自动横扫森系小怪!", 2.0)

func _show_banner(msg: String, dur: float) -> void:
	_lbl_banner.text = msg
	_lbl_banner.visible = true
	_banner_timer = dur

func _input(event: InputEvent) -> void:
	if not _running:
		return
	if event is InputEventScreenTouch:
		_pointer_down = event.pressed
		if event.pressed:
			_set_target(event.position)
	elif event is InputEventScreenDrag:
		_set_target(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_down = event.pressed
		if event.pressed:
			_set_target(event.position)
	elif event is InputEventMouseMotion:
		if _pointer_down or ARENA_RECT.has_point(event.position):
			_set_target(event.position)

func _set_target(p: Vector2) -> void:
	_target_pos.x = clampf(p.x, ARENA_RECT.position.x + 14.0, ARENA_RECT.end.x - 14.0)
	_target_pos.y = clampf(p.y, ARENA_RECT.position.y + 14.0, ARENA_RECT.end.y - 14.0)

func _process(dt: float) -> void:
	# Ambient sunlit pollen drift
	for p in _pollen:
		p["phase"] = float(p["phase"]) + dt * 1.4
		var pos: Vector2 = p["pos"]
		pos.y -= float(p["speed"]) * dt
		pos.x += sin(float(p["phase"])) * 7.0 * dt
		if pos.y < ARENA_RECT.position.y:
			pos.y = ARENA_RECT.end.y
		p["pos"] = pos

	if not _running:
		queue_redraw()
		return

	_elapsed += dt
	var remaining := maxf(0.0, _duration - _elapsed)

	if _banner_timer > 0.0:
		_banner_timer -= dt
		if _banner_timer <= 0.0:
			_lbl_banner.visible = false

	if _combo_timer > 0.0:
		_combo_timer -= dt
		if _combo_timer <= 0.0:
			_combo = 0

	# Camera trauma micro-shake
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - dt * 2.8)
		var mag := _shake_trauma * _shake_trauma * 5.0
		_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		_camera.offset = Vector2.ZERO

	# Smooth responsive hero tracking
	var prev_x := _cursor_pos.x
	_cursor_pos = _cursor_pos.lerp(_target_pos, 1.0 - exp(-18.0 * dt))
	_hero_bounce = maxf(0.0, _hero_bounce - dt * 5.5)
	_hero_sprite.position = _cursor_pos + Vector2(0.0, sin(_elapsed * 7.5) * 1.6)
	var sc := 0.62 * (1.0 + _hero_bounce * 0.22)
	_hero_sprite.scale = Vector2(sc, sc)
	if absf(_cursor_pos.x - prev_x) > 0.25:
		_hero_sprite.flip_h = (_cursor_pos.x < prev_x)

	# Final 1.2s full-screen dandelion magnet vacuum!
	if not _vacuum_triggered and remaining <= 1.25:
		_vacuum_triggered = true
		_show_banner("✦ 全屏微风磁吸收割! ✦", 1.2)
		for o in _orbs:
			if is_instance_valid(o):
				o.magnetized = true

	# Wave & Mimic spawning
	if not _vacuum_triggered:
		_spawn_timer -= dt
		if _spawn_timer <= 0.0 and _enemies.size() < 42:
			var batch := 2 if _elapsed > 10.0 else 1
			for _i in range(batch):
				_spawn_enemy(_pick_wave_enemy())
			var intensity := 1.0 + (_elapsed / maxf(15.0, _duration)) * 1.8
			_spawn_timer = maxf(0.25, 0.72 / intensity)

		_mimic_timer -= dt
		if _mimic_timer <= 0.0:
			if randf() < float(_stats["mimic_chance"]):
				_spawn_enemy("mimic")
				AudioManager.play_mimic()
				_show_banner("👑 眨眼宝箱怪出现! 快敲开它!", 2.0)
			_mimic_timer = 7.2

	# Auto-cast Bunny Knight Sky-Blue Crescent Slash
	_attack_cd -= dt * float(_stats["attack_speed_mult"])
	if _attack_cd <= 0.0 and not _enemies.is_empty():
		if _cast_bunny_slash():
			_attack_cd = 0.72
			_hero_bounce = 1.0
		else:
			_attack_cd = 0.1

	# Step enemies
	for i in range(_enemies.size() - 1, -1, -1):
		var e := _enemies[i]
		if not is_instance_valid(e) or e.hp <= 0:
			_enemies.remove_at(i)
			continue
		e.step_enemy(dt, _cursor_pos, ARENA_RECT)

	# Step loot orbs
	var mag_r := float(_stats["magnet_radius"])
	var pull_sp := float(_stats["magnet_pull_speed"])
	for i in range(_orbs.size() - 1, -1, -1):
		var o := _orbs[i]
		if not is_instance_valid(o):
			_orbs.remove_at(i)
			continue
		if o.step_orb(dt, _cursor_pos, mag_r, pull_sp, _vacuum_triggered, ARENA_RECT):
			if o.kind == "coin":
				_gold_earned += o.value
				AudioManager.play_coin()
			else:
				_crystals_earned += o.value
				AudioManager.play_crystal()
			o.queue_free()
			_orbs.remove_at(i)

	# Step visual slash FX, particles & floating numbers
	for i in range(_slash_fx.size() - 1, -1, -1):
		_slash_fx[i]["life"] = float(_slash_fx[i]["life"]) - dt
		if float(_slash_fx[i]["life"]) <= 0.0:
			_slash_fx.remove_at(i)

	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p["life"] = float(p["life"]) - dt
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		p["vel"] = Vector2(p["vel"]) + Vector2(0.0, 120.0) * dt
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)

	for i in range(_float_texts.size() - 1, -1, -1):
		var ft := _float_texts[i]
		ft["life"] = float(ft["life"]) - dt
		ft["pos"] = Vector2(ft["pos"]) + Vector2(0.0, -34.0) * dt
		if float(ft["life"]) <= 0.0:
			_float_texts.remove_at(i)

	# Update HUD
	_lbl_gold.text = "G +%d" % _gold_earned
	_lbl_crystal.text = "◆ +%d" % _crystals_earned
	_lbl_timer.text = "%.1fs" % remaining
	_lbl_timer.add_theme_color_override("font_color", Color("#d94848") if remaining <= 5.0 else Color("#3d261c"))
	_lbl_kills.text = ("%d连击!" % _combo) if _combo >= 3 else ("击破 %d" % _kills)

	if _elapsed >= _duration:
		_finish_run()

	queue_redraw()

func _pick_wave_enemy() -> String:
	var pool: Array[String] = ["slime", "slime", "slime"]
	if _elapsed >= 2.0:
		pool.append_array(["mushroom", "mushroom"])
	if _elapsed >= 5.0:
		pool.append_array(["bat", "bat"])
	if _elapsed >= 9.0:
		pool.append("golem")
	if _elapsed >= 13.0:
		pool.append("acorn")
	return pool[randi() % pool.size()]

func _spawn_enemy(type_id: String) -> void:
	var e := BattleEnemy.new()
	var time_scale := 1.0 + (_elapsed / 24.0) * 0.6
	e.setup(type_id, _enemies_tex, _hit_shader, time_scale)
	var edge := randi() % 4
	match edge:
		0: e.position = Vector2(randf_range(20.0, 250.0), ARENA_RECT.position.y - 6.0)
		1: e.position = Vector2(randf_range(20.0, 250.0), ARENA_RECT.end.y + 6.0)
		2: e.position = Vector2(ARENA_RECT.position.x - 6.0, randf_range(80.0, 430.0))
		_: e.position = Vector2(ARENA_RECT.end.x + 6.0, randf_range(80.0, 430.0))
	e.died.connect(_on_enemy_died)
	add_child(e)
	_enemies.append(e)

func _cast_bunny_slash() -> bool:
	var nearest: BattleEnemy = null
	var best_d2 := 98.0 * 98.0
	for e in _enemies:
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		var d2 := _cursor_pos.distance_squared_to(e.position)
		if d2 < best_d2:
			best_d2 = d2
			nearest = e
	if nearest == null:
		return false

	var angle := (_cursor_pos.direction_to(nearest.position)).angle()
	var slash_r := 58.0
	_slash_fx.append({
		"pos": _cursor_pos,
		"angle": angle,
		"radius": slash_r,
		"life": 0.22,
		"max_life": 0.22,
	})
	AudioManager.play_slash()

	var base_dmg := 26.0 * float(_stats["damage_mult"])
	var crit_chance := float(_stats["crit_chance"])
	var crit_mult := float(_stats["crit_mult"])

	for e in _enemies.duplicate():
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		var dist := _cursor_pos.distance_to(e.position)
		if dist <= slash_r + e.radius:
			var ang_diff := absf(angle_difference(angle, _cursor_pos.direction_to(e.position).angle()))
			if ang_diff <= 1.35 or dist < 24.0:
				var is_crit := randf() < crit_chance
				var dmg := int(round(base_dmg * (crit_mult if is_crit else 1.0)))
				e.take_damage(dmg, _cursor_pos)
				AudioManager.play_hit(is_crit)
				if is_crit:
					_shake_trauma = minf(1.0, _shake_trauma + 0.22)
				_float_texts.append({
					"pos": e.position + Vector2(randf_range(-6.0, 6.0), -14.0),
					"text": ("%d!" % dmg) if is_crit else ("%d" % dmg),
					"color": Color("#ffca4b") if is_crit else Color("#fffdf5"),
					"life": 0.55 if is_crit else 0.42,
				})
				for _k in range(5 if is_crit else 3):
					_particles.append({
						"pos": e.position,
						"vel": Vector2.from_angle(randf() * TAU) * randf_range(30.0, 80.0),
						"color": Color("#ffca4b") if is_crit else e.accent_color,
						"size": 3.0 if is_crit else 2.0,
						"life": randf_range(0.22, 0.36),
					})
	return true

func _on_enemy_died(e: BattleEnemy) -> void:
	_kills += 1
	_combo += 1
	_combo_timer = 2.4
	_max_combo = maxi(_max_combo, _combo)
	AudioManager.play_kill()
	if e.is_elite:
		_shake_trauma = minf(1.0, _shake_trauma + (0.55 if e.is_mimic else 0.28))

	for _k in range(18 if e.is_mimic else 8):
		_particles.append({
			"pos": e.position,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(35.0, 100.0) + Vector2(0.0, -24.0),
			"color": Color("#fff7cc") if _k % 3 == 0 else e.accent_color,
			"size": 3.0 if e.is_mimic else 2.5,
			"life": randf_range(0.32, 0.55),
		})

	var total_gold := maxi(1, int(round(float(e.gold_drop) * float(_stats["gold_mult"]))))
	var pieces := 12 if e.is_mimic else (5 if e.is_elite else mini(3, maxi(1, total_gold / 3)))
	var per_coin := maxi(1, total_gold / pieces)
	for i in range(pieces):
		var orb := LootOrb.new()
		orb.position = e.position
		var val := maxi(1, total_gold - per_coin * (pieces - 1)) if i == pieces - 1 else per_coin
		orb.setup("coin", val, Vector2.from_angle(randf() * TAU) * randf_range(38.0, 82.0) + Vector2(0.0, -34.0), _vacuum_triggered)
		add_child(orb)
		_orbs.append(orb)

	if randf() < minf(1.0, e.crystal_chance * float(_stats["crystal_mult"])):
		var total_c := maxi(1, int(round(float(e.crystal_amount) * float(_stats["crystal_mult"]))))
		var c_orb := LootOrb.new()
		c_orb.position = e.position
		c_orb.setup("crystal", total_c, Vector2.from_angle(randf() * TAU) * randf_range(40.0, 75.0) + Vector2(0.0, -40.0), _vacuum_triggered)
		add_child(c_orb)
		_orbs.append(c_orb)

func _finish_run() -> void:
	_running = false
	for o in _orbs:
		if is_instance_valid(o):
			if o.kind == "coin":
				_gold_earned += o.value
			else:
				_crystals_earned += o.value
			o.queue_free()
	_orbs.clear()
	AudioManager.play_finish()

	var is_best := GameState.record_run_result(_gold_earned, _crystals_earned, _kills)
	var best_line := "★ 刷新历史最高金币纪录! ★\n" if is_best else ""
	_summary_body.text = "%s本局获得金币: +%d\n本局获得魔晶: +%d\n击破森系怪物: %d 只\n最高连击: %d 连击\n\n总库存: %d 金币 / %d 魔晶" % [
		best_line,
		_gold_earned,
		_crystals_earned,
		_kills,
		_max_combo,
		int(GameState.save_data["gold"]),
		int(GameState.save_data["crystals"]),
	]
	_summary_panel.visible = true

func _draw() -> void:
	# 1. Sunlit Sephiria Meadow Floor Tiles
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("#63ad56"))
	var tile := 24.0
	for ty in range(int(ARENA_RECT.position.y), int(ARENA_RECT.end.y), int(tile)):
		for tx in range(int(ARENA_RECT.position.x), int(ARENA_RECT.end.x), int(tile)):
			var h := ((tx / 24) * 19 + (ty / 24) * 31) & 7
			var col := Color("#7cc96b") if h < 3 else (Color("#70be60") if h < 6 else Color("#87d472"))
			draw_rect(Rect2(tx, ty, tile - 1.0, tile - 1.0), col)

	# Cozy stepping stones & meadow daisies
	draw_circle(Vector2(135.0, 250.0), 36.0, Color(0.95, 0.90, 0.72, 0.25))
	for d in _daisies:
		var dp: Vector2 = d["pos"]
		draw_rect(Rect2(dp.x - 1.0, dp.y - 1.0, 3.0, 3.0), d["color"])
		draw_rect(Rect2(dp.x, dp.y, 1.0, 1.0), Color("#ffca4b"))

	# Warm wooden garden border fence
	draw_rect(Rect2(ARENA_RECT.position.x - 2, ARENA_RECT.position.y - 2, ARENA_RECT.size.x + 4, ARENA_RECT.size.y + 4), Color("#7c4b2d"), false, 3.0)

	# 2. Magnet Pickup Radius Ring
	var mag_r := float(_stats.get("magnet_radius", 52.0))
	draw_arc(_cursor_pos, mag_r, 0.0, TAU, 36, Color(1.0, 0.96, 0.78, 0.45), 1.2)

	# 3. Sky-Blue Fresh Sword Slash Arcs
	for fx in _slash_fx:
		var t := 1.0 - float(fx["life"]) / float(fx["max_life"])
		var alpha := maxf(0.0, 1.0 - t)
		var ang: float = fx["angle"]
		draw_arc(fx["pos"], float(fx["radius"]), ang - 1.15, ang + 1.15, 20, Color(0.45, 0.88, 1.0, alpha), 6.0 * (1.0 - t * 0.4))
		draw_arc(fx["pos"], float(fx["radius"]) - 2.0, ang - 0.95, ang + 0.95, 16, Color(1.0, 1.0, 1.0, alpha), 2.0)

	# 4. Crisp Pixel Particles & Sunlit Dandelion Motes
	for p in _particles:
		var s := float(p["size"])
		draw_rect(Rect2(Vector2(p["pos"]) - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), p["color"])
	for m in _pollen:
		draw_rect(Rect2(Vector2(m["pos"]), Vector2(2.0, 2.0)), Color(1.0, 0.98, 0.82, 0.55))

	# 5. Floating Damage Numbers
	var font := ThemeDB.fallback_font
	for ft in _float_texts:
		var p: Vector2 = ft["pos"]
		draw_string(font, p + Vector2(1, 1), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color("#3d261c"))
		draw_string(font, p, String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 10, ft["color"])
