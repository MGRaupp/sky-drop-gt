extends Node3D

var track: TrackBuilder
var sfx: SfxManager
var hud: GameHUD
var camera: Camera3D

var player: RacerController
var rivals: Array[RacerController] = []

var started: bool = false
var paused: bool = false
var race_time: float = 0.0
var selected_car_id: String = "apex-gt"
var tilt_enabled: bool = false
var _was_airborne: bool = false
var _cam_pitch_extra: float = 0.0
var _cam_look: Vector3 = Vector3.ZERO
var _cam_yaw: float = 0.0
var _shake_t: float = 0.0
var _debug_accum: float = 0.0
var _boot_msec: int = 0
var _finish_cam: float = 0.0
var _player_active_t: float = 0.0
const BUILD_STAMP := "2026-12-25-crisp-steer-rails"

func _ready() -> void:
	sfx = SfxManager.new()
	add_child(sfx)

	track = TrackBuilder.new()
	add_child(track)

	camera = Camera3D.new()
	camera.fov = 65.0
	camera.near = 0.12
	camera.far = 2200.0
	add_child(camera)
	camera.current = true

	player = RacerController.new()
	add_child(player)
	player.setup(track, sfx, selected_car_id, true, "YOU", Color(1, 1, 1))

	var rival_specs := [
		["VEX", "viper-muscle", Color(0.0, 0.9, 1.0), Color(0.06, 0.68, 0.96), 0.97, 22.0, -3.5],
		["KIRA", "hyper-nova", Color(1.0, 0.25, 0.82), Color(0.95, 0.15, 0.68), 0.94, 34.0, 3.5],
		["JAX", "solaris-x", Color(1.0, 0.78, 0.15), Color(0.98, 0.80, 0.12), 0.91, 46.0, 0.0],
	]
	for rs in rival_specs:
		var r := RacerController.new()
		r.ai_skill = float(rs[4])
		add_child(r)
		r.setup(track, sfx, rs[1], false, rs[0], rs[2], rs[3])
		rivals.append(r)

	hud = GameHUD.new()
	add_child(hud)
	hud.race_started.connect(_on_race_started)
	hud.pause_toggled.connect(_on_pause_toggled)
	hud.restart_requested.connect(_on_restart)
	hud.car_selected.connect(_on_car_selected)
	hud.tilt_toggled.connect(func(e: bool): tilt_enabled = e)
	hud.mute_toggled.connect(func(m: bool): sfx.set_muted(m))

	_boot_msec = Time.get_ticks_msec()
	_reset_race(false)
	_setup_web_debug_bridge()

func _reset_race(auto_start: bool) -> void:
	race_time = 0.0
	paused = false
	started = auto_start
	_was_airborne = false
	_cam_pitch_extra = 0.0
	track.reset_collectibles()
	hud.set_paused_ui(false)
	hud.set_start_visible(not auto_start)

	player.reset_to_start(10.0, 0.0)
	var starts := [[24.0, -3.8], [36.0, 3.8], [48.0, 0.0]]
	for i in range(rivals.size()):
		rivals[i].reset_to_start(float(starts[i][0]), float(starts[i][1]))
	_update_camera(1.0)

func _on_race_started() -> void:
	# Ignore accidental taps during the first moment of load / phone rotation.
	if Time.get_ticks_msec() - _boot_msec < 700:
		hud.set_start_visible(true)
		return
	if started:
		return
	started = true
	paused = false
	hud.set_start_visible(false)
	sfx.unlock_and_start()
	hud.show_banner("GO! HIT THE SKY RAMP!", 1.8)

func _on_pause_toggled() -> void:
	if not started or player.finished:
		return
	paused = not paused
	hud.set_paused_ui(paused)
	sfx.update_engine(0.0, 1, false, paused)

func _on_restart() -> void:
	sfx.unlock_and_start()
	_reset_race(true)
	hud.show_banner("RACE RESTARTED!", 1.2)

func _on_car_selected(car_id: String) -> void:
	selected_car_id = car_id
	player.set_car_model(car_id)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE or kc == KEY_P:
			_on_pause_toggled()
		elif not started and (kc == KEY_SPACE or kc == KEY_ENTER):
			hud.set_start_visible(false)
			_on_race_started()

