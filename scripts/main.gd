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
var _debug_accum: float = 0.0

func _ready() -> void:
	sfx = SfxManager.new()
	add_child(sfx)

	track = TrackBuilder.new()
	add_child(track)

	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.35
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
	started = true
	paused = false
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
	var cdt := minf(dt, 0.05)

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
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or hud.touch_left:
		steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or hud.touch_right:
		steer += 1.0
	if absf(hud.drag_steer) > 0.05:
		steer = clampf(steer + hud.drag_steer, -1.0, 1.0)
	if tilt_enabled:
		var accel := Input.get_accelerometer()
		if accel.length() > 0.1:
			steer = clampf(steer + clampf(accel.x * 0.28, -1.0, 1.0), -1.0, 1.0)

	var want_nitro := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT) or hud.touch_nitro
	var want_brake := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)

	var prev_finished := player.finished
	player.step_racer(cdt, steer, want_nitro, want_brake, race_time)

	# Airborne sky-drop banner
	if player.airborne and not _was_airborne:
		hud.show_banner("SKY DROP! STEER MID-AIR!", 1.5)
	_was_airborne = player.airborne

	for r in rivals:
		r.step_racer(cdt, 0.0, false, false, race_time)
		# Crisp rival fender bump physics when rubbing sides on same deck
		if absf(player.s - r.s) < 4.6 and absf(player.y - r.y) < 2.5:
			var lat_diff := player.lateral - r.lateral
			if absf(lat_diff) < 2.2:
				var push := (1.0 if lat_diff >= 0.0 else -1.0) * (2.2 - absf(lat_diff)) * 0.55
				player.lateral = clampf(player.lateral + push, -TrackBuilder.CAR_MAX_LATERAL, TrackBuilder.CAR_MAX_LATERAL)
				r.lateral = clampf(r.lateral - push, -TrackBuilder.CAR_MAX_LATERAL, TrackBuilder.CAR_MAX_LATERAL)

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
	var sample := track.sample_deck(player.s, player.y)
	var yaw := float(sample["yaw"])
	var back_dir := Vector3(sin(yaw), 0.0, cos(yaw))

	# During sky-drop jumps, elevate camera slightly & tilt down so lower deck stays clearly visible!
	var air_factor := 1.0 if player.airborne else 0.0
	var target_extra := 1.0 if player.airborne else 0.0
	_cam_pitch_extra = lerpf(_cam_pitch_extra, target_extra, minf(1.0, dt * 4.5))

	var dist := 7.8 + (1.3 if player.nitro_active else 0.0) + _cam_pitch_extra * 2.2
	var height := 2.95 + _cam_pitch_extra * 3.8
	var target_cam_pos := player.global_position + back_dir * dist + Vector3(0, height, 0)

	if dt >= 0.9:
		camera.global_position = target_cam_pos
	else:
		camera.global_position = camera.global_position.lerp(target_cam_pos, minf(1.0, dt * 9.0))

	# Look ahead of car — and tilt look target down toward lower landing deck when airborne
	var look_down_y := -10.5 * _cam_pitch_extra
	var look_target := player.global_position - back_dir * (18.0 + _cam_pitch_extra * 14.0) + Vector3(0, 1.35 + look_down_y, 0)
	camera.look_at(look_target, Vector3.UP)

	var target_fov := 85.0 if player.nitro_active else (74.0 if air_factor > 0.5 else 68.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, dt * 7.5))

func _setup_web_debug_bridge() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.skyDropDebug = { ready: true }; window._skyDropWarpS = -1;")

func _push_web_debug(dt: float) -> void:
	if not OS.has_feature("web"):
		return
	var ws = JavaScriptBridge.eval("window._skyDropWarpS || -1")
	if (ws is int or ws is float) and float(ws) > 0.0:
		player.s = float(ws)
		player.speed_mps = maxf(player.speed_mps, 98.0)
		JavaScriptBridge.eval("window._skyDropWarpS = -1;")
	_debug_accum += dt
	if _debug_accum < 0.08:
		return
	_debug_accum = 0.0
	var js := "window.skyDropDebug = {ready:true,started:%s,paused:%s,finished:%s,mph:%.1f,gear:%d,nitro:%.1f,nitroActive:%s,airborne:%s,deckId:%d,s:%.1f,y:%.1f,lateral:%.2f,diamonds:%d,carId:'%s',progress:%.3f,fov:%.1f,fps:%d};" % [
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
	]
	JavaScriptBridge.eval(js)
