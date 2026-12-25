extends Node3D
class_name CarVisual

const CAR_SPECS := {
	"apex-gt": {
		"name": "APEX GT",
		"model": "res://assets/models/ferrari.glb",
		"target_len": 4.88,
		"rot_y": 0.0,
		"paint": Color(0.92, 0.09, 0.14),
		"paint_keys": ["body_color", "paint", "red"],
		"rim_keys": ["metal_gray", "metal_chrome", "rim", "wheel"],
		"exhaust_x": 0.42,
		"exhaust_y": 0.38,
		"exhaust_z": 2.38,
		"tail_y": 0.72,
	},
	"viper-muscle": {
		"name": "VIPER MUSCLE",
		"model": "res://assets/models/dodge-challenger-srt.glb",
		"target_len": 5.02,
		"rot_y": PI,
		"paint": Color(0.06, 0.68, 0.96),
		"paint_keys": ["carosserie", "body", "paint"],
		"rim_keys": ["rims_black", "rim", "wheel"],
		"exhaust_x": 0.52,
		"exhaust_y": 0.34,
		"exhaust_z": 2.48,
		"tail_y": 0.78,
	},
	"hyper-nova": {
		"name": "HYPER NOVA",
		"model": "res://assets/models/chevrolet-corvette-c8.glb",
		"target_len": 4.92,
		"rot_y": 0.0,
		"paint": Color(0.95, 0.15, 0.68),
		"paint_keys": ["body_color", "body", "paint"],
		"rim_keys": ["rim", "wheel", "mat_supergt.209"],
		"exhaust_x": 0.46,
		"exhaust_y": 0.38,
		"exhaust_z": 2.42,
		"tail_y": 0.72,
	},
	"baja-trophy": {
		"name": "BAJA TROPHY",
		"model": "res://assets/models/ford-ranger.glb",
		"target_len": 5.32,
		"rot_y": PI,
		"paint": Color(0.98, 0.56, 0.08),
		"paint_keys": ["carpaint", "body", "paint"],
		"rim_keys": ["black_rim", "rim", "chrome", "wheel"],
		"exhaust_x": 0.54,
		"exhaust_y": 0.46,
		"exhaust_z": 2.62,
		"tail_y": 0.98,
	},
	"solaris-x": {
		"name": "SOLARIS X",
		"model": "res://assets/models/lamborghini-aventador-lp750-4.glb",
		"target_len": 5.04,
		"rot_y": 0.0,
		"paint": Color(0.98, 0.80, 0.12),
		"paint_keys": ["body_colour", "body", "paint"],
		"rim_keys": ["rim", "wheel", "brake_disc", "calipers"],
		"exhaust_x": 0.38,
		"exhaust_y": 0.40,
		"exhaust_z": 2.48,
		"tail_y": 0.70,
	},
}

var car_id: String = "apex-gt"
var body_pivot: Node3D
var flip_pivot: Node3D
var wheel_nodes: Array[Node3D] = []
var front_wheel_nodes: Array[Node3D] = []
var flame_left: Node3D
var flame_right: Node3D
var flame_outer_mats: Array[StandardMaterial3D] = []
var flame_inner_mats: Array[StandardMaterial3D] = []
var paint_mats: Array[StandardMaterial3D] = []
var rim_mats: Array[StandardMaterial3D] = []
var tail_mat: StandardMaterial3D
var underglow_mesh: MeshInstance3D
var underglow_mat: StandardMaterial3D
var underglow_light: OmniLight3D
var shadow_mesh: MeshInstance3D
var shadow_mat: StandardMaterial3D
var drift_smoke: Node3D

var half_len: float = 2.45
var half_wid: float = 1.15
var model_height: float = 1.35

var _wheel_spin: float = 0.0
var _flame_time: float = 0.0
var _smoke_time: float = 0.0

