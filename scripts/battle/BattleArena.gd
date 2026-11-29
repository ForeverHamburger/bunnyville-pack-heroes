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

const STAGE_BIOMES: Array[Dictionary] = [
	{
		"name": "晨曦草地",
		"boss_name": "巨型草芽史莱姆王",
		"outer_col": Color("#417848"),
		"floor_a": Color("#5aa352"),
		"floor_b": Color("#4c8f4a"),
		"plaza_col": Color("#b8ad99"),
		"rim_col": Color("#f0b432"),
		"rune_col": Color("#7ef0d6"),
		"mm_turf": Color("#56994c"),
		"mm_road": Color("#c9a574"),
		"mm_plaza": Color("#c9c2b2"),
		"reward_mult": 1.0,
	},
	{
		"name": "露珠花林",
		"boss_name": "晶露花灵史莱姆王",
		"outer_col": Color("#2d5c66"),
		"floor_a": Color("#3f7e8a"),
		"floor_b": Color("#356d78"),
		"plaza_col": Color("#99a4bd"),
		"rim_col": Color("#7ce8ff"),
		"rune_col": Color("#7ce8ff"),
		"mm_turf": Color("#3c7a82"),
		"mm_road": Color("#a89ec2"),
		"mm_plaza": Color("#b5c2db"),
		"reward_mult": 1.18,
	},
	{
		"name": "史莱姆王座",
		"boss_name": "黄金史莱姆大帝",
		"outer_col": Color("#6e6638"),
		"floor_a": Color("#9e944d"),
		"floor_b": Color("#877e40"),
		"plaza_col": Color("#c9b58a"),
		"rim_col": Color("#f0b432"),
		"rune_col": Color("#ffd954"),
		"mm_turf": Color("#8f8745"),
		"mm_road": Color("#cbb48a"),
		"mm_plaza": Color("#e0cf9c"),
		"reward_mult": 1.38,
	},
]

var _heroes_anim_tex: Texture2D
var _enemies_anim_tex: Texture2D
var _weapons_tex: Texture2D
var _vfx_tex: Texture2D
var _env_tex: Texture2D
var _tiles_tex: Texture2D
var _hit_shader: Shader
var _vfx_layer: Node2D
var _biome_idx: int = 0
var _boss_title_lbl: Label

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

# V4 Pure-Code Lush Biome Tilemap & Y-Sorted Grounded Props Data
var _v4_tiles_tex: Texture2D
var _v4_props_tex: Texture2D
var _v4_map_data: Dictionary = {}
var _v4_tiles_decals: Dictionary = {}
var _v4_props_defs: Dictionary = {}
var _v4_ground_props: Array[Dictionary] = []
var _v4_prop_shadows: Array[Dictionary] = []
var _v4_decals: Array = []
var _v4_ground_grid: Array = []
var _v4_overlay_grid: Array = []
var _v4_outer_color: Color = Color("#417848")
var _v4_tile_cols: int = 16
var _world_ysort: Node2D
var _minimap_frame_tex: Texture2D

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

static func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_biome_idx = clampi(GameState.selected_stage_idx, 0, STAGE_BIOMES.size() - 1)
	_heroes_anim_tex = load("res://assets/sprites/heroes_anim.png")
	_enemies_anim_tex = load("res://assets/sprites/enemies_anim.png")
	_weapons_tex = load("res://assets/sprites/weapons_atlas.png")
	_vfx_tex = load("res://assets/sprites/vfx_atlas.png")
	_env_tex = load("res://assets/sprites/env_atlas.png")
	_tiles_tex = load("res://assets/sprites/battle_tiles.png")
	_hit_shader = load("res://shaders/hit_flash.gdshader")
	_minimap_frame_tex = load("res://assets/ui/v4/minimap_frame.png")

	# Load V4 biome tiles, props & map JSON!
	_v4_tiles_tex = load("res://assets/env/tiles_%d.png" % _biome_idx)
	_v4_props_tex = load("res://assets/env/props_%d.png" % _biome_idx)
	var tiles_json := _load_json_dict("res://assets/env/tiles_%d.json" % _biome_idx)
	_v4_tile_cols = int(tiles_json.get("cols", 16))
	_v4_tiles_decals = tiles_json.get("decals", {})
	var props_all := _load_json_dict("res://assets/env/props.json")
	var biomes_dict: Dictionary = props_all.get("biomes", {})
	var b_entry: Dictionary = biomes_dict.get(str(_biome_idx), {})
	_v4_props_defs = b_entry.get("props", {})
	_v4_map_data = _load_json_dict("res://assets/env/map_%d.json" % _biome_idx)
	_v4_ground_grid = _v4_map_data.get("ground", [])
	_v4_overlay_grid = _v4_map_data.get("overlay", [])
	_v4_decals = _v4_map_data.get("decals", [])
	_v4_outer_color = Color(String(_v4_map_data.get("outer_color", "#417848")))

	_camera = Camera2D.new()
	_camera.position = Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
	add_child(_camera)

	# Y-Sorted world layer for trees, bushes, lanterns, pillars, heroes, enemies & Boss!
	_world_ysort = Node2D.new()
	_world_ysort.y_sort_enabled = true
	_world_ysort.z_index = 10
	_world_ysort.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_world_ysort)

	_vfx_layer = Node2D.new()
	_vfx_layer.z_index = 18
	_vfx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_vfx_layer)

	_build_map_world()
	_build_hud()
	start_run()

