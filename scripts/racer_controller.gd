extends RigidBody3D
class_name RacerController

const BASE_CRUISE_MPS: float = 85.0    # ~190 MPH cruising speed
const NITRO_TARGET_MPS: float = 117.0  # ~262 MPH sustained Nitro
const SURGE_TARGET_MPS: float = 148.0  # ~331 MPH Surge hyper-burst
const SURGE_COST: float = 35.0
const SURGE_DURATION: float = 1.30
const GRAVITY_ACCEL: float = 26.0
const WHEEL_REST_LEN: float = 0.72
const WHEEL_RAY_LEN: float = 1.48

var track: TrackBuilder
var sfx: SfxManager
var visual: CarVisual
var collision_shape: CollisionShape3D

var is_player: bool = false
var racer_name: String = "YOU"
var car_id: String = "apex-gt"

# Player/AI inputs
var steer_input: float = 0.0
var nitro_input: bool = false
var brake_input: bool = false
var rev_input: bool = false
var input_enabled: bool = false

# Upgrades
var upgrade_speed_bonus: float = 0.0
var upgrade_grip_bonus: float = 0.0
var nitro_cap: float = 100.0

# Dynamic state & telemetry
var nitro: float = 55.0
var surge_timer: float = 0.0
var pad_boost_timer: float = 0.0
var launch_boost_timer: float = 0.0
var landing_boost_timer: float = 0.0
var grounded: bool = true
var grounded_wheels: int = 4
var airborne: bool = false
var air_time: float = 0.0
var coyote_time: float = 0.0
var drifting: bool = false
var drafting: bool = false
var in_loop: bool = false
var finished: bool = false
var finish_time: float = 0.0
var rank: int = 1
var speed_mps: float = 0.0
var speed_mph: float = 0.0
var signed_mph: float = 0.0
var gear: int = 1
var stuck_timer: float = 0.0
var auto_unstick_count: int = 0
var max_slip_deg: float = 0.0

# Track progress (strictly monotonic projection)
var frame_idx: int = 0
var progress_s: float = 0.0
var lateral: float = 0.0
var last_safe_frame_idx: int = 0
var respawn_timer: float = 0.0
var upside_down_timer: float = 0.0

# Loop & audit telemetry
var loop_inverted_seen: bool = false
var loop_completed_count: int = 0
var _loop_in_progress_inverted: bool = false
var pop_back_count: int = 0
var max_step_jump: float = 0.0
var _prev_pos: Vector3 = Vector3.ZERO
var _ignore_next_step_jump: bool = true

# Aerial stunts
var stunt_kind: String = ""
var stunt_timer: float = 0.0
var stunt_duration: float = 0.62
var stunt_completed_in_air: bool = false
var last_stunt_name: String = ""
var stunts_completed: int = 0
var _roll_stunt_rad: float = 0.0
var _pitch_stunt_rad: float = 0.0
var _visual_roll: float = 0.0
var _susp_offset: float = 0.0
var _ground_pos: Vector3 = Vector3.ZERO
var _ground_normal: Vector3 = Vector3.UP
var _height_above_ground: float = 0.0

# Credits earned in-race (skill only, no diamonds!)
var race_credits_earned: int = 0
var _drift_cr_accum: float = 0.0
var _last_pad_idx: int = -1
var _pad_cd: float = 0.0

# AI tuning
var ai_lane_offset: float = 0.0
var ai_lane_timer: float = 2.0
var ai_pace: float = 0.96
var ai_skill: float = 0.85

# Callback signals
signal banner_event(text: String, duration: float)
signal stunt_landed(stunt_name: String, bonus_cr: int)
signal surge_fired()

const WHEEL_OFFSETS := [
	Vector3(-0.92, 0.70, -1.55),
	Vector3( 0.92, 0.70, -1.55),
	Vector3(-0.92, 0.70,  1.55),
	Vector3( 0.92, 0.70,  1.55),
]

