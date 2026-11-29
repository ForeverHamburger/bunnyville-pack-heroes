class_name TalentTree
extends Control

## Complete HD (540x960) Draggable 19-Node "Dawn Starlight" Constellation Talent Tree!

const VIEW_W := 540.0
const VIEW_H := 960.0
const MAP_RECT := Rect2(14.0, 98.0, 512.0, 540.0)
const NODE_RADIUS := 30.0

var _pan: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _pan_start: Vector2 = Vector2.ZERO
var _selected_id: String = "core_spark"
var _time: float = 0.0

var _bg_stars: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []

var _map_canvas: Control
var _lbl_title: Label
var _lbl_lv: Label
var _lbl_next: Label
var _lbl_cur: Label
var _lbl_req: Label
var _btn_upgrade: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed_stars()
	_build_ui()
	GameState.state_changed.connect(_refresh_inspector)
	_refresh_inspector()

func _seed_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in range(72):
		_bg_stars.append({
			"pos": Vector2(rng.randf_range(0.0, MAP_RECT.size.x), rng.randf_range(0.0, MAP_RECT.size.y)),
			"sz": rng.randf_range(1.5, 3.2),
			"phase": rng.randf() * TAU,
			"parallax": rng.randf_range(0.15, 0.45),
		})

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

func _make_button(txt: String, bg: Color, hover_bg: Color, size: int = 19, col: Color = Color("#fffef8")) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	b.add_theme_color_override("font_disabled_color", Color("#8a7968"))
	var n := _make_style(bg, Color("#3d261c"), 3, 10, 12, 8)
	var h := _make_style(hover_bg, Color("#3d261c"), 3, 10, 12, 8)
	var d := _make_style(Color("#d9ccb8"), Color("#8a7968"), 3, 10, 12, 8)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", d)
	return b

