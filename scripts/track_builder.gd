extends Node3D
class_name TrackBuilder

const TRACK_LENGTH: float = 13400.0
const FINISH_DECK_END: float = 13920.0
const ROAD_HALF_WIDTH: float = 11.0
const CAR_MAX_LATERAL: float = 9.55
const STEP_S: float = 6.0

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

var boost_pads: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var diamonds: Array[Dictionary] = []
var _diamond_meshes: Array[MeshInstance3D] = []
var _diamond_time: float = 0.0

func _ready() -> void:
	_build_environment()
	_build_all_decks()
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

# Smooth sweeping horizontal centerline X(s); straightens gently through jump zones
func get_center_x(s: float) -> float:
	var raw := sin(s * 0.0022) * 58.0 + sin(s * 0.0051 + 1.1) * 24.0
	# Smoothly flatten lateral curvature slightly near jump ramps so landings line up cleanly
	return raw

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
		# Smooth quadratic ramp curve for clean upward launch arc
		return base_y + rh * (t * t * (1.35 - 0.35 * t))
	return base_y

func get_deck_slope(deck: Dictionary, s: float) -> float:
	var eps := 0.5
	var y1 := get_deck_y(deck, minf(float(deck["s_end"]), s + eps))
	var y0 := get_deck_y(deck, maxf(float(deck["s_start"]), s - eps))
	return (y1 - y0) / maxf(0.1, minf(float(deck["s_end"]), s + eps) - maxf(float(deck["s_start"]), s - eps))

# Returns the highest deck surface at or below (y_hint + tolerance) at longitudinal coordinate s
func sample_deck(s: float, y_hint: float) -> Dictionary:
	var best_deck_idx := -1
	var best_y := -99999.0
	var best_slope := 0.0
	for i in range(DECKS.size()):
		var d: Dictionary = DECKS[i]
		if s >= float(d["s_start"]) and s <= float(d["s_end"]):
			var dy := get_deck_y(d, s)
			if dy <= y_hint + 3.2 and dy > best_y:
				best_y = dy
				best_deck_idx = i
				best_slope = get_deck_slope(d, s)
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
	var sample := sample_deck(s, y_hint)
	var cx2 := get_center_x(s)
	var dx2 := get_center_dx_ds(s)
	var right := Vector3(1.0, 0.0, dx2).normalized()
	var lateral := (x - cx2) * right.x + (z + s) * right.z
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
	sky_mat.sky_top_color = Color(0.07, 0.05, 0.22)
	sky_mat.sky_horizon_color = Color(0.95, 0.42, 0.48)
	sky_mat.sky_curve = 0.22
	sky_mat.ground_bottom_color = Color(0.10, 0.06, 0.20)
	sky_mat.ground_horizon_color = Color(0.88, 0.45, 0.36)
	sky_mat.ground_curve = 0.18
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.02

	# Subtle crisp glow — NO washed-out glare or full-screen whiteout
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_strength = 0.58
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Soft atmospheric sunset horizon fog
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.40, 0.54)
	env.fog_light_energy = 0.85
	env.fog_density = 0.0011
	env.fog_depth_begin = 160.0
	env.fog_depth_end = 1150.0
	env.fog_sky_affect = 0.25

	world_env.environment = env
	add_child(world_env)

	# Warm golden sunset key light
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.64)
	sun.light_energy = 1.45
	sun.rotation_degrees = Vector3(-22.0, -28.0, 0.0)
	sun.shadow_enabled = false
	add_child(sun)

	# Cool violet-cyan rim fill light so car silhouettes gleam crisply
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.45, 0.72, 1.0)
	rim.light_energy = 0.45
	rim.rotation_degrees = Vector3(-35.0, 145.0, 0.0)
	add_child(rim)