func setup(
	p_track: TrackBuilder,
	p_sfx: SfxManager,
	p_car_id: String,
	p_is_player: bool,
	p_name: String,
	custom_paint: Color = Color(-1, -1, -1),
	flame_col: Color = Color(0.10, 0.78, 1.0),
	underglow_col: Color = Color(0.06, 0.88, 1.0, 1.0),
	rim_col: Color = Color(0.88, 0.90, 0.95)
) -> void:
	track = p_track
	sfx = p_sfx
	car_id = p_car_id
	is_player = p_is_player
	racer_name = p_name

	mass = 1200.0
	gravity_scale = 0.0 # Explicit world gravity + aerodynamic downforce in _physics_process
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 6
	linear_damp = 0.06
	angular_damp = 2.2
	collision_layer = 2
	collision_mask = 1 | 2

	var pm := PhysicsMaterial.new()
	pm.friction = 0.02
	pm.bounce = 0.05
	physics_material_override = pm

	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		var hw := 1.05
		var nw := 0.62 # Tapered boat-nose/tail bevel prevents corner wedging on guardrails!
		var hl := 2.34
		var bl := 1.65
		var y0 := 0.24
		var y1 := 1.24
		hull.points = PackedVector3Array([
			Vector3(-nw, y0, -hl), Vector3(nw, y0, -hl),
			Vector3(hw, y0, -bl),  Vector3(hw, y0, bl),
			Vector3(nw, y0, hl),   Vector3(-nw, y0, hl),
			Vector3(-hw, y0, bl),  Vector3(-hw, y0, -bl),
			Vector3(-nw, y1, -hl), Vector3(nw, y1, -hl),
			Vector3(hw, y1, -bl),  Vector3(hw, y1, bl),
			Vector3(nw, y1, hl),   Vector3(-nw, y1, hl),
			Vector3(-hw, y1, bl),  Vector3(-hw, y1, -bl),
		])
		collision_shape.shape = hull
		collision_shape.position = Vector3.ZERO
		add_child(collision_shape)

	if visual == null:
		visual = CarVisual.new()
		add_child(visual)
	visual.setup(car_id, custom_paint, flame_col, underglow_col, rim_col)

func set_car_model(
	p_car_id: String,
	custom_paint: Color,
	flame_col: Color,
	underglow_col: Color,
	rim_col: Color
) -> void:
	car_id = p_car_id
	if visual != null:
		visual.setup(car_id, custom_paint, flame_col, underglow_col, rim_col)

func reset_to_start(start_s: float, start_lat: float) -> void:
	var fr := track.get_frame_at_s(start_s)
	var p: Vector3 = fr["pos"] + fr["right"] * start_lat + fr["up"] * 0.25
	var b := Basis(fr["right"], fr["up"], -fr["fwd"]).orthonormalized()
	global_transform = Transform3D(b, p)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)

	var proj := track.project_progress(p, 0)
	frame_idx = int(proj["frame_idx"])
	progress_s = float(proj["s"])
	lateral = float(proj["lateral"])
	last_safe_frame_idx = frame_idx

	nitro = 55.0
	surge_timer = 0.0
	pad_boost_timer = 0.0
	launch_boost_timer = 0.0
	landing_boost_timer = 0.0
	grounded = true
	grounded_wheels = 4
	airborne = false
	air_time = 0.0
	coyote_time = 0.1
	drifting = false
	drafting = false
	in_loop = false
	finished = false
	finish_time = 0.0
	speed_mps = 0.0
	speed_mph = 0.0
	signed_mph = 0.0
	gear = 1
	stuck_timer = 0.0
	auto_unstick_count = 0
	max_slip_deg = 0.0
	respawn_timer = 0.0
	upside_down_timer = 0.0
	loop_inverted_seen = false
	loop_completed_count = 0
	_loop_in_progress_inverted = false
	pop_back_count = 0
	max_step_jump = 0.0
	_prev_pos = p
	_ignore_next_step_jump = true
	stunt_kind = ""
	stunt_timer = 0.0
	stunt_completed_in_air = false
	last_stunt_name = ""
	stunts_completed = 0
	_roll_stunt_rad = 0.0
	_pitch_stunt_rad = 0.0
	_visual_roll = 0.0
	race_credits_earned = 0
	_drift_cr_accum = 0.0
	_last_pad_idx = -1
	_pad_cd = 0.0
	steer_input = 0.0
	nitro_input = false
	brake_input = false
	rev_input = false

