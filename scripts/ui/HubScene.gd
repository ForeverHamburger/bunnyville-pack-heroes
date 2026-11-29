class_name HubScene
extends Control

## Complete HD (540x960) Sunlit Sephiria Meadow Home Screen!
## Displays live animated woodland hero squad, power stats, and primary Battle CTA.

signal request_battle
signal request_packs
signal request_talents

const VIEW_W := 540.0
const VIEW_H := 960.0
const HERO_SRC_SIZE := 128.0

var _heroes_tex: Texture2D
var _time: float = 0.0
var _daisies: Array[Dictionary] = []
var _pollen: Array[Dictionary] = []

var _squad_lbl: Label
var _stats_labels: Array[Label] = []
var _btn_start: Button
var _btn_tip: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heroes_tex = load("res://assets/sprites/heroes_anim.png")
	_seed_meadow()
	_build_ui()
	GameState.state_changed.connect(_refresh)
	_refresh()

func _seed_meadow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	for i in range(36):
		_daisies.append({
			"pos": Vector2(rng.randf_range(24.0, 516.0), rng.randf_range(210.0, 520.0)),
			"col": Color("#fffef2") if i % 3 != 0 else (Color("#ffd6e0") if i % 2 == 0 else Color("#fff29c")),
			"phase": rng.randf() * TAU,
		})
	for i in range(18):
		_pollen.append({
			"pos": Vector2(rng.randf_range(20.0, 520.0), rng.randf_range(120.0, 560.0)),
			"spd": rng.randf_range(12.0, 26.0),
			"phase": rng.randf() * TAU,
		})

func _make_style(bg: Color, border: Color, bw: int = 3, radius: int = 12, px: int = 14, py: int = 8) -> StyleBoxFlat:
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

func _make_button(txt: String, bg: Color, hover_bg: Color, size: int = 22, col: Color = Color("#fffef8")) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	var n := _make_style(bg, Color("#3d261c"), 4, 14, 14, 10)
	var h := _make_style(hover_bg, Color("#3d261c"), 4, 14, 14, 10)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	return b

func _build_ui() -> void:
	# Cozy Ribbon Title Banner (y: 102..182)
	var crest := Panel.new()
	crest.position = Vector2(34, 102)
	crest.size = Vector2(472, 76)
	crest.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 4, 16, 0, 0))
	add_child(crest)

	var title := _make_label("❖ 兔村卡包英雄 ❖", 28, Color("#3d261c"), HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(10, 8)
	title.size = Vector2(452, 36)
	crest.add_child(title)

	var sub := _make_label("20秒草地爽刷 · 3D全息撕卡包 · 19星晨曦星图", 14, Color("#6e4c36"), HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(10, 46)
	sub.size = Vector2(452, 22)
	crest.add_child(sub)

	# Squad Count Badge above meadow (y: 192..224)
	_squad_lbl = _make_label("出战小队: 1 / 6 位兔村伙伴", 16, Color("#fffef4"), HORIZONTAL_ALIGNMENT_CENTER)
	_squad_lbl.position = Vector2(60, 192)
	_squad_lbl.size = Vector2(420, 26)
	_squad_lbl.add_theme_color_override("font_outline_color", Color("#3d261c"))
	_squad_lbl.add_theme_constant_override("outline_size", 5)
	add_child(_squad_lbl)

	# Parchment Power Summary Card (y: 492..674)
	var card := Panel.new()
	card.position = Vector2(20, 492)
	card.size = Vector2(500, 182)
	card.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 4, 16, 0, 0))
	add_child(card)

	var chdr := _make_label("★ 当前冒险战力总览", 18, Color("#3d261c"))
	chdr.position = Vector2(18, 12)
	chdr.size = Vector2(320, 26)
	card.add_child(chdr)

	# 2x3 stat grid inside card
	for i in range(6):
		var col_i := i % 2
		var row_i := i / 2
		var box := Panel.new()
		box.position = Vector2(16 + col_i * 238, 46 + row_i * 42)
		box.size = Vector2(228, 36)
		box.add_theme_stylebox_override("panel", _make_style(Color("#f4e8cd"), Color("#d1b88e"), 2, 8, 0, 0))
		card.add_child(box)

		var lbl := _make_label("", 15, Color("#3d261c"))
		lbl.position = Vector2(10, 6)
		lbl.size = Vector2(208, 24)
		box.add_child(lbl)
		_stats_labels.append(lbl)

	# Primary Big Battle CTA (y: 690..768)
	_btn_start = _make_button("▶ 开始 20秒草地爽刷!", Color("#56ab43"), Color("#69bf54"), 24, Color("#fffef8"))
	_btn_start.position = Vector2(26, 690)
	_btn_start.size = Vector2(488, 76)
	_btn_start.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_battle.emit()
	)
	add_child(_btn_start)

	# Contextual Suggestion CTA (y: 780..842)
	_btn_tip = _make_button("❖ 够买卡包啦! 去撕一包抽新伙伴", Color("#e59d23"), Color("#f2ad35"), 18, Color("#fffef8"))
	_btn_tip.position = Vector2(44, 780)
	_btn_tip.size = Vector2(452, 58)
	_btn_tip.pressed.connect(_on_tip_pressed)
	add_child(_btn_tip)

