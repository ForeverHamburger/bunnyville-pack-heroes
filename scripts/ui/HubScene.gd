class_name HubScene
extends Control

## World Flipper x Sephiria Portrait Floating-Island Adventure Home Screen (540x960)!
## Features:
## - Multi-layer parallax sunlit sky, drifting pixel clouds, distant waterfall floating islets
## - Winding glowing air-route with 3 interactive floating stage islands (1-1 / 1-2 / 1-3 Boss)
## - Living hero squad patrolling, hopping & practicing elemental skills with PixelFx2D VFX
## - Unified BunnyUI carved parchment stage/power panel, pulsing 3D emerald CTA & quick shortcuts

signal request_battle
signal request_packs
signal request_talents

const BunnyUI := preload("res://scripts/ui/BunnyUI.gd")

const VIEW_W := 540.0
const VIEW_H := 960.0
const HERO_SRC_SIZE := 128.0

# Stage island definitions (World Flipper winding sky route)
const STAGES: Array[Dictionary] = [
	{
		"code": "1-1",
		"name": "晨曦草地",
		"tag": "推荐",
		"tag_col": Color("#4ca83b"),
		"pos": Vector2(106.0, 256.0),
		"island_slot": 0,
		"flag_slot": 0,
		"rec_power": 100,
		"loot": "金币丰收 · 露珠魔晶 · 萌芽史莱姆",
		"boss": "萌芽史莱姆王 (连击高额金币)",
		"turf_top": Color("#9ce268"),
		"turf_mid": Color("#6cc04c"),
		"turf_deep": Color("#4a943c"),
		"cliff_col": Color("#a86e44"),
		"cta_verb": "晨曦草地爽刷",
		"fx_pal": "gold",
	},
	{
		"code": "1-2",
		"name": "露珠花林",
		"tag": "高魔晶",
		"tag_col": Color("#2f94d6"),
		"pos": Vector2(272.0, 198.0),
		"island_slot": 1,
		"flag_slot": 0,
		"rec_power": 180,
		"loot": "露珠魔晶++ · 宝箱怪高爆 · 樱花微风",
		"boss": "晶露花灵王 (高魔晶爆率)",
		"turf_top": Color("#7ce4aa"),
		"turf_mid": Color("#4cc08e"),
		"turf_deep": Color("#2e9270"),
		"cliff_col": Color("#886e8e"),
		"cta_verb": "露珠花林爽刷",
		"fx_pal": "ice",
	},
	{
		"code": "1-3",
		"name": "史莱姆王座",
		"tag": "Boss挑战",
		"tag_col": Color("#d9538f"),
		"pos": Vector2(436.0, 258.0),
		"island_slot": 2,
		"flag_slot": 1,
		"rec_power": 300,
		"loot": "王冠宝藏 · 双倍金币爆发 · 魔晶狂潮",
		"boss": "黄金史莱姆大帝 (终极爽刷盛宴)",
		"turf_top": Color("#f5d476"),
		"turf_mid": Color("#d9a646"),
		"turf_deep": Color("#a8742c"),
		"cliff_col": Color("#8e6452"),
		"cta_verb": "王座Boss爽刷",
		"fx_pal": "fire",
	},
]

# Signature pixelfx per hero for live vanguard training showcase
const HERO_SHOWCASE_FX: Dictionary = {
	"bunny_knight": { "fx": "melee/sword-slash", "pal": "ice", "scale": 2.4 },
	"owl_mage":     { "fx": "arcane/mana-burst", "pal": "ice", "scale": 2.3 },
	"fox_ranger":   { "fx": "arcane/star-fall", "pal": "ice", "scale": 2.3 },
	"red_panda":    { "fx": "explosions/small-explosion", "pal": "fire", "scale": 2.2 },
	"cat_rogue":    { "fx": "melee/claw-swipe", "pal": "arcane", "scale": 2.3 },
	"lamb_oracle":  { "fx": "holy/feather-burst", "pal": "gold", "scale": 2.5 },
}

var _heroes_tex: Texture2D
var _props_tex: Texture2D
var _vanguard_island_tex: Texture2D
var _vfx_layer: Node2D

var _time: float = 0.0
var _selected_stage: int = 0
var _stage_flash_t: float = 0.0
var _drill_cd: float = 1.6
var _drill_hero_idx: int = -1
var _drill_timer: float = 0.0
var _drill_fx_fired: bool = false
var _last_hero_rects: Array[Dictionary] = []

var _clouds: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _flowers: Array[Dictionary] = []

# UI nodes
var _chapter_pill: Panel
var _squad_badge_lbl: Label
var _stage_title_lbl: Label
var _stage_tag_panel: Panel
var _stage_tag_lbl: Label
var _stage_power_lbl: Label
var _stage_detail_lbl: Label
var _stats_labels: Array[Label] = []
var _btn_start: Button
var _btn_packs: Button
var _btn_talents: Button
var _cta_sheen: ColorRect
var _stage_hit_btns: Array[Button] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_heroes_tex = load("res://assets/sprites/heroes_anim.png")
	_props_tex = load("res://assets/sprites/hub_props.png")
	_vanguard_island_tex = load("res://assets/sprites/hub_vanguard_island.png")
	_selected_stage = clampi(GameState.selected_stage_idx, 0, STAGES.size() - 1)
	_seed_sky_and_diorama()
	_build_ui()
	_vfx_layer = Node2D.new()
	_vfx_layer.z_index = 25
	add_child(_vfx_layer)
	GameState.state_changed.connect(_refresh)
	_refresh()