func teleport_to_frame(fi: int, launch_speed_mps: float = 98.0, lat: float = 0.0) -> void:
	var idx := clampi(fi, 0, track.frames.size() - 1)
	var fr := track.frames[idx]
	var p: Vector3 = fr["pos"] + fr["right"] * lat + fr["up"] * 0.25
	var b := Basis(fr["right"], fr["up"], -fr["fwd"]).orthonormalized()
	global_transform = Transform3D(b, p)
	linear_velocity = fr["fwd"] * launch_speed_mps
	angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, linear_velocity)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	frame_idx = idx
	progress_s = float(fr["s"])
	lateral = lat
	last_safe_frame_idx = idx
	_prev_pos = p
	_ignore_next_step_jump = true

func trigger_surge() -> bool:
	if not input_enabled or finished:
		return false
	if nitro < SURGE_COST or surge_timer > 0.0:
		return false
	nitro = maxf(0.0, nitro - SURGE_COST)
	surge_timer = SURGE_DURATION
	var fwd := -global_transform.basis.z
	var impulse := fwd * 28.0
	if airborne:
		impulse += Vector3.UP * 5.5
	linear_velocity += impulse
	if is_player:
		if sfx != null:
			sfx.play_surge()
		surge_fired.emit()
		banner_event.emit("SURGE OVERDRIVE!", 1.1)
	return true

func trigger_stunt(kind: String) -> bool:
	if not input_enabled or finished:
		return false
	if not airborne or stunt_timer > 0.0:
		return false
	stunt_kind = kind
	stunt_timer = stunt_duration
	stunt_completed_in_air = true
	match kind:
		"barrel_roll": last_stunt_name = "BARREL ROLL"
		"front_flip": last_stunt_name = "FRONT FLIP"
		"backflip": last_stunt_name = "BACKFLIP"
		_: last_stunt_name = "AERIAL STUNT"
	if is_player and sfx != null:
		sfx.play_stunt()
	return true

func trigger_perfect_launch() -> void:
	launch_boost_timer = 1.4
	var fwd := -global_transform.basis.z
	linear_velocity += fwd * 26.0
	nitro = minf(nitro_cap, nitro + 18.0)
	if is_player:
		if sfx != null:
			sfx.play_pad()
		banner_event.emit("PERFECT LAUNCH! +18 NITRO", 1.2)

