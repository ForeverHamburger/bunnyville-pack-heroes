extends Node2D
class_name TownWorld

## Seamless 960x384 Stage-1 Visual Slice World:
## Left half (x 0..495): 暮光酒馆街角 (half-timbered tavern, warm windows, swaying sign, chimney smoke,
##   roof cat, bookstall scholar, crackling campfire + warming traveler + sword-sharpening mercenary,
##   stone canal embankment, live rippling water stream + real-time flipped reflections, white goose)
## Center (x 468..536): Arched wooden footbridge spanning mountain creek
## Right half (x 505..960): 月光林地 (twilight pines, glowing cyan mushrooms, ancient mossy ruin arch &
##   embedded sword, volumetric moonlit God Rays, fireflies, animated 苔藓史莱姆菇 & 幽林提灯小鬼)

const WORLD_W := 960.0
const WORLD_H := 384.0

var player: HeroPlayer
var camera: Camera2D
var hud: GameHUD
var _canvas_mod: CanvasModulate
var _ysort: Node2D
var _fx_layer: Node2D
var _enemies: Array = []
var _interactables: Array = []
var _anim_sprites: Array = [] # [{sprite, row, frames, fps, base_x, phase}]
var _sway_sign: Sprite2D
var _hero_reflect: Sprite2D
var _campfire_light: PointLight2D
var _campfire_glow: Sprite2D
var _goose_sprite: Sprite2D
var _goose_base_x: float = 342.0
var _smoke_timer: float = 0.0
var _ember_timer: float = 0.0
var _fireflies: Array = []
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

# Lighting atmosphere presets (Visual Bible 87% cool night vs 5% warm amber lights)
const LIGHTING_PRESETS := [
	{"name": "暮光蓝调", "mod": Color("#707EA6"), "light_mul": 1.0, "ray_alpha": 0.17},
	{"name": "深夜星月", "mod": Color("#48557A"), "light_mul": 1.25, "ray_alpha": 0.22},
	{"name": "暖金黄昏", "mod": Color("#D8C7B4"), "light_mul": 0.58, "ray_alpha": 0.13},
]
var _current_lighting: int = 0
var _god_ray_rect: ColorRect
var _point_lights: Array = []

func _ready() -> void:
	_rng.randomize()
	_build_sky_parallax()
	_build_ground_and_water()

	_ysort = Node2D.new()
	_ysort.name = "YSortWorld"
	_ysort.y_sort_enabled = true
	add_child(_ysort)

	_fx_layer = Node2D.new()
	_fx_layer.name = "FXLayer"
	_fx_layer.z_index = 20
	add_child(_fx_layer)

	_build_town_district()
	_build_bridge_and_forest()
	_build_collisions()
	_build_player_and_camera()
	_build_water_reflections()
	_build_volumetric_and_particles()
	_build_foreground_parallax()
	_spawn_forest_enemies()

	# Twilight global mood (Eastward-style cool ambient shadow lifted by warm PointLight2D pools)
	_canvas_mod = CanvasModulate.new()
	_canvas_mod.color = LIGHTING_PRESETS[0]["mod"]
	add_child(_canvas_mod)

	hud = GameHUD.new()
	add_child(hud)
	player.stats_changed.connect(hud.update_stats)
	player.interact_requested.connect(_on_player_interact)
	hud.lighting_mode_changed.connect(set_lighting_mode)
	hud.heal_requested.connect(func():
		player.heal_full()
		hud.show_dialogue("营火余温", "旅途的疲惫消散了，生命与体力已完全恢复。", 2.8)
	)
	hud.respawn_enemies_requested.connect(_respawn_all_enemies)
	player.heal_full()

	GameFeel.register_scene(camera, _fx_layer)
	set_lighting_mode(0)