func _on_tip_pressed() -> void:
	AudioManager.play_click()
	if GameState.can_afford_any_pack():
		request_packs.emit()
	elif GameState.can_afford_any_talent():
		request_talents.emit()
	else:
		request_packs.emit()

func _refresh() -> void:
	if not is_node_ready():
		return
	var unlocked := GameState.get_unlocked_heroes()
	var st := GameState.compute_stats()
	var dur := int(roundf(float(st["run_duration"])))
	var best_g := int(GameState.save_data.get("best_run_gold", 0))
	var packs := int(GameState.save_data.get("packs_opened", 0))

	_squad_lbl.text = "已集结出战小队: %d / %d 位兔村伙伴" % [unlocked.size(), GameState.HERO_ORDER.size()]
	_stats_labels[0].text = "单局时长: %d 秒" % dur
	_stats_labels[1].text = "全队伤害: %.2fx" % float(st["damage_mult"])
	_stats_labels[2].text = "攻击速度: %.2fx" % float(st["attack_speed_mult"])
	_stats_labels[3].text = "暴击概率: %d%%" % int(roundf(float(st["crit_chance"]) * 100.0))
	_stats_labels[4].text = "最高单局: %d 金币" % best_g
	_stats_labels[5].text = "累计拆包: %d 包" % packs

	_btn_start.text = "▶ 开始 %d秒草地爽刷!" % dur

	if GameState.can_afford_any_pack():
		_btn_tip.text = "❖ 金币足够! 去卡包屋撕一包抽新伙伴 ❖"
		_btn_tip.visible = true
	elif GameState.can_afford_any_talent():
		_btn_tip.text = "★ 露珠魔晶足够! 去星盘点亮新星辰 ★"
		_btn_tip.visible = true
	else:
		_btn_tip.text = "❖ 查看卡包屋 & 3D全息保底概率"
		_btn_tip.visible = true

