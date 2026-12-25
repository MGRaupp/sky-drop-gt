extends Node3D
class_name TrackBuilder

const TRACK_LENGTH: float = 13400.0
const FINISH_DECK_END: float = 13920.0
const ROAD_HALF_WIDTH: float = 11.0
const CAR_MAX_LATERAL: float = 9.55
const STEP_S: float = 6.0

const TRACK_NAMES := [
	"SUNSET SKYWAY",
	"HOT WHEELS MEGA LOOP",
	"NEON CANYON TWILIGHT",
]

# 7 elevated sky-drop decks with true vertical drops, long straights, and a finish runoff
const DECKS := [
	{"id": 0, "s_start": -40.0,    "s_end": 1900.0,  "y": 210.0, "ramp_start": 1842.0, "ramp_h": 8.5},
	{"id": 1, "s_start": 1890.0,   "s_end": 3800.0,  "y": 176.0, "ramp_start": 3742.0, "ramp_h": 8.5},
	{"id": 2, "s_start": 3790.0,   "s_end": 5700.0,  "y": 142.0, "ramp_start": 5642.0, "ramp_h": 8.5},
	{"id": 3, "s_start": 5690.0,   "s_end": 7600.0,  "y": 108.0, "ramp_start": 7542.0, "ramp_h": 8.5},
	{"id": 4, "s_start": 7590.0,   "s_end": 9500.0,  "y": 74.0,  "ramp_start": 9442.0, "ramp_h": 8.5},
	{"id": 5, "s_start": 9490.0,   "s_end": 11400.0, "y": 40.0,  "ramp_start": 11342.0, "ramp_h": 8.5},
	{"id": 6, "s_start": 11390.0,  "s_end": 13920.0, "y": 12.0,  "ramp_start": 99999.0, "ramp_h": 0.0},
]

# Track 1 (Hot Wheels Mega Loop) split upper/lower express risk-reward bridges
const SPLIT_BRIDGES := [
	{"deck_id": 0, "s_start": 620.0,  "s_end": 1240.0, "lat_min": 2.2,  "lat_max": 9.8,  "y_lift": 4.4},
	{"deck_id": 2, "s_start": 4380.0, "s_end": 5020.0, "lat_min": -9.8, "lat_max": -2.2, "y_lift": 4.4},
	{"deck_id": 4, "s_start": 8150.0, "s_end": 8800.0, "lat_min": 2.2,  "lat_max": 9.8,  "y_lift": 4.4},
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
		_build_split_bridges()
		_build_hot_wheels_mega_loops()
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

# Distinct horizontal centerline X(s) per track, mirrored cleanly in Reverse Mode
func get_center_x(s: float) -> float:
	var u := (TRACK_LENGTH - s) if reverse_mode else s
	var flip := -1.0 if reverse_mode else 1.0
	if track_id == 1:
		# Hot Wheels Mega Loop: sweeping dramatic banked stunt curves
		return flip * (sin(u * 0.0026 + 0.4) * 72.0 + cos(u * 0.0058) * 28.0)
	elif track_id == 2:
		# Neon Canyon Twilight: tighter technical elevated S-curves
		return flip * (sin(u * 0.0034) * 64.0 + sin(u * 0.0074 + 0.8) * 30.0)
	# Track 0: Classic Sunset Skyway
	return flip * (sin(u * 0.0022) * 58.0 + sin(u * 0.0051 + 1.1) * 24.0)

func get_center_dx_ds(s: float) -> float:
	var eps := 0.5
	return (get_center_x(s + eps) - get_center_x(s - eps)) / (2.0 * eps)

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

	# Check Track 1 upper express split-deck bridges
	var sb := _sample_split_bridge(s, lateral_hint, y_hint)
	if bool(sb.get("hit", false)) and float(sb["y"]) > best_y:
		best_y = float(sb["y"])
		best_deck_idx = int(sb["deck_id"])
		best_slope = float(sb["slope"])

	var cx := get_center_x(s)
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
		"pos": Vector3(cx, best_y if best_deck_idx != -1 else y_hint, -s),
		"forward": fwd,
		"right": right,
		"normal": normal,
		"yaw": atan2(-dx, 1.0),
	}

