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
		"exhaust_x": 0.38,
		"exhaust_y": 0.40,
		"exhaust_z": 2.48,
		"tail_y": 0.70,
	},
}

var car_id: String = "apex-gt"
var body_pivot: Node3D
var wheel_nodes: Array[Node3D] = []
var front_wheel_nodes: Array[Node3D] = []
var flame_left: Node3D
var flame_right: Node3D
var tail_mat: StandardMaterial3D
var shadow_mesh: MeshInstance3D
var shadow_mat: StandardMaterial3D

var _wheel_spin: float = 0.0
var _flame_time: float = 0.0

func setup(p_car_id: String, custom_paint: Color = Color(-1, -1, -1)) -> void:
	car_id = p_car_id if CAR_SPECS.has(p_car_id) else "apex-gt"
	var spec: Dictionary = CAR_SPECS[car_id]

	for c in get_children():
		c.queue_free()
	wheel_nodes.clear()
	front_wheel_nodes.clear()

	body_pivot = Node3D.new()
	add_child(body_pivot)

	var packed: PackedScene = load(spec["model"])
	if packed != null:
		var inst := packed.instantiate()
		body_pivot.add_child(inst)
		inst.rotation.y = spec["rot_y"]

		# Compute world-space bounds of inst to normalize length & ground Y=0
		var aabb := _compute_aabb(inst)
		var len_z := maxf(0.01, aabb.size.z)
		var scale_f: float = float(spec["target_len"]) / len_z
		inst.scale = Vector3.ONE * scale_f

		var aabb2 := _compute_aabb(inst)
		var center := aabb2.position + aabb2.size * 0.5
		inst.position = Vector3(-center.x, -aabb2.position.y, -center.z)

		var paint_col: Color = custom_paint if custom_paint.r >= 0.0 else spec["paint"]
		_enhance_materials(inst, paint_col, spec["paint_keys"])
		_find_wheels(inst)

	_build_lights_and_flames(spec)
	_build_drop_shadow()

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

func _enhance_materials(root: Node, paint_col: Color, paint_keys: Array) -> void:
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mesh := mi.mesh
			if mesh != null:
				for s in range(mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat is StandardMaterial3D:
						var dup := mat.duplicate() as StandardMaterial3D
						var mname := dup.resource_name.to_lower()
						var is_paint := false
						for k in paint_keys:
							if mname.find(String(k).to_lower()) != -1:
								is_paint = true
								break
						if is_paint:
							dup.albedo_color = paint_col
							dup.metallic = 0.62
							dup.roughness = 0.16
							dup.clearcoat_enabled = true
							dup.clearcoat = 0.92
							dup.clearcoat_roughness = 0.08
						elif mname.find("glass") != -1 or mname.find("window") != -1:
							dup.metallic = 0.25
							dup.roughness = 0.06
						elif mname.find("tail") != -1 or mname.find("redglass") != -1:
							dup.emission_enabled = true
							dup.emission = Color(1.0, 0.12, 0.14)
							dup.emission_energy_multiplier = 2.2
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

func _build_lights_and_flames(spec: Dictionary) -> void:
	# Glowing LED Taillight bar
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
		body_pivot.add_child(tl)

	# Glowing Headlights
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
		body_pivot.add_child(hl)

	# Dual Blue Plasma Nitro Exhaust Flames
	flame_left = _make_flame_node()
	flame_left.position = Vector3(-float(spec["exhaust_x"]), float(spec["exhaust_y"]), ex_z + 0.05)
	body_pivot.add_child(flame_left)

	flame_right = _make_flame_node()
	flame_right.position = Vector3(float(spec["exhaust_x"]), float(spec["exhaust_y"]), ex_z + 0.05)
	body_pivot.add_child(flame_right)

	flame_left.visible = false
	flame_right.visible = false

func _make_flame_node() -> Node3D:
	var root := Node3D.new()
	# Outer electric blue plasma cone
	var outer := MeshInstance3D.new()
	var cone_o := CylinderMesh.new()
	cone_o.top_radius = 0.02
	cone_o.bottom_radius = 0.18
	cone_o.height = 1.9
	cone_o.radial_segments = 12
	outer.mesh = cone_o
	outer.rotation.x = PI * 0.5
	outer.position.z = 0.95
	var mat_o := StandardMaterial3D.new()
	mat_o.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_o.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_o.albedo_color = Color(0.12, 0.68, 1.0, 0.85)
	mat_o.emission_enabled = true
	mat_o.emission = Color(0.15, 0.78, 1.0)
	mat_o.emission_energy_multiplier = 2.8
	outer.material_override = mat_o
	root.add_child(outer)

	# Inner hot white-cyan core
	var inner := MeshInstance3D.new()
	var cone_i := CylinderMesh.new()
	cone_i.top_radius = 0.01
	cone_i.bottom_radius = 0.095
	cone_i.height = 1.25
	cone_i.radial_segments = 10
	inner.mesh = cone_i
	inner.rotation.x = PI * 0.5
	inner.position.z = 0.62
	var mat_i := StandardMaterial3D.new()
	mat_i.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_i.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_i.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_i.albedo_color = Color(0.85, 0.98, 1.0, 0.95)
	inner.material_override = mat_i
	root.add_child(inner)
	return root

func _build_drop_shadow() -> void:
	shadow_mesh = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.8, 5.4)
	shadow_mesh.mesh = q
	shadow_mesh.rotation.x = -PI * 0.5

	# Procedural soft radial oval shadow texture
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var nx := (float(x) - 31.5) / 31.5
			var ny := (float(y) - 31.5) / 31.5
			var d := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.01, 0.01, 0.03, a * 0.78))
	var tex := ImageTexture.create_from_image(img)

	shadow_mat = StandardMaterial3D.new()
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.albedo_texture = tex
	shadow_mat.albedo_color = Color(1, 1, 1, 0.85)
	shadow_mat.no_depth_test = false
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.render_priority = 2
	shadow_mesh.material_override = shadow_mat
	shadow_mesh.top_level = true
	add_child(shadow_mesh)

