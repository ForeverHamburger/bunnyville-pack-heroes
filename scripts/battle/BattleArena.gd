class_name BattleArena
extends Node2D

## Soul Knight Prequel x Sephiria HD (540x960) 20-Second Sunlit Meadow Battle Engine!
## Stage 1 + Stage 2 Full Pixel Animation & Juice Overhaul:
## - 6-hero seamless 6-frame pixel animations (idle blink, 4-step run, attack lunge)
## - 60fps independent pixel weapon swings (anticipation -> strike -> follow-through)
## - Elastic facing flip, footstep cozy pixel dust puffs, high-speed/combo pixel afterimages
## - 6-enemy 4-frame seamless pixel animations + pop smoke clouds + bouncy pixel chunks
## - Full pixel-art sprite-sheet VFX for all 6 skills + crit hitstop + outlined pop numbers!

signal request_packs
signal request_talents
signal request_hub

const VIEW_W := 540.0
const VIEW_H := 960.0
const ARENA_RECT := Rect2(14.0, 108.0, 512.0, 814.0)
const VFX_FRAME_SIZE := 96.0
const RUN_CYCLE := [2, 3, 4, 3]

var _heroes_anim_tex: Texture2D
var _enemies_anim_tex: Texture2D
var _weapons_tex: Texture2D
var _vfx_tex: Texture2D
var _hit_shader: Shader

var _stats: Dictionary = {}
var _elapsed: float = 0.0
var _duration: float = 20.0
var _running: bool = false
var _vacuum_triggered: bool = false
var _starfall_triggered: bool = false

var _cursor_pos: Vector2 = Vector2(270.0, 510.0)
var _target_pos: Vector2 = Vector2(270.0, 510.0)
var _pointer_down: bool = false

var _spawn_timer: float = 0.1
var _mimic_timer: float = 5.5
var _next_uid: int = 1
var _shake_trauma: float = 0.0
var _hitstop_timer: float = 0.0
var _hitstop_cd: float = 0.0

var _gold_earned: int = 0
var _crystals_earned: int = 0
var _kills: int = 0
var _mimics_slain: int = 0
var _combo: int = 0
var _combo_timer: float = 0.0
var _max_combo: int = 0

var _squad: Array[Dictionary] = []
var _enemies: Array[BattleEnemy] = []
var _orbs: Array[LootOrb] = []
var _projectiles: Array[Dictionary] = []
var _fx: Array[Dictionary] = []
var _vfx_anims: Array[Dictionary] = []
var _afterimages: Array[Dictionary] = []
var _dust_puffs: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _float_texts: Array[Dictionary] = []
var _daisies: Array[Dictionary] = []
var _pollen: Array[Dictionary] = []

var _camera: Camera2D
var _hud_layer: CanvasLayer
var _lbl_gold: Label
var _lbl_crystal: Label
var _lbl_timer: Label
var _timer_bar: ProgressBar
var _lbl_kills: Label
var _lbl_banner: Label
var _banner_timer: float = 0.0
var _summary_backdrop: ColorRect
var _summary_body: Label

func _ready() -> void:
	_heroes_anim_tex = load("res://assets/sprites/heroes_anim.png")
	_enemies_anim_tex = load("res://assets/sprites/enemies_anim.png")
	_weapons_tex = load("res://assets/sprites/weapons_atlas.png")
	_vfx_tex = load("res://assets/sprites/vfx_atlas.png")
	_hit_shader = load("res://shaders/hit_flash.gdshader")

	_camera = Camera2D.new()
	_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	add_child(_camera)

	_seed_meadow_decor()
	_build_hud()
	start_run()

func _seed_meadow_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260731
	for i in range(48):
		_daisies.append({
			"pos": Vector2(rng.randf_range(34.0, 506.0), rng.randf_range(130.0, 895.0)),
			"color": Color("#fffdf2") if i % 3 != 0 else (Color("#ffd1dc") if i % 2 == 0 else Color("#fff099")),
			"phase": rng.randf() * TAU,
		})
	for i in range(20):
		_pollen.append({
			"pos": Vector2(rng.randf_range(24.0, 516.0), rng.randf_range(120.0, 910.0)),
			"speed": rng.randf_range(14.0, 30.0),
			"phase": rng.randf() * TAU,
		})

func _make_style(bg: Color, border: Color, bw: int = 3, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _make_label(txt: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func _make_button(txt: String, bg: Color, hover_bg: Color, font_size: int = 20, txt_col: Color = Color("#fffef8")) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, txt_col)
	var n := _make_style(bg, Color("#3d261c"), 3, 10)
	var h := _make_style(hover_bg, Color("#3d261c"), 3, 10)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", n)
	b.add_theme_stylebox_override("focus", n)
	return b

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var top := PanelContainer.new()
	top.position = Vector2(10, 10)
	top.size = Vector2(VIEW_W - 20, 88)
	top.add_theme_stylebox_override("panel", _make_style(Color("#f8eed8"), Color("#8c583a"), 3, 10))
	_hud_layer.add_child(top)

	var hb := HBoxContainer.new()
	top.add_child(hb)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(left)
	_lbl_gold = _make_label("金币 +0", 20, Color("#b86812"))
	_lbl_crystal = _make_label("魔晶 +0", 20, Color("#217eb3"))
	left.add_child(_lbl_gold)
	left.add_child(_lbl_crystal)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 6)
	hb.add_child(center)
	_lbl_timer = _make_label("20.0s", 28, Color("#3d261c"))
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_lbl_timer)

	_timer_bar = ProgressBar.new()
	_timer_bar.min_value = 0.0
	_timer_bar.max_value = 100.0
	_timer_bar.value = 100.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(170, 14)
	_timer_bar.add_theme_stylebox_override("background", _make_style(Color("#dfd1b4"), Color("#3d261c"), 2, 4))
	_timer_bar.add_theme_stylebox_override("fill", _make_style(Color("#5cb85c"), Color("#3d261c"), 0, 3))
	center.add_child(_timer_bar)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(right)
	_lbl_kills = _make_label("击破 0", 20, Color("#5c3a25"))
	_lbl_kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_lbl_kills)

	var bot := PanelContainer.new()
	bot.position = Vector2(0, VIEW_H - 36)
	bot.size = Vector2(VIEW_W, 36)
	bot.add_theme_stylebox_override("panel", _make_style(Color("#6e452b"), Color("#3d261c"), 2, 0))
	_hud_layer.add_child(bot)
	var tip := _make_label("单指滑动 / 移动鼠标操控兔村小队 · 已解锁伙伴全自动连招", 15, Color("#fff6de"))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot.add_child(tip)

	_lbl_banner = _make_label("", 20, Color("#3d261c"))
	_lbl_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banner.position = Vector2(36, 118)
	_lbl_banner.size = Vector2(VIEW_W - 72, 44)
	_lbl_banner.add_theme_stylebox_override("normal", _make_style(Color(0.99, 0.95, 0.85, 0.95), Color("#c98838"), 3, 10))
	_lbl_banner.visible = false
	_hud_layer.add_child(_lbl_banner)

	_summary_backdrop = ColorRect.new()
	_summary_backdrop.position = Vector2.ZERO
	_summary_backdrop.size = Vector2(VIEW_W, VIEW_H)
	_summary_backdrop.color = Color(0.15, 0.22, 0.14, 0.62)
	_summary_backdrop.visible = false
	_hud_layer.add_child(_summary_backdrop)

	var panel := PanelContainer.new()
	panel.position = Vector2(36, 185)
	panel.size = Vector2(VIEW_W - 72, 570)
	panel.add_theme_stylebox_override("panel", _make_style(Color("#faf1dc"), Color("#8c583a"), 4, 14))
	_summary_backdrop.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	var title := _make_label("❖ 兔村草地收割结算 ❖", 28, Color("#5c361e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	_summary_body = _make_label("", 20, Color("#3d261c"))
	_summary_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_summary_body)

	var btn_again := _make_button("▶ 再刷一局!", Color("#5cb85c"), Color("#72cc6f"), 22)
	btn_again.custom_minimum_size = Vector2(0, 62)
	btn_again.pressed.connect(func() -> void:
		AudioManager.play_click()
		start_run()
	)
	vb.add_child(btn_again)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var btn_packs := _make_button("❖ 去撕卡包!", Color("#4ea8de"), Color("#6dc0f2"), 20)
	btn_packs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_packs.custom_minimum_size = Vector2(0, 56)
	btn_packs.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_packs.emit()
	)
	row.add_child(btn_packs)

	var btn_talents := _make_button("★ 点亮星盘!", Color("#eb7fb0"), Color("#f599c3"), 20)
	btn_talents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_talents.custom_minimum_size = Vector2(0, 56)
	btn_talents.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_talents.emit()
	)
	row.add_child(btn_talents)

	var btn_hub := _make_button("返回草地大厅", Color("#c9a679"), Color("#d9b98f"), 18, Color("#3d261c"))
	btn_hub.custom_minimum_size = Vector2(0, 48)
	btn_hub.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_hub.emit()
	)
	vb.add_child(btn_hub)

