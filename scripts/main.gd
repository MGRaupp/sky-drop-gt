extends Node3D

var save_mgr: SaveManager
var track: TrackBuilder
var sfx: SfxManager
var hud: GameHUD
var camera: Camera3D

var player: RacerController
var rivals: Array[RacerController] = []

var started: bool = false
var paused: bool = false
var garage_open: bool = false
var race_time: float = 0.0
var countdown_timer: float = 0.0
var _countdown_last_step: int = -1
var _perfect_launch_window: float = 0.0
var _perfect_launch_used: bool = false

var selected_car_id: String = "apex-gt"
var tilt_enabled: bool = false
var cup_mode: bool = false
var cup_race_idx: int = 0
var cup_points: Dictionary = {"YOU": 0, "VEX": 0, "KIRA": 0, "JAX": 0}
const CUP_PTS := [10, 6, 4, 2]

var _was_airborne: bool = false
var _cam_pitch_extra: float = 0.0
var _cam_look: Vector3 = Vector3.ZERO
var _cam_yaw: float = 0.0
var _shake_t: float = 0.0
var _debug_accum: float = 0.0
var _boot_msec: int = 0
var _finish_cam: float = 0.0
var _player_active_t: float = 0.0
var _garage_orbit: float = 0.5
var _garage_flame_preview_t: float = 0.0
var _bump_callout_cd: float = 0.0
var _slip_callout_cd: float = 0.0
var _min_car_sep: float = 99.0
var _cam_track_y: float = 210.0

const BUILD_STAMP := "2026-12-25-all-in-one-v1"

func _ready() -> void:
	save_mgr = SaveManager.new()
	selected_car_id = save_mgr.selected_car

	sfx = SfxManager.new()
	add_child(sfx)

	track = TrackBuilder.new()
	add_child(track)
	track.build_track(save_mgr.selected_track, save_mgr.reverse_mode)

	camera = Camera3D.new()
	camera.fov = 65.0
	camera.near = 0.12
	camera.far = 2200.0
	add_child(camera)
	camera.current = true

	player = RacerController.new()
	add_child(player)
	_apply_player_car_and_upgrades(selected_car_id, true)

	var rival_specs := [
		["VEX", "viper-muscle", Color(0.0, 0.9, 1.0), Color(0.06, 0.68, 0.96), 0.97],
		["KIRA", "hyper-nova", Color(1.0, 0.25, 0.82), Color(0.95, 0.15, 0.68), 0.94],
		["JAX", "solaris-x", Color(1.0, 0.78, 0.15), Color(0.98, 0.80, 0.12), 0.91],
	]
	for rs in rival_specs:
		var r := RacerController.new()
		r.ai_skill = float(rs[4])
		add_child(r)
		r.setup(track, sfx, rs[1], false, rs[0], rs[2], rs[3])
		rivals.append(r)

	hud = GameHUD.new()
	add_child(hud)
	hud.bind_save(save_mgr)
	hud.race_started.connect(_on_race_started)
	hud.pause_toggled.connect(_on_pause_toggled)
	hud.restart_requested.connect(_on_restart)
	hud.track_selected.connect(_on_track_selected)
	hud.reverse_toggled.connect(_on_reverse_toggled)
	hud.cup_mode_toggled.connect(_on_cup_mode_toggled)
	hud.next_cup_race_requested.connect(_on_next_cup_race)
	hud.flip_requested.connect(_on_flip_requested)
	hud.tilt_toggled.connect(func(e: bool): tilt_enabled = e)
	hud.mute_toggled.connect(func(m: bool): sfx.set_muted(m))
	hud.garage_opened.connect(_on_garage_opened)
	hud.garage_closed.connect(_on_garage_closed)
	hud.garage_car_previewed.connect(_on_garage_car_previewed)
	hud.garage_car_unlock_or_select.connect(_on_garage_car_unlock_or_select)
	hud.garage_custom_changed.connect(_on_garage_custom_changed)
	hud.garage_upgrade_requested.connect(_on_garage_upgrade_requested)

	_boot_msec = Time.get_ticks_msec()
	_reset_race(false)
	_setup_web_debug_bridge()