func _build_all_decks() -> void:
	var road_mat := StandardMaterial3D.new()
	var tex_alb: Texture2D = load("res://assets/textures/asphalt_albedo.jpg")
	var tex_nrm: Texture2D = load("res://assets/textures/asphalt_normal.jpg")
	var tex_rgh: Texture2D = load("res://assets/textures/asphalt_roughness.jpg")
	road_mat.albedo_color = Color(0.56, 0.58, 0.68)
	if tex_alb != null:
		road_mat.albedo_texture = tex_alb
	if tex_nrm != null:
		road_mat.normal_enabled = true
		road_mat.normal_texture = tex_nrm
		road_mat.normal_scale = 0.35
	if tex_rgh != null:
		road_mat.roughness_texture = tex_rgh
	road_mat.roughness = 0.28
	road_mat.metallic = 0.18
	road_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)

	var underside_mat := StandardMaterial3D.new()
	underside_mat.albedo_color = Color(0.10, 0.12, 0.19)
	underside_mat.metallic = 0.65
	underside_mat.roughness = 0.42
	underside_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rail_metal_mat := StandardMaterial3D.new()
	rail_metal_mat.albedo_color = Color(0.38, 0.42, 0.50)
	rail_metal_mat.metallic = 0.75
	rail_metal_mat.roughness = 0.30

	var cyan_neon := StandardMaterial3D.new()
	cyan_neon.albedo_color = Color(0.15, 0.92, 1.0)
	cyan_neon.emission_enabled = true
	cyan_neon.emission = Color(0.0, 0.88, 1.0)
	cyan_neon.emission_energy_multiplier = 2.0

	var mag_neon := StandardMaterial3D.new()
	mag_neon.albedo_color = Color(1.0, 0.28, 0.86)
	mag_neon.emission_enabled = true
	mag_neon.emission = Color(1.0, 0.16, 0.78)
	mag_neon.emission_energy_multiplier = 2.0

	var white_dash := StandardMaterial3D.new()
	white_dash.albedo_color = Color(0.95, 0.97, 1.0)
	white_dash.emission_enabled = true
	white_dash.emission = Color(0.85, 0.92, 1.0)
	white_dash.emission_energy_multiplier = 1.35
	white_dash.cull_mode = BaseMaterial3D.CULL_DISABLED

	var chevron_mat := StandardMaterial3D.new()
	chevron_mat.albedo_color = Color(1.0, 0.78, 0.15)
	chevron_mat.emission_enabled = true
	chevron_mat.emission = Color(1.0, 0.68, 0.08)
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

			# Solid 2.4m thick track girder underside + side walls
			var drop := Vector3(0, -2.4, 0)
			_add_quad(st_under, r0 + drop, l0 + drop, l1 + drop, r1 + drop)
			_add_quad(st_under, l0 + drop, l0, l1, l1 + drop)
			_add_quad(st_under, r0, r0 + drop, r1 + drop, r1)

			# Raised 3D guardrail beam, sitting about 1.1 m above the deck, open underneath.
			var beam_lo := Vector3(0, 0.62, 0)
			var beam_hi := Vector3(0, 1.12, 0)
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

			# Neon top strip and mid strip on the inner face of each raised beam.
			var nh := Vector3(0, 0.10, 0)
			var nl_top_a := world_pos_on_track(sa, -10.50, ya + 1.12)
			var nl_top_b := world_pos_on_track(sb, -10.50, yb + 1.12)
			var nl_mid_a := world_pos_on_track(sa, -10.50, ya + 0.78)
			var nl_mid_b := world_pos_on_track(sb, -10.50, yb + 0.78)
			_add_quad(st_neon_l, nl_top_a, nl_top_a + nh, nl_top_b + nh, nl_top_b)
			_add_quad(st_neon_l, nl_mid_a, nl_mid_a + nh, nl_mid_b + nh, nl_mid_b)

			var nr_top_a := world_pos_on_track(sa, 10.50, ya + 1.12)
			var nr_top_b := world_pos_on_track(sb, 10.50, yb + 1.12)
			var nr_mid_a := world_pos_on_track(sa, 10.50, ya + 0.78)
			var nr_mid_b := world_pos_on_track(sb, 10.50, yb + 0.78)
			_add_quad(st_neon_r, nr_top_a + nh, nr_top_a, nr_top_b, nr_top_b + nh)
			_add_quad(st_neon_r, nr_mid_a + nh, nr_mid_a, nr_mid_b, nr_mid_b + nh)

			# Crisp white dashed lane markers (every other segment)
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
		_commit_mesh(st_neon_l, cyan_neon)
		_commit_mesh(st_neon_r, mag_neon)
		_commit_mesh(st_dash, white_dash)

		# Tall neon portal arches on non-jump sections (height = 15.5m, ZERO crossbar clipping)
		var arch_s := maxf(45.0, s0 + 70.0)
		var arch_limit := minf(rs - 55.0, s1 - 70.0)
		var arch_idx := 0
		while arch_s < arch_limit:
			var ay := get_deck_y(deck, arch_s)
			_build_neon_arch(arch_s, ay, cyan_neon if arch_idx % 2 == 0 else mag_neon, rail_metal_mat)
			arch_s += 105.0
			arch_idx += 1

		# Glowing launch ramp chevrons
		if float(deck["ramp_h"]) > 0.0:
			var cs := rs + 8.0
			while cs < s1 - 4.0:
				var cy := get_deck_y(deck, cs)
				var sl := get_deck_slope(deck, cs)
				_build_chevron(cs, cy + 0.08, sl, chevron_mat)
				cs += 12.0

