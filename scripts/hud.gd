extends CanvasLayer
class_name GameHUD

signal race_started()
signal pause_toggled()
signal restart_requested()
signal track_selected(track_id: int)
signal reverse_toggled(enabled: bool)
signal cup_mode_toggled(enabled: bool)
signal next_cup_race_requested()
signal flip_requested()
signal tilt_toggled(enabled: bool)
signal mute_toggled(muted: bool)
signal garage_opened()
signal garage_closed()
signal garage_car_previewed(car_id: String)
signal garage_car_unlock_or_select(car_id: String, test_drive: bool)
signal garage_custom_changed(field: String, idx: int)
signal garage_upgrade_requested(stat_name: String)

var touch_nitro: bool = false
var tilt_enabled: bool = false
var muted: bool = false
var slider_steer: float = 0.0 # -1.0 (left) .. +1.0 (right)

var _steer_touch_idx: int = -1
var _steer_origin_x: float = 0.0
var _steer_mouse_down: bool = false
var _safe_left_css: float = 0.0
var _safe_right_css: float = 0.0
var _safe_probed: bool = false

var _pos_lbl: Label
var _dia_lbl: Label
var _cr_lbl: Label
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
var _flip_btn: Button
var _slider_panel: PanelContainer
var _slider_thumb: ColorRect
var _slider_fill_l: ColorRect
var _slider_fill_r: ColorRect

var _top_bar: MarginContainer
var _steer_box: Control
var _right_box: Control
var _start_panel: Control
var _start_card: Control
var _start_balance_lbl: Label
var _start_car_lbl: Label
var _track_btns: Array[Button] = []
var _rev_btn: Button
var _cup_btn: Button
var _rotate_hint: Label

var _garage_panel: Control
var _garage_card: Control
var _garage_bal_lbl: Label
var _garage_car_btns: Dictionary = {}
var _garage_action_btn: Button
var _garage_test_btn: Button
var _garage_upg_btns: Dictionary = {}
var _garage_preview_id: String = "apex-gt"

var _pause_panel: Control
var _finish_panel: Control
var _finish_title: Label
var _finish_stats: Label
var _finish_cup_lbl: Label
var _finish_primary_btn: Button
var _finish_home_btn: Button
var _is_cup_next: bool = false

var _ui_scale: float = 1.0
var _save_ref: SaveManager

func _ready() -> void:
	layer = 10
	_build_speed_lines()
	_build_top_bar()
	_build_bottom_hud()
	_build_banner()
	_build_start_overlay()
	_build_garage_overlay()
	_build_pause_overlay()
	_build_finish_overlay()

func bind_save(save_mgr: SaveManager) -> void:
	_save_ref = save_mgr
	_garage_preview_id = save_mgr.selected_car
	refresh_menus()

func refresh_menus() -> void:
	if _save_ref == null:
		return
	if _start_balance_lbl != null:
		_start_balance_lbl.text = "CR %d   |   DIA %d" % [_save_ref.credits, _save_ref.diamonds]
	if _start_car_lbl != null:
		var cname := _save_ref.selected_car.to_upper().replace("-", " ")
		for entry in SaveManager.CAR_CATALOG:
			if entry["id"] == _save_ref.selected_car:
				cname = str(entry["name"])
				break
		_start_car_lbl.text = "CAR: %s" % cname
	for i in range(_track_btns.size()):
		var active := (i == _save_ref.selected_track)
		_style_button(
			_track_btns[i],
			Color(0.08, 0.44, 0.78, 0.96) if active else Color(0.07, 0.10, 0.22, 0.88),
			Color(0.20, 0.96, 1.0, 1.0) if active else Color(0.32, 0.55, 0.85, 0.6),
			12
		)
	if _rev_btn != null:
		_rev_btn.text = "REVERSE: ON" if _save_ref.reverse_mode else "REVERSE: OFF"
		_style_button(
			_rev_btn,
			Color(0.55, 0.22, 0.08, 0.95) if _save_ref.reverse_mode else Color(0.08, 0.12, 0.25, 0.90),
			Color(1.0, 0.65, 0.15, 1.0) if _save_ref.reverse_mode else Color(0.35, 0.60, 0.90, 0.65),
			12
		)
	_refresh_garage_ui()

func set_cup_button_state(enabled: bool) -> void:
	if _cup_btn == null:
		return
	_cup_btn.text = "MODE: GT CUP (3 RACES)" if enabled else "MODE: QUICK RACE"
	_style_button(
		_cup_btn,
		Color(0.45, 0.12, 0.52, 0.95) if enabled else Color(0.08, 0.12, 0.25, 0.90),
		Color(1.0, 0.42, 0.92, 1.0) if enabled else Color(0.35, 0.60, 0.90, 0.65),
		12
	)

func _make_pill_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

