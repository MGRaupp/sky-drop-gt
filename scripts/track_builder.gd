extends Node3D
class_name TrackBuilder

const ROAD_HALF_WIDTH: float = 11.8
const LOOP_HALF_WIDTH: float = 11.2
const WALL_HEIGHT: float = 3.5
const WALL_CANT: float = 0.45

const TRACK_CATALOG := [
	{
		"id": 0, "name": "SKY DROP HIGHWAY", "subtitle": "Sunset Skyway • Mega Loop • 5 Sky-Drops",
		"sky_top": Color(0.08, 0.06, 0.24), "sky_mid": Color(0.46, 0.16, 0.42), "sky_hor": Color(1.0, 0.46, 0.22),
		"sun_col": Color(1.0, 0.72, 0.42), "fog_col": Color(0.48, 0.20, 0.36),
		"rail_l": Color(0.06, 0.94, 1.0), "rail_r": Color(1.0, 0.20, 0.84), "arch_col": Color(0.10, 0.90, 1.0),
		"asphalt_tint": Color(0.055, 0.065, 0.115), "mtn_col": Color(0.15, 0.09, 0.26),
		"loops": [0, 3], "splits": [1, 4], "curve_scale": 1.0, "seed": 11
	},
	{
		"id": 1, "name": "SUNSET CANYON RUN", "subtitle": "Desert Hairpins • Red-Rock Split Decks • Loop",
		"sky_top": Color(0.16, 0.05, 0.18), "sky_mid": Color(0.68, 0.20, 0.24), "sky_hor": Color(1.0, 0.56, 0.18),
		"sun_col": Color(1.0, 0.66, 0.26), "fog_col": Color(0.58, 0.22, 0.20),
		"rail_l": Color(1.0, 0.52, 0.08), "rail_r": Color(1.0, 0.22, 0.42), "arch_col": Color(1.0, 0.62, 0.12),
		"asphalt_tint": Color(0.08, 0.055, 0.075), "mtn_col": Color(0.28, 0.10, 0.12),
		"loops": [1, 4], "splits": [0, 2, 3], "curve_scale": 1.18, "seed": 23
	},
	{
		"id": 2, "name": "NEON CLOUD SPRINT", "subtitle": "Cloud-Sea Chicanes • Dual Boost Rings • Loop",
		"sky_top": Color(0.04, 0.05, 0.22), "sky_mid": Color(0.28, 0.10, 0.52), "sky_hor": Color(0.95, 0.22, 0.72),
		"sun_col": Color(1.0, 0.52, 0.88), "fog_col": Color(0.32, 0.12, 0.48),
		"rail_l": Color(0.08, 0.96, 1.0), "rail_r": Color(0.98, 0.16, 0.90), "arch_col": Color(0.98, 0.22, 0.88),
		"asphalt_tint": Color(0.045, 0.055, 0.12), "mtn_col": Color(0.12, 0.07, 0.28),
		"loops": [0, 2], "splits": [1, 3, 4], "curve_scale": 1.12, "seed": 37
	},
	{
		"id": 3, "name": "ALPINE GLACIER DROP", "subtitle": "Twilight Ice Peaks • Steep Drops • Glacier Loop",
		"sky_top": Color(0.04, 0.09, 0.24), "sky_mid": Color(0.14, 0.34, 0.58), "sky_hor": Color(0.56, 0.86, 1.0),
		"sun_col": Color(0.84, 0.96, 1.0), "fog_col": Color(0.18, 0.34, 0.52),
		"rail_l": Color(0.22, 0.96, 1.0), "rail_r": Color(0.45, 0.72, 1.0), "arch_col": Color(0.32, 0.94, 1.0),
		"asphalt_tint": Color(0.045, 0.075, 0.13), "mtn_col": Color(0.12, 0.22, 0.38),
		"loops": [1, 3], "splits": [0, 2, 4], "curve_scale": 1.08, "seed": 53
	},
	{
		"id": 4, "name": "VOLCANO RIDGE CIRCUIT", "subtitle": "Lava Ridges • High-Bank Sweepers • Chasm Loop",
		"sky_top": Color(0.12, 0.03, 0.08), "sky_mid": Color(0.52, 0.12, 0.10), "sky_hor": Color(1.0, 0.42, 0.08),
		"sun_col": Color(1.0, 0.54, 0.16), "fog_col": Color(0.44, 0.14, 0.10),
		"rail_l": Color(1.0, 0.38, 0.06), "rail_r": Color(1.0, 0.80, 0.12), "arch_col": Color(1.0, 0.45, 0.08),
		"asphalt_tint": Color(0.075, 0.045, 0.05), "mtn_col": Color(0.22, 0.06, 0.06),
		"loops": [0, 4], "splits": [1, 2, 3], "curve_scale": 1.22, "seed": 71
	},
	{
		"id": 5, "name": "EMERALD COAST SKYWAY", "subtitle": "Coastal Sky-Bridges • Flowing Viaducts • Loop",
		"sky_top": Color(0.04, 0.12, 0.22), "sky_mid": Color(0.10, 0.42, 0.46), "sky_hor": Color(0.96, 0.68, 0.34),
		"sun_col": Color(1.0, 0.84, 0.52), "fog_col": Color(0.16, 0.38, 0.42),
		"rail_l": Color(0.08, 0.98, 0.66), "rail_r": Color(0.12, 0.88, 1.0), "arch_col": Color(0.10, 0.96, 0.68),
		"asphalt_tint": Color(0.04, 0.08, 0.095), "mtn_col": Color(0.08, 0.22, 0.26),
		"loops": [1, 3], "splits": [0, 2, 4], "curve_scale": 1.05, "seed": 89
	},
	{
		"id": 6, "name": "STORMFRONT SPIRE", "subtitle": "Electric-Violet Storm • Twin 360 Loops • Spires",
		"sky_top": Color(0.05, 0.03, 0.16), "sky_mid": Color(0.24, 0.10, 0.42), "sky_hor": Color(0.56, 0.30, 0.88),
		"sun_col": Color(0.76, 0.68, 1.0), "fog_col": Color(0.22, 0.12, 0.38),
		"rail_l": Color(0.68, 0.36, 1.0), "rail_r": Color(0.14, 0.94, 1.0), "arch_col": Color(0.74, 0.44, 1.0),
		"asphalt_tint": Color(0.05, 0.045, 0.115), "mtn_col": Color(0.12, 0.07, 0.24),
		"loops": [0, 2, 4], "splits": [1, 3], "curve_scale": 1.15, "seed": 107
	},
	{
		"id": 7, "name": "STARLIGHT ORBITAL", "subtitle": "Space-Twilight Highway • Mega Leaps • Orbital Loop",
		"sky_top": Color(0.015, 0.02, 0.09), "sky_mid": Color(0.08, 0.10, 0.32), "sky_hor": Color(0.26, 0.48, 0.96),
		"sun_col": Color(0.72, 0.88, 1.0), "fog_col": Color(0.08, 0.12, 0.32),
		"rail_l": Color(0.18, 0.86, 1.0), "rail_r": Color(1.0, 0.82, 0.22), "arch_col": Color(0.24, 0.88, 1.0),
		"asphalt_tint": Color(0.035, 0.05, 0.11), "mtn_col": Color(0.06, 0.08, 0.22),
		"loops": [0, 3], "splits": [1, 2, 4], "curve_scale": 1.10, "seed": 131
	},
]

