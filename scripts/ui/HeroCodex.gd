class_name HeroCodex
extends Control

## Complete HD (540x960) 3x2 Woodland Hero Codex & Evolution Inspector!

signal request_packs

const VIEW_W := 540.0
const VIEW_H := 960.0
const HERO_SRC_SIZE := 128.0

var _heroes_tex: Texture2D
var _selected_id: String = "bunny_knight"
var _anim_time: float = 0.0
var _insp_atlas: AtlasTexture

var _hdr_lbl: Label
var _card_btns: Dictionary = {}
var _card_portraits: Dictionary = {}
var _card_stars: Dictionary = {}
var _card_shards: Dictionary = {}

var _insp_portrait: TextureRect
var _insp_name: Label
var _insp_rarity: Label
var _insp_stars: Label
var _insp_mult: Label
var _insp_skill: Label
var _insp_desc: Label
var _insp_evolve: Label
var _insp_go_pack: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heroes_tex = load("res://assets/sprites/heroes_anim.png")
	_build_ui()
	GameState.state_changed.connect(_refresh)
	_refresh()

func _process(delta: float) -> void:
	_anim_time += delta
	if _insp_atlas != null and GameState.HERO_DEFS.has(_selected_id):
		var idx := int(GameState.HERO_DEFS[_selected_id]["idx"])
		var cyc := fposmod(_anim_time, 3.0)
		var row := 1 if (cyc > 2.45 and cyc < 2.75) else 0
		_insp_atlas.region = Rect2(float(idx) * HERO_SRC_SIZE, float(row) * HERO_SRC_SIZE, HERO_SRC_SIZE, HERO_SRC_SIZE)