func _process(delta: float) -> void:
	_time += delta
	for p in _pollen:
		var pos: Vector2 = p["pos"]
		pos.y -= float(p["spd"]) * delta
		pos.x += sin(_time * 1.4 + float(p["phase"])) * 16.0 * delta
		if pos.y < 110.0:
			pos.y = 540.0
		p["pos"] = pos
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Sunlit sky-to-meadow backdrop
	draw_rect(Rect2(0.0, 0.0, VIEW_W, 250.0), Color("#b4e3f8"))
	draw_rect(Rect2(0.0, 195.0, VIEW_W, 765.0), Color("#7cc261"))
	draw_rect(Rect2(0.0, 470.0, VIEW_W, 490.0), Color("#f6ebd2"))

	# Rolling sunny hill & wooden fence line
	draw_circle(Vector2(130.0, 255.0), 175.0, Color("#8ed16f"))
	draw_circle(Vector2(410.0, 265.0), 185.0, Color("#84c966"))
	draw_rect(Rect2(0.0, 240.0, VIEW_W, 240.0), Color("#7cc261"))
	draw_rect(Rect2(0.0, 466.0, VIEW_W, 8.0), Color("#5c9944"))

	# Cozy meadow checkerboard patches
	for row in range(4):
		for col in range(9):
			if (row + col) % 2 == 0:
				draw_rect(Rect2(float(col) * 60.0, 236.0 + float(row) * 58.0, 60.0, 58.0), Color(0.56, 0.85, 0.44, 0.35))

	# Daisies
	for d in _daisies:
		var dp: Vector2 = d["pos"]
		if dp.y > 460.0:
			continue
		var sw := sin(_time * 2.2 + float(d["phase"])) * 2.0
		draw_circle(dp + Vector2(sw, 0.0), 5.0, Color(d["col"]))
		draw_circle(dp + Vector2(sw, 0.0), 2.2, Color("#f2b830"))

	# Draw unlocked woodland hero squad in lively showcase formation!
	var unlocked := GameState.get_unlocked_heroes()
	var cnt := unlocked.size()
	for i in range(cnt):
		var hid: String = unlocked[i]
		var hdef: Dictionary = GameState.HERO_DEFS[hid]
		var prog: Dictionary = GameState.save_data["heroes"][hid]
		var stars := int(prog["stars"])
		var row := 0 if cnt <= 3 else (0 if i < 3 else 1)
		var row_cnt := cnt if cnt <= 3 else (3 if row == 0 else cnt - 3)
		var col_idx := i if row == 0 else (i - 3)
		var spacing := 148.0 if row_cnt <= 3 else 130.0
		var hx := VIEW_W * 0.5 + (float(col_idx) - float(row_cnt - 1) * 0.5) * spacing
		var hy := (348.0 if cnt <= 3 else (302.0 + float(row) * 108.0))
		# Ground oval shadow reacting to hop
		var cycle := fposmod(_time + float(i) * 0.93, 3.6)
		var anim_row := 0
		var hop_y := sin(_time * 3.8 + float(i) * 1.1) * 3.0
		if cycle > 2.95 and cycle < 3.22:
			anim_row = 1 # Cute blink + squash breath
			hop_y = 1.0
		elif cycle > 1.35 and cycle < 1.55:
			anim_row = 2 # Cheerful little hop!
			hop_y = -6.0
		elif cycle >= 1.55 and cycle < 1.68:
			anim_row = 3 # Soft landing cushion
			hop_y = 1.0

		draw_set_transform(Vector2(hx, hy + 40.0), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 34.0 - maxf(0.0, -hop_y) * 0.8, Color(0.18, 0.32, 0.14, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var src := Rect2(float(hdef["idx"]) * HERO_SRC_SIZE, float(anim_row) * HERO_SRC_SIZE, HERO_SRC_SIZE, HERO_SRC_SIZE)
		var dst := Rect2(hx - 48.0, hy - 48.0 + hop_y, 96.0, 96.0)
		draw_texture_rect_region(_heroes_tex, dst, src)

		# Name + Star pill under hero
		var pill := Rect2(hx - 54.0, hy + 40.0, 108.0, 22.0)
		draw_rect(pill, Color(1.0, 0.98, 0.91, 0.92))
		draw_rect(pill, Color("#3d261c"), false, 2.0)
		var lbl := "%s %d★" % [String(hdef["name"]).substr(0, 4), stars]
		draw_string(font, Vector2(hx - 54.0, hy + 56.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 108.0, 13, Color("#3d261c"))

	# Fluttering pixel butterflies over the sunny meadow!
	for bi in range(3):
		var bt := _time * (0.75 + bi * 0.18) + float(bi) * 2.1
		var bx := 70.0 + fposmod(bt * 48.0, 400.0)
		var by := 258.0 + float(bi) * 58.0 + sin(bt * 3.8) * 18.0
		var wing := 5.0 if sin(_time * 16.0 + float(bi) * 2.0) > 0.0 else 2.0
		var bcols: Array[Color] = [Color("#fff380"), Color("#ffb3d9"), Color("#a6e8ff")]
		var bcol: Color = bcols[bi]
		draw_rect(Rect2(bx - wing - 1.0, by - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bx + 1.0, by - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bx - 1.0, by - 2.0, 2.0, 5.0), Color("#3d261c"))

	# Floating sunlit pollen motes
	for p in _pollen:
		var pp: Vector2 = p["pos"]
		if pp.y < 465.0:
			draw_circle(pp, 3.0, Color(1.0, 0.97, 0.72, 0.65))
