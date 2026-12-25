extends Node3D
class_name TrackBuilder

const TRACK_LENGTH: float = 15800.0
const FINISH_DECK_END: float = 16320.0
const ROAD_HALF_WIDTH: float = 11.0
const CAR_MAX_LATERAL: float = 9.55
const STEP_S: float = 6.0

const TRACK_NAMES := [
	"SUNSET SKYWAY",
	"HOT WHEELS MEGA LOOP",
	"NEON CANYON TWILIGHT",
]

# 7 elevated sky-drop decks calibrated for ~118-124s full race duration
const DECKS := [
	{"id": 0, "s_start": -40.0,    "s_end": 2160.0,  "y": 210.0, "ramp_start": 2102.0, "ramp_h": 8.5},
	{"id": 1, "s_start": 2150.0,   "s_end": 4320.0,  "y": 176.0, "ramp_start": 4262.0, "ramp_h": 8.5},
	{"id": 2, "s_start": 4310.0,   "s_end": 6480.0,  "y": 142.0, "ramp_start": 6422.0, "ramp_h": 8.5},
	{"id": 3, "s_start": 6470.0,   "s_end": 8640.0,  "y": 108.0, "ramp_start": 8582.0, "ramp_h": 8.5},
	{"id": 4, "s_start": 8630.0,   "s_end": 10800.0, "y": 74.0,  "ramp_start": 10742.0, "ramp_h": 8.5},
	{"id": 5, "s_start": 10790.0,  "s_end": 12960.0, "y": 40.0,  "ramp_start": 12902.0, "ramp_h": 8.5},
	{"id": 6, "s_start": 12950.0,  "s_end": 16320.0, "y": 12.0,  "ramp_start": 99999.0, "ramp_h": 0.0},
]

# Real drivable 360-degree helical Hot Wheels vertical loops on Track 1
const LOOPS := [
	{"deck_id": 0, "s_start": 340.0,  "radius": 24.0, "arc_len": 150.8, "helix_x": 26.0},
	{"deck_id": 2, "s_start": 4680.0, "radius": 24.0, "arc_len": 150.8, "helix_x": -26.0},
]

# Track 1 elevated split upper/lower express risk-reward bridges (clear of loops)
const SPLIT_BRIDGES := [
	{"deck_id": 0, "s_start": 860.0,  "s_end": 1480.0, "lat_min": 2.2,  "lat_max": 9.8,  "y_lift": 4.4},
	{"deck_id": 2, "s_start": 5180.0, "s_end": 5820.0, "lat_min": -9.8, "lat_max": -2.2, "y_lift": 4.4},
	{"deck_id": 4, "s_start": 9180.0, "s_end": 9820.0, "lat_min": 2.2,  "lat_max": 9.8,  "y_lift": 4.4},
]

var track_id: int = 0
var reverse_mode: bool = false

var boost_pads: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var diamonds: Array[Dictionary] = []
var _diamond_time: float = 0.0
var _content_root: Node3D

func _ready() -> void:
	build_track(0, false)

func get_track_name() -> String:
	var base: String = TRACK_NAMES[clampi(track_id, 0, TRACK_NAMES.size() - 1)]
	return base + (" (REV)" if reverse_mode else "")

func build_track(p_track_id: int, p_reverse: bool) -> void:
	track_id = clampi(p_track_id, 0, 2)
	reverse_mode = p_reverse

	if _content_root != null and is_instance_valid(_content_root):
		remove_child(_content_root)
		_content_root.queue_free()

	boost_pads.clear()
	boost_rings.clear()
	diamonds.clear()
	_diamond_time = 0.0

	_content_root = Node3D.new()
	add_child(_content_root)

	_build_environment()
	_build_all_decks()
	if track_id == 1:
		_build_drivable_loops()
		_build_split_bridges()
	elif track_id == 2:
		_build_canyon_tunnels()
	_build_boost_pads()
	_build_guardrail_posts()
	_build_boost_rings()
	_build_banked_ramps()
	_build_diamonds()
	_build_finish_portal()
	_build_clouds_and_mountains()

func _process(dt: float) -> void:
	_diamond_time += dt
	for i in range(diamonds.size()):
		var d := diamonds[i]
		if d["collected"]:
			continue
		var mi: MeshInstance3D = d["mesh"]
		if is_instance_valid(mi):
			mi.rotation.y = _diamond_time * 2.4 + float(i) * 0.45
			mi.position.y = float(d["base_y"]) + sin(_diamond_time * 3.0 + float(i) * 0.6) * 0.25

func reset_collectibles() -> void:
	for d in diamonds:
		d["collected"] = false
		var mi: MeshInstance3D = d["mesh"]
		if is_instance_valid(mi):
			mi.visible = true
	for ring in boost_rings:
		ring["collected"] = false
		var rm: Node3D = ring["mesh"]
		if is_instance_valid(rm):
			rm.visible = true

func get_loop_at_s(s: float) -> Dictionary:
	if track_id != 1:
		return {"in_loop": false}
	for i in range(LOOPS.size()):
		var lp: Dictionary = LOOPS[i]
		var s0: float = float(lp["s_start"])
		var alen: float = float(lp["arc_len"])
		if s >= s0 and s <= s0 + alen:
			return {"in_loop": true, "idx": i, "loop": lp}
	return {"in_loop": false}

func get_loop_z_offset(s: float) -> float:
	if track_id != 1:
		return 0.0
	var off := 0.0
	for lp in LOOPS:
		var s0: float = float(lp["s_start"])
		var alen: float = float(lp["arc_len"])
		if s >= s0 + alen:
			off += alen
		elif s > s0:
			off += (s - s0)
	return off

func get_track_z(s: float) -> float:
	return -(s - get_loop_z_offset(s))

func _base_curve_x(s: float) -> float:
	var u := (TRACK_LENGTH - s) if reverse_mode else s
	var flip := -1.0 if reverse_mode else 1.0
	if track_id == 1:
		# Flatten curvature near loop zones so entry & exit align strictly along -Z
		var raw := flip * (sin(u * 0.0022 + 0.4) * 62.0 + cos(u * 0.0048) * 22.0)
		for lp in LOOPS:
			var s0: float = float(lp["s_start"])
			var s1: float = s0 + float(lp["arc_len"])
			if s >= s0 - 90.0 and s <= s1 + 90.0:
				var d := 0.0
				if s < s0:
					d = (s0 - s) / 90.0
				elif s > s1:
					d = (s - s1) / 90.0
				var blend := d * d * (3.0 - 2.0 * d)
				raw *= blend
		return raw
	elif track_id == 2:
		return flip * (sin(u * 0.0031) * 64.0 + sin(u * 0.0068 + 0.8) * 30.0)
	return flip * (sin(u * 0.0020) * 58.0 + sin(u * 0.0046 + 1.1) * 24.0)

