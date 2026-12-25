extends CanvasLayer
class_name GameHUD

signal race_started()
signal pause_toggled()
signal restart_requested()
signal track_selected(track_id: int)
signal reverse_toggled(enabled: bool)
signal cup_mode_toggled(enabled: bool)
signal next_cup_race_requested()
signal stunt_requested(kind: String)
signal surge_requested()
signal tilt_toggled(enabled: bool)
signal mute_toggled(muted: bool)
signal garage_opened()
signal garage_closed()
signal garage_car_previewed(car_id: String)
signal garage_car_unlock_or_select(car_id: String, test_drive: bool)
signal garage_custom_changed(field: String, idx: int)
signal garage_upgrade_requested(stat_name: String)

var steer_value: float = 0.0
var nitro_held: bool = false
var brake_held: bool = false
var rev_held: bool = false
var tilt_enabled: bool = false
var muted: bool = false

var _save: SaveManager
var _track_names: Array[String] = [
	"Sky Drop Highway", "Sunset Canyon Run", "Neon Cloud Sprint", "Alpine Glacier Drop",
	"Volcano Ridge Circuit", "Emerald Coast Skyway", "Stormfront Spire", "Starlight Orbital"
]

var _root: Control
var _speed_lines: Control
var _surge_flash: ColorRect
var _surge_flash_alpha: float = 0.0

var _top_bar: Control
var _rank_lbl: Label
var _timer_lbl: Label
var _cr_lbl: Label
var _prog_bg: ColorRect
var _prog_fill: ColorRect
var _prog_pct_lbl: Label
var _tilt_btn: Button
var _mute_btn: Button
var _pause_btn: Button

var _bottom_hud: Control
var _left_box: Control
var _right_box: VBoxContainer
var _slider_panel: PanelContainer
var _slider_inner: Control
var _slider_fill_l: ColorRect
var _slider_fill_r: ColorRect
var _slider_thumb: ColorRect
var _slider_touch_id: int = -1
var _slider_mouse_down: bool = false
var _slider_target: float = 0.0

var _mph_lbl: Label
var _gear_lbl: Label
var _nitro_bar_bg: ColorRect
var _nitro_bar_fill: ColorRect
var _nitro_btn: Button
var _surge_btn: Button
var _rev_btn: Button
var _nitro_btn_down: bool = false
var _rev_btn_down: bool = false
var _surge_ready_style: StyleBoxFlat
var _surge_dim_style: StyleBoxFlat

var _stunt_cluster: VBoxContainer
var _barrel_btn: Button
var _front_btn: Button
var _back_btn: Button

var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_timer: float = 0.0

var _start_overlay: Control
var _start_card: PanelContainer
var _track_btns: Array[Button] = []
var _reverse_btn: Button
var _cup_btn: Button
var _start_cr_lbl: Label
var _start_car_lbl: Label

var _garage_overlay: Control
var _garage_panel: PanelContainer
var _garage_cr_lbl: Label
var _garage_car_name_lbl: Label
var _garage_car_tag_lbl: Label
var _garage_action_btn: Button
var _garage_test_btn: Button
var _garage_tab: String = "cars"
var _garage_preview_car: String = "apex-gt"
var _garage_tab_btns: Dictionary = {}
var _garage_content_box: VBoxContainer

var _pause_overlay: Control
var _finish_overlay: Control
var _fin_title_lbl: Label
var _fin_time_lbl: Label
var _fin_rewards_lbl: Label
var _fin_cup_lbl: Label
var _fin_next_btn: Button

var _safe_left: float = 12.0
var _safe_right: float = 12.0
var _safe_top: float = 8.0
var _safe_bottom: float = 42.0
var _racing_active: bool = false
var _garage_visible: bool = false
var _start_visible: bool = true

func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_speed_lines()
	_build_top_bar()
	_build_bottom_hud()
	_build_stunt_cluster()
	_build_banner()
	_build_start_overlay()
	_build_garage_overlay()
	_build_pause_overlay()
	_build_finish_overlay()

	_probe_safe_insets()
	_apply_responsive_layout()
	set_start_visible(true)

func bind_save(save_mgr: SaveManager) -> void:
	_save = save_mgr
	_garage_preview_car = _save.selected_car
	refresh_menus()

func reset_slider() -> void:
	_slider_touch_id = -1
	_slider_mouse_down = false
	_slider_target = 0.0
	steer_value = 0.0
	nitro_held = false
	_nitro_btn_down = false
	brake_held = false
	rev_held = false
	_rev_btn_down = false

func format_time(sec: float) -> String:
	var s := maxf(0.0, sec)
	var mins := int(s / 60.0)
	var rem := s - float(mins) * 60.0
	return "%02d:%04.1f" % [mins, rem]

func get_hud_timer_text() -> String:
	return _timer_lbl.text if _timer_lbl != null else "00:00.0"

func get_finish_timer_text() -> String:
	return _fin_time_lbl.text if _fin_time_lbl != null else ""

func has_diamond_ui() -> bool:
	return false

func is_racing_hud_hidden() -> bool:
	return (not _top_bar.visible) and (not _bottom_hud.visible) and (not _stunt_cluster.visible)

func are_stunt_buttons_visible() -> bool:
	return _stunt_cluster != null and _stunt_cluster.visible

func flash_surge() -> void:
	_surge_flash_alpha = 0.62

func _make_pill_style(bg: Color, border: Color, radius: int = 10, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _style_button(btn: Button, bg: Color, border: Color, font_sz: int = 15, radius: int = 10) -> void:
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(0.97, 0.99, 1.0))
	btn.add_theme_stylebox_override("normal", _make_pill_style(bg, border, radius))
	btn.add_theme_stylebox_override("hover", _make_pill_style(bg.lightened(0.14), border.lightened(0.15), radius))
	btn.add_theme_stylebox_override("pressed", _make_pill_style(bg.darkened(0.15), Color(1, 1, 1), radius))
	btn.focus_mode = Control.FOCUS_NONE

func _build_speed_lines() -> void:
	_speed_lines = Control.new()
	_speed_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines.modulate = Color(1, 1, 1, 0.0)
	_root.add_child(_speed_lines)

	# Crisp radial edge speed streaks
	for i in range(14):
		var ang := (float(i) / 14.0) * TAU
		var line := ColorRect.new()
		line.color = Color(0.18, 0.94, 1.0, 0.55) if (i % 2 == 0) else Color(1.0, 0.36, 0.88, 0.45)
		line.size = Vector2(220.0, 3.0)
		line.pivot_offset = Vector2(0.0, 1.5)
		line.rotation = ang
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.set_meta("ang", ang)
		_speed_lines.add_child(line)

	_surge_flash = ColorRect.new()
	_surge_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_surge_flash.color = Color(0.16, 0.88, 1.0, 0.0)
	_surge_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_surge_flash)

