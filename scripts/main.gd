extends Node3D

const BUILD_STAMP := "2026-12-25-groundup-v3.1"

var save_mgr: SaveManager
var track: TrackBuilder
var sfx: SfxManager
var hud: GameHUD
var cam: Camera3D

var player: RacerController
var rivals: Array[RacerController] = []
var all_racers: Array[RacerController] = []

var started: bool = false
var paused: bool = false
var garage_open: bool = false
var cup_mode: bool = false
var cup_race_idx: int = 0
var cup_points: Dictionary = {"YOU": 0, "VEX": 0, "KIRA": 0, "JAX": 0}

var race_time: float = 0.0
var frozen_finish_time: float = 0.0
var frozen_finish_str: String = ""
var countdown_timer: float = 0.0
var _countdown_last_step: int = -1
var _perfect_launch_window: float = 0.0
var _perfect_launch_used: bool = false
var _boot_msec: int = 0

var _cam_up: Vector3 = Vector3.UP
var _cam_fwd: Vector3 = Vector3.FORWARD
var _cam_quat: Quaternion = Quaternion.IDENTITY
var _cam_fov: float = 70.0
var _cam_shake: float = 0.0
var _max_cam_delta_deg: float = 0.0
var _ignore_next_cam_delta: bool = true

var _garage_stage: Node3D
var _garage_car: CarVisual
var _garage_rot: float = 0.45

var _sparks: Array[Dictionary] = []
var _spark_mat: StandardMaterial3D
var _spark_mesh: BoxMesh

var _pair_bump_cd: Dictionary = {}
var _min_car_sep: float = 99.0
var _max_bump_drop_mph: float = 0.0
var _pre_step_player_mph: float = 0.0

# Override inputs for headless / automated testing
var _test_steer_override_active: bool = false
var _test_steer_val: float = 0.0
var _test_nitro_override_active: bool = false
var _test_nitro_val: bool = false
var _test_rev_override_active: bool = false
var _test_rev_val: bool = false

# Keep JS callbacks alive
var _js_callbacks: Array = []

func _ready() -> void:
	save_mgr = SaveManager.new()

	track = TrackBuilder.new()
	add_child(track)
	track.build_track(save_mgr.selected_track, save_mgr.reverse_mode)

	sfx = SfxManager.new()
	add_child(sfx)

	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.25
	cam.far = 2600.0
	add_child(cam)
	cam.make_current()

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(1.0, 0.72, 0.16)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(1.0, 0.56, 0.08)
	_spark_mat.emission_energy_multiplier = 4.5
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.16, 0.16, 0.52)

	# Create Player (real Jolt 3D RigidBody3D)
	player = RacerController.new()
	add_child(player)
	_apply_player_car_and_upgrades(save_mgr.selected_car, true)
	player.banner_event.connect(func(t: String, d: float): hud.show_banner(t, d))
	player.surge_fired.connect(func():
		_cam_shake = 0.42
		hud.flash_surge()
	)

	# Create 3 Real 3D Physics Rivals (RigidBody3D)
	var rival_specs := [
		{"name": "VEX",  "car": "viper-muscle", "paint": Color(0.08, 0.72, 1.0),  "pace": 0.99},
		{"name": "KIRA", "car": "hyper-nova",   "paint": Color(0.98, 0.16, 0.72), "pace": 0.96},
		{"name": "JAX",  "car": "baja-trophy",  "paint": Color(1.0, 0.52, 0.08),  "pace": 0.93},
	]
	for rs in rival_specs:
		var rv := RacerController.new()
		add_child(rv)
		rv.setup(track, sfx, rs["car"], false, rs["name"], rs["paint"])
		rv.ai_pace = float(rs["pace"])
		rivals.append(rv)

	all_racers = [player]
	for rv in rivals:
		all_racers.append(rv)

	_build_garage_stage()

	hud = GameHUD.new()
	add_child(hud)
	hud.bind_save(save_mgr)
	hud.race_started.connect(_on_race_started)
	hud.pause_toggled.connect(_on_pause_toggled)
	hud.restart_requested.connect(func(): _reset_race(true))
	hud.track_selected.connect(_on_track_selected)
	hud.reverse_toggled.connect(_on_reverse_toggled)
	hud.cup_mode_toggled.connect(_on_cup_mode_toggled)
	hud.next_cup_race_requested.connect(_on_next_cup_race)
	hud.stunt_requested.connect(func(kind: String): player.trigger_stunt(kind))
	hud.surge_requested.connect(func(): player.trigger_surge())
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
		player.setup(track, sfx, car_id, true, "YOU", paint, flame, glow, rim)
	else:
		player.set_car_model(car_id, paint, flame, glow, rim)