func get_center_x(s: float) -> float:
	var x := _base_curve_x(s)
	if track_id == 1:
		var flip := -1.0 if reverse_mode else 1.0
		for lp in LOOPS:
			var s0: float = float(lp["s_start"])
			var alen: float = float(lp["arc_len"])
			var hx: float = float(lp["helix_x"]) * flip
			if s >= s0 + alen:
				x += hx
			elif s > s0:
				var t := clampf((s - s0) / alen, 0.0, 1.0)
				x += hx * (t * t * (3.0 - 2.0 * t))
	return x

func get_center_dx_ds(s: float) -> float:
	var eps := 0.5
	return (get_center_x(s + eps) - get_center_x(s - eps)) / (2.0 * eps)

func sample_loop(s: float, lateral: float) -> Dictionary:
	var info := get_loop_at_s(s)
	if not bool(info["in_loop"]):
		return {"in_loop": false}
	var lp: Dictionary = info["loop"]
	var deck: Dictionary = DECKS[int(lp["deck_id"])]
	var s0: float = float(lp["s_start"])
	var alen: float = float(lp["arc_len"])
	var R: float = float(lp["radius"])
	var flip := -1.0 if reverse_mode else 1.0
	var hx: float = float(lp["helix_x"]) * flip
	var base_y: float = float(deck["y"])

	var frac := clampf((s - s0) / alen, 0.0, 1.0)
	var theta := frac * TAU

	var x0 := get_center_x(s0)
	var z0 := get_track_z(s0)
	var smooth := frac * frac * (3.0 - 2.0 * frac)
	var d_smooth := 6.0 * frac * (1.0 - frac) / alen

	var cx := x0 + hx * smooth
	var cy := base_y + R * (1.0 - cos(theta))
	var cz := z0 - R * sin(theta)

	var dtheta_ds := TAU / alen
	var fwd := Vector3(hx * d_smooth, R * sin(theta) * dtheta_ds, -R * cos(theta) * dtheta_ds).normalized()
	var up := Vector3(0.0, cos(theta), sin(theta)).normalized()
	var right := fwd.cross(up).normalized()
	# Re-orthogonalize up to ensure exact orthonormal Basis
	up = right.cross(fwd).normalized()

	var center_pos := Vector3(cx, cy, cz)
	var pos := center_pos + right * lateral
	var loop_center := Vector3(cx, base_y + R, z0)
	return {
		"in_loop": true,
		"deck_id": int(lp["deck_id"]),
		"theta": theta,
		"frac": frac,
		"pos": pos,
		"center_pos": center_pos,
		"loop_center": loop_center,
		"radius": R,
		"forward": fwd,
		"up": up,
		"right": right,
		"basis": Basis(right, up, -fwd),
	}

func get_deck_y(deck: Dictionary, s: float) -> float:
	var base_y: float = float(deck["y"])
	var rs: float = float(deck["ramp_start"])
	var se: float = float(deck["s_end"])
	var rh: float = float(deck["ramp_h"])
	if rh > 0.0 and s > rs:
		var t := clampf((s - rs) / maxf(1.0, se - rs), 0.0, 1.0)
		return base_y + rh * (t * t * (1.35 - 0.35 * t))
	return base_y

func get_deck_slope(deck: Dictionary, s: float) -> float:
	var eps := 0.5
	var y1 := get_deck_y(deck, minf(float(deck["s_end"]), s + eps))
	var y0 := get_deck_y(deck, maxf(float(deck["s_start"]), s - eps))
	return (y1 - y0) / maxf(0.1, minf(float(deck["s_end"]), s + eps) - maxf(float(deck["s_start"]), s - eps))

func _sample_split_bridge(s: float, lateral: float, y_hint: float) -> Dictionary:
	if track_id != 1:
		return {"hit": false}
	for b in SPLIT_BRIDGES:
		var bs0: float = float(b["s_start"])
		var bs1: float = float(b["s_end"])
		var lmin: float = float(b["lat_min"])
		var lmax: float = float(b["lat_max"])
		if reverse_mode:
			var tmp := -lmax
			lmax = -lmin
			lmin = tmp
		if s >= bs0 and s <= bs1 and lateral >= lmin and lateral <= lmax:
			var deck: Dictionary = DECKS[int(b["deck_id"])]
			var base_y: float = float(deck["y"])
			var lift: float = float(b["y_lift"])
			var ramp_len := 72.0
			var by := base_y + lift
			var slope := 0.0
			if s < bs0 + ramp_len:
				var t := clampf((s - bs0) / ramp_len, 0.0, 1.0)
				by = base_y + lift * (t * t * (3.0 - 2.0 * t))
				slope = (lift / ramp_len) * (6.0 * t * (1.0 - t))
			elif s > bs1 - ramp_len:
				var t := clampf((bs1 - s) / ramp_len, 0.0, 1.0)
				by = base_y + lift * (t * t * (3.0 - 2.0 * t))
				slope = -(lift / ramp_len) * (6.0 * t * (1.0 - t))
			if by <= y_hint + 2.4:
				return {"hit": true, "deck_id": int(b["deck_id"]), "y": by, "slope": slope}
	return {"hit": false}

func sample_deck(s: float, y_hint: float, lateral_hint: float = 0.0) -> Dictionary:
	var best_deck_idx := -1
	var best_y := -99999.0
	var best_slope := 0.0
	var on_ramp := false

	for i in range(DECKS.size()):
		var d: Dictionary = DECKS[i]
		if s >= float(d["s_start"]) and s <= float(d["s_end"]):
			var dy := get_deck_y(d, s)
			if dy <= y_hint + 3.2 and dy > best_y:
				best_y = dy
				best_deck_idx = i
				best_slope = get_deck_slope(d, s)
				on_ramp = float(d["ramp_h"]) > 0.0 and s >= float(d["ramp_start"]) - 2.0

	var sb := _sample_split_bridge(s, lateral_hint, y_hint)
	if bool(sb.get("hit", false)) and float(sb["y"]) > best_y:
		best_y = float(sb["y"])
		best_deck_idx = int(sb["deck_id"])
		best_slope = float(sb["slope"])

	var cx := get_center_x(s)
	var cz := get_track_z(s)
	var dx := get_center_dx_ds(s)
	var fwd := Vector3(dx, best_slope if best_deck_idx != -1 else 0.0, -1.0).normalized()
	var right := Vector3(1.0, 0.0, dx).normalized()
	var normal := right.cross(fwd).normalized()
	if normal.y < 0.0:
		normal = -normal
	return {
		"has_deck": best_deck_idx != -1,
		"deck_id": best_deck_idx,
		"y": best_y,
		"slope": best_slope,
		"on_ramp": on_ramp,
		"center_x": cx,
		"pos": Vector3(cx, best_y if best_deck_idx != -1 else y_hint, cz),
		"forward": fwd,
		"right": right,
		"normal": normal,
		"yaw": atan2(-dx, 1.0),
	}

