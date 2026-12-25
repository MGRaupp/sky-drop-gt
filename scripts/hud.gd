extends CanvasLayer
class_name GameHUD

signal race_started()
signal pause_toggled()
signal restart_requested()
signal car_selected(car_id: String)
signal tilt_toggled(enabled: bool)
signal mute_toggled(muted: bool)

var touch_left: bool = false
var touch_right: bool = false
var touch_nitro: bool = false
var tilt_enabled: bool = false
var muted: bool = false
var drag_steer: float = 0.0
var _drag_active: bool = false
var _drag_origin_x: float = 0.0
var _drag_touch_idx: int = -1

var _pos_lbl: Label
var _dia_lbl: Label
var _mph_lbl: Label
var _gear_lbl: Label
var _nitro_fill: ColorRect
var _nitro_bg: ColorRect
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _progress_bar: Control
var _prog_panel: Control
var _player_dot: ColorRect
var _rival_dots: Array[ColorRect] = []
var _speed_lines: Control

var _tilt_btn: Button
var _mute_btn: Button
var _start_panel: Control
var _pause_panel: Control
var _finish_panel: Control
var _finish_stats: Label
var _car_buttons: Dictionary = {}
var _top_bar: Control
var _steer_box: Control
var _right_box: Control
var _start_card: Control
var _rotate_hint: Label
var _ui_scale: float = 1.0

const CAR_LIST := [
	["apex-gt", "APEX GT"],
	["viper-muscle", "VIPER"],
	["hyper-nova", "HYPER NOVA"],
	["baja-trophy", "BAJA TRUCK"],
	["solaris-x", "SOLARIS X"],
]

func _ready() -> void:
	layer = 10
	_build_speed_lines()
	_build_top_bar()
	_build_bottom_hud()
	_build_banner()
	_build_start_overlay()
	_build_pause_overlay()
	_build_finish_overlay()

func _make_pill_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _style_button(btn: Button, bg: Color, border: Color, font_sz: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(0.97, 0.99, 1.0))
	btn.add_theme_stylebox_override("normal", _make_pill_style(bg, border, 10))
	btn.add_theme_stylebox_override("hover", _make_pill_style(bg.lightened(0.14), border.lightened(0.15), 10))
	btn.add_theme_stylebox_override("pressed", _make_pill_style(border.darkened(0.25), Color(1, 1, 1), 10))
	btn.focus_mode = Control.FOCUS_NONE

func _build_speed_lines() -> void:
	_speed_lines = Control.new()
	_speed_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines.visible = false
	add_child(_speed_lines)

	for side in [0, 1]:
		for i in range(6):
			var streak := ColorRect.new()
			streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
			streak.color = Color(0.35, 0.88, 1.0, 0.28)
			streak.anchor_left = 0.0 if side == 0 else 0.88
			streak.anchor_right = 0.12 if side == 0 else 1.0
			var y_frac := 0.12 + float(i) * 0.14
			streak.anchor_top = y_frac
			streak.anchor_bottom = y_frac + 0.008
			_speed_lines.add_child(streak)

