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

var visual: CarVisual
var track: TrackBuilder
var sfx: SfxManager

# Driving state
var s: float = 0.0
var lateral: float = 0.0
var y: float = 120.0
var speed_mps: float = 0.0
var vy: float = 0.0
var steer_val: float = 0.0
var pitch: float = 0.0
var airborne: bool = false
var air_time: float = 0.0
var current_deck_id: int = 0
var susp_offset: float = 0.0
var susp_vel: float = 0.0

# Gameplay state
var nitro: float = 48.0 # 0..100
var nitro_active: bool = false
var diamonds_collected: int = 0
var finished: bool = false
var finish_time: float = 0.0
var gear: int = 1
var is_drifting: bool = false
var _last_pad_idx: int = -1
var _pad_cooldown: float = 0.0
var _jump_boost_awarded: bool = false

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

func reset_to_start(start_s: float, start_lat: float) -> void:
	s = start_s
	lateral = start_lat
	var sample := track.sample_deck(s, 130.0)
	y = float(sample["y"])
	current_deck_id = int(sample["deck_id"])
	speed_mps = 14.0 if is_player else 12.0
	vy = 0.0
	steer_val = 0.0
	pitch = 0.0
	airborne = false
	air_time = 0.0
	susp_offset = 0.0
	susp_vel = 0.0
	nitro = 52.0 if is_player else 40.0
	nitro_active = false
	diamonds_collected = 0
	finished = false
	finish_time = 0.0
	gear = 1
	is_drifting = false
	_last_pad_idx = -1
	_pad_cooldown = 0.0
	_jump_boost_awarded = false
	_apply_transform(sample, 0.0)

func set_car_model(car_id: String) -> void:
	if visual != null:
		visual.setup(car_id)

func get_mph() -> float:
	return speed_mps * MPS_TO_MPH

func get_progress() -> float:
	return clampf(s / TrackBuilder.TRACK_LENGTH, 0.0, 1.0)