func project_world(x: float, z: float, y_hint: float) -> Dictionary:
	var s := -z
	for _i in range(6):
		var cx := get_center_x(s)
		var dx := get_center_dx_ds(s)
		var tx := dx
		var tz := -1.0
		var denom := tx * tx + tz * tz
		s += ((x - cx) * tx + (z + s) * tz) / maxf(0.001, denom)
	var cx2 := get_center_x(s)
	var dx2 := get_center_dx_ds(s)
	var right := Vector3(1.0, 0.0, dx2).normalized()
	var lateral := (x - cx2) * right.x + (z + s) * right.z
	var sample := sample_deck(s, y_hint, lateral)
	sample["s"] = s
	sample["lateral"] = lateral
	sample["track_yaw"] = atan2(-dx2, 1.0)
	return sample

func world_pos_on_track(s: float, lateral: float, y_val: float) -> Vector3:
	var cx := get_center_x(s)
	var dx := get_center_dx_ds(s)
	var right := Vector3(1.0, 0.0, dx).normalized()
	return Vector3(cx, y_val, -s) + right * lateral

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()

	if track_id == 1:
		# Hot Wheels Mega Loop: vibrant electric blue-gold stunt arena sky
		sky_mat.sky_top_color = Color(0.04, 0.14, 0.38)
		sky_mat.sky_horizon_color = Color(0.98, 0.54, 0.24)
		sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.22)
		sky_mat.ground_horizon_color = Color(0.96, 0.48, 0.20)
	elif track_id == 2:
		# Neon Canyon Twilight: deep indigo & amber dusk
		sky_mat.sky_top_color = Color(0.03, 0.03, 0.14)
		sky_mat.sky_horizon_color = Color(0.76, 0.30, 0.58)
		sky_mat.ground_bottom_color = Color(0.06, 0.03, 0.12)
		sky_mat.ground_horizon_color = Color(0.68, 0.28, 0.38)
	else:
		# Sunset Skyway: classic coral-violet sunset
		sky_mat.sky_top_color = Color(0.07, 0.05, 0.22)
		sky_mat.sky_horizon_color = Color(0.95, 0.42, 0.48)
		sky_mat.ground_bottom_color = Color(0.10, 0.06, 0.20)
		sky_mat.ground_horizon_color = Color(0.88, 0.45, 0.36)

	sky_mat.sky_curve = 0.22
	sky_mat.ground_curve = 0.18
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.04

	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_strength = 0.58
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.86, 0.48, 0.32) if track_id == 1 else (Color(0.55, 0.28, 0.54) if track_id == 2 else Color(0.76, 0.40, 0.54))
	env.fog_light_energy = 0.85
	env.fog_density = 0.0010
	env.fog_depth_begin = 170.0
	env.fog_depth_end = 1200.0
	env.fog_sky_affect = 0.24

	world_env.environment = env
	_content_root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.72) if track_id == 1 else (Color(0.95, 0.72, 0.88) if track_id == 2 else Color(1.0, 0.82, 0.64))
	sun.light_energy = 1.48
	sun.rotation_degrees = Vector3(-22.0, -28.0, 0.0)
	sun.shadow_enabled = false
	_content_root.add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.45, 0.78, 1.0)
	rim.light_energy = 0.48
	rim.rotation_degrees = Vector3(-35.0, 145.0, 0.0)
	_content_root.add_child(rim)