func _build_garage_stage() -> void:
	_garage_stage = Node3D.new()
	_garage_stage.position = Vector3(0.0, -480.0, 0.0)
	_garage_stage.visible = false
	add_child(_garage_stage)

	var plat := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 4.6
	cm.bottom_radius = 5.0
	cm.height = 0.45
	plat.mesh = cm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.06, 0.08, 0.16)
	pmat.metallic = 0.65
	pmat.roughness = 0.20
	plat.material_override = pmat
	plat.position = Vector3(0.0, -0.22, 0.0)
	_garage_stage.add_child(plat)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.45
	tm.outer_radius = 4.68
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.10, 0.94, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.10, 0.94, 1.0)
	rmat.emission_energy_multiplier = 3.2
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.04, 0.0)
	_garage_stage.add_child(ring)

	var glight := OmniLight3D.new()
	glight.light_color = Color(0.88, 0.95, 1.0)
	glight.light_energy = 3.2
	glight.omni_range = 18.0
	glight.position = Vector3(3.5, 5.2, 4.5)
	_garage_stage.add_child(glight)

	_garage_car = CarVisual.new()
	_garage_stage.add_child(_garage_car)
	_refresh_garage_car(save_mgr.selected_car)

func _refresh_garage_car(car_id: String) -> void:
	if _garage_car == null:
		return
	_garage_car.setup(
		car_id,
		save_mgr.get_paint_color(car_id),
		save_mgr.get_flame_color(car_id),
		save_mgr.get_underglow_color(car_id),
		save_mgr.get_rim_color(car_id)
	)

func _reset_race(auto_start: bool) -> void:
	race_time = 0.0
	frozen_finish_time = 0.0
	frozen_finish_str = ""
	paused = false
	started = auto_start
	countdown_timer = 2.1 if auto_start else 0.0
	_countdown_last_step = -1
	_perfect_launch_window = 0.0
	_perfect_launch_used = false
	_cam_up = Vector3.UP
	_cam_fwd = Vector3.FORWARD
	_cam_quat = Quaternion.IDENTITY
	_cam_fov = 70.0
	_cam_shake = 0.0
	_max_cam_delta_deg = 0.0
	_ignore_next_cam_delta = true
	_pair_bump_cd.clear()
	_min_car_sep = 99.0
	_max_bump_drop_mph = 0.0
	_test_steer_override_active = false
	_test_nitro_override_active = false
	_test_rev_override_active = false

	track.reset_collectibles()
	hud.reset_slider()
	hud.set_paused_ui(false)
	if not garage_open:
		hud.set_start_visible(not auto_start)

	player.reset_to_start(18.0, 0.0)
	player.input_enabled = false
	var grid := [[32.0, -4.4], [44.0, 4.4], [56.0, 0.0]]
	for i in range(rivals.size()):
		rivals[i].reset_to_start(float(grid[i][0]), float(grid[i][1]))
		rivals[i].input_enabled = false
	_update_rankings()
	_update_camera(1.0)

