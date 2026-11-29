class_name HeroCodex
extends Control

## Unified BunnyUI Sephiria x World Flipper 3x2 Hero Codex & Animated Evolution Inspector (540x960)!

signal request_packs

const BunnyUI := preload("res://scripts/ui/BunnyUI.gd")

const VIEW_W := 540.0
const VIEW_H := 960.0
const HERO_SRC_SIZE := 128.0

const HERO_PREVIEW_FX: Dictionary = {
	"bunny_knight": { "fx": "melee/sword-slash", "pal": "ice", "scale": 2.1 },
	"owl_mage":     { "fx": "arcane/mana-burst", "pal": "ice", "scale": 2.0 },
	"fox_ranger":   { "fx": "arcane/star-fall", "pal": "ice", "scale": 2.0 },
	"red_panda":    { "fx": "explosions/small-explosion", "pal": "fire", "scale": 2.0 },
	"cat_rogue":    { "fx": "melee/claw-swipe", "pal": "arcane", "scale": 2.0 },
	"lamb_oracle":  { "fx": "holy/feather-burst", "pal": "gold", "scale": 2.2 },
}

var _heroes_tex: Texture2D
var _vfx_layer: Node2D
var _selected_id: String = "bunny_knight"
var _anim_time: float = 0.0
var _preview_action_t: float = 0.0
var _preview_fx_fired: bool = false
var _insp_atlas: AtlasTexture

var _hdr_lbl: Label
var _card_btns: Dictionary = {}
var _card_portraits: Dictionary = {}
var _card_stars: Dictionary = {}
var _card_shards: Dictionary = {}
var _card_bars: Dictionary = {}

var _insp_pframe: Panel
var _insp_portrait: TextureRect
var _insp_name: Label
var _insp_rarity_pill: Panel
var _insp_rarity: Label
var _insp_stars: Label
var _insp_mult: Label
var _insp_skill: Label
var _insp_desc: Label
var _insp_evolve: Label
var _insp_go_pack: Button
var _insp_preview_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heroes_tex = load("res://assets/sprites/heroes_anim.png")
	_build_ui()
	_vfx_layer = Node2D.new()
	_vfx_layer.z_index = 25
	add_child(_vfx_layer)
	GameState.state_changed.connect(_refresh)
	_refresh()

func _process(delta: float) -> void:
	_anim_time += delta
	if _preview_action_t > 0.0:
		_preview_action_t = maxf(0.0, _preview_action_t - delta)
		if not _preview_fx_fired and _preview_action_t <= 0.38:
			_preview_fx_fired = true
			_spawn_inspector_skill_fx()

	if _insp_atlas != null and GameState.HERO_DEFS.has(_selected_id):
		var hdef: Dictionary = GameState.HERO_DEFS[_selected_id]
		var idx := int(hdef["idx"])
		var row := 0
		if _preview_action_t > 0.0:
			row = 4 if _preview_action_t > 0.38 else 5
		else:
			var cyc := fposmod(_anim_time, 3.8)
			if cyc > 3.25 and cyc < 3.55:
				row = 1 # Blink + cozy squash
			elif cyc > 1.65 and cyc < 1.88:
				row = 2 # Cheerful little hop
			elif cyc >= 1.88 and cyc < 2.02:
				row = 3 # Soft landing cushion
		_insp_atlas.region = Rect2(float(idx) * HERO_SRC_SIZE, float(row) * HERO_SRC_SIZE, HERO_SRC_SIZE, HERO_SRC_SIZE)