func _build_top_bar() -> void:
	_top_bar = Control.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.custom_minimum_size = Vector2(0, 74)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_bar)

	# Left cluster: Rank + Frozen-safe Timer + Credits (NO diamonds!)
	var left_pill := PanelContainer.new()
	left_pill.name = "LeftPill"
	left_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.07, 0.16, 0.84), Color(0.10, 0.88, 1.0, 0.78), 12))
	left_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(left_pill)

	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 12)
	lh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_pill.add_child(lh)

	_rank_lbl = Label.new()
	_rank_lbl.text = "1ST / 4"
	_rank_lbl.add_theme_font_size_override("font_size", 20)
	_rank_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.20))
	_rank_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lh.add_child(_rank_lbl)

	_timer_lbl = Label.new()
	_timer_lbl.text = "00:00.0"
	_timer_lbl.add_theme_font_size_override("font_size", 18)
	_timer_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lh.add_child(_timer_lbl)

	_cr_lbl = Label.new()
	_cr_lbl.text = "450 CR"
	_cr_lbl.add_theme_font_size_override("font_size", 16)
	_cr_lbl.add_theme_color_override("font_color", Color(0.20, 0.96, 0.64))
	_cr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lh.add_child(_cr_lbl)

	# Center progress bar
	var mid_box := PanelContainer.new()
	mid_box.name = "MidBar"
	mid_box.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.07, 0.16, 0.78), Color(0.96, 0.22, 0.84, 0.65), 10))
	mid_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(mid_box)

	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 8)
	mh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_box.add_child(mh)

	_prog_bg = ColorRect.new()
	_prog_bg.color = Color(0.14, 0.18, 0.30, 0.9)
	_prog_bg.custom_minimum_size = Vector2(150, 10)
	_prog_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mh.add_child(_prog_bg)

	_prog_fill = ColorRect.new()
	_prog_fill.color = Color(0.10, 0.94, 1.0)
	_prog_fill.anchor_top = 0.0
	_prog_fill.anchor_bottom = 1.0
	_prog_fill.anchor_left = 0.0
	_prog_fill.anchor_right = 0.0
	_prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prog_bg.add_child(_prog_fill)

	_prog_pct_lbl = Label.new()
	_prog_pct_lbl.text = "0%"
	_prog_pct_lbl.add_theme_font_size_override("font_size", 13)
	_prog_pct_lbl.add_theme_color_override("font_color", Color(0.85, 0.96, 1.0))
	_prog_pct_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mh.add_child(_prog_pct_lbl)

	# Right buttons: TILT, SOUND, PAUSE
	var rh := HBoxContainer.new()
	rh.name = "RightBtns"
	rh.add_theme_constant_override("separation", 6)
	_top_bar.add_child(rh)

	_tilt_btn = Button.new()
	_tilt_btn.text = "TILT"
	_style_button(_tilt_btn, Color(0.08, 0.12, 0.24, 0.88), Color(0.14, 0.84, 1.0, 0.7), 13, 8)
	_tilt_btn.pressed.connect(func():
		tilt_enabled = not tilt_enabled
		_tilt_btn.text = "TILT ON" if tilt_enabled else "TILT"
		tilt_toggled.emit(tilt_enabled)
	)
	rh.add_child(_tilt_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX"
	_style_button(_mute_btn, Color(0.08, 0.12, 0.24, 0.88), Color(0.14, 0.84, 1.0, 0.7), 13, 8)
	_mute_btn.pressed.connect(func():
		muted = not muted
		_mute_btn.text = "MUTED" if muted else "SFX"
		mute_toggled.emit(muted)
	)
	rh.add_child(_mute_btn)

	_pause_btn = Button.new()
	_pause_btn.text = "PAUSE"
	_style_button(_pause_btn, Color(0.18, 0.08, 0.24, 0.88), Color(1.0, 0.28, 0.82, 0.8), 13, 8)
	_pause_btn.pressed.connect(func(): pause_toggled.emit())
	rh.add_child(_pause_btn)

func _build_bottom_hud() -> void:
	_bottom_hud = Control.new()
	_bottom_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bottom_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_hud)

	# Bottom-Left: Bulletproof Analog SLIDE TO STEER
	_left_box = Control.new()
	_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_hud.add_child(_left_box)

	_slider_panel = PanelContainer.new()
	_slider_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slider_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.07, 0.16, 0.86), Color(0.10, 0.90, 1.0, 0.85), 18))
	_slider_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_box.add_child(_slider_panel)

	_slider_inner = Control.new()
	_slider_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_panel.add_child(_slider_inner)

	var rail := ColorRect.new()
	rail.color = Color(0.24, 0.46, 0.72, 0.62)
	rail.anchor_left = 0.06
	rail.anchor_right = 0.94
	rail.anchor_top = 0.36
	rail.anchor_bottom = 0.54
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_inner.add_child(rail)

	var tick := ColorRect.new()
	tick.color = Color(1.0, 1.0, 1.0, 0.72)
	tick.anchor_left = 0.492
	tick.anchor_right = 0.508
	tick.anchor_top = 0.22
	tick.anchor_bottom = 0.68
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_inner.add_child(tick)

	_slider_fill_l = ColorRect.new()
	_slider_fill_l.color = Color(0.10, 0.92, 1.0, 0.90)
	_slider_fill_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_inner.add_child(_slider_fill_l)

	_slider_fill_r = ColorRect.new()
	_slider_fill_r.color = Color(1.0, 0.30, 0.86, 0.90)
	_slider_fill_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_inner.add_child(_slider_fill_r)

	_slider_thumb = ColorRect.new()
	_slider_thumb.color = Color(0.98, 0.99, 1.0, 1.0)
	_slider_thumb.size = Vector2(36, 36)
	_slider_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_inner.add_child(_slider_thumb)

	var sl_lbl := Label.new()
	sl_lbl.text = "SLIDE TO STEER"
	sl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl_lbl.anchor_left = 0.0
	sl_lbl.anchor_right = 1.0
	sl_lbl.anchor_top = 0.72
	sl_lbl.anchor_bottom = 1.0
	sl_lbl.add_theme_font_size_override("font_size", 11)
	sl_lbl.add_theme_color_override("font_color", Color(0.72, 0.94, 1.0, 0.95))
	sl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_inner.add_child(sl_lbl)

	# Bottom-Right: Clean Speedometer + Nitro Bar + SURGE & NITRO Buttons
	_right_box = VBoxContainer.new()
	_right_box.add_theme_constant_override("separation", 6)
	_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_hud.add_child(_right_box)

	var speed_panel := PanelContainer.new()
	speed_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.07, 0.16, 0.86), Color(0.10, 0.90, 1.0, 0.75), 14))
	speed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_box.add_child(speed_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_panel.add_child(sv)

	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(sh)

	_mph_lbl = Label.new()
	_mph_lbl.text = "0 MPH"
	_mph_lbl.add_theme_font_size_override("font_size", 24)
	_mph_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	_mph_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mph_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.add_child(_mph_lbl)

	_gear_lbl = Label.new()
	_gear_lbl.text = "G1"
	_gear_lbl.add_theme_font_size_override("font_size", 16)
	_gear_lbl.add_theme_color_override("font_color", Color(0.12, 0.92, 1.0))
	_gear_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.add_child(_gear_lbl)

	_nitro_bar_bg = ColorRect.new()
	_nitro_bar_bg.color = Color(0.12, 0.16, 0.28, 0.95)
	_nitro_bar_bg.custom_minimum_size = Vector2(210, 12)
	_nitro_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(_nitro_bar_bg)

	_nitro_bar_fill = ColorRect.new()
	_nitro_bar_fill.color = Color(0.10, 0.86, 1.0)
	_nitro_bar_fill.anchor_left = 0.0
	_nitro_bar_fill.anchor_top = 0.0
	_nitro_bar_fill.anchor_bottom = 1.0
	_nitro_bar_fill.anchor_right = 0.55
	_nitro_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nitro_bar_bg.add_child(_nitro_bar_fill)

	# 35% Surge threshold marker on the Nitro bar
	var surge_tick := ColorRect.new()
	surge_tick.color = Color(1.0, 0.85, 0.20, 0.9)
	surge_tick.anchor_left = 0.345
	surge_tick.anchor_right = 0.36
	surge_tick.anchor_top = 0.0
	surge_tick.anchor_bottom = 1.0
	surge_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nitro_bar_bg.add_child(surge_tick)

	# Big Color-Coded Driving Row: REV (Amber/Slate) + SURGE (Magenta/Orange) + NITRO (Electric Blue)
	var boost_row := HBoxContainer.new()
	boost_row.name = "BoostRow"
	boost_row.add_theme_constant_override("separation", 10)
	_right_box.add_child(boost_row)

	_surge_ready_style = _make_pill_style(Color(0.92, 0.18, 0.48, 0.98), Color(1.0, 0.78, 0.18), 16, 3)
	_surge_dim_style = _make_pill_style(Color(0.18, 0.14, 0.26, 0.78), Color(0.50, 0.38, 0.62, 0.65), 16, 2)

	_rev_btn = Button.new()
	_rev_btn.text = "REV"
	_rev_btn.custom_minimum_size = Vector2(88, 66)
	_rev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_rev_btn, Color(0.32, 0.26, 0.14, 0.96), Color(1.0, 0.74, 0.22), 18, 16)
	_rev_btn.button_down.connect(func(): _rev_btn_down = true)
	_rev_btn.button_up.connect(func(): _rev_btn_down = false)
	boost_row.add_child(_rev_btn)

	_surge_btn = Button.new()
	_surge_btn.text = "SURGE"
	_surge_btn.custom_minimum_size = Vector2(124, 66)
	_surge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_surge_btn, Color(0.92, 0.18, 0.48, 0.98), Color(1.0, 0.78, 0.18), 18, 16)
	_surge_btn.pressed.connect(func(): surge_requested.emit())
	boost_row.add_child(_surge_btn)

	_nitro_btn = Button.new()
	_nitro_btn.text = "NITRO"
	_nitro_btn.custom_minimum_size = Vector2(138, 66)
	_nitro_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_nitro_btn, Color(0.05, 0.48, 0.96, 0.98), Color(0.28, 0.96, 1.0), 20, 16)
	_nitro_btn.button_down.connect(func(): _nitro_btn_down = true)
	_nitro_btn.button_up.connect(func(): _nitro_btn_down = false)
	boost_row.add_child(_nitro_btn)