func _on_race_started() -> void:
	if Time.get_ticks_msec() - _boot_msec < 300:
		hud.set_start_visible(true)
		return
	garage_open = false
	_garage_stage.visible = false
	if cup_mode:
		cup_race_idx = 0
		cup_points = {"YOU": 0, "VEX": 0, "KIRA": 0, "JAX": 0}
		track.build_track(0, save_mgr.reverse_mode)
		save_mgr.selected_track = 0
	sfx.unlock_and_start()
	_reset_race(true)

func _on_next_cup_race() -> void:
	if cup_mode and cup_race_idx < 7:
		cup_race_idx += 1
		save_mgr.selected_track = cup_race_idx
		track.build_track(cup_race_idx, save_mgr.reverse_mode)
		hud.refresh_menus()
	_reset_race(true)

func _on_track_selected(tid: int) -> void:
	save_mgr.selected_track = clampi(tid, 0, track.get_track_count() - 1)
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
	hud.set_cup_button_state(enabled)

func _on_pause_toggled() -> void:
	if not started or garage_open:
		return
	paused = not paused
	hud.set_paused_ui(paused)

func _on_garage_opened() -> void:
	garage_open = true
	_garage_stage.visible = true
	_refresh_garage_car(save_mgr.selected_car)
	hud.set_garage_visible(true)

func _on_garage_closed() -> void:
	garage_open = false
	_garage_stage.visible = false
	_apply_player_car_and_upgrades(save_mgr.selected_car, false)
	hud.set_garage_visible(false)
	hud.refresh_menus()

func _on_garage_car_previewed(car_id: String) -> void:
	_refresh_garage_car(car_id)

func _on_garage_car_unlock_or_select(car_id: String, race_now: bool) -> void:
	if save_mgr.is_unlocked(car_id):
		save_mgr.selected_car = car_id
		save_mgr.save_data()
		_apply_player_car_and_upgrades(car_id, false)
		if race_now:
			_on_garage_closed()
			_on_race_started()
	else:
		if save_mgr.unlock_car(car_id):
			_apply_player_car_and_upgrades(car_id, false)
			if race_now:
				_on_garage_closed()
				_on_race_started()
		elif race_now:
			# Free test drive of locked car!
			_apply_player_car_and_upgrades(car_id, false)
			_on_garage_closed()
			_on_race_started()
	hud.refresh_menus()

func _on_garage_custom_changed(field: String, idx: int) -> void:
	var cid := hud._garage_preview_car
	save_mgr.set_custom_field(cid, field, idx)
	_refresh_garage_car(cid)
	if cid == save_mgr.selected_car:
		_apply_player_car_and_upgrades(cid, false)
	hud.refresh_menus()

func _on_garage_upgrade_requested(stat_name: String) -> void:
	var cid := hud._garage_preview_car
	if save_mgr.upgrade_stat(cid, stat_name):
		if cid == save_mgr.selected_car:
			_apply_player_car_and_upgrades(cid, false)
	hud.refresh_menus()

