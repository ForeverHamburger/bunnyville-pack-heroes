class_name PackOpener
extends Node2D

## Step 3: holo.yashb.xyz-inspired Tactile Foil Booster Pack Opener & 3D Tilt Holographic Cards!
## - Hover / drag over booster pack -> smooth 3D foil tilt & metallic glare
## - Swipe horizontally across crimped top seam -> jagged foil rip + crisp crinkle audio + glowing seam
## - Snap open -> foil strip flies away, 3 cards glide out of pouch
## - Tap/swipe to flip & tilt any card -> cursor-reactive 3D perspective + dual rainbow holo + glitter + parallax hero!

signal request_battle

const VIEW_W := 270.0
const VIEW_H := 480.0

enum Phase { SHOP, TEAR, BURST, REVEAL }

var _phase: Phase = Phase.SHOP
var _selected_pack: int = 0

var _packs_tex: Texture2D
var _heroes_tex: Texture2D
var _foil_shader: Shader
var _holo_shader: Shader

var _pack_body: Sprite2D
var _pack_cap: Sprite2D
var _pack_mat: ShaderMaterial

var _pointer_pos: Vector2 = Vector2(135.0, 220.0)
var _tilt_vec: Vector2 = Vector2.ZERO
var _is_ripping: bool = false
var _rip_start_x: float = 0.0
var _rip_progress: float = 0.0
var _last_rip_step: int = 0
var _burst_timer: float = 0.0
var _flash_alpha: float = 0.0
var _cap_vel: Vector2 = Vector2.ZERO

var _cards: Array[Dictionary] = []
var _card_nodes: Array[Node2D] = []
var _confetti: Array[Dictionary] = []

var _ui_layer: CanvasLayer
var _lbl_gold: Label
var _lbl_title: Label
var _btn_buy: Button
var _btn_action: Button
var _btn_back: Button
var _shop_btns: Array[Button] = []

func _ready() -> void:
	_packs_tex = load("res://assets/sprites/packs_atlas.png")
	_heroes_tex = load("res://assets/sprites/heroes_atlas.png")
	_foil_shader = load("res://shaders/foil_pack.gdshader")
	_holo_shader = load("res://shaders/holo_card.gdshader")

	_build_pack_sprites()
	_build_ui()
	_enter_shop()

func _make_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	return sb

func _build_pack_sprites() -> void:
	_pack_mat = ShaderMaterial.new()
	_pack_mat.shader = _foil_shader

	_pack_body = Sprite2D.new()
	_pack_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pack_body.material = _pack_mat
	_pack_body.position = Vector2(135.0, 212.0)
	_pack_body.scale = Vector2(1.42, 1.42)
	add_child(_pack_body)

	_pack_cap = Sprite2D.new()
	_pack_cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pack_cap.material = _pack_mat
	_pack_cap.position = Vector2(135.0, 212.0)
	_pack_cap.scale = Vector2(1.42, 1.42)
	add_child(_pack_cap)