func _build_ui() -> void:
	# Clipped star-map frame
	var frame := Panel.new()
	frame.position = MAP_RECT.position
	frame.size = MAP_RECT.size
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", _make_style(Color("#1c2541"), Color("#3d261c"), 4, 16, 0, 0))
	add_child(frame)

	_map_canvas = Control.new()
	_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_draw_map)
	_map_canvas.gui_input.connect(_on_map_input)
	frame.add_child(_map_canvas)

	# Floating header pill inside map
	var badge := Panel.new()
	badge.position = Vector2(12, 10)
	badge.size = Vector2(268, 36)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.15, 0.28, 0.85), Color("#6379a8"), 2, 10, 0, 0))
	frame.add_child(badge)

	var b_lbl := _make_label("★ 晨曦星图 · 拖动浏览 19 星辰", 14, Color("#fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	b_lbl.position = Vector2(6, 7)
	b_lbl.size = Vector2(256, 22)
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(b_lbl)

	# Recenter button
	var recenter := _make_button("回中心", Color("#374b78"), Color("#4b6399"), 14, Color("#fffef8"))
	recenter.position = Vector2(414, 10)
	recenter.size = Vector2(86, 36)
	recenter.pressed.connect(func() -> void:
		AudioManager.play_click()
		_pan = Vector2.ZERO
		_map_canvas.queue_redraw()
	)
	frame.add_child(recenter)

	# Bottom Inspector Parchment Card (y: 646..864)
	var insp := Panel.new()
	insp.position = Vector2(14, 646)
	insp.size = Vector2(512, 218)
	insp.add_theme_stylebox_override("panel", _make_style(Color("#fff9ea"), Color("#3d261c"), 4, 16, 0, 0))
	add_child(insp)

	_lbl_title = _make_label("❖ 晨曦星核", 22, Color("#3d261c"))
	_lbl_title.position = Vector2(18, 12)
	_lbl_title.size = Vector2(330, 30)
	insp.add_child(_lbl_title)

	_lbl_lv = _make_label("Lv.0 / 3", 18, Color("#c97600"), HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_lv.position = Vector2(360, 14)
	_lbl_lv.size = Vector2(134, 28)
	insp.add_child(_lbl_lv)

	_lbl_next = _make_label("", 16, Color("#2f7a38"))
	_lbl_next.position = Vector2(18, 48)
	_lbl_next.size = Vector2(476, 44)
	_lbl_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp.add_child(_lbl_next)

	_lbl_cur = _make_label("", 14, Color("#6e4c36"))
	_lbl_cur.position = Vector2(18, 94)
	_lbl_cur.size = Vector2(476, 26)
	insp.add_child(_lbl_cur)

	_lbl_req = _make_label("", 13, Color("#b04a4a"))
	_lbl_req.position = Vector2(18, 122)
	_lbl_req.size = Vector2(476, 22)
	insp.add_child(_lbl_req)

	_btn_upgrade = _make_button("★ 点亮星辰 (3 魔晶)", Color("#2e95d6"), Color("#42a9eb"), 20, Color("#fffef8"))
	_btn_upgrade.position = Vector2(18, 150)
	_btn_upgrade.size = Vector2(476, 54)
	_btn_upgrade.pressed.connect(_on_upgrade_pressed)
	insp.add_child(_btn_upgrade)

func _node_screen_pos(t: Dictionary) -> Vector2:
	return MAP_RECT.size * 0.5 + _pan + Vector2(float(t["x"]), float(t["y"]))

func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_drag_moved = false
			_drag_start = event.position
			_pan_start = _pan
		else:
			if _dragging and not _drag_moved:
				_try_select_node(event.position)
			_dragging = false
	elif event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_drag_moved = false
			_drag_start = event.position
			_pan_start = _pan
		else:
			if _dragging and not _drag_moved:
				_try_select_node(event.position)
			_dragging = false
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _dragging:
		var delta: Vector2 = event.position - _drag_start
		if delta.length() > 7.0:
			_drag_moved = true
		_pan = Vector2(
			clampf(_pan_start.x + delta.x, -420.0, 420.0),
			clampf(_pan_start.y + delta.y, -280.0, 280.0)
		)
		_map_canvas.queue_redraw()

func _try_select_node(local_pos: Vector2) -> void:
	for t in GameState.TALENT_DEFS:
		var p := _node_screen_pos(t)
		if local_pos.distance_to(p) <= NODE_RADIUS + 10.0:
			_selected_id = String(t["id"])
			AudioManager.play_click()
			_refresh_inspector()
			_map_canvas.queue_redraw()
			return

func _on_upgrade_pressed() -> void:
	if not GameState.can_upgrade_talent(_selected_id):
		return
	if GameState.upgrade_talent(_selected_id):
		AudioManager.play_talent()
		var t: Dictionary = GameState.talent_map[_selected_id]
		var origin := _node_screen_pos(t)
		var col: Color = t["color"]
		for _i in range(22):
			var a := randf() * TAU
			var spd := randf_range(70.0, 230.0)
			_sparks.append({
				"pos": origin,
				"vel": Vector2.from_angle(a) * spd,
				"col": col if randf() > 0.35 else Color("#fff9d6"),
				"life": randf_range(0.35, 0.72),
				"sz": randf_range(4.0, 8.0),
			})
		_refresh_inspector()
		_map_canvas.queue_redraw()

func _refresh_inspector() -> void:
	if not is_node_ready():
		return
	var t: Dictionary = GameState.talent_map[_selected_id]
	var lv := GameState.get_talent_level(_selected_id)
	var max_lv := int(t["max"])
	var unlocked := GameState.is_talent_unlocked(_selected_id)
	var cost := GameState.get_talent_cost(_selected_id)
	var crystals := int(GameState.save_data.get("crystals", 0))

	_lbl_title.text = "%s %s" % [String(t["icon"]), String(t["name"])]
	_lbl_lv.text = "Lv.%d / %d" % [lv, max_lv]

	if lv >= max_lv:
		_lbl_next.text = "★ 已达满级: %s" % GameState.get_talent_desc(_selected_id, lv)
		_lbl_next.add_theme_color_override("font_color", Color("#c97600"))
		_lbl_cur.text = "该星辰能量已完全激活!"
		_lbl_req.text = ""
		_btn_upgrade.disabled = true
		_btn_upgrade.text = "★ 已满级 ★"
	else:
		_lbl_next.text = "下一级 (Lv.%d): %s" % [lv + 1, GameState.get_talent_desc(_selected_id, lv + 1)]
		_lbl_next.add_theme_color_override("font_color", Color("#2f7a38"))
		_lbl_cur.text = ("当前效果: " + GameState.get_talent_desc(_selected_id, lv)) if lv > 0 else "当前效果: 尚未点亮"
		if not unlocked:
			var pnames: Array[String] = []
			for pid in t["parents"]:
				pnames.append(String(GameState.talent_map[String(pid)]["name"]))
			_lbl_req.text = "需先点亮前置星辰: %s" % " 或 ".join(pnames)
			_btn_upgrade.disabled = true
			_btn_upgrade.text = "前置星辰未点亮"
		else:
			_lbl_req.text = "" if crystals >= cost else ("露珠魔晶不足 (当前 %d / 需要 %d)" % [crystals, cost])
			_btn_upgrade.disabled = crystals < cost
			_btn_upgrade.text = "★ 点亮星辰 (消耗 %d 魔晶)" % cost

func _process(delta: float) -> void:
	_time += delta
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			_sparks.remove_at(i)
			continue
		s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
		s["vel"] = Vector2(s["vel"]) * 0.92
	_map_canvas.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#f6ebd2"))

func _draw_map() -> void:
	var font := ThemeDB.fallback_font
	var sz := MAP_RECT.size

	# Twilight sky gradient bands
	_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color("#1c2541"))
	_map_canvas.draw_rect(Rect2(0.0, sz.y * 0.55, sz.x, sz.y * 0.45), Color(0.18, 0.24, 0.42, 0.55))

	# Twinkling parallax stars
	for st in _bg_stars:
		var p: Vector2 = st["pos"] + _pan * float(st["parallax"])
		p.x = fposmod(p.x, sz.x)
		p.y = fposmod(p.y, sz.y)
		var a := 0.35 + 0.55 * absf(sin(_time * 1.8 + float(st["phase"])))
		_map_canvas.draw_circle(p, float(st["sz"]), Color(1.0, 0.96, 0.82, a))

	# Branch labels in world space
	var branches := [
		{ "txt": "微风 · 时序", "pos": Vector2(0.0, -346.0), "col": Color("#7dd3fc") },
		{ "txt": "烈阳 · 锋芒", "pos": Vector2(360.0, -172.0), "col": Color("#ffa07a") },
		{ "txt": "丰收 · 磁核", "pos": Vector2(0.0, 368.0), "col": Color("#ffe082") },
		{ "txt": "幸运 · 星运", "pos": Vector2(-360.0, -172.0), "col": Color("#f5a6d0") },
	]
	for br in branches:
		var bp := sz * 0.5 + _pan + Vector2(br["pos"])
		_map_canvas.draw_string(font, bp - Vector2(44.0, 0.0), String(br["txt"]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 15, Color(br["col"]))

	# Constellation edges
	for t in GameState.TALENT_DEFS:
		var tid: String = t["id"]
		var child_pos := _node_screen_pos(t)
		var child_lv := GameState.get_talent_level(tid)
		for pid in t["parents"]:
			var pt: Dictionary = GameState.talent_map[String(pid)]
			var parent_pos := _node_screen_pos(pt)
			var parent_lv := GameState.get_talent_level(String(pid))
			if child_lv > 0 and parent_lv > 0:
				_map_canvas.draw_line(parent_pos, child_pos, Color(1.0, 0.85, 0.38, 0.32), 9.0)
				_map_canvas.draw_line(parent_pos, child_pos, Color("#ffd466"), 3.5)
			elif parent_lv > 0:
				_map_canvas.draw_line(parent_pos, child_pos, Color(0.55, 0.78, 1.0, 0.55), 3.0)
			else:
				_map_canvas.draw_line(parent_pos, child_pos, Color(0.35, 0.42, 0.60, 0.42), 2.5)

	# Constellation nodes
	for t in GameState.TALENT_DEFS:
		var tid: String = t["id"]
		var p := _node_screen_pos(t)
		var lv := GameState.get_talent_level(tid)
		var max_lv := int(t["max"])
		var unlocked := GameState.is_talent_unlocked(tid)
		var can_up := GameState.can_upgrade_talent(tid)
		var is_sel := (tid == _selected_id)
		var col: Color = t["color"]

		# Pulsing halo when affordable
		if can_up:
			var pr := NODE_RADIUS + 6.0 + sin(_time * 5.2) * 4.0
			_map_canvas.draw_circle(p, pr, Color(col.r, col.g, col.b, 0.28))
			_map_canvas.draw_arc(p, pr, 0.0, TAU, 24, Color("#fff5b8"), 2.5)

		if is_sel:
			_map_canvas.draw_arc(p, NODE_RADIUS + 9.0, 0.0, TAU, 28, Color("#fffef8"), 3.5)

		var fill := col if lv > 0 else (Color("#2c3c66") if unlocked else Color("#1f2740"))
		var ring := Color("#fff5c0") if lv >= max_lv else (col if unlocked else Color("#4a5578"))
		_map_canvas.draw_circle(p, NODE_RADIUS, fill)
		_map_canvas.draw_arc(p, NODE_RADIUS, 0.0, TAU, 24, ring, 3.5)

		# Center icon glyph
		var icon_col := Color("#2b1c12") if lv > 0 else (Color("#e6f0ff") if unlocked else Color("#6e7a9c"))
		_map_canvas.draw_string(font, p + Vector2(-14.0, 8.0), String(t["icon"]), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 22, icon_col)

		# Level pill below node
		var lv_txt := "%d/%d" % [lv, max_lv]
		var pill_rect := Rect2(p.x - 22.0, p.y + NODE_RADIUS - 7.0, 44.0, 18.0)
		_map_canvas.draw_rect(pill_rect, Color("#151c33"))
		_map_canvas.draw_rect(pill_rect, ring, false, 2.0)
		_map_canvas.draw_string(font, Vector2(p.x - 22.0, p.y + NODE_RADIUS + 7.0), lv_txt, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 12, Color("#fff8dc"))

		# Node name
		var name_col := Color("#fff9e3") if unlocked else Color("#7d8bb0")
		_map_canvas.draw_string(font, Vector2(p.x - 52.0, p.y + NODE_RADIUS + 26.0), String(t["name"]), HORIZONTAL_ALIGNMENT_CENTER, 104.0, 13, name_col)

	# Upgrade sparks
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var ss: float = s["sz"]
		_map_canvas.draw_rect(Rect2(sp.x - ss * 0.5, sp.y - ss * 0.5, ss, ss), Color(s["col"]))