func _style_button(btn: Button, bg: Color, border: Color, font_sz: int = 15) -> void:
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
	top.add_theme_constant_override("margin_left", 18)
	top.add_theme_constant_override("margin_right", 18)
	top.add_theme_constant_override("margin_top", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(hbox)

	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.07, 0.16, 0.82), Color(0.0, 0.86, 1.0, 0.80)))
	hbox.add_child(left_panel)
	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 12)
	left_panel.add_child(left_row)

	_pos_lbl = Label.new()
	_pos_lbl.text = "1ST / 4"
	_pos_lbl.add_theme_font_size_override("font_size", 19)
	_pos_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	left_row.add_child(_pos_lbl)

	_dia_lbl = Label.new()
	_dia_lbl.text = "DIA 0"
	_dia_lbl.add_theme_font_size_override("font_size", 18)
	_dia_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	left_row.add_child(_dia_lbl)

	_cr_lbl = Label.new()
	_cr_lbl.text = "CR 400"
	_cr_lbl.add_theme_font_size_override("font_size", 16)
	_cr_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	left_row.add_child(_cr_lbl)

	var prog_panel := PanelContainer.new()
	_prog_panel = prog_panel
	prog_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_panel.custom_minimum_size = Vector2(160, 34)
	prog_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.07, 0.16, 0.74), Color(0.75, 0.25, 0.95, 0.68)))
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
		dot.size = Vector2(10, 10)
		_progress_bar.add_child(dot)
		_rival_dots.append(dot)

	_player_dot = ColorRect.new()
	_player_dot.color = Color(1.0, 1.0, 1.0)
	_player_dot.size = Vector2(14, 14)
	_progress_bar.add_child(_player_dot)

	_tilt_btn = Button.new()
	_tilt_btn.text = "TILT: OFF"
	_style_button(_tilt_btn, Color(0.06, 0.09, 0.20, 0.82), Color(0.4, 0.75, 1.0, 0.7), 13)
	_tilt_btn.pressed.connect(func():
		tilt_enabled = not tilt_enabled
		_tilt_btn.text = "TILT: ON" if tilt_enabled else "TILT: OFF"
		tilt_toggled.emit(tilt_enabled)
	)
	hbox.add_child(_tilt_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX: ON"
	_style_button(_mute_btn, Color(0.06, 0.09, 0.20, 0.82), Color(0.4, 0.75, 1.0, 0.7), 13)
	_mute_btn.pressed.connect(func():
		muted = not muted
		_mute_btn.text = "SFX: OFF" if muted else "SFX: ON"
		mute_toggled.emit(muted)
	)
	hbox.add_child(_mute_btn)

	var pause_btn := Button.new()
	pause_btn.text = "|| PAUSE"
	_style_button(pause_btn, Color(0.14, 0.07, 0.24, 0.88), Color(1.0, 0.28, 0.85, 0.85), 13)
	pause_btn.pressed.connect(func(): pause_toggled.emit())
	hbox.add_child(pause_btn)

func _build_bottom_hud() -> void:
	# Bottom-Left: Sleek Analog Slide-to-Steer Control (replaces binary < / > buttons!)
	var steer_box := Control.new()
	_steer_box = steer_box
	steer_box.anchor_left = 0.0
	steer_box.anchor_right = 0.0
	steer_box.anchor_top = 1.0
	steer_box.anchor_bottom = 1.0
	steer_box.offset_left = 20
	steer_box.offset_top = -92
	steer_box.offset_right = 240
	steer_box.offset_bottom = -16
	steer_box.custom_minimum_size = Vector2(220, 76)
	add_child(steer_box)

	_slider_panel = PanelContainer.new()
	_slider_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slider_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.07, 0.16, 0.80), Color(0.0, 0.88, 1.0, 0.82), 18))
	_slider_panel.gui_input.connect(_on_slider_gui_input)
	steer_box.add_child(_slider_panel)

	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_panel.add_child(inner)

	# Horizontal rail bar
	var rail := ColorRect.new()
	rail.color = Color(0.25, 0.45, 0.68, 0.55)
	rail.anchor_left = 0.08
	rail.anchor_right = 0.92
	rail.anchor_top = 0.44
	rail.anchor_bottom = 0.58
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(rail)

	# Center tick mark
	var tick := ColorRect.new()
	tick.color = Color(1.0, 1.0, 1.0, 0.55)
	tick.anchor_left = 0.49
	tick.anchor_right = 0.51
	tick.anchor_top = 0.30
	tick.anchor_bottom = 0.72
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(tick)

	# Proportional left/right active glow fills
	_slider_fill_l = ColorRect.new()
	_slider_fill_l.color = Color(0.10, 0.92, 1.0, 0.85)
	_slider_fill_l.position = Vector2(100, 26)
	_slider_fill_l.size = Vector2(0, 10)
	_slider_fill_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_slider_fill_l)

	_slider_fill_r = ColorRect.new()
	_slider_fill_r.color = Color(1.0, 0.32, 0.88, 0.85)
	_slider_fill_r.position = Vector2(100, 26)
	_slider_fill_r.size = Vector2(0, 10)
	_slider_fill_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_slider_fill_r)

	# Draggable glowing thumb puck
	_slider_thumb = ColorRect.new()
	_slider_thumb.color = Color(0.92, 0.98, 1.0, 0.98)
	_slider_thumb.size = Vector2(36, 36)
	_slider_thumb.position = Vector2(82, 14)
	_slider_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_slider_thumb)

	var sl_lbl := Label.new()
	sl_lbl.text = "SLIDE TO STEER"
	sl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl_lbl.anchor_left = 0.0
	sl_lbl.anchor_right = 1.0
	sl_lbl.anchor_top = 0.74
	sl_lbl.anchor_bottom = 1.0
	sl_lbl.add_theme_font_size_override("font_size", 11)
	sl_lbl.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0, 0.9))
	sl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sl_lbl)

	# Bottom-Right: Clean Speedometer + Nitro Bar + NITRO + Airborne FLIP
	var right_box := VBoxContainer.new()
	_right_box = right_box
	right_box.anchor_left = 1.0
	right_box.anchor_right = 1.0
	right_box.anchor_top = 1.0
	right_box.anchor_bottom = 1.0
	right_box.offset_left = -356
	right_box.offset_top = -152
	right_box.offset_right = -20
	right_box.offset_bottom = -16
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 8)
	add_child(right_box)

	# Airborne FLIP 360 button (appears right above NITRO when in the air!)
	var flip_row := HBoxContainer.new()
	flip_row.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_child(flip_row)

	_flip_btn = Button.new()
	_flip_btn.text = "FLIP 360"
	_flip_btn.custom_minimum_size = Vector2(124, 44)
	_style_button(_flip_btn, Color(0.55, 0.14, 0.62, 0.94), Color(1.0, 0.42, 0.96, 1.0), 17)
	_flip_btn.pressed.connect(func(): flip_requested.emit())
	_flip_btn.visible = false
	flip_row.add_child(_flip_btn)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	right_box.add_child(bot_row)

	# Rebuilt clean Speedometer panel (ZERO stray vertical white line!)
	var speed_panel := PanelContainer.new()
	speed_panel.custom_minimum_size = Vector2(204, 84)
	speed_panel.clip_contents = true
	speed_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.06, 0.15, 0.84), Color(0.0, 0.86, 1.0, 0.82), 12))
	bot_row.add_child(speed_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	speed_panel.add_child(sv)

	var top_sp := HBoxContainer.new()
	top_sp.add_theme_constant_override("separation", 8)
	sv.add_child(top_sp)

	_mph_lbl = Label.new()
	_mph_lbl.text = "0 MPH"
	_mph_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mph_lbl.add_theme_font_size_override("font_size", 26)
	_mph_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	top_sp.add_child(_mph_lbl)

	_gear_lbl = Label.new()
	_gear_lbl.text = "G1"
	_gear_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gear_lbl.add_theme_font_size_override("font_size", 21)
	_gear_lbl.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	top_sp.add_child(_gear_lbl)

	_nitro_bg = ColorRect.new()
	_nitro_bg.color = Color(0.11, 0.14, 0.26, 0.95)
	_nitro_bg.custom_minimum_size = Vector2(180, 14)
	_nitro_bg.clip_contents = true
	sv.add_child(_nitro_bg)

	_nitro_fill = ColorRect.new()
	_nitro_fill.color = Color(0.08, 0.88, 1.0)
	_nitro_fill.position = Vector2.ZERO
	_nitro_fill.size = Vector2(90, 14)
	_nitro_bg.add_child(_nitro_fill)

	var btn_nitro := Button.new()
	btn_nitro.text = "NITRO"
	btn_nitro.custom_minimum_size = Vector2(118, 84)
	_style_button(btn_nitro, Color(0.06, 0.28, 0.55, 0.90), Color(0.1, 0.92, 1.0, 0.95), 22)
	btn_nitro.button_down.connect(func(): touch_nitro = true)
	btn_nitro.button_up.connect(func(): touch_nitro = false)
	bot_row.add_child(btn_nitro)

func _on_slider_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_steer_mouse_down = mb.pressed
			if mb.pressed:
				_update_slider_from_local_x(mb.position.x)
			else:
				slider_steer = 0.0
	elif event is InputEventMouseMotion and _steer_mouse_down:
		var mm := event as InputEventMouseMotion
		_update_slider_from_local_x(mm.position.x)

func _update_slider_from_local_x(lx: float) -> void:
	var w := maxf(40.0, _slider_panel.size.x)
	var frac := ((lx / w) - 0.5) * 2.35
	slider_steer = clampf(frac, -1.0, 1.0)

func _build_banner() -> void:
	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_top = 86
	_banner_lbl.offset_left = -280
	_banner_lbl.offset_right = 280
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 24)
	_banner_lbl.add_theme_color_override("font_color", Color(0.35, 0.96, 1.0))
	_banner_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_banner_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_banner_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_lbl.visible = false
	add_child(_banner_lbl)