func _build_sky_parallax() -> void:
	# Distant twilight sky + crescent moon + cliffside castle silhouette visible across upper horizon
	var pbg := ParallaxBackground.new()
	pbg.scroll_ignore_camera_zoom = true
	add_child(pbg)

	var layer := ParallaxLayer.new()
	layer.motion_scale = Vector2(0.30, 0.20)
	layer.motion_mirroring = Vector2(480, 0)
	pbg.add_child(layer)

	var sky := Sprite2D.new()
	sky.texture = load("res://assets/sprites/far_sky.png")
	sky.centered = false
	sky.position = Vector2(0, -18)
	layer.add_child(sky)

func _build_ground_and_water() -> void:
	var ground := Sprite2D.new()
	ground.texture = load("res://assets/tiles/world_ground.png")
	ground.centered = false
	ground.position = Vector2(0, 0)
	ground.z_index = -10
	add_child(ground)

	# 1. Main Southern Canal Stream (y=294..340, full width 960)
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water_stream.gdshader")
	water_mat.set_shader_parameter("pixel_size", Vector2(960.0, 46.0))

	var canal := ColorRect.new()
	canal.position = Vector2(0, 294)
	canal.size = Vector2(960, 46)
	canal.material = water_mat
	canal.z_index = -8
	add_child(canal)

	# 2. North-South Mountain Brook flowing seamlessly into the southern canal underneath the wooden bridge
	var brook_mat := ShaderMaterial.new()
	brook_mat.shader = load("res://shaders/water_stream.gdshader")
	brook_mat.set_shader_parameter("pixel_size", Vector2(44.0, 304.0))
	brook_mat.set_shader_parameter("bot_foam_enable", 0.0)
	var brook := ColorRect.new()
	brook.position = Vector2(478, 0)
	brook.size = Vector2(44, 304)
	brook.material = brook_mat
	brook.z_index = -9
	add_child(brook)

func _add_warm_light(pos: Vector2, radius_scale: float, energy: float, col: Color, add_halo: bool = true) -> PointLight2D:
	var pl := PointLight2D.new()
	pl.texture = load("res://assets/sprites/light_disc.png")
	pl.position = pos
	pl.texture_scale = radius_scale
	pl.energy = energy
	pl.color = col
	pl.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(pl)
	_point_lights.append({"node": pl, "base_energy": energy})

	if add_halo:
		var halo := Sprite2D.new()
		halo.texture = load("res://assets/sprites/light_disc.png")
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/pixel_glow.gdshader")
		mat.set_shader_parameter("glow_color", Color(col.r, col.g, col.b, 0.30))
		mat.set_shader_parameter("pulse_speed", _rng.randf_range(2.2, 3.8))
		halo.material = mat
		halo.position = pos
		halo.scale = Vector2(radius_scale * 0.55, radius_scale * 0.55)
		halo.z_index = 18
		add_child(halo)
	return pl

func _add_prop(region: Rect2, pos: Vector2, anchor_y_off: float = 0.0) -> Sprite2D:
	var sp := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/sprites/props_atlas.png")
	at.region = region
	sp.texture = at
	sp.position = pos
	sp.offset = Vector2(0, -region.size.y * 0.5 + anchor_y_off)
	_ysort.add_child(sp)
	return sp