func _build_top_bar() -> void:
	var top := MarginContainer.new()
	_top_bar = top
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left", 14)
	top.add_theme_constant_override("margin_right", 14)
	top.add_theme_constant_override("margin_top", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(hbox)

	# Rank + Diamonds pill
	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.07, 0.16, 0.78), Color(0.0, 0.86, 1.0, 0.75)))
	hbox.add_child(left_panel)
	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 14)
	left_panel.add_child(left_row)

	_pos_lbl = Label.new()
	_pos_lbl.text = "1ST / 4"
	_pos_lbl.add_theme_font_size_override("font_size", 20)
	_pos_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	left_row.add_child(_pos_lbl)

	_dia_lbl = Label.new()
	_dia_lbl.text = "DIA 0"
	_dia_lbl.add_theme_font_size_override("font_size", 20)
	_dia_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	left_row.add_child(_dia_lbl)

	# Center Progress Bar with live rival dots
	var prog_panel := PanelContainer.new()
	_prog_panel = prog_panel
	prog_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_panel.custom_minimum_size = Vector2(180, 36)
	prog_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.07, 0.16, 0.72), Color(0.75, 0.25, 0.95, 0.65)))
	hbox.add_child(prog_panel)

	_progress_bar = Control.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_panel.add_child(_progress_bar)

	var track_line := ColorRect.new()
	track_line.color = Color(1, 1, 1, 0.24)
	track_line.anchor_left = 0.03
	track_line.anchor_right = 0.97
	track_line.anchor_top = 0.44
	track_line.anchor_bottom = 0.56
	_progress_bar.add_child(track_line)

	var rival_colors := [Color(0.0, 0.9, 1.0), Color(1.0, 0.25, 0.82), Color(1.0, 0.78, 0.15)]
	for c in rival_colors:
		var dot := ColorRect.new()
		dot.color = c
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size = Vector2(10, 10)
		_progress_bar.add_child(dot)
		_rival_dots.append(dot)

	_player_dot = ColorRect.new()
	_player_dot.color = Color(1.0, 1.0, 1.0)
	_player_dot.size = Vector2(14, 14)
	_progress_bar.add_child(_player_dot)

	# Right controls: Tilt, Mute, Pause
	_tilt_btn = Button.new()
	_tilt_btn.text = "TILT: OFF"
	_style_button(_tilt_btn, Color(0.06, 0.09, 0.20, 0.82), Color(0.4, 0.75, 1.0, 0.7), 14)
	_tilt_btn.pressed.connect(func():
		tilt_enabled = not tilt_enabled
		_tilt_btn.text = "TILT: ON" if tilt_enabled else "TILT: OFF"
		tilt_toggled.emit(tilt_enabled)
	)
	hbox.add_child(_tilt_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX: ON"
	_style_button(_mute_btn, Color(0.06, 0.09, 0.20, 0.82), Color(0.4, 0.75, 1.0, 0.7), 14)
	_mute_btn.pressed.connect(func():
		muted = not muted
		_mute_btn.text = "SFX: OFF" if muted else "SFX: ON"
		mute_toggled.emit(muted)
	)
	hbox.add_child(_mute_btn)

	var pause_btn := Button.new()
	pause_btn.text = "|| PAUSE"
	_style_button(pause_btn, Color(0.14, 0.07, 0.24, 0.86), Color(1.0, 0.28, 0.85, 0.85), 14)
	pause_btn.pressed.connect(func(): pause_toggled.emit())
	hbox.add_child(pause_btn)

func _build_bottom_hud() -> void:
	# Bottom-Left: Touch Steering Controls
	var steer_box := HBoxContainer.new()
	_steer_box = steer_box
	steer_box.anchor_left = 0.0
	steer_box.anchor_right = 0.0
	steer_box.anchor_top = 1.0
	steer_box.anchor_bottom = 1.0
	steer_box.offset_left = 16
	steer_box.offset_top = -94
	steer_box.offset_right = 216
	steer_box.offset_bottom = -16
	steer_box.add_theme_constant_override("separation", 12)
	add_child(steer_box)

	var btn_l := Button.new()
	btn_l.text = "<"
	btn_l.custom_minimum_size = Vector2(88, 72)
	_style_button(btn_l, Color(0.05, 0.08, 0.18, 0.72), Color(0.0, 0.85, 1.0, 0.75), 28)
	btn_l.button_down.connect(func(): touch_left = true)
	btn_l.button_up.connect(func(): touch_left = false)
	steer_box.add_child(btn_l)

	var btn_r := Button.new()
	btn_r.text = ">"
	btn_r.custom_minimum_size = Vector2(88, 72)
	_style_button(btn_r, Color(0.05, 0.08, 0.18, 0.72), Color(0.0, 0.85, 1.0, 0.75), 28)
	btn_r.button_down.connect(func(): touch_right = true)
	btn_r.button_up.connect(func(): touch_right = false)
	steer_box.add_child(btn_r)

	# Bottom-Right: Speedometer + Gear + Nitro Bar + NITRO Button
	var right_box := HBoxContainer.new()
	_right_box = right_box
	right_box.anchor_left = 1.0
	right_box.anchor_right = 1.0
	right_box.anchor_top = 1.0
	right_box.anchor_bottom = 1.0
	right_box.offset_left = -360
	right_box.offset_top = -104
	right_box.offset_right = -16
	right_box.offset_bottom = -16
	right_box.add_theme_constant_override("separation", 12)
	add_child(right_box)

	var speed_panel := PanelContainer.new()
	speed_panel.custom_minimum_size = Vector2(204, 84)
	speed_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.06, 0.15, 0.82), Color(0.0, 0.86, 1.0, 0.8), 12))
	right_box.add_child(speed_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	speed_panel.add_child(sv)

	var top_sp := HBoxContainer.new()
	top_sp.add_theme_constant_override("separation", 10)
	sv.add_child(top_sp)

	_mph_lbl = Label.new()
	_mph_lbl.text = "0 MPH"
	_mph_lbl.add_theme_font_size_override("font_size", 28)
	_mph_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	top_sp.add_child(_mph_lbl)

	_gear_lbl = Label.new()
	_gear_lbl.text = "G1"
	_gear_lbl.add_theme_font_size_override("font_size", 22)
	_gear_lbl.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	top_sp.add_child(_gear_lbl)

	_nitro_bg = ColorRect.new()
	_nitro_bg.color = Color(0.12, 0.15, 0.28, 0.95)
	_nitro_bg.custom_minimum_size = Vector2(174, 14)
	sv.add_child(_nitro_bg)

	_nitro_fill = ColorRect.new()
	_nitro_fill.color = Color(0.08, 0.88, 1.0)
	_nitro_fill.anchor_top = 0.0
	_nitro_fill.anchor_bottom = 1.0
	_nitro_fill.anchor_left = 0.0
	_nitro_fill.anchor_right = 0.5
	_nitro_bg.add_child(_nitro_fill)

	var btn_nitro := Button.new()
	btn_nitro.text = "NITRO"
	btn_nitro.custom_minimum_size = Vector2(118, 84)
	_style_button(btn_nitro, Color(0.06, 0.28, 0.55, 0.88), Color(0.1, 0.92, 1.0, 0.95), 22)
	btn_nitro.button_down.connect(func(): touch_nitro = true)
	btn_nitro.button_up.connect(func(): touch_nitro = false)
	right_box.add_child(btn_nitro)

func _build_banner() -> void:
	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_top = 64
	_banner_lbl.offset_left = -240
	_banner_lbl.offset_right = 240
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 24)
	_banner_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	_banner_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_banner_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_banner_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_banner_lbl.visible = false
	add_child(_banner_lbl)