func project_world(x: float, z: float, y_hint: float, s_hint: float = -1.0) -> Dictionary:
	var s := -z
	if track_id == 1:
		# Account for loop z-offset using s_hint when available
		var z_off := get_loop_z_offset(s_hint) if s_hint >= 0.0 else 0.0
		s = -z + z_off
	for _i in range(6):
		var cx := get_center_x(s)
		var cz := get_track_z(s)
		var dx := get_center_dx_ds(s)
		var tx := dx
		var tz := -1.0
		var denom := tx * tx + tz * tz
		s += ((x - cx) * tx + (z - cz) * tz) / maxf(0.001, denom)
	var cx2 := get_center_x(s)
	var cz2 := get_track_z(s)
	var dx2 := get_center_dx_ds(s)
	var right := Vector3(1.0, 0.0, dx2).normalized()
	var lateral := (x - cx2) * right.x + (z - cz2) * right.z
	var sample := sample_deck(s, y_hint, lateral)
	sample["s"] = s
	sample["lateral"] = lateral
	sample["track_yaw"] = atan2(-dx2, 1.0)
	return sample

func world_pos_on_track(s: float, lateral: float, y_val: float) -> Vector3:
	var cx := get_center_x(s)
	var cz := get_track_z(s)
	var dx := get_center_dx_ds(s)
	var right := Vector3(1.0, 0.0, dx).normalized()
	return Vector3(cx, y_val, cz) + right * lateral

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()

	if track_id == 1:
		sky_mat.sky_top_color = Color(0.04, 0.14, 0.40)
		sky_mat.sky_horizon_color = Color(0.98, 0.50, 0.24)
		sky_mat.ground_bottom_color = Color(0.07, 0.07, 0.22)
		sky_mat.ground_horizon_color = Color(0.96, 0.44, 0.22)
	elif track_id == 2:
		sky_mat.sky_top_color = Color(0.02, 0.02, 0.14)
		sky_mat.sky_horizon_color = Color(0.78, 0.26, 0.58)
		sky_mat.ground_bottom_color = Color(0.05, 0.02, 0.12)
		sky_mat.ground_horizon_color = Color(0.68, 0.24, 0.42)
	else:
		# Concept-video rich deep blue-violet to glowing coral-sunset horizon
		sky_mat.sky_top_color = Color(0.04, 0.06, 0.26)
		sky_mat.sky_horizon_color = Color(0.98, 0.38, 0.48)
		sky_mat.ground_bottom_color = Color(0.08, 0.05, 0.20)
		sky_mat.ground_horizon_color = Color(0.92, 0.42, 0.36)

	sky_mat.sky_curve = 0.20
	sky_mat.ground_curve = 0.18
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.06

	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.72
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.88, 0.48, 0.34) if track_id == 1 else (Color(0.58, 0.26, 0.56) if track_id == 2 else Color(0.82, 0.38, 0.56))
	env.fog_light_energy = 0.92
	env.fog_density = 0.0012
	env.fog_depth_begin = 150.0
	env.fog_depth_end = 1120.0
	env.fog_sky_affect = 0.32

	world_env.environment = env
	_content_root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.70) if track_id == 1 else (Color(0.96, 0.70, 0.88) if track_id == 2 else Color(1.0, 0.80, 0.62))
	sun.light_energy = 1.55
	sun.rotation_degrees = Vector3(-20.0, -28.0, 0.0)
	sun.shadow_enabled = false
	_content_root.add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.28, 0.82, 1.0)
	rim.light_energy = 0.60
	rim.rotation_degrees = Vector3(-32.0, 145.0, 0.0)
	_content_root.add_child(rim)

func _make_road_materials() -> Dictionary:
	var road_mat := StandardMaterial3D.new()
	var tex_alb: Texture2D = load("res://assets/textures/asphalt_albedo.jpg")
	var tex_nrm: Texture2D = load("res://assets/textures/asphalt_normal.jpg")
	var tex_rgh: Texture2D = load("res://assets/textures/asphalt_roughness.jpg")
	if track_id == 1:
		# Glossy Hot Wheels vibrant orange stunt track!
		road_mat.albedo_color = Color(0.98, 0.42, 0.06)
		road_mat.roughness = 0.16
		road_mat.metallic = 0.18
		road_mat.clearcoat_enabled = true
		road_mat.clearcoat = 0.85
		road_mat.clearcoat_roughness = 0.10
	elif track_id == 2:
		# Dark glossy wet indigo-black reflective asphalt
		road_mat.albedo_color = Color(0.11, 0.13, 0.24)
		road_mat.roughness = 0.08
		road_mat.metallic = 0.46
		road_mat.clearcoat_enabled = true
		road_mat.clearcoat = 0.96
		road_mat.clearcoat_roughness = 0.06
	else:
		# Concept-target dark glossy reflective wet sunset asphalt!
		road_mat.albedo_color = Color(0.14, 0.15, 0.24)
		road_mat.roughness = 0.09
		road_mat.metallic = 0.44
		road_mat.clearcoat_enabled = true
		road_mat.clearcoat = 0.96
		road_mat.clearcoat_roughness = 0.06
	if tex_alb != null:
		road_mat.albedo_texture = tex_alb
	if tex_nrm != null:
		road_mat.normal_enabled = true
		road_mat.normal_texture = tex_nrm
		road_mat.normal_scale = 0.28
	if tex_rgh != null and track_id == 1:
		road_mat.roughness_texture = tex_rgh

	var left_neon := StandardMaterial3D.new()
	var right_neon := StandardMaterial3D.new()
	var left_sheen := StandardMaterial3D.new()
	var right_sheen := StandardMaterial3D.new()
	var l_col: Color
	var r_col: Color
	if track_id == 1:
		l_col = Color(1.0, 0.86, 0.10)
		r_col = Color(0.06, 0.92, 1.0)
	elif track_id == 2:
		l_col = Color(0.08, 0.98, 0.58)
		r_col = Color(1.0, 0.46, 0.10)
	else:
		l_col = Color(0.06, 0.92, 1.0)
		r_col = Color(1.0, 0.20, 0.82)

	left_neon.albedo_color = l_col; left_neon.emission_enabled = true; left_neon.emission = l_col; left_neon.emission_energy_multiplier = 2.6
	right_neon.albedo_color = r_col; right_neon.emission_enabled = true; right_neon.emission = r_col; right_neon.emission_energy_multiplier = 2.6

	# Wet-asphalt glowing neon reflection sheen bands along inner road edges
	left_sheen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	left_sheen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	left_sheen.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	left_sheen.albedo_color = Color(l_col.r, l_col.g, l_col.b, 0.26)
	left_sheen.cull_mode = BaseMaterial3D.CULL_DISABLED

	right_sheen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	right_sheen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	right_sheen.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	right_sheen.albedo_color = Color(r_col.r, r_col.g, r_col.b, 0.26)
	right_sheen.cull_mode = BaseMaterial3D.CULL_DISABLED

	return {
		"road": road_mat,
		"left_neon": left_neon,
		"right_neon": right_neon,
		"left_sheen": left_sheen,
		"right_sheen": right_sheen,
	}