func _apply_player_car_and_upgrades(car_id: String, initial_setup: bool = false) -> void:
	var paint := save_mgr.get_paint_color(car_id)
	var flame := save_mgr.get_flame_color(car_id)
	var glow := save_mgr.get_underglow_color(car_id)
	var rim := save_mgr.get_rim_color(car_id)
	player.upgrade_speed_bonus = save_mgr.get_speed_bonus(car_id)
	player.upgrade_grip_bonus = save_mgr.get_grip_bonus(car_id)
	player.nitro_cap = save_mgr.get_nitro_cap(car_id)
	if initial_setup:
		player.setup(track, sfx, car_id, true, "YOU", Color(1, 1, 1), paint, flame, glow, rim)
	else:
		player.set_car_model(car_id, paint, flame, glow, rim)

func _reset_race(auto_start: bool) -> void:
	race_time = 0.0
	paused = false
	started = auto_start
	countdown_timer = 2.4 if auto_start else 0.0
	_countdown_last_step = -1
	_perfect_launch_window = 0.0
	_perfect_launch_used = false
	_was_airborne = false
	_cam_pitch_extra = 0.0
	_min_car_sep = 99.0
	track.reset_collectibles()
	hud.set_paused_ui(false)
	if not garage_open:
		hud.set_start_visible(not auto_start)

	player.reset_to_start(14.0, 0.0)
	var starts := [[28.0, -4.0], [40.0, 4.0], [52.0, 0.0]]
	for i in range(rivals.size()):
		rivals[i].reset_to_start(float(starts[i][0]), float(starts[i][1]))
	_update_camera(1.0)

func _on_race_started() -> void:
	if Time.get_ticks_msec() - _boot_msec < 500:
		hud.set_start_visible(true)
		return
	if started:
		return
	garage_open = false
	if cup_mode:
		cup_race_idx = 0
		cup_points = {"YOU": 0, "VEX": 0, "KIRA": 0, "JAX": 0}
		track.build_track(0, save_mgr.reverse_mode)
		save_mgr.selected_track = 0
	sfx.unlock_and_start()
	_reset_race(true)

func _on_next_cup_race() -> void:
	cup_race_idx = mini(cup_race_idx + 1, 2)
	save_mgr.selected_track = cup_race_idx
	track.build_track(cup_race_idx, save_mgr.reverse_mode)
	hud.refresh_menus()
	sfx.unlock_and_start()
	_reset_race(true)

func _on_pause_toggled() -> void:
	if not started or player.finished:
		return
	paused = not paused
	hud.set_paused_ui(paused)
	sfx.update_engine(0.0, 1, false, paused)

func _on_restart() -> void:
	sfx.unlock_and_start()
	_reset_race(true)

func _on_track_selected(tid: int) -> void:
	save_mgr.selected_track = clampi(tid, 0, 2)
	save_mgr.save_data()
	track.build_track(save_mgr.selected_track, save_mgr.reverse_mode)
	hud.refresh_menus()
	_reset_race(false)

func _on_reverse_toggled(enabled: bool) -> void:
	save_mgr.reverse_mode = enabled
	save_mgr.save_data()
	track.build_track(save_mgr.selected_track, save_mgr.reverse_mode)
	hud.refresh_menus()
	_reset_race(false)

func _on_cup_mode_toggled(enabled: bool) -> void:
	cup_mode = enabled
	hud.set_cup_button_state(cup_mode)

func _on_flip_requested() -> void:
	if started and not paused and countdown_timer <= 0.0:
		if player.trigger_aerial_flip(player.steer_val):
			hud.show_banner("360 AERIAL FLIP!", 1.0)

func _on_garage_opened() -> void:
	garage_open = true
	started = false
	_garage_orbit = 0.55
	_apply_player_car_and_upgrades(selected_car_id, false)
	hud.refresh_menus()

func _on_garage_closed() -> void:
	garage_open = false
	selected_car_id = save_mgr.selected_car
	_apply_player_car_and_upgrades(selected_car_id, false)
	hud.refresh_menus()