func _build_start_overlay() -> void:
	_start_panel = Control.new()
	_start_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_start_panel)

	var card := PanelContainer.new()
	_start_card = card
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -270
	card.offset_right = 270
	card.offset_top = -130
	card.offset_bottom = 135
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.06, 0.16, 0.86), Color(0.0, 0.88, 1.0, 0.88), 16))
	_start_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	var title := Label.new()
	title.text = "SKY DROP GT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.92))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "GODOT 4 | SUNSET SKYWAY | 7-DECK STUNT DROP"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
	vb.add_child(sub)

	var car_row := HBoxContainer.new()
	car_row.alignment = BoxContainer.ALIGNMENT_CENTER
	car_row.add_theme_constant_override("separation", 6)
	vb.add_child(car_row)

	for item in CAR_LIST:
		var cid: String = item[0]
		var cname: String = item[1]
		var b := Button.new()
		b.text = cname
		_style_button(b, Color(0.08, 0.12, 0.25, 0.9), Color(0.35, 0.65, 0.95, 0.7), 12)
		b.pressed.connect(func():
			_highlight_car_btn(cid)
			car_selected.emit(cid)
		)
		car_row.add_child(b)
		_car_buttons[cid] = b
	_highlight_car_btn("apex-gt")

	var go_btn := Button.new()
	go_btn.text = "TAP TO RACE"
	go_btn.custom_minimum_size = Vector2(280, 64)
	_style_button(go_btn, Color(0.05, 0.52, 0.88, 0.95), Color(0.25, 0.95, 1.0, 1.0), 22)
	go_btn.pressed.connect(func():
		_start_panel.visible = false
		race_started.emit()
	)
	var center_go := CenterContainer.new()
	center_go.add_child(go_btn)
	vb.add_child(center_go)

	var hint := Label.new()
	hint.text = "A/D or < / > Steer  |  SPACE / NITRO Boost  |  ESC Pause"
	vb.add_child(hint)

	_rotate_hint = Label.new()
	_rotate_hint.text = "Rotate phone sideways for full widescreen view"
	_rotate_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotate_hint.add_theme_font_size_override("font_size", 42)
	_rotate_hint.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_rotate_hint.visible = false
	_rotate_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_rotate_hint.anchor_left = 0.06
	_rotate_hint.anchor_right = 0.94
	_rotate_hint.anchor_top = 0.70
	_rotate_hint.anchor_bottom = 0.78
	_rotate_hint.offset_left = 0
	_rotate_hint.offset_right = 0
	_rotate_hint.offset_top = 0
	_rotate_hint.offset_bottom = 0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.95))
	_start_panel.add_child(_rotate_hint)