func _process(dt: float) -> void:
	var cdt := clampf(dt, 0.0, 0.05)

	if not started:
		# Showcase camera slowly orbiting behind player car on the sunset skyway
		_update_camera(cdt)
		_push_web_debug(cdt)
		return

	if paused:
		_push_web_debug(cdt)
		return

	race_time += cdt

	# Gather player input (Keyboard + Touch buttons + Drag + Optional Tilt)
	var steer := 0.0
	# Positive steer yaw turns the car toward negative lateral (screen left).
	# Left controls must therefore add positive steer, and right controls subtract it.
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or hud.touch_left:
		steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or hud.touch_right:
		steer -= 1.0
	if absf(hud.drag_steer) > 0.05:
		steer = clampf(steer - hud.drag_steer, -1.0, 1.0)
	if tilt_enabled:
		var accel := Input.get_accelerometer()
		if accel.length() > 0.1:
			steer = clampf(steer - clampf(accel.x * 0.28, -1.0, 1.0), -1.0, 1.0)

	var want_nitro := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT) or hud.touch_nitro
	var want_brake := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)

	var prev_finished := player.finished
	player.step_racer(cdt, steer, want_nitro, want_brake, race_time)

	# Airborne sky-drop banner
	if player.airborne and not _was_airborne:
		hud.show_banner("SKY DROP! STEER MID-AIR!", 1.5)
	_was_airborne = player.airborne

	if absf(steer) > 0.05:
		_player_active_t = 6.0
	else:
		_player_active_t = maxf(0.0, _player_active_t - cdt)

	for r in rivals:
		r.rubber_target_s = player.s
		r.step_racer(cdt, 0.0, false, false, race_time)
		# Crisp rival fender bump physics when rubbing sides on same deck
		if absf(player.s - r.s) < 4.6 and absf(player.y - r.y) < 2.5:
			var lat_diff := player.lateral - r.lateral
			if absf(lat_diff) < 2.2:
				var push := (1.0 if lat_diff >= 0.0 else -1.0) * (2.2 - absf(lat_diff)) * 0.55
				player.lateral = clampf(player.lateral + push, -TrackBuilder.CAR_MAX_LATERAL, TrackBuilder.CAR_MAX_LATERAL)
				r.lateral = clampf(r.lateral - push, -TrackBuilder.CAR_MAX_LATERAL, TrackBuilder.CAR_MAX_LATERAL)

	# Pack rubber-band only after the player has actually steered, and not while
	# a slow wall-grind is happening. Hands-free never steers, so rivals can pull away.
	var pack_ok := _player_active_t > 0.0 and player.speed_mps > 42.0 and not player.finished
	if pack_ok and player.wall_contact and player.speed_mps < 36.0:
		pack_ok = false
	if pack_ok:
		var slots := [32.0, 68.0, -36.0]
		for i in range(rivals.size()):
			var rv := rivals[i]
			if rv.finished:
				continue
			var want := player.s + float(slots[i])
			var gap := want - rv.s
			if absf(rv.s - player.s) > 110.0 or absf(gap) > 28.0:
				var pull_rate := 180.0 if absf(rv.s - player.s) > 110.0 else 80.0
				var step := clampf(gap, -pull_rate * cdt, pull_rate * cdt)
				rv.s += step
				var rp := rv.track.world_pos_on_track(rv.s, rv.lateral, rv.y)
				rv.pos_x = rp.x
				rv.pos_z = rp.z

	# Compute live rank
	var rank := 1
	var rival_progs := []
	for r in rivals:
		if r.s > player.s:
			rank += 1
		rival_progs.append(r.get_progress())

	if player.finished and not prev_finished:
		var ord := ["1ST PLACE", "2ND PLACE", "3RD PLACE", "4TH PLACE"]
		hud.show_finish(ord[clampi(rank - 1, 0, 3)], player.finish_time, player.diamonds_collected)

	sfx.update_engine(player.get_mph(), player.gear, player.nitro_active, paused)
	hud.update_hud(cdt, player.get_mph(), player.gear, player.nitro, player.nitro_active, rank, rivals.size() + 1, player.diamonds_collected, player.get_progress(), rival_progs)
	_update_camera(cdt)
	_push_web_debug(cdt)

func _update_camera(dt: float) -> void:
	var blended := lerp_angle(player.cam_track_yaw, player.vel_yaw, 0.38)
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

	var dist := 4.7 + _cam_pitch_extra * 0.3
	var height := 2.25 + _cam_pitch_extra * 0.35
	var target_cam_pos := player.global_position + back_dir * dist + Vector3(0, height, 0)

	camera.global_position = target_cam_pos

	if player.nitro_active and not player.finished:
		_shake_t += dt * 28.0
		camera.global_position += Vector3(sin(_shake_t) * 0.035, cos(_shake_t * 1.3) * 0.025, 0.0)

	var look_down_y := -1.1 * _cam_pitch_extra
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
	var js := "window.skyDropDebug = {ready:true,started:%s,paused:%s,finished:%s,mph:%.1f,gear:%d,nitro:%.1f,nitroActive:%s,airborne:%s,deckId:%d,s:%.1f,y:%.1f,lateral:%.2f,diamonds:%d,carId:'%s',progress:%.3f,fov:%.1f,fps:%d,raceTime:%.2f,speed:%.1f,trackLen:%.0f,build:'%s',respawned:%s,heading:%.3f,roll:%.3f,wallHits:%d,wall:%s,rank:%d,steer:%.2f,susp:%.3f,rivalS:[%.1f,%.1f,%.1f],rivalMph:[%.1f,%.1f,%.1f],rivalWall:[%d,%d,%d],camYaw:%.3f,airBoost:%s,rings:%d,camDist:%.2f,camBehind:%.2f};" % [
		"true" if started else "false",
		"true" if paused else "false",
		"true" if player.finished else "false",
		player.get_mph(),
		player.gear,
		player.nitro,
		"true" if player.nitro_active else "false",
		"true" if player.airborne else "false",
		player.current_deck_id,
		player.s,
		player.y,
		player.lateral,
		player.diamonds_collected,
		selected_car_id,
		player.get_progress(),
		camera.fov,
		int(Engine.get_frames_per_second()),
		race_time,
		player.speed_mps,
		TrackBuilder.TRACK_LENGTH,
		BUILD_STAMP,
		"true" if player.respawned else "false",
		player.heading_yaw,
		player.body_roll,
		player.wall_hits,
		"true" if player.wall_contact else "false",
		_live_rank(),
		player.steer_val,
		player.susp_offset,
		rivals[0].s, rivals[1].s, rivals[2].s,
		rivals[0].get_mph(), rivals[1].get_mph(), rivals[2].get_mph(),
		rivals[0].wall_hits, rivals[1].wall_hits, rivals[2].wall_hits,
		_cam_yaw,
		"true" if player.air_boost else "false",
		player.ring_hits,
		camera.global_position.distance_to(player.global_position),
		(camera.global_position - player.global_position).dot(Vector3(sin(player.heading_yaw), 0.0, cos(player.heading_yaw))),
	]
	JavaScriptBridge.eval(js)

func _live_rank() -> int:
	var rank := 1
	if player == null:
		return rank
	for r in rivals:
		if r.s > player.s + 1.0:
			rank += 1
	return rank