func start_run() -> void:
	for e in _enemies:
		if is_instance_valid(e): e.queue_free()
	for o in _orbs:
		if is_instance_valid(o): o.queue_free()
	for m in _squad:
		if is_instance_valid(m["sprite"]): m["sprite"].queue_free()
		if is_instance_valid(m["weapon"]): m["weapon"].queue_free()
	_enemies.clear()
	_orbs.clear()
	_squad.clear()
	_projectiles.clear()
	_fx.clear()
	_vfx_anims.clear()
	_afterimages.clear()
	_dust_puffs.clear()
	_particles.clear()
	_float_texts.clear()

	_stats = GameState.compute_stats()
	_duration = float(_stats["run_duration"])
	_elapsed = 0.0
	_running = true
	_vacuum_triggered = false
	_starfall_triggered = false
	_summary_backdrop.visible = false

	_cursor_pos = ARENA_RECT.get_center()
	_target_pos = _cursor_pos
	_gold_earned = 0
	_crystals_earned = 0
	_kills = 0
	_mimics_slain = 0
	_combo = 0
	_combo_timer = 0.0
	_max_combo = 0
	_spawn_timer = 0.08
	_mimic_timer = maxf(3.8, 7.2 - float(_stats["mimic_chance"]) * 5.0)
	_shake_trauma = 0.0
	_hitstop_timer = 0.0
	_hitstop_cd = 0.0

	# Spawn ALL unlocked woodland heroes with 6-frame body + 60fps independent pixel weapon!
	var unlocked := GameState.get_unlocked_heroes()
	for i in range(unlocked.size()):
		var hid := unlocked[i]
		var def: Dictionary = GameState.HERO_DEFS[hid]
		var h_idx := int(def["idx"])

		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var atlas := AtlasTexture.new()
		atlas.atlas = _heroes_anim_tex
		atlas.region = Rect2(h_idx * 128, 0, 128, 128)
		sp.texture = atlas
		sp.scale = Vector2(0.50, 0.50)
		sp.z_index = 12
		add_child(sp)

		# Independent 60fps Soul Knight Prequel weapon sprite!
		var wsp := Sprite2D.new()
		wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var watlas := AtlasTexture.new()
		watlas.atlas = _weapons_tex
		watlas.region = Rect2(h_idx * 64, 0, 64, 64)
		wsp.texture = watlas
		wsp.scale = Vector2(0.82, 0.82)
		wsp.z_index = 14
		wsp.visible = false
		add_child(wsp)

		_squad.append({
			"id": hid,
			"idx": h_idx,
			"accent": Color(def["accent"]),
			"cd": 0.12 + i * 0.12,
			"bounce": 0.0,
			"pos": _cursor_pos,
			"prev_pos": _cursor_pos,
			"sprite": sp,
			"atlas": atlas,
			"weapon": wsp,
			"facing": 1.0,
			"target_facing": 1.0,
			"anim_t": randf() * 3.0,
			"blink_cd": randf_range(1.2, 3.2),
			"blink_t": 0.0,
			"attack_t": 0.0,
			"swing_p": 1.0,
			"swing_ang": 0.0,
			"swing_dir": 1.0,
			"cur_row": 0,
			"dust_cd": 0.0,
			"afterimage_cd": 0.0,
		})

	for _i in range(7):
		_spawn_enemy("slime")
	_show_banner("兔村草地开刷 · 滑动操控 %d 位伙伴横扫小怪!" % _squad.size(), 2.0)

func _show_banner(msg: String, dur: float) -> void:
	_lbl_banner.text = msg
	_lbl_banner.visible = true
	_banner_timer = dur

func _spawn_vfx_anim(row: int, pos: Vector2, rot: float, sc: float, dur: float, start_frame: int = 0, frame_count: int = 5, tint: Color = Color.WHITE) -> void:
	_vfx_anims.append({
		"row": row,
		"pos": pos,
		"rot": rot,
		"scale": sc,
		"life": dur,
		"max_life": dur,
		"start_frame": start_frame,
		"frame_count": frame_count,
		"tint": tint,
	})