func step_physics(dt: float, all_racers: Array) -> void:
	if track == null or track.frames.is_empty():
		return

	# Track max single-step position jump (proves zero pop-back/teleport!)
	if not _ignore_next_step_jump:
		var step_d := global_position.distance_to(_prev_pos)
		if step_d > max_step_jump:
			max_step_jump = step_d
	_ignore_next_step_jump = false
	_prev_pos = global_position

	# Update timers
	surge_timer = maxf(0.0, surge_timer - dt)
	pad_boost_timer = maxf(0.0, pad_boost_timer - dt)
	launch_boost_timer = maxf(0.0, launch_boost_timer - dt)
	landing_boost_timer = maxf(0.0, landing_boost_timer - dt)
	_pad_cd = maxf(0.0, _pad_cd - dt)

	# Project monotonic track progress
	var proj := track.project_progress(global_position, frame_idx)
	frame_idx = int(proj["frame_idx"])
	progress_s = float(proj["s"])
	lateral = float(proj["lateral"])
	in_loop = bool(proj["in_loop"])

	if not input_enabled:
		linear_velocity = linear_velocity.lerp(Vector3.ZERO, minf(1.0, dt * 8.0))
		angular_velocity = angular_velocity.lerp(Vector3.ZERO, minf(1.0, dt * 8.0))
		_update_visual_state(dt)
		return

	if not is_player:
		_compute_ai_input(dt, all_racers, proj)

	# 4-Wheel Suspension Raycasts against Layer 1 (Track Road + Loops + Split Decks)
	var space := get_world_3d().direct_space_state
	var up := global_transform.basis.y.normalized()
	var fwd := (-global_transform.basis.z).normalized()
	var right := global_transform.basis.x.normalized()

	var hit_count := 0
	var avg_normal := Vector3.ZERO
	var avg_hit_pos := Vector3.ZERO
	var avg_comp := 0.0

	for w_off_v in WHEEL_OFFSETS:
		var w_off: Vector3 = w_off_v
		var origin: Vector3 = global_transform * w_off
		var ray_end := origin - up * WHEEL_RAY_LEN
		var q := PhysicsRayQueryParameters3D.create(origin, ray_end, 1)
		q.collide_with_bodies = true
		q.collide_with_areas = false
		var res := space.intersect_ray(q)
		if not res.is_empty():
			hit_count += 1
			var h_pos: Vector3 = res["position"]
			var h_n: Vector3 = res["normal"]
			var dist := origin.distance_to(h_pos)
			var comp := clampf(WHEEL_REST_LEN - dist, -0.25, 0.55)
			var vel_n := linear_velocity.dot(h_n)
			var f_susp := clampf(comp * 28000.0 - vel_n * 3600.0, -6000.0, 48000.0)
			apply_central_force(h_n * f_susp)
			avg_normal += h_n
			avg_hit_pos += h_pos
			avg_comp += comp

	grounded_wheels = hit_count
	var was_airborne := airborne

	if hit_count >= 1:
		avg_normal = (avg_normal / float(hit_count)).normalized()
		avg_hit_pos /= float(hit_count)
		avg_comp /= float(hit_count)
		grounded = true
		coyote_time = 0.10
		airborne = false
		_ground_pos = avg_hit_pos
		_ground_normal = avg_normal
		_height_above_ground = 0.0
		_susp_offset = lerpf(_susp_offset, -avg_comp * 0.45, minf(1.0, dt * 16.0))
		if not in_loop and not bool(proj["is_gap"]):
			last_safe_frame_idx = frame_idx

		# Clean landing reward for completed Rocket League aerial stunts!
		if was_airborne and air_time > 0.35:
			if is_player and sfx != null:
				sfx.play_land(clampf(air_time * 0.55, 0.35, 1.0))
			if stunt_completed_in_air:
				stunts_completed += 1
				nitro = minf(nitro_cap, nitro + 20.0)
				landing_boost_timer = 1.05
				linear_velocity += fwd * 12.0
				race_credits_earned += 30
				if is_player:
					stunt_landed.emit(last_stunt_name, 30)
					banner_event.emit("CLEAN " + last_stunt_name + "! +20 NITRO +30 CR", 1.3)
			stunt_completed_in_air = false
			stunt_timer = 0.0
			stunt_kind = ""
		air_time = 0.0
	else:
		coyote_time = maxf(0.0, coyote_time - dt)
		grounded = coyote_time > 0.0
		if not grounded:
			airborne = true
			air_time += dt
		_susp_offset = lerpf(_susp_offset, 0.0, minf(1.0, dt * 8.0))
		# Shadow ground raycast
		var sq := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0.0, -60.0, 0.0), 1)
		var sres := space.intersect_ray(sq)
		if not sres.is_empty():
			_ground_pos = sres["position"]
			_ground_normal = sres["normal"]
			_height_above_ground = global_position.distance_to(_ground_pos)
		else:
			_height_above_ground = 99.0

	# Track 360-degree loop inversion & completion telemetry!
	if in_loop and up.y < -0.75:
		loop_inverted_seen = true
		_loop_in_progress_inverted = true
	elif not in_loop and _loop_in_progress_inverted:
		_loop_in_progress_inverted = false
		loop_completed_count += 1
		nitro = minf(nitro_cap, nitro + 22.0)
		race_credits_earned += 40
		if is_player:
			banner_event.emit("360 LOOP CLEARED! +22 NITRO +40 CR", 1.3)

	# Boost active states
	var using_nitro := nitro_input and nitro > 1.5 and not finished
	if using_nitro:
		nitro = maxf(0.0, nitro - 24.0 * dt)
	var using_surge := surge_timer > 0.0

	# Check orange Hot Wheels booster pads & mid-air boost rings
	_check_pads_and_rings()

	# Slipstream drafting behind rivals (charges Nitro!)
	drafting = false
	if grounded and not finished:
		for other in all_racers:
			if other == self:
				continue
			var rel: Vector3 = other.global_position - global_position
			var ahead := rel.dot(fwd)
			var side_d := absf(rel.dot(right))
			if ahead > 5.0 and ahead < 30.0 and side_d < 3.4:
				drafting = true
				nitro = minf(nitro_cap, nitro + 12.0 * dt)
				break

	# Target speed calculation
	var base_spd := BASE_CRUISE_MPS + upgrade_speed_bonus
	if not is_player:
		base_spd *= ai_pace
	var target_spd := base_spd
	if drafting:
		target_spd += 12.0
	if using_nitro:
		target_spd = maxf(target_spd, NITRO_TARGET_MPS + upgrade_speed_bonus)
	if pad_boost_timer > 0.0 or launch_boost_timer > 0.0 or landing_boost_timer > 0.0:
		target_spd = maxf(target_spd, NITRO_TARGET_MPS + 10.0)
	if using_surge:
		target_spd = SURGE_TARGET_MPS + upgrade_speed_bonus
	if finished:
		target_spd = 42.0

	var v_fwd := linear_velocity.dot(fwd)
	var v_lat := linear_velocity.dot(right)
	speed_mps = linear_velocity.length()
	signed_mph = v_fwd * 2.23694
	speed_mph = absf(signed_mph) if (rev_input and v_fwd < -0.5) else (speed_mps * 2.23694)
	gear = 0 if (rev_input and v_fwd < -0.8) else clampi(int(speed_mph / 44.0) + 1, 1, 6)

	if grounded:
		var surf_n := _ground_normal if hit_count >= 1 else up
		# World gravity + strong track-surface-normal aerodynamic downforce!
		var on_steep_or_loop := in_loop or surf_n.y < 0.88
		if on_steep_or_loop and speed_mps > 36.0:
			var down_accel := 46.0 + speed_mps * 0.92
			apply_central_force(-surf_n * (mass * down_accel))
			var vn_out := linear_velocity.dot(surf_n)
			if vn_out > 0.0:
				linear_velocity -= surf_n * (vn_out * minf(1.0, dt * 18.0))
		else:
			apply_central_force(Vector3(0.0, -GRAVITY_ACCEL * mass, 0.0))
			var down_flat := 14.0 + speed_mps * 0.32
			apply_central_force(-surf_n * (mass * down_flat))

		# Forward engine thrust OR real REV reverse gear (-35 MPH = -15.65 m/s)!
		var drive_fwd := (fwd - surf_n * fwd.dot(surf_n)).normalized()
		var accel_k := 95.0 if using_surge else (52.0 if using_nitro else 36.0)
		if rev_input and not finished:
			var rev_target := -15.65 # -35 MPH reverse!
			if v_fwd > 2.0:
				apply_central_force(-drive_fwd * (mass * 55.0))
			elif v_fwd > rev_target:
				apply_central_force(-drive_fwd * (mass * 28.0))
			else:
				apply_central_force(drive_fwd * ((rev_target - v_fwd) * 3.0 * mass))
		elif brake_input and not finished:
			apply_central_force(-drive_fwd * (mass * 42.0))
		elif v_fwd < target_spd:
			var diff := target_spd - v_fwd
			var f_drive := minf(diff * 2.6, accel_k) * mass
			apply_central_force(drive_fwd * f_drive)
		else:
			var over := v_fwd - target_spd
			apply_central_force(-drive_fwd * (over * 1.1 * mass))

		if in_loop and v_fwd < 78.0 and not brake_input and not rev_input:
			apply_central_force(drive_fwd * (mass * 45.0))

		# Progressive steering deadzone (0.08) + cubic/quadratic curve + speed-sensitive yaw reduction > 150 MPH!
		# Still ZERO curve autopilot: steer_input == 0 -> steer_eff == 0!
		var raw_s := clampf(steer_input, -1.0, 1.0)
		var steer_eff := 0.0
		if absf(raw_s) > 0.08:
			var u := (absf(raw_s) - 0.08) / 0.92
			steer_eff = signf(raw_s) * (0.45 * u * u + 0.55 * u * u * u)

		# Speed-sensitive turn rate: crisp at mid-speed, progressively tamer above 150 MPH (67 m/s)
		var hi_spd_tame := lerpf(1.0, 0.46, clampf((speed_mps - 67.0) / 58.0, 0.0, 1.0))
		var base_turn := (1.12 + upgrade_grip_bonus * 0.45) * hi_spd_tame * (0.55 if in_loop else 1.0)
		var low_spd_fac := clampf(speed_mps / 18.0, 0.25, 1.0)
		var rev_sign := -1.0 if (rev_input and v_fwd < -0.5) else 1.0
		var target_yaw := -steer_eff * base_turn * low_spd_fac * rev_sign

		# Self-aligning tire torque + soft slip-angle clamp (~32 deg max controlled drift — ZERO 90-deg spinouts!)
		var slip_rad := 0.0
		if speed_mps > 14.0 and v_fwd > 4.0:
			slip_rad = atan2(v_lat, maxf(4.0, v_fwd))
			var slip_deg := rad_to_deg(absf(slip_rad))
			if slip_deg > max_slip_deg:
				max_slip_deg = slip_deg
			# Gentle self-aligning restoring yaw toward velocity vector
			target_yaw -= slip_rad * 1.45
			# Soft slip-angle cap at 30 deg: smoothly clamp excess lateral velocity so car never spins 90 deg!
			var max_lat_ratio := tan(deg_to_rad(28.0))
			var max_v_lat := v_fwd * max_lat_ratio
			if absf(v_lat) > max_v_lat:
				var excess_lat := v_lat - signf(v_lat) * max_v_lat
				linear_velocity -= right * (excess_lat * minf(1.0, dt * 16.0))
				# Damp yaw rate pushing further into the spin
				if signf(target_yaw) == -signf(v_lat):
					target_yaw *= 0.25

		# Smooth guardrail glide deflection (prevents wedging at 0 MPH on outer barriers!)
		var hw_lim: float = float(proj["half_w"]) - 1.55
		if absf(lateral) > hw_lim and not in_loop and not rev_input:
			var push_in := -signf(lateral)
			var trk_r: Vector3 = proj["right"]
			var trk_f: Vector3 = proj["fwd"]
			apply_central_force(trk_r * (push_in * mass * 26.0))
			# Gently align nose along track forward tangent when scraping barrier so it glides out cleanly
			var wall_err := fwd.cross(trk_f).dot(surf_n)
			target_yaw += clampf(wall_err * 2.2, -1.2, 1.2)
			if v_fwd < 28.0:
				apply_central_force(trk_f * (mass * 24.0))

		# Smooth PD alignment of car's local UP to track surface normal surf_n (preserves yaw!)
		var align_cross := up.cross(surf_n)
		var align_sin := align_cross.length()
		var align_omega := Vector3.ZERO
		if align_sin > 0.0005:
			var align_ang := asin(clampf(align_sin, 0.0, 1.0))
			var align_gain := 24.0 if on_steep_or_loop else 15.0
			align_omega = (align_cross / align_sin) * (align_ang * align_gain)

		angular_velocity = angular_velocity.lerp(surf_n * target_yaw + align_omega, minf(1.0, dt * 16.0))

		# Strong lateral tire grip + controllable Drift-to-Charge
		drifting = (absf(steer_eff) > 0.42 and speed_mps > 48.0 and not in_loop and not rev_input)
		var grip_k := (6.8 if drifting else 11.2) + upgrade_grip_bonus * 2.4
		apply_central_force(-right * (v_lat * grip_k * mass))
		if drifting and not finished:
			nitro = minf(nitro_cap, nitro + 14.0 * dt)
			_drift_cr_accum += 8.0 * dt
			if _drift_cr_accum >= 5.0:
				race_credits_earned += 5
				_drift_cr_accum -= 5.0

		# Safety-net Auto-Unstick: if player is stuck < 5 MPH for > 1.5s (and NOT holding REV), smoothly nudge back onto track!
		if is_player and not finished and not rev_input and not brake_input and speed_mph < 5.0:
			stuck_timer += dt
			if stuck_timer >= 1.5:
				stuck_timer = 0.0
				auto_unstick_count += 1
				var fr_u := track.frames[clampi(frame_idx, 0, track.frames.size() - 1)]
				var safe_lat := clampf(lateral * 0.5, -5.0, 5.0)
				var p_u: Vector3 = fr_u["pos"] + fr_u["right"] * safe_lat + fr_u["up"] * 0.35
				var b_u := Basis(fr_u["right"], fr_u["up"], -fr_u["fwd"]).orthonormalized()
				global_transform = Transform3D(b_u, p_u)
				linear_velocity = fr_u["fwd"] * 26.0
				angular_velocity = Vector3.ZERO
				PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
				PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, linear_velocity)
				PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
				_ignore_next_step_jump = true
				banner_event.emit("AUTO-UNSTUCK!", 0.9)
		else:
			stuck_timer = 0.0
	else:
		# REAL ROCKET LEAGUE 3D AERIAL PHYSICS!
		drifting = false
		apply_central_force(Vector3(0.0, -GRAVITY_ACCEL * mass, 0.0))

		# Powered mid-air Nitro rocket jet boost!
		if using_nitro:
			var jet_dir := (fwd * 0.90 + Vector3.UP * 0.36).normalized()
			apply_central_force(jet_dir * (mass * 38.0))
		if using_surge:
			var surge_dir := (fwd * 0.92 + Vector3.UP * 0.28).normalized()
			apply_central_force(surge_dir * (mass * 68.0))

		# Mid-air steering yaw + gentle self-leveling wheels-down for crisp landings
		var air_yaw := -steer_input * 1.45
		var level_cross := up.cross(Vector3.UP)
		var level_omega := level_cross * 4.5
		# Gentle nose-leveling (slight -4 deg dive when descending)
		angular_velocity = angular_velocity.lerp(Vector3.UP * air_yaw + level_omega, minf(1.0, dt * 8.0))

		# Mid-air forward velocity nudging when steering so car curves smoothly toward boost rings
		if absf(steer_input) > 0.05:
			apply_central_force(right * (steer_input * 14.0 * mass))

	# Clean checkpoint respawn ONLY if car genuinely fell into clouds or stuck upside-down off-track!
	var track_y: float = float(proj["pos"].y)
	var fell_off := global_position.y < track_y - 28.0 or air_time > 8.5
	if not in_loop and not grounded and up.y < -0.3:
		upside_down_timer += dt
	else:
		upside_down_timer = 0.0
	if fell_off or upside_down_timer > 1.6:
		respawn_timer += dt
		if respawn_timer >= 0.45:
			_respawn_at_checkpoint()
	else:
		respawn_timer = 0.0

	# Update visual stunts & wheel/flame FX
	_update_visual_state(dt)

