class_name HoloStage3D
extends SubViewportContainer

## True 3D Rendering Stage for:
## 1. Inflated 3D Pillowed Aluminum Foil Booster Pack (contoured silhouette + 3D crimp ridges +
##    folded metallic back fin + solid foil side seams + inner silver cavity + 3 peeking thick cards + 3D curling cap!)
## 2. True 5-Layer Parallax 3D Thick Collector Cards (real 0.056 metallic slab rim + ornate Bunnyville card back + 5 depth layers!)

const PACK_SHADER_PATH := "res://shaders/booster_pack_3d.gdshader"
const CARD_SHADER_PATH := "res://shaders/holo_card_5layer.gdshader"

const PACK_W := 1.48
const PACK_H := 2.26
const PACK_SEAM_V := 0.125

const CARD_W := 1.44
const CARD_H := 2.10
const CARD_THICK := 0.056

var viewport: SubViewport
var camera: Camera3D
var pack_root: Node3D
var pack_body_mesh: MeshInstance3D
var pack_cap_mesh: MeshInstance3D
var pack_body_mat: ShaderMaterial
var pack_cap_mat: ShaderMaterial
var pack_back_body_mat: ShaderMaterial
var pack_back_cap_mat: ShaderMaterial
var pack_side_body_mat: ShaderMaterial
var pack_side_cap_mat: ShaderMaterial

var _inner_cavity: MeshInstance3D
var _inner_peek_cards: Array[MeshInstance3D] = []
var _frame_vp_pool: Node

var cards_root: Node3D
var card_nodes: Array[Dictionary] = []

var _pack_shader: Shader
var _card_shader: Shader
static var _s_card_mesh_cache: ArrayMesh = null
static var _s_pack_body_mesh: ArrayMesh = null
static var _s_pack_cap_mesh: ArrayMesh = null
static var _s_pack_textures: Array[ImageTexture] = []
static var _s_hero_textures: Array[ImageTexture] = []
static var _s_card_back_tex: ImageTexture = null
var _card_mesh_cache: ArrayMesh
var _pack_textures: Array[ImageTexture] = []
var _hero_textures: Array[ImageTexture] = []
var _card_back_tex: ImageTexture