func _physics_process(dt: float) -> void:
	if garage_open:
		_garage_rot += dt * 0.65
		_garage_car.rotation.y = _garage_rot
		_garage_car.update_visuals(dt, 18.0, 0.0, true, false, 0.0, Vector3.ZERO, Vector3.UP, 0.0, false)
		_update_garage_camera()
		return

	if paused:
		sfx.update_engine(0.0, 1, false, false, true)
		return

	# Countdown 3-2-1-GO!
	if started and countdown_timer > 0.0:
		countdown_timer = maxf(0.0, countdown_timer - dt)
		var step := int(ceilf(countdown_timer / 0.7))
		if step != _countdown_last_step:
			_countdown_last_step = step
			if step > 0:
				hud.show_banner(str(step) + "...", 0.65)
			else:
				hud.show_banner("GO! HIT NITRO FOR LAUNCH!", 0.95)
				_perfect_launch_window = 0.65
				for r in all_racers:
					r.input_enabled = true

	# Feed player inputs
	player.steer_input = _test_steer_val if _test_steer_override_active else hud.steer_value
	player.nitro_input = _test_nitro_val if _test_nitro_override_active else hud.nitro_held
	player.brake_input = hud.brake_held
	player.rev_input = _test_rev_val if _test_rev_override_active else hud.rev_held

	if _perfect_launch_window > 0.0:
		_perfect_launch_window -= dt
		if not _perfect_launch_used and player.nitro_input:
			_perfect_launch_used = true
			player.trigger_perfect_launch()

	_pre_step_player_mph = player.speed_mph

	# Step all 4 real 3D Jolt RigidBody3D racers!
	if started and countdown_timer <= 0.0:
		if not player.finished:
			race_time += dt
		for r in all_racers:
			r.step_physics(dt, all_racers)
		_handle_car_contacts(dt)
		_update_rankings()
		_check_finish()
	else:
		for r in all_racers:
			r.step_physics(dt, all_racers)

	_update_sparks(dt)
	_update_camera(dt)

	# HUD update — uses exact frozen finish time once finished!
	var timer_str := frozen_finish_str if player.finished else hud.format_time(race_time)
	var rank_str := _rank_label(player.rank)
	var prog := clampf(player.progress_s / maxf(1.0, track.finish_s), 0.0, 1.0)
	hud.update_hud(
		player.speed_mph,
		player.gear,
		player.nitro,
		player.nitro_cap,
		player.surge_timer > 0.0,
		rank_str,
		prog,
		timer_str,
		save_mgr.credits + player.race_credits_earned,
		player.airborne,
		player.nitro_input and player.nitro > 1.5
	)
	sfx.update_engine(player.speed_mph, player.gear, player.nitro_input and player.nitro > 1.5, player.surge_timer > 0.0, paused or not started)

func _handle_car_contacts(dt: float) -> void:
	for k in _pair_bump_cd.keys():
		_pair_bump_cd[k] = maxf(0.0, float(_pair_bump_cd[k]) - dt)

	for i in range(all_racers.size()):
		for j in range(i + 1, all_racers.size()):
			var a := all_racers[i]
			var b := all_racers[j]
			var diff := b.global_position - a.global_position
			var d := diff.length()
			if a.is_player or b.is_player:
				if d < _min_car_sep:
					_min_car_sep = d
			var key := str(i) + "_" + str(j)
			if d < 3.45 and float(_pair_bump_cd.get(key, 0.0)) <= 0.0:
				_pair_bump_cd[key] = 0.42
				var dir := diff.normalized() if d > 0.01 else Vector3.RIGHT
				# Fair arcade shove: push rival forward/aside & cap player speed loss <= 12 MPH!
				if a.is_player:
					b.linear_velocity += dir * 11.0 + (-a.global_transform.basis.z) * 8.0
					var min_keep := maxf(20.0, (_pre_step_player_mph - 11.0) / 2.23694)
					if a.linear_velocity.length() < min_keep:
						a.linear_velocity = (-a.global_transform.basis.z) * min_keep
					var drop := maxf(0.0, _pre_step_player_mph - a.linear_velocity.length() * 2.23694)
					_max_bump_drop_mph = maxf(_max_bump_drop_mph, drop)
					_spawn_sparks((a.global_position + b.global_position) * 0.5 + Vector3.UP * 0.8)
					sfx.play_bump(0.8)
					_cam_shake = 0.25
				elif b.is_player:
					a.linear_velocity -= dir * 11.0
					_spawn_sparks((a.global_position + b.global_position) * 0.5 + Vector3.UP * 0.8)
					sfx.play_bump(0.8)
					_cam_shake = 0.25

func _spawn_sparks(pos: Vector3) -> void:
	for _k in range(8):
		var mi := MeshInstance3D.new()
		mi.mesh = _spark_mesh
		mi.material_override = _spark_mat
		mi.position = pos
		add_child(mi)
		var vel := Vector3(randf_range(-10.0, 10.0), randf_range(3.0, 11.0), randf_range(-10.0, 10.0))
		_sparks.append({"node": mi, "vel": vel, "life": 0.42})