var track_id: int = 0
var reverse_mode: bool = false
var total_length: float = 11400.0
var finish_s: float = 11050.0

# Ordered 3D centerline frames: each is a Dictionary {s, pos, fwd, up, right, half_w, deck_id, in_loop, loop_idx, loop_theta, is_ramp, is_gap, bank}
var frames: Array[Dictionary] = []
var boost_pads: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var loop_entries: Array[Dictionary] = []
var jump_entries: Array[Dictionary] = []
var split_deck_zones: Array[Dictionary] = []
var first_curve_frame: int = 20

var _content_root: Node3D
var _ring_time: float = 0.0

func _ready() -> void:
	build_track(0, false)

func get_track_count() -> int:
	return TRACK_CATALOG.size()

func get_track_name(id: int = -1) -> String:
	var tid := track_id if id < 0 else clampi(id, 0, TRACK_CATALOG.size() - 1)
	var base: String = str(TRACK_CATALOG[tid]["name"])
	if id < 0 and reverse_mode:
		return base + " (REV)"
	return base

func get_track_subtitle(id: int = -1) -> String:
	var tid := track_id if id < 0 else clampi(id, 0, TRACK_CATALOG.size() - 1)
	return str(TRACK_CATALOG[tid]["subtitle"])

func get_diamond_count() -> int:
	return 0

func build_track(p_track_id: int, p_reverse: bool) -> void:
	track_id = clampi(p_track_id, 0, TRACK_CATALOG.size() - 1)
	reverse_mode = p_reverse

	if _content_root != null and is_instance_valid(_content_root):
		remove_child(_content_root)
		_content_root.queue_free()

	frames.clear()
	boost_pads.clear()
	boost_rings.clear()
	loop_entries.clear()
	jump_entries.clear()
	split_deck_zones.clear()
	_ring_time = 0.0

	_content_root = Node3D.new()
	add_child(_content_root)

	var cfg: Dictionary = TRACK_CATALOG[track_id]
	_generate_centerline_frames(cfg)
	_build_environment(cfg)
	_build_road_and_collision(cfg)
	_build_split_decks(cfg)
	_build_arches_and_decor(cfg)
	_build_boost_pads()
	_build_boost_rings()
	_build_start_and_finish_gates(cfg)
	_build_clouds_and_mountains(cfg)

func _process(dt: float) -> void:
	_ring_time += dt
	for i in range(boost_rings.size()):
		var r := boost_rings[i]
		var n: Node3D = r["mesh"]
		if is_instance_valid(n) and n.visible:
			n.rotate_object_local(Vector3.FORWARD, dt * 1.4)

func reset_collectibles() -> void:
	for r in boost_rings:
		r["collected"] = false
		var n: Node3D = r["mesh"]
		if is_instance_valid(n):
			n.visible = true