func setup(vp_size: Vector2i, cam_dist: float = 4.65) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pack_shader = load(PACK_SHADER_PATH)
	_card_shader = load(CARD_SHADER_PATH)

	if _s_pack_textures.is_empty():
		_slice_source_textures()
		_s_pack_textures = _pack_textures
		_s_hero_textures = _hero_textures
	else:
		_pack_textures = _s_pack_textures
		_hero_textures = _s_hero_textures
	if _s_card_back_tex == null:
		_s_card_back_tex = _bake_card_back_texture()
	_card_back_tex = _s_card_back_tex
	if _s_card_mesh_cache == null:
		_s_card_mesh_cache = _build_thick_card_mesh(CARD_W, CARD_H, CARD_THICK, 0.11)
	_card_mesh_cache = _s_card_mesh_cache

	viewport = SubViewport.new()
	viewport.size = vp_size
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	# 3-Point Balanced Studio Lighting (rich metallic card rim, ornate card back, and inner foil cavity!)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff7e6")
	env.ambient_light_energy = 0.58
	env_node.environment = env
	viewport.add_child(env_node)

	camera = Camera3D.new()
	camera.fov = 34.0
	camera.position = Vector3(0.0, 0.0, cam_dist)
	viewport.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("#fff9ec")
	key_light.light_energy = 0.85
	key_light.rotation_degrees = Vector3(-26.0, 28.0, 0.0)
	viewport.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color("#ccecff")
	rim_light.light_energy = 0.48
	rim_light.rotation_degrees = Vector3(16.0, -48.0, 0.0)
	viewport.add_child(rim_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color("#ffe5b4")
	fill_light.light_energy = 0.24
	fill_light.rotation_degrees = Vector3(36.0, 14.0, 0.0)
	viewport.add_child(fill_light)

	# Offscreen pool for Layer-4 Card Frame SubViewports (NEVER direct children of SubViewportContainer!)
	_frame_vp_pool = Node.new()
	_frame_vp_pool.name = "FrameViewportPool"
	viewport.add_child(_frame_vp_pool)

	# Build True 3D Inflated Pillow Booster Pack (Body + Peeling Top Cap + Inner Cavity & Peeking Cards)
	pack_root = Node3D.new()
	viewport.add_child(pack_root)
	_build_3d_booster_pack()

	# Container for True 3D 5-Layer Holographic Cards
	cards_root = Node3D.new()
	viewport.add_child(cards_root)

func _slice_source_textures() -> void:
	_pack_textures.clear()
	var ptex: Texture2D = load("res://assets/sprites/packs_atlas.png")
	var pimg: Image = ptex.get_image()
	for i in range(3):
		var sub := Image.create(220, 336, false, Image.FORMAT_RGBA8)
		sub.blit_rect(pimg, Rect2i(i * 220, 0, 220, 336), Vector2i.ZERO)
		_pack_textures.append(ImageTexture.create_from_image(sub))

	_hero_textures.clear()
	var htex: Texture2D = load("res://assets/sprites/heroes_atlas.png")
	var himg: Image = htex.get_image()
	for i in range(6):
		var sub := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		sub.blit_rect(himg, Rect2i(i * 128, 0, 128, 128), Vector2i.ZERO)
		_hero_textures.append(ImageTexture.create_from_image(sub))

func _bake_card_back_texture() -> ImageTexture:
	# Ultra-fast crisp pixel-art Sephiria Bunnyville collector card back (80x118, Nearest-filtered = 36x faster!)
	var w := 80
	var h := 118
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ink := Color("#382117")
	var gold := Color("#dca030")
	var gold_hi := Color("#ffe27a")
	var gold_lo := Color("#9e6216")
	var parchment := Color("#edd5a4")
	var damask := Color("#e1c184")
	var velvet := Color("#7a363c")
	var velvet_hi := Color("#9b4850")
	var cream := Color("#fff6dc")

	img.fill(parchment)
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5

	for y in range(h):
		var edge_y := mini(y, h - 1 - y)
		var dy := absf(float(y) - cy)
		var my_c := absf(float(edge_y) - 14.0)
		for x in range(w):
			var edge_x := mini(x, w - 1 - x)
			var edge_d := mini(edge_x, edge_y)
			if edge_d < 2:
				img.set_pixel(x, y, ink)
			elif edge_d < 5:
				var is_tl := (x < 5 or y < 5)
				img.set_pixel(x, y, gold_hi if (is_tl and edge_d < 3) else (gold_lo if (not is_tl and edge_d < 3) else gold))
			elif edge_d < 6:
				img.set_pixel(x, y, ink)
			elif edge_d < 8:
				img.set_pixel(x, y, cream)
			elif edge_d < 9:
				img.set_pixel(x, y, gold_lo)
			else:
				var dx := absf(float(x) - cx)
				var dia := dx / 23.0 + dy / 34.0
				var inner_dia := dx / 15.0 + dy / 22.0
				if ((x + y) % 6 == 0) or ((x - y + 256) % 6 == 0):
					img.set_pixel(x, y, damask)
				if dia <= 1.05 and dia >= 0.93:
					img.set_pixel(x, y, ink)
				elif dia < 0.93 and dia >= 0.82:
					img.set_pixel(x, y, gold)
				elif dia < 0.82:
					var rad2 := (dx / 19.0) * (dx / 19.0) + (dy / 27.0) * (dy / 27.0)
					img.set_pixel(x, y, velvet_hi if rad2 < 0.30 else velvet)
					if inner_dia <= 1.04 and inner_dia >= 0.90:
						img.set_pixel(x, y, gold_hi)
				var cd := absf(float(edge_x) - 13.0) + my_c
				if cd <= 4.0 and cd >= 3.0:
					img.set_pixel(x, y, ink)
				elif cd < 3.0 and cd >= 1.5:
					img.set_pixel(x, y, gold)
				elif cd < 1.5:
					img.set_pixel(x, y, gold_hi)

	# Paint crisp central pixel Bunnyville Crown Emblem!
	var crown_rows: Array[String] = [
		"....YY....YY....",
		"...YGGY..YGGY...",
		"...YGGY..YGGY...",
		"..YGGGGYYGGGGY..",
		"..YGGGGGGGGGGY..",
		".YGGWGGGGGGWGGY.",
		".YGGGGGGGGGGGGY.",
		"..YOOOOOOOOOOY..",
		"...YYYYYYYYYY...",
	]
	var ox := int(cx) - crown_rows[0].length() / 2
	var oy := int(cy) - crown_rows.size() / 2
	for r in range(crown_rows.size()):
		var row_str: String = crown_rows[r]
		for c in range(row_str.length()):
			var ch := row_str.substr(c, 1)
			if ch == ".":
				continue
			var pcol := ink
			if ch == "G":
				pcol = gold_hi
			elif ch == "W":
				pcol = cream
			elif ch == "O":
				pcol = gold
			img.set_pixel(ox + c, oy + r, pcol)

	return ImageTexture.create_from_image(img)

# ==============================================================================
# PROCEDURAL 3D INFLATED PILLOW BOOSTER PACK MESH (PLUMP VOLUME, FIN & CRIMP!)
# ==============================================================================
func _pillow_z(s: float, v: float, is_back: bool = false) -> float:
	# Flat crimped heat-seal at top [0..0.115] & bottom [0.885..1.0], plump 3D pillow bulge in belly!
	var top_t := smoothstep(0.105, 0.245, v)
	var bot_t := smoothstep(0.895, 0.755, v)
	var v_bulge := top_t * bot_t
	var u_bulge := pow(sin(clampf(s, 0.0, 1.0) * PI), 0.56)
	# Real 3D geometric corrugation ridges along the top & bottom aluminum crimp strips!
	var crimp := (1.0 - v_bulge) * 0.022 * sin(s * PI * 32.0)
	var back_fin := 0.0
	if is_back:
		# Authentic vertical folded back aluminum seal fin running down the center spine!
		var fin_center := 0.495
		var fin_dist := absf(s - fin_center)
		var fin_w := maxf(0.0, 1.0 - fin_dist / 0.062)
		# Asymmetric folded flap crease on the right of the center spine
		var fold_lip := maxf(0.0, 1.0 - absf(s - 0.538) / 0.036) * 0.032
		back_fin = (fin_w * fin_w * 0.132 + fold_lip) * (0.42 + v_bulge * 0.58)
	return 0.018 + 0.305 * u_bulge * v_bulge + crimp + back_fin

func _side_edge_x(v: float) -> float:
	# Contoured booster pack silhouette: wider in top/bottom crimped flanges, gently tapered in puffed belly!
	var flange_top := smoothstep(0.145, 0.105, v)
	var flange_bot := smoothstep(0.855, 0.895, v)
	var flare := clampf(flange_top + flange_bot, 0.0, 1.0)
	var half_u := lerpf(0.404, 0.432, flare)
	return half_u * PACK_W

func _build_pack_section_mesh(v_start: float, v_end: float, mat_front: Material, mat_back: Material, mat_side: Material) -> ArrayMesh:
	var cols := 22
	var rows := 18
	var mesh := ArrayMesh.new()
	var u_min := 0.052
	var u_max := 0.948

	# Surface 0: Front inflated face (+Z, Godot CW winding -> normal +Z)
	var st_f := SurfaceTool.new()
	st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rows):
		var v0 := lerpf(v_start, v_end, float(r) / float(rows))
		var v1 := lerpf(v_start, v_end, float(r + 1) / float(rows))
		for c in range(cols):
			var s0 := float(c) / float(cols)
			var s1 := float(c + 1) / float(cols)
			var u0 := lerpf(u_min, u_max, s0)
			var u1 := lerpf(u_min, u_max, s1)
			var p00 := Vector3((u0 - 0.5) * PACK_W, (0.5 - v0) * PACK_H, _pillow_z(s0, v0, false))
			var p10 := Vector3((u1 - 0.5) * PACK_W, (0.5 - v0) * PACK_H, _pillow_z(s1, v0, false))
			var p01 := Vector3((u0 - 0.5) * PACK_W, (0.5 - v1) * PACK_H, _pillow_z(s0, v1, false))
			var p11 := Vector3((u1 - 0.5) * PACK_W, (0.5 - v1) * PACK_H, _pillow_z(s1, v1, false))

			st_f.set_uv(Vector2(u0, v0)); st_f.add_vertex(p00)
			st_f.set_uv(Vector2(u1, v0)); st_f.add_vertex(p10)
			st_f.set_uv(Vector2(u1, v1)); st_f.add_vertex(p11)

			st_f.set_uv(Vector2(u0, v0)); st_f.add_vertex(p00)
			st_f.set_uv(Vector2(u1, v1)); st_f.add_vertex(p11)
			st_f.set_uv(Vector2(u0, v1)); st_f.add_vertex(p01)
	st_f.generate_normals()
	st_f.generate_tangents()
	st_f.commit(mesh)
	mesh.surface_set_material(0, mat_front)

	# Surface 1: Back inflated face (-Z with authentic vertical folded aluminum fin!)
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rows):
		var v0 := lerpf(v_start, v_end, float(r) / float(rows))
		var v1 := lerpf(v_start, v_end, float(r + 1) / float(rows))
		for c in range(cols):
			var s0 := float(c) / float(cols)
			var s1 := float(c + 1) / float(cols)
			var u0 := lerpf(u_min, u_max, s0)
			var u1 := lerpf(u_min, u_max, s1)
			var p00 := Vector3((u0 - 0.5) * PACK_W, (0.5 - v0) * PACK_H, -_pillow_z(s0, v0, true))
			var p10 := Vector3((u1 - 0.5) * PACK_W, (0.5 - v0) * PACK_H, -_pillow_z(s1, v0, true))
			var p01 := Vector3((u0 - 0.5) * PACK_W, (0.5 - v1) * PACK_H, -_pillow_z(s0, v1, true))
			var p11 := Vector3((u1 - 0.5) * PACK_W, (0.5 - v1) * PACK_H, -_pillow_z(s1, v1, true))

			# Reversed winding facing -Z
			st_b.set_uv(Vector2(u0, v0)); st_b.add_vertex(p00)
			st_b.set_uv(Vector2(u1, v1)); st_b.add_vertex(p11)
			st_b.set_uv(Vector2(u1, v0)); st_b.add_vertex(p10)

			st_b.set_uv(Vector2(u0, v0)); st_b.add_vertex(p00)
			st_b.set_uv(Vector2(u0, v1)); st_b.add_vertex(p01)
			st_b.set_uv(Vector2(u1, v1)); st_b.add_vertex(p11)
	st_b.generate_normals()
	st_b.generate_tangents()
	st_b.commit(mesh)
	mesh.surface_set_material(1, mat_back)

	# Surface 2: Sleek pinched metallic aluminum side-seam walls closing left & right edges cleanly!
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rows):
		var v0 := lerpf(v_start, v_end, float(r) / float(rows))
		var v1 := lerpf(v_start, v_end, float(r + 1) / float(rows))
		if v1 < 0.032 or v0 > 0.968:
			continue
		var ex0 := _side_edge_x(v0)
		var ex1 := _side_edge_x(v1)
		# Sleek pinched foil edge thickness (~0.022 half-z) so side seams look realistic, never boxy!
		var z0 := 0.024
		var z1 := 0.024
		var side_signs: Array[float] = [-1.0, 1.0]
		for side_sign: float in side_signs:
			var x0: float = side_sign * ex0
			var x1: float = side_sign * ex1
			var a := Vector3(x0, (0.5 - v0) * PACK_H, z0)
			var b := Vector3(x0, (0.5 - v0) * PACK_H, -z0)
			var c := Vector3(x1, (0.5 - v1) * PACK_H, -z1)
			var d := Vector3(x1, (0.5 - v1) * PACK_H, z1)
			var side_u := 0.94 if side_sign > 0.0 else 0.06
			if side_sign > 0.0:
				st_s.set_uv(Vector2(side_u, v0)); st_s.add_vertex(a)
				st_s.set_uv(Vector2(side_u, v0)); st_s.add_vertex(b)
				st_s.set_uv(Vector2(side_u, v1)); st_s.add_vertex(c)
				st_s.set_uv(Vector2(side_u, v0)); st_s.add_vertex(a)
				st_s.set_uv(Vector2(side_u, v1)); st_s.add_vertex(c)
				st_s.set_uv(Vector2(side_u, v1)); st_s.add_vertex(d)
			else:
				st_s.set_uv(Vector2(side_u, v0)); st_s.add_vertex(a)
				st_s.set_uv(Vector2(side_u, v1)); st_s.add_vertex(c)
				st_s.set_uv(Vector2(side_u, v0)); st_s.add_vertex(b)
				st_s.set_uv(Vector2(side_u, v0)); st_s.add_vertex(a)
				st_s.set_uv(Vector2(side_u, v1)); st_s.add_vertex(d)
				st_s.set_uv(Vector2(side_u, v1)); st_s.add_vertex(c)
	st_s.generate_normals()
	st_s.generate_tangents()
	st_s.commit(mesh)
	mesh.surface_set_material(2, mat_side)

	return mesh