func _input(event: InputEvent) -> void:
	if not _running:
		return
	if event is InputEventScreenTouch:
		_pointer_down = event.pressed
		if event.pressed: _set_target(event.position)
	elif event is InputEventScreenDrag:
		_set_target(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_down = event.pressed
		if event.pressed: _set_target(event.position)
	elif event is InputEventMouseMotion:
		if _pointer_down or ARENA_RECT.has_point(event.position):
			_set_target(event.position)

func _set_target(p: Vector2) -> void:
	_target_pos.x = clampf(p.x, ARENA_RECT.position.x + 28.0, ARENA_RECT.end.x - 28.0)
	_target_pos.y = clampf(p.y, ARENA_RECT.position.y + 28.0, ARENA_RECT.end.y - 28.0)

func _process(dt: float) -> void:
	for p in _pollen:
		p["phase"] = float(p["phase"]) + dt * 1.4
		var pos: Vector2 = p["pos"]
		pos.y -= float(p["speed"]) * dt
		pos.x += sin(float(p["phase"])) * 14.0 * dt
		if pos.y < ARENA_RECT.position.y:
			pos.y = ARENA_RECT.end.y
		p["pos"] = pos

	if not _running:
		queue_redraw()
		return

	# Crisp Soul Knight Prequel Hitstop (26ms brief freeze on big crits with cooldown guard)
	if _hitstop_cd > 0.0:
		_hitstop_cd = maxf(0.0, _hitstop_cd - dt)
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - dt)
		if _shake_trauma > 0.0:
			var mag := _shake_trauma * _shake_trauma * 10.0
			_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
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

	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - dt * 3.0)
		var mag := _shake_trauma * _shake_trauma * 9.5
		_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		_camera.offset = Vector2.ZERO

	# Smooth cursor & Soul Knight Prequel multi-frame hero squad animation!
	_cursor_pos = _cursor_pos.lerp(_target_pos, 1.0 - exp(-18.0 * dt))
	var cnt := _squad.size()
	for i in range(cnt):
		var m := _squad[i]
		var target_m := _cursor_pos
		if cnt > 1:
			var orbit_r := 38.0 if cnt <= 3 else 48.0
			var ang := _elapsed * 1.45 + (float(i) * TAU / float(cnt))
			target_m = _cursor_pos + Vector2(cos(ang) * orbit_r, sin(ang) * orbit_r * 0.78)

		var prev_p: Vector2 = m["pos"]
		m["prev_pos"] = prev_p
		m["pos"] = target_m
		var vel := (target_m - prev_p) / maxf(0.001, dt)
		var spd := vel.length()

		if absf(vel.x) > 12.0:
			m["target_facing"] = -1.0 if vel.x < 0.0 else 1.0
		m["facing"] = lerpf(float(m["facing"]), float(m["target_facing"]), minf(1.0, dt * 20.0))
		var f_mag := maxf(0.28, absf(float(m["facing"])))
		var f_sign := -1.0 if float(m["facing"]) < 0.0 else 1.0

		m["bounce"] = maxf(0.0, float(m["bounce"]) - dt * 5.2)
		m["attack_t"] = maxf(0.0, float(m["attack_t"]) - dt)

		# 6-frame seamless animation state machine (Attack > Run > Idle + Blink)
		var row := 0
		if float(m["attack_t"]) > 0.0:
			row = 5
		elif spd > 24.0:
			m["anim_t"] = float(m["anim_t"]) + dt * clampf(9.0 + spd * 0.015, 9.0, 15.0)
			row = RUN_CYCLE[int(floor(float(m["anim_t"]))) % RUN_CYCLE.size()]
			# Footstep cozy dust puff!
			m["dust_cd"] = float(m["dust_cd"]) - dt
			if float(m["dust_cd"]) <= 0.0:
				m["dust_cd"] = 0.145
				_dust_puffs.append({
					"pos": target_m + Vector2(-vel.normalized().x * 10.0, 22.0),
					"vel": Vector2(randf_range(-16.0, 16.0), randf_range(-24.0, -8.0)),
					"life": 0.28,
					"max_life": 0.28,
					"scale": randf_range(0.24, 0.34),
				})
		else:
			if float(m["blink_t"]) > 0.0:
				m["blink_t"] = float(m["blink_t"]) - dt
				row = 1
			else:
				m["blink_cd"] = float(m["blink_cd"]) - dt
				if float(m["blink_cd"]) <= 0.0:
					m["blink_t"] = 0.24
					m["blink_cd"] = randf_range(2.2, 4.0)
					row = 1
				else:
					row = 0

		if row != int(m["cur_row"]):
			m["cur_row"] = row
			var at := m["atlas"] as AtlasTexture
			at.region = Rect2(int(m["idx"]) * 128, row * 128, 128, 128)

		# High-speed dash / high-combo pixel afterimage!
		m["afterimage_cd"] = float(m["afterimage_cd"]) - dt
		if (spd > 210.0 or _combo >= 8 or float(m["attack_t"]) > 0.05) and float(m["afterimage_cd"]) <= 0.0:
			m["afterimage_cd"] = 0.085
			_afterimages.append({
				"idx": int(m["idx"]),
				"row": row,
				"pos": target_m,
				"flip_x": f_sign < 0.0,
				"color": Color(m["accent"]),
				"life": 0.20,
				"max_life": 0.20,
			})

		var sp := m["sprite"] as Sprite2D
		var lean := clampf(vel.x * 0.00045, -0.11, 0.11)
		sp.position = target_m + Vector2(0.0, -float(m["bounce"]) * 5.0)
		var sc := 0.50 * (1.0 + float(m["bounce"]) * 0.16)
		sp.scale = Vector2(sc * f_mag * f_sign, sc * (1.0 + float(m["bounce"]) * 0.06))
		sp.rotation = lean

		# 60fps Soul Knight Prequel Independent Weapon Swing Animation!
		var wsp := m["weapon"] as Sprite2D
		var sp_prog := float(m["swing_p"])
		if sp_prog < 1.0:
			sp_prog = minf(1.0, sp_prog + dt / 0.28)
			m["swing_p"] = sp_prog
			var base_a := float(m["swing_ang"])
			var sdir := float(m["swing_dir"])
			var hid := String(m["id"])
			var w_rot := base_a
			var w_dist := 28.0
			var w_alpha := 0.94
			var w_sc := 0.56

			if hid == "bunny_knight" or hid == "cat_rogue":
				# Wide 170-deg crisp sword/dagger slash!
				if sp_prog < 0.20:
					var k := sp_prog / 0.20
					w_rot = base_a - sdir * lerpf(0.5, 1.35, k)
					w_dist = lerpf(24.0, 20.0, k)
				elif sp_prog < 0.58:
					var k := (sp_prog - 0.20) / 0.38
					var ease_out := 1.0 - pow(1.0 - k, 3.0)
					w_rot = base_a + sdir * lerpf(-1.35, 1.40, ease_out)
					w_dist = lerpf(28.0, 38.0, sin(k * PI))
					w_sc = 0.66
				else:
					var k := (sp_prog - 0.58) / 0.42
					w_rot = base_a + sdir * lerpf(1.40, 1.15, k)
					w_dist = lerpf(32.0, 24.0, k)
					w_alpha = (1.0 - k) * 0.9
			else:
				# Bow pullback / Staff cast thrust / Flask toss!
				if sp_prog < 0.24:
					var k := sp_prog / 0.24
					w_dist = lerpf(26.0, 18.0, k)
					w_rot = base_a - sdir * 0.25 * k
				elif sp_prog < 0.60:
					var k := (sp_prog - 0.24) / 0.36
					w_dist = lerpf(18.0, 36.0, 1.0 - pow(1.0 - k, 3.0))
					w_rot = base_a + sdir * (0.18 if hid != "red_panda" else 0.75 * k)
					w_sc = 0.64
				else:
					var k := (sp_prog - 0.60) / 0.40
					w_dist = lerpf(36.0, 26.0, k)
					w_alpha = (1.0 - k) * 0.9

			wsp.visible = w_alpha > 0.02
			wsp.position = target_m + Vector2.from_angle(w_rot) * w_dist
			wsp.rotation = w_rot
			wsp.scale = Vector2(w_sc, w_sc * (1.0 if cos(w_rot) >= 0.0 else -1.0))
			wsp.modulate = Color(1.0, 1.0, 1.0, w_alpha)
		else:
			wsp.visible = false

	# Opening Starfall Talent!
	var sf_count := int(_stats["starfall_count"])
	if not _starfall_triggered and sf_count > 0 and _elapsed >= 0.4:
		_starfall_triggered = true
		_show_banner("☀ 开局烈阳星陨降临!", 1.6)
		for i in range(sf_count):
			_fx.append({
				"kind": "meteor",
				"sx": randf_range(90.0, VIEW_W - 90.0),
				"sy": ARENA_RECT.position.y - 60.0,
				"tx": randf_range(70.0, VIEW_W - 70.0),
				"ty": randf_range(ARENA_RECT.position.y + 80.0, ARENA_RECT.end.y - 80.0),
				"life": 0.42 + i * 0.08,
				"max_life": 0.42 + i * 0.08,
				"impacted": false,
				"dmg": 68.0 * float(_stats["damage_mult"]),
				"radius": 88.0,
			})

	# Final 1.25s full-screen magnet vacuum
	if not _vacuum_triggered and remaining <= 1.25:
		_vacuum_triggered = true
		_show_banner("❖ 全屏微风磁吸收割! ❖", 1.2)
		for o in _orbs:
			if is_instance_valid(o):
				o.magnetized = true

	# Spawning
	if not _vacuum_triggered:
		_spawn_timer -= dt
		if _spawn_timer <= 0.0 and _enemies.size() < 44:
			var batch := 2 if _elapsed > 9.0 else 1
			for _b in range(batch):
				_spawn_enemy(_pick_wave_enemy())
			var intensity := 1.0 + (_elapsed / maxf(15.0, _duration)) * 1.9
			_spawn_timer = maxf(0.24, 0.70 / intensity)

		_mimic_timer -= dt
		if _mimic_timer <= 0.0:
			if randf() < float(_stats["mimic_chance"]):
				_spawn_enemy("mimic")
				AudioManager.play_mimic()
				_show_banner("★ 眨眼宝箱怪出没! 快敲开它!", 2.0)
			_mimic_timer = maxf(4.5, 7.6 - float(_stats["mimic_chance"]) * 4.0)

	# All 6 unlocked heroes auto-cast!
	var frenzy := minf(0.60, float(_combo / 10) * float(_stats["frenzy_per_10"]))
	var total_haste := float(_stats["attack_speed_mult"]) + frenzy
	for m in _squad:
		m["cd"] = float(m["cd"]) - dt * total_haste
		if float(m["cd"]) <= 0.0 and not _enemies.is_empty():
			var hid := String(m["id"])
			var def: Dictionary = GameState.HERO_DEFS[hid]
			var stars := int(GameState.save_data["heroes"][hid]["stars"])
			var cast_res := _cast_hero_skill(hid, Vector2(m["pos"]), stars)
			if bool(cast_res["cast"]):
				m["cd"] = float(def["cd"]) * GameState.get_hero_star_cd_mult(stars)
				m["bounce"] = 1.0
				m["attack_t"] = 0.16
				m["swing_p"] = 0.0
				m["swing_ang"] = float(cast_res["angle"])
				m["swing_dir"] = -float(m["swing_dir"])
				if absf(cos(float(cast_res["angle"]))) > 0.15:
					m["target_facing"] = 1.0 if cos(float(cast_res["angle"])) >= 0.0 else -1.0
			else:
				m["cd"] = 0.12

	_step_projectiles(dt)
	_step_fx(dt)
	_step_vfx_and_trails(dt)
	_step_enemies(dt)
	_step_orbs(dt)
	_step_particles_and_texts(dt)

	# HUD refresh
	_lbl_gold.text = "金币 +%d" % _gold_earned
	_lbl_crystal.text = "魔晶 +%d" % _crystals_earned
	_lbl_timer.text = "%.1fs" % remaining
	_lbl_timer.add_theme_color_override("font_color", Color("#d94141") if remaining <= 5.0 else Color("#3d261c"))
	_timer_bar.value = (remaining / maxf(1.0, _duration)) * 100.0
	_lbl_kills.text = ("%d 连击!" % _combo) if _combo >= 3 else ("击破 %d" % _kills)

	if _elapsed >= _duration:
		_finish_run()

	queue_redraw()