func _generate_centerline_frames(cfg: Dictionary) -> void:
	# 6 elevated decks separated by 5 sky-drop mega-jumps, total finish_s ~ 11050m (~118-122s at high speed)
	var pos := Vector3(0.0, 220.0, 0.0)
	var yaw := 0.0 # 0 -> facing -Z
	var s := 0.0
	var curve_scale: float = float(cfg["curve_scale"])
	var rev_sign: float = -1.0 if reverse_mode else 1.0
	var seed_v: int = int(cfg["seed"])
	var loop_decks: Array = cfg["loops"]
	var loop_idx_counter := 0

	# Deck order flips in reverse mode while descending smoothly so every ramp/loop is 100% physically drivable
	var deck_order := [0, 1, 2, 3, 4, 5]
	if reverse_mode:
		deck_order = [5, 4, 3, 2, 1, 0]

	first_curve_frame = -1

	for slot in range(6):
		var logical_deck: int = deck_order[slot]
		var has_loop: bool = loop_decks.has(logical_deck)
		var is_last_deck: bool = (slot == 5)
		var deck_len: float = 2020.0 if is_last_deck else 1720.0
		var step := 6.0
		var steps := int(deck_len / step)
		var base_y := pos.y
		var loop_inserted := false
		var loop_step_trigger := int(steps * 0.42)

		# Deterministic distinct curve pattern per track & deck
		var c1_sign := (1.0 if ((seed_v + logical_deck * 7) % 2 == 0) else -1.0) * rev_sign
		var c2_sign := -c1_sign
		var c1_amp := (0.0046 + float((seed_v + logical_deck * 3) % 5) * 0.00055) * curve_scale
		var c2_amp := (0.0052 + float((seed_v + logical_deck * 5) % 4) * 0.00060) * curve_scale

		for i in range(steps):
			var frac := float(i) / float(steps)
			var cur_s := s
			# Smooth sweeping banked curves (keep start grid straight for first 120m, keep loop entry/exit straight, keep ramp straight)
			var curv := 0.0
			var in_start_straight := (slot == 0 and i < 18)
			var near_loop := has_loop and absi(i - loop_step_trigger) < 14
			var near_ramp := (not is_last_deck) and (i > steps - 14)
			var near_landing := (slot > 0 and i < 14)
			if not in_start_straight and not near_loop and not near_ramp and not near_landing:
				if frac < 0.38:
					var w := sin(clampf((frac - 0.08) / 0.30, 0.0, 1.0) * PI)
					curv = c1_sign * c1_amp * w
					if first_curve_frame < 0 and slot == 0 and absf(curv) > 0.0022:
						first_curve_frame = frames.size()
				elif frac > 0.54 and frac < 0.88:
					var w2 := sin(clampf((frac - 0.54) / 0.34, 0.0, 1.0) * PI)
					curv = c2_sign * c2_amp * w2

			yaw += curv * step
			var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
			var right_flat := Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()

			# Landing apron smooth flatten + launch ramp upward curve
			var y_off := 0.0
			var pitch := 0.0
			var is_ramp := false
			var hw := ROAD_HALF_WIDTH
			if slot > 0 and i < 14:
				var lf := float(i) / 14.0
				hw = lerpf(14.5, ROAD_HALF_WIDTH, lf)
				y_off = (1.0 - lf) * (1.0 - lf) * 2.2
			if (not is_last_deck) and i >= steps - 10:
				is_ramp = true
				var rf := float(i - (steps - 10)) / 9.0
				y_off = 9.2 * rf * rf
				pitch = atan2(9.2 * 2.0 * rf, 9.0 * step)
				if i == steps - 10:
					jump_entries.append({"frame_idx": frames.size(), "s": cur_s, "deck_id": slot})

			var bank := clampf(-curv * 34.0, -0.22, 0.22)
			var fwd_3d := (fwd * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
			var up_base := right_flat.cross(fwd_3d).normalized()
			var up_banked := (up_base * cos(bank) + right_flat * sin(bank)).normalized()
			var right_3d := fwd_3d.cross(up_banked).normalized()

			frames.append({
				"s": cur_s,
				"pos": Vector3(pos.x, base_y + y_off, pos.z),
				"fwd": fwd_3d,
				"up": up_banked,
				"right": right_3d,
				"half_w": hw,
				"deck_id": slot,
				"in_loop": false,
				"loop_idx": -1,
				"loop_theta": 0.0,
				"is_ramp": is_ramp,
				"is_gap": false,
				"bank": bank,
				"curv": curv,
			})

			pos += fwd * step
			s += step

			# Insert continuous helical 360-degree Hot Wheels vertical loop!
			if has_loop and not loop_inserted and i == loop_step_trigger:
				loop_inserted = true
				var R := 25.0
				var helix_sign := (1.0 if (loop_idx_counter % 2 == 0) else -1.0) * rev_sign
				var H := 25.5 * helix_sign
				var l_origin := Vector3(pos.x, base_y, pos.z)
				var l_fwd := fwd
				var l_up := Vector3.UP
				var l_right := l_fwd.cross(l_up).normalized()
				var l_slices := 72
				var entry_fi := maxi(0, frames.size() - 10)
				loop_entries.append({"frame_idx": entry_fi, "loop_start_frame": frames.size(), "s": s, "deck_id": slot, "loop_idx": loop_idx_counter})

				var prev_p := l_origin
				for li in range(1, l_slices + 1):
					var th := TAU * (float(li) / float(l_slices))
					var u := float(li) / float(l_slices)
					var fwd_off := R * sin(th)
					var up_off := R * (1.0 - cos(th))
					var lat_off := H * (u - sin(th) / TAU)
					var lp := l_origin + l_fwd * fwd_off + l_up * up_off + l_right * lat_off
					var ds := lp.distance_to(prev_p)
					s += ds
					prev_p = lp

					var d_fwd := R * cos(th)
					var d_up := R * sin(th)
					var d_lat := (H / TAU) * (1.0 - cos(th))
					var T := (l_fwd * d_fwd + l_up * d_up + l_right * d_lat).normalized()
					var N_raw := -l_fwd * sin(th) + l_up * cos(th)
					var N := (N_raw - T * N_raw.dot(T)).normalized()
					var Rv := T.cross(N).normalized()

					frames.append({
						"s": s,
						"pos": lp,
						"fwd": T,
						"up": N,
						"right": Rv,
						"half_w": LOOP_HALF_WIDTH,
						"deck_id": slot,
						"in_loop": true,
						"loop_idx": loop_idx_counter,
						"loop_theta": th,
						"is_ramp": false,
						"is_gap": false,
						"bank": 0.0,
						"curv": 0.0,
					})
				# Continue straight from loop exit!
				pos = l_origin + l_right * H + l_fwd * step
				loop_idx_counter += 1

		# Sky-drop open-air gap to next lower deck!
		if not is_last_deck:
			var gap_len := 92.0
			var gap_steps := 10
			var fwd_g := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
			var right_g := Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()
			var start_p := Vector3(pos.x, base_y + 9.2, pos.z)
			var end_y := base_y - 24.0
			for gi in range(1, gap_steps + 1):
				var gf := float(gi) / float(gap_steps)
				var gp := start_p + fwd_g * (gap_len * gf)
				gp.y = lerpf(start_p.y, end_y + 2.2, gf) + sin(gf * PI) * 8.5
				s += gap_len / float(gap_steps)
				frames.append({
					"s": s,
					"pos": gp,
					"fwd": fwd_g,
					"up": Vector3.UP,
					"right": right_g,
					"half_w": 13.5,
					"deck_id": slot,
					"in_loop": false,
					"loop_idx": -1,
					"loop_theta": 0.0,
					"is_ramp": false,
					"is_gap": true,
					"bank": 0.0,
					"curv": 0.0,
				})
			pos = Vector3(start_p.x, end_y, start_p.z) + fwd_g * gap_len

	total_length = frames[frames.size() - 1]["s"] if frames.size() > 0 else 11400.0
	finish_s = total_length - 360.0

func get_frame_at_s(target_s: float) -> Dictionary:
	if frames.is_empty():
		return {"pos": Vector3.ZERO, "fwd": Vector3.FORWARD, "up": Vector3.UP, "right": Vector3.RIGHT, "s": 0.0, "half_w": ROAD_HALF_WIDTH, "in_loop": false, "is_gap": false, "deck_id": 0}
	var lo := 0
	var hi := frames.size() - 1
	if target_s <= float(frames[0]["s"]):
		return frames[0]
	if target_s >= float(frames[hi]["s"]):
		return frames[hi]
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if float(frames[mid]["s"]) <= target_s:
			lo = mid
		else:
			hi = mid
	return frames[lo]

func project_progress(world_pos: Vector3, hint_idx: int) -> Dictionary:
	var n := frames.size()
	if n == 0:
		return {"frame_idx": 0, "s": 0.0, "lateral": 0.0, "pos": Vector3.ZERO, "fwd": Vector3.FORWARD, "up": Vector3.UP, "right": Vector3.RIGHT, "in_loop": false, "is_gap": false, "half_w": ROAD_HALF_WIDTH, "deck_id": 0}

	var best_i := clampi(hint_idx, 0, n - 1)
	var best_d2 := 1e18
	var lo := maxi(0, best_i - 18)
	var hi := mini(n - 1, best_i + 65)
	for i in range(lo, hi + 1):
		var d2 := world_pos.distance_squared_to(frames[i]["pos"])
		if d2 < best_d2:
			best_d2 = d2
			best_i = i

	# Expand search if car jumped/drifted far from local window
	if best_d2 > 2600.0:
		for i in range(0, n, 4):
			var d2 := world_pos.distance_squared_to(frames[i]["pos"])
			if d2 < best_d2:
				best_d2 = d2
				best_i = i
		var r_lo := maxi(0, best_i - 6)
		var r_hi := mini(n - 1, best_i + 6)
		for i in range(r_lo, r_hi + 1):
			var d2 := world_pos.distance_squared_to(frames[i]["pos"])
			if d2 < best_d2:
				best_d2 = d2
				best_i = i

	var fr: Dictionary = frames[best_i]
	var rel: Vector3 = world_pos - fr["pos"]
	var fwd: Vector3 = fr["fwd"]
	var right: Vector3 = fr["right"]
	var fwd_proj := rel.dot(fwd)
	var lat := rel.dot(right)
	return {
		"frame_idx": best_i,
		"s": float(fr["s"]) + fwd_proj,
		"lateral": lat,
		"pos": fr["pos"],
		"fwd": fwd,
		"up": fr["up"],
		"right": right,
		"in_loop": bool(fr["in_loop"]),
		"loop_idx": int(fr["loop_idx"]),
		"loop_theta": float(fr["loop_theta"]),
		"is_gap": bool(fr["is_gap"]),
		"is_ramp": bool(fr["is_ramp"]),
		"half_w": float(fr["half_w"]),
		"deck_id": int(fr["deck_id"]),
	}

func _build_environment(cfg: Dictionary) -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type sky;
uniform vec3 sky_top : source_color = vec3(0.08, 0.06, 0.24);
uniform vec3 sky_mid : source_color = vec3(0.46, 0.16, 0.42);
uniform vec3 sky_hor : source_color = vec3(1.0, 0.46, 0.22);
uniform vec3 sun_col : source_color = vec3(1.0, 0.72, 0.42);
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(sky_hor, sky_mid, smoothstep(0.45, 0.66, h));
	col = mix(col, sky_top, smoothstep(0.62, 0.92, h));
	float below = smoothstep(0.50, 0.30, h);
	col = mix(col, sky_top * 0.55, below);
	vec3 sun_dir = normalize(vec3(0.18, 0.16, -0.96));
	float sd = max(dot(d, sun_dir), 0.0);
	col += sun_col * pow(sd, 10.0) * 0.65;
	col += vec3(1.0, 0.95, 0.85) * smoothstep(0.996, 0.9992, sd) * 1.4;
	COLOR = col;
}
"""
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("sky_top", cfg["sky_top"])
	sky_mat.set_shader_parameter("sky_mid", cfg["sky_mid"])
	sky_mat.set_shader_parameter("sky_hor", cfg["sky_hor"])
	sky_mat.set_shader_parameter("sun_col", cfg["sun_col"])
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = cfg["fog_col"]
	env.fog_density = 0.00055
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.22
	we.environment = env
	_content_root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = cfg["sun_col"]
	sun.light_energy = 1.65
	sun.rotation_degrees = Vector3(-24.0, 18.0, 0.0)
	_content_root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = cfg["rail_l"]
	fill.light_energy = 0.45
	fill.rotation_degrees = Vector3(32.0, -140.0, 0.0)
	_content_root.add_child(fill)

func _make_asphalt_material(cfg: Dictionary, is_hotwheels_orange: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_col : source_color = vec3(0.055, 0.065, 0.115);
uniform vec3 rail_l : source_color = vec3(0.06, 0.94, 1.0);
uniform vec3 rail_r : source_color = vec3(1.0, 0.20, 0.84);
uniform vec3 sun_col : source_color = vec3(1.0, 0.55, 0.26);
uniform float hw_mode = 0.0;

void fragment() {
	float u = UV.x; // 0..1 across width
	float v = UV.y; // longitudinal meters
	float edge_l = smoothstep(0.08, 0.012, u);
	float edge_r = smoothstep(0.92, 0.988, u);

	// High-frequency longitudinal speed streaks + dashed lane dividers for crisp sense of speed
	float streak1 = sin(u * 46.0) * 0.5 + 0.5;
	float streak2 = sin(v * 0.42 + u * 18.0) * 0.5 + 0.5;
	float wet_gloss = 0.14 + 0.18 * streak1 * streak2;

	float dash = step(0.42, fract(v * 0.085));
	float center_line = (1.0 - smoothstep(0.008, 0.018, abs(u - 0.5))) * dash;
	float lane_l = (1.0 - smoothstep(0.006, 0.013, abs(u - 0.27))) * dash * 0.72;
	float lane_r = (1.0 - smoothstep(0.006, 0.013, abs(u - 0.73))) * dash * 0.72;

	// Transverse chevron / expansion joints every 18m for speed rhythm
	float joint = (1.0 - smoothstep(0.0, 0.04, abs(fract(v * 0.055) - 0.5))) * 0.22;

	vec3 col = base_col * (0.85 + 0.35 * wet_gloss) + vec3(joint * 0.14);
	vec3 hw_orange = vec3(0.96, 0.36, 0.04) * (0.88 + 0.22 * streak1);
	col = mix(col, hw_orange, hw_mode * 0.72);

	// Reflective sunset & neon sheen across glossy asphalt
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.4);
	vec3 refl = mix(rail_l, rail_r, smoothstep(0.25, 0.75, u)) * 0.28 + sun_col * 0.24;
	col += refl * fres * (0.65 + 0.35 * wet_gloss);

	vec3 emis = vec3(0.0);
	emis += rail_l * edge_l * 2.4;
	emis += rail_r * edge_r * 2.4;
	emis += mix(rail_l, vec3(1.0), 0.55) * center_line * 1.45;
	emis += vec3(0.88, 0.96, 1.0) * (lane_l + lane_r) * 1.05;
	if (hw_mode > 0.5) {
		float chev = step(0.55, fract(v * 0.12 - abs(u - 0.5) * 1.8));
		emis += vec3(1.0, 0.58, 0.08) * (0.28 + 0.42 * chev);
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.30, hw_mode);
	METALLIC = 0.25;
	SPECULAR = 0.85;
	EMISSION = emis;
}
"""
	mat.shader = sh
	mat.set_shader_parameter("base_col", cfg["asphalt_tint"])
	mat.set_shader_parameter("rail_l", cfg["rail_l"])
	mat.set_shader_parameter("rail_r", cfg["rail_r"])
	mat.set_shader_parameter("sun_col", cfg["sun_col"])
	mat.set_shader_parameter("hw_mode", 1.0 if is_hotwheels_orange else 0.0)
	return mat