func _on_garage_car_previewed(car_id: String) -> void:
	selected_car_id = car_id
	_apply_player_car_and_upgrades(car_id, false)

func _on_garage_car_unlock_or_select(car_id: String, test_drive: bool) -> void:
	if test_drive:
		selected_car_id = car_id
		_apply_player_car_and_upgrades(car_id, false)
		garage_open = false
		hud.set_garage_visible(false)
		hud.set_start_visible(false)
		sfx.unlock_and_start()
		_reset_race(true)
		hud.show_banner("TEST DRIVE: %s" % car_id.to_upper().replace("-", " "), 1.6)
		return
	if save_mgr.is_unlocked(car_id):
		save_mgr.selected_car = car_id
		selected_car_id = car_id
		save_mgr.save_data()
		_apply_player_car_and_upgrades(car_id, false)
		hud.refresh_menus()
		hud.show_banner("EQUIPPED!", 1.0)
	else:
		if save_mgr.unlock_car(car_id):
			selected_car_id = car_id
			_apply_player_car_and_upgrades(car_id, false)
			hud.refresh_menus()
			hud.show_banner("CAR UNLOCKED!", 1.4)
		else:
			hud.show_banner("NEED MORE CREDITS!", 1.2)

func _on_garage_custom_changed(field: String, idx: int) -> void:
	save_mgr.set_custom_field(selected_car_id, field, idx)
	if player.visual != null:
		player.visual.apply_customization(
			save_mgr.get_paint_color(selected_car_id),
			save_mgr.get_flame_color(selected_car_id),
			save_mgr.get_underglow_color(selected_car_id),
			save_mgr.get_rim_color(selected_car_id)
		)
	if field == "flame_idx":
		_garage_flame_preview_t = 1.6
	hud.refresh_menus()

func _on_garage_upgrade_requested(stat_name: String) -> void:
	if save_mgr.upgrade_stat(selected_car_id, stat_name):
		_apply_player_car_and_upgrades(selected_car_id, false)
		hud.refresh_menus()
		hud.show_banner("UPGRADED %s!" % stat_name.to_upper(), 1.2)
	else:
		hud.show_banner("MAXED OR NEED CREDITS!", 1.2)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE or kc == KEY_P:
			_on_pause_toggled()
		elif not started and not garage_open and (kc == KEY_SPACE or kc == KEY_ENTER):
			hud.set_start_visible(false)
			_on_race_started()
		elif started and not paused and kc == KEY_F:
			_on_flip_requested()