func _build_all_decks() -> void:
	var road_mat := StandardMaterial3D.new()
	var tex_alb: Texture2D = load("res://assets/textures/asphalt_albedo.jpg")
	var tex_nrm: Texture2D = load("res://assets/textures/asphalt_normal.jpg")
	var tex_rgh: Texture2D = load("res://assets/textures/asphalt_roughness.jpg")
	if track_id == 1:
		# Signature Hot Wheels vibrant orange stunt track!
		road_mat.albedo_color = Color(0.96, 0.44, 0.10)
		road_mat.roughness = 0.32
		road_mat.metallic = 0.12
	elif track_id == 2:
		# Neon Canyon dark indigo-slate wet asphalt
		road_mat.albedo_color = Color(0.36, 0.38, 0.56)
		road_mat.roughness = 0.22
		road_mat.metallic = 0.26
	else:
		road_mat.albedo_color = Color(0.56, 0.58, 0.68)
		road_mat.roughness = 0.28
		road_mat.metallic = 0.18
	if tex_alb != null:
		road_mat.albedo_texture = tex_alb
	if tex_nrm != null:
		road_mat.normal_enabled = true
		road_mat.normal_texture = tex_nrm
		road_mat.normal_scale = 0.35
	if tex_rgh != null:
		road_mat.roughness_texture = tex_rgh

	var underside_mat := StandardMaterial3D.new()
	underside_mat.albedo_color = Color(0.12, 0.18, 0.36) if track_id == 1 else Color(0.10, 0.12, 0.19)
	underside_mat.metallic = 0.65
	underside_mat.roughness = 0.42
	underside_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rail_metal_mat := StandardMaterial3D.new()
	rail_metal_mat.albedo_color = Color(0.16, 0.32, 0.68) if track_id == 1 else Color(0.38, 0.42, 0.50)
	rail_metal_mat.metallic = 0.72
	rail_metal_mat.roughness = 0.28

	var left_neon := StandardMaterial3D.new()
	var right_neon := StandardMaterial3D.new()
	if track_id == 1:
		left_neon.albedo_color = Color(1.0, 0.88, 0.14)
		left_neon.emission_enabled = true; left_neon.emission = Color(1.0, 0.82, 0.08); left_neon.emission_energy_multiplier = 2.2
		right_neon.albedo_color = Color(0.12, 0.92, 1.0)
		right_neon.emission_enabled = true; right_neon.emission = Color(0.0, 0.88, 1.0); right_neon.emission_energy_multiplier = 2.2
	elif track_id == 2:
		left_neon.albedo_color = Color(0.14, 0.98, 0.62)
		left_neon.emission_enabled = true; left_neon.emission = Color(0.06, 0.95, 0.52); left_neon.emission_energy_multiplier = 2.2
		right_neon.albedo_color = Color(1.0, 0.52, 0.12)
		right_neon.emission_enabled = true; right_neon.emission = Color(1.0, 0.45, 0.08); right_neon.emission_energy_multiplier = 2.2
	else:
		left_neon.albedo_color = Color(0.15, 0.92, 1.0)
		left_neon.emission_enabled = true; left_neon.emission = Color(0.0, 0.88, 1.0); left_neon.emission_energy_multiplier = 2.0
		right_neon.albedo_color = Color(1.0, 0.28, 0.86)
		right_neon.emission_enabled = true; right_neon.emission = Color(1.0, 0.16, 0.78); right_neon.emission_energy_multiplier = 2.0

	var white_dash := StandardMaterial3D.new()
	white_dash.albedo_color = Color(1.0, 0.96, 0.82) if track_id == 1 else Color(0.95, 0.97, 1.0)
	white_dash.emission_enabled = true
	white_dash.emission = white_dash.albedo_color * 0.9
	white_dash.emission_energy_multiplier = 1.35
	white_dash.cull_mode = BaseMaterial3D.CULL_DISABLED

	var chevron_mat := StandardMaterial3D.new()
	chevron_mat.albedo_color = Color(1.0, 0.82, 0.15)
	chevron_mat.emission_enabled = true
	chevron_mat.emission = Color(1.0, 0.72, 0.08)
	chevron_mat.emission_energy_multiplier = 2.2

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
		var st_dash := SurfaceTool.new()

		st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_under.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_rail_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_rail_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_neon_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_neon_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_dash.begin(Mesh.PRIMITIVE_TRIANGLES)

		var steps := int(ceil((s1 - s0) / STEP_S))
		for i in range(steps):
			var sa := s0 + float(i) * STEP_S
			var sb := minf(s1, sa + STEP_S)
			var ya := get_deck_y(deck, sa)
			var yb := get_deck_y(deck, sb)

			var l0 := world_pos_on_track(sa, -ROAD_HALF_WIDTH, ya)
			var r0 := world_pos_on_track(sa, ROAD_HALF_WIDTH, ya)
			var l1 := world_pos_on_track(sb, -ROAD_HALF_WIDTH, yb)
			var r1 := world_pos_on_track(sb, ROAD_HALF_WIDTH, yb)

			var va := sa * 0.14
			var vb := sb * 0.14
			_add_quad_uv(st_road, l0, r0, r1, l1, Vector2(0, va), Vector2(2.5, va), Vector2(2.5, vb), Vector2(0, vb))

			var drop := Vector3(0, -2.4, 0)
			_add_quad(st_under, r0 + drop, l0 + drop, l1 + drop, r1 + drop)
			_add_quad(st_under, l0 + drop, l0, l1, l1 + drop)
			_add_quad(st_under, r0, r0 + drop, r1 + drop, r1)

			var beam_lo := Vector3(0, 0.62, 0)
			var beam_hi := Vector3(0, 1.14, 0)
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

			var nh := Vector3(0, 0.11, 0)
			var nl_top_a := world_pos_on_track(sa, -10.50, ya + 1.14)
			var nl_top_b := world_pos_on_track(sb, -10.50, yb + 1.14)
			var nl_mid_a := world_pos_on_track(sa, -10.50, ya + 0.78)
			var nl_mid_b := world_pos_on_track(sb, -10.50, yb + 0.78)
			_add_quad(st_neon_l, nl_top_a, nl_top_a + nh, nl_top_b + nh, nl_top_b)
			_add_quad(st_neon_l, nl_mid_a, nl_mid_a + nh, nl_mid_b + nh, nl_mid_b)

			var nr_top_a := world_pos_on_track(sa, 10.50, ya + 1.14)
			var nr_top_b := world_pos_on_track(sb, 10.50, yb + 1.14)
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
		_commit_mesh(st_dash, white_dash)

		var arch_s := maxf(45.0, s0 + 70.0)
		var arch_limit := minf(rs - 55.0, s1 - 70.0)
		var arch_idx := 0
		var arch_step := 105.0 if track_id != 2 else 95.0
		while arch_s < arch_limit:
			var ay := get_deck_y(deck, arch_s)
			_build_neon_arch(arch_s, ay, left_neon if arch_idx % 2 == 0 else right_neon, rail_metal_mat)
			arch_s += arch_step
			arch_idx += 1

		if float(deck["ramp_h"]) > 0.0:
			var cs := rs + 8.0
			while cs < s1 - 4.0:
				var cy := get_deck_y(deck, cs)
				var sl := get_deck_slope(deck, cs)
				_build_chevron(cs, cy + 0.08, sl, chevron_mat)
				cs += 12.0