func _build_town_district() -> void:
	# 1. Half-Timbered Twilight Tavern on Upper Stone Terrace
	var tavern := Sprite2D.new()
	tavern.texture = load("res://assets/sprites/tavern.png")
	tavern.position = Vector2(128, 166)
	tavern.offset = Vector2(0, -54)
	_ysort.add_child(tavern)

	# Swaying wooden tavern sign on right porch corner
	_sway_sign = Sprite2D.new()
	_sway_sign.texture = load("res://assets/sprites/tavern_sign.png")
	_sway_sign.position = Vector2(204, 128)
	_sway_sign.offset = Vector2(0, 8)
	_sway_sign.z_index = 4
	add_child(_sway_sign)

	# Sleeping Roof Cat perched on Tavern slate eaves!
	var cat := Sprite2D.new()
	cat.texture = load("res://assets/sprites/critters_sheet.png")
	cat.hframes = 4
	cat.vframes = 2
	cat.frame = 0
	cat.position = Vector2(168, 102)
	cat.z_index = 6
	add_child(cat)
	_anim_sprites.append({"sprite": cat, "row": 0, "frames": 4, "fps": 1.6, "phase": 0.0})

	# Warm amber glows spilling from tavern windows & street lantern
	_add_warm_light(Vector2(66, 134), 0.72, 0.85, Color("#F7A94B"))  # Porch lantern
	_add_warm_light(Vector2(86, 146), 0.85, 0.78, Color("#FFE28A"))  # Left warm window
	_add_warm_light(Vector2(162, 146), 0.95, 0.82, Color("#FFE28A")) # Right wide window
	_add_warm_light(Vector2(128, 92), 0.55, 0.55, Color("#F7A94B"))  # Attic dormer window

	# 2. Scholar's Bookstall & Notice Board (east side of upper terrace)
	var stall := Sprite2D.new()
	stall.texture = load("res://assets/sprites/bookstall.png")
	stall.position = Vector2(362, 174)
	stall.offset = Vector2(0, -28)
	_ysort.add_child(stall)
	_add_warm_light(Vector2(362, 144), 0.65, 0.72, Color("#F7A94B"))

	# 3. Chunky Golden Autumn Ginkgo Trees (framing upper terrace & riverside asymmetrically)
	for tpos in [Vector2(36, 168), Vector2(278, 152), Vector2(438, 170), Vector2(64, 362), Vector2(396, 364)]:
		var tr := Sprite2D.new()
		tr.texture = load("res://assets/sprites/tree_autumn.png")
		tr.position = tpos
		tr.offset = Vector2(0, -34)
		_ysort.add_child(tr)

	# 4. Crackling Stone-Ring Campfire on lower cobblestone plaza (focal hearth!)
	var fire := Sprite2D.new()
	fire.texture = load("res://assets/sprites/campfire.png")
	fire.hframes = 4
	fire.position = Vector2(216, 238)
	fire.offset = Vector2(0, -6)
	_ysort.add_child(fire)
	_anim_sprites.append({"sprite": fire, "row": 0, "frames": 4, "fps": 7.0, "phase": 0.0})

	_campfire_light = _add_warm_light(Vector2(216, 232), 1.45, 1.15, Color("#F7A94B"), false)
	_campfire_glow = Sprite2D.new()
	_campfire_glow.texture = load("res://assets/sprites/light_disc.png")
	var cgmat := ShaderMaterial.new()
	cgmat.shader = load("res://shaders/pixel_glow.gdshader")
	cgmat.set_shader_parameter("glow_color", Color("#F7A94B", 0.42))
	cgmat.set_shader_parameter("pulse_speed", 5.2)
	cgmat.set_shader_parameter("pulse_amp", 0.14)
	_campfire_glow.material = cgmat
	_campfire_glow.position = Vector2(216, 232)
	_campfire_glow.scale = Vector2(0.95, 0.72)
	_campfire_glow.z_index = 18
	add_child(_campfire_glow)

	_interactables.append({
		"pos": Vector2(216, 238),
		"prompt": "[E] 烤火歇息",
		"speaker": "暮光营火",
		"line": "松木噼啪作响，暖意驱散了林间的夜露。（生命与体力已恢复）",
		"heal": true
	})

	# 5. Living Town NPCs (ALL doing candid daily activities, NEVER standing in a line!)
	var npcs_tex: Texture2D = load("res://assets/sprites/npcs_sheet.png")
	# Sitting log + Fireside Traveler warming hands
	_add_prop(Rect2(32, 32, 24, 16), Vector2(186, 240))
	var traveler := Sprite2D.new()
	traveler.texture = npcs_tex
	traveler.hframes = 4
	traveler.vframes = 3
	traveler.position = Vector2(188, 238)
	traveler.offset = Vector2(0, -14)
	_ysort.add_child(traveler)
	_anim_sprites.append({"sprite": traveler, "row": 0, "frames": 4, "fps": 3.0, "phase": 0.2})
	_interactables.append({
		"pos": Vector2(188, 238),
		"prompt": "[E] 与旅人交谈",
		"speaker": "烤火的旅人",
		"line": "过东边木桥就是月光林地啦，提灯小鬼天黑后会变得格外机警，小心它们的闪光前摇。"
	})

	# Porch Mercenary leaning by barrels sharpening sword
	var merc := Sprite2D.new()
	merc.texture = npcs_tex
	merc.hframes = 4
	merc.vframes = 3
	merc.position = Vector2(142, 184)
	merc.offset = Vector2(0, -14)
	_ysort.add_child(merc)
	_anim_sprites.append({"sprite": merc, "row": 1, "frames": 4, "fps": 3.8, "phase": 0.7})
	_interactables.append({
		"pos": Vector2(142, 184),
		"prompt": "[E] 与佣兵交谈",
		"speaker": "磨剑佣兵",
		"line": "连挥三剑的第三下最带劲，能直接打出金色暴击把那些史莱姆菇震飞！"
	})

	# Bookstall Scholar flipping glowing pages
	var scholar := Sprite2D.new()
	scholar.texture = npcs_tex
	scholar.hframes = 4
	scholar.vframes = 3
	scholar.position = Vector2(320, 184)
	scholar.offset = Vector2(0, -14)
	_ysort.add_child(scholar)
	_anim_sprites.append({"sprite": scholar, "row": 2, "frames": 4, "fps": 2.4, "phase": 1.1})
	_interactables.append({
		"pos": Vector2(320, 184),
		"prompt": "[E] 与学者交谈",
		"speaker": "旧书摊学者",
		"line": "林地深处的古剑残碑在月光下会泛起微光……据说旧纪元的旅人曾在那儿立下誓约。"
	})

	# 6. Riverside Waddling White Goose by reeds!
	_goose_sprite = Sprite2D.new()
	_goose_sprite.texture = load("res://assets/sprites/critters_sheet.png")
	_goose_sprite.hframes = 4
	_goose_sprite.vframes = 2
	_goose_sprite.position = Vector2(_goose_base_x, 266)
	_goose_sprite.offset = Vector2(0, -7)
	_ysort.add_child(_goose_sprite)
	_anim_sprites.append({"sprite": _goose_sprite, "row": 1, "frames": 4, "fps": 3.4, "phase": 0.4})

	# 7. Lived-in Town Props (barrels, crates, firewood, bench, street lanterns, signpost, reeds)
	_add_prop(Rect2(0, 0, 16, 16), Vector2(182, 174))   # Barrel by tavern
	_add_prop(Rect2(16, 0, 16, 16), Vector2(196, 176))  # Crate
	_add_prop(Rect2(32, 0, 16, 16), Vector2(58, 178))   # Firewood stack
	_add_prop(Rect2(0, 32, 32, 16), Vector2(288, 224))  # Wooden bench
	_add_prop(Rect2(96, 0, 16, 24), Vector2(448, 224))  # Trail signpost pointing to forest!
	_add_prop(Rect2(112, 0, 16, 32), Vector2(92, 264))  # Quay stone lantern left
	_add_warm_light(Vector2(92, 240), 0.78, 0.85, Color("#F7A94B"))
	_add_prop(Rect2(112, 0, 16, 32), Vector2(394, 264)) # Quay stone lantern right
	_add_warm_light(Vector2(394, 240), 0.78, 0.85, Color("#F7A94B"))
	for rx in [308, 326, 366, 464, 542]:
		_add_prop(Rect2(80, 0, 16, 16), Vector2(rx, 272))

