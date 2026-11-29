class_name BattleArena
extends Node2D

## Stage 3 + Virtual Joystick + Explorable Sephiria Woodland Map Battle Engine!
## - 1440x1440 handcrafted Bunnyville Sunlit Meadow map (central stone plaza, crossroads,
##   oak trees/bushes with solid collision, 92 swaying interactive grass tufts, breeze pads,
##   drifting cloud shadows, fluttering butterflies, wooden perimeter fences)
## - Floating Virtual Joystick (touch/mouse drag) + WASD/Arrow keys + smooth Camera2D follow
## - Real-time Corner Minimap showing player, obstacles, breeze pads, Mimics, and Boss!
## - Giant Sprout Slime King Boss encounter with dedicated top HP bar & charge jump-slam!
## - All Stage 1+2 Soul Knight Prequel 6-frame hero anims, 60fps weapons, pixel VFX & hitstop!

signal request_packs
signal request_talents
signal request_hub

const BunnyUI := preload("res://scripts/ui/BunnyUI.gd")

const VIEW_W := 540.0
const VIEW_H := 960.0
const WORLD_W := 1440.0
const WORLD_H := 1440.0
const WORLD_RECT := Rect2(48.0, 48.0, WORLD_W - 96.0, WORLD_H - 96.0)
const VFX_FRAME_SIZE := 96.0
const RUN_CYCLE := [2, 3, 4, 3]
const PLAYER_BASE_SPEED := 238.0
const JOY_MAX_R := 56.0
const JOY_DEFAULT_POS := Vector2(270.0, 816.0)

var _heroes_anim_tex: Texture2D
var _enemies_anim_tex: Texture2D
var _weapons_tex: Texture2D
var _vfx_tex: Texture2D
var _env_tex: Texture2D
var _hit_shader: Shader

var _stats: Dictionary = {}
var _elapsed: float = 0.0
var _duration: float = 20.0
var _running: bool = false
var _vacuum_triggered: bool = false
var _starfall_triggered: bool = false
var _boss_spawned: bool = false
var _boss_slain: bool = false
var _boss_ref: BattleEnemy = null

# Player & Virtual Joystick state
var _player_pos: Vector2 = Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
var _player_vel: Vector2 = Vector2.ZERO
var _move_dir: Vector2 = Vector2.ZERO
var _speed_boost_t: float = 0.0

var _joy_active: bool = false
var _joy_touch_id: int = -1
var _joy_origin: Vector2 = JOY_DEFAULT_POS
var _joy_knob: Vector2 = JOY_DEFAULT_POS
var _joy_vec: Vector2 = Vector2.ZERO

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
var _lava_pools: Array[Dictionary] = []
var _phantom_clones: Array[Dictionary] = []
var _radiant_haste_t: float = 0.0
var _pixelfx_cd: Dictionary = {}

# Handcrafted Sephiria Map Environment Data
var _obstacles: Array[Dictionary] = []
var _grass_tufts: Array[Dictionary] = []
var _breeze_pads: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _butterflies: Array[Dictionary] = []
var _pollen: Array[Dictionary] = []

var _camera: Camera2D
var _hud_layer: CanvasLayer
var _hud_overlay: Control
var _lbl_gold: Label
var _lbl_crystal: Label
var _lbl_timer: Label
var _timer_bar: ProgressBar
var _lbl_kills: Label
var _lbl_banner: Label
var _banner_timer: float = 0.0
var _boss_bar_panel: PanelContainer
var _boss_bar: ProgressBar
var _summary_backdrop: ColorRect
var _summary_body: Label

func _ready() -> void:
	_heroes_anim_tex = load("res://assets/sprites/heroes_anim.png")
	_enemies_anim_tex = load("res://assets/sprites/enemies_anim.png")
	_weapons_tex = load("res://assets/sprites/weapons_atlas.png")
	_vfx_tex = load("res://assets/sprites/vfx_atlas.png")
	_env_tex = load("res://assets/sprites/env_atlas.png")
	_hit_shader = load("res://shaders/hit_flash.gdshader")

	_camera = Camera2D.new()
	_camera.position = Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
	add_child(_camera)

	_build_map_world()
	_build_hud()
	start_run()