func _build_stunt_cluster() -> void:
	# ONLY 3 Big, Distinct, Color-Coded Airborne Stunt Buttons (shown ONLY when airborne; SURGE & REV hidden mid-air!)
	_stunt_cluster = VBoxContainer.new()
	_stunt_cluster.add_theme_constant_override("separation", 10)
	_stunt_cluster.visible = false
	_root.add_child(_stunt_cluster)

	_barrel_btn = Button.new()
	_barrel_btn.text = "ROLL ↻"
	_barrel_btn.custom_minimum_size = Vector2(196, 62)
	_style_button(_barrel_btn, Color(0.04, 0.56, 0.76, 0.96), Color(0.24, 0.98, 1.0), 19, 16)
	_barrel_btn.pressed.connect(func(): stunt_requested.emit("barrel_roll"))
	_stunt_cluster.add_child(_barrel_btn)

	_front_btn = Button.new()
	_front_btn.text = "FRONT FLIP ⤴"
	_front_btn.custom_minimum_size = Vector2(196, 62)
	_style_button(_front_btn, Color(0.92, 0.38, 0.04, 0.96), Color(1.0, 0.84, 0.22), 19, 16)
	_front_btn.pressed.connect(func(): stunt_requested.emit("front_flip"))
	_stunt_cluster.add_child(_front_btn)

	_back_btn = Button.new()
	_back_btn.text = "BACKFLIP ⤵"
	_back_btn.custom_minimum_size = Vector2(196, 62)
	_style_button(_back_btn, Color(0.56, 0.14, 0.88, 0.96), Color(0.92, 0.54, 1.0), 19, 16)
	_back_btn.pressed.connect(func(): stunt_requested.emit("backflip"))
	_stunt_cluster.add_child(_back_btn)

func _build_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.08, 0.20, 0.90), Color(0.14, 0.94, 1.0), 14))
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	_root.add_child(_banner_panel)

	_banner_lbl = Label.new()
	_banner_lbl.text = ""
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 20)
	_banner_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(_banner_lbl)