func _make_atlas(idx: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = _heroes_tex
	at.region = Rect2(float(idx) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE)
	return at

func _trigger_inspector_preview() -> void:
	_preview_action_t = 0.62
	_preview_fx_fired = false

func _spawn_inspector_skill_fx() -> void:
	if _vfx_layer == null or _insp_pframe == null:
		return
	var fx_info: Dictionary = HERO_PREVIEW_FX.get(_selected_id, { "fx": "pickups/power-star", "pal": "gold", "scale": 2.0 })
	var world_center := _insp_pframe.global_position - global_position + _insp_pframe.size * 0.5
	BunnyUI.spawn_pixelfx(
		_vfx_layer,
		String(fx_info["fx"]),
		world_center + Vector2(6.0, -4.0),
		float(fx_info["scale"]),
		String(fx_info["pal"]),
		1.2,
		"codex_preview"
	)

func _build_ui() -> void:
	# 1) Carved Parchment Header Crest (y: 96..152)
	var hdr := Panel.new()
	hdr.position = Vector2(16, 96)
	hdr.size = Vector2(508, 56)
	hdr.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, true))
	add_child(hdr)
	BunnyUI.add_corner_rivets(hdr, BunnyUI.GOLD_BRIGHT, 6.0, 4.0)

	_hdr_lbl = BunnyUI.make_label("♥ 兔村伙伴图鉴 (已解锁 1/6)", 20, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_hdr_lbl.position = Vector2(14, 6)
	_hdr_lbl.size = Vector2(480, 26)
	hdr.add_child(_hdr_lbl)

	var sub := BunnyUI.make_label("所有已解锁伙伴均自动出战，升星解锁进阶像素技能!", 12, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(14, 33)
	sub.size = Vector2(480, 18)
	hdr.add_child(sub)

	# 2) 3x2 Sculpted 3D Pixel Hero Cards (y: 160..568)
	for i in range(GameState.HERO_ORDER.size()):
		var hid: String = String(GameState.HERO_ORDER[i])
		var hdef: Dictionary = GameState.HERO_DEFS[hid]
		var rtheme: Dictionary = GameState.RARITY_THEMES[String(hdef["rarity"])]
		var col_i := i % 3
		var row_i := i / 3

		var btn := Button.new()
		btn.position = Vector2(16 + col_i * 172, 160 + row_i * 204)
		btn.size = Vector2(164, 194)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var card_pos := btn.position
		var card_sz := btn.size
		btn.pressed.connect(func() -> void:
			if _selected_id == hid:
				return
			AudioManager.play_click()
			_selected_id = hid
			_refresh()
			_trigger_inspector_preview()
			BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/collect-burst", card_pos + card_sz * 0.5, 1.8, "gold", 1.35, "codex_card")
		)
		add_child(btn)
		_card_btns[hid] = btn

		# Rarity Pill Badge at top
		var rpill := Panel.new()
		rpill.position = Vector2(42, 7)
		rpill.size = Vector2(80, 20)
		rpill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rpill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color(rtheme["color"]), BunnyUI.INK, 9))
		btn.add_child(rpill)

		var rar := BunnyUI.make_label(String(rtheme["label"]), 11, Color("#fffef8"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
		rar.position = Vector2(2, 1)
		rar.size = Vector2(76, 16)
		rar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rpill.add_child(rar)

		# Recessed Portrait Pedestal Well
		var pwell := Panel.new()
		pwell.position = Vector2(36, 31)
		pwell.size = Vector2(92, 84)
		pwell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pwell.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color(1.0, 0.99, 0.94, 0.78), Color("#cbb082"), 10))
		btn.add_child(pwell)

		var tex := TextureRect.new()
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = _make_atlas(int(hdef["idx"]))
		tex.position = Vector2(6, 2)
		tex.size = Vector2(80, 80)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pwell.add_child(tex)
		_card_portraits[hid] = tex

		var nm := BunnyUI.make_label(String(hdef["name"]), 14, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(6, 118)
		nm.size = Vector2(152, 20)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(nm)

		var st := BunnyUI.make_label("★☆☆☆☆", 13, BunnyUI.GOLD_DEEP, HORIZONTAL_ALIGNMENT_CENTER)
		st.position = Vector2(6, 138)
		st.size = Vector2(152, 18)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(st)
		_card_stars[hid] = st

		var bar := BunnyUI.make_progress_bar(Color(rtheme["color"]), Color("#e5d5b3"))
		bar.position = Vector2(18, 159)
		bar.size = Vector2(128, 9)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(bar)
		_card_bars[hid] = bar

		var sh := BunnyUI.make_label("碎片 0/2", 11, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		sh.position = Vector2(6, 170)
		sh.size = Vector2(152, 16)
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(sh)
		_card_shards[hid] = sh

	# 3) Bottom Carved Parchment Detailed Hero Inspector (y: 574..864)
	var insp := Panel.new()
	insp.position = Vector2(16, 574)
	insp.size = Vector2(508, 290)
	insp.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, true))
	add_child(insp)
	BunnyUI.add_corner_rivets(insp, BunnyUI.GOLD_BRIGHT, 7.0, 5.0)

	_insp_pframe = Panel.new()
	_insp_pframe.position = Vector2(16, 16)
	_insp_pframe.size = Vector2(114, 114)
	_insp_pframe.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#f7ebd0"), Color("#b8935c"), 12))
	insp.add_child(_insp_pframe)

	_insp_portrait = TextureRect.new()
	_insp_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_insp_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_portrait.position = Vector2(5, 5)
	_insp_portrait.size = Vector2(104, 104)
	_insp_pframe.add_child(_insp_portrait)

	# Invisible click overlay on portrait to trigger skill showcase!
	var port_btn := Button.new()
	port_btn.position = Vector2.ZERO
	port_btn.size = _insp_pframe.size
	port_btn.flat = true
	port_btn.focus_mode = Control.FOCUS_NONE
	port_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_sb := StyleBoxEmpty.new()
	port_btn.add_theme_stylebox_override("normal", empty_sb)
	port_btn.add_theme_stylebox_override("hover", empty_sb)
	port_btn.add_theme_stylebox_override("pressed", empty_sb)
	port_btn.add_theme_stylebox_override("focus", empty_sb)
	port_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_trigger_inspector_preview()
	)
	_insp_pframe.add_child(port_btn)

	_insp_name = BunnyUI.make_label("白兔骑士 · 兔村小剑士", 19, BunnyUI.INK)
	_insp_name.position = Vector2(142, 14)
	_insp_name.size = Vector2(350, 26)
	insp.add_child(_insp_name)

	_insp_rarity_pill = Panel.new()
	_insp_rarity_pill.position = Vector2(142, 44)
	_insp_rarity_pill.size = Vector2(78, 24)
	_insp_rarity_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(BunnyUI.EMERALD, BunnyUI.INK, 10))
	insp.add_child(_insp_rarity_pill)

	_insp_rarity = BunnyUI.make_label("精良", 12, Color("#fffef8"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	_insp_rarity.position = Vector2(2, 2)
	_insp_rarity.size = Vector2(74, 18)
	_insp_rarity_pill.add_child(_insp_rarity)

	_insp_stars = BunnyUI.make_label("★☆☆☆☆", 18, BunnyUI.GOLD_DEEP, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_stars.position = Vector2(234, 42)
	_insp_stars.size = Vector2(256, 26)
	insp.add_child(_insp_stars)

	_insp_mult = BunnyUI.make_label("星级加成: 伤害 x1.00 · 攻速 x1.00", 13, BunnyUI.INK_SOFT)
	_insp_mult.position = Vector2(142, 72)
	_insp_mult.size = Vector2(350, 20)
	insp.add_child(_insp_mult)

	_insp_go_pack = BunnyUI.make_button("◆ 去卡包屋抽卡招募!", BunnyUI.GOLD, Color("#f7be45"), 14, Color("#fffef8"), true)
	_insp_go_pack.position = Vector2(142, 95)
	_insp_go_pack.size = Vector2(214, 34)
	_insp_go_pack.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_packs.emit()
	)
	insp.add_child(_insp_go_pack)

	_insp_preview_btn = BunnyUI.make_button("◆ 预览招牌动作与特效", BunnyUI.SKY, BunnyUI.SKY_HI, 13, Color("#fffef8"), true)
	_insp_preview_btn.position = Vector2(142, 95)
	_insp_preview_btn.size = Vector2(214, 34)
	_insp_preview_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_trigger_inspector_preview()
	)
	insp.add_child(_insp_preview_btn)

	# Recessed Skill & Evolution Well (y: 142..276)
	var sbox := Panel.new()
	sbox.position = Vector2(16, 142)
	sbox.size = Vector2(476, 134)
	sbox.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(BunnyUI.PARCHMENT_DEEP, Color("#c7a875"), 10))
	insp.add_child(sbox)

	_insp_skill = BunnyUI.make_label("招牌技能 · 晴空剑弧", 16, BunnyUI.INK)
	_insp_skill.position = Vector2(12, 8)
	_insp_skill.size = Vector2(452, 24)
	sbox.add_child(_insp_skill)

	_insp_desc = BunnyUI.make_label("", 13, BunnyUI.INK_SOFT)
	_insp_desc.position = Vector2(12, 36)
	_insp_desc.size = Vector2(452, 42)
	_insp_desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sbox.add_child(_insp_desc)

	_insp_evolve = BunnyUI.make_label("", 13, BunnyUI.GOLD_DEEP)
	_insp_evolve.position = Vector2(12, 82)
	_insp_evolve.size = Vector2(452, 44)
	_insp_evolve.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sbox.add_child(_insp_evolve)