func _apply_pack_textures() -> void:
	var idx: int = int(GameState.PACK_DEFS[_selected_pack]["idx"])
	var seam_px := 19 # Top ~16% of 116px foil pack
	var body_tex := AtlasTexture.new()
	body_tex.atlas = _packs_tex
	body_tex.region = Rect2(idx * 76, seam_px, 76, 116 - seam_px)
	_pack_body.texture = body_tex
	_pack_body.offset = Vector2(0.0, seam_px * 0.5)

	var cap_tex := AtlasTexture.new()
	cap_tex.atlas = _packs_tex
	cap_tex.region = Rect2(idx * 76, 0, 76, seam_px)
	_pack_cap.texture = cap_tex
	_pack_cap.offset = Vector2(0.0, -(116 - seam_px) * 0.5)

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)

	var top := PanelContainer.new()
	top.position = Vector2(6, 6)
	top.size = Vector2(VIEW_W - 12, 38)
	top.add_theme_stylebox_override("panel", _make_style(Color("#f8eed8"), Color("#8c583a"), 2))
	_ui_layer.add_child(top)

	var hb := HBoxContainer.new()
	top.add_child(hb)

	_lbl_gold = Label.new()
	_lbl_gold.add_theme_font_size_override("font_size", 11)
	_lbl_gold.add_theme_color_override("font_color", Color("#b86812"))
	_lbl_gold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_lbl_gold)

	var go_battle := Button.new()
	go_battle.text = "返回草地 ⚔"
	go_battle.add_theme_font_size_override("font_size", 9)
	go_battle.add_theme_color_override("font_color", Color("#fffdf5"))
	go_battle.add_theme_stylebox_override("normal", _make_style(Color("#5cb85c"), Color("#3d261c"), 2))
	go_battle.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_battle.emit()
	)
	hb.add_child(go_battle)

	_lbl_title = Label.new()
	_lbl_title.position = Vector2(10, 52)
	_lbl_title.size = Vector2(VIEW_W - 20, 22)
	_lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_title.add_theme_font_size_override("font_size", 11)
	_lbl_title.add_theme_color_override("font_color", Color("#5c361e"))
	_ui_layer.add_child(_lbl_title)

	# 3 Pack selector buttons
	for i in range(GameState.PACK_DEFS.size()):
		var def: Dictionary = GameState.PACK_DEFS[i]
		var btn := Button.new()
		btn.text = "%s\n%dG" % [def["name"], int(def["cost"])]
		btn.position = Vector2(12 + i * 84, 314)
		btn.size = Vector2(78, 42)
		btn.add_theme_font_size_override("font_size", 9)
		btn.add_theme_color_override("font_color", Color("#3d261c"))
		btn.add_theme_stylebox_override("normal", _make_style(Color("#faf1dc"), def["accent"], 2))
		var idx_copy := i
		btn.pressed.connect(func() -> void:
			_selected_pack = idx_copy
			AudioManager.play_click()
			_apply_pack_textures()
			_refresh_ui()
		)
		_ui_layer.add_child(btn)
		_shop_btns.append(btn)

	_btn_buy = Button.new()
	_btn_buy.position = Vector2(36, 368)
	_btn_buy.size = Vector2(VIEW_W - 72, 38)
	_btn_buy.add_theme_font_size_override("font_size", 11)
	_btn_buy.add_theme_color_override("font_color", Color("#ffffff"))
	_btn_buy.add_theme_stylebox_override("normal", _make_style(Color("#5cb85c"), Color("#3d261c"), 2))
	_btn_buy.pressed.connect(_on_buy_pressed)
	_ui_layer.add_child(_btn_buy)

	_btn_action = Button.new()
	_btn_action.position = Vector2(36, 368)
	_btn_action.size = Vector2(VIEW_W - 72, 36)
	_btn_action.add_theme_font_size_override("font_size", 11)
	_btn_action.add_theme_color_override("font_color", Color("#ffffff"))
	_btn_action.add_theme_stylebox_override("normal", _make_style(Color("#4ea8de"), Color("#3d261c"), 2))
	_btn_action.pressed.connect(_on_action_pressed)
	_ui_layer.add_child(_btn_action)

	_btn_back = Button.new()
	_btn_back.text = "返回商店"
	_btn_back.position = Vector2(68, 412)
	_btn_back.size = Vector2(VIEW_W - 136, 30)
	_btn_back.add_theme_font_size_override("font_size", 10)
	_btn_back.add_theme_color_override("font_color", Color("#3d261c"))
	_btn_back.add_theme_stylebox_override("normal", _make_style(Color("#e6d5b5"), Color("#8c583a"), 2))
	_btn_back.pressed.connect(func() -> void:
		AudioManager.play_click()
		_enter_shop()
	)
	_ui_layer.add_child(_btn_back)

func _enter_shop() -> void:
	_phase = Phase.SHOP
	_clear_cards()
	_rip_progress = 0.0
	_is_ripping = false
	_pack_body.visible = true
	_pack_cap.visible = true
	_pack_body.modulate.a = 1.0
	_pack_cap.position = Vector2(135.0, 212.0)
	_pack_cap.rotation = 0.0
	_apply_pack_textures()
	_refresh_ui()

func _refresh_ui() -> void:
	var gold := int(GameState.save_data["gold"])
	var def: Dictionary = GameState.PACK_DEFS[_selected_pack]
	var cost := int(def["cost"])
	_lbl_gold.text = "金币: %d  |  魔晶: %d" % [gold, int(GameState.save_data["crystals"])]

	var in_shop := (_phase == Phase.SHOP)
	for b in _shop_btns:
		b.visible = in_shop
	_btn_buy.visible = in_shop
	_btn_buy.disabled = gold < cost
	_btn_buy.text = "购买并撕开 %s (%dG)" % [def["name"], cost] if gold >= cost else "金币不足 (需 %dG)" % cost

	if _phase == Phase.SHOP:
		_lbl_title.text = "兔村卡包小铺 · 移动鼠标倾斜预览铝箔光泽"
		_btn_action.visible = false
		_btn_back.visible = false
	elif _phase == Phase.TEAR:
		_lbl_title.text = "← 按住横向划过顶部封口撕开铝箔! →"
		_btn_action.visible = true
		_btn_action.text = "直接撕开"
		_btn_back.visible = false
	elif _phase == Phase.REVEAL:
		var all_flipped := _cards.all(func(c: Dictionary) -> bool: return bool(c["flipped"]))
		_lbl_title.text = "移动鼠标倾斜欣赏 3D 彩虹全息闪卡!" if all_flipped else "点击翻开 3 张全息伙伴卡!"
		_btn_action.visible = not all_flipped
		_btn_action.text = "一键全部翻开"
		_btn_back.visible = all_flipped