func _make_style(bg: Color, border: Color, bw: int = 3, radius: int = 12, px: int = 12, py: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb

func _make_label(txt: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _make_button(txt: String, bg: Color, hover_bg: Color, size: int = 16, col: Color = Color("#fffef8")) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	var n := _make_style(bg, Color("#3d261c"), 3, 10, 12, 6)
	var h := _make_style(hover_bg, Color("#3d261c"), 3, 10, 12, 6)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	return b

func _make_atlas(idx: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = _heroes_tex
	at.region = Rect2(float(idx) * HERO_SRC_SIZE, 0.0, HERO_SRC_SIZE, HERO_SRC_SIZE)
	return at

func _build_ui() -> void:
	_hdr_lbl = _make_label("♥ 兔村伙伴图鉴 (已解锁 1/6)", 24, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	_hdr_lbl.position = Vector2(20, 100)
	_hdr_lbl.size = Vector2(500, 34)
	add_child(_hdr_lbl)

	var sub := _make_label("所有已解锁伙伴都会自动加入草地战斗，升星大幅进化技能!", 13, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(20, 134)
	sub.size = Vector2(500, 20)
	add_child(sub)

	# 3x2 Hero Grid (y: 160..570)
	for i in range(GameState.HERO_ORDER.size()):
		var hid: String = GameState.HERO_ORDER[i]
		var hdef: Dictionary = GameState.HERO_DEFS[hid]
		var rtheme: Dictionary = GameState.RARITY_THEMES[String(hdef["rarity"])]
		var col_i := i % 3
		var row_i := i / 3

		var btn := Button.new()
		btn.position = Vector2(18 + col_i * 172, 160 + row_i * 208)
		btn.size = Vector2(160, 196)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_selected_id = hid
			_refresh()
		)
		add_child(btn)
		_card_btns[hid] = btn

		var rar := _make_label(String(rtheme["label"]), 13, Color(rtheme["color"]), HORIZONTAL_ALIGNMENT_CENTER)
		rar.position = Vector2(6, 6)
		rar.size = Vector2(148, 18)
		rar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(rar)

		var tex := TextureRect.new()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = _make_atlas(int(hdef["idx"]))
		tex.position = Vector2(39, 25)
		tex.size = Vector2(82, 82)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tex)
		_card_portraits[hid] = tex

		var nm := _make_label(String(hdef["name"]), 15, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(4, 114)
		nm.size = Vector2(152, 22)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(nm)

		var st := _make_label("★☆☆☆☆", 14, Color("#d98b12"), HORIZONTAL_ALIGNMENT_CENTER)
		st.position = Vector2(4, 138)
		st.size = Vector2(152, 20)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(st)
		_card_stars[hid] = st

		var sh := _make_label("碎片 0/2", 12, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
		sh.position = Vector2(4, 164)
		sh.size = Vector2(152, 20)
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(sh)
		_card_shards[hid] = sh

	# Bottom Detailed Hero Inspector (y: 582..864)
	var insp := Panel.new()
	insp.position = Vector2(16, 582)
	insp.size = Vector2(508, 282)
	insp.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 4, 16, 0, 0))
	add_child(insp)

	var pframe := Panel.new()
	pframe.position = Vector2(14, 14)
	pframe.size = Vector2(116, 116)
	pframe.add_theme_stylebox_override("panel", _make_style(Color("#f3e6cb"), Color("#b89566"), 3, 12, 0, 0))
	insp.add_child(pframe)

	_insp_portrait = TextureRect.new()
	_insp_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_portrait.position = Vector2(6, 6)
	_insp_portrait.size = Vector2(104, 104)
	pframe.add_child(_insp_portrait)

	_insp_name = _make_label("白兔骑士 · 兔村小剑士", 20, Color("#3d261c"))
	_insp_name.position = Vector2(144, 14)
	_insp_name.size = Vector2(350, 28)
	insp.add_child(_insp_name)

	_insp_rarity = _make_label("精良", 14, Color("#54994a"))
	_insp_rarity.position = Vector2(144, 46)
	_insp_rarity.size = Vector2(120, 22)
	insp.add_child(_insp_rarity)

	_insp_stars = _make_label("★☆☆☆☆", 18, Color("#d98b12"), HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_stars.position = Vector2(280, 44)
	_insp_stars.size = Vector2(210, 24)
	insp.add_child(_insp_stars)

	_insp_mult = _make_label("当前星级倍率: 伤害 x1.00 · 攻速 x1.00", 14, Color("#6e4c36"))
	_insp_mult.position = Vector2(144, 74)
	_insp_mult.size = Vector2(350, 22)
	insp.add_child(_insp_mult)

	_insp_go_pack = _make_button("❖ 去卡包屋抽卡招募!", Color("#e59d23"), Color("#f2ad35"), 14, Color("#fffef8"))
	_insp_go_pack.position = Vector2(144, 98)
	_insp_go_pack.size = Vector2(200, 32)
	_insp_go_pack.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_packs.emit()
	)
	insp.add_child(_insp_go_pack)

	var sbox := Panel.new()
	sbox.position = Vector2(14, 142)
	sbox.size = Vector2(480, 126)
	sbox.add_theme_stylebox_override("panel", _make_style(Color("#f4e8cd"), Color("#cbb289"), 2, 10, 0, 0))
	insp.add_child(sbox)

	_insp_skill = _make_label("招牌技能 · 晴空剑弧", 17, Color("#3d261c"))
	_insp_skill.position = Vector2(12, 8)
	_insp_skill.size = Vector2(456, 24)
	sbox.add_child(_insp_skill)

	_insp_desc = _make_label("", 14, Color("#5c4330"))
	_insp_desc.position = Vector2(12, 36)
	_insp_desc.size = Vector2(456, 40)
	_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sbox.add_child(_insp_desc)

	_insp_evolve = _make_label("", 14, Color("#b06500"))
	_insp_evolve.position = Vector2(12, 80)
	_insp_evolve.size = Vector2(456, 38)
	_insp_evolve.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
		var border := Color("#3d261c") if is_sel else (Color(rtheme["border"]) if is_u else Color("#a6957c"))
		var bw := 5 if is_sel else 3
		var st := _make_style(bg, border, bw, 12, 0, 0)
		var btn: Button = _card_btns[hid]
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.05), border, bw, 12, 0, 0))
		btn.add_theme_stylebox_override("pressed", st)
		btn.add_theme_stylebox_override("focus", st)

		var tex: TextureRect = _card_portraits[hid]
		tex.modulate = Color.WHITE if is_u else Color(0.28, 0.24, 0.22, 0.65)

		if is_u:
			_card_stars[hid].text = "★".repeat(stars) + "☆".repeat(maxi(0, GameState.MAX_STARS - stars))
			if stars >= GameState.MAX_STARS:
				_card_shards[hid].text = "★ 已满星 ★"
			else:
				var need: int = GameState.STAR_THRESHOLDS[stars]
				_card_shards[hid].text = "升星碎片 %d/%d" % [copies, need]
		else:
			_card_stars[hid].text = "未解锁"
			_card_shards[hid].text = "抽卡包解锁"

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
	_insp_rarity.text = "品质: %s" % String(sr["label"])
	_insp_rarity.add_theme_color_override("font_color", Color(sr["color"]))
	_insp_stars.text = ("★".repeat(sstars) + "☆".repeat(maxi(0, GameState.MAX_STARS - sstars))) if su else "未招募"
	if su:
		var dm := GameState.get_hero_star_dmg_mult(sstars)
		var spd := 1.0 / GameState.get_hero_star_cd_mult(sstars)
		_insp_mult.text = "星级加成: 伤害 x%.2f · 攻速 x%.2f" % [dm, spd]
		_insp_go_pack.visible = false
	else:
		_insp_mult.text = "基础伤害 %.0f · 冷却 %.2fs (抽卡解锁即出战)" % [float(sdef["dmg"]), float(sdef["cd"])]
		_insp_go_pack.visible = true

	_insp_skill.text = "招牌技能 · %s" % String(sdef["skill"])
	_insp_desc.text = String(sdef["desc"])
	_insp_evolve.text = "升星进化: %s" % String(sdef["evolve"])

func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f6ebd2"))