func _build_all_decks() -> void:
	var mats := _make_road_materials()
	var road_mat: Material = mats["road"]
	var left_neon: Material = mats["left_neon"]
	var right_neon: Material = mats["right_neon"]
	var left_sheen: Material = mats["left_sheen"]
	var right_sheen: Material = mats["right_sheen"]

	var underside_mat := StandardMaterial3D.new()
	underside_mat.albedo_color = Color(0.10, 0.20, 0.42) if track_id == 1 else Color(0.08, 0.10, 0.18)
	underside_mat.metallic = 0.68
	underside_mat.roughness = 0.38
	underside_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rail_metal_mat := StandardMaterial3D.new()
	rail_metal_mat.albedo_color = Color(0.14, 0.32, 0.68) if track_id == 1 else Color(0.28, 0.32, 0.44)
	rail_metal_mat.metallic = 0.80
	rail_metal_mat.roughness = 0.22

	var white_dash := StandardMaterial3D.new()
	white_dash.albedo_color = Color(1.0, 0.96, 0.82) if track_id == 1 else Color(0.95, 0.98, 1.0)
	white_dash.emission_enabled = true
	white_dash.emission = white_dash.albedo_color * 0.92
	white_dash.emission_energy_multiplier = 1.5
	white_dash.cull_mode = BaseMaterial3D.CULL_DISABLED

	var chevron_mat := StandardMaterial3D.new()
	chevron_mat.albedo_color = Color(1.0, 0.82, 0.15)
	chevron_mat.emission_enabled = true
	chevron_mat.emission = Color(1.0, 0.72, 0.08)
	chevron_mat.emission_energy_multiplier = 2.4

	for deck in DECKS:
		var s0: float = float(deck["s_start"])
		var s1: float = float(deck["s_end"])
		var rs: float = float(deck["ramp_start"])
		var st_road := SurfaceTool.new()
		var st_under := SurfaceTool.new()
		var st_rail_l := SurfaceTool.new()
		var st_rail_r := SurfaceTool.new()
		var st_neon_l := SurfaceTool.new()
		var st_neon_r := SurfaceTool.new()
		var st_sheen_l := SurfaceTool.new()
		var st_sheen_r := SurfaceTool.new()
		var st_dash := SurfaceTool.new()

		st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_under.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_rail_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_rail_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_neon_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_neon_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_sheen_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_sheen_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_dash.begin(Mesh.PRIMITIVE_TRIANGLES)

		var steps := int(ceil((s1 - s0) / STEP_S))
		for i in range(steps):
			var sa := s0 + float(i) * STEP_S
			var sb := minf(s1, sa + STEP_S)
			var mid_s := (sa + sb) * 0.5
			if bool(get_loop_at_s(mid_s)["in_loop"]):
				continue
			var ya := get_deck_y(deck, sa)
			var yb := get_deck_y(deck, sb)

			var l0 := world_pos_on_track(sa, -ROAD_HALF_WIDTH, ya)
			var r0 := world_pos_on_track(sa, ROAD_HALF_WIDTH, ya)
			var l1 := world_pos_on_track(sb, -ROAD_HALF_WIDTH, yb)
			var r1 := world_pos_on_track(sb, ROAD_HALF_WIDTH, yb)

			var va := sa * 0.14
			var vb := sb * 0.14
			_add_quad_uv(st_road, l0, r0, r1, l1, Vector2(0, va), Vector2(2.5, va), Vector2(2.5, vb), Vector2(0, vb))

			# Reflective neon edge sheen bands on the glossy wet asphalt
			var sl0 := world_pos_on_track(sa, -10.4, ya + 0.03)
			var sl1 := world_pos_on_track(sa, -7.8, ya + 0.03)
			var sl2 := world_pos_on_track(sb, -7.8, yb + 0.03)
			var sl3 := world_pos_on_track(sb, -10.4, yb + 0.03)
			_add_quad(st_sheen_l, sl0, sl1, sl2, sl3)

			var sr0 := world_pos_on_track(sa, 7.8, ya + 0.03)
			var sr1 := world_pos_on_track(sa, 10.4, ya + 0.03)
			var sr2 := world_pos_on_track(sb, 10.4, yb + 0.03)
			var sr3 := world_pos_on_track(sb, 7.8, yb + 0.03)
			_add_quad(st_sheen_r, sr0, sr1, sr2, sr3)

			var drop := Vector3(0, -2.4, 0)
			_add_quad(st_under, r0 + drop, l0 + drop, l1 + drop, r1 + drop)
			_add_quad(st_under, l0 + drop, l0, l1, l1 + drop)
			_add_quad(st_under, r0, r0 + drop, r1 + drop, r1)

			var beam_lo := Vector3(0, 0.62, 0)
			var beam_hi := Vector3(0, 1.16, 0)
			var rl_in0 := world_pos_on_track(sa, -10.55, ya)
			var rl_in1 := world_pos_on_track(sb, -10.55, yb)
			var rl_out0 := world_pos_on_track(sa, -11.25, ya)
			var rl_out1 := world_pos_on_track(sb, -11.25, yb)
			_add_quad(st_rail_l, rl_in0 + beam_lo, rl_in0 + beam_hi, rl_in1 + beam_hi, rl_in1 + beam_lo)
			_add_quad(st_rail_l, rl_out0 + beam_hi, rl_out0 + beam_lo, rl_out1 + beam_lo, rl_out1 + beam_hi)
			_add_quad(st_rail_l, rl_in0 + beam_hi, rl_out0 + beam_hi, rl_out1 + beam_hi, rl_in1 + beam_hi)
			_add_quad(st_rail_l, rl_out0 + beam_lo, rl_in0 + beam_lo, rl_in1 + beam_lo, rl_out1 + beam_lo)

			var rr_in0 := world_pos_on_track(sa, 10.55, ya)
			var rr_in1 := world_pos_on_track(sb, 10.55, yb)
			var rr_out0 := world_pos_on_track(sa, 11.25, ya)
			var rr_out1 := world_pos_on_track(sb, 11.25, yb)
			_add_quad(st_rail_r, rr_in0 + beam_hi, rr_in0 + beam_lo, rr_in1 + beam_lo, rr_in1 + beam_hi)
			_add_quad(st_rail_r, rr_out0 + beam_lo, rr_out0 + beam_hi, rr_out1 + beam_hi, rr_out1 + beam_lo)
			_add_quad(st_rail_r, rr_out0 + beam_hi, rr_in0 + beam_hi, rr_in1 + beam_hi, rr_out1 + beam_hi)
			_add_quad(st_rail_r, rr_in0 + beam_lo, rr_out0 + beam_lo, rr_out1 + beam_lo, rr_in1 + beam_lo)

			var nh := Vector3(0, 0.12, 0)
			var nl_top_a := world_pos_on_track(sa, -10.50, ya + 1.16)
			var nl_top_b := world_pos_on_track(sb, -10.50, yb + 1.16)
			var nl_mid_a := world_pos_on_track(sa, -10.50, ya + 0.78)
			var nl_mid_b := world_pos_on_track(sb, -10.50, yb + 0.78)
			_add_quad(st_neon_l, nl_top_a, nl_top_a + nh, nl_top_b + nh, nl_top_b)
			_add_quad(st_neon_l, nl_mid_a, nl_mid_a + nh, nl_mid_b + nh, nl_mid_b)

			var nr_top_a := world_pos_on_track(sa, 10.50, ya + 1.16)
			var nr_top_b := world_pos_on_track(sb, 10.50, yb + 1.16)
			var nr_mid_a := world_pos_on_track(sa, 10.50, ya + 0.78)
			var nr_mid_b := world_pos_on_track(sb, 10.50, yb + 0.78)
			_add_quad(st_neon_r, nr_top_a + nh, nr_top_a, nr_top_b, nr_top_b + nh)
			_add_quad(st_neon_r, nr_mid_a + nh, nr_mid_a, nr_mid_b, nr_mid_b + nh)

			if i % 2 == 0:
				for lane_x in [-3.6, 3.6]:
					var dl0 := world_pos_on_track(sa, lane_x - 0.14, ya + 0.04)
					var dr0 := world_pos_on_track(sa, lane_x + 0.14, ya + 0.04)
					var dl1 := world_pos_on_track(sb, lane_x - 0.14, yb + 0.04)
					var dr1 := world_pos_on_track(sb, lane_x + 0.14, yb + 0.04)
					_add_quad(st_dash, dl0, dl1, dr1, dr0)

		_commit_mesh(st_road, road_mat)
		_commit_mesh(st_under, underside_mat)
		_commit_mesh(st_rail_l, rail_metal_mat)
		_commit_mesh(st_rail_r, rail_metal_mat)
		_commit_mesh(st_neon_l, left_neon)
		_commit_mesh(st_neon_r, right_neon)
		_commit_mesh(st_sheen_l, left_sheen)
		_commit_mesh(st_sheen_r, right_sheen)
		_commit_mesh(st_dash, white_dash)

		var arch_s := maxf(55.0, s0 + 75.0)
		var arch_limit := minf(rs - 55.0, s1 - 75.0)
		var arch_step := 115.0 if track_id != 2 else 100.0
		while arch_s < arch_limit:
			if not bool(get_loop_at_s(arch_s)["in_loop"]) and not bool(get_loop_at_s(arch_s + 30.0)["in_loop"]) and not bool(get_loop_at_s(arch_s - 30.0)["in_loop"]):
				var ay := get_deck_y(deck, arch_s)
				_build_neon_arch(arch_s, ay, left_neon, right_neon, rail_metal_mat)
			arch_s += arch_step

		if float(deck["ramp_h"]) > 0.0:
			var cs := rs + 8.0
			while cs < s1 - 4.0:
				var cy := get_deck_y(deck, cs)
				var sl := get_deck_slope(deck, cs)
				_build_chevron(cs, cy + 0.08, sl, chevron_mat)
				cs += 12.0