func _build_bridge_and_forest() -> void:
	# Arched Wooden Bridge spanning the north-south mountain brook (x=466..534, y=214..266)
	var bridge := Sprite2D.new()
	bridge.texture = load("res://assets/sprites/bridge.png")
	bridge.position = Vector2(500, 238)
	bridge.z_index = -3
	add_child(bridge)
	_add_warm_light(Vector2(476, 218), 0.65, 0.78, Color("#F7A94B"))
	_add_warm_light(Vector2(526, 218), 0.65, 0.78, Color("#F7A94B"))

	# Ancient Mossy Ruin Pillar & Embedded Broadsword (Moonlit Clearing centerpiece!)
	var ruin := Sprite2D.new()
	ruin.texture = load("res://assets/sprites/ruin_arch.png")
	ruin.position = Vector2(738, 184)
	ruin.offset = Vector2(0, -34)
	_ysort.add_child(ruin)
	_add_warm_light(Vector2(738, 164), 1.05, 0.78, Color("#4CC3D9"))
	_interactables.append({
		"pos": Vector2(738, 192),
		"prompt": "[E] 触碰古剑残碑",
		"speaker": "古剑残碑",
		"line": "石碑上的月青符文微微震颤，仿佛回应着你手中秘银短剑的共鸣。"
	})

	# Layered Twilight Pines framing the Moonlit Forest Clearing
	var pine_positions := [
		Vector2(562, 140), Vector2(624, 128), Vector2(686, 122), Vector2(812, 134),
		Vector2(878, 152), Vector2(922, 196), Vector2(916, 258), Vector2(858, 282),
		Vector2(578, 286), Vector2(648, 356), Vector2(796, 360), Vector2(900, 354),
	]
	for ppos in pine_positions:
		var pt := Sprite2D.new()
		pt.texture = load("res://assets/sprites/tree_pine.png")
		pt.position = ppos
		pt.offset = Vector2(0, -34)
		_ysort.add_child(pt)

	# Glowing Cyan Woodland Mushrooms & Mossy Boulders
	for mpos in [Vector2(616, 196), Vector2(644, 266), Vector2(796, 198), Vector2(822, 254)]:
		_add_prop(Rect2(48, 0, 16, 16), mpos)
		_add_warm_light(mpos + Vector2(0, -6), 0.36, 0.48, Color("#4CC3D9"), false)
	for bpos in [Vector2(592, 178), Vector2(834, 190), Vector2(674, 274)]:
		_add_prop(Rect2(64, 0, 16, 16), bpos)