func _pick_wave_enemy() -> String:
	var pool: Array[String] = ["slime", "slime", "slime"]
	if _elapsed >= 2.0: pool.append_array(["mushroom", "mushroom"])
	if _elapsed >= 5.0: pool.append_array(["bat", "bat"])
	if _elapsed >= 8.5: pool.append("golem")
	if _elapsed >= 12.5: pool.append("acorn")
	return pool[randi() % pool.size()]

func _spawn_enemy(type_id: String) -> void:
	var e := BattleEnemy.new()
	var time_scale := 1.0 + (_elapsed / 24.0) * 0.65
	e.setup(_next_uid, type_id, _enemies_anim_tex, _hit_shader, time_scale)
	_next_uid += 1
	var edge := randi() % 4
	match edge:
		0: e.position = Vector2(randf_range(36.0, VIEW_W - 36.0), ARENA_RECT.position.y - 12.0)
		1: e.position = Vector2(randf_range(36.0, VIEW_W - 36.0), ARENA_RECT.end.y + 12.0)
		2: e.position = Vector2(ARENA_RECT.position.x - 12.0, randf_range(150.0, 860.0))
		_: e.position = Vector2(ARENA_RECT.end.x + 12.0, randf_range(150.0, 860.0))
	e.died.connect(_on_enemy_died)
	add_child(e)
	_enemies.append(e)

func _find_nearest_enemy(origin: Vector2, max_range: float, exclude_ids: Dictionary = {}) -> BattleEnemy:
	var best: BattleEnemy = null
	var best_d2 := max_range * max_range
	for e in _enemies:
		if not is_instance_valid(e) or e.hp <= 0 or exclude_ids.has(e.enemy_id):
			continue
		var d2 := origin.distance_squared_to(e.position)
		if d2 < best_d2:
			best_d2 = d2
			best = e
	return best