func setup(
	p_car_id: String,
	custom_paint: Color = Color(-1, -1, -1),
	flame_col: Color = Color(0.10, 0.78, 1.0),
	underglow_col: Color = Color(0.06, 0.88, 1.0, 1.0),
	rim_col: Color = Color(0.86, 0.89, 0.94)
) -> void:
	car_id = p_car_id if CAR_SPECS.has(p_car_id) else "apex-gt"
	var spec: Dictionary = CAR_SPECS[car_id]

	for c in get_children():
		c.queue_free()
	wheel_nodes.clear()
	front_wheel_nodes.clear()
	flame_outer_mats.clear()
	flame_inner_mats.clear()
	paint_mats.clear()
	rim_mats.clear()

	body_pivot = Node3D.new()
	add_child(body_pivot)

	flip_pivot = Node3D.new()
	flip_pivot.position = Vector3(0.0, 0.72, 0.0)
	body_pivot.add_child(flip_pivot)

	var model_holder := Node3D.new()
	model_holder.position = Vector3(0.0, -0.72, 0.0)
	flip_pivot.add_child(model_holder)

	var packed: PackedScene = load(spec["model"])
	if packed != null:
		var inst := packed.instantiate()
		model_holder.add_child(inst)
		inst.rotation.y = spec["rot_y"]

		var aabb := _compute_aabb(inst)
		var len_z := maxf(0.01, aabb.size.z)
		var scale_f: float = float(spec["target_len"]) / len_z
		inst.scale = Vector3.ONE * scale_f

		var aabb2 := _compute_aabb(inst)
		var center := aabb2.position + aabb2.size * 0.5
		# Ground tires cleanly at Y = +0.035 so no car ever clips asphalt
		inst.position = Vector3(-center.x, -aabb2.position.y + 0.035, -center.z)
		half_len = aabb2.size.z * 0.5
		half_wid = aabb2.size.x * 0.5
		model_height = aabb2.size.y

		var paint_col: Color = custom_paint if custom_paint.r >= 0.0 else spec["paint"]
		_enhance_materials(inst, paint_col, rim_col, spec["paint_keys"], spec["rim_keys"])
		_find_wheels(inst)

	_build_lights_and_flames(spec, model_holder, flame_col)
	_build_underglow(model_holder, underglow_col)
	_build_drift_smoke(model_holder, spec)
	_build_drop_shadow()

func apply_customization(paint_col: Color, flame_col: Color, underglow_col: Color, rim_col: Color) -> void:
	for pm in paint_mats:
		if is_instance_valid(pm):
			pm.albedo_color = paint_col
			pm.emission = paint_col * 0.16
	for rm in rim_mats:
		if is_instance_valid(rm):
			rm.albedo_color = rim_col
			if rim_col.b > 0.85 and rim_col.r < 0.3:
				rm.emission_enabled = true
				rm.emission = rim_col * 0.55
			else:
				rm.emission_enabled = false
	for om in flame_outer_mats:
		if is_instance_valid(om):
			om.albedo_color = Color(flame_col.r, flame_col.g, flame_col.b, 0.88)
	for im in flame_inner_mats:
		if is_instance_valid(im):
			im.albedo_color = Color(
				minf(1.0, flame_col.r + 0.45),
				minf(1.0, flame_col.g + 0.45),
				minf(1.0, flame_col.b + 0.45),
				0.96
			)
	_update_underglow_color(underglow_col)

func get_world_min_y() -> float:
	if body_pivot == null:
		return global_position.y
	return global_position.y + body_pivot.position.y

func _compute_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var local_aabb := mi.mesh.get_aabb()
				var xf := _relative_transform(mi, root.get_parent())
				var transformed := _transform_aabb(local_aabb, xf)
				if first:
					result = transformed
					first = false
				else:
					result = result.merge(transformed)
		for ch in n.get_children():
			stack.append(ch)
	return result