func _process(dt: float) -> void:
	var cdt := clampf(dt, 0.0, 0.05)

	if garage_open:
		_garage_orbit += cdt * 0.65
		if _garage_flame_preview_t > 0.0:
			_garage_flame_preview_t = maxf(0.0, _garage_flame_preview_t - cdt)
		player.nitro_active = _garage_flame_preview_t > 0.0
		player._apply_transform(cdt)
		_update_garage_camera(cdt)
		_push_web_debug(cdt)
		return

	if not started:
		_update_camera(cdt)
		_push_web_debug(cdt)
		return

	if paused:
		_push_web_debug(cdt)
		return

	# 3-2-1-GO! Countdown + Perfect Launch
	var want_nitro := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT) or hud.touch_nitro
	if countdown_timer > 0.0:
		countdown_timer = maxf(0.0, countdown_timer - cdt)
		var step := int(ceil(countdown_timer / 0.8))
		if step != _countdown_last_step and step >= 1:
			_countdown_last_step = step
			hud.show_banner("%d..." % step, 0.78)
			sfx.play_diamond()
		player.step_racer(cdt, 0.0, false, false, 0.0, true)
		for r in rivals:
			r.step_racer(cdt, 0.0, false, false, 0.0, true)
		if countdown_timer <= 0.0:
			_perfect_launch_window = 0.50
			hud.show_banner("GO! HIT NITRO FOR PERFECT LAUNCH!", 1.3)
			sfx.play_pad()
		_update_camera(cdt)
		_push_web_debug(cdt)
		return

	if _perfect_launch_window > 0.0:
		_perfect_launch_window = maxf(0.0, _perfect_launch_window - cdt)
		if want_nitro and not _perfect_launch_used:
			_perfect_launch_used = true
			player.apply_perfect_launch()
			hud.show_banner("PERFECT LAUNCH!", 1.3)

	race_time += cdt
	_bump_callout_cd = maxf(0.0, _bump_callout_cd - cdt)
	_slip_callout_cd = maxf(0.0, _slip_callout_cd - cdt)

	# Gather player analog steering (Keyboard + Analog Slide-to-Steer + Optional Tilt)
	var steer := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer -= 1.0
	if absf(hud.slider_steer) > 0.02:
		steer = clampf(steer - hud.slider_steer, -1.0, 1.0)
	if tilt_enabled:
		var accel := Input.get_accelerometer()
		if accel.length() > 0.1:
			steer = clampf(steer - clampf(accel.x * 0.28, -1.0, 1.0), -1.0, 1.0)

	var want_brake := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)

	# Slipstream Drafting Check
	var in_slip := false
	if not player.airborne and not player.finished:
		for r in rivals:
			var ds := r.s - player.s
			if ds > 6.0 and ds < 32.0 and absf(r.lateral - player.lateral) < 3.2 and absf(r.y - player.y) < 2.2:
				in_slip = true
				break
	player.slipstream_active = in_slip
	if in_slip and _slip_callout_cd <= 0.0:
		_slip_callout_cd = 3.2
		hud.show_banner("SLIPSTREAM DRAFT!", 1.1)

	var prev_finished := player.finished
	player.step_racer(cdt, steer, want_nitro, want_brake, race_time, false)

	if player.flip_landed_event:
		hud.show_banner("AERIAL FLIP! +25 NITRO +50 CR", 1.5)

	if player.airborne and not _was_airborne:
		hud.show_banner("SKY DROP! STEER OR FLIP MID-AIR!", 1.4)
	_was_airborne = player.airborne

	if absf(steer) > 0.03:
		_player_active_t = 6.0
	else:
		_player_active_t = maxf(0.0, _player_active_t - cdt)

	for r in rivals:
		r.rubber_target_s = player.s
		r.step_racer(cdt, 0.0, false, false, race_time, false)

	# Solid 3D Car-to-Car Collision Resolution (ZERO ghosting/phasing inside rivals!)
	_resolve_car_collisions()

	# Grounded pack rubber-banding (NEVER leaves a rival floating or launching off flat road!)
	var pack_ok := _player_active_t > 0.0 and player.speed_mps > 42.0 and not player.finished
	if pack_ok and player.wall_contact and player.speed_mps < 36.0:
		pack_ok = false
	if pack_ok:
		var slots := [30.0, 62.0, -34.0]
		for i in range(rivals.size()):
			var rv := rivals[i]
			if rv.finished or rv.airborne:
				continue
			var want := player.s + float(slots[i])
			var gap := want - rv.s
			if absf(rv.s - player.s) > 115.0:
				rv.snap_to_track_s(clampf(player.s + float(slots[i]), 20.0, TrackBuilder.TRACK_LENGTH - 120.0))
			elif absf(gap) > 28.0:
				var step := clampf(gap, -65.0 * cdt, 65.0 * cdt)
				rv.snap_to_track_s(rv.s + step)

	var rank := _live_rank()
	var rival_progs := []
	for r in rivals:
		rival_progs.append(r.get_progress())

	if player.finished and not prev_finished:
		_handle_race_finish(rank)

	sfx.update_engine(player.get_mph(), player.gear, player.nitro_active, paused)
	hud.update_hud(
		cdt, player.get_mph(), player.gear, player.nitro, player.nitro_cap,
		player.nitro_active, player.airborne, rank, rivals.size() + 1,
		player.diamonds_collected, save_mgr.credits + player.credits_earned,
		player.get_progress(), rival_progs
	)
	_update_camera(cdt)
	_push_web_debug(cdt)