func update_visuals(dt: float, speed_mps: float, steer_val: float, nitro_active: bool, braking: bool, susp_offset: float, ground_pos: Vector3, ground_normal: Vector3, height_above_ground: float, has_ground: bool) -> void:
	# Subtle chassis body roll & suspension dip
	body_pivot.position.y = susp_offset
	body_pivot.rotation.z = lerpf(body_pivot.rotation.z, -steer_val * 0.095, minf(1.0, dt * 10.0))

	# Spin wheels & steer front wheels
	_wheel_spin += speed_mps * dt * 2.8
	for w in wheel_nodes:
		if is_instance_valid(w):
			w.rotation.x = -_wheel_spin
	for fw in front_wheel_nodes:
		if is_instance_valid(fw):
			fw.rotation.y = lerpf(fw.rotation.y, -steer_val * 0.34, minf(1.0, dt * 14.0))

	# Brake light flare
	if tail_mat != null:
		tail_mat.emission_energy_multiplier = 4.5 if braking else 2.2

	# Dual blue plasma exhaust flames
	if flame_left != null and flame_right != null:
		flame_left.visible = nitro_active
		flame_right.visible = nitro_active
		if nitro_active:
			_flame_time += dt * 36.0
			var pulse := 0.88 + 0.24 * sin(_flame_time)
			var pulse2 := 0.88 + 0.24 * cos(_flame_time * 1.17)
			flame_left.scale = Vector3(1.0, 1.0, pulse * 1.25)
			flame_right.scale = Vector3(1.0, 1.0, pulse2 * 1.25)

	# Dynamic ground drop-shadow projected onto deck below
	if shadow_mesh != null:
		shadow_mesh.visible = has_ground and height_above_ground < 55.0
		if shadow_mesh.visible:
			var h := maxf(0.0, height_above_ground)
			shadow_mesh.global_position = ground_pos + ground_normal * 0.08
			shadow_mesh.global_rotation = Vector3(-PI * 0.5, global_rotation.y, 0.0)
			var sc := clampf(1.0 - h * 0.015, 0.42, 1.0)
			shadow_mesh.scale = Vector3(sc, sc, 1.0)
			shadow_mat.albedo_color.a = clampf(0.88 - h * 0.014, 0.22, 0.88)