func _build_split_bridges() -> void:
	var upper_mat := StandardMaterial3D.new()
	upper_mat.albedo_color = Color(1.0, 0.56, 0.08)
	upper_mat.emission_enabled = true
	upper_mat.emission = Color(0.95, 0.36, 0.04)
	upper_mat.emission_energy_multiplier = 0.45
	upper_mat.roughness = 0.28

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

func _build_hot_wheels_mega_loops() -> void:
	# Dramatic towering Hot Wheels orange 360-degree stunt loop & corkscrew monuments
	var loop_mat := StandardMaterial3D.new()
	loop_mat.albedo_color = Color(1.0, 0.44, 0.04)
	loop_mat.emission_enabled = true
	loop_mat.emission = Color(1.0, 0.38, 0.04)
	loop_mat.emission_energy_multiplier = 1.65
	loop_mat.metallic = 0.25
	loop_mat.roughness = 0.24

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.12, 0.94, 1.0)
	trim_mat.emission_enabled = true
	trim_mat.emission = Color(0.05, 0.90, 1.0)
	trim_mat.emission_energy_multiplier = 2.6

	var loop_positions := [260.0, 2400.0, 6200.0, 10200.0]
	for ls in loop_positions:
		var sample := sample_deck(ls, 280.0)
		if not bool(sample["has_deck"]):
			continue
		var root := Node3D.new()
		root.position = Vector3(float(sample["center_x"]), float(sample["y"]) + 13.5, -ls)
		root.rotation.y = float(sample["yaw"])
		# Giant vertical stunt loop torus framing the highway
		var torus := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 12.2
		tm.outer_radius = 15.2
		tm.rings = 32
		tm.ring_segments = 16
		torus.mesh = tm
		torus.rotation.x = PI * 0.5
		torus.rotation.z = 0.14
		torus.material_override = loop_mat
		root.add_child(torus)

		# Inner glowing cyan speed ring
		var inner := MeshInstance3D.new()
		var itm := TorusMesh.new()
		itm.inner_radius = 11.4
		itm.outer_radius = 12.1
		itm.rings = 28
		itm.ring_segments = 12
		inner.mesh = itm
		inner.rotation.x = PI * 0.5
		inner.material_override = trim_mat
		root.add_child(inner)
		_content_root.add_child(root)