func _highlight_car_btn(active_id: String) -> void:
	for cid in _car_buttons.keys():
		var b: Button = _car_buttons[cid]
		if cid == active_id:
			_style_button(b, Color(0.08, 0.42, 0.75, 0.95), Color(0.15, 0.95, 1.0, 1.0), 12)
		else:
			_style_button(b, Color(0.08, 0.12, 0.25, 0.9), Color(0.35, 0.55, 0.85, 0.6), 12)

func _build_pause_overlay() -> void:
	_pause_panel = ColorRect.new()
	_pause_panel.color = Color(0.02, 0.03, 0.09, 0.68)
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	add_child(_pause_panel)

	var card := PanelContainer.new()
	card.anchor_left = 0.5; card.anchor_right = 0.5
	card.anchor_top = 0.5; card.anchor_bottom = 0.5
	card.offset_left = -180; card.offset_right = 180
	card.offset_top = -105; card.offset_bottom = 105
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.08, 0.18, 0.95), Color(1.0, 0.28, 0.85, 0.9), 16))
	_pause_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 30)
	vb.add_child(lbl)

	var res_btn := Button.new()
	res_btn.text = "RESUME"
	res_btn.custom_minimum_size = Vector2(200, 44)
	_style_button(res_btn, Color(0.06, 0.48, 0.84, 0.95), Color(0.2, 0.95, 1.0, 1.0), 18)
	res_btn.pressed.connect(func(): pause_toggled.emit())
	vb.add_child(res_btn)

	var rst_btn := Button.new()
	rst_btn.text = "RESTART RACE"
	rst_btn.custom_minimum_size = Vector2(200, 44)
	_style_button(rst_btn, Color(0.32, 0.10, 0.40, 0.92), Color(1.0, 0.35, 0.86, 0.9), 18)
	rst_btn.pressed.connect(func(): restart_requested.emit())
	vb.add_child(rst_btn)

func _build_finish_overlay() -> void:
	_finish_panel = ColorRect.new()
	_finish_panel.color = Color(0.02, 0.03, 0.09, 0.72)
	_finish_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_panel.visible = false
	add_child(_finish_panel)

	var card := PanelContainer.new()
	card.anchor_left = 0.5; card.anchor_right = 0.5
	card.anchor_top = 0.5; card.anchor_bottom = 0.5
	card.offset_left = -210; card.offset_right = 210
	card.offset_top = -110; card.offset_bottom = 110
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.08, 0.18, 0.95), Color(1.0, 0.82, 0.18, 0.95), 16))
	_finish_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var lbl := Label.new()
	lbl.text = "FINISH!"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	vb.add_child(lbl)

	_finish_stats = Label.new()
	_finish_stats.text = "1ST PLACE | ◆ 0"
	_finish_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_stats.add_theme_font_size_override("font_size", 18)
	vb.add_child(_finish_stats)

	var again := Button.new()
	again.text = "RACE AGAIN"
	again.custom_minimum_size = Vector2(210, 46)
	_style_button(again, Color(0.06, 0.52, 0.88, 0.95), Color(0.25, 0.95, 1.0, 1.0), 20)
	again.pressed.connect(func():
		_finish_panel.visible = false
		restart_requested.emit()
	)
	vb.add_child(again)

func _input(event: InputEvent) -> void:
	# Tight drag-steering on left half of screen for phone/tablet touch
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var vp_w := get_viewport().get_visible_rect().size.x
		if ev.pressed and ev.position.x < vp_w * 0.52 and ev.position.y > 70.0 and not _drag_active:
			_drag_active = true
			_drag_touch_idx = ev.index
			_drag_origin_x = ev.position.x
			drag_steer = 0.0
		elif not ev.pressed and ev.index == _drag_touch_idx:
			_drag_active = false
			_drag_touch_idx = -1
			drag_steer = 0.0
	elif event is InputEventScreenDrag and _drag_active:
		var ev := event as InputEventScreenDrag
		if ev.index == _drag_touch_idx:
			drag_steer = clampf((ev.position.x - _drag_origin_x) / 68.0, -1.0, 1.0)

func show_banner(text: String, duration: float = 1.4) -> void:
	_banner_lbl.text = text
	_banner_lbl.visible = true
	_banner_timer = duration

func set_paused_ui(is_paused: bool) -> void:
	_pause_panel.visible = is_paused

func set_start_visible(v: bool) -> void:
	_start_panel.visible = v