func _build_drivable_loops() -> void:
	# Build true 3D helical orange Hot Wheels vertical loops (cars drive INSIDE & UPSIDE-DOWN!)
	var mats := _make_road_materials()
	var loop_road_mat: StandardMaterial3D = mats["road"].duplicate()
	loop_road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	loop_road_mat.emission_enabled = true
	loop_road_mat.emission = Color(0.95, 0.36, 0.04)
	loop_road_mat.emission_energy_multiplier = 0.28

	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.10, 0.24, 0.54)
	outer_mat.metallic = 0.72
	outer_mat.roughness = 0.32
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var left_neon: Material = mats["left_neon"]
	var right_neon: Material = mats["right_neon"]
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(1.0, 0.96, 0.78)
	dash_mat.emission_enabled = true; dash_mat.emission = Color(1.0, 0.92, 0.65); dash_mat.emission_energy_multiplier = 1.8
	dash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for lp in LOOPS:
		var s0: float = float(lp["s_start"])
		var alen: float = float(lp["arc_len"])
		var st_road := SurfaceTool.new()
		var st_outer := SurfaceTool.new()
		var st_nl := SurfaceTool.new()
		var st_nr := SurfaceTool.new()
		var st_dash := SurfaceTool.new()
		st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_outer.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_nl.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_nr.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_dash.begin(Mesh.PRIMITIVE_TRIANGLES)

		var segs := 64
		for i in range(segs):
			var sa := s0 + (float(i) / float(segs)) * alen
			var sb := s0 + (float(i + 1) / float(segs)) * alen
			var fa := sample_loop(sa, 0.0)
			var fb := sample_loop(sb, 0.0)
			var ca: Vector3 = fa["center_pos"]; var ra: Vector3 = fa["right"]; var ua: Vector3 = fa["up"]
			var cb: Vector3 = fb["center_pos"]; var rb: Vector3 = fb["right"]; var ub: Vector3 = fb["up"]

			var l0 := ca - ra * ROAD_HALF_WIDTH
			var r0 := ca + ra * ROAD_HALF_WIDTH
			var l1 := cb - rb * ROAD_HALF_WIDTH
			var r1 := cb + rb * ROAD_HALF_WIDTH
			_add_quad_uv(st_road, l0, r0, r1, l1, Vector2(0, float(i) * 0.4), Vector2(2.5, float(i) * 0.4), Vector2(2.5, float(i + 1) * 0.4), Vector2(0, float(i + 1) * 0.4))

			# Thick structural outer shell behind the loop track
			var ol0 := l0 - ua * 1.4
			var or0 := r0 - ua * 1.4
			var ol1 := l1 - ub * 1.4
			var or1 := r1 - ub * 1.4
			_add_quad(st_outer, or0, ol0, ol1, or1)
			_add_quad(st_outer, ol0, l0, l1, ol1)
			_add_quad(st_outer, r0, or0, or1, r1)

			# Raised glowing neon guardrails along both sides of the 360 loop
			var nl0 := ca - ra * 10.6 + ua * 0.95
			var nl1 := cb - rb * 10.6 + ub * 0.95
			_add_quad(st_nl, nl0 - ua * 0.35, nl0, nl1, nl1 - ub * 0.35)

			var nr0 := ca + ra * 10.6 + ua * 0.95
			var nr1 := cb + rb * 10.6 + ub * 0.95
			_add_quad(st_nr, nr0, nr0 - ua * 0.35, nr1 - ub * 0.35, nr1)

			# Center speed dashes along the inner loop surface
			if i % 2 == 0:
				var d0 := ca - ra * 0.32 + ua * 0.06
				var d1 := ca + ra * 0.32 + ua * 0.06
				var d2 := cb + rb * 0.32 + ub * 0.06
				var d3 := cb - rb * 0.32 + ub * 0.06
				_add_quad(st_dash, d0, d1, d2, d3)

		_commit_mesh(st_road, loop_road_mat)
		_commit_mesh(st_outer, outer_mat)
		_commit_mesh(st_nl, left_neon)
		_commit_mesh(st_nr, right_neon)
		_commit_mesh(st_dash, dash_mat)