func _cast_hero_skill(hid: String, pos: Vector2, stars: int) -> Dictionary:
	var def: Dictionary = GameState.HERO_DEFS[hid]
	var dmg := float(def["dmg"]) * GameState.get_hero_star_dmg_mult(stars) * float(_stats["damage_mult"])
	var target := _find_nearest_enemy(pos, float(def["range"]) + 90.0)
	if target == null:
		return { "cast": false, "angle": 0.0 }
	var base_ang := pos.direction_to(target.position).angle()

	match hid:
		"bunny_knight":
			var sr := 108.0 + stars * 10.0
			# Crisp pixel crescent slash VFX (Row 0)!
			_spawn_vfx_anim(0, pos + Vector2.from_angle(base_ang) * 34.0, base_ang, sr / 44.0, 0.24)
			if stars >= 4:
				_spawn_vfx_anim(0, pos + Vector2.from_angle(base_ang + PI) * 30.0, base_ang + PI, sr / 48.0, 0.24, 0, 5, Color("#d6f5ff"))
			AudioManager.play_slash()
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				var dist := pos.distance_to(e.position)
				if dist <= sr + e.radius:
					if absf(angle_difference(base_ang, pos.direction_to(e.position).angle())) <= 1.35 or stars >= 4 or dist < 48.0:
						_damage_enemy(e, dmg, pos, 0.0)
			if stars >= 2:
				_projectiles.append({ "kind": "wave", "pos": pos, "vel": Vector2.from_angle(base_ang) * 430.0, "dmg": dmg * 0.75, "crit": 0.0, "radius": 30.0, "life": 0.65, "color": Color("#5cc8ff"), "hits": {}, "pierce": 3 + stars, "trail": [] })
			return { "cast": true, "angle": base_ang }

		"fox_ranger":
			var nr := 128.0 + stars * 16.0
			# Crisp pixel frostbloom nova VFX (Row 1)!
			_spawn_vfx_anim(1, pos, randf() * TAU, nr / 42.0, 0.34)
			AudioManager.play_frost()
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				if pos.distance_to(e.position) <= nr + e.radius:
					e.apply_slow(2.2)
					_damage_enemy(e, dmg, pos, 0.05)
			if stars >= 2:
				var bolts := 6 if stars >= 4 else 3
				for i in range(bolts):
					var a := base_ang + (float(i) - float(bolts - 1) * 0.5) * 0.38
					_projectiles.append({ "kind": "icebolt", "pos": pos, "vel": Vector2.from_angle(a) * 480.0, "dmg": dmg * 0.65, "crit": 0.08, "radius": 16.0, "life": 0.7, "color": Color("#7dd3fc"), "hits": {}, "pierce": 2, "trail": [] })
			return { "cast": true, "angle": base_ang }

		"owl_mage":
			var chains := 2 if stars >= 3 else 1
			AudioManager.play_lightning()
			for _c in range(chains):
				var hits := {}
				var pts: Array[Vector2] = [pos]
				var cur := pos
				for j in range(3 + stars * 2):
					var nxt := _find_nearest_enemy(cur, 250.0, hits)
					if nxt == null: break
					hits[nxt.enemy_id] = true
					pts.append(nxt.position)
					# Pixel lightning burst VFX (Row 2) on every chained target!
					_spawn_vfx_anim(2, nxt.position, randf() * TAU, 0.92, 0.24)
					cur = nxt.position
					_damage_enemy(nxt, dmg * pow(0.92, float(j)), pos, 0.05)
				if pts.size() > 1:
					_fx.append({ "kind": "lightning", "pts": pts, "life": 0.22, "max_life": 0.22 })
			return { "cast": true, "angle": base_ang }

		"cat_rogue":
			var cnt := 1 + mini(4, stars)
			AudioManager.play_dagger()
			for i in range(cnt):
				var a := base_ang + (float(i) - float(cnt - 1) * 0.5) * 0.22
				_projectiles.append({ "kind": "dagger", "pos": pos, "vel": Vector2.from_angle(a) * 580.0, "dmg": dmg, "crit": 0.24, "radius": 18.0, "life": 0.65, "color": Color("#b48cff"), "hits": {}, "pierce": 2, "trail": [] })
			return { "cast": true, "angle": base_ang }

		"red_panda":
			var cnt := 3 if stars >= 4 else (2 if stars >= 2 else 1)
			for i in range(cnt):
				var pick: BattleEnemy = _enemies[randi() % _enemies.size()] if not _enemies.is_empty() else target
				var jitter := Vector2.ZERO if i == 0 else Vector2(randf_range(-80.0, 80.0), randf_range(-80.0, 80.0))
				_fx.append({
					"kind": "meteor",
					"sx": pos.x,
					"sy": pos.y - 16.0,
					"tx": clampf(pick.position.x + jitter.x, 48.0, VIEW_W - 48.0),
					"ty": clampf(pick.position.y + jitter.y, ARENA_RECT.position.y + 48.0, ARENA_RECT.end.y - 48.0),
					"life": 0.34 + i * 0.1,
					"max_life": 0.34 + i * 0.1,
					"impacted": false,
					"dmg": dmg,
					"radius": 80.0 + stars * 8.0,
				})
			return { "cast": true, "angle": base_ang }

		"lamb_oracle":
			var beams := 3 if stars >= 4 else (2 if stars >= 2 else 1)
			AudioManager.play_starbeam()
			var sorted := _enemies.duplicate()
			sorted.sort_custom(func(a: BattleEnemy, b: BattleEnemy) -> bool: return a.hp > b.hp)
			for i in range(beams):
				if sorted.is_empty(): break
				var t: BattleEnemy = sorted[i % sorted.size()]
				if not is_instance_valid(t): continue
				_fx.append({ "kind": "beam", "pos": t.position, "life": 0.38, "max_life": 0.38, "color": Color("#ffca4b") })
				# Pixel golden dawn starburst VFX (Row 5) at beam base!
				_spawn_vfx_anim(5, t.position, randf() * TAU, 1.55, 0.36)
				for e in _enemies.duplicate():
					if not is_instance_valid(e) or e.hp <= 0: continue
					if e.position.distance_to(t.position) <= 68.0 + e.radius:
						_damage_enemy(e, dmg, t.position, 0.15)
			_shake_trauma = minf(1.0, _shake_trauma + 0.24)
			return { "cast": true, "angle": base_ang }

	return { "cast": false, "angle": 0.0 }