# ==============================================================================
# V4 LUSH PURE-CODE BIOME WORLD LAYOUT (1440 x 1440) WITH Y-SORTED GROUNDED PROPS
# ==============================================================================
func _build_map_world() -> void:
	_obstacles.clear()
	_grass_tufts.clear()
	_breeze_pads.clear()
	_v4_ground_props.clear()
	_v4_prop_shadows.clear()
	_clouds.clear()
	_butterflies.clear()
	_pollen.clear()

	# Populate breeze speed pads from V4 map JSON
	var pads_arr: Array = _v4_map_data.get("pads", [])
	if pads_arr.is_empty():
		pads_arr = [
			{"x": 312.0, "y": 720.0}, {"x": 1128.0, "y": 720.0},
			{"x": 720.0, "y": 312.0}, {"x": 720.0, "y": 1128.0},
		]
	for bp in pads_arr:
		_breeze_pads.append({ "pos": Vector2(float(bp["x"]), float(bp["y"])), "cd": 0.0 })

	# Populate grounded props, contact shadows, collision obstacles & Y-sorted sprites!
	var map_props: Array = _v4_map_data.get("props", [])
	for mp in map_props:
		var pname := String(mp.get("name", ""))
		if not _v4_props_defs.has(pname):
			continue
		var pdef: Dictionary = _v4_props_defs[pname]
		var foot := Vector2(float(mp["x"]), float(mp["y"]))
		var rad := float(mp.get("r", pdef.get("radius", 0.0)))
		var rect_a: Array = pdef["rect"]
		var anch_a: Array = pdef["anchor"]
		var src_r := Rect2(float(rect_a[0]), float(rect_a[1]), float(rect_a[2]), float(rect_a[3]))
		var anch := Vector2(float(anch_a[0]), float(anch_a[1]))

		if pdef.has("shadow"):
			var sh: Dictionary = pdef["shadow"]
			var sr: Array = sh["rect"]
			var sa: Array = sh["anchor"]
			_v4_prop_shadows.append({
				"src": Rect2(float(sr[0]), float(sr[1]), float(sr[2]), float(sr[3])),
				"dst": Rect2(roundf(foot.x - float(sa[0])), roundf(foot.y - float(sa[1])), float(sr[2]), float(sr[3])),
			})

		if String(pdef.get("layer", "ysort")) == "ground":
			_v4_ground_props.append({
				"src": src_r,
				"dst": Rect2(roundf(foot.x - anch.x), roundf(foot.y - anch.y), src_r.size.x, src_r.size.y),
			})
		elif _v4_props_tex != null:
			var sp := Sprite2D.new()
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.centered = false
			var at := AtlasTexture.new()
			at.atlas = _v4_props_tex
			at.region = src_r
			sp.texture = at
			sp.position = Vector2(roundf(foot.x), roundf(foot.y))
			sp.offset = Vector2(-anch.x, -anch.y)
			_world_ysort.add_child(sp)

		if rad > 1.0:
			var kind := "tree" if pname.begins_with("tree") else ("bush" if pname == "bush" else "rock")
			_obstacles.append({ "kind": kind, "pos": foot, "radius": rad })

	# Ambient butterflies & sunlit pollen motes across the biome
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129 + _biome_idx * 97
	var bcols: Array[Color] = [Color("#fff380"), Color("#ffb3d9"), Color("#a6e8ff")]
	for i in range(9):
		_butterflies.append({
			"home": Vector2(rng.randf_range(180.0, WORLD_W - 180.0), rng.randf_range(180.0, WORLD_H - 180.0)),
			"phase": rng.randf() * TAU,
			"col": bcols[i % bcols.size()],
		})
	for i in range(32):
		_pollen.append({
			"pos": Vector2(rng.randf_range(60.0, WORLD_W - 60.0), rng.randf_range(60.0, WORLD_H - 60.0)),
			"speed": rng.randf_range(14.0, 28.0),
			"phase": rng.randf() * TAU,
		})