func _refresh() -> void:
	if not is_node_ready():
		return
	var unlocked_list := GameState.get_unlocked_heroes()
	_hdr_lbl.text = "♥ 兔村伙伴图鉴 (已解锁 %d/%d)" % [unlocked_list.size(), GameState.HERO_ORDER.size()]

	for raw_hid in GameState.HERO_ORDER:
		var hid: String = String(raw_hid)
		var hdef: Dictionary = GameState.HERO_DEFS[hid]
		var rtheme: Dictionary = GameState.RARITY_THEMES[String(hdef["rarity"])]
		var prog: Dictionary = GameState.save_data["heroes"][hid]
		var is_u: bool = bool(prog["unlocked"])
		var stars: int = int(prog["stars"])
		var copies: int = int(prog["copies"])
		var is_sel: bool = (hid == _selected_id)

		var bg := Color(rtheme["bg"]) if is_u else Color("#e6dbc6")
		var border := BunnyUI.GOLD_DEEP if is_sel else (BunnyUI.INK if is_u else Color("#9e8b72"))
		var bw := 4 if is_sel else 3
		var lip := 7 if is_sel else 5
		var n := BunnyUI.make_panel_box(bg, border, bw, lip, 12, true)
		var h := BunnyUI.make_panel_box(bg.lightened(0.04), border, bw, lip, 12, true)
		var p := BunnyUI.make_panel_box(bg.darkened(0.05), border, bw, 3, 12, false)
		var btn: Button = _card_btns[hid]
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("pressed", p)
		btn.add_theme_stylebox_override("focus", n)

		var tex: TextureRect = _card_portraits[hid]
		tex.modulate = Color.WHITE if is_u else Color(0.28, 0.24, 0.22, 0.65)

		var st_lbl: Label = _card_stars[hid]
		var sh_lbl: Label = _card_shards[hid]
		var bar: ProgressBar = _card_bars[hid]

		if is_u:
			st_lbl.text = "★".repeat(stars) + "☆".repeat(maxi(0, GameState.MAX_STARS - stars))
			bar.visible = true
			if stars >= GameState.MAX_STARS:
				bar.value = 100.0
				sh_lbl.text = "★ 已满星 ★"
			else:
				var need: int = int(GameState.STAR_THRESHOLDS[stars])
				bar.value = clampf(float(copies) / float(maxi(1, need)) * 100.0, 0.0, 100.0)
				sh_lbl.text = "升星碎片 %d/%d" % [copies, need]
		else:
			st_lbl.text = "未招募"
			bar.visible = false
			sh_lbl.text = "抽卡包解锁"

	# Inspector for selected hero
	var sdef: Dictionary = GameState.HERO_DEFS[_selected_id]
	var sr: Dictionary = GameState.RARITY_THEMES[String(sdef["rarity"])]
	var sprog: Dictionary = GameState.save_data["heroes"][_selected_id]
	var su := bool(sprog["unlocked"])
	var sstars := int(sprog["stars"])

	_insp_atlas = _make_atlas(int(sdef["idx"]))
	_insp_portrait.texture = _insp_atlas
	_insp_portrait.modulate = Color.WHITE if su else Color(0.28, 0.24, 0.22, 0.65)
	_insp_name.text = "%s · %s" % [String(sdef["name"]), String(sdef["title"])]
	_insp_rarity.text = String(sr["label"])
	_insp_rarity_pill.add_theme_stylebox_override("panel", BunnyUI.make_pill(Color(sr["color"]), BunnyUI.INK, 10))
	_insp_stars.text = ("★".repeat(sstars) + "☆".repeat(maxi(0, GameState.MAX_STARS - sstars))) if su else "未招募"

	if su:
		var dm := GameState.get_hero_star_dmg_mult(sstars)
		var spd := 1.0 / GameState.get_hero_star_cd_mult(sstars)
		_insp_mult.text = "星级加成: 伤害 x%.2f · 攻速 x%.2f" % [dm, spd]
		_insp_go_pack.visible = false
		_insp_preview_btn.visible = true
	else:
		_insp_mult.text = "基础伤害 %.0f · 冷却 %.2fs (抽卡解锁即出战)" % [float(sdef["dmg"]), float(sdef["cd"])]
		_insp_go_pack.visible = true
		_insp_preview_btn.visible = false

	_insp_skill.text = "招牌技能 · %s" % String(sdef["skill"])
	_insp_desc.text = String(sdef["desc"])
	_insp_evolve.text = "升星进化: %s" % String(sdef["evolve"])

func _draw() -> void:
	# Warm cozy parchment ledger background with subtle woven checkerboard texture
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f4e6c8"))
	var cell := 36.0
	for r in range(int(VIEW_H / cell) + 1):
		for c in range(int(VIEW_W / cell) + 1):
			if (r + c) % 2 == 0:
				draw_rect(Rect2(float(c) * cell, float(r) * cell, cell, cell), Color(1.0, 0.97, 0.88, 0.35))