# ==============================================================================
# HANDCRAFTED SEPHIRIA WOODLAND MAP LAYOUT (1440 x 1440)
# ==============================================================================
func _build_map_world() -> void:
	_obstacles.clear()
	_grass_tufts.clear()
	_breeze_pads.clear()
	_clouds.clear()
	_butterflies.clear()
	_pollen.clear()

	# 1. Strategic woodland landmarks & cover (4 quadrants around central stone plaza & crossroads)
	var tree_spots := [
		# Inner scenic quadrant oak trees (form cozy cover lanes)
		Vector2(450, 440), Vector2(990, 440), Vector2(450, 1000), Vector2(990, 1000),
		# Outer forest grove clusters
		Vector2(210, 230), Vector2(540, 210), Vector2(900, 210), Vector2(1230, 230),
		Vector2(210, 520), Vector2(1230, 520), Vector2(210, 920), Vector2(1230, 920),
		Vector2(220, 1210), Vector2(540, 1230), Vector2(900, 1230), Vector2(1220, 1210),
	]
	for p in tree_spots:
		_obstacles.append({ "kind": "tree", "env_idx": 0, "pos": p, "radius": 28.0, "scale": 1.48 })

	var bush_spots := [
		Vector2(560, 560), Vector2(880, 560), Vector2(560, 880), Vector2(880, 880),
		Vector2(360, 290), Vector2(1080, 290), Vector2(360, 1150), Vector2(1080, 1150),
	]
	for p in bush_spots:
		_obstacles.append({ "kind": "bush", "env_idx": 1, "pos": p, "radius": 22.0, "scale": 1.10 })

	var rock_spots := [
		Vector2(330, 560), Vector2(1110, 560), Vector2(330, 880), Vector2(1110, 880),
	]
	for p in rock_spots:
		_obstacles.append({ "kind": "rock", "env_idx": 5, "pos": p, "radius": 20.0, "scale": 1.0 })

	# 2. East & West Breeze Speed Pads (rewards exploring with the joystick!)
	_breeze_pads.append({ "pos": Vector2(310.0, 720.0), "cd": 0.0 })
	_breeze_pads.append({ "pos": Vector2(1130.0, 720.0), "cd": 0.0 })
	_breeze_pads.append({ "pos": Vector2(720.0, 310.0), "cd": 0.0 })
	_breeze_pads.append({ "pos": Vector2(720.0, 1130.0), "cd": 0.0 })

	# 3. 92 Interactive Swaying Pixel Grass & Wildflower Tufts (bend when stepped on!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	for i in range(96):
		var gp := Vector2(rng.randf_range(95.0, WORLD_W - 95.0), rng.randf_range(95.0, WORLD_H - 95.0))
		# Avoid central stone plaza & roads
		if gp.distance_to(Vector2(720.0, 720.0)) < 115.0:
			continue
		if absf(gp.x - 720.0) < 42.0 or absf(gp.y - 720.0) < 42.0:
			continue
		_grass_tufts.append({
			"pos": gp,
			"env_idx": 4 if i % 3 == 0 else 3,
			"bend": 0.0,
			"bend_vel": 0.0,
			"phase": rng.randf() * TAU,
			"scale": rng.randf_range(0.62, 0.84),
		})

	# 4. Soft drifting meadow cloud shadows
	for i in range(6):
		_clouds.append({
			"pos": Vector2(rng.randf_range(0.0, WORLD_W), rng.randf_range(0.0, WORLD_H)),
			"rx": rng.randf_range(135.0, 220.0),
			"ry": rng.randf_range(68.0, 108.0),
			"speed": rng.randf_range(18.0, 32.0),
		})

	# 5. Fluttering pixel butterflies across the meadow
	var bcols: Array[Color] = [Color("#fff380"), Color("#ffb3d9"), Color("#a6e8ff")]
	for i in range(9):
		_butterflies.append({
			"home": Vector2(rng.randf_range(180.0, WORLD_W - 180.0), rng.randf_range(180.0, WORLD_H - 180.0)),
			"phase": rng.randf() * TAU,
			"col": bcols[i % bcols.size()],
		})

	# 6. Golden sunlit pollen motes
	for i in range(36):
		_pollen.append({
			"pos": Vector2(rng.randf_range(60.0, WORLD_W - 60.0), rng.randf_range(60.0, WORLD_H - 60.0)),
			"speed": rng.randf_range(14.0, 28.0),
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

	# Screen-space overlay for Virtual Joystick & Corner Minimap!
	_hud_overlay = Control.new()
	_hud_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_overlay.draw.connect(_draw_screen_overlay)
	_hud_layer.add_child(_hud_overlay)

	# Top Warm Oak & Cream Parchment HUD Bar
	var top := PanelContainer.new()
	top.position = Vector2(10, 10)
	top.size = Vector2(VIEW_W - 20, 84)
	top.add_theme_stylebox_override("panel", _make_style(Color("#f8eed8"), Color("#8c583a"), 3, 10))
	_hud_layer.add_child(top)

	var hb := HBoxContainer.new()
	top.add_child(hb)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(left)
	_lbl_gold = _make_label("金币 +0", 19, Color("#b86812"))
	_lbl_crystal = _make_label("魔晶 +0", 19, Color("#217eb3"))
	left.add_child(_lbl_gold)
	left.add_child(_lbl_crystal)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 5)
	hb.add_child(center)
	_lbl_timer = _make_label("20.0s", 26, Color("#3d261c"))
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_lbl_timer)

	_timer_bar = ProgressBar.new()
	_timer_bar.min_value = 0.0
	_timer_bar.max_value = 100.0
	_timer_bar.value = 100.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(166, 13)
	_timer_bar.add_theme_stylebox_override("background", _make_style(Color("#dfd1b4"), Color("#3d261c"), 2, 4))
	_timer_bar.add_theme_stylebox_override("fill", _make_style(Color("#5cb85c"), Color("#3d261c"), 0, 3))
	center.add_child(_timer_bar)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(right)
	_lbl_kills = _make_label("击破 0", 19, Color("#5c3a25"))
	_lbl_kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_lbl_kills)

	# Dedicated Giant Sprout Slime King Boss HP Bar (hidden until Boss spawns!)
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.position = Vector2(14, 102)
	_boss_bar_panel.size = Vector2(396, 54)
	_boss_bar_panel.add_theme_stylebox_override("panel", _make_style(Color(0.99, 0.94, 0.84, 0.95), Color("#c94132"), 3, 10))
	_boss_bar_panel.visible = false
	_hud_layer.add_child(_boss_bar_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 3)
	_boss_bar_panel.add_child(bvb)
	var btitle := _make_label("★ 森林大王 · 巨型草芽史莱姆王 ★", 14, Color("#a82c1e"))
	btitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(btitle)
	_boss_bar = ProgressBar.new()
	_boss_bar.min_value = 0.0
	_boss_bar.max_value = 100.0
	_boss_bar.value = 100.0
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(356, 14)
	_boss_bar.add_theme_stylebox_override("background", _make_style(Color("#3d261c"), Color("#3d261c"), 2, 4))
	_boss_bar.add_theme_stylebox_override("fill", _make_style(Color("#ef4444"), Color("#ffca4b"), 1, 3))
	bvb.add_child(_boss_bar)

	# Alert Banner
	_lbl_banner = _make_label("", 19, Color("#3d261c"))
	_lbl_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banner.position = Vector2(20, 162)
	_lbl_banner.size = Vector2(390, 42)
	_lbl_banner.add_theme_stylebox_override("normal", _make_style(Color(0.99, 0.95, 0.85, 0.95), Color("#c98838"), 3, 10))
	_lbl_banner.visible = false
	_hud_layer.add_child(_lbl_banner)

	# Bottom compact tip strip
	var bot := PanelContainer.new()
	bot.position = Vector2(0, VIEW_H - 34)
	bot.size = Vector2(VIEW_W, 34)
	bot.add_theme_stylebox_override("panel", _make_style(Color("#6e452b"), Color("#3d261c"), 2, 0))
	_hud_layer.add_child(bot)
	var tip := _make_label("拖动虚拟轮盘 / WASD 走位探索兔村大草地 · 踩风环加速 · 14s迎战大王", 13, Color("#fff6de"))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot.add_child(tip)

	# Summary Overlay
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

	_summary_body = _make_label("", 19, Color("#3d261c"))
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
	_lava_pools.clear()
	_phantom_clones.clear()
	_radiant_haste_t = 0.0
	_pixelfx_cd.clear()

	_stats = GameState.compute_stats()
	_duration = float(_stats["run_duration"])
	_elapsed = 0.0
	_running = true
	_vacuum_triggered = false
	_starfall_triggered = false
	_boss_spawned = false
	_boss_slain = false
	_boss_ref = null
	_boss_bar_panel.visible = false
	_summary_backdrop.visible = false

	_player_pos = Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
	_player_vel = Vector2.ZERO
	_move_dir = Vector2.ZERO
	_speed_boost_t = 0.0
	_joy_active = false
	_joy_touch_id = -1
	_joy_origin = JOY_DEFAULT_POS
	_joy_knob = JOY_DEFAULT_POS
	_joy_vec = Vector2.ZERO
	_camera.position = _player_pos

	for bp in _breeze_pads:
		bp["cd"] = 0.0

	_gold_earned = 0
	_crystals_earned = 0
	_kills = 0
	_mimics_slain = 0
	_combo = 0
	_combo_timer = 0.0
	_max_combo = 0
	_spawn_timer = 0.08
	_mimic_timer = maxf(3.8, 7.0 - float(_stats["mimic_chance"]) * 5.0)
	_shake_trauma = 0.0
	_hitstop_timer = 0.0
	_hitstop_cd = 0.0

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

		var wsp := Sprite2D.new()
		wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var watlas := AtlasTexture.new()
		watlas.atlas = _weapons_tex
		watlas.region = Rect2(h_idx * 64, 0, 64, 64)
		wsp.texture = watlas
		wsp.scale = Vector2(0.62, 0.62)
		wsp.z_index = 14
		wsp.visible = false
		add_child(wsp)

		_squad.append({
			"id": hid,
			"idx": h_idx,
			"accent": Color(def["accent"]),
			"cd": 0.12 + i * 0.12,
			"bounce": 0.0,
			"pos": _player_pos,
			"prev_pos": _player_pos,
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

	for _i in range(9):
		_spawn_enemy_around_player("slime")
	_show_banner("拖动轮盘 / WASD 走位探索兔村大草地!", 2.2)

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

func _spawn_mech_pixelfx(key: String, effect_id: String, pos: Vector2, scale_fac: float = 2.4, palette_name: String = "", speed: float = 1.15, min_gap: float = 0.16) -> void:
	var last_t: float = float(_pixelfx_cd.get(key, -99.0))
	if _elapsed - last_t < min_gap:
		return
	_pixelfx_cd[key] = _elapsed
	var fx := BunnyUI.spawn_pixelfx(self, effect_id, pos, scale_fac, palette_name, speed)
	if fx != null:
		fx.z_index = 18

# ==============================================================================
# FLOATING VIRTUAL JOYSTICK + WASD INPUT
# ==============================================================================
func _input(event: InputEvent) -> void:
	if not _running:
		return

	if event is InputEventScreenTouch:
		if event.pressed and event.position.y > 100.0 and event.position.y < VIEW_H - 32.0:
			if not _joy_active:
				_joy_active = true
				_joy_touch_id = event.index
				_joy_origin = Vector2(clampf(event.position.x, 76.0, VIEW_W - 76.0), clampf(event.position.y, 240.0, VIEW_H - 102.0))
				_joy_knob = _joy_origin
				_joy_vec = Vector2.ZERO
		elif not event.pressed and event.index == _joy_touch_id:
			_release_joystick()
	elif event is InputEventScreenDrag:
		if _joy_active and event.index == _joy_touch_id:
			_update_joystick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.position.y > 100.0 and event.position.y < VIEW_H - 32.0:
			_joy_active = true
			_joy_touch_id = -99
			_joy_origin = Vector2(clampf(event.position.x, 76.0, VIEW_W - 76.0), clampf(event.position.y, 240.0, VIEW_H - 102.0))
			_joy_knob = _joy_origin
			_joy_vec = Vector2.ZERO
		elif not event.pressed and _joy_touch_id == -99:
			_release_joystick()
	elif event is InputEventMouseMotion and _joy_active and _joy_touch_id == -99:
		_update_joystick(event.position)

func _update_joystick(screen_pos: Vector2) -> void:
	var delta := screen_pos - _joy_origin
	var len_d := delta.length()
	if len_d > JOY_MAX_R:
		delta = (delta / len_d) * JOY_MAX_R
	_joy_knob = _joy_origin + delta
	_joy_vec = delta / JOY_MAX_R
	if _joy_vec.length() < 0.12:
		_joy_vec = Vector2.ZERO

func _release_joystick() -> void:
	_joy_active = false
	_joy_touch_id = -1
	_joy_vec = Vector2.ZERO

func _sample_keyboard_dir() -> Vector2:
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): kb.y += 1.0
	return kb.normalized() if kb.length() > 0.01 else Vector2.ZERO

# ==============================================================================
# MAIN SIMULATION LOOP
# ==============================================================================
func _process(dt: float) -> void:
	# Ambient clouds & sunlit pollen
	for c in _clouds:
		var cp: Vector2 = c["pos"]
		cp.x += float(c["speed"]) * dt
		cp.y += float(c["speed"]) * 0.25 * dt
		if cp.x > WORLD_W + 240.0: cp.x = -240.0
		if cp.y > WORLD_H + 140.0: cp.y = -140.0
		c["pos"] = cp

	for p in _pollen:
		p["phase"] = float(p["phase"]) + dt * 1.4
		var pos: Vector2 = p["pos"]
		pos.y -= float(p["speed"]) * dt
		pos.x += sin(float(p["phase"])) * 14.0 * dt
		if pos.y < WORLD_RECT.position.y:
			pos.y = WORLD_RECT.end.y
		p["pos"] = pos

	if not _running:
		queue_redraw()
		_hud_overlay.queue_redraw()
		return

	if _hitstop_cd > 0.0:
		_hitstop_cd = maxf(0.0, _hitstop_cd - dt)
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - dt)
		if _shake_trauma > 0.0:
			var mag := _shake_trauma * _shake_trauma * 10.0
			_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		queue_redraw()
		_hud_overlay.queue_redraw()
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

	if _speed_boost_t > 0.0:
		_speed_boost_t = maxf(0.0, _speed_boost_t - dt)
	if _radiant_haste_t > 0.0:
		_radiant_haste_t = maxf(0.0, _radiant_haste_t - dt)

	# Combine Virtual Joystick + Keyboard WASD!
	var kb_dir := _sample_keyboard_dir()
	var input_vec := kb_dir if kb_dir.length() > 0.05 else _joy_vec
	if not _joy_active:
		_joy_origin = _joy_origin.lerp(JOY_DEFAULT_POS, minf(1.0, dt * 12.0))
		_joy_knob = _joy_origin + kb_dir * JOY_MAX_R * 0.85

	var move_speed := PLAYER_BASE_SPEED * (1.48 if _speed_boost_t > 0.0 else 1.0) * (1.25 if _radiant_haste_t > 0.0 else 1.0)
	var target_vel := input_vec * move_speed
	_player_vel = _player_vel.lerp(target_vel, 1.0 - exp(-15.0 * dt))
	if input_vec.length() > 0.05:
		_move_dir = input_vec.normalized()
	_player_pos += _player_vel * dt

	# Solid woodland obstacle collision sliding (oak trees, bushes, mossy rocks)
	for obs in _obstacles:
		var op: Vector2 = obs["pos"]
		var min_d := float(obs["radius"]) + 24.0
		var diff := _player_pos - op
		var d := diff.length()
		if d > 0.01 and d < min_d:
			_player_pos = op + (diff / d) * min_d

	_player_pos.x = clampf(_player_pos.x, WORLD_RECT.position.x + 28.0, WORLD_RECT.end.x - 28.0)
	_player_pos.y = clampf(_player_pos.y, WORLD_RECT.position.y + 28.0, WORLD_RECT.end.y - 28.0)

	# Check Breeze Speed Pads!
	for bp in _breeze_pads:
		bp["cd"] = maxf(0.0, float(bp["cd"]) - dt)
		var bpos: Vector2 = bp["pos"]
		if float(bp["cd"]) <= 0.0 and _player_pos.distance_to(bpos) <= 44.0:
			bp["cd"] = 4.5
			_speed_boost_t = 3.2
			AudioManager.play_breeze()
			_spawn_vfx_anim(1, bpos, 0.0, 1.15, 0.28, 0, 5, Color("#8cf5d8"))
			_show_banner("❖ 踩中微风花环! 移速飙升 3 秒! ❖", 1.5)

	# Smooth Camera2D follow with gentle look-ahead & strict map clamping!
	var cam_target := _player_pos + _move_dir * (30.0 if _player_vel.length() > 40.0 else 0.0)
	cam_target.x = clampf(cam_target.x, VIEW_W * 0.5, WORLD_W - VIEW_W * 0.5)
	cam_target.y = clampf(cam_target.y, VIEW_H * 0.5, WORLD_H - VIEW_H * 0.5)
	_camera.position = _camera.position.lerp(cam_target, 1.0 - exp(-8.5 * dt))

	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - dt * 3.0)
		var mag := _shake_trauma * _shake_trauma * 10.5
		_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		_camera.offset = Vector2.ZERO

	# Interactive swaying grass physics (spring-damper bends when squad or enemies step through!)
	for g in _grass_tufts:
		var gp: Vector2 = g["pos"]
		if gp.distance_squared_to(_player_pos) < 42.0 * 42.0 and _player_vel.length() > 25.0:
			g["bend_vel"] = clampf(float(g["bend_vel"]) + (_player_vel.x * 0.045) * dt * 12.0, -7.5, 7.5)
		var bend := float(g["bend"])
		var bvel := float(g["bend_vel"])
		bvel += (-bend * 42.0 - bvel * 6.5) * dt
		bend = clampf(bend + bvel * dt, -0.58, 0.58)
		g["bend"] = bend
		g["bend_vel"] = bvel

	# Update 6-frame Hero Squad around leader position!
	var cnt := _squad.size()
	for i in range(cnt):
		var m := _squad[i]
		var target_m := _player_pos
		if cnt > 1:
			var orbit_r := 38.0 if cnt <= 3 else 48.0
			var ang := _elapsed * 1.45 + (float(i) * TAU / float(cnt))
			target_m = _player_pos + Vector2(cos(ang) * orbit_r, sin(ang) * orbit_r * 0.78)

		var prev_p: Vector2 = m["pos"]
		m["prev_pos"] = prev_p
		m["pos"] = prev_p.lerp(target_m, 1.0 - exp(-18.0 * dt))
		var vel := (Vector2(m["pos"]) - prev_p) / maxf(0.001, dt)
		var spd := vel.length()

		if absf(_player_vel.x) > 16.0:
			m["target_facing"] = -1.0 if _player_vel.x < 0.0 else 1.0
		elif absf(vel.x) > 18.0:
			m["target_facing"] = -1.0 if vel.x < 0.0 else 1.0
		m["facing"] = lerpf(float(m["facing"]), float(m["target_facing"]), minf(1.0, dt * 20.0))
		var f_mag := maxf(0.28, absf(float(m["facing"])))
		var f_sign := -1.0 if float(m["facing"]) < 0.0 else 1.0

		m["bounce"] = maxf(0.0, float(m["bounce"]) - dt * 5.2)
		m["attack_t"] = maxf(0.0, float(m["attack_t"]) - dt)

		var row := 0
		if float(m["attack_t"]) > 0.0:
			row = 5
		elif spd > 28.0:
			m["anim_t"] = float(m["anim_t"]) + dt * clampf(9.0 + spd * 0.015, 9.0, 15.0)
			row = RUN_CYCLE[int(floor(float(m["anim_t"]))) % RUN_CYCLE.size()]
			m["dust_cd"] = float(m["dust_cd"]) - dt
			if float(m["dust_cd"]) <= 0.0:
				m["dust_cd"] = 0.135
				_dust_puffs.append({
					"pos": Vector2(m["pos"]) + Vector2(-vel.normalized().x * 10.0, 22.0),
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

		m["afterimage_cd"] = float(m["afterimage_cd"]) - dt
		if (_speed_boost_t > 0.0 or spd > 205.0 or _combo >= 10) and float(m["afterimage_cd"]) <= 0.0:
			m["afterimage_cd"] = 0.08
			_afterimages.append({
				"idx": int(m["idx"]),
				"row": row,
				"pos": Vector2(m["pos"]),
				"flip_x": f_sign < 0.0,
				"color": Color("#7cf5d6") if _speed_boost_t > 0.0 else Color(m["accent"]),
				"life": 0.20,
				"max_life": 0.20,
			})

		var sp := m["sprite"] as Sprite2D
		var lean := clampf(vel.x * 0.00045, -0.11, 0.11)
		sp.position = Vector2(m["pos"]) + Vector2(0.0, -float(m["bounce"]) * 5.0)
		var sc := 0.50 * (1.0 + float(m["bounce"]) * 0.16)
		sp.scale = Vector2(sc * f_mag * f_sign, sc * (1.0 + float(m["bounce"]) * 0.06))
		sp.rotation = lean

		# 60fps Soul Knight Prequel Independent Weapon Swing!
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
			wsp.position = Vector2(m["pos"]) + Vector2.from_angle(w_rot) * w_dist
			wsp.rotation = w_rot
			wsp.scale = Vector2(w_sc, w_sc * (1.0 if cos(w_rot) >= 0.0 else -1.0))
			wsp.modulate = Color(1.0, 1.0, 1.0, w_alpha)
		else:
			wsp.visible = false

	# Opening Starfall Talent around player!
	var sf_count := int(_stats["starfall_count"])
	if not _starfall_triggered and sf_count > 0 and _elapsed >= 0.4:
		_starfall_triggered = true
		_show_banner("☀ 开局烈阳星陨降临!", 1.6)
		for i in range(sf_count):
			var off := Vector2.from_angle(randf() * TAU) * randf_range(70.0, 210.0)
			var tp := Vector2(clampf(_player_pos.x + off.x, 90.0, WORLD_W - 90.0), clampf(_player_pos.y + off.y, 90.0, WORLD_H - 90.0))
			_fx.append({
				"kind": "meteor",
				"sx": tp.x + 80.0,
				"sy": tp.y - 260.0,
				"tx": tp.x,
				"ty": tp.y,
				"life": 0.42 + i * 0.08,
				"max_life": 0.42 + i * 0.08,
				"impacted": false,
				"dmg": 68.0 * float(_stats["damage_mult"]),
				"radius": 88.0,
			})

	# Giant Sprout Slime King Boss Spawn (at ~13.5s on a 20s run)!
	if not _boss_spawned and _elapsed >= maxf(10.0, _duration - 6.8):
		_boss_spawned = true
		_spawn_boss()

	# Update Boss HUD bar
	if is_instance_valid(_boss_ref) and _boss_ref.hp > 0:
		_boss_bar_panel.visible = true
		_boss_bar.value = clampf(float(_boss_ref.hp) / float(maxi(1, _boss_ref.max_hp)) * 100.0, 0.0, 100.0)
	else:
		_boss_bar_panel.visible = false

	# Final 1.35s full-screen magnet vacuum
	if not _vacuum_triggered and remaining <= 1.35:
		_vacuum_triggered = true
		_show_banner("❖ 全图微风磁吸收割! ❖", 1.3)
		for o in _orbs:
			if is_instance_valid(o):
				o.magnetized = true

	# Dynamic wave spawning around the player's exploration view!
	if not _vacuum_triggered:
		_spawn_timer -= dt
		if _spawn_timer <= 0.0 and _enemies.size() < 46:
			var batch := 2 if _elapsed > 8.5 else 1
			for _b in range(batch):
				_spawn_enemy_around_player(_pick_wave_enemy())
			var intensity := 1.0 + (_elapsed / maxf(15.0, _duration)) * 1.85
			_spawn_timer = maxf(0.24, 0.66 / intensity)

		_mimic_timer -= dt
		if _mimic_timer <= 0.0:
			if randf() < float(_stats["mimic_chance"]):
				_spawn_enemy_around_player("mimic")
				AudioManager.play_mimic()
				_show_banner("★ 眨眼宝箱怪现身! 看小地图金星去敲开它!", 2.2)
			_mimic_timer = maxf(4.6, 7.6 - float(_stats["mimic_chance"]) * 4.0)

	# All unlocked heroes auto-cast!
	var frenzy := minf(0.60, float(_combo / 10) * float(_stats["frenzy_per_10"]))
	var radiant_bonus := 0.45 if _radiant_haste_t > 0.0 else 0.0
	var total_haste := float(_stats["attack_speed_mult"]) + frenzy + radiant_bonus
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
	_step_mechanic_zones(dt)
	_step_vfx_and_trails(dt)
	_step_enemies(dt)
	_step_orbs(dt)
	_step_particles_and_texts(dt)

	_lbl_gold.text = "金币 +%d" % _gold_earned
	_lbl_crystal.text = "魔晶 +%d" % _crystals_earned
	_lbl_timer.text = "%.1fs" % remaining
	_lbl_timer.add_theme_color_override("font_color", Color("#d94141") if remaining <= 5.0 else Color("#3d261c"))
	_timer_bar.value = (remaining / maxf(1.0, _duration)) * 100.0
	_lbl_kills.text = ("%d 连击!" % _combo) if _combo >= 3 else ("击破 %d" % _kills)

	if _elapsed >= _duration:
		_finish_run()

	queue_redraw()
	_hud_overlay.queue_redraw()

func _pick_wave_enemy() -> String:
	var pool: Array[String] = ["slime", "slime", "slime"]
	if _elapsed >= 2.0: pool.append_array(["mushroom", "mushroom"])
	if _elapsed >= 4.5: pool.append_array(["bat", "bat"])
	if _elapsed >= 8.0: pool.append("golem")
	if _elapsed >= 11.5: pool.append("acorn")
	return pool[randi() % pool.size()]

func _spawn_enemy_around_player(type_id: String) -> BattleEnemy:
	var e := BattleEnemy.new()
	var time_scale := 1.0 + (_elapsed / 24.0) * 0.65
	e.setup(_next_uid, type_id, _enemies_anim_tex, _hit_shader, time_scale, _env_tex)
	_next_uid += 1
	var ang := randf() * TAU
	var dist := randf_range(290.0, 410.0)
	var sp := _player_pos + Vector2.from_angle(ang) * dist
	sp.x = clampf(sp.x, WORLD_RECT.position.x + 50.0, WORLD_RECT.end.x - 50.0)
	sp.y = clampf(sp.y, WORLD_RECT.position.y + 50.0, WORLD_RECT.end.y - 50.0)
	e.position = sp
	e.died.connect(_on_enemy_died)
	add_child(e)
	_enemies.append(e)
	return e

func _spawn_boss() -> void:
	var b := BattleEnemy.new()
	# Scale boss HP fairly to squad power so player can defeat it in an exciting 5-6s showdown!
	var squad_pwr := float(_squad.size()) * float(_stats["damage_mult"])
	var boss_scale := clampf(0.45 + squad_pwr * 0.25, 0.55, 2.2)
	b.setup(_next_uid, "slime_king", _enemies_anim_tex, _hit_shader, boss_scale, _env_tex)
	_next_uid += 1
	var dir := _move_dir if _move_dir.length() > 0.1 else Vector2.UP
	var bp := _player_pos + dir * 255.0
	bp.x = clampf(bp.x, WORLD_RECT.position.x + 90.0, WORLD_RECT.end.x - 90.0)
	bp.y = clampf(bp.y, WORLD_RECT.position.y + 90.0, WORLD_RECT.end.y - 90.0)
	b.position = bp
	b.died.connect(_on_enemy_died)
	b.boss_slammed.connect(_on_boss_slammed)
	add_child(b)
	_enemies.append(b)
	_boss_ref = b
	_shake_trauma = 0.55
	AudioManager.play_boss_spawn()
	_spawn_vfx_anim(5, bp, 0.0, 2.0, 0.42, 0, 5, Color("#7ef59b"))
	_show_banner("★ 巨型草芽史莱姆王降临! 击破爆金币喷泉! ★", 2.5)

func _on_boss_slammed(pos: Vector2, slam_radius: float) -> void:
	AudioManager.play_boss_slam()
	_shake_trauma = minf(1.0, _shake_trauma + 0.52)
	_spawn_vfx_anim(1, pos, 0.0, slam_radius / 42.0, 0.36, 0, 5, Color("#7ef59b"))
	for _k in range(18):
		_particles.append({
			"pos": pos,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(95.0, 240.0) + Vector2(0.0, -70.0),
			"color": Color("#7ef59b") if _k % 2 == 0 else Color("#ffca4b"),
			"size": 8.0,
			"life": randf_range(0.32, 0.56),
		})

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
	var target := _find_nearest_enemy(pos, float(def["range"]) + 105.0)
	if target == null:
		return { "cast": false, "angle": 0.0 }
	var base_ang := pos.direction_to(target.position).angle()

	match hid:
		"bunny_knight":
			var has_whirl := GameState.has_mechanic("mech_bunny_whirl")
			var sr := (112.0 + stars * 10.0) + (26.0 if has_whirl else 0.0)
			_spawn_vfx_anim(0, pos + Vector2.from_angle(base_ang) * 34.0, base_ang, sr / 44.0, 0.24)
			if stars >= 4 or has_whirl:
				_spawn_vfx_anim(0, pos + Vector2.from_angle(base_ang + PI) * 30.0, base_ang + PI, sr / 48.0, 0.24, 0, 5, Color("#d6f5ff"))
			if has_whirl:
				_spawn_mech_pixelfx("bunny_whirl", "melee/spin-slash", pos, 2.5, "ice", 1.25, 0.22)
			AudioManager.play_slash()
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				var dist := pos.distance_to(e.position)
				if dist <= sr + e.radius:
					if has_whirl or absf(angle_difference(base_ang, pos.direction_to(e.position).angle())) <= 1.35 or stars >= 4 or dist < 52.0:
						_damage_enemy(e, dmg, pos, 0.0)
			if stars >= 2:
				_projectiles.append({ "kind": "wave", "pos": pos, "vel": Vector2.from_angle(base_ang) * 440.0, "dmg": dmg * 0.75, "crit": 0.0, "radius": 30.0, "life": 0.68, "color": Color("#5cc8ff"), "hits": {}, "pierce": 3 + stars, "trail": [] })
			if has_whirl:
				_projectiles.append({
					"kind": "boomerang_wave",
					"pos": pos,
					"vel": Vector2.from_angle(base_ang) * 490.0,
					"dmg": dmg * 0.85,
					"crit": 0.10,
					"radius": 32.0,
					"life": 1.15,
					"return_t": 0.42,
					"returning": false,
					"spin": base_ang,
					"color": Color("#8ce8ff"),
					"hits": {},
					"pierce": 99,
					"trail": [],
				})
			return { "cast": true, "angle": base_ang }

		"fox_ranger":
			var has_shatter := GameState.has_mechanic("mech_fox_shatter")
			var nr := 130.0 + stars * 16.0
			_spawn_vfx_anim(1, pos, randf() * TAU, nr / 42.0, 0.34)
			if has_shatter:
				_spawn_mech_pixelfx("fox_shatter", "ice/frost-nova", pos, 2.4, "ice", 1.20, 0.25)
			AudioManager.play_frost()
			var shatter_hosts: Array[Vector2] = []
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				if pos.distance_to(e.position) <= nr + e.radius:
					var epos: Vector2 = e.position
					e.apply_slow(2.2)
					_damage_enemy(e, dmg, pos, 0.05)
					if has_shatter and shatter_hosts.size() < 3:
						shatter_hosts.append(epos)
			if has_shatter:
				for host_p in shatter_hosts:
					var base_a := randf() * TAU
					for si in range(4):
						var sa := base_a + float(si) * (TAU * 0.25)
						_projectiles.append({
							"kind": "frost_shard",
							"pos": host_p,
							"vel": Vector2.from_angle(sa) * 420.0,
							"dmg": dmg * 0.52,
							"crit": 0.10,
							"radius": 14.0,
							"life": 0.78,
							"color": Color("#a5f3fc"),
							"hits": {},
							"pierce": 1,
							"trail": [],
						})
			if stars >= 2:
				var bolts := 6 if stars >= 4 else 3
				for i in range(bolts):
					var a := base_ang + (float(i) - float(bolts - 1) * 0.5) * 0.38
					_projectiles.append({ "kind": "icebolt", "pos": pos, "vel": Vector2.from_angle(a) * 480.0, "dmg": dmg * 0.65, "crit": 0.08, "radius": 16.0, "life": 0.72, "color": Color("#7dd3fc"), "hits": {}, "pierce": 2, "trail": [] })
			return { "cast": true, "angle": base_ang }

		"owl_mage":
			var has_overload := GameState.has_mechanic("mech_owl_overload")
			var chains := 2 if stars >= 3 else 1
			AudioManager.play_lightning()
			for _c in range(chains):
				var hits := {}
				var pts: Array[Vector2] = [pos]
				var cur := pos
				for j in range(3 + stars * 2):
					var nxt := _find_nearest_enemy(cur, 260.0, hits)
					if nxt == null: break
					hits[nxt.enemy_id] = true
					pts.append(nxt.position)
					_spawn_vfx_anim(2, nxt.position, randf() * TAU, 0.92, 0.24)
					cur = nxt.position
					_damage_enemy(nxt, dmg * pow(0.92, float(j)), pos, 0.05)
				if pts.size() > 1:
					_fx.append({ "kind": "lightning", "pts": pts, "life": 0.22, "max_life": 0.22 })
					if has_overload:
						var end_pos: Vector2 = pts[pts.size() - 1]
						_spawn_mech_pixelfx("owl_overload", "arcane/mana-burst", end_pos, 2.3, "electric", 1.25, 0.22)
						_fx.append({ "kind": "thunder_ring", "pos": end_pos, "radius": 96.0, "life": 0.36, "max_life": 0.36 })
						_shake_trauma = minf(1.0, _shake_trauma + 0.16)
						for oe in _enemies.duplicate():
							if not is_instance_valid(oe) or oe.hp <= 0: continue
							if oe.position.distance_to(end_pos) <= 96.0 + oe.radius:
								oe.apply_slow(2.5)
								_damage_enemy(oe, dmg * 0.85, end_pos, 0.12)
			return { "cast": true, "angle": base_ang }

		"cat_rogue":
			var cnt := 1 + mini(4, stars)
			AudioManager.play_dagger()
			for i in range(cnt):
				var a := base_ang + (float(i) - float(cnt - 1) * 0.5) * 0.22
				_projectiles.append({ "kind": "dagger", "pos": pos, "vel": Vector2.from_angle(a) * 580.0, "dmg": dmg, "crit": 0.24, "radius": 18.0, "life": 0.68, "color": Color("#b48cff"), "hits": {}, "pierce": 2, "trail": [] })
			return { "cast": true, "angle": base_ang }

		"red_panda":
			var cnt := 3 if stars >= 4 else (2 if stars >= 2 else 1)
			for i in range(cnt):
				var pick: BattleEnemy = target
				var jitter := Vector2.ZERO if i == 0 else Vector2(randf_range(-80.0, 80.0), randf_range(-80.0, 80.0))
				_fx.append({
					"kind": "meteor",
					"from_panda": true,
					"sx": pos.x,
					"sy": pos.y - 16.0,
					"tx": clampf(pick.position.x + jitter.x, 70.0, WORLD_W - 70.0),
					"ty": clampf(pick.position.y + jitter.y, 70.0, WORLD_H - 70.0),
					"life": 0.34 + i * 0.1,
					"max_life": 0.34 + i * 0.1,
					"impacted": false,
					"dmg": dmg,
					"radius": 80.0 + stars * 8.0,
				})
			return { "cast": true, "angle": base_ang }

		"lamb_oracle":
			var has_nova := GameState.has_mechanic("mech_lamb_nova")
			var beams := 3 if stars >= 4 else (2 if stars >= 2 else 1)
			AudioManager.play_starbeam()
			var near_list: Array[BattleEnemy] = []
			for e in _enemies:
				if is_instance_valid(e) and e.hp > 0 and e.position.distance_to(pos) <= 380.0:
					near_list.append(e)
			near_list.sort_custom(func(a: BattleEnemy, b: BattleEnemy) -> bool: return a.hp > b.hp)
			for i in range(beams):
				if near_list.is_empty(): break
				var t: BattleEnemy = near_list[i % near_list.size()]
				if not is_instance_valid(t): continue
				_fx.append({ "kind": "beam", "pos": t.position, "life": 0.38, "max_life": 0.38, "color": Color("#ffca4b") })
				_spawn_vfx_anim(5, t.position, randf() * TAU, 1.55, 0.36)
				for e in _enemies.duplicate():
					if not is_instance_valid(e) or e.hp <= 0: continue
					if e.position.distance_to(t.position) <= 70.0 + e.radius:
						_damage_enemy(e, dmg, t.position, 0.15)
			if has_nova:
				_radiant_haste_t = maxf(_radiant_haste_t, 2.5)
				for o in _orbs:
					if is_instance_valid(o):
						o.magnetized = true
				_fx.append({ "kind": "radiant_pulse", "pos": _player_pos, "radius": 320.0, "life": 0.48, "max_life": 0.48 })
				_spawn_mech_pixelfx("lamb_nova", "holy/heal-aoe", _player_pos, 2.7, "holy", 1.15, 0.35)
			_shake_trauma = minf(1.0, _shake_trauma + 0.24)
			return { "cast": true, "angle": base_ang }

	return { "cast": false, "angle": 0.0 }

func _damage_enemy(e: BattleEnemy, raw_dmg: float, from_pos: Vector2, extra_crit: float, allow_splash: bool = true) -> bool:
	if not is_instance_valid(e) or e.hp <= 0:
		return false
	var is_crit := randf() < (float(_stats["crit_chance"]) + extra_crit)
	var dmg := maxi(1, int(round(raw_dmg * (float(_stats["crit_mult"]) if is_crit else 1.0))))
	var e_pos := e.position
	var e_acc := e.accent_color
	var e_uid := e.enemy_id
	e.take_damage(dmg, from_pos)
	AudioManager.play_hit(is_crit)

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

	var splash_ratio := float(_stats["crit_splash"])
	if is_crit and allow_splash and splash_ratio > 0.0:
		var sr := 72.0
		_spawn_vfx_anim(4, e_pos, randf() * TAU, 1.25, 0.28)
		for other in _enemies.duplicate():
			if not is_instance_valid(other) or other.hp <= 0 or other.enemy_id == e_uid: continue
			if other.position.distance_to(e_pos) <= sr + other.radius:
				_damage_enemy(other, float(dmg) * splash_ratio, e_pos, -1.0, false)
	return is_crit

func _on_enemy_died(e: BattleEnemy) -> void:
	_kills += 1
	_combo += 1
	_combo_timer = 2.4
	_max_combo = maxi(_max_combo, _combo)
	AudioManager.play_kill()
	if e.is_boss:
		_boss_slain = true
		_shake_trauma = 0.85
		_hitstop_timer = 0.055
		AudioManager.play_finish()
	elif e.is_elite:
		_shake_trauma = minf(1.0, _shake_trauma + (0.55 if e.is_mimic else 0.28))

	_spawn_vfx_anim(7, e.position, randf() * TAU, 2.0 if e.is_boss else (1.25 if e.is_elite else 0.92), 0.30, 0, 4)
	for _k in range(36 if e.is_boss else (24 if e.is_mimic else 11)):
		_particles.append({
			"pos": e.position,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(75.0, 240.0) + Vector2(0.0, -75.0),
			"color": Color("#fff7cc") if _k % 3 == 0 else e.accent_color,
			"size": 9.0 if e.is_boss else (8.0 if e.is_mimic else 6.0),
			"life": randf_range(0.36, 0.65),
		})

	var mimic_mult := float(_stats["mimic_reward_mult"]) if e.is_mimic else 1.0
	var total_gold := maxi(1, int(round((float(e.gold_drop) + float(_stats["extra_flat_gold"])) * float(_stats["gold_mult"]) * mimic_mult)))
	var pieces := 28 if e.is_boss else (14 if e.is_mimic else (5 if e.is_elite else mini(3, maxi(1, total_gold / 3))))
	var per_coin := maxi(1, total_gold / pieces)
	for i in range(pieces):
		var orb := LootOrb.new()
		orb.position = e.position
		var val := maxi(1, total_gold - per_coin * (pieces - 1)) if i == pieces - 1 else per_coin
		orb.setup("coin", val, Vector2.from_angle(randf() * TAU) * randf_range(85.0, 210.0 if e.is_boss else 165.0), _vacuum_triggered)
		add_child(orb)
		_orbs.append(orb)

	if randf() < minf(1.0, e.crystal_chance * float(_stats["crystal_mult"])):
		var total_c := maxi(1, int(round(float(e.crystal_amount) * float(_stats["crystal_mult"]) * mimic_mult)))
		var c_pieces := 6 if e.is_boss else 1
		var per_c := maxi(1, total_c / c_pieces)
		for ci in range(c_pieces):
			var c_orb := LootOrb.new()
			c_orb.position = e.position
			var cval := maxi(1, total_c - per_c * (c_pieces - 1)) if ci == c_pieces - 1 else per_c
			c_orb.setup("crystal", cval, Vector2.from_angle(randf() * TAU) * randf_range(85.0, 185.0), _vacuum_triggered)
			add_child(c_orb)
			_orbs.append(c_orb)

	if e.is_boss:
		_show_banner("★ 击破巨型史莱姆王! 狂爆 +%d 金币喷泉! ★" % total_gold, 2.5)
	elif e.is_mimic:
		_mimics_slain += 1
		_show_banner("★ 敲开宝箱怪! 爆出 +%d 金币!" % total_gold, 1.8)

func _step_projectiles(dt: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var p := _projectiles[i]
		p["life"] = float(p["life"]) - dt
		var kind := String(p["kind"])
		var pos := Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		var vel := Vector2(p["vel"])
		if kind == "dagger" or kind == "frost_shard":
			var seek_r := 230.0 if kind == "frost_shard" else 190.0
			var turn_rate := 10.5 if kind == "frost_shard" else 8.0
			var near := _find_nearest_enemy(pos, seek_r, p["hits"])
			if near != null:
				var desired := pos.direction_to(near.position) * vel.length()
				vel = vel.lerp(desired, minf(1.0, dt * turn_rate))
				p["vel"] = vel
		elif kind == "boomerang_wave":
			p["spin"] = float(p["spin"]) + dt * 16.0
			if not bool(p["returning"]):
				p["return_t"] = float(p["return_t"]) - dt
				if float(p["return_t"]) <= 0.0:
					p["returning"] = true
					p["hits"] = {}
			else:
				var to_home := _player_pos - pos
				if to_home.length() <= 36.0:
					p["life"] = 0.0
				else:
					vel = vel.lerp(to_home.normalized() * 540.0, minf(1.0, dt * 11.0))
					p["vel"] = vel
		var tr: Array = p["trail"]
		tr.append(pos)
		if tr.size() > 6:
			tr.pop_front()
		p["pos"] = pos

		for e in _enemies.duplicate():
			if not is_instance_valid(e) or e.hp <= 0 or p["hits"].has(e.enemy_id): continue
			if pos.distance_to(e.position) <= float(p["radius"]) + e.radius:
				p["hits"][e.enemy_id] = true
				var e_pos: Vector2 = e.position
				if kind == "icebolt" or kind == "frost_shard":
					e.apply_slow(1.8 if kind == "frost_shard" else 1.6)
				if kind == "dagger":
					_spawn_vfx_anim(3, e_pos, randf() * TAU, 0.88, 0.20)
				var hit_crit := _damage_enemy(e, float(p["dmg"]), pos, float(p["crit"]))
				if kind == "dagger" and hit_crit and GameState.has_mechanic("mech_cat_phantom"):
					_trigger_cat_phantom_strike(e, e_pos, float(p["dmg"]) * 1.15)
				p["pierce"] = int(p["pierce"]) - 1
				if int(p["pierce"]) <= 0:
					p["life"] = 0.0
					break
		if float(p["life"]) <= 0.0 or not WORLD_RECT.grow(100.0).has_point(pos):
			_projectiles.remove_at(i)

func _trigger_cat_phantom_strike(orig_target: BattleEnemy, fallback_pos: Vector2, bonus_dmg: float) -> void:
	var strike_target: BattleEnemy = orig_target if (is_instance_valid(orig_target) and orig_target.hp > 0) else _find_nearest_enemy(fallback_pos, 165.0)
	var strike_pos := strike_target.position if strike_target != null else fallback_pos
	var side_dir := Vector2.from_angle(randf() * TAU)
	var clone_pos := strike_pos + side_dir * 32.0
	_phantom_clones.append({
		"pos": clone_pos,
		"target_pos": strike_pos,
		"flip_x": side_dir.x > 0.0,
		"life": 0.30,
		"max_life": 0.30,
	})
	_spawn_mech_pixelfx("cat_phantom", "melee/claw-swipe", strike_pos, 2.2, "arcane", 1.35, 0.14)
	if strike_target != null and is_instance_valid(strike_target) and strike_target.hp > 0:
		_damage_enemy(strike_target, bonus_dmg, clone_pos, -1.0, false)

func _step_fx(dt: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var f := _fx[i]
		f["life"] = float(f["life"]) - dt
		if f["kind"] == "meteor" and not bool(f["impacted"]) and float(f["life"]) <= 0.14:
			f["impacted"] = true
			AudioManager.play_meteor()
			_shake_trauma = minf(1.0, _shake_trauma + 0.36)
			var mp := Vector2(float(f["tx"]), float(f["ty"]))
			_spawn_vfx_anim(4, mp, 0.0, float(f["radius"]) / 52.0, 0.36)
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				if e.position.distance_to(mp) <= float(f["radius"]) + e.radius:
					_damage_enemy(e, float(f["dmg"]), mp, 0.12)
			if bool(f.get("from_panda", false)) and GameState.has_mechanic("mech_panda_lava"):
				_spawn_mech_pixelfx("panda_lava", "explosions/small-explosion", mp, 2.2, "lava", 1.15, 0.20)
				if _lava_pools.size() >= 8:
					_lava_pools.remove_at(0)
				_lava_pools.append({
					"pos": mp,
					"radius": float(f["radius"]) * 0.90,
					"life": 3.0,
					"max_life": 3.0,
					"tick_cd": 0.15,
					"tick_dmg": float(f["dmg"]) * 0.30,
				})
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

func _step_mechanic_zones(dt: float) -> void:
	for i in range(_lava_pools.size() - 1, -1, -1):
		var lp: Dictionary = _lava_pools[i]
		lp["life"] = float(lp["life"]) - dt
		if float(lp["life"]) <= 0.0:
			_lava_pools.remove_at(i)
			continue
		lp["tick_cd"] = float(lp["tick_cd"]) - dt
		if float(lp["tick_cd"]) <= 0.0:
			lp["tick_cd"] = 0.38
			var pos: Vector2 = lp["pos"]
			var rad: float = float(lp["radius"])
			var tdmg: float = float(lp["tick_dmg"])
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				if e.position.distance_to(pos) <= rad + e.radius:
					_damage_enemy(e, tdmg, pos, 0.0, false)
			for _k in range(3):
				var off := Vector2.from_angle(randf() * TAU) * randf_range(6.0, rad * 0.85)
				_particles.append({
					"pos": pos + off,
					"vel": Vector2(randf_range(-18.0, 18.0), randf_range(-85.0, -40.0)),
					"color": Color("#ffae35") if randf() > 0.45 else Color("#ff5a36"),
					"size": 5.0,
					"life": randf_range(0.22, 0.38),
				})

	for i in range(_phantom_clones.size() - 1, -1, -1):
		var cl: Dictionary = _phantom_clones[i]
		cl["life"] = float(cl["life"]) - dt
		if float(cl["life"]) <= 0.0:
			_phantom_clones.remove_at(i)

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
		e.step_enemy(dt, _player_pos, WORLD_RECT, _obstacles)

func _step_orbs(dt: float) -> void:
	var mag_r := float(_stats["magnet_radius"])
	var pull_sp := float(_stats["magnet_pull_speed"])
	for i in range(_orbs.size() - 1, -1, -1):
		var o := _orbs[i]
		if not is_instance_valid(o):
			_orbs.remove_at(i)
			continue
		if o.step_orb(dt, _player_pos, mag_r, pull_sp, _vacuum_triggered, WORLD_RECT):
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
	_release_joystick()
	_boss_bar_panel.visible = false
	for o in _orbs:
		if is_instance_valid(o):
			if o.kind == "coin": _gold_earned += o.value
			else: _crystals_earned += o.value
			o.queue_free()
	_orbs.clear()
	AudioManager.play_finish()

	var is_best := GameState.record_run_result(_gold_earned, _crystals_earned, _kills)
	var best_str := "★ 刷新历史最高金币纪录! ★\n" if is_best else ""
	var boss_str := "★ 成功击破巨型草芽史莱姆王! ★\n\n" if _boss_slain else "\n"
	_summary_body.text = "%s%s获得金币：+%d\n获得魔晶：+%d\n击破小怪：%d 只  |  宝箱怪：%d 只\n最高连击：%d 连击\n\n当前总库存：%d 金币  /  %d 魔晶" % [
		best_str,
		boss_str,
		_gold_earned,
		_crystals_earned,
		_kills,
		_mimics_slain,
		_max_combo,
		int(GameState.save_data["gold"]),
		int(GameState.save_data["crystals"]),
	]
	_summary_backdrop.visible = true

# ==============================================================================
# WORLD-SPACE RENDERING (1440 x 1440 SEPHIRIA WOODLAND MAP + PIXEL VFX)
# ==============================================================================
func _draw() -> void:
	# 1. Outer deep forest border & sunlit meadow ground tiles
	draw_rect(Rect2(-120, -120, WORLD_W + 240, WORLD_H + 240), Color("#468742"))
	draw_rect(Rect2(0, 0, WORLD_W, WORLD_H), Color("#63ad56"))

	# Cull ground tiles to camera viewport for blazing 60fps performance!
	var cam_tl := _camera.position - Vector2(VIEW_W * 0.5 + 96.0, VIEW_H * 0.5 + 96.0)
	var cam_br := _camera.position + Vector2(VIEW_W * 0.5 + 96.0, VIEW_H * 0.5 + 96.0)
	var tile := 48
	var tx0 := maxi(int(WORLD_RECT.position.x), int(floor(cam_tl.x / tile)) * tile)
	var ty0 := maxi(int(WORLD_RECT.position.y), int(floor(cam_tl.y / tile)) * tile)
	var tx1 := mini(int(WORLD_RECT.end.x), int(ceil(cam_br.x / tile)) * tile)
	var ty1 := mini(int(WORLD_RECT.end.y), int(ceil(cam_br.y / tile)) * tile)
	for ty in range(ty0, ty1, tile):
		for tx in range(tx0, tx1, tile):
			var h := ((tx / tile) * 19 + (ty / tile) * 31) & 7
			var col := Color("#7cc96b") if h < 3 else (Color("#70be60") if h < 6 else Color("#87d472"))
			draw_rect(Rect2(tx, ty, tile, tile), col)

	# 2. Handcrafted Warm Dirt Crossroads & Central Bunnyville Cobblestone Plaza!
	var c := Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
	draw_rect(Rect2(WORLD_RECT.position.x + 12.0, c.y - 34.0, WORLD_RECT.size.x - 24.0, 68.0), Color("#dfc496"))
	draw_rect(Rect2(WORLD_RECT.position.x + 12.0, c.y - 24.0, WORLD_RECT.size.x - 24.0, 48.0), Color("#ebd4aa"))
	draw_rect(Rect2(c.x - 34.0, WORLD_RECT.position.y + 12.0, 68.0, WORLD_RECT.size.y - 24.0), Color("#dfc496"))
	draw_rect(Rect2(c.x - 24.0, WORLD_RECT.position.y + 12.0, 48.0, WORLD_RECT.size.y - 24.0), Color("#ebd4aa"))

	# Central Sunlit Stone Plaza
	draw_circle(c, 112.0, Color("#c7a675"))
	draw_circle(c, 104.0, Color("#f2e3c2"))
	draw_arc(c, 90.0, 0.0, TAU, 36, Color("#d4b98c"), 3.0)
	draw_circle(c, 34.0, Color("#e8d3a8"))
	draw_arc(c, 34.0, 0.0, TAU, 24, Color("#c7a675"), 2.0)

	# 3. Cozy Wooden Perimeter Fence along all 4 map borders!
	draw_rect(WORLD_RECT, Color("#8a5733"), false, 10.0)
	draw_rect(WORLD_RECT.grow(-3.0), Color("#c28955"), false, 4.0)
	var fence_src := Rect2(2.0 * 64.0, 0.0, 64.0, 64.0)
	for fx in range(int(WORLD_RECT.position.x), int(WORLD_RECT.end.x) + 1, 96):
		for fy in [WORLD_RECT.position.y, WORLD_RECT.end.y]:
			if fx >= cam_tl.x and fx <= cam_br.x and fy >= cam_tl.y and fy <= cam_br.y:
				draw_texture_rect_region(_env_tex, Rect2(fx - 22.0, fy - 24.0, 44.0, 44.0), fence_src)
	for fy in range(int(WORLD_RECT.position.y) + 96, int(WORLD_RECT.end.y), 96):
		for fx in [WORLD_RECT.position.x, WORLD_RECT.end.x]:
			if fx >= cam_tl.x and fx <= cam_br.x and fy >= cam_tl.y and fy <= cam_br.y:
				draw_texture_rect_region(_env_tex, Rect2(fx - 22.0, fy - 24.0, 44.0, 44.0), fence_src)

	# 4. Breeze Speed Ring Pads (pulsing mint-gold floral runes!)
	var pad_src := Rect2(6.0 * 64.0, 0.0, 64.0, 64.0)
	for bp in _breeze_pads:
		var p: Vector2 = bp["pos"]
		var ready_p := float(bp["cd"]) <= 0.0
		var sc := (1.05 + sin(_elapsed * 5.0) * 0.08) if ready_p else 0.88
		var tint := Color.WHITE if ready_p else Color(1.0, 1.0, 1.0, 0.35)
		draw_set_transform(p, _elapsed * (1.2 if ready_p else 0.2), Vector2(sc, sc))
		draw_texture_rect_region(_env_tex, Rect2(-32.0, -32.0, 64.0, 64.0), pad_src, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Interactive Swaying Pixel Grass & Wildflower Tufts!
	for g in _grass_tufts:
		var gp: Vector2 = g["pos"]
		if gp.x < cam_tl.x or gp.x > cam_br.x or gp.y < cam_tl.y or gp.y > cam_br.y:
			continue
		var wind := sin(_elapsed * 2.4 + float(g["phase"])) * 0.09
		var rot := wind + float(g["bend"])
		var sc := float(g["scale"])
		var gsrc := Rect2(float(g["env_idx"]) * 64.0, 0.0, 64.0, 64.0)
		draw_set_transform(gp, rot, Vector2(sc, sc))
		draw_texture_rect_region(_env_tex, Rect2(-32.0, -54.0, 64.0, 64.0), gsrc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Solid Woodland Landmarks (Oak Trees, Berry Bushes, Mossy Rocks with soft shadows!)
	for obs in _obstacles:
		var op: Vector2 = obs["pos"]
		if op.x < cam_tl.x - 60.0 or op.x > cam_br.x + 60.0 or op.y < cam_tl.y - 60.0 or op.y > cam_br.y + 60.0:
			continue
		var r := float(obs["radius"])
		draw_set_transform(op + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.48))
		draw_circle(Vector2.ZERO, r * 1.35, Color(0.16, 0.30, 0.14, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sc := float(obs["scale"])
		var osrc := Rect2(float(obs["env_idx"]) * 64.0, 0.0, 64.0, 64.0)
		var sz := 64.0 * sc
		draw_texture_rect_region(_env_tex, Rect2(op.x - sz * 0.5, op.y - sz * 0.68, sz, sz), osrc)

	# 6.5 Red Panda Awakening: Bubbling Pixel Lava Pools (3s ground scorch zones)
	for lp in _lava_pools:
		var lpos: Vector2 = lp["pos"]
		if lpos.x < cam_tl.x - 100.0 or lpos.x > cam_br.x + 100.0 or lpos.y < cam_tl.y - 100.0 or lpos.y > cam_br.y + 100.0:
			continue
		var lrad: float = float(lp["radius"])
		var la := clampf(float(lp["life"]) / 0.45, 0.0, 1.0)
		var pulse := 1.0 + sin(_elapsed * 7.5 + lpos.x) * 0.04
		draw_circle(lpos, lrad * pulse, Color(0.55, 0.12, 0.08, 0.55 * la))
		draw_circle(lpos, lrad * 0.78 * pulse, Color(0.92, 0.34, 0.12, 0.65 * la))
		draw_circle(lpos, lrad * 0.45 * pulse, Color(1.0, 0.68, 0.20, 0.60 * la))
		draw_arc(lpos, lrad * pulse, 0.0, TAU, 28, Color(1.0, 0.84, 0.36, 0.78 * la), 3.0)
		for bi in range(4):
			var ba := _elapsed * 1.4 + float(bi) * (TAU * 0.25) + lpos.y * 0.02
			var br := lrad * (0.28 + 0.42 * absf(sin(_elapsed * 2.2 + float(bi))))
			var bp := lpos + Vector2.from_angle(ba) * br
			draw_rect(Rect2(bp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(1.0, 0.94, 0.55, 0.85 * la))

	# 7. Magnet Ring around player squad (glows gold when Radiant Haste active, mint when Breeze Boosted!)
	var mag_r := float(_stats.get("magnet_radius", 96.0))
	var ring_col := Color(1.0, 0.86, 0.34, 0.82) if _radiant_haste_t > 0.0 else (Color(0.55, 0.98, 0.85, 0.65) if _speed_boost_t > 0.0 else Color(1.0, 0.97, 0.80, 0.42))
	draw_arc(_player_pos, mag_r, 0.0, TAU, 48, ring_col, 3.2 if _radiant_haste_t > 0.0 else 2.5)

	# 8. Hero Ground Shadows & Footstep Cozy Pixel Dust Puffs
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

	# 9. Pixel Afterimages & Cat Rogue Shadow Clones
	for ai in _afterimages:
		var a := clampf(float(ai["life"]) / float(ai["max_life"]), 0.0, 1.0) * 0.45
		var col: Color = ai["color"]
		var src := Rect2(int(ai["idx"]) * 128, int(ai["row"]) * 128, 128, 128)
		var sx := -0.50 if bool(ai["flip_x"]) else 0.50
		draw_set_transform(Vector2(ai["pos"]), 0.0, Vector2(sx, 0.50))
		draw_texture_rect_region(_heroes_anim_tex, Rect2(-64.0, -64.0, 128.0, 128.0), src, Color(col.r, col.g, col.b, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for cl in _phantom_clones:
		var ca := clampf(float(cl["life"]) / maxf(0.01, float(cl["max_life"])), 0.0, 1.0)
		var cpos: Vector2 = cl["pos"]
		var tpos: Vector2 = cl["target_pos"]
		draw_line(cpos, tpos, Color(0.76, 0.52, 1.0, ca * 0.85), 5.0)
		draw_line(cpos, tpos, Color(1.0, 0.94, 1.0, ca * 0.90), 2.0)
		var csrc := Rect2(4.0 * 128.0, 5.0 * 128.0, 128.0, 128.0)
		var csx := -0.52 if bool(cl["flip_x"]) else 0.52
		draw_set_transform(cpos, 0.0, Vector2(csx, 0.52))
		draw_texture_rect_region(_heroes_anim_tex, Rect2(-64.0, -64.0, 128.0, 128.0), csrc, Color(0.74, 0.48, 1.0, ca * 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 10. Projectiles
	for p in _projectiles:
		var pos: Vector2 = p["pos"]
		var ang := Vector2(p["vel"]).angle()
		var col: Color = p["color"]
		var kind := String(p["kind"])
		var tr: Array = p["trail"]
		for ti in range(tr.size()):
			var frac := float(ti + 1) / float(max(1, tr.size()))
			var sz := 3.0 + frac * 5.0
			draw_rect(Rect2(Vector2(tr[ti]) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), Color(col.r, col.g, col.b, frac * 0.55))

		if kind == "wave":
			var src := Rect2(1.0 * VFX_FRAME_SIZE, 0.0, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
			draw_set_transform(pos, ang, Vector2(0.75, 0.75))
			draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src)
		elif kind == "boomerang_wave":
			var bsrc := Rect2(1.0 * VFX_FRAME_SIZE, 0.0, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
			draw_set_transform(pos, float(p["spin"]), Vector2(0.86, 0.86))
			draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), bsrc, Color("#b8f5ff"))
			draw_set_transform(pos, float(p["spin"]) + PI, Vector2(0.72, 0.72))
			draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), bsrc, Color("#ffe885"))
		elif kind == "dagger":
			var src := Rect2(4.0 * 64.0, 0.0, 64.0, 64.0)
			draw_set_transform(pos, ang, Vector2(0.62, 0.62))
			draw_texture_rect_region(_weapons_tex, Rect2(-32.0, -32.0, 64.0, 64.0), src)
		elif kind == "frost_shard":
			draw_set_transform(pos, ang, Vector2.ONE)
			var pts := PackedVector2Array([Vector2(12.0, 0.0), Vector2(0.0, -6.0), Vector2(-10.0, 0.0), Vector2(0.0, 6.0)])
			draw_colored_polygon(pts, Color("#5ce1ff"))
			var inner := PackedVector2Array([Vector2(8.0, 0.0), Vector2(0.0, -3.0), Vector2(-5.0, 0.0), Vector2(0.0, 3.0)])
			draw_colored_polygon(inner, Color("#ffffff"))
		else:
			draw_set_transform(pos, ang, Vector2.ONE)
			draw_rect(Rect2(-10.0, -5.0, 20.0, 10.0), Color("#188ad2"))
			draw_rect(Rect2(-8.0, -3.0, 18.0, 6.0), Color("#7ce8ff"))
			draw_rect(Rect2(-2.0, -2.0, 12.0, 4.0), Color("#ffffff"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 11. Beams, Lightning Chains, Tossing Alchemy Flasks, Awakening Rings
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
			"thunder_ring":
				var tp: Vector2 = f["pos"]
				var tr_r := float(f["radius"]) * (0.35 + 0.65 * (1.0 - pow(1.0 - t, 3.0)))
				draw_circle(tp, tr_r, Color(0.24, 0.78, 1.0, alpha * 0.22))
				draw_arc(tp, tr_r, 0.0, TAU, 32, Color(0.48, 0.95, 1.0, alpha * 0.92), 5.0)
				draw_arc(tp, tr_r * 0.72, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, alpha * 0.85), 2.5)
				if t < 0.45:
					var sky_a := (1.0 - t / 0.45)
					draw_line(tp + Vector2(0.0, -380.0), tp, Color(0.45, 0.94, 1.0, sky_a * 0.85), 10.0)
					draw_line(tp + Vector2(0.0, -380.0), tp, Color(1.0, 1.0, 1.0, sky_a), 4.0)
			"radiant_pulse":
				var rp: Vector2 = f["pos"]
				var rr := float(f["radius"]) * (0.15 + 0.85 * (1.0 - pow(1.0 - t, 2.0)))
				draw_arc(rp, rr, 0.0, TAU, 48, Color(1.0, 0.86, 0.34, alpha * 0.85), 6.0)
				draw_arc(rp, rr * 0.86, 0.0, TAU, 40, Color(1.0, 0.98, 0.82, alpha * 0.65), 2.5)
			"meteor":
				var mp := Vector2(float(f["tx"]), float(f["ty"]))
				if not bool(f["impacted"]):
					draw_arc(mp, float(f["radius"]) * (0.45 + t * 0.55), 0.0, TAU, 24, Color(0.95, 0.36, 0.22, 0.75), 3.0)
					var fall_p := minf(1.0, t / 0.72)
					var start_p := Vector2(float(f["sx"]), float(f["sy"]))
					var flask_pos := start_p.lerp(mp, fall_p) + Vector2(0.0, -sin(fall_p * PI) * 145.0)
					var src := Rect2(3.0 * 64.0, 0.0, 64.0, 64.0)
					draw_set_transform(flask_pos, fall_p * TAU * 2.5, Vector2(0.84, 0.84))
					draw_texture_rect_region(_weapons_tex, Rect2(-32.0, -32.0, 64.0, 64.0), src)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"beam":
				var bp: Vector2 = f["pos"]
				var bw := 54.0 * (1.0 - t * 0.4)
				var top_y := bp.y - 520.0
				draw_rect(Rect2(bp.x - bw * 0.5, top_y, bw, 536.0), Color(0.88, 0.56, 0.08, alpha * 0.45))
				draw_rect(Rect2(bp.x - bw * 0.34, top_y, bw * 0.68, 536.0), Color(1.0, 0.84, 0.32, alpha * 0.75))
				draw_rect(Rect2(bp.x - bw * 0.16, top_y, bw * 0.32, 536.0), Color(1.0, 1.0, 0.94, alpha * 0.95))

	# 12. Pixel Sprite-Sheet Sequence VFX
	for v in _vfx_anims:
		var prog := clampf(1.0 - float(v["life"]) / maxf(0.001, float(v["max_life"])), 0.0, 0.999)
		var f_idx := int(v["start_frame"]) + int(floor(prog * float(v["frame_count"])))
		var src := Rect2(float(f_idx) * VFX_FRAME_SIZE, float(v["row"]) * VFX_FRAME_SIZE, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
		var sc := float(v["scale"])
		draw_set_transform(Vector2(v["pos"]), float(v["rot"]), Vector2(sc, sc))
		draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src, Color(v["tint"]))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 13. Outlined Pixel Chunks, Butterflies, Sunlit Pollen & Soft Drifting Cloud Shadows
	for p in _particles:
		var s := float(p["size"])
		var pos: Vector2 = p["pos"]
		draw_rect(Rect2(pos - Vector2(s * 0.5 + 1.0, s * 0.5 + 1.0), Vector2(s + 2.0, s + 2.0)), Color("#3d261c", 0.65))
		draw_rect(Rect2(pos - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), p["color"])

	for b in _butterflies:
		var home: Vector2 = b["home"]
		var ph := float(b["phase"])
		var bp := home + Vector2(cos(_elapsed * 1.1 + ph) * 48.0, sin(_elapsed * 1.7 + ph) * 32.0)
		if bp.x < cam_tl.x or bp.x > cam_br.x or bp.y < cam_tl.y or bp.y > cam_br.y:
			continue
		var wing := 5.0 if sin(_elapsed * 16.0 + ph) > 0.0 else 2.0
		var bcol: Color = b["col"]
		draw_rect(Rect2(bp.x - wing - 1.0, bp.y - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bp.x + 1.0, bp.y - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bp.x - 1.0, bp.y - 2.0, 2.0, 5.0), Color("#3d261c"))

	for m in _pollen:
		var mp: Vector2 = m["pos"]
		if mp.x >= cam_tl.x and mp.x <= cam_br.x and mp.y >= cam_tl.y and mp.y <= cam_br.y:
			draw_rect(Rect2(mp, Vector2(4.0, 4.0)), Color(1.0, 0.98, 0.82, 0.55))

	for cl in _clouds:
		var cp: Vector2 = cl["pos"]
		draw_set_transform(cp, 0.0, Vector2(1.0, float(cl["ry"]) / float(cl["rx"])))
		draw_circle(Vector2.ZERO, float(cl["rx"]), Color(0.14, 0.28, 0.16, 0.085))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 14. Elastic 4-Way Outlined Damage Numbers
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

# ==============================================================================
# SCREEN-SPACE OVERLAY: VIRTUAL JOYSTICK + REAL-TIME CORNER MINIMAP
# ==============================================================================
func _draw_screen_overlay() -> void:
	if not _running:
		return
	var font := ThemeDB.fallback_font

	# 1. Corner Pixel Minimap (top-right below HUD: 422, 102, 106x106)
	var mm := Rect2(422.0, 102.0, 106.0, 106.0)
	_hud_overlay.draw_rect(mm.grow(3.0), Color("#3d261c"))
	_hud_overlay.draw_rect(mm, Color(0.38, 0.68, 0.34, 0.90))
	# Crossroads on minimap
	var mx_c := mm.position.x + mm.size.x * 0.5
	var my_c := mm.position.y + mm.size.y * 0.5
	_hud_overlay.draw_rect(Rect2(mm.position.x + 4.0, my_c - 3.0, mm.size.x - 8.0, 6.0), Color("#ebd4aa", 0.85))
	_hud_overlay.draw_rect(Rect2(mx_c - 3.0, mm.position.y + 4.0, 6.0, mm.size.y - 8.0), Color("#ebd4aa", 0.85))
	_hud_overlay.draw_circle(Vector2(mx_c, my_c), 8.0, Color("#f2e3c2"))

	var sx := mm.size.x / WORLD_W
	var sy := mm.size.y / WORLD_H
	for obs in _obstacles:
		if obs["kind"] == "tree":
			var op := mm.position + Vector2(float(obs["pos"].x) * sx, float(obs["pos"].y) * sy)
			_hud_overlay.draw_circle(op, 2.6, Color("#2f6e33"))
	for bp in _breeze_pads:
		var pp := mm.position + Vector2(float(bp["pos"].x) * sx, float(bp["pos"].y) * sy)
		_hud_overlay.draw_circle(pp, 3.0, Color("#6ef2d6"))
	for e in _enemies:
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		var ep := mm.position + Vector2(e.position.x * sx, e.position.y * sy)
		if e.is_boss:
			var pr := 5.5 + sin(_elapsed * 9.0) * 1.4
			_hud_overlay.draw_circle(ep, pr, Color("#ffca4b"))
			_hud_overlay.draw_circle(ep, 3.8, Color("#ef4444"))
		elif e.is_mimic:
			_hud_overlay.draw_circle(ep, 4.2, Color("#ffca4b"))
		else:
			_hud_overlay.draw_rect(Rect2(ep - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color("#ff6b6b"))

	# Player position marker on minimap
	var pl_mm := mm.position + Vector2(_player_pos.x * sx, _player_pos.y * sy)
	_hud_overlay.draw_circle(pl_mm, 4.6, Color("#3d261c"))
	_hud_overlay.draw_circle(pl_mm, 3.2, Color("#fffef4"))
	_hud_overlay.draw_string(font, Vector2(mm.position.x, mm.end.y + 14.0), "兔村草地", HORIZONTAL_ALIGNMENT_CENTER, mm.size.x, 12, Color("#fff9e3"))

	# 2. Cozy Sephiria Floating Virtual Joystick Wheel!
	var j_alpha := 0.92 if (_joy_active or _move_dir.length() > 0.05 and _player_vel.length() > 30.0) else 0.56
	var outer_r := JOY_MAX_R + 8.0
	# Soft warm cream parchment outer wheel
	_hud_overlay.draw_circle(_joy_origin, outer_r, Color(0.98, 0.94, 0.84, 0.34 * j_alpha))
	_hud_overlay.draw_arc(_joy_origin, outer_r, 0.0, TAU, 36, Color(0.24, 0.15, 0.11, 0.72 * j_alpha), 4.0)
	_hud_overlay.draw_arc(_joy_origin, outer_r - 5.0, 0.0, TAU, 36, Color(1.0, 0.96, 0.82, 0.75 * j_alpha), 2.0)

	# 4 subtle directional ticks on outer ring
	for k in range(4):
		var a := float(k) * PI * 0.5
		var p0 := _joy_origin + Vector2.from_angle(a) * (outer_r - 12.0)
		var p1 := _joy_origin + Vector2.from_angle(a) * (outer_r - 4.0)
		_hud_overlay.draw_line(p0, p1, Color(0.36, 0.24, 0.16, 0.55 * j_alpha), 3.0)

	# Active direction stem & highlight arc
	var delta := _joy_knob - _joy_origin
	if delta.length() > 6.0:
		_hud_overlay.draw_line(_joy_origin, _joy_knob, Color(1.0, 0.82, 0.32, 0.80), 8.0)

	# Tactile golden-oak thumbstick knob
	var knob_r := 25.0
	_hud_overlay.draw_circle(_joy_knob + Vector2(0, 3), knob_r, Color(0.24, 0.15, 0.11, 0.35 * j_alpha))
	_hud_overlay.draw_circle(_joy_knob, knob_r, Color(0.96, 0.76, 0.28, 0.94 * j_alpha))
	_hud_overlay.draw_circle(_joy_knob + Vector2(-4, -5), knob_r * 0.42, Color(1.0, 0.96, 0.80, 0.75 * j_alpha))
	_hud_overlay.draw_arc(_joy_knob, knob_r, 0.0, TAU, 24, Color(0.24, 0.15, 0.11, 0.92 * j_alpha), 3.5)