func _build_collisions() -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	add_child(sb)

	var boxes := [
		# Outer world boundaries
		Rect2(0, 0, 960, 118),     # Top horizon & treeline
		Rect2(0, 272, 960, 112),   # Southern canal embankment & water
		Rect2(-12, 0, 24, 384),    # Left edge
		Rect2(928, 0, 32, 384),    # Right edge
		# Tavern & Bookstall footprints
		Rect2(56, 116, 144, 52),   # Tavern building
		Rect2(326, 132, 72, 42),   # Bookstall
		# Upper terrace retaining wall (open at stone steps x=184..248!)
		Rect2(24, 194, 158, 12),
		Rect2(250, 194, 206, 12),
		# Campfire stone ring
		Rect2(207, 232, 18, 10),
		# North-South creek banks (wide smooth bridge crossing y=214..264!)
		Rect2(476, 118, 48, 96),
		Rect2(476, 264, 48, 36),
		# Ancient ruin dais
		Rect2(706, 158, 64, 26),
	]
	for r in boxes:
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = r.size
		cs.shape = rect
		cs.position = r.position + r.size * 0.5
		sb.add_child(cs)

func _build_player_and_camera() -> void:
	player = HeroPlayer.new()
	player.position = Vector2(246, 240)
	player.fx_parent = _fx_layer
	player.enemies_provider = func() -> Array: return _enemies
	_ysort.add_child(player)

	camera = Camera2D.new()
	# Slight upward 3/4 RPG framing (-36px) shows full tavern roof, sleeping cat, chimney smoke,
	# campfire square AND shimmering canal water reflections simultaneously!
	camera.position = Vector2(0, -36)
	camera.limit_left = 0
	camera.limit_top = 48
	camera.limit_right = int(WORLD_W)
	camera.limit_bottom = int(WORLD_H)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.5
	player.add_child(camera)
	camera.make_current()