func _build_start_overlay() -> void:
	_start_overlay = Control.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_start_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.09, 0.56)
	_start_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	_start_card = PanelContainer.new()
	_start_card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.07, 0.16, 0.93), Color(0.10, 0.90, 1.0, 0.9), 18, 2))
	center.add_child(_start_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_start_card.add_child(vb)

	var title := Label.new()
	title.text = "SKY DROP GT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.18, 0.96, 1.0))
	vb.add_child(title)

	var info_row := HBoxContainer.new()
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_row.add_theme_constant_override("separation", 18)
	vb.add_child(info_row)

	_start_car_lbl = Label.new()
	_start_car_lbl.text = "CAR: APEX GT"
	_start_car_lbl.add_theme_font_size_override("font_size", 14)
	_start_car_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.62))
	info_row.add_child(_start_car_lbl)

	_start_cr_lbl = Label.new()
	_start_cr_lbl.text = "450 CR"
	_start_cr_lbl.add_theme_font_size_override("font_size", 14)
	_start_cr_lbl.add_theme_color_override("font_color", Color(0.22, 0.98, 0.64))
	info_row.add_child(_start_cr_lbl)

	# All 8 Tracks in a clean 2x4 Grid (fits Desktop, iPhone Landscape, and iPhone Portrait!)
	var grid := GridContainer.new()
	grid.name = "TrackGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)

	_track_btns.clear()
	for i in range(_track_names.size()):
		var b := Button.new()
		b.text = str(i + 1) + ". " + _track_names[i]
		b.custom_minimum_size = Vector2(142, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		_style_button(b, Color(0.08, 0.11, 0.24, 0.92), Color(0.24, 0.60, 0.88, 0.7), 12, 9)
		var idx := i
		b.pressed.connect(func(): track_selected.emit(idx))
		grid.add_child(b)
		_track_btns.append(b)

	# Prominent Mode Row: REVERSE: OFF/ON + GT CUP + GARAGE
	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 8)
	vb.add_child(mode_row)

	_reverse_btn = Button.new()
	_reverse_btn.text = "REVERSE: OFF"
	_reverse_btn.custom_minimum_size = Vector2(150, 42)
	_reverse_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_reverse_btn, Color(0.18, 0.12, 0.30, 0.96), Color(1.0, 0.42, 0.86), 14, 10)
	_reverse_btn.pressed.connect(func():
		var nv := not (_save != null and _save.reverse_mode)
		reverse_toggled.emit(nv)
	)
	mode_row.add_child(_reverse_btn)

	_cup_btn = Button.new()
	_cup_btn.text = "GT CUP: OFF"
	_cup_btn.custom_minimum_size = Vector2(130, 42)
	_cup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_cup_btn, Color(0.14, 0.14, 0.28, 0.94), Color(1.0, 0.82, 0.22), 14, 10)
	_cup_btn.pressed.connect(func():
		var en := _cup_btn.text.ends_with("OFF")
		cup_mode_toggled.emit(en)
	)
	mode_row.add_child(_cup_btn)

	var gar_btn := Button.new()
	gar_btn.text = "GARAGE"
	gar_btn.custom_minimum_size = Vector2(120, 42)
	gar_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(gar_btn, Color(0.10, 0.24, 0.36, 0.95), Color(0.14, 0.96, 0.72), 14, 10)
	gar_btn.pressed.connect(func(): garage_opened.emit())
	mode_row.add_child(gar_btn)

	var race_btn := Button.new()
	race_btn.text = "RACE NOW!"
	race_btn.custom_minimum_size = Vector2(220, 48)
	_style_button(race_btn, Color(0.06, 0.56, 0.94, 0.98), Color(0.26, 0.98, 1.0), 19, 14)
	race_btn.pressed.connect(func(): race_started.emit())
	vb.add_child(race_btn)

func _build_garage_overlay() -> void:
	_garage_overlay = Control.new()
	_garage_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_garage_overlay.visible = false
	_root.add_child(_garage_overlay)

	_garage_panel = PanelContainer.new()
	_garage_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.07, 0.15, 0.94), Color(0.10, 0.90, 1.0, 0.9), 16, 2))
	_garage_overlay.add_child(_garage_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_garage_panel.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var back_btn := Button.new()
	back_btn.text = "< BACK"
	back_btn.custom_minimum_size = Vector2(86, 38)
	_style_button(back_btn, Color(0.18, 0.10, 0.26, 0.94), Color(1.0, 0.34, 0.84), 14, 10)
	back_btn.pressed.connect(func(): garage_closed.emit())
	top_row.add_child(back_btn)

	var gtitle := Label.new()
	gtitle.text = "GARAGE"
	gtitle.add_theme_font_size_override("font_size", 20)
	gtitle.add_theme_color_override("font_color", Color(0.16, 0.96, 1.0))
	gtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(gtitle)

	_garage_cr_lbl = Label.new()
	_garage_cr_lbl.text = "450 CR"
	_garage_cr_lbl.add_theme_font_size_override("font_size", 17)
	_garage_cr_lbl.add_theme_color_override("font_color", Color(0.22, 0.98, 0.64))
	top_row.add_child(_garage_cr_lbl)

	_garage_car_name_lbl = Label.new()
	_garage_car_name_lbl.text = "APEX GT"
	_garage_car_name_lbl.add_theme_font_size_override("font_size", 18)
	_garage_car_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	vb.add_child(_garage_car_name_lbl)

	_garage_car_tag_lbl = Label.new()
	_garage_car_tag_lbl.text = "Balanced Sunset Supercar"
	_garage_car_tag_lbl.add_theme_font_size_override("font_size", 12)
	_garage_car_tag_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.96))
	vb.add_child(_garage_car_tag_lbl)

	# Thumb-friendly tab bar
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	for t_key in ["cars", "paint", "flame", "glow", "rims", "tune"]:
		var tb := Button.new()
		tb.text = t_key.to_upper()
		tb.custom_minimum_size = Vector2(0, 36)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(tb, Color(0.08, 0.12, 0.24, 0.92), Color(0.20, 0.72, 0.96, 0.8), 11, 8)
		var k: String = t_key
		tb.pressed.connect(func():
			_garage_tab = k
			_refresh_garage_ui()
		)
		tabs.add_child(tb)
		_garage_tab_btns[k] = tb

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_garage_content_box = VBoxContainer.new()
	_garage_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_garage_content_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_garage_content_box)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	vb.add_child(act_row)

	_garage_action_btn = Button.new()
	_garage_action_btn.text = "EQUIPPED"
	_garage_action_btn.custom_minimum_size = Vector2(0, 44)
	_garage_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_garage_action_btn, Color(0.08, 0.56, 0.92, 0.95), Color(0.24, 0.96, 1.0), 15, 12)
	_garage_action_btn.pressed.connect(func(): garage_car_unlock_or_select.emit(_garage_preview_car, false))
	act_row.add_child(_garage_action_btn)

	_garage_test_btn = Button.new()
	_garage_test_btn.text = "RACE CAR"
	_garage_test_btn.custom_minimum_size = Vector2(118, 44)
	_style_button(_garage_test_btn, Color(0.14, 0.62, 0.36, 0.95), Color(0.32, 1.0, 0.68), 14, 12)
	_garage_test_btn.pressed.connect(func(): garage_car_unlock_or_select.emit(_garage_preview_car, true))
	act_row.add_child(_garage_test_btn)