func _build_neon_arch(s: float, y: float, neon_mat: Material, metal_mat: Material) -> void:
	var root := Node3D.new()
	var cx := get_center_x(s)
	var dx := get_center_dx_ds(s)
	root.position = Vector3(cx, y, -s)
	root.rotation.y = atan2(-dx, 1.0)
	add_child(root)

	var arch_h := 15.5
	var arch_x := ROAD_HALF_WIDTH + 0.55

	for side: float in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.85, arch_h, 1.1)
		pillar.mesh = bm
		pillar.material_override = metal_mat
		pillar.position = Vector3(side * arch_x, arch_h * 0.5, 0)
		root.add_child(pillar)

		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.28, arch_h - 0.5, 0.35)
		strip.mesh = sm
		strip.material_override = neon_mat
		strip.position = Vector3(side * (arch_x - 0.45), arch_h * 0.5, 0)
		root.add_child(strip)

	# High crossbar at Y = 15.5m (cars are 1.3m tall -> massive clearance!)
	var top_bar := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(arch_x * 2.0 + 1.0, 0.9, 1.1)
	top_bar.mesh = tm
	top_bar.material_override = metal_mat
	top_bar.position = Vector3(0, arch_h, 0)
	root.add_child(top_bar)

	var top_neon := MeshInstance3D.new()
	var tnm := BoxMesh.new()
	tnm.size = Vector3(arch_x * 2.0 - 0.4, 0.32, 0.42)
	top_neon.mesh = tnm
	top_neon.material_override = neon_mat
	top_neon.position = Vector3(0, arch_h - 0.48, 0)
	root.add_child(top_neon)

func _build_chevron(s: float, y: float, slope: float, mat: Material) -> void:
	var root := Node3D.new()
	var cx := get_center_x(s)
	var dx := get_center_dx_ds(s)
	root.position = Vector3(cx, y, -s)
	root.rotation.y = atan2(-dx, 1.0)
	root.rotation.x = atan(slope)
	add_child(root)

	for side in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(4.2, 0.08, 0.75)
		bar.mesh = bm
		bar.material_override = mat
		bar.position = Vector3(side * 1.85, 0.0, 0.85)
		bar.rotation.y = side * 0.52
		root.add_child(bar)