func _relative_transform(node: Node3D, stop_parent: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != stop_parent:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _transform_aabb(a: AABB, xf: Transform3D) -> AABB:
	var pts := [
		Vector3(a.position.x, a.position.y, a.position.z),
		Vector3(a.end.x, a.position.y, a.position.z),
		Vector3(a.position.x, a.end.y, a.position.z),
		Vector3(a.position.x, a.position.y, a.end.z),
		Vector3(a.end.x, a.end.y, a.position.z),
		Vector3(a.end.x, a.position.y, a.end.z),
		Vector3(a.position.x, a.end.y, a.end.z),
		Vector3(a.end.x, a.end.y, a.end.z),
	]
	var out := AABB(xf * pts[0], Vector3.ZERO)
	for i in range(1, pts.size()):
		out = out.expand(xf * pts[i])
	return out

func _enhance_materials(root: Node, paint_col: Color, rim_col: Color, paint_keys: Array, rim_keys: Array) -> void:
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var node_name := mi.name.to_lower()
				for s in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat is StandardMaterial3D:
						var dup := mat.duplicate() as StandardMaterial3D
						var mname := dup.resource_name.to_lower()
						var is_paint := false
						for k in paint_keys:
							if mname.find(str(k)) != -1:
								is_paint = true
								break
						var is_rim := false
						if not is_paint and mname.find("tire") == -1 and mname.find("tyre") == -1:
							for rk in rim_keys:
								if mname.find(str(rk)) != -1:
									is_rim = true
									break
						if is_paint:
							dup.albedo_texture = null
							dup.albedo_color = paint_col
							dup.metallic = 0.72
							dup.roughness = 0.17
							dup.clearcoat_enabled = true
							dup.clearcoat = 0.85
							dup.clearcoat_roughness = 0.08
							dup.emission_enabled = true
							dup.emission = paint_col * 0.16
							dup.emission_energy_multiplier = 0.65
							paint_mats.append(dup)
						elif is_rim:
							dup.albedo_texture = null
							dup.albedo_color = rim_col
							dup.metallic = 0.86
							dup.roughness = 0.22
							if rim_col.b > 0.85 and rim_col.r < 0.3:
								dup.emission_enabled = true
								dup.emission = rim_col * 0.55
							rim_mats.append(dup)
						elif mname.find("glass") != -1 or mname.find("window") != -1 or node_name.find("glass") != -1:
							dup.metallic = 0.25
							dup.roughness = 0.08
						elif mname.find("tail") != -1 or mname.find("light_red") != -1 or mname.find("redglass") != -1:
							dup.emission_enabled = true
							dup.emission = Color(1.0, 0.12, 0.12)
							dup.emission_energy_multiplier = 2.4
						mi.set_surface_override_material(s, dup)
		for ch in n.get_children():
			stack.append(ch)

func _find_wheels(root: Node) -> void:
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is Node3D:
			var lname := n.name.to_lower()
			if lname.find("wheel") != -1 and lname.find("steering") == -1:
				if not wheel_nodes.has(n):
					wheel_nodes.append(n)
					if lname.find("fl") != -1 or lname.find("fr") != -1 or lname.find("front") != -1:
						front_wheel_nodes.append(n)
		for ch in n.get_children():
			stack.append(ch)

func _build_lights_and_flames(spec: Dictionary, holder: Node3D, flame_col: Color) -> void:
	tail_mat = StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.1, 0.12)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.08, 0.1)
	tail_mat.emission_energy_multiplier = 2.4

	var ex_z: float = float(spec["exhaust_z"])
	var ty: float = float(spec["tail_y"])
	for side in [-1.0, 1.0]:
		var tl := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.46, 0.11, 0.08)
		tl.mesh = box
		tl.material_override = tail_mat
		tl.position = Vector3(side * 0.62, ty, ex_z - 0.02)
		holder.add_child(tl)

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.98, 0.9)
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.95, 0.97, 1.0)
	head_mat.emission_energy_multiplier = 2.2
	for side in [-1.0, 1.0]:
		var hl := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.38, 0.10, 0.08)
		hl.mesh = box
		hl.material_override = head_mat
		hl.position = Vector3(side * 0.66, ty - 0.08, -ex_z + 0.06)
		holder.add_child(hl)

	flame_left = _make_flame_node(flame_col)
	flame_left.position = Vector3(-float(spec["exhaust_x"]), float(spec["exhaust_y"]), ex_z + 0.05)
	holder.add_child(flame_left)

	flame_right = _make_flame_node(flame_col)
	flame_right.position = Vector3(float(spec["exhaust_x"]), float(spec["exhaust_y"]), ex_z + 0.05)
	holder.add_child(flame_right)