func _on_buy_pressed() -> void:
	var def: Dictionary = GameState.PACK_DEFS[_selected_pack]
	var cost := int(def["cost"])
	if int(GameState.save_data["gold"]) < cost:
		return
	GameState.save_data["gold"] = int(GameState.save_data["gold"]) - cost
	GameState.save_data["packs_opened"] = int(GameState.save_data["packs_opened"]) + 1
	GameState.save_game()

	_cards.clear()
	for raw in GameState.roll_pack_cards(_selected_pack):
		_cards.append({
			"hero_id": raw["hero_id"],
			"rarity": raw["rarity"],
			"shards": raw["shards"],
			"flipped": false,
			"flip_anim": 0.0,
			"tilt": Vector2.ZERO,
			"result": {},
		})

	_phase = Phase.TEAR
	_rip_progress = 0.0
	_last_rip_step = 0
	AudioManager.play_click()
	_refresh_ui()

func _on_action_pressed() -> void:
	if _phase == Phase.TEAR:
		_rip_progress = 1.0
		_trigger_burst()
	elif _phase == Phase.REVEAL:
		for i in range(_cards.size()):
			if not bool(_cards[i]["flipped"]):
				_flip_card(i)

func _trigger_burst() -> void:
	_phase = Phase.BURST
	_burst_timer = 0.45
	_flash_alpha = 0.90
	_cap_vel = Vector2(72.0, -210.0)
	AudioManager.play_pack_burst()
	_btn_action.visible = false
	for i in range(44):
		var ang := randf_range(-PI * 0.92, -PI * 0.08)
		_confetti.append({
			"pos": Vector2(135.0 + randf_range(-42.0, 42.0), 146.0),
			"vel": Vector2.from_angle(ang) * randf_range(75.0, 185.0),
			"color": [Color("#ffca4b"), Color("#ff8fb1"), Color("#5cc8ff"), Color("#7be082"), Color("#fffdf2")][i % 5],
			"life": randf_range(0.7, 1.3),
		})

func _clear_cards() -> void:
	for n in _card_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_card_nodes.clear()

func _spawn_reveal_cards() -> void:
	_clear_cards()
	for i in range(_cards.size()):
		var holder := Node2D.new()
		holder.position = Vector2(49.0 + i * 86.0, 220.0)
		add_child(holder)

		# Back/Front procedural card base sprite with holo_card.gdshader!
		var img := Image.create(76, 118, false, Image.FORMAT_RGBA8)
		img.fill(Color("#faf1dc"))
		var tex := ImageTexture.create_from_image(img)
		var card_sp := Sprite2D.new()
		card_sp.name = "CardSurface"
		card_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card_sp.texture = tex
		var mat := ShaderMaterial.new()
		mat.shader = _holo_shader
		var rar: String = _cards[i]["rarity"]
		var tint := Color("#79b86c")
		var f_str := 0.28
		if rar == "rare":
			tint = Color("#4cb8f5")
			f_str = 0.65
		elif rar == "epic":
			tint = Color("#ff8fb1")
			f_str = 0.95
		elif rar == "legendary":
			tint = Color("#ffca4b")
			f_str = 1.25
		mat.set_shader_parameter("rarity_tint", tint)
		mat.set_shader_parameter("foil_strength", f_str)
		mat.set_shader_parameter("sparkle_strength", f_str * 0.9)
		mat.set_shader_parameter("time_offset", float(i) * 1.1)
		card_sp.material = mat
		holder.add_child(card_sp)

		# Parallax Hero Sprite floating above card surface!
		var hero_def: Dictionary = GameState.HERO_DEFS[_cards[i]["hero_id"]]
		var hero_atlas := AtlasTexture.new()
		hero_atlas.atlas = _heroes_tex
		hero_atlas.region = Rect2(int(hero_def["idx"]) * 48, 0, 48, 48)
		var hero_sp := Sprite2D.new()
		hero_sp.name = "HeroPortrait"
		hero_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hero_sp.texture = hero_atlas
		hero_sp.position = Vector2(0.0, -10.0)
		hero_sp.visible = false
		holder.add_child(hero_sp)

		_card_nodes.append(holder)
	_refresh_ui()