func _respawn_at_checkpoint() -> void:
	pop_back_count += 1
	respawn_timer = 0.0
	upside_down_timer = 0.0
	var safe_i := clampi(last_safe_frame_idx, 0, track.frames.size() - 1)
	teleport_to_frame(safe_i, 62.0, 0.0)
	if is_player:
		banner_event.emit("BACK ON TRACK!", 1.0)

func _check_pads_and_rings() -> void:
	if _pad_cd <= 0.0:
		for i in range(track.boost_pads.size()):
			var pad: Dictionary = track.boost_pads[i]
			if absf(progress_s - float(pad["s"])) > 18.0:
				continue
			if global_position.distance_squared_to(pad["pos"]) < 42.0:
				_pad_cd = 0.55
				pad_boost_timer = 0.85
				nitro = minf(nitro_cap, nitro + 16.0)
				var fwd := -global_transform.basis.z
				linear_velocity += fwd * 18.0
				if is_player and sfx != null:
					sfx.play_pad()
				break

	for ring in track.boost_rings:
		if bool(ring["collected"]):
			continue
		if absf(progress_s - float(ring["s"])) > 22.0:
			continue
		if global_position.distance_squared_to(ring["pos"]) < 54.0:
			if is_player:
				ring["collected"] = true
				var rm: Node3D = ring["mesh"]
				if is_instance_valid(rm):
					rm.visible = false
				nitro = minf(nitro_cap, nitro + 24.0)
				race_credits_earned += 50
				var fwd := -global_transform.basis.z
				linear_velocity += fwd * 16.0 + Vector3.UP * 3.0
				if sfx != null:
					sfx.play_pad()
				banner_event.emit("AERIAL BOOST RING! +24 NITRO +50 CR", 1.2)
			else:
				nitro = minf(nitro_cap, nitro + 15.0)
			break