func _build_start_overlay() -> void:
	_start_panel = Control.new()
	_start_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_start_panel)

	var card := PanelContainer.new()
	_start_card = card
	card.anchor_left = 0.5; card.anchor_right = 0.5
	card.anchor_top = 0.5; card.anchor_bottom = 0.5
	card.offset_left = -290; card.offset_right = 290
	card.offset_top = -168; card.offset_bottom = 172
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.06, 0.16, 0.88), Color(0.0, 0.88, 1.0, 0.90), 16))
	_start_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	var title := Label.new()
	title.text = "SKY DROP GT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.92))
	vb.add_child(title)

	_start_balance_lbl = Label.new()
	_start_balance_lbl.text = "CR 400   |   DIA 10"
	_start_balance_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start_balance_lbl.add_theme_font_size_override("font_size", 14)
	_start_balance_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.72))
	vb.add_child(_start_balance_lbl)

	# 3 Track Selector Buttons
	var track_row := HBoxContainer.new()
	track_row.alignment = BoxContainer.ALIGNMENT_CENTER
	track_row.add_theme_constant_override("separation", 6)
	vb.add_child(track_row)
	var t_labels := ["1. SUNSET SKYWAY", "2. MEGA LOOP", "3. NEON CANYON"]
	for i in range(t_labels.size()):
		var tb := Button.new()
		tb.text = t_labels[i]
		_style_button(tb, Color(0.08, 0.12, 0.25, 0.9), Color(0.35, 0.65, 0.95, 0.7), 12)
		var tid := i
		tb.pressed.connect(func(): track_selected.emit(tid))
		track_row.add_child(tb)
		_track_btns.append(tb)

	# Reverse + GT Cup Mode row
	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 8)
	vb.add_child(opt_row)

	_rev_btn = Button.new()
	_rev_btn.text = "REVERSE: OFF"
	_style_button(_rev_btn, Color(0.08, 0.12, 0.25, 0.9), Color(0.35, 0.60, 0.90, 0.65), 12)
	_rev_btn.pressed.connect(func():
		if _save_ref != null:
			reverse_toggled.emit(not _save_ref.reverse_mode)
	)
	opt_row.add_child(_rev_btn)

	_cup_btn = Button.new()
	_cup_btn.text = "MODE: QUICK RACE"
	_style_button(_cup_btn, Color(0.08, 0.12, 0.25, 0.9), Color(0.35, 0.60, 0.90, 0.65), 12)
	_cup_btn.pressed.connect(func():
		var next_cup := _cup_btn.text.find("QUICK") != -1
		cup_mode_toggled.emit(next_cup)
	)
	opt_row.add_child(_cup_btn)

	# Active car + GARAGE + TAP TO RACE row
	_start_car_lbl = Label.new()
	_start_car_lbl.text = "CAR: APEX GT"
	_start_car_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start_car_lbl.add_theme_font_size_override("font_size", 13)
	_start_car_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	vb.add_child(_start_car_lbl)

	var cta_row := HBoxContainer.new()
	cta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cta_row.add_theme_constant_override("separation", 12)
	vb.add_child(cta_row)

	var gar_btn := Button.new()
	gar_btn.text = "GARAGE"
	gar_btn.custom_minimum_size = Vector2(150, 58)
	_style_button(gar_btn, Color(0.42, 0.14, 0.56, 0.95), Color(1.0, 0.42, 0.94, 1.0), 18)
	gar_btn.pressed.connect(func():
		_start_panel.visible = false
		_garage_panel.visible = true
		garage_opened.emit()
	)
	cta_row.add_child(gar_btn)

	var go_btn := Button.new()
	go_btn.text = "TAP TO RACE"
	go_btn.custom_minimum_size = Vector2(240, 58)
	_style_button(go_btn, Color(0.05, 0.52, 0.88, 0.96), Color(0.25, 0.96, 1.0, 1.0), 21)
	go_btn.pressed.connect(func():
		_start_panel.visible = false
		race_started.emit()
	)
	cta_row.add_child(go_btn)

	var hint := Label.new()
	hint.text = "SLIDE / A-D Steer  |  NITRO Boost  |  FLIP / F Mid-Air 360"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.75, 0.84, 0.96))
	vb.add_child(hint)

	_rotate_hint = Label.new()
	_rotate_hint.text = "Rotate phone sideways for full widescreen view"
	_rotate_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotate_hint.add_theme_font_size_override("font_size", 36)
	_rotate_hint.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_rotate_hint.visible = false
	_rotate_hint.anchor_left = 0.06
	_rotate_hint.anchor_right = 0.94
	_rotate_hint.anchor_top = 0.74
	_rotate_hint.anchor_bottom = 0.82
	_start_panel.add_child(_rotate_hint)