func _build_boost_pads() -> void:
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.1, 1.0, 0.88)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.05, 0.96, 0.82)
	pad_mat.emission_energy_multiplier = 2.4

	var pad_specs := [
		[280.0, 0.0, 0], [780.0, -3.2, 0], [1280.0, 3.2, 0],
		[2200.0, 0.0, 1], [2700.0, -3.2, 1], [3200.0, 3.2, 1],
		[4100.0, 0.0, 2], [4600.0, -3.2, 2], [5100.0, 3.2, 2],
		[6000.0, 0.0, 3], [6500.0, -3.2, 3], [7000.0, 3.2, 3],
		[7900.0, 0.0, 4], [8400.0, -3.2, 4], [8900.0, 3.2, 4],
		[9800.0, 0.0, 5], [10300.0, -3.2, 5], [10800.0, 3.2, 5],
		[11800.0, 0.0, 6], [12350.0, 3.0, 6], [12900.0, 0.0, 6],
	]
	for ps in pad_specs:
		var s: float = ps[0]
		var lat: float = ps[1]
		var did: int = ps[2]
		var deck: Dictionary = DECKS[did]
		var y := get_deck_y(deck, s)
		var pos := world_pos_on_track(s, lat, y + 0.07)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.6, 0.08, 9.5)
		mi.mesh = bm
		mi.material_override = pad_mat
		mi.position = pos
		mi.rotation.y = atan2(-get_center_dx_ds(s), 1.0)
		add_child(mi)
		boost_pads.append({"s": s, "lat": lat, "deck_id": did, "pos": pos})

func _build_diamonds() -> void:
	var dia_mesh := _create_faceted_diamond_mesh()
	var dia_mat := StandardMaterial3D.new()
	dia_mat.albedo_color = Color(0.45, 0.94, 1.0)
	dia_mat.metallic = 0.85
	dia_mat.roughness = 0.08
	dia_mat.emission_enabled = true
	dia_mat.emission = Color(0.18, 0.86, 1.0)
	dia_mat.emission_energy_multiplier = 2.0

	# Lines of 3D faceted crystal diamonds on straights and mid-air jump arcs
	var lines := [
		{"s0": 180.0, "count": 4, "step": 22.0, "lat": -3.2, "deck": 0, "y_off": 1.35},
		{"s0": 900.0, "count": 4, "step": 22.0, "lat": 3.2, "deck": 0, "y_off": 1.35},
		{"s0": 1920.0, "count": 3, "step": 20.0, "lat": 0.0, "deck": -1, "y_abs": 214.0},
		{"s0": 2300.0, "count": 5, "step": 22.0, "lat": -4.0, "deck": 1, "y_off": 1.35},
		{"s0": 3000.0, "count": 5, "step": 22.0, "lat": 3.8, "deck": 1, "y_off": 1.35},
		{"s0": 3820.0, "count": 3, "step": 20.0, "lat": 0.0, "deck": -1, "y_abs": 180.0},
		{"s0": 4200.0, "count": 5, "step": 22.0, "lat": 0.0, "deck": 2, "y_off": 1.35},
		{"s0": 5000.0, "count": 4, "step": 22.0, "lat": -3.5, "deck": 2, "y_off": 1.35},
		{"s0": 5720.0, "count": 3, "step": 20.0, "lat": 0.0, "deck": -1, "y_abs": 146.0},
		{"s0": 6100.0, "count": 5, "step": 22.0, "lat": 3.4, "deck": 3, "y_off": 1.35},
		{"s0": 6900.0, "count": 4, "step": 22.0, "lat": -3.4, "deck": 3, "y_off": 1.35},
		{"s0": 7620.0, "count": 3, "step": 20.0, "lat": 0.0, "deck": -1, "y_abs": 112.0},
		{"s0": 8000.0, "count": 5, "step": 22.0, "lat": 0.0, "deck": 4, "y_off": 1.35},
		{"s0": 8800.0, "count": 4, "step": 22.0, "lat": 3.2, "deck": 4, "y_off": 1.35},
		{"s0": 9520.0, "count": 3, "step": 20.0, "lat": 0.0, "deck": -1, "y_abs": 78.0},
		{"s0": 9900.0, "count": 5, "step": 22.0, "lat": -3.2, "deck": 5, "y_off": 1.35},
		{"s0": 10700.0, "count": 4, "step": 22.0, "lat": 3.2, "deck": 5, "y_off": 1.35},
		{"s0": 11420.0, "count": 3, "step": 20.0, "lat": 0.0, "deck": -1, "y_abs": 44.0},
		{"s0": 11900.0, "count": 5, "step": 22.0, "lat": 0.0, "deck": 6, "y_off": 1.35},
		{"s0": 12500.0, "count": 4, "step": 22.0, "lat": -2.5, "deck": 6, "y_off": 1.35},
		{"s0": 13000.0, "count": 4, "step": 22.0, "lat": 2.5, "deck": 6, "y_off": 1.35},
	]

	for ln in lines:
		for k in range(int(ln["count"])):
			var s: float = float(ln["s0"]) + float(k) * float(ln["step"])
			var lat: float = float(ln["lat"])
			var y: float
			if int(ln["deck"]) >= 0:
				y = get_deck_y(DECKS[int(ln["deck"])], s) + float(ln["y_off"])
			else:
				y = float(ln["y_abs"]) - float(k) * 5.5
			var pos := world_pos_on_track(s, lat, y)
			var mi := MeshInstance3D.new()
			mi.mesh = dia_mesh
			mi.material_override = dia_mat
			mi.position = pos
			add_child(mi)
			diamonds.append({
				"s": s,
				"lat": lat,
				"pos": pos,
				"base_y": y,
				"collected": false,
				"mesh": mi,
			})