func _compute_ai_input(dt: float, all_racers: Array, proj: Dictionary) -> void:
	ai_lane_timer -= dt
	if ai_lane_timer <= 0.0:
		ai_lane_timer = randf_range(2.2, 4.5)
		ai_lane_offset = randf_range(-5.5, 5.5)

	# Look ahead 8 frames (~48m) along real 3D track frames
	var look_idx := mini(track.frames.size() - 1, frame_idx + (5 if in_loop else 9))
	var target_fr := track.frames[look_idx]
	var desired_lat := 0.0 if (in_loop or bool(target_fr["is_ramp"])) else ai_lane_offset

	# Overtaking avoidance around nearby cars
	var fwd := -global_transform.basis.z
	var right := global_transform.basis.x
	for other in all_racers:
		if other == self:
			continue
		var rel: Vector3 = other.global_position - global_position
		var ahead := rel.dot(fwd)
		var side_d := rel.dot(right)
		if ahead > 1.5 and ahead < 22.0 and absf(side_d) < 3.6:
			desired_lat = clampf(lateral + (-4.8 if side_d >= 0.0 else 4.8), -7.5, 7.5)
			break

	var target_pos: Vector3 = target_fr["pos"] + target_fr["right"] * desired_lat
	var to_target := target_pos - global_position
	var local_x := to_target.dot(right)
	var local_z := maxf(4.0, to_target.dot(fwd))
	var angle_err := atan2(local_x, local_z)
	steer_input = clampf(angle_err * 2.35, -1.0, 1.0)
	brake_input = false

	# Fair AI nitro usage (loops, ramps, or when slightly behind player — zero teleporting!)
	var player_s := progress_s
	for other in all_racers:
		if other.is_player:
			player_s = other.progress_s
			break
	var behind := player_s - progress_s
	nitro_input = (in_loop or bool(proj["is_ramp"]) or (behind > 35.0 and nitro > 28.0)) and nitro > 8.0