func _update_sparks(dt: float) -> void:
	var i := _sparks.size() - 1
	while i >= 0:
		var sp := _sparks[i]
		sp["life"] = float(sp["life"]) - dt
		var mi: MeshInstance3D = sp["node"]
		if float(sp["life"]) <= 0.0:
			if is_instance_valid(mi):
				mi.queue_free()
			_sparks.remove_at(i)
		else:
			var v: Vector3 = sp["vel"]
			v.y -= 24.0 * dt
			sp["vel"] = v
			if is_instance_valid(mi):
				mi.position += v * dt
				mi.scale = Vector3.ONE * clampf(float(sp["life"]) * 2.4, 0.1, 1.0)
		i -= 1

func _update_rankings() -> void:
	var sorted := all_racers.duplicate()
	sorted.sort_custom(func(a: RacerController, b: RacerController) -> bool:
		return a.progress_s > b.progress_s
	)
	for i in range(sorted.size()):
		sorted[i].rank = i + 1

func _rank_label(r: int) -> String:
	match r:
		1: return "1ST / 4"
		2: return "2ND / 4"
		3: return "3RD / 4"
		_: return "4TH / 4"

func _check_finish() -> void:
	if player.finished:
		return
	if player.progress_s >= track.finish_s:
		player.finished = true
		frozen_finish_time = race_time
		frozen_finish_str = hud.format_time(frozen_finish_time)
		player.finish_time = frozen_finish_time

		var rank_bonus: int = int([260, 175, 110, 65][clampi(player.rank - 1, 0, 3)])
		var total_cr := rank_bonus + player.race_credits_earned
		save_mgr.add_rewards(total_cr)
		hud.refresh_menus()

		var cup_txt := ""
		var next_txt := "RACE AGAIN"
		if cup_mode:
			var pts := [10, 6, 4, 2]
			for r in all_racers:
				var p_add: int = pts[clampi(r.rank - 1, 0, 3)]
				cup_points[r.racer_name] = int(cup_points.get(r.racer_name, 0)) + p_add
			cup_txt = "GT CUP (" + str(cup_race_idx + 1) + "/8) — YOU: " + str(cup_points["YOU"]) + " PTS"
			if cup_race_idx < 7:
				next_txt = "NEXT CUP RACE (" + str(cup_race_idx + 2) + "/8)"
			else:
				next_txt = "NEW GT CUP"

		hud.show_finish(_rank_label(player.rank), frozen_finish_str, total_cr, cup_txt, next_txt)

func _update_garage_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	var portrait := vp.y > vp.x
	var base_p := _garage_stage.global_position
	cam.fov = 44.0
	if portrait:
		# Frame 3D car cleanly in upper half above the Garage panel!
		cam.global_position = base_p + Vector3(0.0, 2.35, 7.6)
		cam.look_at(base_p + Vector3(0.0, -0.35, 0.0), Vector3.UP)
	else:
		# Frame 3D car cleanly on the left beside the right-hand Garage panel!
		cam.global_position = base_p + Vector3(2.4, 2.05, 6.8)
		cam.look_at(base_p + Vector3(2.1, 0.65, 0.0), Vector3.UP)