func _build_hud() -> void:
	var biome: Dictionary = STAGE_BIOMES[_biome_idx]
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	# Screen-space overlay for Pixel Virtual Joystick & Pixel Corner Minimap!
	_hud_overlay = Control.new()
	_hud_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_overlay.draw.connect(_draw_screen_overlay)
	_hud_layer.add_child(_hud_overlay)

	# Top V4 Dark-Wood & Gold-Trim Battle HUD Bar
	var top := PanelContainer.new()
	top.position = Vector2(10, 8)
	top.size = Vector2(VIEW_W - 20, 84)
	top.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_theme_stylebox_override("panel", BunnyUI.make_hud_panel())
	_hud_layer.add_child(top)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	top.add_child(hb)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 4)
	hb.add_child(left)

	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 5)
	var ico_g := BunnyUI.make_v4_icon("coin", 20.0)
	ico_g.custom_minimum_size = Vector2(20, 20)
	g_row.add_child(ico_g)
	_lbl_gold = BunnyUI.make_label("+0 金币", 15, Color("#ffe88a"), HORIZONTAL_ALIGNMENT_LEFT, 2, BunnyUI.INK)
	g_row.add_child(_lbl_gold)
	left.add_child(g_row)

	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 5)
	var ico_c := BunnyUI.make_v4_icon("crystal", 20.0)
	ico_c.custom_minimum_size = Vector2(20, 20)
	c_row.add_child(ico_c)
	_lbl_crystal = BunnyUI.make_label("+0 魔晶", 15, Color("#8ce4ff"), HORIZONTAL_ALIGNMENT_LEFT, 2, BunnyUI.INK)
	c_row.add_child(_lbl_crystal)
	left.add_child(c_row)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 4)
	hb.add_child(center)
	_lbl_timer = BunnyUI.make_label("20.0s", 22, Color("#fffbef"), HORIZONTAL_ALIGNMENT_CENTER, 3, BunnyUI.INK)
	center.add_child(_lbl_timer)

	_timer_bar = BunnyUI.make_progress_bar(BunnyUI.GOLD)
	_timer_bar.value = 100.0
	_timer_bar.custom_minimum_size = Vector2(162, 14)
	center.add_child(_timer_bar)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 4)
	hb.add_child(right)
	var stg_row := HBoxContainer.new()
	stg_row.alignment = BoxContainer.ALIGNMENT_END
	stg_row.add_theme_constant_override("separation", 4)
	var ico_st := BunnyUI.make_v4_icon("star", 16.0)
	ico_st.custom_minimum_size = Vector2(16, 16)
	stg_row.add_child(ico_st)
	var stg_tag := BunnyUI.make_label(String(biome["name"]), 13, Color("#ffe88a"), HORIZONTAL_ALIGNMENT_RIGHT, 2, BunnyUI.INK)
	stg_row.add_child(stg_tag)
	right.add_child(stg_row)

	var k_row := HBoxContainer.new()
	k_row.alignment = BoxContainer.ALIGNMENT_END
	k_row.add_theme_constant_override("separation", 4)
	var ico_sk := BunnyUI.make_v4_icon("skull", 18.0)
	ico_sk.custom_minimum_size = Vector2(18, 18)
	k_row.add_child(ico_sk)
	_lbl_kills = BunnyUI.make_label("击破 0", 15, Color("#fffbef"), HORIZONTAL_ALIGNMENT_RIGHT, 2, BunnyUI.INK)
	k_row.add_child(_lbl_kills)
	right.add_child(k_row)

	# Dedicated V4 Dark-Wood Boss HP Bar (hidden until Boss spawns!)
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.position = Vector2(10, 98)
	_boss_bar_panel.size = Vector2(398, 58)
	_boss_bar_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_bar_panel.add_theme_stylebox_override("panel", BunnyUI.make_hud_panel())
	_boss_bar_panel.visible = false
	_hud_layer.add_child(_boss_bar_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	_boss_bar_panel.add_child(bvb)
	var bhead := HBoxContainer.new()
	bhead.alignment = BoxContainer.ALIGNMENT_CENTER
	bhead.add_theme_constant_override("separation", 6)
	var ico_crown := BunnyUI.make_v4_icon("crown", 18.0)
	ico_crown.custom_minimum_size = Vector2(18, 18)
	bhead.add_child(ico_crown)
	_boss_title_lbl = BunnyUI.make_label("★ %s ★" % String(biome["boss_name"]), 14, Color("#ffe88a"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	bhead.add_child(_boss_title_lbl)
	bvb.add_child(bhead)

	_boss_bar = BunnyUI.make_progress_bar(Color("#e83845"))
	_boss_bar.value = 100.0
	_boss_bar.custom_minimum_size = Vector2(360, 14)
	bvb.add_child(_boss_bar)

	# Pixel Alert Banner
	_lbl_banner = BunnyUI.make_label("", 15, Color("#ffe88a"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	_lbl_banner.position = Vector2(12, 162)
	_lbl_banner.size = Vector2(394, 40)
	_lbl_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_banner.add_theme_stylebox_override("normal", BunnyUI.make_hud_panel())
	_lbl_banner.visible = false
	_hud_layer.add_child(_lbl_banner)

	# Bottom compact V4 pixel wood tip strip
	var bot := PanelContainer.new()
	bot.position = Vector2(0, VIEW_H - 36)
	bot.size = Vector2(VIEW_W, 36)
	bot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bot.add_theme_stylebox_override("panel", BunnyUI.make_wood_panel(0))
	_hud_layer.add_child(bot)
	var tip := BunnyUI.make_label("拖动像素轮盘 / WASD 走位探索 · 踩风环加速 · 迎战大王", 12, Color("#fff6de"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	bot.add_child(tip)

	# Pure Pixel 9-Slice Summary Overlay
	_summary_backdrop = ColorRect.new()
	_summary_backdrop.position = Vector2.ZERO
	_summary_backdrop.size = Vector2(VIEW_W, VIEW_H)
	_summary_backdrop.color = Color(0.12, 0.16, 0.12, 0.68)
	_summary_backdrop.visible = false
	_hud_layer.add_child(_summary_backdrop)

	var panel := PanelContainer.new()
	panel.position = Vector2(32, 180)
	panel.size = Vector2(VIEW_W - 64, 578)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, true))
	_summary_backdrop.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var title := BunnyUI.make_label("◆ %s 收割结算 ◆" % String(biome["name"]), 22, Color("#5c361e"), HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(title)

	_summary_body = BunnyUI.make_label("", 16, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_summary_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_summary_body)

	var btn_again := BunnyUI.make_button("▶ 再刷一局!", BunnyUI.EMERALD, BunnyUI.EMERALD_HI, 20)
	btn_again.custom_minimum_size = Vector2(0, 60)
	btn_again.pressed.connect(func() -> void:
		AudioManager.play_click()
		start_run()
	)
	vb.add_child(btn_again)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var btn_packs := BunnyUI.make_button("◆ 去撕卡包!", BunnyUI.SKY, BunnyUI.SKY_HI, 18)
	btn_packs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_packs.custom_minimum_size = Vector2(0, 54)
	btn_packs.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_packs.emit()
	)
	row.add_child(btn_packs)

	var btn_talents := BunnyUI.make_button("★ 点亮星盘!", BunnyUI.BERRY, BunnyUI.BERRY_HI, 18)
	btn_talents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_talents.custom_minimum_size = Vector2(0, 54)
	btn_talents.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_talents.emit()
	)
	row.add_child(btn_talents)

	var btn_hub := BunnyUI.make_button("返回空岛大厅", BunnyUI.WOOD_LIGHT, BunnyUI.WOOD_MID, 16)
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
	if _vfx_layer != null:
		for ch in _vfx_layer.get_children():
			ch.queue_free()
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
		sp.scale = Vector2(1.0, 1.0)
		sp.offset = Vector2(0.0, -54.0)
		_world_ysort.add_child(sp)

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
	var bname: String = String(STAGE_BIOMES[_biome_idx]["name"])
	_show_banner("◆ 进入 %s! 拖动轮盘走位爽刷! ◆" % bname, 2.2)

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

func _spawn_mech_pixelfx(key: String, effect_id: String, pos: Vector2, scale_fac: float = 2.2, palette_name: String = "", speed: float = 1.20, min_gap: float = 0.16, priority: bool = false) -> void:
	var last_t: float = float(_pixelfx_cd.get(key, -99.0))
	if _elapsed - last_t < min_gap:
		return
	if _vfx_layer != null and not priority and _vfx_layer.get_child_count() >= 14:
		return
	_pixelfx_cd[key] = _elapsed
	var parent_node: Node = _vfx_layer if _vfx_layer != null else self
	BunnyUI.spawn_pixelfx(parent_node, effect_id, pos, scale_fac, palette_name, speed)

# ==============================================================================
# FLOATING VIRTUAL JOYSTICK + WASD INPUT
# ==============================================================================
func _input(event: InputEvent) -> void:
	if not _running:
		return

	if event is InputEventScreenTouch:
		if event.pressed and event.position.y > 100.0 and event.position.y < VIEW_H - 36.0:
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
		if event.pressed and event.position.y > 100.0 and event.position.y < VIEW_H - 36.0:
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
	# Ambient sunlit pollen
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
			_spawn_mech_pixelfx("breeze", "holy/feather-burst", bpos, 2.3, "ice", 1.35, 0.25, true)
			_show_banner("◆ 踩中微风花环! 移速飙升 3 秒! ◆", 1.5)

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
			var orbit_r := 54.0 if cnt <= 3 else 68.0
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
					"pos": Vector2(m["pos"]) + Vector2(-vel.normalized().x * 10.0, 38.0),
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
		var lean := clampf(vel.x * 0.00040, -0.09, 0.09)
		sp.position = Vector2(roundf(Vector2(m["pos"]).x), roundf(Vector2(m["pos"]).y - float(m["bounce"]) * 6.0))
		var sc := 1.0 * (1.0 + float(m["bounce"]) * 0.08)
		sp.scale = Vector2(sc * f_mag * f_sign, sc)
		sp.rotation = lean

		# Route A 128x128 heroes carry sculpted 2.5D weapons & Row 5 strike smears directly!
		var wsp := m["weapon"] as Sprite2D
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
		_show_banner("◆ 全图微风磁吸收割! ◆", 1.3)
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

	_lbl_gold.text = "+%d 金币" % _gold_earned
	_lbl_crystal.text = "+%d 魔晶" % _crystals_earned
	_lbl_timer.text = "%.1fs" % remaining
	_lbl_timer.add_theme_color_override("font_color", Color("#ff6670") if remaining <= 5.0 else Color("#fffbef"))
	_timer_bar.value = (remaining / maxf(1.0, _duration)) * 100.0
	_lbl_kills.text = ("%d 连击!" % _combo) if _combo >= 3 else ("击破 %d" % _kills)
	_lbl_kills.add_theme_color_override("font_color", Color("#ffe066") if _combo >= 3 else Color("#fffbef"))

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
	var time_scale := (1.0 + (_elapsed / 24.0) * 0.65) * (1.0 + float(_biome_idx) * 0.14)
	e.setup(_next_uid, type_id, _enemies_anim_tex, _hit_shader, time_scale, _env_tex)
	_next_uid += 1
	var ang := randf() * TAU
	var dist := randf_range(290.0, 410.0)
	var sp := _player_pos + Vector2.from_angle(ang) * dist
	sp.x = clampf(sp.x, WORLD_RECT.position.x + 50.0, WORLD_RECT.end.x - 50.0)
	sp.y = clampf(sp.y, WORLD_RECT.position.y + 50.0, WORLD_RECT.end.y - 50.0)
	e.position = sp
	e.died.connect(_on_enemy_died)
	_world_ysort.add_child(e)
	_enemies.append(e)
	return e

func _spawn_boss() -> void:
	var b := BattleEnemy.new()
	var squad_pwr := float(_squad.size()) * float(_stats["damage_mult"])
	var boss_scale := clampf(0.45 + squad_pwr * 0.25, 0.55, 2.2) * (1.0 + float(_biome_idx) * 0.15)
	b.setup(_next_uid, "slime_king", _enemies_anim_tex, _hit_shader, boss_scale, _env_tex)
	_next_uid += 1
	var dir := _move_dir if _move_dir.length() > 0.1 else Vector2.UP
	var bp := _player_pos + dir * 255.0
	bp.x = clampf(bp.x, WORLD_RECT.position.x + 90.0, WORLD_RECT.end.x - 90.0)
	bp.y = clampf(bp.y, WORLD_RECT.position.y + 90.0, WORLD_RECT.end.y - 90.0)
	b.position = bp
	b.died.connect(_on_enemy_died)
	b.boss_slammed.connect(_on_boss_slammed)
	_world_ysort.add_child(b)
	_enemies.append(b)
	_boss_ref = b
	_shake_trauma = 0.55
	AudioManager.play_boss_spawn()
	_spawn_mech_pixelfx("boss_spawn", "holy/sunburst", bp, 2.8, "gold", 1.15, 0.0, true)
	var btitle := String(STAGE_BIOMES[_biome_idx]["boss_name"])
	_show_banner("★ %s 降临! 击破爆金币喷泉! ★" % btitle, 2.5)

func _on_boss_slammed(pos: Vector2, _slam_radius: float) -> void:
	AudioManager.play_boss_slam()
	_shake_trauma = minf(1.0, _shake_trauma + 0.52)
	_spawn_mech_pixelfx("boss_slam", "impacts/ground-slam", pos, 2.6, "fire", 1.20, 0.15, true)
	for _k in range(18):
		_particles.append({
			"pos": pos,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(95.0, 240.0) + Vector2(0.0, -70.0),
			"color": Color("#7ef59b") if _k % 2 == 0 else Color("#ffca4b"),
			"size": 6.0,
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
			var slash_pos := pos + Vector2.from_angle(base_ang) * 34.0
			_spawn_vfx_anim(0, slash_pos, base_ang, sr / 44.0, 0.24)
			if has_whirl:
				_spawn_mech_pixelfx("bunny_whirl", "melee/spin-slash", pos, 2.5, "ice", 1.25, 0.20)
			else:
				_spawn_mech_pixelfx("bunny_slash", "melee/sword-slash", slash_pos, 2.2, "ice", 1.35, 0.22)
			if stars >= 4 or has_whirl:
				_spawn_vfx_anim(0, pos + Vector2.from_angle(base_ang + PI) * 30.0, base_ang + PI, sr / 48.0, 0.24, 0, 5, Color("#d6f5ff"))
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
			_spawn_mech_pixelfx("fox_nova", "ice/frost-nova", pos, 2.3 if has_shatter else 1.9, "ice", 1.25, 0.26)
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
					var end_pos: Vector2 = pts[pts.size() - 1]
					_spawn_mech_pixelfx("owl_bolt", "arcane/mana-burst", end_pos, 2.2 if has_overload else 1.7, "ice", 1.30, 0.24)
					if has_overload:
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
				_spawn_mech_pixelfx("lamb_beam_" + str(i), "holy/holy-pillar", t.position, 2.2, "gold", 1.25, 0.25)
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
		_spawn_mech_pixelfx("crit_hit", "impacts/crit-hit", e_pos + Vector2(0.0, -8.0), 1.9, "gold", 1.25, 0.12, true)
		_shake_trauma = minf(1.0, _shake_trauma + 0.20)
		if _hitstop_cd <= 0.0:
			_hitstop_timer = 0.026
			_hitstop_cd = 0.18
	else:
		_spawn_mech_pixelfx("hit_spark", "impacts/hit-spark", e_pos + Vector2(randf_range(-6, 6), randf_range(-8, 4)), 1.5, "gold", 1.35, 0.10)

	_float_texts.append({
		"pos": e_pos + Vector2(randf_range(-12.0, 12.0), -26.0),
		"vel": Vector2(randf_range(-26.0, 26.0), -98.0 if is_crit else -74.0),
		"text": ("%d!" % dmg) if is_crit else ("%d" % dmg),
		"color": Color("#ffda47") if is_crit else Color("#fffdf5"),
		"size": 22 if is_crit else 15,
		"age": 0.0,
		"max_life": 0.62 if is_crit else 0.46,
		"crit": is_crit,
	})
	for _k in range(7 if is_crit else 3):
		_particles.append({
			"pos": e_pos,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(70.0, 170.0) + Vector2(0.0, -35.0),
			"color": Color("#ffca4b") if is_crit else e_acc,
			"size": 6.0 if is_crit else 3.0,
			"life": randf_range(0.24, 0.40),
		})

	var splash_ratio := float(_stats["crit_splash"])
	if is_crit and allow_splash and splash_ratio > 0.0:
		var sr := 72.0
		_spawn_mech_pixelfx("crit_splash", "explosions/small-explosion", e_pos, 1.7, "fire", 1.30, 0.20)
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
		_spawn_mech_pixelfx("boss_die", "explosions/firework-burst", e.position, 2.8, "gold", 1.10, 0.0, true)
		_spawn_mech_pixelfx("boss_die_sun", "holy/sunburst", e.position, 2.6, "gold", 1.15, 0.0, true)
	elif e.is_elite:
		_shake_trauma = minf(1.0, _shake_trauma + (0.55 if e.is_mimic else 0.28))
		_spawn_mech_pixelfx("elite_die", "explosions/firework-burst", e.position, 2.0, "gold", 1.25, 0.14, true)
	else:
		_spawn_mech_pixelfx("mob_die", "pickups/collect-burst", e.position, 1.8, "gold", 1.35, 0.12)

	for _k in range(32 if e.is_boss else (20 if e.is_mimic else 9)):
		_particles.append({
			"pos": e.position,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(75.0, 240.0) + Vector2(0.0, -75.0),
			"color": Color("#fff7cc") if _k % 3 == 0 else e.accent_color,
			"size": 9.0 if e.is_boss else 6.0,
			"life": randf_range(0.36, 0.65),
		})

	var biome_mult: float = float(STAGE_BIOMES[_biome_idx]["reward_mult"])
	var mimic_mult := float(_stats["mimic_reward_mult"]) if e.is_mimic else 1.0
	var total_gold := maxi(1, int(round((float(e.gold_drop) + float(_stats["extra_flat_gold"])) * float(_stats["gold_mult"]) * mimic_mult * biome_mult)))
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
		var total_c := maxi(1, int(round(float(e.crystal_amount) * float(_stats["crystal_mult"]) * mimic_mult * biome_mult)))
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
		var btitle := String(STAGE_BIOMES[_biome_idx]["boss_name"])
		_show_banner("★ 击破 %s! 狂爆 +%d 金币喷泉! ★" % [btitle, total_gold], 2.5)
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
					_spawn_mech_pixelfx("cat_hit", "melee/claw-swipe", e_pos, 1.8, "arcane", 1.40, 0.16)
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
			_spawn_mech_pixelfx("panda_boom", "explosions/small-explosion", mp, 2.3, "fire", 1.25, 0.16)
			for e in _enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0: continue
				if e.position.distance_to(mp) <= float(f["radius"]) + e.radius:
					_damage_enemy(e, float(f["dmg"]), mp, 0.12)
			if bool(f.get("from_panda", false)) and GameState.has_mechanic("mech_panda_lava"):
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
			for k in range(16):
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

	# Lightweight pairwise soft separation so 128x128 monsters read crisply in swarms!
	var cnt := _enemies.size()
	for i in range(cnt):
		var a := _enemies[i]
		for j in range(i + 1, cnt):
			var b := _enemies[j]
			var diff := b.position - a.position
			var min_d := (a.radius + b.radius) * 0.85
			var d2 := diff.length_squared()
			if d2 > 0.01 and d2 < min_d * min_d:
				var d := sqrt(d2)
				var push := (diff / d) * ((min_d - d) * 0.35)
				if not a.is_boss:
					a.position -= push
				if not b.is_boss:
					b.position += push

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
	var btitle := String(STAGE_BIOMES[_biome_idx]["boss_name"])
	var boss_str := "★ 成功击破 %s! ★\n\n" % btitle if _boss_slain else "\n"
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

func _snap3(v: float) -> float:
	return floorf(v / 3.0) * 3.0

func _draw_pixel_shadow(cx: float, cy: float, w: float, col: Color) -> void:
	var sx := _snap3(cx)
	var sy := _snap3(cy)
	var sw := _snap3(w)
	draw_rect(Rect2(sx - sw * 0.5 + 6.0, sy - 6.0, maxf(6.0, sw - 12.0), 3.0), col)
	draw_rect(Rect2(sx - sw * 0.5, sy - 3.0, sw, 6.0), col)
	draw_rect(Rect2(sx - sw * 0.5 + 6.0, sy + 3.0, maxf(6.0, sw - 12.0), 3.0), col)

func _draw_pixel_ring(target: CanvasItem, center: Vector2, rad: float, fill_col: Color, rim_col: Color, step: float = 6.0) -> void:
	var cx := floorf(center.x / 3.0) * 3.0
	var cy := floorf(center.y / 3.0) * 3.0
	var rows := int(rad / step)
	for r in range(-rows, rows + 1):
		var yn := float(r) / maxf(1.0, float(rows))
		var hw := floorf((rad * sqrt(maxf(0.0, 1.0 - yn * yn))) / 3.0) * 3.0
		if hw < 3.0:
			continue
		var y := cy + float(r) * step
		if fill_col.a > 0.005:
			target.draw_rect(Rect2(cx - hw, y, hw * 2.0, step), fill_col)
		if rim_col.a > 0.005:
			if abs(r) == rows:
				target.draw_rect(Rect2(cx - hw, y, hw * 2.0, step), rim_col)
			else:
				target.draw_rect(Rect2(cx - hw, y, step, step), rim_col)
				target.draw_rect(Rect2(cx + hw - step, y, step, step), rim_col)

# ==============================================================================
# WORLD-SPACE RENDERING (V4 LUSH PURE-CODE BIOME TILEMAP + GROUNDED SHADOWS)
# ==============================================================================
func _draw() -> void:
	var biome: Dictionary = STAGE_BIOMES[_biome_idx]
	var c_rune: Color = biome["rune_col"]

	draw_rect(Rect2(-240, -240, WORLD_W + 480, WORLD_H + 480), _v4_outer_color)

	var cam_tl := _camera.position - Vector2(VIEW_W * 0.5 + 96.0, VIEW_H * 0.5 + 96.0)
	var cam_br := _camera.position + Vector2(VIEW_W * 0.5 + 96.0, VIEW_H * 0.5 + 96.0)

	# 1. Frustum-culled V4 32x32 Biome Tilemap (ground + stone plaza overlay)
	if _v4_tiles_tex != null and not _v4_ground_grid.is_empty():
		var rows := _v4_ground_grid.size()
		var cols := (_v4_ground_grid[0] as Array).size()
		var c0 := maxi(0, int(floor(cam_tl.x / 32.0)))
		var r0 := maxi(0, int(floor(cam_tl.y / 32.0)))
		var c1 := mini(cols - 1, int(ceil(cam_br.x / 32.0)))
		var r1 := mini(rows - 1, int(ceil(cam_br.y / 32.0)))
		for r in range(r0, r1 + 1):
			var grow: Array = _v4_ground_grid[r]
			var orow: Array = _v4_overlay_grid[r] if r < _v4_overlay_grid.size() else []
			var dy := float(r * 32)
			for c in range(c0, c1 + 1):
				var dx := float(c * 32)
				var dst := Rect2(dx, dy, 32.0, 32.0)
				var g_idx := int(grow[c])
				if g_idx >= 0:
					var sx := float((g_idx % _v4_tile_cols) * 32)
					var sy := float((g_idx / _v4_tile_cols) * 32)
					draw_texture_rect_region(_v4_tiles_tex, dst, Rect2(sx, sy, 32.0, 32.0))
				if c < orow.size():
					var o_idx := int(orow[c])
					if o_idx >= 0:
						var osx := float((o_idx % _v4_tile_cols) * 32)
						var osy := float((o_idx / _v4_tile_cols) * 32)
						draw_texture_rect_region(_v4_tiles_tex, dst, Rect2(osx, osy, 32.0, 32.0))

		# 2. Frustum-culled Ground Decals (grass blades, wildflowers, pebbles)
		for dec in _v4_decals:
			var dx := float(dec["x"])
			var dy := float(dec["y"])
			if dx < cam_tl.x or dx > cam_br.x or dy < cam_tl.y or dy > cam_br.y:
				continue
			var key := String(dec["s"])
			if not _v4_tiles_decals.has(key):
				continue
			var dr: Array = _v4_tiles_decals[key]
			var dw := float(dr[2])
			var dh := float(dr[3])
			draw_texture_rect_region(
				_v4_tiles_tex,
				Rect2(roundf(dx - dw * 0.5), roundf(dy - dh * 0.5), dw, dh),
				Rect2(float(dr[0]), float(dr[1]), dw, dh)
			)

	# 3. Ground-Layer V4 Props (plaza center rune medallion & breeze pad rune stones)
	if _v4_props_tex != null:
		for gp in _v4_ground_props:
			var d: Rect2 = gp["dst"]
			if d.end.x < cam_tl.x or d.position.x > cam_br.x or d.end.y < cam_tl.y or d.position.y > cam_br.y:
				continue
			draw_texture_rect_region(_v4_props_tex, d, gp["src"])

		# 4. Grounded Prop Contact Shadows (drawn BEFORE all Y-sorted props/heroes/monsters!)
		for sh in _v4_prop_shadows:
			var sd: Rect2 = sh["dst"]
			if sd.end.x < cam_tl.x or sd.position.x > cam_br.x or sd.end.y < cam_tl.y or sd.position.y > cam_br.y:
				continue
			draw_texture_rect_region(_v4_props_tex, sd, sh["src"])

	# 5. Pulsing Breeze Speed Pad Energy Rings!
	for bp in _breeze_pads:
		var p: Vector2 = bp["pos"]
		if p.x < cam_tl.x - 60.0 or p.x > cam_br.x + 60.0 or p.y < cam_tl.y - 60.0 or p.y > cam_br.y + 60.0:
			continue
		var ready_p := float(bp["cd"]) <= 0.0
		if ready_p:
			var pr := 30.0 + sin(_elapsed * 5.0) * 3.0
			_draw_pixel_ring(self, p, pr, Color(c_rune.r, c_rune.g, c_rune.b, 0.12), Color(c_rune.r, c_rune.g, c_rune.b, 0.72), 4.0)

	# 6. Red Panda Awakening: Bubbling Pixel Lava Pools (stepped pixel zones!)
	for lp in _lava_pools:
		var lpos: Vector2 = lp["pos"]
		if lpos.x < cam_tl.x - 100.0 or lpos.x > cam_br.x + 100.0 or lpos.y < cam_tl.y - 100.0 or lpos.y > cam_br.y + 100.0:
			continue
		var lrad: float = float(lp["radius"])
		var la := clampf(float(lp["life"]) / 0.45, 0.0, 1.0)
		_draw_pixel_ring(self, lpos, lrad, Color(0.75, 0.22, 0.08, 0.52 * la), Color(1.0, 0.80, 0.32, 0.85 * la), 6.0)
		_draw_pixel_ring(self, lpos, lrad * 0.55, Color(1.0, 0.64, 0.18, 0.55 * la), Color(0, 0, 0, 0), 6.0)
		for bi in range(4):
			var ba := _elapsed * 1.4 + float(bi) * (TAU * 0.25) + lpos.y * 0.02
			var br := lrad * (0.28 + 0.42 * absf(sin(_elapsed * 2.2 + float(bi))))
			var bp := lpos + Vector2.from_angle(ba) * br
			draw_rect(Rect2(_snap3(bp.x), _snap3(bp.y), 6.0, 6.0), Color(1.0, 0.94, 0.55, 0.88 * la))

	# 7. Subtle Stepped Pixel Magnet Ring around player squad!
	var mag_r := float(_stats.get("magnet_radius", 96.0))
	var ring_col := Color(1.0, 0.86, 0.34, 0.76) if _radiant_haste_t > 0.0 else (Color(0.55, 0.98, 0.85, 0.62) if _speed_boost_t > 0.0 else Color(1.0, 0.98, 0.84, 0.34))
	var segs := 24
	for si in range(segs):
		var a := float(si) * (TAU / float(segs)) + _elapsed * 0.5
		var pt := _player_pos + Vector2.from_angle(a) * mag_r
		draw_rect(Rect2(roundf(pt.x) - 2.0, roundf(pt.y) - 2.0, 4.0, 4.0), ring_col)

	# 8. Hero Stepped Pixel Ground Shadows (aligned to exact foot baseline mp.y!) & Dust Puffs
	for m in _squad:
		var mp: Vector2 = m["pos"]
		var sh_sc := 1.0 - float(m["bounce"]) * 0.18
		_draw_pixel_shadow(mp.x, mp.y - 1.0, 54.0 * sh_sc, Color(0.10, 0.12, 0.11, 0.40))

	for d in _dust_puffs:
		var a := clampf(float(d["life"]) / float(d["max_life"]), 0.0, 1.0)
		var sc := float(d["scale"])
		var src := Rect2(4.0 * VFX_FRAME_SIZE, 7.0 * VFX_FRAME_SIZE, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
		draw_set_transform(Vector2(d["pos"]), 0.0, Vector2(sc, sc))
		draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src, Color(1.0, 1.0, 1.0, a * 0.82))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 9. Exact 1.0x Pixel Afterimages & Cat Rogue Shadow Clones (foot-offset aligned!)
	for ai in _afterimages:
		var a := clampf(float(ai["life"]) / float(ai["max_life"]), 0.0, 1.0) * 0.42
		var col: Color = ai["color"]
		var src := Rect2(int(ai["idx"]) * 128, int(ai["row"]) * 128, 128, 128)
		var sx := -1.0 if bool(ai["flip_x"]) else 1.0
		draw_set_transform(Vector2(ai["pos"]) + Vector2(0.0, -54.0), 0.0, Vector2(sx, 1.0))
		draw_texture_rect_region(_heroes_anim_tex, Rect2(-64.0, -64.0, 128.0, 128.0), src, Color(col.r, col.g, col.b, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for cl in _phantom_clones:
		var ca := clampf(float(cl["life"]) / maxf(0.01, float(cl["max_life"])), 0.0, 1.0)
		var cpos: Vector2 = cl["pos"]
		var tpos: Vector2 = cl["target_pos"]
		draw_line(cpos + Vector2(0.0, -36.0), tpos + Vector2(0.0, -36.0), Color(0.76, 0.52, 1.0, ca * 0.85), 6.0)
		draw_line(cpos + Vector2(0.0, -36.0), tpos + Vector2(0.0, -36.0), Color(1.0, 0.94, 1.0, ca * 0.90), 3.0)
		var csrc := Rect2(4.0 * 128.0, 5.0 * 128.0, 128.0, 128.0)
		var csx := -1.0 if bool(cl["flip_x"]) else 1.0
		draw_set_transform(cpos + Vector2(0.0, -54.0), 0.0, Vector2(csx, 1.0))
		draw_texture_rect_region(_heroes_anim_tex, Rect2(-64.0, -64.0, 128.0, 128.0), csrc, Color(0.74, 0.48, 1.0, ca * 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 10. Pixel Projectiles
	for p in _projectiles:
		var pos: Vector2 = p["pos"]
		var ang := Vector2(p["vel"]).angle()
		var col: Color = p["color"]
		var kind := String(p["kind"])
		var tr: Array = p["trail"]
		for ti in range(tr.size()):
			var frac := float(ti + 1) / float(max(1, tr.size()))
			var sz := 6.0 if frac > 0.5 else 3.0
			draw_rect(Rect2(_snap3(Vector2(tr[ti]).x), _snap3(Vector2(tr[ti]).y), sz, sz), Color(col.r, col.g, col.b, frac * 0.58))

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
			draw_rect(Rect2(-9.0, -3.0, 18.0, 6.0), Color("#2b1812"))
			draw_rect(Rect2(-6.0, -6.0, 12.0, 12.0), Color("#5ce1ff"))
			draw_rect(Rect2(-3.0, -3.0, 9.0, 6.0), Color("#ffffff"))
		else:
			draw_set_transform(pos, ang, Vector2.ONE)
			draw_rect(Rect2(-12.0, -6.0, 24.0, 12.0), Color("#2b1812"))
			draw_rect(Rect2(-9.0, -3.0, 18.0, 6.0), Color("#7ce8ff"))
			draw_rect(Rect2(-3.0, -3.0, 12.0, 6.0), Color("#ffffff"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 11. Beams, Lightning Chains, Tossing Alchemy Flasks, Pixel Awakening Rings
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
					draw_polyline(poly, Color(0.07, 0.66, 0.58, alpha), 9.0)
					draw_polyline(poly, Color(0.40, 0.97, 0.83, alpha), 6.0)
					draw_polyline(poly, Color(1.0, 1.0, 1.0, alpha), 3.0)
			"thunder_ring":
				var tp: Vector2 = f["pos"]
				var tr_r := float(f["radius"]) * (0.35 + 0.65 * (1.0 - pow(1.0 - t, 3.0)))
				_draw_pixel_ring(self, tp, tr_r, Color(0.24, 0.78, 1.0, alpha * 0.20), Color(0.48, 0.95, 1.0, alpha * 0.92), 6.0)
				if t < 0.45:
					var sky_a := (1.0 - t / 0.45)
					draw_rect(Rect2(_snap3(tp.x) - 6.0, tp.y - 380.0, 12.0, 380.0), Color(0.45, 0.94, 1.0, sky_a * 0.85))
					draw_rect(Rect2(_snap3(tp.x) - 3.0, tp.y - 380.0, 6.0, 380.0), Color(1.0, 1.0, 1.0, sky_a))
			"radiant_pulse":
				var rp: Vector2 = f["pos"]
				var rr := float(f["radius"]) * (0.15 + 0.85 * (1.0 - pow(1.0 - t, 2.0)))
				_draw_pixel_ring(self, rp, rr, Color(0, 0, 0, 0), Color(1.0, 0.86, 0.34, alpha * 0.88), 6.0)
			"meteor":
				var mp := Vector2(float(f["tx"]), float(f["ty"]))
				if not bool(f["impacted"]):
					_draw_pixel_ring(self, mp, float(f["radius"]) * (0.45 + t * 0.55), Color(0.95, 0.36, 0.22, 0.14), Color(0.95, 0.36, 0.22, 0.78), 6.0)
					var fall_p := minf(1.0, t / 0.72)
					var start_p := Vector2(float(f["sx"]), float(f["sy"]))
					var flask_pos := start_p.lerp(mp, fall_p) + Vector2(0.0, -sin(fall_p * PI) * 145.0)
					var src := Rect2(3.0 * 64.0, 0.0, 64.0, 64.0)
					draw_set_transform(flask_pos, fall_p * TAU * 2.5, Vector2(0.84, 0.84))
					draw_texture_rect_region(_weapons_tex, Rect2(-32.0, -32.0, 64.0, 64.0), src)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"beam":
				var bp: Vector2 = f["pos"]
				var bw := _snap3(54.0 * (1.0 - t * 0.4))
				var top_y := bp.y - 520.0
				draw_rect(Rect2(_snap3(bp.x) - bw * 0.5, top_y, bw, 536.0), Color(0.88, 0.56, 0.08, alpha * 0.45))
				draw_rect(Rect2(_snap3(bp.x) - bw * 0.33, top_y, bw * 0.66, 536.0), Color(1.0, 0.84, 0.32, alpha * 0.75))
				draw_rect(Rect2(_snap3(bp.x) - bw * 0.16, top_y, bw * 0.33, 536.0), Color(1.0, 1.0, 0.94, alpha * 0.95))

	# 12. Legacy Sprite-Sheet Sequence Slash Accents
	for v in _vfx_anims:
		var prog := clampf(1.0 - float(v["life"]) / maxf(0.001, float(v["max_life"])), 0.0, 0.999)
		var f_idx := int(v["start_frame"]) + int(floor(prog * float(v["frame_count"])))
		var src := Rect2(float(f_idx) * VFX_FRAME_SIZE, float(v["row"]) * VFX_FRAME_SIZE, VFX_FRAME_SIZE, VFX_FRAME_SIZE)
		var sc := float(v["scale"])
		draw_set_transform(Vector2(v["pos"]), float(v["rot"]), Vector2(sc, sc))
		draw_texture_rect_region(_vfx_tex, Rect2(-48.0, -48.0, 96.0, 96.0), src, Color(v["tint"]))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 13. Outlined Pixel Chunks, Butterflies & Sunlit Pollen (3px Grid)
	for p in _particles:
		var s := float(p["size"])
		var pos: Vector2 = p["pos"]
		var px := _snap3(pos.x - s * 0.5)
		var py := _snap3(pos.y - s * 0.5)
		draw_rect(Rect2(px - 3.0, py - 3.0, s + 6.0, s + 6.0), Color("#2b1812", 0.72))
		draw_rect(Rect2(px, py, s, s), p["color"])

	for b in _butterflies:
		var home: Vector2 = b["home"]
		var ph := float(b["phase"])
		var bp := home + Vector2(cos(_elapsed * 1.1 + ph) * 48.0, sin(_elapsed * 1.7 + ph) * 32.0)
		if bp.x < cam_tl.x or bp.x > cam_br.x or bp.y < cam_tl.y or bp.y > cam_br.y:
			continue
		var bx := _snap3(bp.x)
		var by := _snap3(bp.y)
		var wing := 6.0 if sin(_elapsed * 16.0 + ph) > 0.0 else 3.0
		var bcol: Color = b["col"]
		draw_rect(Rect2(bx - wing, by - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bx + 3.0, by - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bx, by - 3.0, 3.0, 6.0), BunnyUI.INK)

	for m in _pollen:
		var mp: Vector2 = m["pos"]
		if mp.x >= cam_tl.x and mp.x <= cam_br.x and mp.y >= cam_tl.y and mp.y <= cam_br.y:
			draw_rect(Rect2(_snap3(mp.x), _snap3(mp.y), 3.0, 3.0), Color(1.0, 0.98, 0.80, 0.62))

	# 14. Crisp Outlined Pixel Damage Numbers
	var font := ThemeDB.fallback_font
	for ft in _float_texts:
		var p: Vector2 = Vector2(_snap3(Vector2(ft["pos"]).x), _snap3(Vector2(ft["pos"]).y))
		var age := float(ft["age"])
		var pop := 1.0 + maxf(0.0, 1.0 - age / 0.14) * (0.45 if bool(ft["crit"]) else 0.22)
		var sz := int(round(float(ft["size"]) * pop))
		var alpha := clampf((float(ft["max_life"]) - age) / 0.18, 0.0, 1.0)
		var txt := String(ft["text"])
		var col: Color = ft["color"]
		var oc := Color(0.17, 0.09, 0.07, alpha)
		for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
			draw_string(font, p + off, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, oc)
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, Color(col.r, col.g, col.b, alpha))

# ==============================================================================
# SCREEN-SPACE OVERLAY: 100% PIXEL VIRTUAL JOYSTICK + PIXEL CORNER MINIMAP
# ==============================================================================
func _draw_screen_overlay() -> void:
	if not _running:
		return
	var font := ThemeDB.fallback_font
	var biome: Dictionary = STAGE_BIOMES[_biome_idx]

	# 1. Corner Pixel Minimap (top-right below HUD: 420, 102, 108x108)
	var mm := Rect2(420.0, 102.0, 108.0, 108.0)
	_hud_overlay.draw_rect(mm.grow(6.0), BunnyUI.INK)
	_hud_overlay.draw_rect(mm.grow(3.0), BunnyUI.GOLD_DEEP)
	_hud_overlay.draw_rect(mm, Color(biome["mm_turf"]))

	var mx_c := mm.position.x + mm.size.x * 0.5
	var my_c := mm.position.y + mm.size.y * 0.5
	_hud_overlay.draw_rect(Rect2(mm.position.x + 3.0, my_c - 3.0, mm.size.x - 6.0, 6.0), Color(biome["mm_road"]))
	_hud_overlay.draw_rect(Rect2(mx_c - 3.0, mm.position.y + 3.0, 6.0, mm.size.y - 6.0), Color(biome["mm_road"]))
	_hud_overlay.draw_rect(Rect2(mx_c - 9.0, my_c - 9.0, 18.0, 18.0), Color(biome["mm_plaza"]))

	var sx := mm.size.x / WORLD_W
	var sy := mm.size.y / WORLD_H
	for obs in _obstacles:
		if obs["kind"] == "tree":
			var op := mm.position + Vector2(_snap3(float(obs["pos"].x) * sx), _snap3(float(obs["pos"].y) * sy))
			_hud_overlay.draw_rect(Rect2(op - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color("#235e2b"))
	for bp in _breeze_pads:
		var pp := mm.position + Vector2(_snap3(float(bp["pos"].x) * sx), _snap3(float(bp["pos"].y) * sy))
		_hud_overlay.draw_rect(Rect2(pp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color("#5cf2d6"))
	for e in _enemies:
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		var ep := mm.position + Vector2(_snap3(e.position.x * sx), _snap3(e.position.y * sy))
		if e.is_boss:
			_hud_overlay.draw_rect(Rect2(ep - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), Color("#ffda47"))
			_hud_overlay.draw_rect(Rect2(ep - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color("#e83845"))
		elif e.is_mimic:
			_hud_overlay.draw_rect(Rect2(ep - Vector2(3.0, 3.0), Vector2(9.0, 9.0)), Color("#ffca4b"))
		else:
			_hud_overlay.draw_rect(Rect2(ep, Vector2(3.0, 3.0)), Color("#ff5964"))

	# Player crisp pixel marker on minimap
	var pl_mm := mm.position + Vector2(_snap3(_player_pos.x * sx), _snap3(_player_pos.y * sy))
	_hud_overlay.draw_rect(Rect2(pl_mm - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), BunnyUI.INK)
	_hud_overlay.draw_rect(Rect2(pl_mm - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color("#fffef4"))

	# Crisp dark-backed biome label under minimap
	var mlbl_r := Rect2(mm.position.x - 3.0, mm.end.y + 6.0, mm.size.x + 6.0, 20.0)
	_hud_overlay.draw_rect(mlbl_r, Color(0.17, 0.09, 0.07, 0.82))
	_hud_overlay.draw_string(font, Vector2(mlbl_r.position.x, mlbl_r.position.y + 15.0), String(biome["name"]), HORIZONTAL_ALIGNMENT_CENTER, mlbl_r.size.x, 12, Color("#fff6d4"))

	# 2. Pure Stepped Pixel-Art Floating Virtual Joystick Wheel!
	var j_alpha := 0.92 if (_joy_active or (_move_dir.length() > 0.05 and _player_vel.length() > 30.0)) else 0.62
	var outer_r := JOY_MAX_R + 6.0
	_draw_pixel_ring(_hud_overlay, _joy_origin, outer_r, Color(0.98, 0.94, 0.84, 0.30 * j_alpha), Color(0.17, 0.09, 0.07, 0.78 * j_alpha), 6.0)
	_draw_pixel_ring(_hud_overlay, _joy_origin, outer_r - 6.0, Color(0, 0, 0, 0), Color(1.0, 0.95, 0.80, 0.72 * j_alpha), 6.0)

	# 4 crisp pixel directional ticks (N/S/E/W)
	var jx := _snap3(_joy_origin.x)
	var jy := _snap3(_joy_origin.y)
	var tick_col := Color(0.28, 0.18, 0.12, 0.68 * j_alpha)
	_hud_overlay.draw_rect(Rect2(jx - 3.0, jy - outer_r + 9.0, 6.0, 9.0), tick_col)
	_hud_overlay.draw_rect(Rect2(jx - 3.0, jy + outer_r - 18.0, 6.0, 9.0), tick_col)
	_hud_overlay.draw_rect(Rect2(jx - outer_r + 9.0, jy - 3.0, 9.0, 6.0), tick_col)
	_hud_overlay.draw_rect(Rect2(jx + outer_r - 18.0, jy - 3.0, 9.0, 6.0), tick_col)

	# Active direction stem
	var delta := _joy_knob - _joy_origin
	if delta.length() > 6.0:
		_hud_overlay.draw_line(_joy_origin, _joy_knob, Color(1.0, 0.82, 0.30, 0.82), 6.0)

	# Tactile Stepped Pixel Golden-Oak Thumbstick Knob!
	var kx := _snap3(_joy_knob.x)
	var ky := _snap3(_joy_knob.y)
	_draw_pixel_ring(_hud_overlay, Vector2(kx, ky + 3.0), 24.0, Color(0.17, 0.09, 0.07, 0.40 * j_alpha), Color(0, 0, 0, 0), 6.0)
	_draw_pixel_ring(_hud_overlay, Vector2(kx, ky), 24.0, Color(0.95, 0.72, 0.22, 0.96 * j_alpha), Color(0.17, 0.09, 0.07, 0.95 * j_alpha), 6.0)
	_hud_overlay.draw_rect(Rect2(kx - 9.0, ky - 12.0, 12.0, 6.0), Color(1.0, 0.96, 0.78, 0.85 * j_alpha))
	_hud_overlay.draw_rect(Rect2(kx - 3.0, ky - 3.0, 6.0, 6.0), Color(0.75, 0.45, 0.10, 0.75 * j_alpha))