func _build_water_reflections() -> void:
	# Flipped pixel-stepped water reflections over the southern canal (y=296..336)!
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/water_reflect.gdshader")

	# Tavern reflection (warm windows shimmering in canal water!)
	var t_ref := Sprite2D.new()
	t_ref.texture = load("res://assets/sprites/tavern.png")
	t_ref.flip_v = true
	t_ref.position = Vector2(128, 326)
	t_ref.scale = Vector2(1.0, 0.55)
	t_ref.material = rmat
	t_ref.z_index = -7
	add_child(t_ref)

	# Campfire warm glow reflection in canal
	var f_ref := Sprite2D.new()
	f_ref.texture = load("res://assets/sprites/light_disc.png")
	f_ref.position = Vector2(216, 314)
	f_ref.scale = Vector2(0.75, 0.38)
	f_ref.modulate = Color("#F7A94B", 0.50)
	f_ref.material = rmat
	f_ref.z_index = -7
	add_child(f_ref)

	# Street lantern reflections
	for lx in [92.0, 394.0]:
		var l_ref := Sprite2D.new()
		l_ref.texture = load("res://assets/sprites/light_disc.png")
		l_ref.position = Vector2(lx, 310)
		l_ref.scale = Vector2(0.35, 0.25)
		l_ref.modulate = Color("#FFE28A", 0.45)
		l_ref.material = rmat
		l_ref.z_index = -7
		add_child(l_ref)

	# Live-tracking Hero reflection on the water surface!
	_hero_reflect = Sprite2D.new()
	_hero_reflect.texture = load("res://assets/sprites/hero_sheet.png")
	_hero_reflect.hframes = 6
	_hero_reflect.vframes = 6
	_hero_reflect.flip_v = true
	_hero_reflect.material = rmat
	_hero_reflect.z_index = -6
	add_child(_hero_reflect)

func _build_volumetric_and_particles() -> void:
	# Diagonal volumetric moonbeam God Rays over the Moonlit Forest Clearing & Ruin Sword!
	_god_ray_rect = ColorRect.new()
	_god_ray_rect.position = Vector2(610, 40)
	_god_ray_rect.size = Vector2(240, 230)
	var grmat := ShaderMaterial.new()
	grmat.shader = load("res://shaders/god_rays.gdshader")
	grmat.set_shader_parameter("ray_color", Color("#A8F5FF", 0.17))
	_god_ray_rect.material = grmat
	_god_ray_rect.z_index = 19
	add_child(_god_ray_rect)

	# Gentle drifting pixel fireflies across riverside & moonlit clearing
	for i in range(24):
		var ff := ColorRect.new()
		ff.size = Vector2(2, 2) if (i % 3 == 0) else Vector2(1, 1)
		var is_forest := (i >= 10)
		ff.color = Color("#A8F5FF") if (is_forest and i % 2 == 0) else Color("#FFE28A")
		var bx := _rng.randf_range(530.0, 900.0) if is_forest else _rng.randf_range(40.0, 460.0)
		var by := _rng.randf_range(135.0, 325.0)
		ff.position = Vector2(bx, by)
		ff.z_index = 22
		add_child(ff)
		_fireflies.append({
			"node": ff,
			"base": Vector2(bx, by),
			"phase": _rng.randf_range(0.0, TAU),
			"spd": _rng.randf_range(0.8, 1.8),
			"rx": _rng.randf_range(6.0, 16.0),
			"ry": _rng.randf_range(4.0, 10.0)
		})

