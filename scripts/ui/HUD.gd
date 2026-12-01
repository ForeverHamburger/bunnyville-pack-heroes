extends CanvasLayer
class_name GameHUD

signal lighting_mode_changed(mode_idx: int)
signal heal_requested
signal respawn_enemies_requested

var _font: Font = null
var _hp_fill: ColorRect
var _st_fill: ColorRect
var _hp_lbl: Label
var _area_lbl: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _dialog_panel: PanelContainer
var _dialog_speaker: Label
var _dialog_text: Label
var _dialog_timer: float = 0.0
var _settings_overlay: Control
var _mode_btns: Array = []
var _shake_btns: Array = []
var _current_area: String = ""

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/pixel_zh.otf"):
		_font = load("res://assets/fonts/pixel_zh.otf")
	_build_top_bars()
	_build_bottom_prompts()
	_build_settings_popup()

func _make_box_style(bg: Color, border: Color, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb

func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	# Crisp subtle 1px dark drop shadow ONLY (Visual Bible Red Line #5: NO thick black outlines!)
	lbl.add_theme_color_override("font_shadow_color", Color("#141824", 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)

func _build_top_bars() -> void:
	# 1. Top-Left Compact Status Panel (<= 108px wide, dark translucent #141824 @ 82%)
	var stat_panel := Panel.new()
	stat_panel.position = Vector2(8, 7)
	stat_panel.size = Vector2(104, 24)
	stat_panel.add_theme_stylebox_override("panel", _make_box_style(Color("#141824", 0.82), Color("#8C8474", 0.9), 1))
	add_child(stat_panel)

	# Tiny heart icon
	var icons_tex: Texture2D = load("res://assets/ui/ui_icons.png")
	var heart := TextureRect.new()
	var hatlas := AtlasTexture.new()
	hatlas.atlas = icons_tex
	hatlas.region = Rect2(16, 0, 16, 16)
	heart.texture = hatlas
	heart.position = Vector2(2, 1)
	heart.size = Vector2(12, 12)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stat_panel.add_child(heart)

	# HP Bar (warm muted crimson)
	var hp_bg := ColorRect.new()
	hp_bg.position = Vector2(16, 4)
	hp_bg.size = Vector2(64, 5)
	hp_bg.color = Color("#262B3D")
	stat_panel.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(1, 1)
	_hp_fill.size = Vector2(62, 3)
	_hp_fill.color = Color("#C95248")
	hp_bg.add_child(_hp_fill)

	_hp_lbl = Label.new()
	_hp_lbl.text = "100"
	_hp_lbl.position = Vector2(82, 1)
	_style_label(_hp_lbl, 8, Color("#DFD9C9"))
	stat_panel.add_child(_hp_lbl)

	# Stamina / Arcane Bar (calm moonlight teal)
	var st_bg := ColorRect.new()
	st_bg.position = Vector2(16, 13)
	st_bg.size = Vector2(64, 4)
	st_bg.color = Color("#262B3D")
	stat_panel.add_child(st_bg)

	_st_fill = ColorRect.new()
	_st_fill.position = Vector2(1, 1)
	_st_fill.size = Vector2(62, 2)
	_st_fill.color = Color("#56A8B8")
	st_bg.add_child(_st_fill)

	# 2. Top-Right Slim Area Title + Tiny Gear Icon (480x270 viewport -> x anchored right)
	var right_box := HBoxContainer.new()
	right_box.position = Vector2(354, 7)
	right_box.size = Vector2(118, 18)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 4)
	add_child(right_box)

	var area_panel := PanelContainer.new()
	area_panel.add_theme_stylebox_override("panel", _make_box_style(Color("#141824", 0.78), Color("#6F7685", 0.8), 1))
	right_box.add_child(area_panel)

	_area_lbl = Label.new()
	_area_lbl.text = "暮光酒馆街角"
	_style_label(_area_lbl, 9, Color("#EFE5D1"))
	area_panel.add_child(_area_lbl)

	var gear_btn := Button.new()
	gear_btn.custom_minimum_size = Vector2(18, 18)
	gear_btn.focus_mode = Control.FOCUS_NONE
	gear_btn.add_theme_stylebox_override("normal", _make_box_style(Color("#141824", 0.82), Color("#8C8474", 0.9), 1))
	gear_btn.add_theme_stylebox_override("hover", _make_box_style(Color("#272F45", 0.92), Color("#FFE28A", 0.95), 1))
	gear_btn.add_theme_stylebox_override("pressed", _make_box_style(Color("#0F131E", 0.95), Color("#F7A94B", 1.0), 1))
	var gatlas := AtlasTexture.new()
	gatlas.atlas = icons_tex
	gatlas.region = Rect2(0, 0, 16, 16)
	gear_btn.icon = gatlas
	gear_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_btn.expand_icon = true
	gear_btn.pressed.connect(_toggle_settings)
	right_box.add_child(gear_btn)

func _build_bottom_prompts() -> void:
	# Contextual [E] interact badge (only visible near interactive NPCs / campfire / sword)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.position = Vector2(190, 240)
	_prompt_panel.visible = false
	_prompt_panel.add_theme_stylebox_override("panel", _make_box_style(Color("#141824", 0.84), Color("#F7A94B", 0.85), 1))
	add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.text = "[E] 交谈"
	_style_label(_prompt_lbl, 9, Color("#FFF0C2"))
	_prompt_panel.add_child(_prompt_lbl)

	# Atmospheric 1-line story dialogue bar
	_dialog_panel = PanelContainer.new()
	_dialog_panel.position = Vector2(70, 224)
	_dialog_panel.custom_minimum_size = Vector2(340, 34)
	_dialog_panel.visible = false
	_dialog_panel.add_theme_stylebox_override("panel", _make_box_style(Color("#141824", 0.90), Color("#8C8474", 0.95), 1))
	add_child(_dialog_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	_dialog_panel.add_child(vbox)

	_dialog_speaker = Label.new()
	_style_label(_dialog_speaker, 8, Color("#F7A94B"))
	vbox.add_child(_dialog_speaker)

	_dialog_text = Label.new()
	_style_label(_dialog_text, 9, Color("#EFE5D1"))
	vbox.add_child(_dialog_text)

func _build_settings_popup() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("#0D101A", 0.52)
	_settings_overlay.add_child(dim)

	var box := PanelContainer.new()
	box.position = Vector2(126, 48)
	box.size = Vector2(228, 174)
	box.add_theme_stylebox_override("panel", _make_box_style(Color("#171C2B", 0.96), Color("#8C8474", 1.0), 1))
	_settings_overlay.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)

	# Header row
	var h := HBoxContainer.new()
	v.add_child(h)
	var title := Label.new()
	title.text = "世界与手感设置"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 10, Color("#FFE28A"))
	h.add_child(title)

	var close_btn := _make_small_btn("关闭")
	close_btn.pressed.connect(_toggle_settings)
	h.add_child(close_btn)

	# Lighting Mode Row
	var l1 := Label.new()
	l1.text = "光影氛围（昼夜切换）"
	_style_label(l1, 8, Color("#9BA6BC"))
	v.add_child(l1)

	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 4)
	v.add_child(mrow)
	var mnames := ["暮光蓝调", "深夜星月", "暖金黄昏"]
	for i in range(mnames.size()):
		var b := _make_small_btn(mnames[i])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func(): _select_lighting(idx))
		mrow.add_child(b)
		_mode_btns.append(b)

	# Shake Intensity Row
	var l2 := Label.new()
	l2.text = "打击震屏强度"
	_style_label(l2, 8, Color("#9BA6BC"))
	v.add_child(l2)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 4)
	v.add_child(srow)
	var svals := [1.0, 0.5, 0.0]
	var snames := ["100%", "50%", "关闭"]
	for i in range(snames.size()):
		var b := _make_small_btn(snames[i])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val: float = svals[i]
		var idx := i
		b.pressed.connect(func():
			GameFeel.shake_scale = val
			_highlight_row(_shake_btns, idx)
		)
		srow.add_child(b)
		_shake_btns.append(b)

	# Utility / Debug Actions (strictly tucked inside Settings popup!)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 4)
	v.add_child(arow)

	var heal_b := _make_small_btn("恢复生命")
	heal_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal_b.pressed.connect(func():
		heal_requested.emit()
		_toggle_settings()
	)
	arow.add_child(heal_b)

	var resp_b := _make_small_btn("刷新林地魔物")
	resp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resp_b.pressed.connect(func():
		respawn_enemies_requested.emit()
		_toggle_settings()
	)
	arow.add_child(resp_b)

	var hint := Label.new()
	hint.text = "WASD 移动 · J/空格 挥剑 · K/Shift 闪避 · E 交互"
	_style_label(hint, 8, Color("#8C96AD"))
	v.add_child(hint)

	_highlight_row(_mode_btns, 0)
	_highlight_row(_shake_btns, 0)