func _update_camera(dt: float) -> void:
	if player == null:
		return
	var car_pos := player.global_position
	var car_fwd := (-player.global_transform.basis.z).normalized()
	var car_up := player.global_transform.basis.y.normalized()

	# Smoothly filter forward & up vectors (follows car surface normal through 360 loops with ZERO gimbal singularity!)
	var target_up := car_up if (player.grounded or player.in_loop) else Vector3.UP
	if dt >= 0.99:
		_cam_up = target_up
		_cam_fwd = car_fwd
	else:
		# Spherical-safe lerp: if nearly opposite, bias along car_fwd to avoid zero-vector cancellation
		var up_mix := _cam_up.lerp(target_up, minf(1.0, dt * (9.0 if player.in_loop else 6.0)))
		if up_mix.length_squared() < 0.0001:
			up_mix = car_up
		_cam_up = up_mix.normalized()
		var fwd_mix := _cam_fwd.lerp(car_fwd, minf(1.0, dt * 8.5))
		if fwd_mix.length_squared() < 0.0001:
			fwd_mix = car_fwd
		_cam_fwd = fwd_mix.normalized()

	var surge_on := player.surge_timer > 0.0
	var nitro_on := (player.nitro_input and player.nitro > 1.5 and player.input_enabled) or player.pad_boost_timer > 0.0
	var dist := 6.1 if surge_on else (6.5 if nitro_on else 6.8)
	var height := 2.05 if surge_on else (2.30 if player.in_loop else 2.20)
	var desired_pos := car_pos - _cam_fwd * dist + _cam_up * height

	# Strictly prevent camera under-track dip on normal decks!
	if not player.in_loop and track != null and track.frames.size() > 0:
		var fr := track.frames[clampi(player.frame_idx, 0, track.frames.size() - 1)]
		if not bool(fr["is_gap"]):
			var min_cam_y: float = float(fr["pos"].y) + 1.20
			if desired_pos.y < min_cam_y:
				desired_pos.y = min_cam_y

	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - dt * 1.4)
		desired_pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * (_cam_shake * 0.30)

	var new_pos := desired_pos if dt >= 0.99 else cam.global_position.lerp(desired_pos, minf(1.0, dt * 14.0))

	# ZERO look_at! Build orthonormal camera Basis via Gram-Schmidt & interpolate with Quaternion.slerp!
	var look_target := car_pos + _cam_fwd * 12.0 + _cam_up * 1.15
	var look_dir := (look_target - new_pos)
	if look_dir.length_squared() < 0.001:
		look_dir = _cam_fwd
	var z_axis := (-look_dir).normalized()
	var proj_up := _cam_up - z_axis * _cam_up.dot(z_axis)
	if proj_up.length_squared() < 0.0001:
		proj_up = cam.global_transform.basis.y
	var y_axis := proj_up.normalized()
	var x_axis := y_axis.cross(z_axis).normalized()
	y_axis = z_axis.cross(x_axis).normalized()
	var target_q := Basis(x_axis, y_axis, z_axis).orthonormalized().get_rotation_quaternion()

	var prev_q := _cam_quat
	if dt >= 0.99 or _ignore_next_cam_delta:
		_cam_quat = target_q
		_ignore_next_cam_delta = false
	else:
		_cam_quat = _cam_quat.slerp(target_q, minf(1.0, dt * (8.5 if player.in_loop else 10.0))).normalized()
		var delta_deg := rad_to_deg(prev_q.angle_to(_cam_quat))
		if delta_deg > _max_cam_delta_deg:
			_max_cam_delta_deg = delta_deg

	cam.global_transform = Transform3D(Basis(_cam_quat), new_pos)

	# Strong dynamic FOV stretch on speed, Nitro, and Surge!
	var target_fov := 70.0 + clampf((player.speed_mph - 140.0) / 160.0, 0.0, 1.0) * 10.0
	if nitro_on:
		target_fov = maxf(target_fov, 84.0)
	if surge_on:
		target_fov = 96.0
	_cam_fov = lerpf(_cam_fov, target_fov, minf(1.0, dt * 9.0))
	cam.fov = _cam_fov

