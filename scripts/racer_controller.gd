extends Node3D
class_name RacerController

const MPS_TO_MPH: float = 2.23694
const GRAVITY: float = 27.0

var racer_name: String = "PLAYER"
var is_player: bool = false
var ai_skill: float = 1.0
var ai_lane_target: float = 0.0
var ai_lane_timer: float = 0.0
var dot_color: Color = Color(0.1, 0.9, 1.0)
var rubber_target_s: float = 0.0

var visual: CarVisual
var track: TrackBuilder
var sfx: SfxManager

# World-space driving state. Heading is NOT locked to the track spline.
var pos_x: float = 0.0
var pos_z: float = 0.0
var heading_yaw: float = 0.0
var vel_yaw: float = 0.0
var cam_track_yaw: float = 0.0
var ring_hits: int = 0
var air_boost: bool = false
var s: float = 0.0
var lateral: float = 0.0
var y: float = 180.0
var speed_mps: float = 0.0
var vy: float = 0.0
var steer_val: float = 0.0
var pitch: float = 0.0
var body_roll: float = 0.0
var drift_kick: float = 0.0
var airborne: bool = false
var air_time: float = 0.0
var current_deck_id: int = 0
var susp_offset: float = 0.0
var susp_vel: float = 0.0
var wall_contact: bool = false
var wall_hits: int = 0
var grind_time: float = 0.0
var respawned: bool = false
var respawn_lock: float = 0.0
var _was_wall: bool = false
var player_has_steered: bool = false

var nitro: float = 48.0
var nitro_active: bool = false
var diamonds_collected: int = 0
var finished: bool = false
var finish_time: float = 0.0
var gear: int = 1
var is_drifting: bool = false
var _pad_cooldown: float = 0.0
var _jump_boost_awarded: bool = false

var spark_root: Node3D

func setup(p_track: TrackBuilder, p_sfx: SfxManager, p_car_id: String, p_is_player: bool, p_name: String, p_dot_color: Color, p_paint: Color = Color(-1, -1, -1)) -> void:
	track = p_track
	sfx = p_sfx
	is_player = p_is_player
	racer_name = p_name
	dot_color = p_dot_color
	if visual != null:
		visual.queue_free()
	visual = CarVisual.new()
	add_child(visual)
	visual.setup(p_car_id, p_paint)
	_build_sparks()

func _build_sparks() -> void:
	if spark_root != null:
		return
	spark_root = Node3D.new()
	add_child(spark_root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.78, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.12)
	mat.emission_energy_multiplier = 2.4
	for i in range(6):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 0.42)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3(0.0, 0.35, 0.4 + float(i) * 0.12)
		spark_root.add_child(mi)
	spark_root.visible = false

func _forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

func _place_from_track(start_s: float, start_lat: float) -> void:
	s = start_s
	lateral = start_lat
	var pos := track.world_pos_on_track(s, lateral, 0.0)
	pos_x = pos.x
	pos_z = pos.z
	var sample := track.project_world(pos_x, pos_z, 280.0)
	heading_yaw = float(sample["track_yaw"])
	vel_yaw = heading_yaw
	y = float(sample["y"]) if bool(sample["has_deck"]) else 180.0
	current_deck_id = int(sample["deck_id"]) if bool(sample["has_deck"]) else 0
	s = float(sample["s"])
	lateral = float(sample["lateral"])

func reset_to_start(start_s: float, start_lat: float) -> void:
	_place_from_track(start_s, start_lat)
	speed_mps = 16.0 if is_player else 15.0
	vy = 0.0
	steer_val = 0.0
	pitch = 0.0
	body_roll = 0.0
	drift_kick = 0.0
	airborne = false
	air_time = 0.0
	susp_offset = 0.0
	susp_vel = 0.0
	wall_contact = false
	wall_hits = 0
	grind_time = 0.0
	respawned = false
	respawn_lock = 0.0
	_was_wall = false
	player_has_steered = false
	nitro = 52.0 if is_player else 46.0
	nitro_active = false
	diamonds_collected = 0
	finished = false
	finish_time = 0.0
	gear = 1
	is_drifting = false
	_pad_cooldown = 0.0
	_jump_boost_awarded = false
	_apply_transform(0.0)

func set_car_model(car_id: String) -> void:
	if visual != null:
		visual.setup(car_id)

func get_mph() -> float:
	return speed_mps * MPS_TO_MPH