func _flip_card(idx: int) -> void:
	if idx < 0 or idx >= _cards.size():
		return
	var c := _cards[idx]
	if bool(c["flipped"]):
		return
	c["flipped"] = true
	c["result"] = GameState.apply_card_pull(String(c["hero_id"]), int(c["shards"]))
	AudioManager.play_card_flip(String(c["rarity"]))
	if int(c["result"].get("star_ups", 0)) > 0:
		get_tree().create_timer(0.22).timeout.connect(func() -> void: AudioManager.play_star_up())
	_refresh_ui()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer_pos = event.position
	elif event is InputEventScreenDrag:
		_pointer_pos = event.position

	if _phase == Phase.TEAR:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and event.position.y >= 100.0 and event.position.y <= 280.0:
				_is_ripping = true
				_rip_start_x = event.position.x
			elif not event.pressed:
				_is_ripping = false
				if _rip_progress < 0.78:
					_rip_progress *= 0.35
					_last_rip_step = int(_rip_progress * 10.0)
		elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _is_ripping:
			var dx := absf(event.position.x - _rip_start_x)
			var next_p := clampf(dx / 92.0, 0.0, 1.0)
			if next_p > _rip_progress:
				_rip_progress = next_p
				var step := int(_rip_progress * 10.0)
				if step > _last_rip_step:
					_last_rip_step = step
					AudioManager.play_foil_rip(_rip_progress)
				if _rip_progress >= 0.78:
					_is_ripping = false
					_trigger_burst()

	elif _phase == Phase.REVEAL:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			for i in range(_card_nodes.size()):
				var p := _card_nodes[i].position
				if Rect2(p - Vector2(38.0, 59.0), Vector2(76.0, 118.0)).has_point(event.position):
					_flip_card(i)
					break

func _process(dt: float) -> void:
	_flash_alpha = maxf(0.0, _flash_alpha - dt * 2.4)

	# Smooth 3D tilt tracking pointer position
	var desired_tilt := Vector2(
		clampf((_pointer_pos.x - 135.0) / 110.0, -1.0, 1.0),
		clampf((_pointer_pos.y - 212.0) / 120.0, -1.0, 1.0)
	)
	_tilt_vec = _tilt_vec.lerp(desired_tilt, minf(1.0, dt * 10.0))

	if _phase == Phase.SHOP or _phase == Phase.TEAR:
		_pack_mat.set_shader_parameter("tilt", _tilt_vec)
		_pack_mat.set_shader_parameter("tear_progress", _rip_progress)
		_pack_body.skew = _tilt_vec.x * 0.08
		_pack_body.scale = Vector2(1.42 * (1.0 - absf(_tilt_vec.x) * 0.06), 1.42)
		_pack_cap.position = Vector2(135.0 + _rip_progress * 14.0, 212.0 - _rip_progress * 10.0)
		_pack_cap.rotation = _rip_progress * 0.18
	elif _phase == Phase.BURST:
		_burst_timer -= dt
		_pack_body.modulate.a = maxf(0.0, _burst_timer * 2.4)
		_pack_cap.position += _cap_vel * dt
		_cap_vel.y += 440.0 * dt
		_pack_cap.rotation += 8.0 * dt
		if _burst_timer <= 0.0:
			_pack_body.visible = false
			_pack_cap.visible = false
			_phase = Phase.REVEAL
			_spawn_reveal_cards()
	elif _phase == Phase.REVEAL:
		for i in range(_cards.size()):
			var c := _cards[i]
			var node := _card_nodes[i]
			if bool(c["flipped"]) and float(c["flip_anim"]) < 1.0:
				c["flip_anim"] = minf(1.0, float(c["flip_anim"]) + dt * 4.5)
			var anim := float(c["flip_anim"])
			var sx := maxf(0.06, absf(cos(anim * PI)))
			node.scale.x = sx

			var card_sp := node.get_node("CardSurface") as Sprite2D
			var hero_sp := node.get_node("HeroPortrait") as Sprite2D
			var local_tilt := Vector2(
				clampf((_pointer_pos.x - node.position.x) / 68.0, -1.0, 1.0),
				clampf((_pointer_pos.y - node.position.y) / 88.0, -1.0, 1.0)
			)
			c["tilt"] = Vector2(c["tilt"]).lerp(local_tilt, minf(1.0, dt * 10.0))
			var ct: Vector2 = c["tilt"]
			(card_sp.material as ShaderMaterial).set_shader_parameter("tilt", ct)
			hero_sp.visible = anim >= 0.5
			# 2.5D Parallax hero float matching holo.yashb.xyz depth feel!
			hero_sp.position = Vector2(ct.x * 4.5, -10.0 + ct.y * 3.5)

	for i in range(_confetti.size() - 1, -1, -1):
		var p := _confetti[i]
		p["life"] = float(p["life"]) - dt
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		p["vel"] = Vector2(p["vel"]) + Vector2(0.0, 230.0) * dt
		if float(p["life"]) <= 0.0:
			_confetti.remove_at(i)

	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("#e8f3dc"))
	for p in _confetti:
		draw_rect(Rect2(Vector2(p["pos"]), Vector2(3.5, 3.5)), p["color"])
	if _flash_alpha > 0.01:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1.0, 0.99, 0.92, _flash_alpha))