func _refresh_garage_ui() -> void:
	if _save == null:
		return
	_garage_cr_lbl.text = str(_save.credits) + " CR"

	for k_v in _garage_tab_btns.keys():
		var k: String = str(k_v)
		var b: Button = _garage_tab_btns[k]
		var sel: bool = (k == _garage_tab)
		_style_button(b, Color(0.08, 0.44, 0.80, 0.96) if sel else Color(0.08, 0.12, 0.24, 0.90), Color(0.24, 0.98, 1.0) if sel else Color(0.20, 0.55, 0.80, 0.6), 11, 8)

	var car_info: Dictionary = SaveManager.CAR_CATALOG[0]
	for item in SaveManager.CAR_CATALOG:
		if item["id"] == _garage_preview_car:
			car_info = item
			break
	_garage_car_name_lbl.text = str(car_info["name"])
	_garage_car_tag_lbl.text = str(car_info["tagline"])

	var unlocked := _save.is_unlocked(_garage_preview_car)
	if unlocked:
		_garage_action_btn.text = "EQUIPPED" if _save.selected_car == _garage_preview_car else "SELECT CAR"
	else:
		_garage_action_btn.text = "BUY " + str(car_info["price"]) + " CR"

	for c in _garage_content_box.get_children():
		c.queue_free()

	if _garage_tab == "cars":
		for item in SaveManager.CAR_CATALOG:
			var cid: String = item["id"]
			var b := Button.new()
			var tag := "OWNED" if _save.is_unlocked(cid) else (str(item["price"]) + " CR")
			b.text = str(item["name"]) + "  (" + tag + ")"
			b.custom_minimum_size = Vector2(0, 40)
			var sel := (cid == _garage_preview_car)
			_style_button(b, Color(0.10, 0.38, 0.72, 0.96) if sel else Color(0.08, 0.11, 0.22, 0.9), Color(0.24, 0.98, 1.0) if sel else Color(0.3, 0.5, 0.75, 0.6), 14, 10)
			b.pressed.connect(func():
				_garage_preview_car = cid
				garage_car_previewed.emit(cid)
				_refresh_garage_ui()
			)
			_garage_content_box.add_child(b)
	elif _garage_tab in ["paint", "flame", "glow", "rims"]:
		var field := "underglow" if _garage_tab == "glow" else ("rim" if _garage_tab == "rims" else _garage_tab)
		var palette: Array = SaveManager.PAINT_PALETTE if field == "paint" else (SaveManager.FLAME_PALETTE if field == "flame" else (SaveManager.UNDERGLOW_PALETTE if field == "underglow" else SaveManager.RIM_PALETTE))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		_garage_content_box.add_child(grid)
		var cur_idx: int = int(_save.get_custom(_garage_preview_car).get(field, 0))
		for i in range(palette.size()):
			var entry: Dictionary = palette[i]
			var b := Button.new()
			b.text = str(entry["name"])
			b.custom_minimum_size = Vector2(0, 38)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var col: Color = entry["color"]
			var bg := col.darkened(0.45) if col.a > 0.1 else Color(0.10, 0.12, 0.18)
			_style_button(b, bg, Color(1, 1, 1) if i == cur_idx else col.lightened(0.1), 13, 9)
			var idx := i
			b.pressed.connect(func():
				garage_custom_changed.emit(field, idx)
				_refresh_garage_ui()
			)
			grid.add_child(b)
	else:
		var upg := _save.get_upgrades(_garage_preview_car)
		for st_item in [["speed", "TOP SPEED"], ["grip", "TIRE GRIP"], ["nitro", "NITRO TANK"]]:
			var key: String = st_item[0]
			var label_t: String = st_item[1]
			var lvl: int = int(upg.get(key, 0))
			var b := Button.new()
			var cost_txt := "MAXED" if lvl >= SaveManager.UPGRADE_COSTS.size() else (str(SaveManager.UPGRADE_COSTS[lvl]) + " CR")
			b.text = label_t + "  LV." + str(lvl) + "/3  •  " + cost_txt
			b.custom_minimum_size = Vector2(0, 42)
			_style_button(b, Color(0.10, 0.24, 0.42, 0.94), Color(0.24, 0.96, 0.72), 14, 10)
			b.pressed.connect(func():
				garage_upgrade_requested.emit(key)
				_refresh_garage_ui()
			)
			_garage_content_box.add_child(b)

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.65)
	_pause_overlay.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(cc)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.08, 0.18, 0.95), Color(0.14, 0.92, 1.0), 18))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(0.2, 0.96, 1.0))
	vb.add_child(lbl)

	var res := Button.new()
	res.text = "RESUME"
	res.custom_minimum_size = Vector2(200, 44)
	_style_button(res, Color(0.08, 0.54, 0.92), Color(0.24, 0.96, 1.0), 16, 12)
	res.pressed.connect(func(): pause_toggled.emit())
	vb.add_child(res)

	var rst := Button.new()
	rst.text = "RESTART RACE"
	rst.custom_minimum_size = Vector2(200, 44)
	_style_button(rst, Color(0.22, 0.16, 0.36), Color(1.0, 0.42, 0.88), 15, 12)
	rst.pressed.connect(func(): restart_requested.emit())
	vb.add_child(rst)

	var menu_b := Button.new()
	menu_b.text = "MAIN MENU"
	menu_b.custom_minimum_size = Vector2(200, 44)
	_style_button(menu_b, Color(0.12, 0.16, 0.28), Color(0.6, 0.8, 1.0), 15, 12)
	menu_b.pressed.connect(func():
		pause_toggled.emit()
		set_start_visible(true)
	)
	vb.add_child(menu_b)

func _build_finish_overlay() -> void:
	_finish_overlay = Control.new()
	_finish_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.visible = false
	_root.add_child(_finish_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.09, 0.68)
	_finish_overlay.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.add_child(cc)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pill_style(Color(0.05, 0.08, 0.18, 0.96), Color(1.0, 0.84, 0.22), 18, 3))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_fin_title_lbl = Label.new()
	_fin_title_lbl.text = "FINISH! 1ST / 4"
	_fin_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fin_title_lbl.add_theme_font_size_override("font_size", 26)
	_fin_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	vb.add_child(_fin_title_lbl)

	_fin_time_lbl = Label.new()
	_fin_time_lbl.text = "02:00.0"
	_fin_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fin_time_lbl.add_theme_font_size_override("font_size", 22)
	_fin_time_lbl.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0))
	vb.add_child(_fin_time_lbl)

	_fin_rewards_lbl = Label.new()
	_fin_rewards_lbl.text = "+250 CR EARNED"
	_fin_rewards_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fin_rewards_lbl.add_theme_font_size_override("font_size", 17)
	_fin_rewards_lbl.add_theme_color_override("font_color", Color(0.22, 0.98, 0.64))
	vb.add_child(_fin_rewards_lbl)

	_fin_cup_lbl = Label.new()
	_fin_cup_lbl.text = ""
	_fin_cup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fin_cup_lbl.add_theme_font_size_override("font_size", 14)
	_fin_cup_lbl.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	_fin_cup_lbl.visible = false
	vb.add_child(_fin_cup_lbl)

	_fin_next_btn = Button.new()
	_fin_next_btn.text = "RACE AGAIN"
	_fin_next_btn.custom_minimum_size = Vector2(220, 46)
	_style_button(_fin_next_btn, Color(0.08, 0.56, 0.94), Color(0.24, 0.98, 1.0), 17, 12)
	_fin_next_btn.pressed.connect(func(): next_cup_race_requested.emit())
	vb.add_child(_fin_next_btn)

	var fin_menu := Button.new()
	fin_menu.text = "MAIN MENU"
	fin_menu.custom_minimum_size = Vector2(220, 42)
	_style_button(fin_menu, Color(0.14, 0.16, 0.28), Color(0.6, 0.8, 1.0), 15, 12)
	fin_menu.pressed.connect(func():
		_finish_overlay.visible = false
		set_start_visible(true)
	)
	vb.add_child(fin_menu)