func get_debug_state() -> Dictionary:
	var rival_list := []
	for rv in rivals:
		rival_list.append({
			"name": rv.racer_name,
			"pos": [rv.global_position.x, rv.global_position.y, rv.global_position.z],
			"progress_s": rv.progress_s,
			"rank": rv.rank,
			"mph": rv.speed_mph,
		})
	var t_names := []
	for i in range(track.get_track_count()):
		t_names.append(track.get_track_name(i))
	return {
		"build_stamp": BUILD_STAMP,
		"diamond_count": track.get_diamond_count(),
		"has_diamond_ui": hud.has_diamond_ui(),
		"track_id": track.track_id,
		"track_name": track.get_track_name(),
		"track_names": t_names,
		"reverse_mode": track.reverse_mode,
		"started": started,
		"garage_open": garage_open,
		"racing_hud_hidden": hud.is_racing_hud_hidden(),
		"stunt_buttons_visible": hud.are_stunt_buttons_visible(),
		"slider_val": hud.steer_value,
		"slider_rect": hud.get_slider_css_rect(),
		"reverse_btn_rect": hud.get_reverse_btn_css_rect(),
		"surge_btn_rect": hud.get_surge_btn_css_rect(),
		"fov": cam.fov,
		"max_cam_delta_deg": _max_cam_delta_deg,
		"hud_buttons": hud.get_hud_button_css_rects(),
		"split_deck_zones": track.split_deck_zones,
		"cam_y": cam.global_position.y,
		"min_car_sep": _min_car_sep,
		"max_bump_drop_mph": _max_bump_drop_mph,
		"player": {
			"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
			"mph": player.speed_mph,
			"signed_mph": player.signed_mph,
			"max_slip_deg": player.max_slip_deg,
			"auto_unstick_count": player.auto_unstick_count,
			"basis_up_y": player.global_transform.basis.y.y,
			"grounded": player.grounded,
			"grounded_wheels": player.grounded_wheels,
			"airborne": player.airborne,
			"in_loop": player.in_loop,
			"loop_inverted_seen": player.loop_inverted_seen,
			"loop_completed_count": player.loop_completed_count,
			"pop_back_count": player.pop_back_count,
			"max_step_jump": player.max_step_jump,
			"progress_s": player.progress_s,
			"lateral": player.lateral,
			"rank": player.rank,
			"nitro": player.nitro,
			"surge_active": player.surge_timer > 0.0,
			"stunts_completed": player.stunts_completed,
			"race_time": race_time,
			"hud_timer_text": hud.get_hud_timer_text(),
			"finish_timer_text": hud.get_finish_timer_text(),
			"finished": player.finished,
		},
		"rivals": rival_list,
	}