func _make_pack_shader_mat(is_cap: bool, is_back: bool, is_side: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _pack_shader
	m.set_shader_parameter("is_cap", is_cap)
	m.set_shader_parameter("is_back", is_back)
	m.set_shader_parameter("is_side", is_side)
	m.set_shader_parameter("seam_v", PACK_SEAM_V)
	return m

func _build_3d_booster_pack() -> void:
	pack_body_mat = _make_pack_shader_mat(false, false, false)
	pack_back_body_mat = _make_pack_shader_mat(false, true, false)
	pack_side_body_mat = _make_pack_shader_mat(false, false, true)

	pack_cap_mat = _make_pack_shader_mat(true, false, false)
	pack_back_cap_mat = _make_pack_shader_mat(true, true, false)
	pack_side_cap_mat = _make_pack_shader_mat(true, false, true)

	if _s_pack_body_mesh == null:
		_s_pack_body_mesh = _build_pack_section_mesh(PACK_SEAM_V, 1.0, pack_body_mat, pack_back_body_mat, pack_side_body_mat)
	if _s_pack_cap_mesh == null:
		_s_pack_cap_mesh = _build_pack_section_mesh(0.0, PACK_SEAM_V, pack_cap_mat, pack_back_cap_mat, pack_side_cap_mat)

	pack_body_mesh = MeshInstance3D.new()
	pack_body_mesh.mesh = _s_pack_body_mesh
	pack_body_mesh.set_surface_override_material(0, pack_body_mat)
	pack_body_mesh.set_surface_override_material(1, pack_back_body_mat)
	pack_body_mesh.set_surface_override_material(2, pack_side_body_mat)
	pack_root.add_child(pack_body_mesh)

	pack_cap_mesh = MeshInstance3D.new()
	pack_cap_mesh.mesh = _s_pack_cap_mesh
	pack_cap_mesh.set_surface_override_material(0, pack_cap_mat)
	pack_cap_mesh.set_surface_override_material(1, pack_back_cap_mat)
	pack_cap_mesh.set_surface_override_material(2, pack_side_cap_mat)
	pack_root.add_child(pack_cap_mesh)

	# Dark brushed silver aluminum inner foil pouch cavity revealed as the top cap curls open!
	_inner_cavity = MeshInstance3D.new()
	var cav_mesh := BoxMesh.new()
	cav_mesh.size = Vector3(PACK_W * 0.72, PACK_H * 0.42, 0.24)
	var cav_mat := StandardMaterial3D.new()
	cav_mat.albedo_color = Color("#2e3748")
	cav_mat.metallic = 0.75
	cav_mat.roughness = 0.30
	cav_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	cav_mesh.material = cav_mat
	_inner_cavity.mesh = cav_mesh
	_inner_cavity.position = Vector3(0.0, 0.36, 0.0)
	_inner_cavity.visible = false
	pack_body_mesh.add_child(_inner_cavity)

	# 3 distinct stacked 3D thick collector cards peeking proudly out of the torn pouch opening!
	_inner_peek_cards.clear()
	var z_offsets: Array[float] = [0.052, 0.0, -0.052]
	var edge_cols: Array[Color] = [Color("#d9c298"), Color("#e8d4a4"), Color("#f2b838")]
	for i in range(3):
		var c_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(PACK_W * 0.58, PACK_H * 0.54, 0.030)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = edge_cols[i]
		pm.metallic = 0.72
		pm.roughness = 0.24
		pm.emission_enabled = true
		pm.emission = Color("#ffca4b")
		pm.emission_energy_multiplier = 0.32 if i == 2 else 0.14
		bm.material = pm
		c_mi.mesh = bm
		c_mi.position = Vector3(float(i - 1) * 0.014, 0.14, z_offsets[i])
		c_mi.visible = false
		pack_body_mesh.add_child(c_mi)
		_inner_peek_cards.append(c_mi)

func set_pack_visual(pack_idx: int, seam_glow: Color = Color("#ffca4b")) -> void:
	var idx := clampi(pack_idx, 0, _pack_textures.size() - 1)
	var tex: ImageTexture = _pack_textures[idx]
	var foil_tints: Array[Color] = [Color("#dfebd0"), Color("#cdeeff"), Color("#ffebc2")]
	var ft: Color = foil_tints[idx]
	for m in [pack_body_mat, pack_cap_mat, pack_back_body_mat, pack_back_cap_mat, pack_side_body_mat, pack_side_cap_mat]:
		m.set_shader_parameter("pack_tex", tex)
		m.set_shader_parameter("seam_glow", seam_glow)
		m.set_shader_parameter("foil_tint", ft)
	for i in range(_inner_peek_cards.size()):
		var c_mi: MeshInstance3D = _inner_peek_cards[i]
		if c_mi.mesh is BoxMesh:
			var pm: StandardMaterial3D = (c_mi.mesh as BoxMesh).material as StandardMaterial3D
			if pm != null:
				pm.emission = seam_glow if i == 2 else seam_glow.lerp(Color("#fff5d1"), 0.55)

func set_pack_tear(progress: float) -> void:
	for m in [pack_body_mat, pack_cap_mat, pack_back_body_mat, pack_back_cap_mat, pack_side_body_mat, pack_side_cap_mat]:
		m.set_shader_parameter("tear_progress", progress)
	var open_now := progress > 0.05
	if _inner_cavity != null:
		_inner_cavity.visible = open_now
	for i in range(_inner_peek_cards.size()):
		var c_mi: MeshInstance3D = _inner_peek_cards[i]
		c_mi.visible = open_now
		c_mi.position.y = lerpf(0.18, 0.44 + float(i) * 0.036, progress)

# ==============================================================================
# PROCEDURAL 3D THICK ROUNDED COLLECTOR CARD MESH (FRONT + METALLIC RIM + BACK)
# ==============================================================================
func _build_thick_card_mesh(w: float, h: float, thick: float, rad: float) -> ArrayMesh:
	var hw := w * 0.5
	var hh := h * 0.5
	var hz := thick * 0.5
	var perim: Array[Vector2] = []
	var segs := 6
	var corners: Array[Dictionary] = [
		{ "c": Vector2(hw - rad, hh - rad), "a0": 0.0, "a1": PI * 0.5 },
		{ "c": Vector2(-hw + rad, hh - rad), "a0": PI * 0.5, "a1": PI },
		{ "c": Vector2(-hw + rad, -hh + rad), "a0": PI, "a1": PI * 1.5 },
		{ "c": Vector2(hw - rad, -hh + rad), "a0": PI * 1.5, "a1": TAU },
	]
	for co in corners:
		var cc: Vector2 = co["c"]
		var a0: float = float(co["a0"])
		var a1: float = float(co["a1"])
		for s in range(segs + 1):
			var a := lerpf(a0, a1, float(s) / float(segs))
			perim.append(cc + Vector2(cos(a), sin(a)) * rad)

	var mesh := ArrayMesh.new()
	var n := perim.size()

	# Surface 0: Front Face (+Z, Godot CW winding -> center, p2, p1 gives +Z normal!)
	var st_f := SurfaceTool.new()
	st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var p1: Vector2 = perim[i]
		var p2: Vector2 = perim[(i + 1) % n]
		st_f.set_uv(Vector2(0.5, 0.5)); st_f.add_vertex(Vector3(0.0, 0.0, hz))
		st_f.set_uv(Vector2(p2.x / w + 0.5, 0.5 - p2.y / h)); st_f.add_vertex(Vector3(p2.x, p2.y, hz))
		st_f.set_uv(Vector2(p1.x / w + 0.5, 0.5 - p1.y / h)); st_f.add_vertex(Vector3(p1.x, p1.y, hz))
	st_f.generate_normals()
	st_f.generate_tangents()
	st_f.commit(mesh)

	# Surface 1: Thick Metallic Card Slab Rim (outward CW normals!)
	var st_e := SurfaceTool.new()
	st_e.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var p1: Vector2 = perim[i]
		var p2: Vector2 = perim[(i + 1) % n]
		var f1 := Vector3(p1.x, p1.y, hz)
		var f2 := Vector3(p2.x, p2.y, hz)
		var b1 := Vector3(p1.x, p1.y, -hz)
		var b2 := Vector3(p2.x, p2.y, -hz)
		st_e.set_uv(Vector2(0.0, 0.0)); st_e.add_vertex(f1)
		st_e.set_uv(Vector2(1.0, 0.0)); st_e.add_vertex(f2)
		st_e.set_uv(Vector2(1.0, 1.0)); st_e.add_vertex(b2)
		st_e.set_uv(Vector2(0.0, 0.0)); st_e.add_vertex(f1)
		st_e.set_uv(Vector2(1.0, 1.0)); st_e.add_vertex(b2)
		st_e.set_uv(Vector2(0.0, 1.0)); st_e.add_vertex(b1)
	st_e.generate_normals()
	st_e.generate_tangents()
	st_e.commit(mesh)

	# Surface 2: Embossed Bunnyville Card Back (-Z, outward -Z normal via center, p1, p2!)
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var p1: Vector2 = perim[i]
		var p2: Vector2 = perim[(i + 1) % n]
		st_b.set_uv(Vector2(0.5, 0.5)); st_b.add_vertex(Vector3(0.0, 0.0, -hz))
		st_b.set_uv(Vector2(0.5 - p1.x / w, 0.5 - p1.y / h)); st_b.add_vertex(Vector3(p1.x, p1.y, -hz))
		st_b.set_uv(Vector2(0.5 - p2.x / w, 0.5 - p2.y / h)); st_b.add_vertex(Vector3(p2.x, p2.y, -hz))
	st_b.generate_normals()
	st_b.generate_tangents()
	st_b.commit(mesh)

	return mesh

# ==============================================================================
# BUILD LAYER 4 CUTOUT EMBOSSED FRAME (TRANSPARENT ART WINDOW!) + 3D CARD NODE
# ==============================================================================
func _make_pixel_box(bg: Color, border: Color, bw: int = 3) -> StyleBoxFlat:
	# Pure crisp 0-radius stepped pixel box (ZERO smooth anti-aliased rounded corners!)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(0)
	return sb

func _make_label(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline_sz: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if outline_sz > 0:
		l.add_theme_color_override("font_outline_color", Color("#2b1812"))
		l.add_theme_constant_override("outline_size", outline_sz)
	return l

func _add_pixel_rect(parent: Node, pos: Vector2, sz: Vector2, col: Color) -> void:
	var r := ColorRect.new()
	r.position = pos
	r.size = sz
	r.color = col
	parent.add_child(r)

func _add_corner_gem(parent: Node, pos: Vector2, col: Color) -> void:
	# Crisp 10x10 pixel diamond corner jewel with specular pixel glint!
	_add_pixel_rect(parent, pos, Vector2(10, 10), Color("#2b1812"))
	_add_pixel_rect(parent, pos + Vector2(2, 2), Vector2(6, 6), col)
	_add_pixel_rect(parent, pos + Vector2(2, 2), Vector2(2, 2), Color("#fffef4"))

func _create_layer4_cutout_frame_vp(pull: Dictionary, pull_res: Dictionary) -> SubViewport:
	# 304 x 448 pure stepped pixel-art metallic collector frame with TRANSPARENT window [28..276] x [54..240]
	# so Layers 1 (Pixel Diorama), 2 (Pixel Holo Foil), and 3 (32x32 Pixel Hero) shine through in 3D!
	var rkey: String = String(pull["rarity"])
	var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
	var hid: String = String(pull["hero_id"])
	var hdef: Dictionary = GameState.HERO_DEFS[hid]
	var stars := maxi(1, int(pull_res["stars"]))
	var card_num := GameState.HERO_ORDER.find(hid) + 1
	var bg_col: Color = Color(rtheme["bg"])
	var border_col: Color = Color(rtheme["border"])
	var accent_col: Color = Color(rtheme["color"])
	var ink := Color("#2b1812")

	var vp := SubViewport.new()
	vp.size = Vector2i(304, 448)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_frame_vp_pool.add_child(vp)

	# 4 opaque parchment-metallic frame slabs surrounding transparent diorama window [28..276] x [54..240]
	_add_pixel_rect(vp, Vector2(0, 0), Vector2(304, 54), bg_col)
	_add_pixel_rect(vp, Vector2(0, 240), Vector2(304, 208), bg_col)
	_add_pixel_rect(vp, Vector2(0, 54), Vector2(28, 186), bg_col)
	_add_pixel_rect(vp, Vector2(276, 54), Vector2(28, 186), bg_col)

	# Stepped 3-layer pixel metallic outer border (metallic trim -> cocoa ink -> bright top/left bevel!)
	var outer_ring := Panel.new()
	outer_ring.position = Vector2(0, 0); outer_ring.size = Vector2(304, 448)
	outer_ring.add_theme_stylebox_override("panel", _make_pixel_box(Color(0, 0, 0, 0), border_col, 10))
	vp.add_child(outer_ring)

	# Crisp top-left pixel metallic shine highlight & bottom-right bevel shadow
	_add_pixel_rect(vp, Vector2(2, 2), Vector2(300, 3), border_col.lightened(0.40))
	_add_pixel_rect(vp, Vector2(2, 2), Vector2(3, 444), border_col.lightened(0.32))
	_add_pixel_rect(vp, Vector2(2, 443), Vector2(300, 3), border_col.darkened(0.32))
	_add_pixel_rect(vp, Vector2(299, 2), Vector2(3, 444), border_col.darkened(0.28))

	var ink_ring := Panel.new()
	ink_ring.position = Vector2(10, 10); ink_ring.size = Vector2(284, 428)
	ink_ring.add_theme_stylebox_override("panel", _make_pixel_box(Color(0, 0, 0, 0), ink, 3))
	vp.add_child(ink_ring)

	var trim_ring := Panel.new()
	trim_ring.position = Vector2(13, 13); trim_ring.size = Vector2(278, 422)
	trim_ring.add_theme_stylebox_override("panel", _make_pixel_box(Color(0, 0, 0, 0), border_col.lightened(0.30), 2))
	vp.add_child(trim_ring)

	# 4 stepped pixel corner gems!
	var gem_col := Color("#ffe066") if rkey == "legendary" else border_col.lightened(0.35)
	_add_corner_gem(vp, Vector2(14, 14), gem_col)
	_add_corner_gem(vp, Vector2(280, 14), gem_col)
	_add_corner_gem(vp, Vector2(14, 424), gem_col)
	_add_corner_gem(vp, Vector2(280, 424), gem_col)

	# Double-beveled stepped pixel metallic bezel around transparent 3D diorama window!
	var win_gold := Panel.new()
	win_gold.position = Vector2(22, 48); win_gold.size = Vector2(260, 198)
	win_gold.add_theme_stylebox_override("panel", _make_pixel_box(Color(0, 0, 0, 0), border_col, 4))
	vp.add_child(win_gold)

	var win_rim := Panel.new()
	win_rim.position = Vector2(26, 52); win_rim.size = Vector2(252, 190)
	win_rim.add_theme_stylebox_override("panel", _make_pixel_box(Color(0, 0, 0, 0), ink, 3))
	vp.add_child(win_rim)

	# Header: Stepped Pixel Rarity Banner & Collector Serial Number
	var rpill := Panel.new()
	rpill.position = Vector2(28, 18); rpill.size = Vector2(114, 24)
	rpill.add_theme_stylebox_override("panel", _make_pixel_box(accent_col, ink, 2))
	vp.add_child(rpill)
	_add_pixel_rect(rpill, Vector2(2, 2), Vector2(110, 2), accent_col.lightened(0.36))

	var rlbl := _make_label("◆ %s ◆" % String(rtheme["label"]), 12, Color("#fffef8"), HORIZONTAL_ALIGNMENT_CENTER, 2)
	rlbl.position = Vector2(2, 4); rlbl.size = Vector2(110, 18)
	rpill.add_child(rlbl)

	var nlbl := _make_label("NO.0%d / 06" % card_num, 12, Color("#6b4934"), HORIZONTAL_ALIGNMENT_RIGHT)
	nlbl.position = Vector2(154, 22); nlbl.size = Vector2(120, 18)
	vp.add_child(nlbl)

	# Hero Nameplate, Title & Gleaming Pixel Stars
	var nm := _make_label(String(hdef["name"]), 22, ink, HORIZONTAL_ALIGNMENT_CENTER)
	nm.position = Vector2(16, 248); nm.size = Vector2(272, 28)
	vp.add_child(nm)

	var ttl := _make_label("· %s ·" % String(hdef["title"]), 12, Color("#6b4934"), HORIZONTAL_ALIGNMENT_CENTER)
	ttl.position = Vector2(16, 276); ttl.size = Vector2(272, 16)
	vp.add_child(ttl)

	var star_str := ("★ ".repeat(stars) + "☆ ".repeat(maxi(0, GameState.MAX_STARS - stars))).strip_edges()
	var st_lbl := _make_label(star_str, 16, Color("#f2b629"), HORIZONTAL_ALIGNMENT_CENTER, 2)
	st_lbl.position = Vector2(16, 296); st_lbl.size = Vector2(272, 22)
	vp.add_child(st_lbl)

	# Inset Stepped Pixel Parchment Skill Box
	var sbox := Panel.new()
	sbox.position = Vector2(22, 322); sbox.size = Vector2(260, 100)
	sbox.add_theme_stylebox_override("panel", _make_pixel_box(Color("#fffdf2"), ink, 2))
	vp.add_child(sbox)
	_add_pixel_rect(sbox, Vector2(2, 2), Vector2(256, 3), Color("#e6d2aa"))
	_add_pixel_rect(sbox, Vector2(2, 2), Vector2(3, 96), Color("#e6d2aa"))

	var sk_name := _make_label("◆ 招牌技 · %s" % String(hdef["skill"]), 12, ink)
	sk_name.position = Vector2(10, 8); sk_name.size = Vector2(240, 18)
	sbox.add_child(sk_name)

	_add_pixel_rect(sbox, Vector2(10, 28), Vector2(240, 2), Color("#d6bc8c"))

	var sk_desc := _make_label(String(hdef["desc"]), 12, Color("#382117"))
	sk_desc.position = Vector2(10, 34); sk_desc.size = Vector2(240, 38)
	sk_desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sbox.add_child(sk_desc)

	var sk_evo := _make_label("★ " + String(hdef["evolve"]), 11, Color("#a85600"))
	sk_evo.position = Vector2(10, 76); sk_evo.size = Vector2(240, 18)
	sbox.add_child(sk_evo)

	return vp

func clear_cards() -> void:
	for cn in card_nodes:
		var node_ref: Variant = cn["node"]
		var vp_ref: Variant = cn["frame_vp"]
		if is_instance_valid(node_ref):
			(node_ref as Node).queue_free()
		if is_instance_valid(vp_ref):
			(vp_ref as Node).queue_free()
	card_nodes.clear()

func spawn_5layer_cards(pulls: Array[Dictionary], results: Array[Dictionary]) -> void:
	clear_cards()
	var diorama_palettes := {
		"bunny_knight": [Color("#7bd2ff"), Color("#dff7b5")],
		"fox_ranger":   [Color("#8ae2ff"), Color("#e2fbff")],
		"owl_mage":     [Color("#6be0d4"), Color("#d2fff4")],
		"cat_rogue":    [Color("#b796ff"), Color("#f2d6ff")],
		"red_panda":    [Color("#ffab6e"), Color("#ffefb0")],
		"lamb_oracle":  [Color("#ffdb6e"), Color("#fff8d6")],
	}
	for i in range(pulls.size()):
		var pull: Dictionary = pulls[i]
		var res: Dictionary = results[i]
		var hid: String = String(pull["hero_id"])
		var hdef: Dictionary = GameState.HERO_DEFS[hid]
		var rkey: String = String(pull["rarity"])
		var rtheme: Dictionary = GameState.RARITY_THEMES[rkey]
		var tier := 0
		match rkey:
			"rare": tier = 1
			"epic": tier = 2
			"legendary": tier = 3

		var frame_vp := _create_layer4_cutout_frame_vp(pull, res)
		var fmat := ShaderMaterial.new()
		fmat.shader = _card_shader
		fmat.set_shader_parameter("frame_tex", frame_vp.get_texture())
		fmat.set_shader_parameter("hero_tex", _hero_textures[int(hdef["idx"])])
		fmat.set_shader_parameter("holo_tier", tier)
		fmat.set_shader_parameter("theme_id", int(hdef["idx"]))
		fmat.set_shader_parameter("rarity_tint", Color(rtheme["border"]))
		var pal: Array = diorama_palettes.get(hid, [Color("#9be8ff"), Color("#f5f0d6")])
		var col_top: Color = pal[0]
		var col_bot: Color = pal[1]
		fmat.set_shader_parameter("bg_top", col_top)
		fmat.set_shader_parameter("bg_bot", col_bot)
		fmat.set_shader_parameter("time_offset", float(i) * 1.55)

		# Surface 1: Gleaming Metallic 3D Card Slab Rim (thickness 0.056!)
		var emat := StandardMaterial3D.new()
		var r_border: Color = Color(rtheme["border"])
		emat.albedo_color = r_border.lightened(0.22)
		emat.metallic = 0.88 if tier >= 1 else 0.28
		emat.roughness = 0.16 if tier >= 1 else 0.45
		emat.emission_enabled = tier >= 1
		emat.emission = r_border
		emat.emission_energy_multiplier = 0.42 if tier == 3 else (0.24 if tier == 2 else 0.10)

		# Surface 2: Ornate Embossed Bunnyville Card Back
		var bmat := StandardMaterial3D.new()
		bmat.albedo_texture = _card_back_tex
		bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bmat.roughness = 0.38
		bmat.metallic = 0.22

		var mi := MeshInstance3D.new()
		mi.mesh = _card_mesh_cache
		mi.set_surface_override_material(0, fmat)
		mi.set_surface_override_material(1, emat)
		mi.set_surface_override_material(2, bmat)

		var holder := Node3D.new()
		holder.add_child(mi)
		cards_root.add_child(holder)

		card_nodes.append({
			"node": holder,
			"mesh": mi,
			"frame_vp": frame_vp,
			"pull": pull,
			"res": res,
			"swiped": false,
			"fly_vel": Vector3.ZERO,
			"fly_spin": Vector3.ZERO,
		})