func _build_garage_overlay() -> void:
	_garage_panel = Control.new()
	_garage_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_garage_panel.visible = false
	add_child(_garage_panel)

	# Bottom compact customization deck so the 3D rotating turntable car is fully visible above!
	var card := PanelContainer.new()
	_garage_card = card
	card.anchor_left = 0.5; card.anchor_right = 0.5
	card.anchor_top = 1.0; card.anchor_bottom = 1.0
	card.offset_left = -360; card.offset_right = 360
	card.offset_top = -278; card.offset_bottom = -12
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.06, 0.16, 0.92), Color(1.0, 0.36, 0.90, 0.90), 14))
	_garage_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var gtitle := Label.new()
	gtitle.text = "GARAGE & UPGRADES"
	gtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gtitle.add_theme_font_size_override("font_size", 18)
	gtitle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.40))
	hdr.add_child(gtitle)

	_garage_bal_lbl = Label.new()
	_garage_bal_lbl.text = "CR 400 | DIA 10"
	_garage_bal_lbl.add_theme_font_size_override("font_size", 14)
	_garage_bal_lbl.add_theme_color_override("font_color", Color(0.40, 0.98, 0.72))
	hdr.add_child(_garage_bal_lbl)

	var back_btn := Button.new()
	back_btn.text = "BACK TO RACE"
	_style_button(back_btn, Color(0.05, 0.48, 0.84, 0.95), Color(0.25, 0.95, 1.0, 1.0), 13)
	back_btn.pressed.connect(func():
		_garage_panel.visible = false
		_start_panel.visible = true
		garage_closed.emit()
	)
	hdr.add_child(back_btn)

	# Row 1: Car Selector + Unlock/Equip/Test Drive
	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 5)
	vb.add_child(car_row)
	for entry in SaveManager.CAR_CATALOG:
		var cid: String = entry["id"]
		var cb := Button.new()
		cb.text = str(entry["name"])
		_style_button(cb, Color(0.08, 0.12, 0.25, 0.9), Color(0.35, 0.60, 0.90, 0.65), 11)
		cb.pressed.connect(func():
			_garage_preview_id = cid
			_refresh_garage_ui()
			garage_car_previewed.emit(cid)
		)
		car_row.add_child(cb)
		_garage_car_btns[cid] = cb

	_garage_action_btn = Button.new()
	_garage_action_btn.text = "EQUIPPED"
	_style_button(_garage_action_btn, Color(0.08, 0.50, 0.32, 0.95), Color(0.30, 1.0, 0.65, 1.0), 11)
	_garage_action_btn.pressed.connect(func(): garage_car_unlock_or_select.emit(_garage_preview_id, false))
	car_row.add_child(_garage_action_btn)

	_garage_test_btn = Button.new()
	_garage_test_btn.text = "TEST DRIVE"
	_style_button(_garage_test_btn, Color(0.50, 0.26, 0.06, 0.95), Color(1.0, 0.72, 0.18, 1.0), 11)
	_garage_test_btn.pressed.connect(func():
		_garage_panel.visible = false
		garage_car_unlock_or_select.emit(_garage_preview_id, true)
	)
	car_row.add_child(_garage_test_btn)

	# Row 2: Paint Swatches
	var paint_row := HBoxContainer.new()
	paint_row.add_theme_constant_override("separation", 5)
	vb.add_child(paint_row)
	var plbl := Label.new(); plbl.text = "PAINT:"; plbl.add_theme_font_size_override("font_size", 12); paint_row.add_child(plbl)
	for i in range(SaveManager.PAINT_PALETTE.size()):
		var p: Dictionary = SaveManager.PAINT_PALETTE[i]
		var pb := Button.new()
		pb.text = str(p["name"])
		var c: Color = p["color"]
		_style_button(pb, c.darkened(0.25), c.lightened(0.2), 10)
		var idx := i
		pb.pressed.connect(func(): garage_custom_changed.emit("paint_idx", idx))
		paint_row.add_child(pb)

	# Row 3: Flame + Underglow
	var fx_row := HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 5)
	vb.add_child(fx_row)
	var flbl := Label.new(); flbl.text = "FLAME:"; flbl.add_theme_font_size_override("font_size", 12); fx_row.add_child(flbl)
	var f_short := ["BLUE", "MAGENTA", "GOLD", "EMERALD"]
	for i in range(f_short.size()):
		var fb := Button.new()
		fb.text = f_short[i]
		var fc: Color = SaveManager.FLAME_PALETTE[i]["color"]
		_style_button(fb, fc.darkened(0.35), fc, 10)
		var idx := i
		fb.pressed.connect(func(): garage_custom_changed.emit("flame_idx", idx))
		fx_row.add_child(fb)

	var glbl := Label.new(); glbl.text = "  GLOW:"; glbl.add_theme_font_size_override("font_size", 12); fx_row.add_child(glbl)
	var g_short := ["OFF", "CYAN", "PINK", "GOLD", "GREEN"]
	for i in range(g_short.size()):
		var gb := Button.new()
		gb.text = g_short[i]
		var gc: Color = SaveManager.UNDERGLOW_PALETTE[i]["color"]
		var bg := Color(0.14, 0.16, 0.24) if i == 0 else gc.darkened(0.35)
		var bd := Color(0.5, 0.55, 0.68) if i == 0 else gc
		_style_button(gb, bg, bd, 10)
		var idx := i
		gb.pressed.connect(func(): garage_custom_changed.emit("underglow_idx", idx))
		fx_row.add_child(gb)

	# Row 4: Rims + Performance Upgrades
	var upg_row := HBoxContainer.new()
	upg_row.add_theme_constant_override("separation", 5)
	vb.add_child(upg_row)
	var rlbl := Label.new(); rlbl.text = "RIMS:"; rlbl.add_theme_font_size_override("font_size", 12); upg_row.add_child(rlbl)
	var r_short := ["CHROME", "BLACK", "GOLD", "CYAN"]
	for i in range(r_short.size()):
		var rb := Button.new()
		rb.text = r_short[i]
		var rc: Color = SaveManager.RIM_PALETTE[i]["color"]
		_style_button(rb, rc.darkened(0.45), rc, 10)
		var idx := i
		rb.pressed.connect(func(): garage_custom_changed.emit("rim_idx", idx))
		upg_row.add_child(rb)

	var ulbl := Label.new(); ulbl.text = "  UPG:"; ulbl.add_theme_font_size_override("font_size", 12); upg_row.add_child(ulbl)
	for st in [["speed", "SPEED"], ["grip", "GRIP"], ["nitro", "NITRO"]]:
		var ub := Button.new()
		ub.text = "%s Lv0 (150)" % st[1]
		_style_button(ub, Color(0.08, 0.24, 0.44, 0.94), Color(0.20, 0.92, 1.0, 0.95), 10)
		var sname: String = st[0]
		ub.pressed.connect(func(): garage_upgrade_requested.emit(sname))
		upg_row.add_child(ub)
		_garage_upg_btns[sname] = ub