func _build_canyon_tunnels() -> void:
	# Dense glowing emerald & amber neon rib tunnels on Neon Canyon Twilight
	var rib_a := StandardMaterial3D.new()
	rib_a.albedo_color = Color(0.10, 0.98, 0.62)
	rib_a.emission_enabled = true; rib_a.emission = Color(0.05, 0.95, 0.55); rib_a.emission_energy_multiplier = 2.4
	var rib_b := StandardMaterial3D.new()
	rib_b.albedo_color = Color(1.0, 0.52, 0.12)
	rib_b.emission_enabled = true; rib_b.emission = Color(1.0, 0.44, 0.08); rib_b.emission_energy_multiplier = 2.4
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.18, 0.18, 0.28)
	metal.metallic = 0.8

	var ranges := [[240.0, 560.0], [2200.0, 2600.0], [7900.0, 8320.0]]
	for rg in ranges:
		var s_cur: float = float(rg[0])
		var idx := 0
		while s_cur < float(rg[1]):
			var sample := sample_deck(s_cur, 280.0)
			if bool(sample["has_deck"]):
				_build_neon_arch(s_cur, float(sample["y"]), rib_a if idx % 2 == 0 else rib_b, metal)
			s_cur += 26.0
			idx += 1

func _build_neon_arch(s: float, y: float, neon_mat: Material, metal_mat: Material) -> void:
	var root := Node3D.new()
	var cx := get_center_x(s)
	var dx := get_center_dx_ds(s)
	root.position = Vector3(cx, y, -s)
	root.rotation.y = atan2(-dx, 1.0)

	var arch_h := 15.5
	var arch_x := ROAD_HALF_WIDTH + 0.4
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.55, arch_h, 0.65)
		post.mesh = pm
		post.material_override = metal_mat
		post.position = Vector3(side * arch_x, arch_h * 0.5, 0)
		root.add_child(post)

		var glow := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.18, arch_h - 0.8, 0.22)
		glow.mesh = gm
		glow.material_override = neon_mat
		glow.position = Vector3(side * (arch_x - 0.34), arch_h * 0.5, 0)
		root.add_child(glow)

	var top_bar := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(arch_x * 2.0 + 0.6, 0.55, 0.65)
	top_bar.mesh = tbm
	top_bar.material_override = metal_mat
	top_bar.position = Vector3(0, arch_h, 0)
	root.add_child(top_bar)

	var top_glow := MeshInstance3D.new()
	var tgm := BoxMesh.new()
	tgm.size = Vector3(arch_x * 2.0 - 0.4, 0.24, 0.28)
	top_glow.mesh = tgm
	top_glow.material_override = neon_mat
	top_glow.position = Vector3(0, arch_h - 0.34, 0)
	root.add_child(top_glow)
	_content_root.add_child(root)