func _build_foreground_parallax() -> void:
	# Subtle bottom-edge silhouette framing (1.10x parallax) tucked at extreme edge so bank stays clean
	var fg_tex: Texture2D = load("res://assets/sprites/fg_foliage.png")
	var pbg := ParallaxBackground.new()
	pbg.layer = 5
	add_child(pbg)

	var fl := ParallaxLayer.new()
	fl.motion_scale = Vector2(1.10, 1.05)
	pbg.add_child(fl)

	for fx in [12.0, 956.0]:
		var sp := Sprite2D.new()
		sp.texture = fg_tex
		sp.position = Vector2(fx, 386)
		fl.add_child(sp)

func _spawn_forest_enemies() -> void:
	var specs := [
		{"kind": "shroom", "pos": Vector2(632, 214)},
		{"kind": "shroom", "pos": Vector2(724, 248)},
		{"kind": "shroom", "pos": Vector2(796, 224)},
		{"kind": "imp", "pos": Vector2(688, 198)},
		{"kind": "imp", "pos": Vector2(820, 246)},
	]
	for sp in specs:
		var e := ForestEnemy.new()
		e.setup(sp["kind"], sp["pos"], player, _fx_layer)
		e.defeated.connect(_on_enemy_defeated)
		_ysort.add_child(e)
		_enemies.append(e)

func _respawn_all_enemies() -> void:
	for e in _enemies:
		if is_instance_valid(e):
			e.queue_free()
	_enemies.clear()
	_spawn_forest_enemies()
	hud.show_dialogue("月光林地", "林间的魔物再次聚拢在古碑周围。", 2.4)

func _on_enemy_defeated(_enemy: Node2D, _pos: Vector2) -> void:
	var alive := 0
	for e in _enemies:
		if is_instance_valid(e) and not e.is_dead:
			alive += 1
	if alive == 0:
		hud.show_dialogue("月光林地", "林地试炼已肃清！可在右上角设置中随时刷新魔物。", 3.6)

func set_lighting_mode(mode_idx: int) -> void:
	_current_lighting = clampi(mode_idx, 0, LIGHTING_PRESETS.size() - 1)
	var preset: Dictionary = LIGHTING_PRESETS[_current_lighting]
	if _canvas_mod:
		_canvas_mod.color = preset["mod"]
	var lmul: float = preset["light_mul"]
	for item in _point_lights:
		var pl: PointLight2D = item["node"]
		if is_instance_valid(pl):
			pl.energy = float(item["base_energy"]) * lmul
	if _god_ray_rect and _god_ray_rect.material:
		var rc := Color("#FFE28A") if _current_lighting == 2 else Color("#A8F5FF")
		rc.a = float(preset["ray_alpha"])
		(_god_ray_rect.material as ShaderMaterial).set_shader_parameter("ray_color", rc)

func _on_player_interact(_p: Node) -> void:
	var best: Dictionary = _find_nearest_interactable()
	if best.is_empty():
		return
	if best.get("heal", false):
		player.heal_full()
	hud.show_dialogue(best["speaker"], best["line"])

func _find_nearest_interactable() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 40.0
	for item in _interactables:
		var d: float = player.global_position.distance_to(item["pos"])
		if d < best_d:
			best_d = d
			best = item
	return best