func _resolve_car_collisions() -> void:
	var all_cars: Array[RacerController] = [player]
	for r in rivals:
		all_cars.append(r)

	var min_len := 5.15
	var min_wid := 2.35
	for i in range(all_cars.size()):
		for j in range(i + 1, all_cars.size()):
			var a := all_cars[i]
			var b := all_cars[j]
			if a.finished or b.finished:
				continue
			if absf(a.y - b.y) > 2.3:
				continue
			var ds := a.s - b.s
			var dlat := a.lateral - b.lateral
			var sep := Vector2(ds, dlat).length()
			if i == 0:
				_min_car_sep = minf(_min_car_sep, sep)
			if absf(ds) < min_len and absf(dlat) < min_wid:
				var pen_s := min_len - absf(ds)
				var pen_lat := min_wid - absf(dlat)
				if pen_lat <= pen_s * 0.72:
					# Side-by-side shove!
					var dir := 1.0 if dlat >= 0.0 else -1.0
					var shift := pen_lat * 0.56
					_shift_car_lat(a, dir * shift)
					_shift_car_lat(b, -dir * shift)
					a.trigger_bump_sparks(-dir)
					b.trigger_bump_sparks(dir)
					if (a.is_player or b.is_player) and _bump_callout_cd <= 0.0:
						_bump_callout_cd = 1.6
						hud.show_banner("RIVAL SHOVE!", 1.0)
						sfx.play_land(0.55)
				else:
					# Rear-end solid bumper collision — separate cleanly with fair momentum transfer!
					var front := a if ds >= 0.0 else b
					var rear := b if ds >= 0.0 else a
					var push_s := pen_s + 0.18
					rear.s = maxf(0.0, front.s - min_len - 0.15)
					var rp := track.world_pos_on_track(rear.s, rear.lateral, rear.y)
					rear.pos_x = rp.x
					rear.pos_z = rp.z
					# Fair momentum exchange (no harsh 80 MPH drain!)
					var avg_spd := (front.speed_mps + rear.speed_mps) * 0.5
					front.speed_mps = maxf(front.speed_mps, avg_spd + 4.0)
					rear.speed_mps = maxf(rear.speed_mps * 0.94, front.speed_mps - 4.0)
					var kick := 1.0 if (rear.lateral >= front.lateral) else -1.0
					_shift_car_lat(rear, kick * 0.45)
					front.trigger_bump_sparks(0.0)
					rear.trigger_bump_sparks(kick)
					if (a.is_player or b.is_player) and _bump_callout_cd <= 0.0:
						_bump_callout_cd = 1.6
						hud.show_banner("BUMPER BUMP!", 1.0)
						sfx.play_land(0.6)

func _shift_car_lat(car: RacerController, delta_lat: float) -> void:
	car.lateral = clampf(car.lateral + delta_lat, -TrackBuilder.CAR_MAX_LATERAL, TrackBuilder.CAR_MAX_LATERAL)
	var p := track.world_pos_on_track(car.s, car.lateral, car.y)
	car.pos_x = p.x
	car.pos_z = p.z

func _handle_race_finish(rank: int) -> void:
	var ord := ["1ST PLACE", "2ND PLACE", "3RD PLACE", "4TH PLACE"]
	var rank_bonus: int = [250, 150, 100, 50][clampi(rank - 1, 0, 3)]
	var total_cr := player.credits_earned + rank_bonus
	save_mgr.add_rewards(total_cr, player.diamonds_collected)

	if cup_mode:
		# Rank all 4 racers by s for Cup points
		var standings := [{"name": "YOU", "s": player.s}]
		for r in rivals:
			standings.append({"name": r.racer_name, "s": r.s})
		standings.sort_custom(func(a, b): return float(a["s"]) > float(b["s"]))
		for idx in range(standings.size()):
			var nm: String = standings[idx]["name"]
			cup_points[nm] = int(cup_points.get(nm, 0)) + CUP_PTS[clampi(idx, 0, 3)]
		var cup_str := "GT CUP (%d/3): YOU %d  |  VEX %d  |  KIRA %d  |  JAX %d" % [
			cup_race_idx + 1, cup_points["YOU"], cup_points["VEX"], cup_points["KIRA"], cup_points["JAX"]
		]
		if cup_race_idx < 2:
			hud.show_finish(ord[clampi(rank - 1, 0, 3)], player.finish_time, player.diamonds_collected, total_cr, cup_str, true, "NEXT RACE (%d/3)" % (cup_race_idx + 2))
		else:
			if cup_points["YOU"] > save_mgr.cup_best:
				save_mgr.cup_best = cup_points["YOU"]
				save_mgr.save_data()
			hud.show_finish(ord[clampi(rank - 1, 0, 3)], player.finish_time, player.diamonds_collected, total_cr, cup_str + "  |  PODIUM COMPLETE!", false, "RACE AGAIN")
	else:
		hud.show_finish(ord[clampi(rank - 1, 0, 3)], player.finish_time, player.diamonds_collected, total_cr)