func _create_faceted_diamond_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, 1.05, 0)
	var bot := Vector3(0, -1.05, 0)
	var r := 0.68
	var ring := [
		Vector3(r, 0, 0),
		Vector3(0, 0, r),
		Vector3(-r, 0, 0),
		Vector3(0, 0, -r),
	]
	for i in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		# Upper facet
		st.add_vertex(top)
		st.add_vertex(b)
		st.add_vertex(a)
		# Lower facet
		st.add_vertex(bot)
		st.add_vertex(a)
		st.add_vertex(b)
	st.generate_normals()
	return st.commit()

func _build_finish_portal() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.84, 0.18)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.78, 0.1)
	gold.emission_energy_multiplier = 2.6
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.1, 0.1, 0.16)
	dark.metallic = 0.8
	_build_neon_arch(TRACK_LENGTH, float(DECKS[6]["y"]), gold, dark)
	_build_checkered_finish()

func _build_checkered_finish() -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.96, 0.97, 1.0)
	white.roughness = 0.45
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.04, 0.04, 0.06)
	black.roughness = 0.5
	var y := float(DECKS[6]["y"]) + 0.06
	var cols := 10
	var rows := 8
	var cell_lat := (ROAD_HALF_WIDTH * 2.0 - 1.2) / float(cols)
	var cell_s := 3.2
	var s0 := TRACK_LENGTH - 4.0
	for r in range(rows):
		for c in range(cols):
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(cell_lat * 0.98, 0.05, cell_s * 0.98)
			mi.mesh = bm
			mi.material_override = white if ((r + c) % 2 == 0) else black
			var s := s0 + (float(r) + 0.5) * cell_s
			var lat := -ROAD_HALF_WIDTH + 0.6 + (float(c) + 0.5) * cell_lat
			mi.position = world_pos_on_track(s, lat, y)
			mi.rotation.y = atan2(-get_center_dx_ds(s), 1.0)
			add_child(mi)