func refresh_menus() -> void:
	if _save == null:
		return
	_start_cr_lbl.text = str(_save.credits) + " CR"
	_cr_lbl.text = str(_save.credits) + " CR"
	var car_name := _save.selected_car.to_upper()
	for item in SaveManager.CAR_CATALOG:
		if item["id"] == _save.selected_car:
			car_name = str(item["name"])
			break
	_start_car_lbl.text = "CAR: " + car_name

	for i in range(_track_btns.size()):
		var sel := (i == _save.selected_track)
		_style_button(
			_track_btns[i],
			Color(0.08, 0.46, 0.86, 0.98) if sel else Color(0.08, 0.11, 0.24, 0.92),
			Color(0.24, 0.98, 1.0) if sel else Color(0.24, 0.56, 0.84, 0.65),
			12, 9
		)

	_reverse_btn.text = "REVERSE: ON" if _save.reverse_mode else "REVERSE: OFF"
	_style_button(
		_reverse_btn,
		Color(0.82, 0.18, 0.56, 0.98) if _save.reverse_mode else Color(0.18, 0.12, 0.30, 0.96),
		Color(1.0, 0.88, 0.26) if _save.reverse_mode else Color(1.0, 0.42, 0.86),
		14, 10
	)
	_refresh_garage_ui()

func set_cup_button_state(enabled: bool) -> void:
	_cup_btn.text = "GT CUP: ON" if enabled else "GT CUP: OFF"
	_style_button(
		_cup_btn,
		Color(0.76, 0.54, 0.08, 0.98) if enabled else Color(0.14, 0.14, 0.28, 0.94),
		Color(1.0, 0.92, 0.36) if enabled else Color(1.0, 0.82, 0.22),
		14, 10
	)

func set_start_visible(v: bool) -> void:
	_start_visible = v
	_start_overlay.visible = v
	if v:
		_garage_visible = false
		_garage_overlay.visible = false
		_finish_overlay.visible = false
		_pause_overlay.visible = false
		_racing_active = false
	else:
		_racing_active = not _garage_visible
	_sync_racing_hud_visibility()

func set_garage_visible(v: bool) -> void:
	_garage_visible = v
	_garage_overlay.visible = v
	if v:
		_start_overlay.visible = false
		_pause_overlay.visible = false
		_finish_overlay.visible = false
		_racing_active = false
		_refresh_garage_ui()
	else:
		_start_overlay.visible = _start_visible
		_racing_active = not _start_visible
	_sync_racing_hud_visibility()

func _sync_racing_hud_visibility() -> void:
	var show_race := _racing_active and not _garage_visible and not _start_overlay.visible
	_top_bar.visible = show_race
	_bottom_hud.visible = show_race
	if not show_race:
		_stunt_cluster.visible = false
		_banner_panel.visible = false

func set_paused_ui(is_paused: bool) -> void:
	_pause_overlay.visible = is_paused

func show_banner(text: String, duration: float = 1.4) -> void:
	if not _top_bar.visible:
		return
	_banner_lbl.text = text
	_banner_panel.visible = true
	_banner_timer = duration

func show_finish(rank_text: String, frozen_time_str: String, cr_earned: int, cup_text: String = "", next_btn_text: String = "RACE AGAIN") -> void:
	_fin_title_lbl.text = "FINISH!  " + rank_text
	_fin_time_lbl.text = frozen_time_str
	_fin_rewards_lbl.text = "+" + str(cr_earned) + " CR EARNED"
	_fin_cup_lbl.text = cup_text
	_fin_cup_lbl.visible = not cup_text.is_empty()
	_fin_next_btn.text = next_btn_text
	_finish_overlay.visible = true
	_stunt_cluster.visible = false

func update_hud(
	mph: float,
	gear_i: int,
	nitro_val: float,
	nitro_cap: float,
	surge_active: bool,
	rank_str: String,
	prog_frac: float,
	time_str: String,
	credits_val: int,
	is_airborne: bool,
	nitro_active: bool
) -> void:
	if not _top_bar.visible:
		return
	_rank_lbl.text = rank_str
	_timer_lbl.text = time_str
	_cr_lbl.text = str(credits_val) + " CR"
	_prog_fill.anchor_right = clampf(prog_frac, 0.0, 1.0)
	_prog_pct_lbl.text = str(int(clampf(prog_frac, 0.0, 1.0) * 100.0)) + "%"
	_mph_lbl.text = str(int(roundf(mph))) + " MPH"
	_gear_lbl.text = "REV" if gear_i == 0 else ("G" + str(gear_i))
	_gear_lbl.add_theme_color_override("font_color", Color(1.0, 0.74, 0.22) if gear_i == 0 else Color(0.12, 0.92, 1.0))
	_nitro_bar_fill.anchor_right = clampf(nitro_val / maxf(1.0, nitro_cap), 0.0, 1.0)
	_nitro_bar_fill.color = Color(1.0, 0.36, 0.88) if surge_active else (Color(0.24, 0.98, 1.0) if nitro_val >= 35.0 else Color(0.18, 0.62, 0.90))

	# Flying mode: hide SURGE & REV cleanly and show ONLY NITRO + 3 big color-coded stunt buttons!
	var show_air := is_airborne and (not _finish_overlay.visible) and (not _pause_overlay.visible)
	_stunt_cluster.visible = show_air
	_surge_btn.visible = not show_air
	_rev_btn.visible = not show_air

	# SURGE button lights up when nitro >= 35%
	var surge_ready := nitro_val >= 35.0 and not surge_active
	_surge_btn.add_theme_stylebox_override("normal", _surge_ready_style if surge_ready else _surge_dim_style)
	_surge_btn.text = "SURGING!" if surge_active else ("SURGE!" if surge_ready else "SURGE 35%")

	# Speed lines scale with speed + Nitro + Surge
	var line_alpha := clampf((mph - 165.0) / 145.0, 0.0, 0.72)
	if nitro_active:
		line_alpha = maxf(line_alpha, 0.55)
	if surge_active:
		line_alpha = 0.95
	_speed_lines.modulate.a = line_alpha