func show_finish(rank_text: String, race_time: float, diamonds: int) -> void:
	_finish_stats.text = "%s  |  %.1fs  |  DIA %d" % [rank_text, race_time, diamonds]
	_finish_panel.visible = true

func update_hud(dt: float, mph: float, gear: int, nitro: float, nitro_active: bool, rank: int, total: int, diamonds: int, player_prog: float, rival_progs: Array) -> void:
	var ord := ["1ST", "2ND", "3RD", "4TH"]
	var r_str: String = ord[clampi(rank - 1, 0, 3)]
	_pos_lbl.text = "%s / %d" % [r_str, total]
	_dia_lbl.text = "DIA %d" % diamonds
	_mph_lbl.text = "%d MPH" % int(round(mph))
	_gear_lbl.text = "G%d" % clampi(gear, 1, 7)

	_nitro_fill.anchor_right = clampf(nitro / 100.0, 0.0, 1.0)
	_nitro_fill.color = Color(0.25, 0.96, 1.0) if not nitro_active else Color(1.0, 0.35, 0.92)
	_speed_lines.visible = nitro_active

	var bar_w := maxf(40.0, _progress_bar.size.x - 18.0)
	var bar_h := _progress_bar.size.y
	for i in range(mini(_rival_dots.size(), rival_progs.size())):
		var p: float = clampf(float(rival_progs[i]), 0.0, 1.0)
		_rival_dots[i].position = Vector2(4.0 + p * bar_w, bar_h * 0.5 - 5.0)
	_player_dot.position = Vector2(2.0 + clampf(player_prog, 0.0, 1.0) * bar_w, bar_h * 0.5 - 7.0)

	if _banner_timer > 0.0:
		_banner_timer -= dt
		if _banner_timer <= 0.0:
			_banner_lbl.visible = false


func _process(_dt: float) -> void:
	_apply_responsive_scale()

func _css_viewport() -> Vector2:
	if OS.has_feature("web"):
		var w = JavaScriptBridge.eval("window.innerWidth")
		var h = JavaScriptBridge.eval("window.innerHeight")
		if (w is int or w is float) and (h is int or h is float) and float(w) > 1.0 and float(h) > 1.0:
			return Vector2(float(w), float(h))
	var win := DisplayServer.window_get_size()
	return Vector2(float(win.x), float(win.y))

func _apply_responsive_scale() -> void:
	var css := _css_viewport()
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0 or vp.y < 2.0 or css.x < 2.0:
		return
	var screen_scale := css.x / vp.x
	# Keep steering / nitro buttons around 62 CSS pixels tall.
	var desired := 62.0 / maxf(1.0, 74.0 * screen_scale)
	desired = clampf(desired, 1.0, 3.4)
	if css.y > css.x:
		# Portrait is narrow. Keep the left steer buttons clear of the speed panel.
		desired = minf(desired, 1.85)
	_ui_scale = desired

	if _steer_box != null:
		_steer_box.pivot_offset = Vector2(0.0, _steer_box.size.y)
		_steer_box.scale = Vector2(desired, desired)
	if _right_box != null:
		_right_box.pivot_offset = Vector2(_right_box.size.x, _right_box.size.y)
		_right_box.scale = Vector2(desired, desired)
	if _top_bar != null:
		var portrait_top := css.y > css.x
		if _prog_panel != null:
			_prog_panel.visible = not portrait_top
		var top_scale := 3.15 if portrait_top else clampf(desired, 1.0, 2.2)
		_top_bar.pivot_offset = Vector2.ZERO
		_top_bar.scale = Vector2(top_scale, top_scale)
		# Full-width bar grows past the right edge when scaled, so shrink its layout width.
		_top_bar.offset_right = vp.x * (1.0 / top_scale - 1.0)
		_top_bar.position.y = 0.0

	var portrait := css.y > css.x
	if _rotate_hint != null:
		_rotate_hint.visible = portrait and _start_panel != null and _start_panel.visible
	if _tilt_btn != null:
		_tilt_btn.visible = not portrait
	if _mute_btn != null:
		_mute_btn.visible = not portrait

	if _start_card != null:
		var card_scale := 1.0
		if portrait:
			# Fit the start card to the portrait width while keeping it readable.
			var fit := (css.x * 0.92) / maxf(1.0, 540.0 * screen_scale)
			card_scale = clampf(fit, 1.0, 2.6)
		_start_card.pivot_offset = _start_card.size * 0.5
		_start_card.scale = Vector2(card_scale, card_scale)