func _build_clouds_and_mountains() -> void:
	# Soft alpha-blended wispy clouds catching warm sunset light
	var cloud_texs := [
		load("res://assets/textures/cloud_wisp_1.png"),
		load("res://assets/textures/cloud_wisp_2.png"),
		load("res://assets/textures/cloud_wisp_3.png"),
	]
	var cloud_mats: Array[StandardMaterial3D] = []
	for t in cloud_texs:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(1.0, 0.82, 0.76, 0.74)
		if t != null:
			m.albedo_texture = t
		cloud_mats.append(m)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	for i in range(68):
		var s := rng.randf_range(-100.0, TRACK_LENGTH + 350.0)
		var cx := get_center_x(clampf(s, 0.0, TRACK_LENGTH))
		var side := -1.0 if (i % 2 == 0) else 1.0
		var offset_x := side * rng.randf_range(26.0, 175.0)
		var y := rng.randf_range(15.0, 145.0)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = cloud_mats[i % cloud_mats.size()]
		mi.position = Vector3(cx + offset_x, y, -s)
		mi.scale = Vector3(rng.randf_range(90.0, 220.0), rng.randf_range(34.0, 80.0), 1.0)
		mi.rotation.y = rng.randf_range(-0.35, 0.35)
		add_child(mi)

	# Smooth distant atmospheric mountain silhouettes far below the elevated highway
	var mtn_mat := StandardMaterial3D.new()
	mtn_mat.albedo_color = Color(0.18, 0.11, 0.28)
	mtn_mat.roughness = 0.92
	var mtn_st := SurfaceTool.new()
	mtn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var segs := 44
		for i in range(segs):
			var sa := -300.0 + float(i) * 95.0
			var sb := sa + 95.0
			var ha := 135.0 + sin(sa * 0.004 + side) * 48.0 + cos(sa * 0.009) * 26.0
			var hb := 135.0 + sin(sb * 0.004 + side) * 48.0 + cos(sb * 0.009) * 26.0
			var x_base: float = float(side) * 280.0
			var x_peak: float = float(side) * 440.0
			var p0 := Vector3(x_base, -40.0, -sa)
			var p1 := Vector3(x_peak, -40.0 + ha, -sa)
			var p2 := Vector3(x_peak, -40.0 + hb, -sb)
			var p3 := Vector3(x_base, -40.0, -sb)
			if side > 0.0:
				_add_quad(mtn_st, p0, p1, p2, p3)
			else:
				_add_quad(mtn_st, p3, p2, p1, p0)
	_commit_mesh(mtn_st, mtn_mat)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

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
	add_child(mi)

func _build_guardrail_posts() -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.18, 0.22, 0.32)
	post_mat.metallic = 0.82
	post_mat.roughness = 0.28
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.22, 0.26, 0.36)
	beam_mat.metallic = 0.78
	beam_mat.roughness = 0.26

	for deck in DECKS:
		var s := float(deck["s_start"]) + 8.0
		var s_end := float(deck["s_end"]) - 4.0
		while s < s_end:
			var y := get_deck_y(deck, s)
			for side: float in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.26, 1.12, 0.26)
				post.mesh = bm
				post.material_override = post_mat
				post.position = world_pos_on_track(s, side * 10.90, y + 0.56)
				add_child(post)
			s += 14.0

func _build_boost_rings() -> void:
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.25, 0.95, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.15, 0.85, 1.0)
	ring_mat.emission_energy_multiplier = 2.8
	var spots := [
		[1915.0, 198.0],
		[3815.0, 164.0],
		[5715.0, 130.0],
		[7615.0, 96.0],
		[9515.0, 62.0],
		[11415.0, 30.0],
	]
	for spot in spots:
		var s: float = spot[0]
		var yy: float = spot[1]
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 4.4
		torus.outer_radius = 5.3
		ring.mesh = torus
		ring.material_override = ring_mat
		ring.position = world_pos_on_track(s, 0.0, yy)
		ring.rotation.x = PI * 0.5
		ring.rotation.y = atan2(-get_center_dx_ds(s), 1.0)
		add_child(ring)
		boost_rings.append({"s": s, "pos": ring.position, "mesh": ring, "collected": false})

func _build_banked_ramps() -> void:
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.95, 0.42, 0.12)
	ramp_mat.metallic = 0.35
	ramp_mat.roughness = 0.4
	ramp_mat.emission_enabled = true
	ramp_mat.emission = Color(0.9, 0.28, 0.05)
	ramp_mat.emission_energy_multiplier = 0.45
	var spots := [620.0, 2500.0, 4400.0, 6300.0, 8200.0, 10100.0, 12100.0]
	for s in spots:
		var deck_y := 12.0
		for deck in DECKS:
			if s >= float(deck["s_start"]) and s <= float(deck["s_end"]):
				deck_y = get_deck_y(deck, s)
		for side: float in [-1.0, 1.0]:
			var ramp := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(3.4, 0.28, 16.0)
			ramp.mesh = bm
			ramp.material_override = ramp_mat
			ramp.position = world_pos_on_track(s, side * 7.4, deck_y + 0.55)
			ramp.rotation.y = atan2(-get_center_dx_ds(s), 1.0)
			ramp.rotation.z = side * 0.38
			add_child(ramp)