func _make_flame_node(flame_col: Color) -> Node3D:
	var root := Node3D.new()
	var outer := MeshInstance3D.new()
	var oc := CylinderMesh.new()
	oc.top_radius = 0.01
	oc.bottom_radius = 0.24
	oc.height = 2.85
	oc.radial_segments = 12
	outer.mesh = oc
	outer.rotation.x = PI * 0.5
	outer.position.z = 1.42
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	om.albedo_color = Color(flame_col.r, flame_col.g, flame_col.b, 0.88)
	outer.material_override = om
	flame_outer_mats.append(om)
	root.add_child(outer)

	var inner := MeshInstance3D.new()
	var ic := CylinderMesh.new()
	ic.top_radius = 0.008
	ic.bottom_radius = 0.13
	ic.height = 1.95
	ic.radial_segments = 10
	inner.mesh = ic
	inner.rotation.x = PI * 0.5
	inner.position.z = 0.96
	var im := StandardMaterial3D.new()
	im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	im.albedo_color = Color(minf(1.0, flame_col.r + 0.45), minf(1.0, flame_col.g + 0.45), minf(1.0, flame_col.b + 0.45), 0.96)
	inner.material_override = im
	flame_inner_mats.append(im)
	root.add_child(inner)
	root.visible = false
	return root

func _build_underglow(holder: Node3D, col: Color) -> void:
	underglow_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(half_wid * 2.15, half_len * 1.92)
	underglow_mesh.mesh = qm
	underglow_mesh.rotation.x = -PI * 0.5
	underglow_mesh.position = Vector3(0.0, 0.10, 0.0)
	underglow_mat = StandardMaterial3D.new()
	underglow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	underglow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	underglow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	underglow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	underglow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	underglow_mat.render_priority = 3
	underglow_mesh.material_override = underglow_mat
	holder.add_child(underglow_mesh)

	underglow_light = OmniLight3D.new()
	underglow_light.position = Vector3(0.0, 0.25, 0.0)
	underglow_light.omni_range = 5.5
	underglow_light.light_energy = 1.6
	holder.add_child(underglow_light)
	_update_underglow_color(col)

func _update_underglow_color(col: Color) -> void:
	var on := col.a > 0.05
	if underglow_mesh != null:
		underglow_mesh.visible = on
	if underglow_light != null:
		underglow_light.visible = on
		if on:
			underglow_light.light_color = Color(col.r, col.g, col.b)
	if underglow_mat != null and on:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for py in range(64):
			for px in range(64):
				var nx := (float(px) - 31.5) / 31.5
				var ny := (float(py) - 31.5) / 31.5
				var d := sqrt(nx * nx + ny * ny)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * 0.58
				img.set_pixel(px, py, Color(col.r, col.g, col.b, a))
		underglow_mat.albedo_texture = ImageTexture.create_from_image(img)
		underglow_mat.albedo_color = Color(1, 1, 1, 1)

func _build_drift_smoke(holder: Node3D, spec: Dictionary) -> void:
	drift_smoke = Node3D.new()
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.88, 0.92, 1.0, 0.42)
	var ex_z: float = float(spec["exhaust_z"])
	for side in [-1.0, 1.0]:
		for i in range(3):
			var puff := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.22 + float(i) * 0.08
			sp.height = sp.radius * 1.6
			puff.mesh = sp
			puff.material_override = sm
			puff.position = Vector3(side * 0.92, 0.24 + float(i) * 0.08, ex_z - 0.55 + float(i) * 0.45)
			drift_smoke.add_child(puff)
	drift_smoke.visible = false
	holder.add_child(drift_smoke)