func _seed_sky_and_diorama() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	_clouds.clear()
	for i in range(5):
		_clouds.append({
			"x": rng.randf_range(0.0, VIEW_W),
			"y": 108.0 + float(i) * 42.0 + rng.randf_range(-10.0, 10.0),
			"spd": rng.randf_range(7.0, 17.0),
			"slot": i % 2,
			"scale": rng.randf_range(0.72, 1.08),
			"alpha": rng.randf_range(0.76, 0.94),
		})
	_motes.clear()
	for i in range(22):
		_motes.append({
			"pos": Vector2(rng.randf_range(18.0, VIEW_W - 18.0), rng.randf_range(108.0, 496.0)),
			"spd": rng.randf_range(10.0, 24.0),
			"phase": rng.randf() * TAU,
			"sz": 2.0 if i % 2 == 0 else 3.0,
		})
	_flowers.clear()
	for i in range(18):
		_flowers.append({
			"x": rng.randf_range(68.0, 472.0),
			"y": rng.randf_range(388.0, 466.0),
			"col": Color("#fffef4") if i % 3 == 0 else (Color("#ffc8dc") if i % 3 == 1 else Color("#fff08c")),
			"phase": rng.randf() * TAU,
		})

func _build_ui() -> void:
	# 1) Compact Floating Chapter Header Pill (y: 96..132)
	_chapter_pill = Panel.new()
	_chapter_pill.position = Vector2(20, 96)
	_chapter_pill.size = Vector2(500, 36)
	_chapter_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_pill.add_theme_stylebox_override("panel", BunnyUI.make_panel_box(Color(1.0, 0.97, 0.90, 0.94), BunnyUI.INK, 3, 4, 14, true))
	add_child(_chapter_pill)
	BunnyUI.add_corner_rivets(_chapter_pill, BunnyUI.GOLD_BRIGHT, 6.0, 4.0)

	var ch_lbl := BunnyUI.make_label("◆ 第1章 · 晨曦空岛大冒险", 16, BunnyUI.INK, HORIZONTAL_ALIGNMENT_LEFT)
	ch_lbl.position = Vector2(18, 6)
	ch_lbl.size = Vector2(290, 24)
	_chapter_pill.add_child(ch_lbl)

	var sq_pill := Panel.new()
	sq_pill.position = Vector2(334, 5)
	sq_pill.size = Vector2(150, 24)
	sq_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sq_pill.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#eaf8dc"), Color("#72b25c"), 8))
	_chapter_pill.add_child(sq_pill)

	_squad_badge_lbl = BunnyUI.make_label("小队 1/6 伙伴", 13, Color("#2f6b24"), HORIZONTAL_ALIGNMENT_CENTER)
	_squad_badge_lbl.position = Vector2(4, 3)
	_squad_badge_lbl.size = Vector2(142, 18)
	sq_pill.add_child(_squad_badge_lbl)

	# 2) Invisible Interactive Hit Buttons over the 3 Floating Stage Islands!
	_stage_hit_btns.clear()
	for i in range(STAGES.size()):
		var stg: Dictionary = STAGES[i]
		var sp: Vector2 = stg["pos"]
		var hit := Button.new()
		hit.position = sp - Vector2(68.0, 62.0)
		hit.size = Vector2(136.0, 122.0)
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_sb := StyleBoxEmpty.new()
		hit.add_theme_stylebox_override("normal", empty_sb)
		hit.add_theme_stylebox_override("hover", empty_sb)
		hit.add_theme_stylebox_override("pressed", empty_sb)
		hit.add_theme_stylebox_override("focus", empty_sb)
		var stage_idx := i
		hit.pressed.connect(func() -> void:
			_select_stage(stage_idx)
		)
		add_child(hit)
		_stage_hit_btns.append(hit)

	# 3) Carved Parchment Stage Info & Squad Power Panel (y: 512..710)
	var deck := Panel.new()
	deck.position = Vector2(16, 512)
	deck.size = Vector2(508, 198)
	deck.add_theme_stylebox_override("panel", BunnyUI.make_parchment_panel(14, true))
	add_child(deck)
	BunnyUI.add_corner_rivets(deck, BunnyUI.GOLD_BRIGHT, 7.0, 5.0)

	_stage_title_lbl = BunnyUI.make_label("★ 1-1 晨曦草地", 19, BunnyUI.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_stage_title_lbl.position = Vector2(18, 10)
	_stage_title_lbl.size = Vector2(210, 26)
	deck.add_child(_stage_title_lbl)

	_stage_tag_panel = Panel.new()
	_stage_tag_panel.position = Vector2(214, 10)
	_stage_tag_panel.size = Vector2(78, 24)
	_stage_tag_panel.add_theme_stylebox_override("panel", BunnyUI.make_pill(BunnyUI.EMERALD, BunnyUI.INK, 10))
	deck.add_child(_stage_tag_panel)

	_stage_tag_lbl = BunnyUI.make_label("推荐", 12, Color("#fffef8"), HORIZONTAL_ALIGNMENT_CENTER, 2, BunnyUI.INK)
	_stage_tag_lbl.position = Vector2(2, 2)
	_stage_tag_lbl.size = Vector2(74, 18)
	_stage_tag_panel.add_child(_stage_tag_lbl)

	_stage_power_lbl = BunnyUI.make_label("战力 120 / 推荐 100", 13, Color("#347a27"), HORIZONTAL_ALIGNMENT_RIGHT)
	_stage_power_lbl.position = Vector2(296, 13)
	_stage_power_lbl.size = Vector2(194, 22)
	deck.add_child(_stage_power_lbl)

	# Stage Loot & Boss Preview Inset Well (y: 40..94)
	var preview_well := Panel.new()
	preview_well.position = Vector2(16, 40)
	preview_well.size = Vector2(476, 54)
	preview_well.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(Color("#f7ebd0"), Color("#c7a670"), 9))
	deck.add_child(preview_well)

	_stage_detail_lbl = BunnyUI.make_label("", 13, BunnyUI.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	_stage_detail_lbl.position = Vector2(10, 5)
	_stage_detail_lbl.size = Vector2(456, 44)
	_stage_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	preview_well.add_child(_stage_detail_lbl)

	# 3x2 Inset Power Stat Wells (y: 102..186)
	_stats_labels.clear()
	for i in range(6):
		var col_i := i % 3
		var row_i := i / 3
		var well := Panel.new()
		well.position = Vector2(16 + col_i * 161, 102 + row_i * 42)
		well.size = Vector2(154, 36)
		well.add_theme_stylebox_override("panel", BunnyUI.make_inset_well(BunnyUI.PARCHMENT_DEEP, Color("#c7a875"), 8))
		deck.add_child(well)

		var slbl := BunnyUI.make_label("", 13, BunnyUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
		slbl.position = Vector2(4, 8)
		slbl.size = Vector2(146, 20)
		well.add_child(slbl)
		_stats_labels.append(slbl)

	# 4) Primary Big Emerald 3D Pixel Battle CTA (y: 720..794)
	_btn_start = BunnyUI.make_button("▶ 出发! 20秒晨曦草地爽刷", BunnyUI.EMERALD, BunnyUI.EMERALD_HI, 23, Color("#fffef8"), true)
	_btn_start.position = Vector2(18, 720)
	_btn_start.size = Vector2(504, 72)
	_btn_start.clip_contents = true
	_btn_start.pressed.connect(func() -> void:
		AudioManager.play_click()
		BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/power-star", _btn_start.position + _btn_start.size * 0.5, 2.8, "gold", 1.3)
		request_battle.emit()
	)
	add_child(_btn_start)

	# Subtle animated golden sheen sweeping across primary CTA button!
	_cta_sheen = ColorRect.new()
	_cta_sheen.position = Vector2(-60, 0)
	_cta_sheen.size = Vector2(44, 72)
	_cta_sheen.color = Color(1.0, 0.99, 0.85, 0.22)
	_cta_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_start.add_child(_cta_sheen)

	# 5) Quick-Access Dual Action Row: Packs & Constellation Shortcuts (y: 802..858)
	_btn_packs = BunnyUI.make_button("◆ 撕卡抽新伙伴", BunnyUI.GOLD, Color("#f7be45"), 16, Color("#fffef8"), true)
	_btn_packs.position = Vector2(18, 802)
	_btn_packs.size = Vector2(246, 56)
	_btn_packs.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_packs.emit()
	)
	add_child(_btn_packs)

	_btn_talents = BunnyUI.make_button("★ 点亮晨曦星盘", BunnyUI.SKY, BunnyUI.SKY_HI, 16, Color("#fffef8"), true)
	_btn_talents.position = Vector2(276, 802)
	_btn_talents.size = Vector2(246, 56)
	_btn_talents.pressed.connect(func() -> void:
		AudioManager.play_click()
		request_talents.emit()
	)
	add_child(_btn_talents)

func _compute_squad_power() -> int:
	var unlocked := GameState.get_unlocked_heroes()
	var st := GameState.compute_stats()
	var total_stars := 0
	for hid in unlocked:
		var prog: Dictionary = GameState.save_data["heroes"][hid]
		total_stars += int(prog["stars"])
	var base := float(unlocked.size() * 45 + total_stars * 28)
	var mult := float(st["damage_mult"]) * float(st["attack_speed_mult"]) * (1.0 + float(st["crit_chance"]) * 0.65)
	return int(roundf(base * mult))

func _select_stage(idx: int) -> void:
	var clamped := clampi(idx, 0, STAGES.size() - 1)
	if clamped == _selected_stage:
		return
	_selected_stage = clamped
	GameState.selected_stage_idx = clamped
	_stage_flash_t = 0.55
	AudioManager.play_click()
	var stg: Dictionary = STAGES[clamped]
	var sp: Vector2 = stg["pos"]
	var pal: String = String(stg["fx_pal"])
	BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/power-star", sp + Vector2(0.0, -14.0), 2.3, pal, 1.25, "stage_star")
	BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/collect-burst", sp + Vector2(0.0, 2.0), 2.0, "gold", 1.35, "stage_burst")
	# Immediately trigger a lively celebratory flourish from lead hero on vanguard island!
	_trigger_hero_drill(0)
	_refresh()

func _trigger_hero_drill(specific_idx: int = -1) -> void:
	var unlocked := GameState.get_unlocked_heroes()
	if unlocked.is_empty():
		return
	if specific_idx >= 0 and specific_idx < unlocked.size():
		_drill_hero_idx = specific_idx
	else:
		_drill_hero_idx = randi() % unlocked.size()
	_drill_timer = 0.68
	_drill_fx_fired = false

func _gui_input(event: InputEvent) -> void:
	# Allow tapping directly on heroes standing on the vanguard island for instant playful interaction!
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		for entry in _last_hero_rects:
			var r: Rect2 = entry["rect"]
			if r.has_point(pos):
				if _drill_timer > 0.12:
					accept_event()
					return
				var idx: int = int(entry["idx"])
				AudioManager.play_click()
				_trigger_hero_drill(idx)
				BunnyUI.spawn_pixelfx(_vfx_layer, "pickups/collect-burst", r.get_center() + Vector2(0.0, -6.0), 2.0, "gold", 1.35, "hero_tap")
				accept_event()
				return

func _refresh() -> void:
	if not is_node_ready():
		return
	var unlocked := GameState.get_unlocked_heroes()
	var st := GameState.compute_stats()
	var dur := int(roundf(float(st["run_duration"])))
	var best_g := int(GameState.save_data.get("best_run_gold", 0))
	var packs := int(GameState.save_data.get("packs_opened", 0))
	var power := _compute_squad_power()

	var stg: Dictionary = STAGES[_selected_stage]
	var rec_p: int = int(stg["rec_power"])
	var tag_col: Color = stg["tag_col"]

	_squad_badge_lbl.text = "出战 %d / %d 伙伴" % [unlocked.size(), GameState.HERO_ORDER.size()]
	_stage_title_lbl.text = "★ %s %s" % [String(stg["code"]), String(stg["name"])]
	_stage_tag_lbl.text = String(stg["tag"])
	_stage_tag_panel.add_theme_stylebox_override("panel", BunnyUI.make_pill(tag_col, BunnyUI.INK, 10))

	if power >= rec_p:
		_stage_power_lbl.text = "战力 %d · 推荐 %d (稳!)" % [power, rec_p]
		_stage_power_lbl.add_theme_color_override("font_color", Color("#2d7a22"))
	else:
		_stage_power_lbl.text = "战力 %d / 推荐 %d" % [power, rec_p]
		_stage_power_lbl.add_theme_color_override("font_color", Color("#b86214"))

	_stage_detail_lbl.text = "掉落预览: %s\n首领预告: %s" % [String(stg["loot"]), String(stg["boss"])]

	_stats_labels[0].text = "时长 %d秒" % dur
	_stats_labels[1].text = "伤害 %.2fx" % float(st["damage_mult"])
	_stats_labels[2].text = "攻速 %.2fx" % float(st["attack_speed_mult"])
	_stats_labels[3].text = "暴击 %d%%" % int(roundf(float(st["crit_chance"]) * 100.0))
	_stats_labels[4].text = "最高 %dG" % best_g
	_stats_labels[5].text = "拆包 %d次" % packs

	_btn_start.text = "▶ 出发! %d秒%s" % [dur, String(stg["cta_verb"])]

	var afford_pack := GameState.can_afford_any_pack()
	var afford_tal := GameState.can_afford_any_talent()
	_btn_packs.text = "◆ 金币够啦! 撕卡包" if afford_pack else "◆ 卡包屋 & 保底"
	_btn_talents.text = "★ 魔晶够啦! 点星盘" if afford_tal else "★ 25星晨曦星图"

	var p_bg := BunnyUI.GOLD if afford_pack else BunnyUI.WOOD_LIGHT
	var p_hv := Color("#f7be45") if afford_pack else Color("#bd8758")
	var p_n := BunnyUI.make_panel_box(p_bg, BunnyUI.INK, 3, 6, 11, true)
	var p_h := BunnyUI.make_panel_box(p_hv, BunnyUI.INK, 3, 6, 11, true)
	var p_p := BunnyUI.make_panel_box(p_bg.darkened(0.08), BunnyUI.INK, 3, 3, 11, false)
	_btn_packs.add_theme_stylebox_override("normal", p_n)
	_btn_packs.add_theme_stylebox_override("hover", p_h)
	_btn_packs.add_theme_stylebox_override("pressed", p_p)
	_btn_packs.add_theme_stylebox_override("focus", p_n)

	var t_bg := BunnyUI.BERRY if afford_tal else BunnyUI.SKY
	var t_hv := BunnyUI.BERRY_HI if afford_tal else BunnyUI.SKY_HI
	var t_n := BunnyUI.make_panel_box(t_bg, BunnyUI.INK, 3, 6, 11, true)
	var t_h := BunnyUI.make_panel_box(t_hv, BunnyUI.INK, 3, 6, 11, true)
	var t_p := BunnyUI.make_panel_box(t_bg.darkened(0.08), BunnyUI.INK, 3, 3, 11, false)
	_btn_talents.add_theme_stylebox_override("normal", t_n)
	_btn_talents.add_theme_stylebox_override("hover", t_h)
	_btn_talents.add_theme_stylebox_override("pressed", t_p)
	_btn_talents.add_theme_stylebox_override("focus", t_n)

func _process(delta: float) -> void:
	_time += delta
	if _stage_flash_t > 0.0:
		_stage_flash_t = maxf(0.0, _stage_flash_t - delta)

	# Move parallax pixel clouds gently across the sky
	for c in _clouds:
		var cx := float(c["x"]) + float(c["spd"]) * delta
		if cx > VIEW_W + 90.0:
			cx = -90.0
		c["x"] = cx

	# Floating golden sunlit motes
	for m in _motes:
		var mp: Vector2 = m["pos"]
		mp.y -= float(m["spd"]) * delta
		mp.x += sin(_time * 1.4 + float(m["phase"])) * 14.0 * delta
		if mp.y < 100.0:
			mp.y = 496.0
		m["pos"] = mp

	# Periodic lively vanguard hero weapon drill + pixelfx!
	if _drill_timer > 0.0:
		_drill_timer -= delta
		if not _drill_fx_fired and _drill_timer <= 0.42:
			_drill_fx_fired = true
			_fire_drill_pixelfx()
		if _drill_timer <= 0.0:
			_drill_hero_idx = -1
	else:
		_drill_cd -= delta
		if _drill_cd <= 0.0:
			_drill_cd = randf_range(2.2, 3.4)
			_trigger_hero_drill(-1)

	# Subtle animated golden sheen sweep across primary emerald Play CTA
	if _cta_sheen != null:
		var sweep := fposmod(_time * 0.55, 1.8)
		if sweep < 1.0:
			_cta_sheen.visible = true
			_cta_sheen.position.x = -56.0 + sweep * 600.0
		else:
			_cta_sheen.visible = false

	# Gentle breathing highlight pulse on affordable shortcut buttons
	var pulse := 1.0 + sin(_time * 4.5) * 0.05
	if _btn_packs != null:
		_btn_packs.modulate = Color(pulse, pulse, 1.0, 1.0) if GameState.can_afford_any_pack() else Color.WHITE
	if _btn_talents != null:
		_btn_talents.modulate = Color(pulse, 1.0, pulse, 1.0) if GameState.can_afford_any_talent() else Color.WHITE

	queue_redraw()

func _fire_drill_pixelfx() -> void:
	var unlocked := GameState.get_unlocked_heroes()
	if _drill_hero_idx < 0 or _drill_hero_idx >= unlocked.size():
		return
	var hid: String = unlocked[_drill_hero_idx]
	var pos := _get_vanguard_hero_pos(_drill_hero_idx, unlocked.size())
	var fx_info: Dictionary = HERO_SHOWCASE_FX.get(hid, { "fx": "pickups/power-star", "pal": "gold", "scale": 2.3 })
	BunnyUI.spawn_pixelfx(
		_vfx_layer,
		String(fx_info["fx"]),
		pos + Vector2(18.0, -10.0),
		float(fx_info["scale"]),
		String(fx_info["pal"]),
		1.15
	)

func _get_vanguard_hero_pos(i: int, cnt: int) -> Vector2:
	# Arrange 1..6 heroes cleanly across the foreground floating vanguard pixel island!
	if cnt <= 3:
		var spacing := 118.0
		var hx := VIEW_W * 0.5 + (float(i) - float(cnt - 1) * 0.5) * spacing
		return Vector2(hx, 424.0)
	else:
		var row := 0 if i < 3 else 1
		var row_cnt := 3 if row == 0 else (cnt - 3)
		var col := i if row == 0 else (i - 3)
		var spacing := 112.0 if row == 0 else 118.0
		var hx := VIEW_W * 0.5 + (float(col) - float(row_cnt - 1) * 0.5) * spacing
		var hy := 396.0 if row == 0 else 440.0
		return Vector2(hx, hy)

func _snap3(v: float) -> float:
	return floorf(v / 3.0) * 3.0

func _draw_prop(slot_rect: Rect2, dst_rect: Rect2, modulate: Color = Color.WHITE) -> void:
	if _props_tex != null:
		var snapped := Rect2(_snap3(dst_rect.position.x), _snap3(dst_rect.position.y), dst_rect.size.x, dst_rect.size.y)
		draw_texture_rect_region(_props_tex, snapped, slot_rect, modulate)

func _draw_pixel_shadow(cx: float, cy: float, w: float, col: Color) -> void:
	# Crisp 3-tier stepped pixel shadow (zero smooth vector ellipses!)
	var sx := _snap3(cx)
	var sy := _snap3(cy)
	var sw := _snap3(w)
	draw_rect(Rect2(sx - sw * 0.5 + 6.0, sy - 6.0, maxf(6.0, sw - 12.0), 3.0), col)
	draw_rect(Rect2(sx - sw * 0.5, sy - 3.0, sw, 6.0), col)
	draw_rect(Rect2(sx - sw * 0.5 + 6.0, sy + 3.0, maxf(6.0, sw - 12.0), 3.0), col)

func _draw_pixel_beacon_ring(center: Vector2, rx: float, ry: float, fill_col: Color, rim_col: Color) -> void:
	# Crisp stepped pixel oval ring on 3px grid (World Flipper selected stage aura!)
	var cx := _snap3(center.x)
	var cy := _snap3(center.y)
	var rows := int(ry / 3.0)
	for r in range(-rows, rows + 1):
		var yn := float(r) / maxf(1.0, float(rows))
		var half_w := _snap3(rx * sqrt(maxf(0.0, 1.0 - yn * yn)))
		if half_w < 6.0:
			continue
		var y := cy + float(r) * 3.0
		draw_rect(Rect2(cx - half_w, y, half_w * 2.0, 3.0), fill_col)
		if abs(r) == rows:
			draw_rect(Rect2(cx - half_w, y, half_w * 2.0, 3.0), rim_col)
		else:
			draw_rect(Rect2(cx - half_w, y, 6.0, 3.0), rim_col)
			draw_rect(Rect2(cx + half_w - 6.0, y, 6.0, 3.0), rim_col)

func _draw_glowing_air_route(p0: Vector2, p1: Vector2, ctrl: Vector2, active: bool) -> void:
	# Winding World Flipper stepped pixel star-bead air-route (zero smooth circles!)
	var steps := 13
	for s in range(1, steps):
		var t := float(s) / float(steps)
		var omt := 1.0 - t
		var pt := omt * omt * p0 + 2.0 * omt * t * ctrl + t * t * p1
		var px := _snap3(pt.x)
		var py := _snap3(pt.y)
		var glow_col := Color(1.0, 0.90, 0.45, 0.42 if active else 0.22)
		var core_col := Color("#fff8d6") if active else Color(0.95, 0.97, 1.0, 0.78)
		draw_rect(Rect2(px - 3.0, py - 3.0, 9.0, 9.0), glow_col)
		draw_rect(Rect2(px, py, 3.0, 3.0), core_col)

	# Traveling 3x3 pixel diamond star spark along the route!
	var travel_t := fposmod(_time * 0.42, 1.0)
	var omt2 := 1.0 - travel_t
	var spark := omt2 * omt2 * p0 + 2.0 * omt2 * travel_t * ctrl + travel_t * travel_t * p1
	var sx := _snap3(spark.x)
	var sy := _snap3(spark.y)
	draw_rect(Rect2(sx - 6.0, sy, 15.0, 3.0), Color("#ffe46b"))
	draw_rect(Rect2(sx, sy - 6.0, 3.0, 15.0), Color("#ffe46b"))
	draw_rect(Rect2(sx - 3.0, sy - 3.0, 9.0, 9.0), Color("#fff4b0"))
	draw_rect(Rect2(sx, sy, 3.0, 3.0), Color("#ffffff"))

func _draw() -> void:
	var font := ThemeDB.fallback_font

	# ==========================================================================
	# 1. PURE STEPPED PIXEL-ART SUNLIT SKY (y: 0..504) + PIXEL PARCHMENT DECK BASE
	# ==========================================================================
	var sky_bands: Array[Color] = [
		Color("#429ee6"),
		Color("#5bb6f0"),
		Color("#7ccbf8"),
		Color("#a4dffc"),
		Color("#cdefff"),
		Color("#e8f7f2"),
		Color("#fff2d4"),
	]
	var band_h := 72.0
	for b in range(sky_bands.size()):
		draw_rect(Rect2(0.0, float(b) * band_h, VIEW_W, band_h + 3.0), sky_bands[b])
		# Crisp 3px pixel checkerboard dither seam between sky bands!
		if b + 1 < sky_bands.size():
			var seam_y := float(b + 1) * band_h - 3.0
			for dx in range(0, int(VIEW_W), 12):
				draw_rect(Rect2(float(dx), seam_y, 6.0, 3.0), sky_bands[b + 1])

	# Lower cozy parchment background behind UI deck with crisp pixel-wood divider
	draw_rect(Rect2(0.0, 504.0, VIEW_W, VIEW_H - 504.0), Color("#f2e3c2"))
	draw_rect(Rect2(0.0, 498.0, VIEW_W, 9.0), BunnyUI.INK)
	draw_rect(Rect2(0.0, 501.0, VIEW_W, 3.0), BunnyUI.GOLD_BRIGHT)

	# Distant Parallax Floating Islets (from hub_props.png bottom-right)
	var isle_a_y := _snap3(154.0 + sin(_time * 1.1) * 4.5)
	var isle_b_y := _snap3(148.0 + sin(_time * 0.9 + 2.1) * 4.0)
	_draw_prop(Rect2(256, 192, 128, 64), Rect2(24.0, isle_a_y, 108.0, 54.0), Color(1, 1, 1, 0.90))
	_draw_prop(Rect2(384, 192, 128, 64), Rect2(414.0, isle_b_y, 96.0, 48.0), Color(1, 1, 1, 0.90))

	# Slowly Drifting Pixel Clouds (from hub_props.png bottom-left)
	for c in _clouds:
		var slot: int = int(c["slot"])
		var sc: float = float(c["scale"])
		var cw := _snap3(114.0 * sc)
		var ch := _snap3(57.0 * sc)
		var cx := float(c["x"]) - cw * 0.5
		var cy := float(c["y"])
		_draw_prop(Rect2(float(slot) * 128.0, 192.0, 128.0, 64.0), Rect2(cx, cy, cw, ch), Color(1.0, 1.0, 1.0, float(c["alpha"])))

	# ==========================================================================
	# 2. WORLD FLIPPER WINDING PIXEL AIR-ROUTE & 3 FLOATING STAGE ISLANDS
	# ==========================================================================
	var p0: Vector2 = STAGES[0]["pos"]
	var p1: Vector2 = STAGES[1]["pos"]
	var p2: Vector2 = STAGES[2]["pos"]
	_draw_glowing_air_route(p0 + Vector2(22.0, -14.0), p1 + Vector2(-24.0, 6.0), Vector2(170.0, 212.0), _selected_stage >= 0)
	_draw_glowing_air_route(p1 + Vector2(24.0, 6.0), p2 + Vector2(-22.0, -14.0), Vector2(374.0, 208.0), _selected_stage >= 1)

	for i in range(STAGES.size()):
		var stg: Dictionary = STAGES[i]
		var sp: Vector2 = stg["pos"]
		var is_sel: bool = (i == _selected_stage)
		var bob := _snap3(sin(_time * 1.9 + float(i) * 1.7) * (6.0 if is_sel else 3.0))
		var sc := 1.125 if is_sel else 0.9375
		var isz := _snap3(114.0 * sc)
		var center := sp + Vector2(0.0, bob)

		# Selected island crisp stepped pixel golden beacon ring!
		if is_sel:
			var pulse_r := 57.0 + _snap3(sin(_time * 4.2) * 3.0)
			_draw_pixel_beacon_ring(
				center + Vector2(0.0, -6.0),
				pulse_r,
				27.0,
				Color(1.0, 0.90, 0.42, 0.28 + _stage_flash_t * 0.30),
				Color("#ffe478")
			)

		# Floating Pixel Island Sprite (slots 0, 1, 2 on top row of hub_props.png)
		var islot: int = int(stg["island_slot"])
		_draw_prop(
			Rect2(float(islot) * 128.0, 0.0, 128.0, 128.0),
			Rect2(center.x - isz * 0.5, center.y - isz * 0.5, isz, isz)
		)

		# Island Signature Mini-Props (Tree/Crystal + Flag!)
		if i == 0:
			_draw_prop(Rect2(448, 128, 64, 64), Rect2(center.x - 42.0 * sc, center.y - 52.0 * sc, 36.0 * sc, 36.0 * sc))
			_draw_prop(Rect2(0, 128, 64, 64), Rect2(center.x + 8.0 * sc, center.y - 50.0 * sc, 33.0 * sc, 33.0 * sc))
		elif i == 1:
			_draw_prop(Rect2(384, 128, 64, 64), Rect2(center.x - 36.0 * sc, center.y - 46.0 * sc, 33.0 * sc, 33.0 * sc))
			_draw_prop(Rect2(0, 128, 64, 64), Rect2(center.x + 8.0 * sc, center.y - 50.0 * sc, 33.0 * sc, 33.0 * sc))
		else:
			_draw_prop(Rect2(64, 128, 64, 64), Rect2(center.x - 18.0 * sc, center.y - 56.0 * sc, 39.0 * sc, 39.0 * sc))

		# Floating Bouncing Pixel Gold Star Cursor over Selected Stage!
		if is_sel:
			var star_y := _snap3(center.y - 78.0 + sin(_time * 5.2) * 4.5)
			_draw_prop(Rect2(320, 128, 64, 64), Rect2(center.x - 15.0, star_y, 33.0, 33.0))

		# Crisp Stepped Pixel Stage Plaque under each floating island
		var pill_w := 120.0 if is_sel else 108.0
		var pill_h := 24.0
		var pr := Rect2(_snap3(center.x - pill_w * 0.5), _snap3(center.y + 36.0 * sc), pill_w, pill_h)
		var pill_bg := Color("#fff3bd") if is_sel else Color("#fff8e6")
		var pill_border: Color = BunnyUI.GOLD_DEEP if is_sel else BunnyUI.INK
		draw_rect(Rect2(pr.position + Vector2(0, 3), pr.size), Color(0.17, 0.09, 0.07, 0.45))
		draw_rect(Rect2(pr.position - Vector2(3, 0), pr.size + Vector2(6, 0)), pill_border)
		draw_rect(Rect2(pr.position - Vector2(0, 3), pr.size + Vector2(0, 6)), pill_border)
		draw_rect(pr, pill_bg)
		draw_rect(Rect2(pr.position, Vector2(pr.size.x, 3.0)), Color("#ffffff"))
		var stage_lbl := "%s %s" % [String(stg["code"]), String(stg["name"])]
		draw_string(font, Vector2(pr.position.x, pr.position.y + 17.0), stage_lbl, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 12, BunnyUI.INK)

	# ==========================================================================
	# 3. FOREGROUND 100% PIXEL-ART FLOATING VANGUARD ISLAND SPRITE (y: 330..522)
	#    Swaps seamlessly across all 3 hand-pixeled island themes (Meadow / Dewdrop / Throne)!
	# ==========================================================================
	var plat_bob := _snap3(sin(_time * 1.4) * 3.0)
	if _vanguard_island_tex != null:
		var island_src := Rect2(0.0, float(_selected_stage) * 192.0, 540.0, 192.0)
		var island_dst := Rect2(0.0, 324.0 + plat_bob, 540.0, 192.0)
		draw_texture_rect_region(_vanguard_island_tex, island_dst, island_src)

	# Swaying 3px pixel blossoms on foreground turf
	for fl in _flowers:
		var fx: float = _snap3(float(fl["x"]))
		var fy: float = _snap3(float(fl["y"]) + plat_bob)
		var sw := 3.0 if sin(_time * 2.4 + float(fl["phase"])) > 0.25 else 0.0
		draw_rect(Rect2(fx + sw - 3.0, fy, 9.0, 3.0), Color(fl["col"]))
		draw_rect(Rect2(fx + sw, fy - 3.0, 3.0, 9.0), Color(fl["col"]))
		draw_rect(Rect2(fx + sw, fy, 3.0, 3.0), Color("#f2b830"))

	# Cozy Village Windmill Cottage (left edge of vanguard deck)
	var wm_pos := Vector2(18.0, _snap3(354.0 + plat_bob))
	_draw_prop(Rect2(384, 0, 128, 128), Rect2(wm_pos.x, wm_pos.y, 75.0, 75.0))
	var sail_hub := wm_pos + Vector2(37.5, 27.0)
	draw_set_transform(sail_hub, _time * 0.95, Vector2.ONE)
	draw_texture_rect_region(_props_tex, Rect2(-24.0, -24.0, 48.0, 48.0), Rect2(256, 128, 64, 64))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Cozy Meadow Signpost & Glowing Street Lantern (right edge of vanguard deck)
	_draw_prop(Rect2(128, 128, 64, 64), Rect2(441.0, 375.0 + plat_bob, 45.0, 45.0))
	_draw_prop(Rect2(192, 128, 64, 64), Rect2(465.0, 354.0 + plat_bob, 45.0, 45.0))
	# Crisp pixel diamond halo around street lantern
	var lant_glow := 0.28 + sin(_time * 3.8) * 0.08
	var lx := 489.0
	var ly := _snap3(372.0 + plat_bob)
	draw_rect(Rect2(lx - 9.0, ly - 3.0, 21.0, 9.0), Color(1.0, 0.90, 0.45, lant_glow))
	draw_rect(Rect2(lx - 3.0, ly - 9.0, 9.0, 21.0), Color(1.0, 0.90, 0.45, lant_glow))

	# ==========================================================================
	# 4. LIVELY 32x32 PIXEL HERO SQUAD ON VANGUARD ISLAND (3x Integer Scale!)
	# ==========================================================================
	var unlocked := GameState.get_unlocked_heroes()
	var cnt := unlocked.size()
	_last_hero_rects.clear()

	for i in range(cnt):
		var hid: String = unlocked[i]
		var hdef: Dictionary = GameState.HERO_DEFS[hid]
		var prog: Dictionary = GameState.save_data["heroes"][hid]
		var stars := int(prog["stars"])
		var base_pos := _get_vanguard_hero_pos(i, cnt) + Vector2(0.0, plat_bob)

		var sway_x := _snap3(sin(_time * 1.15 + float(i) * 1.9) * 6.0)
		var hx := _snap3(base_pos.x + sway_x)
		var hy := _snap3(base_pos.y)

		var anim_row := 0
		var hop_y := 0.0

		if i == _drill_hero_idx and _drill_timer > 0.0:
			if _drill_timer > 0.42:
				anim_row = 4
				hop_y = -3.0
			else:
				anim_row = 5
				hop_y = _snap3(-9.0 * sin((_drill_timer / 0.42) * PI))
		else:
			var cycle := fposmod(_time + float(i) * 1.07, 4.2)
			if cycle > 3.55 and cycle < 3.85:
				anim_row = 1
				hop_y = 0.0
			elif cycle > 1.50 and cycle < 1.74:
				anim_row = 2
				hop_y = -6.0
			elif cycle >= 1.74 and cycle < 1.90:
				anim_row = 3
				hop_y = 0.0

		# Stepped pixel ground shadow (zero smooth vector ellipses!)
		var shad_w := 54.0 - maxf(0.0, -hop_y) * 1.5
		_draw_pixel_shadow(hx, hy + 36.0, shad_w, Color(0.15, 0.24, 0.12, 0.36))

		# Exact 3x integer pixel scale (96x96 = 32x32 * 3, ZERO mixels!)
		var spr_sz := 96.0
		var src := Rect2(float(hdef["idx"]) * HERO_SRC_SIZE, float(anim_row) * HERO_SRC_SIZE, HERO_SRC_SIZE, HERO_SRC_SIZE)
		var dst := Rect2(hx - spr_sz * 0.5, hy - spr_sz * 0.5 + hop_y, spr_sz, spr_sz)
		draw_texture_rect_region(_heroes_tex, dst, src)
		_last_hero_rects.append({ "idx": i, "rect": dst })

		# Crisp pixel plaque name + star tag under hero
		var pw := 90.0
		var ph := 18.0
		var pill := Rect2(_snap3(hx - pw * 0.5), _snap3(hy + 33.0), pw, ph)
		draw_rect(Rect2(pill.position - Vector2(3, 0), pill.size + Vector2(6, 0)), BunnyUI.INK)
		draw_rect(Rect2(pill.position - Vector2(0, 3), pill.size + Vector2(0, 6)), BunnyUI.INK)
		draw_rect(pill, Color("#fff8e6"))
		var short_name := String(hdef["name"]).substr(0, 4)
		var lbl := "%s %d★" % [short_name, stars]
		draw_string(font, Vector2(pill.position.x, pill.position.y + 14.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, pw, 12, BunnyUI.INK)

	# ==========================================================================
	# 5. FLUTTERING PIXEL BUTTERFLIES & FLOATING SUNLIT MOTES (3px Pixel Grid)
	# ==========================================================================
	var bcols: Array[Color] = [Color("#fff380"), Color("#ffb3d9"), Color("#a6e8ff")]
	for bi in range(3):
		var bt := _time * (0.72 + float(bi) * 0.16) + float(bi) * 2.2
		var bx := _snap3(64.0 + fposmod(bt * 42.0, 412.0))
		var by := _snap3(196.0 + float(bi) * 76.0 + sin(bt * 3.6) * 16.0)
		var wing := 6.0 if sin(_time * 16.0 + float(bi) * 2.0) > 0.0 else 3.0
		var bcol: Color = bcols[bi]
		draw_rect(Rect2(bx - wing, by - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bx + 3.0, by - 3.0, wing, 6.0), bcol)
		draw_rect(Rect2(bx, by - 3.0, 3.0, 6.0), BunnyUI.INK)

	for m in _motes:
		var mp: Vector2 = m["pos"]
		draw_rect(Rect2(_snap3(mp.x), _snap3(mp.y), 3.0, 3.0), Color(1.0, 0.98, 0.78, 0.76))