func step_racer(dt: float, input_steer: float, input_nitro: bool, input_brake: bool, race_time: float) -> void:
	if track == null:
		return

	_pad_cooldown = maxf(0.0, _pad_cooldown - dt)

	var steer_cmd := input_steer
	var want_nitro := input_nitro
	var braking := input_brake

	if not is_player:
		ai_lane_timer -= dt
		if ai_lane_timer <= 0.0:
			ai_lane_timer = randf_range(1.6, 3.4)
			ai_lane_target = randf_range(-5.8, 5.8)
		var lat_err := ai_lane_target - lateral
		steer_cmd = clampf(lat_err * 0.35, -1.0, 1.0)
		want_nitro = (nitro > 68.0) or (nitro_active and nitro > 22.0)
		braking = false

	# Smooth responsive steering
	steer_val = lerpf(steer_val, clampf(steer_cmd, -1.0, 1.0), minf(1.0, dt * 13.0))

	# Nitro activation & smooth ramp-up (cruise ~195 MPH, Nitro ~318 MPH)
	if want_nitro and nitro > 1.5 and not finished:
		nitro_active = true
		nitro = maxf(0.0, nitro - 22.0 * dt)
	else:
		nitro_active = false

	var base_top_mps := (89.0 if is_player else 82.0 * ai_skill) # ~199 MPH cruise
	var nitro_top_mps := (143.0 if is_player else 128.0 * ai_skill) # ~320 MPH Nitro
	var target_mps := nitro_top_mps if nitro_active else base_top_mps
	if finished:
		target_mps = 32.0
		nitro_active = false
	elif braking:
		target_mps = 35.0

	# Carry full launch speed while airborne (no speed drop off ramps!)
	if not airborne:
		var accel := 58.0 if nitro_active else (34.0 if speed_mps < target_mps else 22.0)
		if braking:
			accel = 65.0
		speed_mps = move_toward(speed_mps, target_mps, accel * dt)
	else:
		if nitro_active:
			speed_mps = move_toward(speed_mps, nitro_top_mps, 30.0 * dt)

	# Lateral movement (crisp grip even at 300+ MPH, subtle control mid-air)
	var lat_speed := 15.8 if not airborne else 9.5
	lateral += steer_val * lat_speed * dt

	# Solid guardrail alignment: exact boundary at ±CAR_MAX_LATERAL (zero clipping/floating)
	if lateral < -TrackBuilder.CAR_MAX_LATERAL:
		lateral = -TrackBuilder.CAR_MAX_LATERAL
		speed_mps *= (1.0 - 0.12 * dt)
	elif lateral > TrackBuilder.CAR_MAX_LATERAL:
		lateral = TrackBuilder.CAR_MAX_LATERAL
		speed_mps *= (1.0 - 0.12 * dt)

	# Drift Nitro charge only when genuinely turning hard on ground
	is_drifting = (not airborne) and absf(steer_val) > 0.62 and speed_mps > 48.0
	if is_drifting and not nitro_active:
		nitro = minf(100.0, nitro + 10.5 * dt)

	# Advance along track
	var prev_deck_id := current_deck_id
	var prev_sample := track.sample_deck(s, y)
	s += speed_mps * dt

	if not finished and s >= TrackBuilder.TRACK_LENGTH:
		finished = true
		finish_time = race_time

	var sample := track.sample_deck(s, y)
	var has_deck: bool = bool(sample["has_deck"])
	var deck_y: float = float(sample["y"])
	var slope: float = float(sample["slope"])

	if not airborne:
		# Did we just launch off the end of a ramp onto a lower deck?
		var dropped_to_lower := (not has_deck) or (int(sample["deck_id"]) != prev_deck_id and (y - deck_y) > 4.0)
		if dropped_to_lower:
			airborne = true
			air_time = 0.0
			_jump_boost_awarded = false
			# Launch upward from the ramp slope with punchy sky-drop arc!
			var launch_slope := maxf(0.18, float(prev_sample["slope"]))
			vy = clampf(speed_mps * launch_slope * 1.15, 13.0, 24.5)
		else:
			y = deck_y
			vy = 0.0
			current_deck_id = int(sample["deck_id"])
			var target_pitch := atan(slope)
			pitch = lerpf(pitch, target_pitch, minf(1.0, dt * 12.0))
	else:
		air_time += dt
		vy -= GRAVITY * dt
		y += vy * dt

		# Reward genuine air time with Nitro charge
		if air_time > 0.35 and not nitro_active:
			nitro = minf(100.0, nitro + 14.0 * dt)

		# Smooth airborne pitch arc following velocity vector
		var air_pitch := clampf(atan2(vy, maxf(20.0, speed_mps)), -0.34, 0.32)
		pitch = lerpf(pitch, air_pitch, minf(1.0, dt * 6.5))

		# Smooth zero-bounce landing on lower deck!
		if has_deck and y <= deck_y and vy <= 0.0:
			var impact := clampf(absf(vy) / 36.0, 0.25, 1.0)
			y = deck_y
			vy = 0.0
			airborne = false
			current_deck_id = int(sample["deck_id"])
			# Suspension dip instead of bounce, smooth pitch recovery
			susp_vel = -2.4 * impact
			if not _jump_boost_awarded and air_time > 0.55:
				_jump_boost_awarded = true
				nitro = minf(100.0, nitro + 16.0)
			if is_player and sfx != null:
				sfx.play_land(impact)

		# Safety recovery if somehow below bottom deck
		if y < -30.0:
			var rec := track.sample_deck(s, 140.0)
			y = float(rec["y"]) if rec["has_deck"] else 10.0
			vy = 0.0
			airborne = false

	# Spring-damper suspension compression (smooth zero-bounce feel)
	susp_vel += (-susp_offset * 95.0 - susp_vel * 16.0) * dt
	susp_offset = clampf(susp_offset + susp_vel * dt, -0.32, 0.08)

	# Dynamic Gears 1..7 based on live MPH (shifts up/down smoothly, NEVER stuck on Gear 7)
	var mph := get_mph()
	if mph < 42.0: gear = 1
	elif mph < 78.0: gear = 2
	elif mph < 115.0: gear = 3
	elif mph < 155.0: gear = 4
	elif mph < 198.0: gear = 5
	elif mph < 250.0: gear = 6
	else: gear = 7

	# Check Boost Arrow Pads
	if not airborne and _pad_cooldown <= 0.0:
		for i in range(track.boost_pads.size()):
			var p := track.boost_pads[i]
			if int(p["deck_id"]) == current_deck_id and absf(s - float(p["s"])) < 6.0 and absf(lateral - float(p["lat"])) < 2.8:
				_pad_cooldown = 0.9
				nitro = minf(100.0, nitro + 26.0)
				speed_mps = minf(148.0, speed_mps + 16.0)
				if is_player and sfx != null:
					sfx.play_pad()
				break

	# Check Collectible 3D Faceted Diamonds (player collects tokens/coins, NOT infinite Nitro)
	if is_player:
		var my_pos := track.world_pos_on_track(s, lateral, y + 0.9)
		for d in track.diamonds:
			if d["collected"]:
				continue
			if absf(s - float(d["s"])) < 5.2 and my_pos.distance_to(d["pos"]) < 4.2:
				d["collected"] = true
				var mi: MeshInstance3D = d["mesh"]
				if is_instance_valid(mi):
					mi.visible = false
				diamonds_collected += 1
				if sfx != null:
					sfx.play_diamond()

	_apply_transform(sample, dt)

func _apply_transform(sample: Dictionary, dt: float) -> void:
	var world_pos := track.world_pos_on_track(s, lateral, y)
	global_position = world_pos
	var yaw := float(sample["yaw"]) - steer_val * 0.14
	global_rotation = Vector3(pitch, yaw, 0.0)

	# Compute ground drop-shadow projection onto deck below
	var below := track.sample_deck(s, y + 0.5)
	var has_g: bool = bool(below["has_deck"])
	var g_y: float = float(below["y"]) if has_g else y
	var g_pos := track.world_pos_on_track(s, lateral, g_y)
	var h_above := maxf(0.0, y - g_y)

	if visual != null:
		visual.update_visuals(dt, speed_mps, steer_val, nitro_active, false, susp_offset, g_pos, Vector3.UP, h_above, has_g)