func _build_split_bridges() -> void:
	var upper_mat := StandardMaterial3D.new()
	upper_mat.albedo_color = Color(1.0, 0.56, 0.08)
	upper_mat.emission_enabled = true
	upper_mat.emission = Color(0.95, 0.36, 0.04)
	upper_mat.emission_energy_multiplier = 0.45
	upper_mat.roughness = 0.22

	var edge_mat := StandardMaterial3D.new()
	edge_mat.albedo_color = Color(1.0, 0.92, 0.15)
	edge_mat.emission_enabled = true
	edge_mat.emission = Color(1.0, 0.85, 0.10)
	edge_mat.emission_energy_multiplier = 2.4

	for b in SPLIT_BRIDGES:
		var bs0: float = float(b["s_start"])
		var bs1: float = float(b["s_end"])
		var lmin: float = float(b["lat_min"])
		var lmax: float = float(b["lat_max"])
		if reverse_mode:
			var tmp := -lmax
			lmax = -lmin
			lmin = tmp
		var st := SurfaceTool.new()
		var st_edge := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_edge.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := int(ceil((bs1 - bs0) / 8.0))
		for i in range(steps):
			var sa := bs0 + float(i) * 8.0
			var sb := minf(bs1, sa + 8.0)
			var mid_lat := (lmin + lmax) * 0.5
			var ha := _sample_split_bridge(sa, mid_lat, 999.0)
			var hb := _sample_split_bridge(sb, mid_lat, 999.0)
			var ya: float = float(ha.get("y", 200.0))
			var yb: float = float(hb.get("y", 200.0))
			var p0 := world_pos_on_track(sa, lmin, ya)
			var p1 := world_pos_on_track(sa, lmax, ya)
			var p2 := world_pos_on_track(sb, lmax, yb)
			var p3 := world_pos_on_track(sb, lmin, yb)
			_add_quad(st, p0, p1, p2, p3)
			var h := Vector3(0, 0.35, 0)
			_add_quad(st_edge, p0, p0 + h, p3 + h, p3)
			_add_quad(st_edge, p1 + h, p1, p2, p2 + h)
		_commit_mesh(st, upper_mat)
		_commit_mesh(st_edge, edge_mat)

func _build_canyon_tunnels() -> void:
	var rib_a := StandardMaterial3D.new()
	rib_a.albedo_color = Color(0.10, 0.98, 0.62)
	rib_a.emission_enabled = true; rib_a.emission = Color(0.05, 0.95, 0.55); rib_a.emission_energy_multiplier = 2.6
	var rib_b := StandardMaterial3D.new()
	rib_b.albedo_color = Color(1.0, 0.52, 0.12)
	rib_b.emission_enabled = true; rib_b.emission = Color(1.0, 0.44, 0.08); rib_b.emission_energy_multiplier = 2.6
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.18, 0.18, 0.28)
	metal.metallic = 0.8

	var ranges := [[240.0, 620.0], [2500.0, 2940.0], [9000.0, 9450.0]]
	for rg in ranges:
		var s_cur: float = float(rg[0])
		while s_cur < float(rg[1]):
			var sample := sample_deck(s_cur, 280.0)
			if bool(sample["has_deck"]):
				_build_neon_arch(s_cur, float(sample["y"]), rib_a, rib_b, metal)
			s_cur += 28.0

func _build_neon_arch(s: float, y: float, outer_neon: Material, inner_neon: Material, metal_mat: Material) -> void:
	# Concept-target double-ring glowing portal arch (outer cyan + inner magenta/amber!)
	var root := Node3D.new()
	var cx := get_center_x(s)
	var cz := get_track_z(s)
	var dx := get_center_dx_ds(s)
	root.position = Vector3(cx, y, cz)
	root.rotation.y = atan2(-dx, 1.0)

	var arch_h := 15.0
	var arch_x := ROAD_HALF_WIDTH + 0.5
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.55, arch_h, 0.65)
		post.mesh = pm
		post.material_override = metal_mat
		post.position = Vector3(side * arch_x, arch_h * 0.5, 0)
		root.add_child(post)

		var outer_glow := MeshInstance3D.new()
		var ogm := BoxMesh.new()
		ogm.size = Vector3(0.24, arch_h, 0.28)
		outer_glow.mesh = ogm
		outer_glow.material_override = outer_neon
		outer_glow.position = Vector3(side * (arch_x - 0.36), arch_h * 0.5, 0)
		root.add_child(outer_glow)

		var inner_glow := MeshInstance3D.new()
		var igm := BoxMesh.new()
		igm.size = Vector3(0.20, arch_h - 1.2, 0.24)
		inner_glow.mesh = igm
		inner_glow.material_override = inner_neon
		inner_glow.position = Vector3(side * (arch_x - 0.82), (arch_h - 1.2) * 0.5, 0)
		root.add_child(inner_glow)

	var top_bar := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(arch_x * 2.0 + 0.6, 0.55, 0.65)
	top_bar.mesh = tbm
	top_bar.material_override = metal_mat
	top_bar.position = Vector3(0, arch_h, 0)
	root.add_child(top_bar)

	var top_outer := MeshInstance3D.new()
	var tom := BoxMesh.new()
	tom.size = Vector3(arch_x * 2.0 - 0.2, 0.28, 0.30)
	top_outer.mesh = tom
	top_outer.material_override = outer_neon
	top_outer.position = Vector3(0, arch_h - 0.34, 0)
	root.add_child(top_outer)

	var top_inner := MeshInstance3D.new()
	var tim := BoxMesh.new()
	tim.size = Vector3(arch_x * 2.0 - 1.4, 0.24, 0.26)
	top_inner.mesh = tim
	top_inner.material_override = inner_neon
	top_inner.position = Vector3(0, arch_h - 0.92, 0)
	root.add_child(top_inner)

	_content_root.add_child(root)