func get_progress() -> float:
	return clampf(s / TrackBuilder.TRACK_LENGTH, 0.0, 1.0)

func _respawn_on_deck() -> void:
	var rec := track.project_world(pos_x, pos_z, 280.0)
	if not bool(rec["has_deck"]):
		var probe := float(rec["s"])
		for i in range(48):
			probe += 14.0
			var trial := track.sample_deck(probe, 280.0)
			if bool(trial["has_deck"]):
				rec = trial
				rec["s"] = probe
				break
	var rs := float(rec["s"]) if rec.has("s") else s
	var pos := track.world_pos_on_track(rs, 0.0, 0.0)
	pos_x = pos.x
	pos_z = pos.z
	var placed := track.project_world(pos_x, pos_z, 280.0)
	s = float(placed["s"])
	lateral = 0.0
	if bool(placed["has_deck"]):
		y = float(placed["y"])
		current_deck_id = int(placed["deck_id"])
		heading_yaw = float(placed["track_yaw"])
	else:
		y = 12.0
		current_deck_id = 6
	vel_yaw = heading_yaw
	vy = 0.0
	airborne = false
	pitch = 0.0
	speed_mps = maxf(speed_mps * 0.86, 68.0)
	respawn_lock = 1.5
	respawned = true

func step_racer(dt: float, input_steer: float, input_nitro: bool, input_brake: bool, race_time: float) -> void:
	if track == null:
		return

	_pad_cooldown = maxf(0.0, _pad_cooldown - dt)
	respawn_lock = maxf(0.0, respawn_lock - dt)

	var steer_cmd := input_steer
	var want_nitro := input_nitro
	var braking := input_brake

	var proj := track.project_world(pos_x, pos_z, y + 2.0)
	s = float(proj["s"])
	lateral = float(proj["lateral"])
	var track_yaw := float(proj["track_yaw"])

	if not is_player:
		# AI steers itself toward the racing line. Player heading is never auto-aligned.
		ai_lane_timer -= dt
		if ai_lane_timer <= 0.0:
			ai_lane_timer = randf_range(1.8, 3.6)
			ai_lane_target = randf_range(-4.2, 4.2)
		var ahead := track.sample_deck(s + 55.0, y + 4.0)
		var aim_yaw := float(ahead["yaw"]) if bool(ahead["has_deck"]) else track_yaw
		var heading_err := wrapf(aim_yaw - heading_yaw, -PI, PI)
		var lat_err := ai_lane_target - lateral
		steer_cmd = clampf(heading_err * 3.6 + lat_err * 0.22, -1.0, 1.0)
		if absf(lateral) > 6.2:
			steer_cmd = clampf(steer_cmd - signf(lateral) * 0.85, -1.0, 1.0)
		want_nitro = (nitro > 55.0) or (nitro_active and nitro > 18.0)
		braking = false
		# Gentle rubber-band: stay in the pack, but never slow down just because a wall-grinding player is behind.
		var gap := rubber_target_s - s
		if gap > 90.0:
			ai_skill = lerpf(ai_skill, 1.08, 0.04)
		elif gap < -160.0:
			ai_skill = lerpf(ai_skill, 0.94, 0.03)
		else:
			ai_skill = lerpf(ai_skill, 1.0, 0.03)

	if is_player:
		var target_steer := clampf(steer_cmd, -1.0, 1.0)
		if absf(target_steer) < 0.04:
			# Finger/key lifted: drop steering immediately so the car stops yawing.
			steer_val = 0.0
		else:
			player_has_steered = true
			# ~0.12s to full lock.
			steer_val = move_toward(steer_val, target_steer, 8.4 * dt)
	else:
		steer_val = lerpf(steer_val, clampf(steer_cmd, -1.0, 1.0), minf(1.0, dt * 10.0))

	if want_nitro and nitro > 1.5 and not finished and respawn_lock <= 0.0:
		nitro_active = true
		nitro = maxf(0.0, nitro - 18.0 * dt)
	else:
		nitro_active = false
	if not airborne or not nitro_active:
		air_boost = false

	var base_top := (108.0 if is_player else 104.0 * ai_skill)
	var nitro_top := (142.0 if is_player else 132.0 * ai_skill)
	var target_mps := nitro_top if nitro_active else base_top
	if finished:
		target_mps = 0.0
		nitro_active = false
	elif braking:
		target_mps = 32.0
	elif respawn_lock > 0.0:
		target_mps = maxf(speed_mps, 68.0)

	if not airborne:
		var accel := 54.0 if nitro_active else (36.0 if speed_mps < target_mps else 24.0)
		if braking or finished:
			accel = 52.0
		if _was_wall and speed_mps < target_mps:
			accel = 0.0
		speed_mps = move_toward(speed_mps, target_mps, accel * dt)
	elif nitro_active:
		speed_mps = move_toward(speed_mps, nitro_top + 10.0, 34.0 * dt)
		vy += 8.0 * dt
		air_boost = true

	# Real yaw steering. The nose turns with input; releasing steering does not snap heading back to the spline.
	var speed_factor := clampf(speed_mps / 70.0, 0.25, 1.15)
	var mph_now := speed_mps * MPS_TO_MPH
	var high_speed := clampf((mph_now - 180.0) / 120.0, 0.0, 1.0)
	var turn_rate := (0.92 if not airborne else 0.88) * lerpf(1.0, 0.82, high_speed)
	if finished:
		steer_val = 0.0
	heading_yaw += steer_val * turn_rate * speed_factor * dt
	if is_player and absf(steer_val) > 0.04:
		# Holding steer aims at the inside lane and settles there instead of washing into a rail.
		var target_lat := -steer_val * 5.0
		var lat_err := target_lat - lateral
		var desired_heading := track_yaw - clampf(lat_err * 0.06, -0.32, 0.32)
		heading_yaw = lerp_angle(heading_yaw, desired_heading, minf(1.0, dt * 9.0))
	if not is_player:
		# AI heading assist: rivals drive the course. Player heading is never pulled toward the spline.
		var assist := track.sample_deck(s + 48.0, y + 4.0)
		var assist_yaw := float(assist["yaw"]) if bool(assist["has_deck"]) else track_yaw
		heading_yaw = lerp_angle(heading_yaw, assist_yaw, minf(1.0, dt * 3.4))
		if absf(lateral) > 1.0:
			heading_yaw += clampf(-lateral * 0.045, -0.35, 0.35) * dt * 8.0

	# Velocity follows heading with grip. Hard turns slip a little for a rear drift kick.
	is_drifting = (not airborne) and absf(steer_val) > 0.62 and speed_mps > 48.0
	var grip := 12.5 if not is_drifting else 6.2
	if airborne:
		grip = 2.6
	if is_player and absf(steer_cmd) < 0.04 and not airborne:
		# Released: kill leftover slip so the car holds its current line instead of swaying.
		grip = 18.0
		if player_has_steered and not wall_contact:
			heading_yaw = lerp_angle(heading_yaw, track_yaw, minf(1.0, dt * 7.5))
			vel_yaw = lerp_angle(vel_yaw, track_yaw, minf(1.0, dt * 6.0))
	vel_yaw = lerp_angle(vel_yaw, heading_yaw, minf(1.0, grip * dt))
	var slip := wrapf(vel_yaw - heading_yaw, -PI, PI)
	drift_kick = lerpf(drift_kick, clampf(-slip * 1.4, -0.28, 0.28) if is_drifting else 0.0, minf(1.0, dt * 6.0))

	if is_drifting and not nitro_active:
		nitro = minf(100.0, nitro + 10.5 * dt)

	if is_player:
		var fwd := _forward(vel_yaw)
		pos_x += fwd.x * speed_mps * dt
		pos_z += fwd.z * speed_mps * dt
	else:
		# Rivals drive the course themselves. Only the player uses free world heading.
		lateral = move_toward(lateral, ai_lane_target, 5.5 * dt)
		lateral = clampf(lateral, -6.5, 6.5)
		s += speed_mps * dt
		var ai_pos := track.world_pos_on_track(s, lateral, y)
		pos_x = ai_pos.x
		pos_z = ai_pos.z
		heading_yaw = track_yaw
		vel_yaw = track_yaw

	proj = track.project_world(pos_x, pos_z, y + 2.0)
	s = float(proj["s"])
	lateral = float(proj["lateral"])
	track_yaw = float(proj["track_yaw"])
	cam_track_yaw = track_yaw
	var prev_deck_id := current_deck_id

	# Guardrail collision only while on a deck. In the air, missing the road is a miss.
	wall_contact = false
	var steer_away := false
	if not airborne and absf(lateral) > TrackBuilder.CAR_MAX_LATERAL:
		# Positive steer turns toward negative lateral (left).
		# Steering away: left rail (lateral < 0) + right input (steer < 0), or the mirror.
		steer_away = is_player and steer_cmd * lateral > 0.08
		var side := 1.0 if lateral > 0.0 else -1.0
		var right := Vector3(1.0, 0.0, track.get_center_dx_ds(s)).normalized()
		if steer_away:
			# Unlock immediately and step inward so the rail cannot snag the car.
			var pull := 0.85
			pos_x -= right.x * side * pull
			pos_z -= right.z * side * pull
			lateral = side * (TrackBuilder.CAR_MAX_LATERAL - pull)
			vel_yaw = lerp_angle(vel_yaw, heading_yaw, minf(1.0, dt * 16.0))
			wall_contact = false
			grind_time = maxf(0.0, grind_time - dt * 4.0)
		else:
			wall_contact = true
			if not _was_wall:
				wall_hits += 1
			grind_time += dt
			var overflow := absf(lateral) - TrackBuilder.CAR_MAX_LATERAL
			pos_x -= right.x * side * overflow
			pos_z -= right.z * side * overflow
			lateral = side * TrackBuilder.CAR_MAX_LATERAL
			# Slide along the rail. No bounce away.
			vel_yaw = lerp_angle(vel_yaw, track_yaw, minf(1.0, dt * 6.0))
			if absf(steer_val) < 0.12:
				heading_yaw = lerp_angle(heading_yaw, track_yaw, minf(1.0, dt * 0.7))
			# About 18% per second, capped so one touch cannot cliff the speed.
			var bleed := pow(0.82, minf(dt, 0.05))
			speed_mps *= bleed
			speed_mps = maxf(speed_mps, 16.0)
	else:
		grind_time = maxf(0.0, grind_time - dt * 2.0)
	_was_wall = wall_contact
	if spark_root != null:
		spark_root.visible = wall_contact and not finished
		if wall_contact:
			spark_root.position = Vector3(signf(lateral) * 1.15, 0.2, 1.6)

	if not finished and s >= TrackBuilder.TRACK_LENGTH and current_deck_id >= 6 and race_time >= 50.0 and absf(lateral) < TrackBuilder.ROAD_HALF_WIDTH:
		finished = true
		finish_time = race_time
		nitro_active = false

	var stop_s := TrackBuilder.FINISH_DECK_END - 22.0
	if finished and s > stop_s:
		s = stop_s
		var hold := track.world_pos_on_track(s, clampf(lateral, -6.0, 6.0), 0.0)
		pos_x = hold.x
		pos_z = hold.z
		speed_mps = 0.0

	var sample := track.project_world(pos_x, pos_z, y + 2.0)
	s = float(sample["s"])
	lateral = float(sample["lateral"])
	var has_deck: bool = bool(sample["has_deck"])
	var deck_y: float = float(sample["y"])
	var slope: float = float(sample["slope"])
	var on_road := has_deck and absf(lateral) <= TrackBuilder.ROAD_HALF_WIDTH + 0.4

	if not airborne:
		var left_deck := (not has_deck) or (int(sample["deck_id"]) != prev_deck_id and (y - deck_y) > 4.0)
		var ran_off_side := has_deck and absf(lateral) > TrackBuilder.ROAD_HALF_WIDTH + 1.2 and not wall_contact
		if left_deck:
			airborne = true
			air_time = 0.0
			_jump_boost_awarded = false
			var launch_slope := maxf(0.16, slope)
			vy = clampf(speed_mps * launch_slope * 1.05, 12.0, 24.0)
		elif ran_off_side:
			airborne = true
			air_time = 0.0
			vy = -2.0
		else:
			y = deck_y
			vy = 0.0
			current_deck_id = int(sample["deck_id"])
			pitch = lerpf(pitch, atan(slope), minf(1.0, dt * 5.0))
	else:
		air_time += dt
		vy -= GRAVITY * dt
		y += vy * dt
		if air_time > 0.35 and not nitro_active:
			nitro = minf(100.0, nitro + 12.0 * dt)
		var air_pitch := clampf(atan2(vy, maxf(20.0, speed_mps)), -0.32, 0.30)
		pitch = lerpf(pitch, air_pitch, minf(1.0, dt * 3.2))

		if on_road and y <= deck_y + 0.15 and vy <= 0.0:
			var impact := clampf(absf(vy) / 36.0, 0.25, 1.0)
			y = deck_y
			vy = 0.0
			airborne = false
			current_deck_id = int(sample["deck_id"])
			susp_vel = -6.4 * impact
			if not _jump_boost_awarded and air_time > 0.55:
				_jump_boost_awarded = true
				nitro = minf(100.0, nitro + 16.0)
			if is_player and sfx != null:
				sfx.play_land(impact)

		var below_now := track.sample_deck(s, 280.0)
		var fell_past := false
		if bool(below_now["has_deck"]):
			fell_past = y < float(below_now["y"]) - 16.0
		else:
			fell_past = y < -8.0 or air_time > 6.5
		if (fell_past or y < -30.0) and not finished:
			_respawn_on_deck()

	if finished:
		var deck_hold := track.sample_deck(s, 80.0)
		if bool(deck_hold["has_deck"]):
			y = float(deck_hold["y"])
			current_deck_id = int(deck_hold["deck_id"])
			airborne = false
			vy = 0.0

	susp_vel += (-susp_offset * 78.0 - susp_vel * 14.0) * dt
	susp_offset = clampf(susp_offset + susp_vel * dt, -0.30, 0.06)

	var mph := get_mph()
	if mph < 42.0: gear = 1
	elif mph < 78.0: gear = 2
	elif mph < 115.0: gear = 3
	elif mph < 155.0: gear = 4
	elif mph < 198.0: gear = 5
	elif mph < 250.0: gear = 6
	else: gear = 7

	if not airborne and _pad_cooldown <= 0.0 and not finished:
		for i in range(track.boost_pads.size()):
			var p: Dictionary = track.boost_pads[i]
			var pad_pos: Vector3 = p["pos"]
			var dx := pos_x - pad_pos.x
			var dz := pos_z - pad_pos.z
			if int(p["deck_id"]) == current_deck_id and Vector2(dx, dz).length() < 4.6:
				_pad_cooldown = 0.9
				nitro = minf(100.0, nitro + 26.0)
				speed_mps = minf(150.0, speed_mps + 14.0)
				if is_player and sfx != null:
					sfx.play_pad()
				break

	if is_player:
		for d in track.diamonds:
			if d["collected"]:
				continue
			if float(d["s"]) > TrackBuilder.TRACK_LENGTH - 30.0:
				continue
			var dpos: Vector3 = d["pos"]
			var dist := Vector2(pos_x - dpos.x, pos_z - dpos.z).length()
			if dist < 4.0 and absf(y - dpos.y) < 6.0:
				d["collected"] = true
				var mi: MeshInstance3D = d["mesh"]
				if is_instance_valid(mi):
					mi.visible = false
				diamonds_collected += 1
				if sfx != null:
					sfx.play_diamond()

	if is_player and airborne:
		for ring in track.boost_rings:
			if bool(ring["collected"]):
				continue
			var rpos: Vector3 = ring["pos"]
			var rd := Vector2(pos_x - rpos.x, pos_z - rpos.z).length()
			var near_s := absf(s - float(ring["s"])) < 22.0 and absf(lateral) < 8.5
			if (rd < 9.0 and absf(y - rpos.y) < 14.0) or near_s:
				ring["collected"] = true
				var rmi: Node3D = ring["mesh"]
				if is_instance_valid(rmi):
					rmi.visible = false
				ring_hits += 1
				nitro = minf(100.0, nitro + 34.0)
				speed_mps = minf(156.0, speed_mps + 16.0)
				if sfx != null:
					sfx.play_diamond()

	_apply_transform(dt)

func _apply_transform(dt: float) -> void:
	global_position = Vector3(pos_x, y, pos_z)
	var visual_yaw := heading_yaw + drift_kick
	global_rotation = Vector3(pitch, visual_yaw, 0.0)

	var below := track.sample_deck(s, y + 1.0)
	var has_g: bool = bool(below["has_deck"])
	var g_y: float = float(below["y"]) if has_g else y
	var g_pos := Vector3(pos_x, g_y, pos_z)
	var h_above := maxf(0.0, y - g_y)

	var roll_target := -steer_val * (0.22 if airborne else 0.16)
	if airborne and nitro_active:
		pitch = lerpf(pitch, 0.12, minf(1.0, dt * 2.4))
	body_roll = lerpf(body_roll, roll_target, minf(1.0, dt * 7.0))

	if visual != null:
		visual.update_visuals(dt, speed_mps, steer_val, nitro_active, finished, susp_offset, g_pos, Vector3.UP, h_above, has_g)
		if visual.body_pivot != null:
			visual.body_pivot.rotation.z = body_roll