func _damage_enemy(e: BattleEnemy, raw_dmg: float, from_pos: Vector2, extra_crit: float, allow_splash: bool = true) -> void:
	if not is_instance_valid(e) or e.hp <= 0:
		return
	var is_crit := randf() < (float(_stats["crit_chance"]) + extra_crit)
	var dmg := maxi(1, int(round(raw_dmg * (float(_stats["crit_mult"]) if is_crit else 1.0))))
	var e_pos := e.position
	var e_acc := e.accent_color
	var e_uid := e.enemy_id
	e.take_damage(dmg, from_pos)
	AudioManager.play_hit(is_crit)

	# Pixel Hit Starburst VFX (Row 6: frames 0-2 normal, frames 3-4 big crit burst!)
	if is_crit:
		_spawn_vfx_anim(6, e_pos + Vector2(randf_range(-8, 8), randf_range(-10, 6)), randf() * TAU, 1.05, 0.20, 3, 2)
		_shake_trauma = minf(1.0, _shake_trauma + 0.20)
		if _hitstop_cd <= 0.0:
			_hitstop_timer = 0.026
			_hitstop_cd = 0.18
	else:
		_spawn_vfx_anim(6, e_pos + Vector2(randf_range(-8, 8), randf_range(-10, 6)), randf() * TAU, 0.72, 0.16, 0, 3)

	_float_texts.append({
		"pos": e_pos + Vector2(randf_range(-12.0, 12.0), -26.0),
		"vel": Vector2(randf_range(-26.0, 26.0), -98.0 if is_crit else -74.0),
		"text": ("%d!" % dmg) if is_crit else ("%d" % dmg),
		"color": Color("#ffca4b") if is_crit else Color("#fffdf5"),
		"size": 24 if is_crit else 17,
		"age": 0.0,
		"max_life": 0.62 if is_crit else 0.46,
		"crit": is_crit,
	})
	for _k in range(7 if is_crit else 3):
		_particles.append({
			"pos": e_pos,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(70.0, 170.0) + Vector2(0.0, -35.0),
			"color": Color("#ffca4b") if is_crit else e_acc,
			"size": 7.0 if is_crit else 5.0,
			"life": randf_range(0.24, 0.40),
		})

	# Crit Splash AoE Talent!
	var splash_ratio := float(_stats["crit_splash"])
	if is_crit and allow_splash and splash_ratio > 0.0:
		var sr := 72.0
		_spawn_vfx_anim(4, e_pos, randf() * TAU, 1.35, 0.28)
		for other in _enemies.duplicate():
			if not is_instance_valid(other) or other.hp <= 0 or other.enemy_id == e_uid: continue
			if other.position.distance_to(e_pos) <= sr + other.radius:
				_damage_enemy(other, float(dmg) * splash_ratio, e_pos, -1.0, false)

func _on_enemy_died(e: BattleEnemy) -> void:
	_kills += 1
	_combo += 1
	_combo_timer = 2.4
	_max_combo = maxi(_max_combo, _combo)
	AudioManager.play_kill()
	if e.is_elite:
		_shake_trauma = minf(1.0, _shake_trauma + (0.55 if e.is_mimic else 0.28))

	# Cozy pixel pop smoke cloud (Row 7 frames 0-3) + bouncy pixel chunks!
	_spawn_vfx_anim(7, e.position, randf() * TAU, 1.25 if e.is_elite else 0.92, 0.26, 0, 4)
	for _k in range(24 if e.is_mimic else 11):
		_particles.append({
			"pos": e.position,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(75.0, 210.0) + Vector2(0.0, -65.0),
			"color": Color("#fff7cc") if _k % 3 == 0 else e.accent_color,
			"size": 8.0 if e.is_mimic else 6.0,
			"life": randf_range(0.32, 0.60),
		})

	var mimic_mult := float(_stats["mimic_reward_mult"]) if e.is_mimic else 1.0
	var total_gold := maxi(1, int(round((float(e.gold_drop) + float(_stats["extra_flat_gold"])) * float(_stats["gold_mult"]) * mimic_mult)))
	var pieces := 14 if e.is_mimic else (5 if e.is_elite else mini(3, maxi(1, total_gold / 3)))
	var per_coin := maxi(1, total_gold / pieces)
	for i in range(pieces):
		var orb := LootOrb.new()
		orb.position = e.position
		var val := maxi(1, total_gold - per_coin * (pieces - 1)) if i == pieces - 1 else per_coin
		orb.setup("coin", val, Vector2.from_angle(randf() * TAU) * randf_range(75.0, 165.0), _vacuum_triggered)
		add_child(orb)
		_orbs.append(orb)

	if randf() < minf(1.0, e.crystal_chance * float(_stats["crystal_mult"])):
		var total_c := maxi(1, int(round(float(e.crystal_amount) * float(_stats["crystal_mult"]) * mimic_mult)))
		var c_orb := LootOrb.new()
		c_orb.position = e.position
		c_orb.setup("crystal", total_c, Vector2.from_angle(randf() * TAU) * randf_range(75.0, 150.0), _vacuum_triggered)
		add_child(c_orb)
		_orbs.append(c_orb)

	if e.is_mimic:
		_mimics_slain += 1
		_show_banner("★ 敲开宝箱怪! 爆出 +%d 金币!" % total_gold, 1.8)