func _build_chevron(s: float, y: float, slope: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(7.5, 0.08, 1.4)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3(get_center_x(s), y, get_track_z(s))
	mi.rotation = Vector3(atan(slope), atan2(-get_center_dx_ds(s), 1.0), 0.0)
	_content_root.add_child(mi)

func _build_boost_pads() -> void:
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.08, 0.94, 1.0)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.0, 0.88, 1.0)
	pad_mat.emission_energy_multiplier = 2.8

	for deck in DECKS:
		var s0: float = float(deck["s_start"])
		var s1: float = float(deck["s_end"])
		var rs: float = float(deck["ramp_start"])
		var pad_s := maxf(180.0, s0 + 240.0)
		var limit := minf(rs - 80.0, minf(s1 - 120.0, TRACK_LENGTH - 180.0))
		var idx := 0
		while pad_s < limit:
			if not bool(get_loop_at_s(pad_s)["in_loop"]):
				var lat: float = [-4.4, 0.0, 4.4][idx % 3]
				if reverse_mode:
					lat = -lat
				var py := get_deck_y(deck, pad_s)
				var pos := world_pos_on_track(pad_s, lat, py + 0.09)
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(3.4, 0.12, 8.2)
				mi.mesh = bm
				mi.material_override = pad_mat
				mi.position = pos
				mi.rotation.y = atan2(-get_center_dx_ds(pad_s), 1.0)
				_content_root.add_child(mi)
				boost_pads.append({"s": pad_s, "lat": lat, "y": py, "pos": pos, "deck_id": int(deck["id"])})
			pad_s += 380.0
			idx += 1

func _build_diamonds() -> void:
	var dia_mesh := _create_faceted_diamond_mesh()
	var dia_mat := StandardMaterial3D.new()
	dia_mat.albedo_color = Color(0.32, 0.96, 1.0)
	dia_mat.emission_enabled = true
	dia_mat.emission = Color(0.10, 0.86, 1.0)
	dia_mat.emission_energy_multiplier = 2.3
	dia_mat.metallic = 0.2
	dia_mat.roughness = 0.08

	for deck in DECKS:
		var s0: float = float(deck["s_start"])
		var s1: float = float(deck["s_end"])
		var rs: float = float(deck["ramp_start"])
		var ds := maxf(120.0, s0 + 180.0)
		var limit := minf(rs - 40.0, minf(s1 - 120.0, TRACK_LENGTH - 90.0))
		var line_idx := 0
		while ds < limit:
			var lat: float = [-4.8, 0.0, 4.8][line_idx % 3]
			if reverse_mode:
				lat = -lat
			for k in range(3):
				var ks := ds + float(k) * 18.0
				if ks >= limit:
					break
				var dy := get_deck_y(deck, ks) + 1.35
				var pos := world_pos_on_track(ks, lat, dy)
				var mi := MeshInstance3D.new()
				mi.mesh = dia_mesh
				mi.material_override = dia_mat
				mi.position = pos
				_content_root.add_child(mi)
				diamonds.append({"s": ks, "pos": pos, "base_y": dy, "mesh": mi, "collected": false})
			ds += 420.0
			line_idx += 1

	# Bonus high-reward diamond line on Track 1 split upper bridges
	if track_id == 1:
		for b in SPLIT_BRIDGES:
			var bs0: float = float(b["s_start"]) + 90.0
			var bs1: float = float(b["s_end"]) - 90.0
			var lmin: float = float(b["lat_min"])
			var lmax: float = float(b["lat_max"])
			if reverse_mode:
				var tmp := -lmax
				lmax = -lmin
				lmin = tmp
			var mid_lat := (lmin + lmax) * 0.5
			var ks := bs0
			while ks < bs1:
				var sb := _sample_split_bridge(ks, mid_lat, 999.0)
				if bool(sb.get("hit", false)):
					var dy := float(sb["y"]) + 1.4
					var pos := world_pos_on_track(ks, mid_lat, dy)
					var mi := MeshInstance3D.new()
					mi.mesh = dia_mesh
					mi.material_override = dia_mat
					mi.position = pos
					_content_root.add_child(mi)
					diamonds.append({"s": ks, "pos": pos, "base_y": dy, "mesh": mi, "collected": false})
				ks += 36.0

func _create_faceted_diamond_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, 0.95, 0)
	var bot := Vector3(0, -0.95, 0)
	var ring: Array[Vector3] = []
	for i in range(6):
		var a := float(i) * TAU / 6.0
		ring.append(Vector3(cos(a) * 0.58, 0.0, sin(a) * 0.58))
	for i in range(6):
		var n := (i + 1) % 6
		st.add_vertex(top); st.add_vertex(ring[n]); st.add_vertex(ring[i])
		st.add_vertex(bot); st.add_vertex(ring[i]); st.add_vertex(ring[n])
	st.generate_normals()
	return st.commit()

func _build_finish_portal() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.84, 0.16)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.78, 0.10)
	gold.emission_energy_multiplier = 2.6
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.18, 0.24)
	dark.metallic = 0.8
	var sample := sample_deck(TRACK_LENGTH, 80.0)
	_build_neon_arch(TRACK_LENGTH, float(sample["y"]), gold, gold, dark)
	_build_checkered_finish()

func _build_checkered_finish() -> void:
	var sample := sample_deck(TRACK_LENGTH, 80.0)
	var fy: float = float(sample["y"]) + 0.07
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.98, 0.98, 1.0)
	white.emission_enabled = true; white.emission = Color(0.9, 0.9, 1.0); white.emission_energy_multiplier = 0.9
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.08)
	var cols := 10
	var rows := 3
	var tile_w := (ROAD_HALF_WIDTH * 2.0) / float(cols)
	var tile_l := 3.0
	for r in range(rows):
		var ts := TRACK_LENGTH - 3.0 + float(r) * tile_l
		var yaw := atan2(-get_center_dx_ds(ts), 1.0)
		for c in range(cols):
			var lat := -ROAD_HALF_WIDTH + (float(c) + 0.5) * tile_w
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(tile_w, 0.06, tile_l)
			mi.mesh = bm
			mi.material_override = white if (r + c) % 2 == 0 else black
			mi.position = world_pos_on_track(ts, lat, fy)
			mi.rotation.y = yaw
			_content_root.add_child(mi)