func _make_small_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	if _font:
		b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 8)
	b.add_theme_color_override("font_color", Color("#EFE5D1"))
	b.add_theme_stylebox_override("normal", _make_box_style(Color("#252C40", 0.95), Color("#5E677D", 1.0), 1))
	b.add_theme_stylebox_override("hover", _make_box_style(Color("#343E59", 1.0), Color("#F7A94B", 1.0), 1))
	b.add_theme_stylebox_override("pressed", _make_box_style(Color("#1A2030", 1.0), Color("#FFE28A", 1.0), 1))
	return b

func _highlight_row(btns: Array, active_idx: int) -> void:
	for i in range(btns.size()):
		var b: Button = btns[i]
		if i == active_idx:
			b.add_theme_stylebox_override("normal", _make_box_style(Color("#473A2B", 0.98), Color("#F7A94B", 1.0), 1))
			b.add_theme_color_override("font_color", Color("#FFF0C2"))
		else:
			b.add_theme_stylebox_override("normal", _make_box_style(Color("#252C40", 0.95), Color("#5E677D", 1.0), 1))
			b.add_theme_color_override("font_color", Color("#CFC8B8"))

func _select_lighting(idx: int) -> void:
	_highlight_row(_mode_btns, idx)
	lighting_mode_changed.emit(idx)