func _process(delta: float) -> void:
	_time += delta

	# Animate NPCs, Campfire, Roof Cat, Goose
	for a in _anim_sprites:
		var sp: Sprite2D = a["sprite"]
		if not is_instance_valid(sp):
			continue
		var frames: int = a["frames"]
		var row: int = a["row"]
		var f := int((_time + float(a["phase"])) * float(a["fps"])) % frames
		sp.frame = row * sp.hframes + f

	# Gently sway tavern wooden sign in evening breeze
	if _sway_sign:
		_sway_sign.rotation = sin(_time * 1.9) * 0.08

	# Flicker campfire warm light organically
	if _campfire_light:
		var lmul: float = LIGHTING_PRESETS[_current_lighting]["light_mul"]
		_campfire_light.energy = (1.08 + sin(_time * 9.5) * 0.12 + cos(_time * 15.0) * 0.06) * lmul

	# Goose gently waddling along the stone embankment
	if _goose_sprite:
		var gx := _goose_base_x + sin(_time * 0.55) * 18.0
		_goose_sprite.flip_h = cos(_time * 0.55) < 0.0
		_goose_sprite.position.x = roundf(gx)

	# Chimney pixel smoke puffs + campfire rising embers
	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = 0.48
		_spawn_chimney_smoke(Vector2(86, 62))
	_ember_timer -= delta
	if _ember_timer <= 0.0:
		_ember_timer = 0.24
		_spawn_campfire_ember(Vector2(216 + _rng.randf_range(-5.0, 5.0), 230))

	# Drifting glowing fireflies
	for fdata in _fireflies:
		var ff: ColorRect = fdata["node"]
		var base: Vector2 = fdata["base"]
		var ph: float = fdata["phase"]
		var spd: float = fdata["spd"]
		ff.position = Vector2(
			roundf(base.x + sin(_time * spd + ph) * float(fdata["rx"])),
			roundf(base.y + cos(_time * spd * 0.8 + ph) * float(fdata["ry"]))
		)
		ff.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 2.6 + ph * 2.0))

	# Real-time hero water reflection when near canal quay
	if _hero_reflect and player:
		var dist_to_water := absf(294.0 - player.global_position.y)
		_hero_reflect.visible = (dist_to_water < 68.0)
		if _hero_reflect.visible:
			_hero_reflect.frame = player.get_sprite_frame()
			_hero_reflect.flip_h = player.is_sprite_flipped()
			_hero_reflect.position = Vector2(
				roundf(player.global_position.x),
				roundf(296.0 + dist_to_water * 0.42)
			)

	# Area detection (Town vs Moonlit Forest) & contextual [E] prompt
	if player and hud:
		hud.set_area_name("月光林地" if player.global_position.x > 504.0 else "暮光酒馆街角")
		var near := _find_nearest_interactable()
		hud.set_interact_prompt(not near.is_empty(), near.get("prompt", ""))

func _spawn_chimney_smoke(origin: Vector2) -> void:
	var puff := ColorRect.new()
	var sz := _rng.randi_range(3, 5)
	puff.size = Vector2(sz, sz)
	puff.color = Color("#CFC8B8", 0.34)
	puff.position = origin + Vector2(_rng.randf_range(-2.0, 2.0), 0.0)
	puff.z_index = 14
	add_child(puff)
	var tw := puff.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "position", puff.position + Vector2(_rng.randf_range(8.0, 16.0), -26.0), 2.4)
	tw.tween_property(puff, "modulate:a", 0.0, 2.4)
	tw.chain().tween_callback(puff.queue_free)

func _spawn_campfire_ember(origin: Vector2) -> void:
	var em := ColorRect.new()
	em.size = Vector2(1, 1)
	em.color = Color("#FFE28A") if _rng.randf() < 0.5 else Color("#F7A94B")
	em.position = origin
	em.z_index = 19
	add_child(em)
	var tw := em.create_tween()
	tw.set_parallel(true)
	tw.tween_property(em, "position", origin + Vector2(_rng.randf_range(-7.0, 7.0), -22.0), 1.1)
	tw.tween_property(em, "modulate:a", 0.0, 1.1)
	tw.chain().tween_callback(em.queue_free)

# Helper for automated visual QA camera/teleport inspection
func qa_move_player(pos: Vector2, attack_dir: Vector2 = Vector2.ZERO) -> void:
	if player:
		player.global_position = pos
		camera.reset_smoothing()
		if attack_dir.length() > 0.1:
			player.trigger_scripted_attack(attack_dir)