func _build_drop_shadow() -> void:
	shadow_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(half_wid * 2.45, half_len * 2.35)
	shadow_mesh.mesh = qm
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in range(64):
		for px in range(64):
			var nx := (float(px) - 31.5) / 31.5
			var ny := (float(py) - 31.5) / 31.5
			var d := sqrt(nx * nx * 1.15 + ny * ny * 0.85)
			var a := clampf(1.0 - smoothstep(0.32, 0.98, d), 0.0, 1.0) * 0.72
			img.set_pixel(px, py, Color(0.02, 0.02, 0.06, a))
	var tex := ImageTexture.create_from_image(img)
	shadow_mat = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_texture = tex
	shadow_mat.no_depth_test = false
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.render_priority = 2
	shadow_mesh.material_override = shadow_mat
	shadow_mesh.top_level = true
	add_child(shadow_mesh)

func update_visuals(
	dt: float,
	speed_mps: float,
	steer_val: float,
	nitro_active: bool,
	braking: bool,
	susp_offset: float,
	ground_pos: Vector3,
	ground_normal: Vector3,
	height_above_ground: float,
	has_ground: bool,
	pitch_rad: float = 0.0,
	roll_rad: float = 0.0,
	roll_stunt_rad: float = 0.0,
	pitch_stunt_rad: float = 0.0,
	drifting: bool = false,
	surge_active: bool = false
) -> void:
	var pitch_lift := absf(sin(pitch_rad)) * half_len * 0.42 + absf(sin(roll_rad)) * half_wid * 0.25
	var squash := clampf(1.0 + susp_offset * 0.35, 0.90, 1.04)
	body_pivot.scale = Vector3(1.0 + (1.0 - squash) * 0.22, squash, 1.0)
	body_pivot.position.y = maxf(0.02, pitch_lift + maxf(0.0, susp_offset * 0.28))

	if flip_pivot != null:
		flip_pivot.rotation.z = roll_rad + roll_stunt_rad
		flip_pivot.rotation.x = pitch_stunt_rad

	_wheel_spin += speed_mps * dt * 2.9
	for w in wheel_nodes:
		if is_instance_valid(w):
			w.rotation.x = -_wheel_spin
	for fw in front_wheel_nodes:
		if is_instance_valid(fw):
			fw.rotation.y = lerpf(fw.rotation.y, -steer_val * 0.36, minf(1.0, dt * 15.0))

	if tail_mat != null:
		tail_mat.emission_energy_multiplier = 5.0 if braking else 2.2

	if flame_left != null and flame_right != null:
		var show_flames := nitro_active or surge_active
		flame_left.visible = show_flames
		flame_right.visible = show_flames
		if show_flames:
			_flame_time += dt * (52.0 if surge_active else 38.0)
			var pulse := 0.88 + 0.26 * sin(_flame_time)
			var pulse2 := 0.88 + 0.26 * cos(_flame_time * 1.17)
			var w_sc := 1.45 if surge_active else 1.05
			var l_sc := 2.05 if surge_active else 1.38
			flame_left.scale = Vector3(w_sc, w_sc, pulse * l_sc)
			flame_right.scale = Vector3(w_sc, w_sc, pulse2 * l_sc)

	if drift_smoke != null:
		drift_smoke.visible = drifting and height_above_ground < 0.85
		if drift_smoke.visible:
			_smoke_time += dt * 18.0
			drift_smoke.scale = Vector3(1.0, 0.85 + 0.25 * sin(_smoke_time), 0.9 + 0.2 * cos(_smoke_time))

	if shadow_mesh != null:
		shadow_mesh.visible = has_ground and height_above_ground < 55.0 and ground_normal.y > 0.55
		if shadow_mesh.visible:
			var h := maxf(0.0, height_above_ground)
			shadow_mesh.global_position = ground_pos + ground_normal * 0.09
			shadow_mesh.global_rotation = Vector3(-PI * 0.5, global_rotation.y, 0.0)
			var sc := clampf(1.0 - h * 0.015, 0.42, 1.0)
			shadow_mesh.scale = Vector3(sc, sc, 1.0)