func _update_garage_camera(dt: float) -> void:
	var target := player.global_position + Vector3(0.0, 0.85, 0.0)
	var dist := 5.6
	var h := 1.85
	var pos := target + Vector3(sin(_garage_orbit) * dist, h, cos(_garage_orbit) * dist)
	camera.global_position = camera.global_position.lerp(pos, minf(1.0, dt * 8.0))
	camera.look_at(target + Vector3(0.0, -0.35, 0.0), Vector3.UP)
	camera.fov = lerpf(camera.fov, 54.0, minf(1.0, dt * 6.0))

func _update_camera(dt: float) -> void:
	var blended := lerp_angle(player.cam_track_yaw, player.vel_yaw, 0.36)
	if _cam_look == Vector3.ZERO and dt >= 0.9:
		_cam_yaw = blended
	var yaw_follow := 1.0 - exp(-2.2 * maxf(dt, 0.0001))
	if dt >= 0.9:
		_cam_yaw = blended
	else:
		_cam_yaw = lerp_angle(_cam_yaw, blended, yaw_follow)
	var back_dir := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))

	var target_extra := 1.0 if player.airborne else 0.0
	var damp_air := 1.0 - exp(-2.2 * maxf(dt, 0.0001))
	_cam_pitch_extra = lerpf(_cam_pitch_extra, target_extra, damp_air)

	var dist := 4.8 + _cam_pitch_extra * 0.32
	var height := 2.28 + _cam_pitch_extra * 0.36
	var target_cam_pos := player.global_position + back_dir * dist + Vector3(0, height, 0)

	# STRICT CAMERA FLOOR CLAMP: camera NEVER dips underneath the track surface!
	var cam_proj := track.project_world(target_cam_pos.x, target_cam_pos.z, player.y + 18.0)
	if bool(cam_proj["has_deck"]):
		_cam_track_y = float(cam_proj["y"])
		target_cam_pos.y = maxf(target_cam_pos.y, _cam_track_y + 1.25)
	else:
		_cam_track_y = player.y - 5.0

	camera.global_position = target_cam_pos

	if player.nitro_active and not player.finished:
		_shake_t += dt * 28.0
		camera.global_position += Vector3(sin(_shake_t) * 0.032, cos(_shake_t * 1.3) * 0.022, 0.0)
		if bool(cam_proj["has_deck"]):
			camera.global_position.y = maxf(camera.global_position.y, _cam_track_y + 1.20)

	var look_down_y := -1.0 * _cam_pitch_extra
	var look_target := player.global_position - back_dir * (14.0 + _cam_pitch_extra * 6.0) + Vector3(0, 1.05 + look_down_y, 0)
	_cam_look = look_target
	camera.look_at(_cam_look, Vector3.UP)

	if player.finished:
		_finish_cam = lerpf(_finish_cam, 1.0, 1.0 - exp(-2.2 * maxf(dt, 0.0001)))
		var finish_cam_pos := player.global_position + back_dir * 6.4 + Vector3(0, 2.4, 0)
		camera.global_position = camera.global_position.lerp(finish_cam_pos, 1.0 - exp(-2.8 * maxf(dt, 0.0001)))
		camera.look_at(player.global_position + Vector3(0, 1.0, 0), Vector3.UP)

	var target_fov := 82.0 if player.nitro_active else (70.0 if player.airborne else 65.0)
	if player.finished:
		target_fov = 62.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-4.5 * maxf(dt, 0.0001)))