func _step_projectiles(dt: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var p := _projectiles[i]
		p["life"] = float(p["life"]) - dt
		var pos := Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		var vel := Vector2(p["vel"])
		if p["kind"] == "dagger":
			var near := _find_nearest_enemy(pos, 180.0, p["hits"])
			if near != null:
				var desired := pos.direction_to(near.position) * vel.length()
				vel = vel.lerp(desired, minf(1.0, dt * 8.0))
				p["vel"] = vel
		var tr: Array = p["trail"]
		tr.append(pos)
		if tr.size() > 5:
			tr.pop_front()
		p["pos"] = pos

		for e in _enemies.duplicate():
			if not is_instance_valid(e) or e.hp <= 0 or p["hits"].has(e.enemy_id): continue
			if pos.distance_to(e.position) <= float(p["radius"]) + e.radius:
				p["hits"][e.enemy_id] = true
				if p["kind"] == "icebolt": e.apply_slow(1.6)
				if p["kind"] == "dagger":
					# Violet pixel cross-slash VFX (Row 3) on every dagger hit!
					_spawn_vfx_anim(3, e.position, randf() * TAU, 0.88, 0.20)
				_damage_enemy(e, float(p["dmg"]), pos, float(p["crit"]))
				p["pierce"] = int(p["pierce"]) - 1
				if int(p["pierce"]) <= 0:
					p["life"] = 0.0
					break
		if float(p["life"]) <= 0.0 or not ARENA_RECT.grow(60.0).has_point(pos):
			_projectiles.remove_at(i)

func _step_fx(dt: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var f := _fx[i]
		f["life"] = float(f["life"]) - dt
		if f["kind"] == "meteor" and not bool(f["impacted"]) and float(f["life"]) <= 0.14:
			f["impacted"] = true
			AudioManager.play_meteor()
			_shake_trauma = minf(1.0, _shake_trauma + 0.36)
			var mp := Vector2(float(f["tx"]), float(f["ty"]))
			# Pixel Sunfire Alchemy Mushroom Cloud Explosion (Row 4)!
			_spawn_vfx_anim(4, mp, 0.0, float(f["radius"]) / 52.0, 0.36)
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				if e.position.distance_to(mp) <= float(f["radius"]) + e.radius:
					_damage_enemy(e, float(f["dmg"]), mp, 0.12)
			for k in range(18):
				_particles.append({
					"pos": mp,
					"vel": Vector2.from_angle(randf() * TAU) * randf_range(85.0, 195.0) + Vector2(0.0, -55.0),
					"color": Color("#ff8a4c") if k % 2 == 0 else Color("#ffca4b"),
					"size": 6.0,
					"life": randf_range(0.32, 0.55),
				})
		if float(f["life"]) <= 0.0:
			_fx.remove_at(i)

func _step_vfx_and_trails(dt: float) -> void:
	for i in range(_vfx_anims.size() - 1, -1, -1):
		var v := _vfx_anims[i]
		v["life"] = float(v["life"]) - dt
		if float(v["life"]) <= 0.0:
			_vfx_anims.remove_at(i)

	for i in range(_afterimages.size() - 1, -1, -1):
		var a := _afterimages[i]
		a["life"] = float(a["life"]) - dt
		if float(a["life"]) <= 0.0:
			_afterimages.remove_at(i)

	for i in range(_dust_puffs.size() - 1, -1, -1):
		var d := _dust_puffs[i]
		d["life"] = float(d["life"]) - dt
		d["pos"] = Vector2(d["pos"]) + Vector2(d["vel"]) * dt
		d["scale"] = float(d["scale"]) + dt * 0.45
		if float(d["life"]) <= 0.0:
			_dust_puffs.remove_at(i)

func _step_enemies(dt: float) -> void:
	for i in range(_enemies.size() - 1, -1, -1):
		var e := _enemies[i]
		if not is_instance_valid(e) or e.hp <= 0:
			_enemies.remove_at(i)
			continue
		e.step_enemy(dt, _cursor_pos, ARENA_RECT)

func _step_orbs(dt: float) -> void:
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

func _step_particles_and_texts(dt: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p["life"] = float(p["life"]) - dt
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		p["vel"] = Vector2(p["vel"]) + Vector2(0.0, 260.0) * dt
		if float(p["life"]) <= 0.0: _particles.remove_at(i)

	for i in range(_float_texts.size() - 1, -1, -1):
		var ft := _float_texts[i]
		ft["age"] = float(ft["age"]) + dt
		ft["pos"] = Vector2(ft["pos"]) + Vector2(ft["vel"]) * dt
		ft["vel"] = Vector2(ft["vel"]) * exp(-3.5 * dt)
		if float(ft["age"]) >= float(ft["max_life"]): _float_texts.remove_at(i)

func _finish_run() -> void:
	_running = false
	for o in _orbs:
		if is_instance_valid(o):
			if o.kind == "coin": _gold_earned += o.value
			else: _crystals_earned += o.value
			o.queue_free()
	_orbs.clear()
	AudioManager.play_finish()

	var is_best := GameState.record_run_result(_gold_earned, _crystals_earned, _kills)
	var best_str := "★ 刷新历史最高金币纪录! ★\n\n" if is_best else ""
	_summary_body.text = "%s获得金币：+%d\n获得魔晶：+%d\n击破小怪：%d 只  |  宝箱怪：%d 只\n最高连击：%d 连击\n\n当前总库存：%d 金币  /  %d 魔晶" % [
		best_str,
		_gold_earned,
		_crystals_earned,
		_kills,
		_mimics_slain,
		_max_combo,
		int(GameState.save_data["gold"]),
		int(GameState.save_data["crystals"]),
	]
	_summary_backdrop.visible = true

func _draw() -> void:
	# 1. Sunlit HD Sephiria Meadow Floor
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("#63ad56"))
	var tile := 44.0
	for ty in range(int(ARENA_RECT.position.y), int(ARENA_RECT.end.y), int(tile)):
		for tx in range(int(ARENA_RECT.position.x), int(ARENA_RECT.end.x), int(tile)):
			var h := ((tx / 44) * 19 + (ty / 44) * 31) & 7
			var col := Color("#7cc96b") if h < 3 else (Color("#70be60") if h < 6 else Color("#87d472"))
			draw_rect(Rect2(tx, ty, tile, tile), col)

	draw_circle(ARENA_RECT.get_center(), 84.0, Color(0.96, 0.90, 0.72, 0.36))
	for d in _daisies:
		var dp: Vector2 = d["pos"]
		var sw := sin(_elapsed * 2.5 + float(d["phase"])) * 1.8
		draw_rect(Rect2(dp.x - 4.0 + sw, dp.y - 1.5, 8.0, 3.0), d["color"])
		draw_rect(Rect2(dp.x - 1.5 + sw, dp.y - 4.0, 3.0, 8.0), d["color"])
		draw_rect(Rect2(dp.x - 1.5 + sw, dp.y - 1.5, 3.0, 3.0), Color("#ffca4b"))

	# Cozy corner bushes
	for bpos in [
		Vector2(24, ARENA_RECT.position.y + 20),
		Vector2(VIEW_W - 24, ARENA_RECT.position.y + 20),
		Vector2(24, ARENA_RECT.end.y - 20),
		Vector2(VIEW_W - 24, ARENA_RECT.end.y - 20),
	]:
		draw_circle(bpos, 42.0, Color("#3d261c"))
		draw_circle(bpos, 39.0, Color("#3f8a42"))
		draw_circle(bpos + Vector2(-5, -5), 28.0, Color("#5eb857"))

	draw_rect(ARENA_RECT, Color("#7c4b2d"), false, 5.0)

	# Magnet Ring
	var mag_r := float(_stats.get("magnet_radius", 96.0))
	draw_arc(_cursor_pos, mag_r, 0.0, TAU, 48, Color(1.0, 0.97, 0.80, 0.45), 2.5)

	# Hero Ground Shadows & Footstep Cozy Pixel Dust Puffs
	for m in _squad:
		var mp: Vector2 = m["pos"]
		var sh_sc := 1.0 - float(m["bounce"]) * 0.18
		draw_set_transform(mp + Vector2(0.0, 24.0), 0.0, Vector2(1.0, 0.44))
		draw_circle(Vector2.ZERO, 22.0 * sh_sc, Color(0.18, 0.32, 0.14, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for d in _dust_puffs:
		var a := clampf(float(d["life"]) / float(d["max_life"]), 0.0, 1.0)
		var sc := float(d["scale"])
		var src := Rect2(4.0 * VFX_FRAME_SIZE, 7.0 * VFX_FRAME_SIZE, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
		draw_set_transform(Vector2(d["pos"]), 0.0, Vector2(sc, sc))
		draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src, Color(1.0, 1.0, 1.0, a * 0.82))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# High-Speed / Combo Pixel Afterimages!
	for ai in _afterimages:
		var a := clampf(float(ai["life"]) / float(ai["max_life"]), 0.0, 1.0) * 0.45
		var col: Color = ai["color"]
		var src := Rect2(int(ai["idx"]) * 128, int(ai["row"]) * 128, 128, 128)
		var sx := -0.50 if bool(ai["flip_x"]) else 0.50
		draw_set_transform(Vector2(ai["pos"]), 0.0, Vector2(sx, 0.50))
		draw_texture_rect_region(_heroes_anim_tex, Rect2(-64.0, -64.0, 128.0, 128.0), src, Color(col.r, col.g, col.b, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Projectiles with crisp pixel sprites & glowing pixel trails!
	for p in _projectiles:
		var pos: Vector2 = p["pos"]
		var ang := Vector2(p["vel"]).angle()
		var col: Color = p["color"]
		var tr: Array = p["trail"]
		for ti in range(tr.size()):
			var frac := float(ti + 1) / float(max(1, tr.size()))
			var sz := 3.0 + frac * 5.0
			draw_rect(Rect2(Vector2(tr[ti]) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), Color(col.r, col.g, col.b, frac * 0.55))

		if p["kind"] == "wave":
			# Flying pixel crescent sword wave (VFX Row 0 Frame 1)!
			var src := Rect2(1.0 * VFX_FRAME_SIZE, 0.0, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
			draw_set_transform(pos, ang, Vector2(0.75, 0.75))
			draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src)
		elif p["kind"] == "dagger":
			# Spinning Starlight Taro Dagger pixel sprite (weapons idx 4)!
			var src := Rect2(4.0 * 64.0, 0.0, 64.0, 64.0)
			draw_set_transform(pos, ang, Vector2(0.62, 0.62))
			draw_texture_rect_region(_weapons_tex, Rect2(-32.0, -32.0, 64.0, 64.0), src)
		else:
			# Crisp pixel ice crystal bolt
			draw_set_transform(pos, ang, Vector2.ONE)
			draw_rect(Rect2(-10.0, -5.0, 20.0, 10.0), Color("#188ad2"))
			draw_rect(Rect2(-8.0, -3.0, 18.0, 6.0), Color("#7ce8ff"))
			draw_rect(Rect2(-2.0, -2.0, 12.0, 4.0), Color("#ffffff"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Special persistent beam / lightning / tossing flask FX
	for f in _fx:
		var t := 1.0 - float(f["life"]) / maxf(0.01, float(f["max_life"]))
		var alpha := maxf(0.0, 1.0 - t)
		match f["kind"]:
			"lightning":
				var pts: Array = f["pts"]
				for i in range(pts.size() - 1):
					var a: Vector2 = pts[i]
					var b: Vector2 = pts[i + 1]
					var mid1 := a.lerp(b, 0.35) + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
					var mid2 := a.lerp(b, 0.70) + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
					var poly := PackedVector2Array([a, mid1, mid2, b])
					draw_polyline(poly, Color(0.07, 0.66, 0.58, alpha), 8.0)
					draw_polyline(poly, Color(0.40, 0.97, 0.83, alpha), 5.0)
					draw_polyline(poly, Color(1.0, 1.0, 1.0, alpha), 2.5)
			"meteor":
				var mp := Vector2(float(f["tx"]), float(f["ty"]))
				if not bool(f["impacted"]):
					# Pixel target warning circle
					draw_arc(mp, float(f["radius"]) * (0.45 + t * 0.55), 0.0, TAU, 24, Color(0.95, 0.36, 0.22, 0.75), 3.0)
					var fall_p := minf(1.0, t / 0.72)
					var start_p := Vector2(float(f["sx"]), float(f["sy"]))
					var flask_pos := start_p.lerp(mp, fall_p) + Vector2(0.0, -sin(fall_p * PI) * 145.0)
					# Spinning Sunfire Alchemy Flask pixel sprite (weapons idx 3)!
					var src := Rect2(3.0 * 64.0, 0.0, 64.0, 64.0)
					draw_set_transform(flask_pos, fall_p * TAU * 2.5, Vector2(0.88, 0.88))
					draw_texture_rect_region(_weapons_tex, Rect2(-32.0, -32.0, 64.0, 64.0), src)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"beam":
				var bp: Vector2 = f["pos"]
				var bw := 54.0 * (1.0 - t * 0.4)
				draw_rect(Rect2(bp.x - bw * 0.5, ARENA_RECT.position.y, bw, bp.y - ARENA_RECT.position.y + 16.0), Color(0.88, 0.56, 0.08, alpha * 0.45))
				draw_rect(Rect2(bp.x - bw * 0.34, ARENA_RECT.position.y, bw * 0.68, bp.y - ARENA_RECT.position.y + 16.0), Color(1.0, 0.84, 0.32, alpha * 0.75))
				draw_rect(Rect2(bp.x - bw * 0.16, ARENA_RECT.position.y, bw * 0.32, bp.y - ARENA_RECT.position.y + 16.0), Color(1.0, 1.0, 0.94, alpha * 0.95))

	# ALL Pixel Sprite-Sheet Sequence VFX (Slash, Frost Nova, Lightning Burst, Violet Cross, Fire Cloud, Dawn Star, Hit/Crit Sparks, Pop Smoke!)
	for v in _vfx_anims:
		var prog := clampf(1.0 - float(v["life"]) / maxf(0.001, float(v["max_life"])), 0.0, 0.999)
		var f_idx := int(v["start_frame"]) + int(floor(prog * float(v["frame_count"])))
		var src := Rect2(float(f_idx) * VFX_FRAME_SIZE, float(v["row"]) * VFX_FRAME_SIZE, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
		var sc := float(v["scale"])
		draw_set_transform(Vector2(v["pos"]), float(v["rot"]), Vector2(sc, sc))
		draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src, Color(v["tint"]))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Outlined Pixel Chunks & Sunlit Pollen
	for p in _particles:
		var s := float(p["size"])
		var pos: Vector2 = p["pos"]
		draw_rect(Rect2(pos - Vector2(s * 0.5 + 1.0, s * 0.5 + 1.0), Vector2(s + 2.0, s + 2.0)), Color("#3d261c", 0.65))
		draw_rect(Rect2(pos - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), p["color"])
	for m in _pollen:
		draw_rect(Rect2(Vector2(m["pos"]), Vector2(4.0, 4.0)), Color(1.0, 0.98, 0.82, 0.55))

	# Soul Knight Prequel Elastic 4-Way Outlined Damage Numbers!
	var font := ThemeDB.fallback_font
	for ft in _float_texts:
		var p: Vector2 = ft["pos"]
		var age := float(ft["age"])
		var pop := 1.0 + maxf(0.0, 1.0 - age / 0.14) * (0.55 if bool(ft["crit"]) else 0.25)
		var sz := int(round(float(ft["size"]) * pop))
		var alpha := clampf((float(ft["max_life"]) - age) / 0.18, 0.0, 1.0)
		var txt := String(ft["text"])
		var col: Color = ft["color"]
		var oc := Color(0.24, 0.15, 0.11, alpha)
		for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
			draw_string(font, p + off, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, oc)
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, Color(col.r, col.g, col.b, alpha))