func _get_slider_canvas_rect() -> Rect2:
	if _slider_inner == null:
		return Rect2(20, 560, 260, 88)
	return _slider_inner.get_global_rect()

func get_slider_css_rect() -> Array:
	var r := _get_slider_canvas_rect()
	var vp := get_viewport().get_visible_rect().size
	var css := _css_viewport()
	var sx := css.x / maxf(1.0, vp.x)
	var sy := css.y / maxf(1.0, vp.y)
	return [r.position.x * sx, r.position.y * sy, r.size.x * sx, r.size.y * sy]

func get_reverse_btn_css_rect() -> Array:
	if _reverse_btn == null or not _reverse_btn.is_visible_in_tree():
		return []
	var r := _reverse_btn.get_global_rect()
	var vp := get_viewport().get_visible_rect().size
	var css := _css_viewport()
	var sx := css.x / maxf(1.0, vp.x)
	var sy := css.y / maxf(1.0, vp.y)
	return [r.position.x * sx, r.position.y * sy, r.size.x * sx, r.size.y * sy]

func get_surge_btn_css_rect() -> Array:
	if _surge_btn == null or not _surge_btn.is_visible_in_tree():
		return []
	var r := _surge_btn.get_global_rect()
	var vp := get_viewport().get_visible_rect().size
	var css := _css_viewport()
	var sx := css.x / maxf(1.0, vp.x)
	var sy := css.y / maxf(1.0, vp.y)
	return [r.position.x * sx, r.position.y * sy, r.size.x * sx, r.size.y * sy]


func _btn_css_rect(btn: Control) -> Array:
	if btn == null or not btn.is_visible_in_tree():
		return []
	var r := btn.get_global_rect()
	var vp := get_viewport().get_visible_rect().size
	var css := _css_viewport()
	var sx := css.x / maxf(1.0, vp.x)
	var sy := css.y / maxf(1.0, vp.y)
	return [r.position.x * sx, r.position.y * sy, r.size.x * sx, r.size.y * sy]

func get_hud_button_css_rects() -> Dictionary:
	return {
		"nitro": _btn_css_rect(_nitro_btn),
		"surge": _btn_css_rect(_surge_btn),
		"rev": _btn_css_rect(_rev_btn),
		"roll": _btn_css_rect(_barrel_btn),
		"front_flip": _btn_css_rect(_front_btn),
		"backflip": _btn_css_rect(_back_btn),
	}

func _map_x_to_steer(canvas_x: float) -> float:
	var r := _get_slider_canvas_rect()
	var pad := maxf(16.0, r.size.x * 0.08)
	var x0 := r.position.x + pad
	var x1 := r.position.x + r.size.x - pad
	var norm := ((canvas_x - x0) / maxf(10.0, x1 - x0)) * 2.0 - 1.0
	return clampf(norm, -1.0, 1.0)

func _input(event: InputEvent) -> void:
	if not _bottom_hud.visible or _pause_overlay.visible or _finish_overlay.visible:
		return
	var vp_sz := get_viewport().get_visible_rect().size
	var r := _get_slider_canvas_rect()
	var left_zone_max_x := maxf(r.position.x + r.size.x + 48.0, vp_sz.x * 0.50)

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			if _slider_touch_id == -1 and st.position.x <= left_zone_max_x and st.position.y >= 80.0:
				_slider_touch_id = st.index
				_slider_target = _map_x_to_steer(st.position.x)
				steer_value = _slider_target
		else:
			if st.index == _slider_touch_id:
				_slider_touch_id = -1
				_slider_target = 0.0
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if sd.index == _slider_touch_id:
			_slider_target = _map_x_to_steer(sd.position.x)
			steer_value = _slider_target
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.position.x <= left_zone_max_x and mb.position.y >= 80.0:
					_slider_mouse_down = true
					_slider_target = _map_x_to_steer(mb.position.x)
					steer_value = _slider_target
			else:
				if _slider_mouse_down:
					_slider_mouse_down = false
					_slider_target = 0.0
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _slider_mouse_down:
			_slider_target = _map_x_to_steer(mm.position.x)
			steer_value = _slider_target
	elif event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_SHIFT or kc == KEY_X:
			surge_requested.emit()
		elif kc == KEY_Q or kc == KEY_F:
			stunt_requested.emit("barrel_roll")
		elif kc == KEY_E or kc == KEY_W:
			stunt_requested.emit("front_flip")
		elif kc == KEY_R or kc == KEY_B:
			stunt_requested.emit("backflip")
		elif kc == KEY_ESCAPE:
			pause_toggled.emit()

func _process(dt: float) -> void:
	_apply_responsive_layout()

	# Keyboard fallback steering + Nitro hold
	var kb_steer := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb_steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb_steer += 1.0

	var pointer_active := (_slider_touch_id != -1) or _slider_mouse_down
	if pointer_active:
		steer_value = lerpf(steer_value, _slider_target, minf(1.0, dt * 32.0))
	elif absf(kb_steer) > 0.01:
		steer_value = lerpf(steer_value, kb_steer, minf(1.0, dt * 18.0))
	else:
		steer_value = lerpf(steer_value, 0.0, minf(1.0, dt * 22.0))
		if absf(steer_value) < 0.006:
			steer_value = 0.0

	nitro_held = _nitro_btn_down or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP)
	rev_held = _rev_btn_down or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	brake_held = false

	_update_slider_visual()

	if _banner_timer > 0.0:
		_banner_timer -= dt
		if _banner_timer <= 0.0:
			_banner_panel.visible = false

	if _surge_flash_alpha > 0.0:
		_surge_flash_alpha = maxf(0.0, _surge_flash_alpha - dt * 1.9)
		_surge_flash.color = Color(0.18, 0.90, 1.0, _surge_flash_alpha * 0.45)