func _toggle_settings() -> void:
	_settings_overlay.visible = not _settings_overlay.visible

func set_settings_visible(vis: bool) -> void:
	_settings_overlay.visible = vis

func update_stats(hp: int, max_hp: int, stamina: float, max_stamina: float) -> void:
	if _hp_fill:
		_hp_fill.size.x = maxf(0.0, 62.0 * (float(hp) / maxf(1.0, float(max_hp))))
	if _st_fill:
		_st_fill.size.x = maxf(0.0, 62.0 * (stamina / maxf(1.0, max_stamina)))
	if _hp_lbl:
		_hp_lbl.text = str(hp)

func set_area_name(area_name: String) -> void:
	if area_name == _current_area:
		return
	_current_area = area_name
	if _area_lbl:
		_area_lbl.text = area_name

func set_interact_prompt(visible_flag: bool, text: String = "") -> void:
	if not _prompt_panel:
		return
	if _dialog_panel.visible:
		_prompt_panel.visible = false
		return
	_prompt_panel.visible = visible_flag
	if visible_flag:
		_prompt_lbl.text = text

func show_dialogue(speaker: String, line: String, duration: float = 3.8) -> void:
	_dialog_speaker.text = speaker
	_dialog_text.text = line
	_dialog_panel.visible = true
	_prompt_panel.visible = false
	_dialog_timer = duration

func _process(delta: float) -> void:
	if _dialog_timer > 0.0:
		_dialog_timer -= delta
		if _dialog_timer <= 0.0:
			_dialog_panel.visible = false