func _build_road_and_collision(cfg: Dictionary) -> void:
	var road_mat := _make_asphalt_material(cfg, false)
	var loop_mat := _make_asphalt_material(cfg, true)

	var rail_l_mat := StandardMaterial3D.new()
	rail_l_mat.albedo_color = cfg["rail_l"]
	rail_l_mat.emission_enabled = true
	rail_l_mat.emission = cfg["rail_l"]
	rail_l_mat.emission_energy_multiplier = 2.6
	rail_l_mat.roughness = 0.25

	var rail_r_mat := StandardMaterial3D.new()
	rail_r_mat.albedo_color = cfg["rail_r"]
	rail_r_mat.emission_enabled = true
	rail_r_mat.emission = cfg["rail_r"]
	rail_r_mat.emission_energy_multiplier = 2.6
	rail_r_mat.roughness = 0.25

	var under_mat := StandardMaterial3D.new()
	under_mat.albedo_color = Color(0.05, 0.06, 0.11)
	under_mat.roughness = 0.65
	under_mat.metallic = 0.4

	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_loop := SurfaceTool.new()
	st_loop.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rl := SurfaceTool.new()
	st_rl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rr := SurfaceTool.new()
	st_rr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_under := SurfaceTool.new()
	st_under.begin(Mesh.PRIMITIVE_TRIANGLES)

	var road_col_tris := PackedVector3Array()
	var wall_col_tris := PackedVector3Array()

	var n := frames.size()
	for i in range(n - 1):
		var f0: Dictionary = frames[i]
		var f1: Dictionary = frames[i + 1]
		if bool(f0["is_gap"]) or bool(f1["is_gap"]):
			continue

		var p0: Vector3 = f0["pos"]
		var p1: Vector3 = f1["pos"]
		var r0: Vector3 = f0["right"]
		var r1: Vector3 = f1["right"]
		var u0: Vector3 = f0["up"]
		var u1: Vector3 = f1["up"]
		var hw0: float = float(f0["half_w"])
		var hw1: float = float(f1["half_w"])
		var s0: float = float(f0["s"])
		var s1: float = float(f1["s"])
		var in_lp: bool = bool(f0["in_loop"]) or bool(f1["in_loop"])

		var l0 := p0 - r0 * hw0
		var ri0 := p0 + r0 * hw0
		var l1 := p1 - r1 * hw1
		var ri1 := p1 + r1 * hw1

		# Road deck top surface (visual + Jolt collision)
		var st := st_loop if in_lp else st_road
		_add_quad(st, l0, ri0, ri1, l1, u0, u1, Vector2(0.0, s0), Vector2(1.0, s0), Vector2(1.0, s1), Vector2(0.0, s1))
		_add_col_quad(road_col_tris, l0, ri0, ri1, l1)

		# Solid dark underside girder skirt
		var bl0 := l0 - u0 * 1.4
		var br0 := ri0 - u0 * 1.4
		var bl1 := l1 - u1 * 1.4
		var br1 := ri1 - u1 * 1.4
		_add_quad(st_under, br0, bl0, bl1, br1, -u0, -u1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_add_quad(st_under, bl0, l0, l1, bl1, -r0, -r1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_add_quad(st_under, ri0, br0, br1, ri1, r0, r1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

		# Glowing double-beam neon guardrails (visual)
		for beam_h_v in [0.48, 1.12]:
			var beam_h: float = float(beam_h_v)
			var bh := 0.22
			var lb0 := l0 + u0 * beam_h
			var lt0 := l0 + u0 * (beam_h + bh)
			var lb1 := l1 + u1 * beam_h
			var lt1 := l1 + u1 * (beam_h + bh)
			_add_quad(st_rl, lb0, lt0, lt1, lb1, r0, r1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

			var rb0 := ri0 + u0 * beam_h
			var rt0 := ri0 + u0 * (beam_h + bh)
			var rb1 := ri1 + u1 * beam_h
			var rt1 := ri1 + u1 * (beam_h + bh)
			_add_quad(st_rr, rt0, rb0, rb1, rt1, -r0, -r1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

		# Smooth continuous 3D Jolt guardrail collision walls (tall & slightly canted inward so cars slide smoothly!)
		var wl_top0 := l0 + u0 * WALL_HEIGHT + r0 * WALL_CANT
		var wl_top1 := l1 + u1 * WALL_HEIGHT + r1 * WALL_CANT
		_add_col_quad(wall_col_tris, l0 - u0 * 0.4, wl_top0, wl_top1, l1 - u1 * 0.4)

		var wr_top0 := ri0 + u0 * WALL_HEIGHT - r0 * WALL_CANT
		var wr_top1 := ri1 + u1 * WALL_HEIGHT - r1 * WALL_CANT
		_add_col_quad(wall_col_tris, wr_top0, ri0 - u0 * 0.4, ri1 - u1 * 0.4, wr_top1)

	_add_mesh_node(st_road.commit(), road_mat, "RoadMesh")
	_add_mesh_node(st_loop.commit(), loop_mat, "LoopMesh")
	_add_mesh_node(st_rl.commit(), rail_l_mat, "RailLeftMesh")
	_add_mesh_node(st_rr.commit(), rail_r_mat, "RailRightMesh")
	_add_mesh_node(st_under.commit(), under_mat, "UndersideMesh")

	# Jolt 3D StaticBody3D for road surfaces (Layer 1)
	_add_static_trimesh(road_col_tris, "TrackRoadCollider", 0.04, 0.02, true)
	# Jolt 3D StaticBody3D for smooth low-friction guardrails (Layer 1)
	_add_static_trimesh(wall_col_tris, "TrackWallCollider", 0.02, 0.05, true)

func _build_split_decks(cfg: Dictionary) -> void:
	var split_decks: Array = cfg["splits"]
	var mat := _make_asphalt_material(cfg, true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_tris := PackedVector3Array()

	for d_idx in split_decks:
		# Find frames belonging to this deck_id that are not in_loop/gap/ramp
		var d_frames: Array[int] = []
		for i in range(frames.size()):
			var fr := frames[i]
			if int(fr["deck_id"]) == int(d_idx) and not bool(fr["in_loop"]) and not bool(fr["is_gap"]) and not bool(fr["is_ramp"]):
				d_frames.append(i)
		if d_frames.size() < 90:
			continue
		var side := 1.0 if ((int(d_idx) + track_id) % 2 == 0) else -1.0
		if reverse_mode:
			side = -side
		var start_k := int(d_frames.size() * 0.50)
		var end_k := mini(d_frames.size() - 18, start_k + 74)
		if end_k - start_k < 30:
			continue

		var lat_in := 2.6 * side
		var lat_out := 10.8 * side
		var lat_a := minf(lat_in, lat_out)
		var lat_b := maxf(lat_in, lat_out)
		var mid_fi := d_frames[(start_k + end_k) >> 1]
		# High overhead clearance (13.5m flat span) so lower road & chase camera NEVER snag underneath!
		var bridge_h := 13.5
		split_deck_zones.append({
			"deck_id": int(d_idx),
			"start_frame": d_frames[start_k],
			"mid_frame": mid_fi,
			"end_frame": d_frames[end_k],
			"lat_center": (lat_a + lat_b) * 0.5,
			"clearance_h": bridge_h,
		})

		for k in range(start_k, end_k):
			var i0 := d_frames[k]
			var i1 := d_frames[k + 1]
			var f0 := frames[i0]
			var f1 := frames[i1]
			var t0 := float(k - start_k) / float(end_k - start_k)
			var t1 := float(k + 1 - start_k) / float(end_k - start_k)
			# Smooth long entry/exit ramps (24% each end), full 13.5m high overhead deck in middle 52%
			var r0_f := smoothstep(0.0, 0.24, t0) * smoothstep(0.0, 0.24, 1.0 - t0)
			var r1_f := smoothstep(0.0, 0.24, t1) * smoothstep(0.0, 0.24, 1.0 - t1)
			var lift0 := bridge_h * r0_f
			var lift1 := bridge_h * r1_f

			var p0: Vector3 = f0["pos"] + f0["up"] * lift0
			var p1: Vector3 = f1["pos"] + f1["up"] * lift1
			var r0: Vector3 = f0["right"]
			var r1: Vector3 = f1["right"]
			var u0: Vector3 = f0["up"]
			var u1: Vector3 = f1["up"]
			var l0 := p0 + r0 * lat_a
			var ri0 := p0 + r0 * lat_b
			var l1 := p1 + r1 * lat_a
			var ri1 := p1 + r1 * lat_b
			_add_quad(st, l0, ri0, ri1, l1, u0, u1, Vector2(0.0, float(f0["s"])), Vector2(1.0, float(f0["s"])), Vector2(1.0, float(f1["s"])), Vector2(0.0, float(f1["s"])))
			_add_col_quad(col_tris, l0, ri0, ri1, l1)

			# Place an orange booster pad on top of the split deck!
			if k == (start_k + end_k) >> 1:
				var pad_pos := (l0 + ri0) * 0.5 + u0 * 0.14
				_spawn_boost_pad(pad_pos, f0["fwd"], u0, float(f0["s"]))

	if col_tris.size() > 0:
		_add_mesh_node(st.commit(), mat, "SplitDeckMesh")
		_add_static_trimesh(col_tris, "SplitDeckCollider", 0.04, 0.02, true)

func _build_arches_and_decor(cfg: Dictionary) -> void:
	var arch_mat := StandardMaterial3D.new()
	arch_mat.albedo_color = cfg["arch_col"]
	arch_mat.emission_enabled = true
	arch_mat.emission = cfg["arch_col"]
	arch_mat.emission_energy_multiplier = 2.8

	var arch_mat2 := StandardMaterial3D.new()
	arch_mat2.albedo_color = cfg["rail_r"]
	arch_mat2.emission_enabled = true
	arch_mat2.emission = cfg["rail_r"]
	arch_mat2.emission_energy_multiplier = 2.8

	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.75, 11.5, 0.75)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(ROAD_HALF_WIDTH * 2.0 + 2.6, 0.85, 0.85)

	for i in range(18, frames.size() - 25, 34):
		var fr := frames[i]
		if bool(fr["is_gap"]) or bool(fr["in_loop"]):
			continue
		var p: Vector3 = fr["pos"]
		var r: Vector3 = fr["right"]
		var u: Vector3 = fr["up"]
		var f: Vector3 = fr["fwd"]
		var hw: float = float(fr["half_w"]) + 0.8
		var mat := arch_mat if ((i / 34) % 2 == 0) else arch_mat2
		var basis := Basis(r, u, -f)

		for side in [-1.0, 1.0]:
			var pil := MeshInstance3D.new()
			pil.mesh = pillar_mesh
			pil.material_override = mat
			pil.transform = Transform3D(basis, p + r * (hw * side) + u * 5.75)
			_content_root.add_child(pil)

		var top := MeshInstance3D.new()
		top.mesh = bar_mesh
		top.material_override = mat
		top.transform = Transform3D(basis, p + u * 11.5)
		_content_root.add_child(top)

func _build_boost_pads() -> void:
	# Place orange Hot Wheels booster pads before every 360 loop, before every jump ramp, and along straights!
	for le in loop_entries:
		var fi: int = maxi(4, int(le["loop_start_frame"]) - 7)
		var fr := frames[fi]
		_spawn_boost_pad(fr["pos"] + fr["up"] * 0.12, fr["fwd"], fr["up"], float(fr["s"]))
		var fi2: int = maxi(2, int(le["loop_start_frame"]) - 16)
		var fr2 := frames[fi2]
		_spawn_boost_pad(fr2["pos"] + fr2["up"] * 0.12, fr2["fwd"], fr2["up"], float(fr2["s"]))

	for je in jump_entries:
		var fi: int = maxi(4, int(je["frame_idx"]) - 6)
		var fr := frames[fi]
		_spawn_boost_pad(fr["pos"] + fr["up"] * 0.12, fr["fwd"], fr["up"], float(fr["s"]))

	for i in range(40, frames.size() - 80, 95):
		var fr := frames[i]
		if bool(fr["is_gap"]) or bool(fr["in_loop"]):
			continue
		var lat := 0.0 if ((i / 95) % 3 == 0) else (4.2 if ((i / 95) % 2 == 0) else -4.2)
		var pos: Vector3 = fr["pos"] + fr["right"] * lat + fr["up"] * 0.12
		_spawn_boost_pad(pos, fr["fwd"], fr["up"], float(fr["s"]))

func _spawn_boost_pad(pos: Vector3, fwd: Vector3, up: Vector3, s_val: float) -> void:
	var right := fwd.cross(up).normalized()
	var pad := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(5.6, 0.14, 14.0)
	pad.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.45, 0.06)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.52, 0.08)
	mat.emission_energy_multiplier = 3.4
	pad.material_override = mat
	pad.transform = Transform3D(Basis(right, up, -fwd), pos)
	_content_root.add_child(pad)
	boost_pads.append({"pos": pos, "fwd": fwd, "s": s_val})

func _build_boost_rings() -> void:
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.10, 0.96, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.10, 0.96, 1.0)
	ring_mat.emission_energy_multiplier = 4.2

	var tm := TorusMesh.new()
	tm.inner_radius = 4.6
	tm.outer_radius = 5.4
	tm.rings = 24
	tm.ring_segments = 12

	var gap_idx := 0
	var i := 0
	while i < frames.size():
		if bool(frames[i]["is_gap"]):
			var g_start := i
			while i < frames.size() and bool(frames[i]["is_gap"]):
				i += 1
			var g_end := i - 1
			for slot in [0.35, 0.68]:
				var fi := clampi(int(lerpf(float(g_start), float(g_end), slot)), g_start, g_end)
				var fr := frames[fi]
				var lat := 0.0 if slot < 0.5 else (3.6 if (gap_idx % 2 == 0) else -3.6)
				var rpos: Vector3 = fr["pos"] + fr["right"] * lat + Vector3.UP * 2.5
				var ring_root := Node3D.new()
				ring_root.transform = Transform3D(Basis(fr["right"], fr["up"], -fr["fwd"]), rpos)
				var mi := MeshInstance3D.new()
				mi.mesh = tm
				mi.rotation.x = PI * 0.5
				mi.material_override = ring_mat
				ring_root.add_child(mi)
				_content_root.add_child(ring_root)
				boost_rings.append({"pos": rpos, "s": float(fr["s"]), "mesh": ring_root, "collected": false})
			gap_idx += 1
		else:
			i += 1

func _build_start_and_finish_gates(cfg: Dictionary) -> void:
	var f_fin := get_frame_at_s(finish_s)
	var p: Vector3 = f_fin["pos"]
	var r: Vector3 = f_fin["right"]
	var u: Vector3 = f_fin["up"]
	var f: Vector3 = f_fin["fwd"]
	var basis := Basis(r, u, -f)

	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = Color(1.0, 0.88, 0.18)
	fin_mat.emission_enabled = true
	fin_mat.emission = Color(1.0, 0.82, 0.12)
	fin_mat.emission_energy_multiplier = 4.2

	for side in [-1.0, 1.0]:
		var pil := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 15.0, 1.4)
		pil.mesh = bm
		pil.material_override = fin_mat
		pil.transform = Transform3D(basis, p + r * ((ROAD_HALF_WIDTH + 1.0) * side) + u * 7.5)
		_content_root.add_child(pil)

	var banner := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(ROAD_HALF_WIDTH * 2.0 + 3.4, 2.2, 1.4)
	banner.mesh = bm2
	banner.material_override = fin_mat
	banner.transform = Transform3D(basis, p + u * 14.5)
	_content_root.add_child(banner)

func _build_clouds_and_mountains(cfg: Dictionary) -> void:
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = cfg["sky_hor"].lerp(Color(1.0, 0.92, 0.96), 0.45)
	cloud_mat.emission_enabled = true
	cloud_mat.emission = cfg["sky_mid"]
	cloud_mat.emission_energy_multiplier = 0.42
	cloud_mat.roughness = 0.95

	var mtn_mat := StandardMaterial3D.new()
	mtn_mat.albedo_color = cfg["mtn_col"]
	mtn_mat.roughness = 0.92

	var cloud_mesh := SphereMesh.new()
	cloud_mesh.radius = 28.0
	cloud_mesh.height = 14.0
	cloud_mesh.radial_segments = 10
	cloud_mesh.rings = 6

	var mtn_mesh := CylinderMesh.new()
	mtn_mesh.top_radius = 12.0
	mtn_mesh.bottom_radius = 145.0
	mtn_mesh.height = 240.0
	mtn_mesh.radial_segments = 7

	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"]) * 97 + track_id * 13
	for i in range(0, frames.size(), 95):
		var fr := frames[i]
		var p: Vector3 = fr["pos"]
		var r: Vector3 = fr["right"]
		for side in [-1.0, 1.0]:
			var cl := MeshInstance3D.new()
			cl.mesh = cloud_mesh
			cl.material_override = cloud_mat
			cl.position = p + r * (side * rng.randf_range(75.0, 210.0)) + Vector3(0.0, rng.randf_range(-65.0, 45.0), 0.0)
			cl.scale = Vector3(rng.randf_range(1.4, 3.2), rng.randf_range(0.6, 1.2), rng.randf_range(1.6, 3.6))
			_content_root.add_child(cl)

			if (i / 95) % 2 == 0:
				var mt := MeshInstance3D.new()
				mt.mesh = mtn_mesh
				mt.material_override = mtn_mat
				mt.position = p + r * (side * rng.randf_range(260.0, 520.0)) + Vector3(0.0, -165.0, 0.0)
				mt.scale = Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.8, 1.6), rng.randf_range(1.0, 1.8))
				_content_root.add_child(mt)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2) -> void:
	st.set_normal(n0); st.set_uv(uv_a); st.add_vertex(a)
	st.set_normal(n0); st.set_uv(uv_b); st.add_vertex(b)
	st.set_normal(n1); st.set_uv(uv_c); st.add_vertex(c)

	st.set_normal(n0); st.set_uv(uv_a); st.add_vertex(a)
	st.set_normal(n1); st.set_uv(uv_c); st.add_vertex(c)
	st.set_normal(n1); st.set_uv(uv_d); st.add_vertex(d)

func _add_col_quad(arr: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	arr.append(a); arr.append(b); arr.append(c)
	arr.append(a); arr.append(c); arr.append(d)

func _add_mesh_node(mesh: ArrayMesh, mat: Material, node_name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	_content_root.add_child(mi)

func _add_static_trimesh(tris: PackedVector3Array, node_name: String, friction_v: float, bounce_v: float, backface: bool) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = friction_v
	pm.bounce = bounce_v
	sb.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = backface
	shape.set_faces(tris)
	cs.shape = shape
	sb.add_child(cs)
	_content_root.add_child(sb)