func _setup_web_debug_bridge() -> void:
	if not OS.has_feature("web"):
		return
	var win := JavaScriptBridge.get_interface("window")
	if win == null:
		return
	JavaScriptBridge.eval("window.__skyDropDebug = {};")
	var dbg = JavaScriptBridge.get_interface("window").__skyDropDebug

	var cb_state := JavaScriptBridge.create_callback(func(_args):
		var js_json := JSON.stringify(get_debug_state())
		JavaScriptBridge.get_interface("window").__skyDropDebug._lastState = js_json
	)
	var cb_start := JavaScriptBridge.create_callback(func(args):
		var tid := int(args[0]) if args.size() > 0 else 0
		var rev := bool(args[1]) if args.size() > 1 else false
		save_mgr.selected_track = clampi(tid, 0, track.get_track_count() - 1)
		save_mgr.reverse_mode = rev
		track.build_track(save_mgr.selected_track, rev)
		garage_open = false
		_garage_stage.visible = false
		hud.set_garage_visible(false)
		_reset_race(true)
		countdown_timer = 0.0
		for r in all_racers:
			r.input_enabled = true
		return "ok"
	)
	var cb_steer := JavaScriptBridge.create_callback(func(args):
		if args.size() > 0 and args[0] != null:
			_test_steer_override_active = true
			_test_steer_val = clampf(float(args[0]), -1.0, 1.0)
		else:
			_test_steer_override_active = false
		return "ok"
	)
	var cb_nitro := JavaScriptBridge.create_callback(func(args):
		if args.size() > 0 and args[0] != null:
			_test_nitro_override_active = true
			_test_nitro_val = bool(args[0])
		else:
			_test_nitro_override_active = false
		return "ok"
	)
	var cb_surge := JavaScriptBridge.create_callback(func(_args):
		var ok := player.trigger_surge()
		JavaScriptBridge.get_interface("window").__skyDropDebug._lastSurge = "ok" if ok else "denied"
	)
	var cb_stunt := JavaScriptBridge.create_callback(func(args):
		var kind := str(args[0]) if args.size() > 0 else "barrel_roll"
		return "ok" if player.trigger_stunt(kind) else "denied"
	)
	var cb_garage := JavaScriptBridge.create_callback(func(args):
		var open_v := bool(args[0]) if args.size() > 0 else true
		if open_v:
			_on_garage_opened()
		else:
			_on_garage_closed()
		return "ok"
	)
	var cb_menu := JavaScriptBridge.create_callback(func(_args):
		garage_open = false
		_garage_stage.visible = false
		started = false
		hud.set_start_visible(true)
		return "ok"
	)
	var cb_tp_loop := JavaScriptBridge.create_callback(func(_args):
		if track.loop_entries.size() > 0:
			var fi: int = int(track.loop_entries[0]["frame_idx"])
			player.teleport_to_frame(fi, 108.0, 0.0)
			player.nitro = 80.0
			player.max_step_jump = 0.0
			player.pop_back_count = 0
			_max_cam_delta_deg = 0.0
			_ignore_next_cam_delta = true
			return "ok"
		return "no_loop"
	)
	var cb_tp_jump := JavaScriptBridge.create_callback(func(_args):
		if track.jump_entries.size() > 0:
			var fi: int = maxi(0, int(track.jump_entries[0]["frame_idx"]) - 6)
			player.teleport_to_frame(fi, 112.0, 0.0)
			player.nitro = 85.0
			return "ok"
		return "no_jump"
	)
	var cb_tp_curve := JavaScriptBridge.create_callback(func(_args):
		var fi: int = maxi(18, track.first_curve_frame - 3)
		player.teleport_to_frame(fi, 85.0, 0.0)
		return "ok"
	)
	var cb_tp_finish := JavaScriptBridge.create_callback(func(_args):
		var fr := track.get_frame_at_s(track.finish_s - 70.0)
		var proj := track.project_progress(fr["pos"], 0)
		player.teleport_to_frame(int(proj["frame_idx"]), 105.0, 0.0)
		return "ok"
	)
	var cb_reverse := JavaScriptBridge.create_callback(func(args):
		var rv := bool(args[0]) if args.size() > 0 else (not save_mgr.reverse_mode)
		_on_reverse_toggled(rv)
		return "ok"
	)

	var cb_rev := JavaScriptBridge.create_callback(func(args):
		if args.size() > 0 and args[0] != null:
			_test_rev_override_active = true
			_test_rev_val = bool(args[0])
		else:
			_test_rev_override_active = false
		return "ok"
	)
	var cb_tp_split := JavaScriptBridge.create_callback(func(_args):
		if track.split_deck_zones.size() > 0:
			var z: Dictionary = track.split_deck_zones[0]
			player.teleport_to_frame(int(z["start_frame"]) + 8, 86.0, float(z["lat_center"]))
			_ignore_next_cam_delta = true
			return "ok"
		return "no_split"
	)
	_js_callbacks = [cb_state, cb_start, cb_steer, cb_nitro, cb_surge, cb_stunt, cb_garage, cb_menu, cb_tp_loop, cb_tp_jump, cb_tp_curve, cb_tp_finish, cb_reverse, cb_rev, cb_tp_split]
	dbg.getState = cb_state
	dbg.startRace = cb_start
	dbg.setSteer = cb_steer
	dbg.setNitro = cb_nitro
	dbg.triggerSurge = cb_surge
	dbg.triggerStunt = cb_stunt
	dbg.setGarage = cb_garage
	dbg.showMenu = cb_menu
	dbg.tpLoop = cb_tp_loop
	dbg.tpJump = cb_tp_jump
	dbg.tpCurve = cb_tp_curve
	dbg.tpFinish = cb_tp_finish
	dbg.setReverse = cb_reverse
	dbg.setRev = cb_rev
	dbg.tpSplit = cb_tp_split