func _build_chevron(s: float, y: float, slope: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(7.5, 0.08, 1.4)
	mi.mesh = bm
	mi.material_override = mat
	var cx := get_center_x(s)
	var dx := get_center_dx_ds(s)
	mi.position = Vector3(cx, y, -s)
	mi.rotation = Vector3(atan(slope), atan2(-dx, 1.0), 0.0)
	_content_root.add_child(mi)

func _build_boost_pads() -> void:
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.08, 0.94, 1.0)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.0, 0.88, 1.0)
	pad_mat.emission_energy_multiplier = 2.6

	for deck in DECKS:
		var s0: float = float(deck["s_start"])
		var s1: float = float(deck["s_end"])
		var rs: float = float(deck["ramp_start"])
		var did: int = int(deck["id"])
		var pad_s := maxf(180.0, s0 + 260.0)
		var limit := minf(rs - 80.0, minf(s1 - 120.0, TRACK_LENGTH - 180.0))
		var idx := 0
		while pad_s < limit:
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
			boost_pads.append({"s": pad_s, "lat": lat, "deck_id": did, "pos": pos})
			pad_s += 540.0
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
	_build_neon_arch(TRACK_LENGTH, float(sample["y"]), gold, dark)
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
	var mtn_mat := StandardMaterial3D.new()
	mtn_mat.albedo_color = Color(0.24, 0.14, 0.34) if track_id != 2 else Color(0.14, 0.10, 0.28)
	mtn_mat.roughness = 0.92
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(1.0, 0.72, 0.56, 0.58) if track_id == 1 else Color(0.98, 0.64, 0.68, 0.55)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225 + track_id * 97
	for i in range(44):
		var ms := rng.randf_range(200.0, TRACK_LENGTH + 400.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var dist := rng.randf_range(160.0, 420.0)
		var h := rng.randf_range(140.0, 320.0)
		var rad := rng.randf_range(95.0, 210.0)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 4.0
		cm.bottom_radius = rad
		cm.height = h
		cm.radial_segments = 6
		mi.mesh = cm
		mi.material_override = mtn_mat
		mi.position = Vector3(get_center_x(ms) + side * dist, -40.0 + h * 0.35, -ms)
		_content_root.add_child(mi)

	for i in range(36):
		var cs := rng.randf_range(100.0, TRACK_LENGTH)
		var side := -1.0 if i % 2 == 0 else 1.0
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(18.0, 42.0)
		sm.height = sm.radius * 0.45
		mi.mesh = sm
		mi.material_override = cloud_mat
		mi.position = Vector3(get_center_x(cs) + side * rng.randf_range(65.0, 220.0), rng.randf_range(80.0, 250.0), -cs)
		_content_root.add_child(mi)

func _build_guardrail_posts() -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.24, 0.38, 0.65) if track_id == 1 else Color(0.32, 0.36, 0.46)
	post_mat.metallic = 0.78
	post_mat.roughness = 0.30
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.32, 1.15, 0.32)

	var positions: Array[Transform3D] = []
	for deck in DECKS:
		var s0: float = float(deck["s_start"])
		var s1: float = float(deck["s_end"])
		var ps := s0 + 12.0
		while ps < s1 - 8.0:
			var py := get_deck_y(deck, ps)
			var yaw := atan2(-get_center_dx_ds(ps), 1.0)
			for side in [-1.0, 1.0]:
				var pos := world_pos_on_track(ps, side * 10.90, py + 0.58)
				var b := Basis(Vector3.UP, yaw)
				positions.append(Transform3D(b, pos))
			ps += 36.0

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
	ring_mat.emission_energy_multiplier = 3.0

	for i in range(DECKS.size() - 1):
		var d: Dictionary = DECKS[i]
		var rs := float(d["s_end"]) + 38.0
		var ry := float(d["y"]) + 10.0
		var root := Node3D.new()
		root.position = Vector3(get_center_x(rs), ry, -rs)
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
	ramp_mat.emission_energy_multiplier = 1.6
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