func _refresh_garage_ui() -> void:
	if _save_ref == null or _garage_bal_lbl == null:
		return
	_garage_bal_lbl.text = "CR %d  |  DIA %d" % [_save_ref.credits, _save_ref.diamonds]
	for cid in _garage_car_btns.keys():
		var b: Button = _garage_car_btns[cid]
		var active: bool = (cid == _garage_preview_id)
		var owned: bool = _save_ref.is_unlocked(cid)
		_style_button(
			b,
			Color(0.08, 0.42, 0.78, 0.96) if active else (Color(0.08, 0.18, 0.28, 0.9) if owned else Color(0.14, 0.10, 0.18, 0.85)),
			Color(0.20, 0.96, 1.0, 1.0) if active else Color(0.35, 0.60, 0.88, 0.65),
			11
		)
	var is_owned := _save_ref.is_unlocked(_garage_preview_id)
	var is_sel := (_garage_preview_id == _save_ref.selected_car)
	if is_sel and is_owned:
		_garage_action_btn.text = "EQUIPPED"
	elif is_owned:
		_garage_action_btn.text = "EQUIP"
	else:
		_garage_action_btn.text = "BUY %d CR" % _save_ref.get_car_price(_garage_preview_id)
	_garage_test_btn.visible = not is_owned

	var u := _save_ref.get_upgrades(_garage_preview_id)
	for st in [["speed", "SPD"], ["grip", "GRP"], ["nitro", "NTR"]]:
		var sname: String = st[0]
		var lvl := int(u.get(sname, 0))
		var ub: Button = _garage_upg_btns[sname]
		if lvl >= 3:
			ub.text = "%s MAX" % st[1]
		else:
			ub.text = "%s Lv%d (%d)" % [st[1], lvl, SaveManager.UPGRADE_COSTS[lvl]]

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
	card.offset_top = -110; card.offset_bottom = 110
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
	card.offset_left = -240; card.offset_right = 240
	card.offset_top = -145; card.offset_bottom = 145
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.08, 0.18, 0.95), Color(1.0, 0.82, 0.18, 0.95), 16))
	_finish_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_finish_title = Label.new()
	_finish_title.text = "FINISH!"
	_finish_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_title.add_theme_font_size_override("font_size", 32)
	_finish_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	vb.add_child(_finish_title)

	_finish_stats = Label.new()
	_finish_stats.text = "1ST PLACE | 0.0s | DIA 0"
	_finish_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_stats.add_theme_font_size_override("font_size", 17)
	vb.add_child(_finish_stats)

	_finish_cup_lbl = Label.new()
	_finish_cup_lbl.text = ""
	_finish_cup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_cup_lbl.add_theme_font_size_override("font_size", 14)
	_finish_cup_lbl.add_theme_color_override("font_color", Color(0.50, 0.95, 1.0))
	_finish_cup_lbl.visible = false
	vb.add_child(_finish_cup_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	_finish_primary_btn = Button.new()
	_finish_primary_btn.text = "RACE AGAIN"
	_finish_primary_btn.custom_minimum_size = Vector2(180, 46)
	_style_button(_finish_primary_btn, Color(0.06, 0.52, 0.88, 0.95), Color(0.25, 0.95, 1.0, 1.0), 18)
	_finish_primary_btn.pressed.connect(func():
		_finish_panel.visible = false
		if _is_cup_next:
			next_cup_race_requested.emit()
		else:
			restart_requested.emit()
	)
	btn_row.add_child(_finish_primary_btn)

	_finish_home_btn = Button.new()
	_finish_home_btn.text = "MENU / GARAGE"
	_finish_home_btn.custom_minimum_size = Vector2(160, 46)
	_style_button(_finish_home_btn, Color(0.38, 0.12, 0.48, 0.94), Color(1.0, 0.42, 0.92, 0.95), 15)
	_finish_home_btn.pressed.connect(func():
		_finish_panel.visible = false
		_start_panel.visible = true
		refresh_menus()
	)
	btn_row.add_child(_finish_home_btn)

func _input(event: InputEvent) -> void:
	# Multi-touch analog slide-to-steer on bottom-left slider OR anywhere on left half of screen!
	if _start_panel.visible or _garage_panel.visible or _pause_panel.visible or _finish_panel.visible:
		return
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var vp_w := get_viewport().get_visible_rect().size.x
		if ev.pressed and ev.position.x < vp_w * 0.50 and ev.position.y > 76.0 and _steer_touch_idx == -1:
			_steer_touch_idx = ev.index
			_steer_origin_x = ev.position.x
			# If touching directly inside the slider box, map directly to slider position
			if _slider_panel != null and _slider_panel.get_global_rect().has_point(ev.position):
				var gr := _slider_panel.get_global_rect()
				slider_steer = clampf((((ev.position.x - gr.position.x) / maxf(20.0, gr.size.x)) - 0.5) * 2.35, -1.0, 1.0)
			else:
				slider_steer = 0.0
		elif not ev.pressed and ev.index == _steer_touch_idx:
			_steer_touch_idx = -1
			slider_steer = 0.0
	elif event is InputEventScreenDrag and _steer_touch_idx != -1:
		var ev := event as InputEventScreenDrag
		if ev.index == _steer_touch_idx:
			if _slider_panel != null and _slider_panel.get_global_rect().grow(36.0).has_point(ev.position):
				var gr := _slider_panel.get_global_rect()
				slider_steer = clampf((((ev.position.x - gr.position.x) / maxf(20.0, gr.size.x)) - 0.5) * 2.35, -1.0, 1.0)
			else:
				slider_steer = clampf((ev.position.x - _steer_origin_x) / 72.0, -1.0, 1.0)

func show_banner(text: String, duration: float = 1.4) -> void:
	_banner_lbl.text = text
	_banner_lbl.visible = true
	_banner_timer = duration

func set_paused_ui(is_paused: bool) -> void:
	_pause_panel.visible = is_paused

func set_start_visible(v: bool) -> void:
	_start_panel.visible = v
	if v:
		_garage_panel.visible = false
		refresh_menus()

func set_garage_visible(v: bool) -> void:
	_garage_panel.visible = v
	if v:
		_start_panel.visible = false
		_refresh_garage_ui()

func show_finish(rank_text: String, race_time: float, diamonds: int, cr_earned: int, cup_text: String = "", has_next_cup: bool = false, next_btn_text: String = "RACE AGAIN") -> void:
	_finish_title.text = "GT CUP COMPLETE!" if (cup_text != "" and not has_next_cup) else "FINISH!"
	_finish_stats.text = "%s  |  %.1fs  |  DIA +%d  |  +%d CR" % [rank_text, race_time, diamonds, cr_earned]
	_finish_cup_lbl.text = cup_text
	_finish_cup_lbl.visible = (cup_text != "")
	_is_cup_next = has_next_cup
	_finish_primary_btn.text = next_btn_text
	_finish_panel.visible = true

func update_hud(
	dt: float,
	mph: float,
	gear: int,
	nitro: float,
	nitro_cap: float,
	nitro_active: bool,
	airborne: bool,
	rank: int,
	total: int,
	diamonds: int,
	credits: int,
	player_prog: float,
	rival_progs: Array
) -> void:
	var ord := ["1ST", "2ND", "3RD", "4TH"]
	_pos_lbl.text = "%s / %d" % [ord[clampi(rank - 1, 0, 3)], total]
	_dia_lbl.text = "DIA %d" % diamonds
	_cr_lbl.text = "CR %d" % credits
	_mph_lbl.text = "%d MPH" % int(round(mph))
	_gear_lbl.text = "G%d" % clampi(gear, 1, 7)

	# Clean explicit-width Nitro bar (zero stray lines!)
	var frac := clampf(nitro / maxf(1.0, nitro_cap), 0.0, 1.0)
	var bg_w := maxf(10.0, _nitro_bg.size.x)
	_nitro_fill.position = Vector2.ZERO
	_nitro_fill.size = Vector2(bg_w * frac, _nitro_bg.size.y)
	_nitro_fill.color = Color(0.22, 0.96, 1.0) if not nitro_active else Color(1.0, 0.35, 0.92)
	_speed_lines.visible = nitro_active

	if _flip_btn != null:
		_flip_btn.visible = airborne and not _start_panel.visible and not _garage_panel.visible and not _finish_panel.visible

	# Animate analog slider thumb & proportional glow bars
	if _slider_thumb != null and _slider_panel != null:
		var inner_w := maxf(80.0, _slider_panel.size.x - 20.0)
		var center_x := inner_w * 0.5
		var travel := inner_w * 0.38
		var thumb_x := center_x + slider_steer * travel - _slider_thumb.size.x * 0.5
		_slider_thumb.position = Vector2(thumb_x, 12.0)
		_slider_thumb.color = Color(0.20, 0.96, 1.0) if slider_steer < -0.08 else (Color(1.0, 0.36, 0.90) if slider_steer > 0.08 else Color(0.92, 0.98, 1.0))
		if slider_steer < -0.02:
			var w := absf(slider_steer) * travel
			_slider_fill_l.position = Vector2(center_x - w, 26.0)
			_slider_fill_l.size = Vector2(w, 8.0)
			_slider_fill_r.size = Vector2(0, 8.0)
		elif slider_steer > 0.02:
			var w := absf(slider_steer) * travel
			_slider_fill_r.position = Vector2(center_x, 26.0)
			_slider_fill_r.size = Vector2(w, 8.0)
			_slider_fill_l.size = Vector2(0, 8.0)
		else:
			_slider_fill_l.size = Vector2(0, 8.0)
			_slider_fill_r.size = Vector2(0, 8.0)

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

func _probe_safe_insets() -> void:
	if _safe_probed or not OS.has_feature("web"):
		return
	_safe_probed = true
	var res = JavaScriptBridge.eval("(function(){try{var d=document.createElement('div');d.style.cssText='position:fixed;left:env(safe-area-inset-left,0px);right:env(safe-area-inset-right,0px);visibility:hidden;';document.body.appendChild(d);var cs=getComputedStyle(d);var l=parseFloat(cs.left)||0;var r=parseFloat(cs.right)||0;d.remove();return l+','+r;}catch(e){return '0,0';}})()")
	if res is String:
		var parts := (res as String).split(",")
		if parts.size() == 2:
			_safe_left_css = float(parts[0])
			_safe_right_css = float(parts[1])

func _css_viewport() -> Vector2:
	if OS.has_feature("web"):
		var w = JavaScriptBridge.eval("window.innerWidth")
		var h = JavaScriptBridge.eval("window.innerHeight")
		if (w is int or w is float) and (h is int or h is float) and float(w) > 1.0 and float(h) > 1.0:
			return Vector2(float(w), float(h))
	var win := DisplayServer.window_get_size()
	return Vector2(float(win.x), float(win.y))

func _apply_responsive_scale() -> void:
	_probe_safe_insets()
	var css := _css_viewport()
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0 or vp.y < 2.0 or css.x < 2.0:
		return
	var screen_scale := css.x / vp.x
	var portrait := css.y > css.x
	var is_mobile_landscape := (not portrait) and css.x <= 960.0 and (css.x / maxf(1.0, css.y)) >= 1.5

	# Enforce generous Dynamic Island / notch safe-area margin in mobile landscape (>= 52 CSS px!)
	var min_side_css := 52.0 if is_mobile_landscape else 14.0
	var pad_l_vp := int(round(maxf(_safe_left_css, min_side_css) / maxf(0.05, screen_scale)))
	var pad_r_vp := int(round(maxf(_safe_right_css, min_side_css) / maxf(0.05, screen_scale)))

	var desired := 60.0 / maxf(1.0, 74.0 * screen_scale)
	desired = clampf(desired, 1.0, 3.2)
	if portrait:
		desired = minf(desired, 1.68)
	_ui_scale = desired

	if _steer_box != null:
		_steer_box.offset_left = pad_l_vp
		_steer_box.offset_right = pad_l_vp + 220
		_steer_box.pivot_offset = Vector2(0.0, _steer_box.size.y)
		_steer_box.scale = Vector2(desired, desired)
	if _right_box != null:
		_right_box.offset_right = -pad_r_vp
		_right_box.offset_left = -pad_r_vp - 336
		_right_box.pivot_offset = Vector2(_right_box.size.x, _right_box.size.y)
		_right_box.scale = Vector2(desired, desired)

	var top_scale := 2.65 if portrait else clampf(desired, 1.0, 1.85)
	if _top_bar != null:
		if _prog_panel != null:
			_prog_panel.visible = not portrait
		if _cr_lbl != null:
			_cr_lbl.visible = not portrait
		_top_bar.add_theme_constant_override("margin_left", int(round(float(pad_l_vp) / top_scale)))
		_top_bar.add_theme_constant_override("margin_right", int(round(float(pad_r_vp) / top_scale)))
		_top_bar.pivot_offset = Vector2.ZERO
		_top_bar.scale = Vector2(top_scale, top_scale)
		_top_bar.offset_right = vp.x * (1.0 / top_scale - 1.0)
		_top_bar.position.y = 0.0

	# Position callout banner strictly BELOW the scaled top progress bar (ZERO overlap!)
	if _banner_lbl != null and _top_bar != null:
		var top_bottom := maxf(54.0, _top_bar.size.y) * top_scale
		_banner_lbl.offset_top = top_bottom + 14.0
		_banner_lbl.pivot_offset = Vector2(_banner_lbl.size.x * 0.5, 0.0)
		var bscale := clampf(desired * 0.92, 1.0, 2.0)
		_banner_lbl.scale = Vector2(bscale, bscale)

	if _rotate_hint != null:
		_rotate_hint.visible = portrait and _start_panel != null and _start_panel.visible
	if _tilt_btn != null:
		_tilt_btn.visible = not portrait
	if _mute_btn != null:
		_mute_btn.visible = not portrait

	if _start_card != null:
		var card_scale := 1.0
		if portrait:
			var fit := (css.x * 0.92) / maxf(1.0, 580.0 * screen_scale)
			card_scale = clampf(fit, 1.0, 2.4)
		_start_card.pivot_offset = _start_card.size * 0.5
		_start_card.scale = Vector2(card_scale, card_scale)

	if _garage_card != null:
		var g_fit := (css.x * 0.94) / maxf(1.0, 720.0 * screen_scale)
		var g_scale := clampf(g_fit, 0.78, 1.35)
		_garage_card.pivot_offset = Vector2(_garage_card.size.x * 0.5, _garage_card.size.y)
		_garage_card.scale = Vector2(g_scale, g_scale)