func _build_clouds_and_mountains() -> void:
	# Concept-target atmospheric horizon-softened distant mountain ranges
	var mtn_near := StandardMaterial3D.new()
	mtn_near.albedo_color = Color(0.18, 0.13, 0.28) if track_id != 2 else Color(0.12, 0.09, 0.24)
	mtn_near.roughness = 0.94
	mtn_near.emission_enabled = true
	mtn_near.emission = Color(0.28, 0.14, 0.24)
	mtn_near.emission_energy_multiplier = 0.22

	var mtn_far := StandardMaterial3D.new()
	mtn_far.albedo_color = Color(0.36, 0.22, 0.36) if track_id != 2 else Color(0.20, 0.16, 0.34)
	mtn_far.roughness = 0.96
	mtn_far.emission_enabled = true
	mtn_far.emission = Color(0.55, 0.26, 0.30)
	mtn_far.emission_energy_multiplier = 0.32

	# Layered sunset cloud bands (warm gold lower rim + coral mid + violet upper)
	var cloud_gold := StandardMaterial3D.new()
	cloud_gold.albedo_color = Color(1.0, 0.72, 0.42, 0.72)
	cloud_gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cloud_coral := StandardMaterial3D.new()
	cloud_coral.albedo_color = Color(0.98, 0.46, 0.48, 0.62)
	cloud_coral.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_coral.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cloud_violet := StandardMaterial3D.new()
	cloud_violet.albedo_color = Color(0.54, 0.32, 0.62, 0.50)
	cloud_violet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_violet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225 + track_id * 97
	for i in range(56):
		var ms := rng.randf_range(160.0, TRACK_LENGTH + 500.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var far_band := (i % 3 == 0)
		var dist := rng.randf_range(340.0, 620.0) if far_band else rng.randf_range(165.0, 340.0)
		var h := rng.randf_range(190.0, 380.0) if far_band else rng.randf_range(130.0, 260.0)
		var rad := rng.randf_range(130.0, 250.0) if far_band else rng.randf_range(85.0, 175.0)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rng.randf_range(6.0, 18.0)
		cm.bottom_radius = rad
		cm.height = h
		cm.radial_segments = 7
		mi.mesh = cm
		mi.material_override = mtn_far if far_band else mtn_near
		mi.position = Vector3(get_center_x(ms) + side * dist, -55.0 + h * 0.36, get_track_z(ms))
		_content_root.add_child(mi)

	# Rich layered sunset cloud ribbons flanking the highway & above the horizon
	var cloud_mats := [cloud_gold, cloud_coral, cloud_violet]
	for i in range(54):
		var cs := rng.randf_range(80.0, TRACK_LENGTH + 300.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var layer := i % 3
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(24.0, 56.0)
		sm.height = sm.radius * 0.34
		mi.mesh = sm
		mi.scale = Vector3(rng.randf_range(1.6, 2.8), 1.0, rng.randf_range(1.4, 2.4))
		mi.material_override = cloud_mats[layer]
		var cy := 95.0 + float(layer) * 58.0 + rng.randf_range(-18.0, 22.0)
		mi.position = Vector3(get_center_x(cs) + side * rng.randf_range(80.0, 290.0), cy, get_track_z(cs))
		_content_root.add_child(mi)

func _build_guardrail_posts() -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.16, 0.24, 0.38)
	post_mat.metallic = 0.88
	post_mat.roughness = 0.20
	post_mat.emission_enabled = true
	post_mat.emission = Color(0.05, 0.55, 0.85) if track_id != 2 else Color(0.75, 0.15, 0.85)
	post_mat.emission_energy_multiplier = 0.45
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.32, 1.25, 0.34)

	var positions: Array[Transform3D] = []
	for deck in DECKS:
		var s0: float = float(deck["s_start"])
		var s1: float = float(deck["s_end"])
		var ps := s0 + 12.0
		while ps < s1 - 8.0:
			if not bool(get_loop_at_s(ps)["in_loop"]):
				var py := get_deck_y(deck, ps)
				var yaw := atan2(-get_center_dx_ds(ps), 1.0)
				for side in [-1.0, 1.0]:
					var pos := world_pos_on_track(ps, side * 10.90, py + 0.62)
					var b := Basis(Vector3.UP, yaw)
					positions.append(Transform3D(b, pos))
			ps += 34.0

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = post_mesh
	mm.instance_count = positions.size()
	for i in range(positions.size()):
		mm.set_instance_transform(i, positions[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = post_mat
	_content_root.add_child(mmi)

func _build_boost_rings() -> void:
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.15, 0.96, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.05, 0.92, 1.0)
	ring_mat.emission_energy_multiplier = 3.2

	for i in range(DECKS.size() - 1):
		var d: Dictionary = DECKS[i]
		var rs := float(d["s_end"]) + 38.0
		var ry := float(d["y"]) + 10.0
		var root := Node3D.new()
		root.position = Vector3(get_center_x(rs), ry, get_track_z(rs))
		root.rotation.y = atan2(-get_center_dx_ds(rs), 1.0)
		var torus := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 4.6
		tm.outer_radius = 5.4
		tm.rings = 20
		tm.ring_segments = 12
		torus.mesh = tm
		torus.rotation.x = PI * 0.5
		torus.material_override = ring_mat
		root.add_child(torus)
		_content_root.add_child(root)
		boost_rings.append({"s": rs, "pos": root.position, "mesh": root, "collected": false})

func _build_banked_ramps() -> void:
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(1.0, 0.52, 0.10) if track_id == 1 else Color(0.95, 0.30, 0.85)
	ramp_mat.emission_enabled = true
	ramp_mat.emission = ramp_mat.albedo_color
	ramp_mat.emission_energy_multiplier = 1.8
	for deck in DECKS:
		if float(deck["ramp_h"]) <= 0.0:
			continue
		var s_end: float = float(deck["s_end"])
		var y_top := get_deck_y(deck, s_end)
		for side in [-1.0, 1.0]:
			var fin := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.45, 2.2, 16.0)
			fin.mesh = bm
			fin.material_override = ramp_mat
			fin.position = world_pos_on_track(s_end - 8.0, side * 10.6, y_top + 0.8)
			fin.rotation.y = atan2(-get_center_dx_ds(s_end - 8.0), 1.0)
			_content_root.add_child(fin)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

func _add_quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ud); st.add_vertex(d)

func _commit_mesh(st: SurfaceTool, mat: Material) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	_content_root.add_child(mi)