func _update_slider_visual() -> void:
	if _slider_inner == null or _slider_thumb == null:
		return
	var sz := _slider_inner.size
	if sz.x < 20.0:
		return
	var pad := maxf(16.0, sz.x * 0.08)
	var track_w := maxf(10.0, sz.x - pad * 2.0)
	var cx := sz.x * 0.5
	var cy := sz.y * 0.45
	var tx := pad + (steer_value * 0.5 + 0.5) * track_w
	var thumb_w := 34.0
	_slider_thumb.size = Vector2(thumb_w, thumb_w)
	_slider_thumb.position = Vector2(tx - thumb_w * 0.5, cy - thumb_w * 0.5)

	if steer_value < -0.01:
		_slider_fill_l.position = Vector2(tx, cy - 6.0)
		_slider_fill_l.size = Vector2(maxf(0.0, cx - tx), 12.0)
		_slider_fill_r.size = Vector2.ZERO
	elif steer_value > 0.01:
		_slider_fill_r.position = Vector2(cx, cy - 6.0)
		_slider_fill_r.size = Vector2(maxf(0.0, tx - cx), 12.0)
		_slider_fill_l.size = Vector2.ZERO
	else:
		_slider_fill_l.size = Vector2.ZERO
		_slider_fill_r.size = Vector2.ZERO

func _probe_safe_insets() -> void:
	if not OS.has_feature("web"):
		return
	var js := "(function(){var w=window.innerWidth||1280,h=window.innerHeight||720;var mobile=(Math.min(w,h)<=520);var land=(w>h);return JSON.stringify({l:(mobile&&land)?44:12,r:(mobile&&land)?28:12,t:(mobile&&!land)?28:8,b:mobile?42:18});})()"
	var res = JavaScriptBridge.eval(js)
	if res != null:
		var d = JSON.parse_string(str(res))
		if typeof(d) == TYPE_DICTIONARY:
			_safe_left = float(d.get("l", 12.0))
			_safe_right = float(d.get("r", 12.0))
			_safe_top = float(d.get("t", 8.0))
			_safe_bottom = float(d.get("b", 42.0))

func _css_viewport() -> Vector2:
	if OS.has_feature("web"):
		var w = JavaScriptBridge.eval("window.innerWidth || 1280")
		var h = JavaScriptBridge.eval("window.innerHeight || 720")
		if w != null and h != null:
			return Vector2(float(w), float(h))
	return get_viewport().get_visible_rect().size

func _apply_responsive_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var portrait := vp.y > vp.x
	var compact := minf(vp.x, vp.y) < 520.0
	var sl := _safe_left if (compact and not portrait) else 14.0
	var sr := _safe_right if (compact and not portrait) else 14.0
	var st := _safe_top if (compact and portrait) else 10.0
	var sb := maxf(40.0, _safe_bottom) if compact else 20.0

	# Speed lines around viewport center
	var center := vp * 0.5
	var rad := minf(vp.x, vp.y) * 0.38
	for c in _speed_lines.get_children():
		var ang: float = float(c.get_meta("ang"))
		c.position = center + Vector2(cos(ang), sin(ang)) * rad

	# Top bar layout (zero overlap with Dynamic Island / notch)
	var left_pill: Control = _top_bar.get_node("LeftPill")
	var mid_bar: Control = _top_bar.get_node("MidBar")
	var right_btns: Control = _top_bar.get_node("RightBtns")
	left_pill.position = Vector2(sl, st)
	right_btns.position = Vector2(vp.x - right_btns.size.x - sr, st)
	if portrait:
		mid_bar.position = Vector2((vp.x - mid_bar.size.x) * 0.5, st + 46.0)
	else:
		mid_bar.position = Vector2((vp.x - mid_bar.size.x) * 0.5, st + 4.0)

	# Banner cleanly BELOW top progress bar with zero overlap!
	_banner_panel.position = Vector2((vp.x - _banner_panel.size.x) * 0.5, (st + 92.0) if portrait else (st + 64.0))

	# Detect real CSS mobile viewport so buttons are >= 54-64px tall in REAL iPhone CSS pixels!
	var css_vp := _css_viewport()
	var is_mobile_css := minf(css_vp.x, css_vp.y) <= 520.0
	var css_to_vp_y := vp.y / maxf(1.0, css_vp.y)
	var btn_h := clampf(58.0 * css_to_vp_y, 64.0, 120.0) if is_mobile_css else 66.0
	var stunt_h := clampf(56.0 * css_to_vp_y, 62.0, 114.0) if is_mobile_css else 62.0
	var stunt_w := clampf(168.0 * (vp.x / maxf(1.0, css_vp.x)), 196.0, 320.0) if is_mobile_css else 210.0
	var btn_font := int(clampf(btn_h * 0.28, 17.0, 28.0))
	for b in [_rev_btn, _surge_btn, _nitro_btn]:
		if b != null:
			b.custom_minimum_size.y = btn_h
			b.add_theme_font_size_override("font_size", btn_font)
	for sb_btn in [_barrel_btn, _front_btn, _back_btn]:
		if sb_btn != null:
			sb_btn.custom_minimum_size = Vector2(stunt_w, stunt_h)
			sb_btn.add_theme_font_size_override("font_size", int(clampf(stunt_h * 0.26, 17.0, 26.0)))

	# Bottom-left Slide-to-Steer raised cleanly above Safari URL bar
	var slider_w := clampf(vp.x * (0.42 if portrait else 0.30), 210.0, 390.0)
	var slider_h := maxf(btn_h * 1.05, 96.0)
	_left_box.position = Vector2(sl, vp.y - slider_h - sb)
	_left_box.size = Vector2(slider_w, slider_h)

	# Bottom-right Speedometer + Big Color-Coded REV / SURGE / NITRO raised cleanly above Safari URL bar
	var rw := clampf(vp.x * (0.50 if portrait else 0.38), 280.0, 520.0)
	var rh := btn_h + 76.0
	_right_box.size = Vector2(rw, rh)
	_right_box.position = Vector2(vp.x - rw - sr, vp.y - rh - sb)

	# Airborne Stunt Cluster cleanly above Bottom-Right NITRO button (ZERO overlap!)
	var sc_h := stunt_h * 3.0 + 22.0
	_stunt_cluster.position = Vector2(vp.x - stunt_w - sr, vp.y - rh - sc_h - sb - 10.0)

	# Main menu TrackGrid columns adapt cleanly to portrait vs landscape
	var grid: GridContainer = _start_card.find_child("TrackGrid", true, false)
	if grid != null:
		grid.columns = 2 if portrait else 4
	_start_card.custom_minimum_size = Vector2(minf(vp.x - 24.0, 360.0 if portrait else 640.0), 0.0)

	# Garage panel: unobstructed 3D car on left (landscape) or top (portrait)!
	if portrait:
		var gh := vp.y * 0.52
		_garage_panel.position = Vector2(10.0, vp.y - gh - 14.0)
		_garage_panel.size = Vector2(vp.x - 20.0, gh)
	else:
		var gw := clampf(vp.x * 0.44, 320.0, 480.0)
		_garage_panel.position = Vector2(vp.x - gw - sr, st + 6.0)
		_garage_panel.size = Vector2(gw, vp.y - st - 22.0)