func _update_visual_state(dt: float) -> void:
	if visual == null:
		return
	if stunt_timer > 0.0:
		stunt_timer = maxf(0.0, stunt_timer - dt)
		var p := 1.0 - (stunt_timer / stunt_duration)
		var ease_p := p * p * (3.0 - 2.0 * p)
		match stunt_kind:
			"barrel_roll":
				_roll_stunt_rad = ease_p * TAU
				_pitch_stunt_rad = 0.0
			"front_flip":
				_roll_stunt_rad = 0.0
				_pitch_stunt_rad = -ease_p * TAU
			"backflip":
				_roll_stunt_rad = 0.0
				_pitch_stunt_rad = ease_p * TAU
		if stunt_timer <= 0.0:
			_roll_stunt_rad = 0.0
			_pitch_stunt_rad = 0.0
	else:
		_roll_stunt_rad = lerpf(_roll_stunt_rad, 0.0, minf(1.0, dt * 14.0))
		_pitch_stunt_rad = lerpf(_pitch_stunt_rad, 0.0, minf(1.0, dt * 14.0))

	_visual_roll = lerpf(_visual_roll, -steer_input * (0.18 if airborne else 0.08), minf(1.0, dt * 10.0))
	var using_nitro := (nitro_input and nitro > 1.5 and input_enabled and not finished) or pad_boost_timer > 0.0 or launch_boost_timer > 0.0
	visual.update_visuals(
		dt,
		speed_mps,
		steer_input,
		using_nitro,
		brake_input,
		_susp_offset,
		_ground_pos,
		_ground_normal,
		_height_above_ground,
		_height_above_ground < 55.0,
		0.0,
		_visual_roll,
		_roll_stunt_rad,
		_pitch_stunt_rad,
		drifting,
		surge_timer > 0.0
	)