func _live_rank() -> int:
	var rank := 1
	if player == null:
		return rank
	for r in rivals:
		if r.s > player.s + 1.0:
			rank += 1
	return rank

func _setup_web_debug_bridge() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.skyDropDebug = { ready: true };")

func _push_web_debug(dt: float) -> void:
	if not OS.has_feature("web"):
		return
	_debug_accum += dt
	if _debug_accum < 0.08:
		return
	_debug_accum = 0.0
	var wheel_min_y := player.visual.get_world_min_y() if player.visual != null else player.y
	var max_r_float := 0.0
	for r in rivals:
		if not r.airborne:
			var rs := track.sample_deck(r.s, r.y + 3.0, r.lateral)
			if bool(rs["has_deck"]):
				max_r_float = maxf(max_r_float, absf(r.y - float(rs["y"])))
	var c := save_mgr.get_custom(selected_car_id)
	var u := save_mgr.get_upgrades(selected_car_id)
	var js := "window.skyDropDebug = {ready:true,build:'%s',started:%s,paused:%s,finished:%s,garage:%s,countdown:%.2f,trackId:%d,trackName:'%s',reverse:%s,cupMode:%s,cupRace:%d,mph:%.1f,gear:%d,nitro:%.1f,nitroCap:%.1f,nitroActive:%s,airborne:%s,flipping:%s,flips:%d,slipstream:%s,drifting:%s,deckId:%d,s:%.1f,y:%.2f,wheelMinY:%.2f,camY:%.2f,camTrackY:%.2f,lateral:%.2f,diamonds:%d,credits:%d,carId:'%s',progress:%.3f,fov:%.1f,fps:%d,raceTime:%.2f,wallHits:%d,wall:%s,rank:%d,steer:%.2f,sliderSteer:%.2f,minCarSep:%.2f,rivalMaxFloat:%.3f,rivalS:[%.1f,%.1f,%.1f],rivalAir:[%s,%s,%s],paintIdx:%d,flameIdx:%d,glowIdx:%d,rimIdx:%d,upg:[%d,%d,%d]};" % [
		BUILD_STAMP,
		"true" if started else "false",
		"true" if paused else "false",
		"true" if player.finished else "false",
		"true" if garage_open else "false",
		countdown_timer,
		track.track_id,
		track.get_track_name(),
		"true" if track.reverse_mode else "false",
		"true" if cup_mode else "false",
		cup_race_idx,
		player.get_mph(),
		player.gear,
		player.nitro,
		player.nitro_cap,
		"true" if player.nitro_active else "false",
		"true" if player.airborne else "false",
		"true" if player.flipping else "false",
		player.flips_completed,
		"true" if player.slipstream_active else "false",
		"true" if player.is_drifting else "false",
		player.current_deck_id,
		player.s,
		player.y,
		wheel_min_y,
		camera.global_position.y,
		_cam_track_y,
		player.lateral,
		player.diamonds_collected,
		save_mgr.credits,
		selected_car_id,
		player.get_progress(),
		camera.fov,
		int(Engine.get_frames_per_second()),
		race_time,
		player.wall_hits,
		"true" if player.wall_contact else "false",
		_live_rank(),
		player.steer_val,
		hud.slider_steer,
		_min_car_sep,
		max_r_float,
		rivals[0].s, rivals[1].s, rivals[2].s,
		"true" if rivals[0].airborne else "false",
		"true" if rivals[1].airborne else "false",
		"true" if rivals[2].airborne else "false",
		int(c.get("paint_idx", 0)),
		int(c.get("flame_idx", 0)),
		int(c.get("underglow_idx", 0)),
		int(c.get("rim_idx", 0)),
		int(u.get("speed", 0)),
		int(u.get("grip", 0)),
		int(u.get("nitro", 0)),
	]
	JavaScriptBridge.eval(js)
