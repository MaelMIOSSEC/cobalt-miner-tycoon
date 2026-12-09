class_name ConveyorMeshBuilder
extends RefCounted

## Génère en 100 % procédural les modules de tapis roulants autonomes à poser à la main
## (fidèles aux modèles Blender : Droit, Virage 90° D/G, Pente montante/descendante).
## Convention : flux entrant aligné sur +Z local, surface de bande à Y = 0.62 m, pieds sur Y = 0.0.

const AUTOMATION_CONFIG: Script = preload("res://scripts/data/automation_config.gd")


static func build_conveyor(parent: Node3D, conv_type: int, ghost_mat: Material = null) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "ConveyorVisual"
	parent.add_child(root)

	var mat_steel_dark: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.11, 0.13, 0.16), 0.42, 0.85)
	var mat_yellow: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.92, 0.68, 0.08), 0.34, 0.18)
	var mat_chrome: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.74, 0.78, 0.84), 0.22, 0.94)
	var mat_rubber: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.08, 0.09, 0.10), 0.82, 0.02)
	var mat_cobalt_glow: StandardMaterial3D = _make_emissive_mat(Color(0.06, 0.48, 1.0), Color(0.04, 0.42, 1.0), 2.5)
	var use_cobalt: Material = ghost_mat if ghost_mat != null else mat_cobalt_glow

	var mats: Dictionary = {
		"steel": mat_steel_dark,
		"yellow": mat_yellow,
		"chrome": mat_chrome,
		"rubber": mat_rubber,
		"cobalt": use_cobalt,
	}

	match conv_type:
		0: # STRAIGHT
			_build_straight(root, mats)
		1: # CURVE_RIGHT (+Z -> -X)
			_build_curve(root, mats, true)
		2: # CURVE_LEFT (+Z -> +X)
			_build_curve(root, mats, false)
		3: # RAMP_UP (Y 0.62 -> 1.22)
			_build_ramp(root, mats, true)
		4: # RAMP_DOWN (Y 1.22 -> 0.62)
			_build_ramp(root, mats, false)
		_:
			_build_straight(root, mats)

	return {
		"root": root,
		"cobalt_mat": mat_cobalt_glow,
	}


static func _build_straight(root: Node3D, mats: Dictionary) -> void:
	var length: float = 2.0
	var belt_w: float = 0.62
	var belt_y: float = 0.62
	var rail_x: float = 0.35

	# Connecteurs magnétiques universels entrée (Z=0) et sortie (Z=2.0)
	_add_snap_port(root, Vector3(0.0, belt_y, 0.0), 0.0, false, mats)
	_add_snap_port(root, Vector3(0.0, belt_y, length), 0.0, true, mats)

	# Rails acier, garde-corps jaunes, poignées latérales, flèches latérales et patins au sol
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(sx * rail_x, 0.55, length * 0.5), Vector3(0.08, 0.18, length - 0.06), mats["steel"])
		_add_box(root, Vector3(sx * (rail_x + 0.015), 0.455, length * 0.5), Vector3(0.11, 0.025, length - 0.06), mats["steel"])
		_add_box(root, Vector3(sx * rail_x, 0.71, length * 0.5), Vector3(0.055, 0.14, length - 0.08), mats["yellow"])
		_add_box(root, Vector3(sx * (rail_x + 0.01), 0.785, length * 0.5), Vector3(0.08, 0.025, length - 0.06), mats["yellow"])
		# Patin longitudinal bas
		_add_box(root, Vector3(sx * rail_x, 0.05, length * 0.5), Vector3(0.065, 0.05, 1.46), mats["steel"])
		# Poignée de manutention latérale
		_add_carry_handle(root, Vector3(sx * (rail_x + 0.028), 0.71, length * 0.5), 0.0, 0.0, sx, mats["chrome"])
		# Flèches directionnelles sur les flancs
		for az: float in [0.42, 1.58]:
			_add_side_arrow(root, Vector3(sx * (rail_x + 0.036), 0.71, az), 0.0, 0.0, mats["cobalt"])
		# Bandeaux LED Cobalt
		for cz: float in [0.55, 1.45]:
			_add_box(root, Vector3(sx * (rail_x + 0.044), 0.55, cz), Vector3(0.014, 0.026, 0.34), mats["cobalt"])

	# Pieds + traverses sur Y = 0.0
	for lz: float in [0.28, 1.72]:
		_add_box(root, Vector3(0.0, 0.48, lz), Vector3(rail_x * 2.0, 0.07, 0.07), mats["steel"])
		_add_box(root, Vector3(0.0, 0.14, lz), Vector3(rail_x * 2.0 - 0.06, 0.05, 0.05), mats["steel"])
		for sx: float in [-1.0, 1.0]:
			_add_box(root, Vector3(sx * rail_x, 0.25, lz), Vector3(0.075, 0.42, 0.075), mats["steel"])
			_add_box(root, Vector3(sx * rail_x, 0.02, lz), Vector3(0.18, 0.04, 0.18), mats["steel"])

	# Micro-moteur autonome intégré
	_add_micro_motor(root, Vector3(-rail_x, 0.48, 0.36), 0.0, mats)

	# Rouleaux d'extrémité chromés
	for rz: float in [0.08, length - 0.08]:
		_add_cylinder(root, Vector3(0.0, 0.58, rz), 0.055, 0.055, belt_w + 0.06, mats["chrome"], Vector3(0.0, 0.0, PI * 0.5))

	# Bande caoutchouc + tasseaux transversaux
	_add_box(root, Vector3(0.0, 0.58, length * 0.5), Vector3(belt_w, 0.08, length - 0.10), mats["rubber"])
	for i: int in range(8):
		var cz: float = 0.18 + float(i) * ((length - 0.36) / 7.0)
		_add_box(root, Vector3(0.0, belt_y + 0.008, cz), Vector3(belt_w - 0.04, 0.016, 0.028), mats["rubber"])

	# Chevrons lumineux Cobalt sur le dessus de la bande
	for cz: float in [0.48, 1.00, 1.52]:
		_add_top_chevron(root, Vector3(0.0, belt_y + 0.005, cz), Vector3.ZERO, mats["cobalt"])


static func _build_curve(root: Node3D, mats: Dictionary, turn_right: bool) -> void:
	var radius: float = 1.20
	var belt_half: float = 0.31
	var belt_y: float = 0.62
	var rail_in: float = radius - 0.35
	var rail_out: float = radius + 0.35
	var cx: float = -radius if turn_right else radius
	var t0: float = 0.0 if turn_right else PI
	var t1: float = PI * 0.5

	# Connecteurs entrée (0, 0.62, 0) face +Z et sortie (±R, 0.62, R) face ∓X
	_add_snap_port(root, Vector3(0.0, belt_y, 0.0), 0.0, false, mats)
	var out_pos: Vector3 = Vector3(-radius if turn_right else radius, belt_y, radius)
	var out_yaw: float = -PI * 0.5 if turn_right else PI * 0.5
	_add_snap_port(root, out_pos, out_yaw, true, mats)

	# Bandes & rails courbes en ArrayMesh propre
	_add_arc_mesh(root, cx, 0.0, radius - belt_half, radius + belt_half, 0.54, belt_y, t0, t1, 14, mats["rubber"])
	_add_arc_mesh(root, cx, 0.0, rail_in - 0.04, rail_in + 0.04, 0.46, 0.64, t0, t1, 14, mats["steel"])
	_add_arc_mesh(root, cx, 0.0, rail_out - 0.04, rail_out + 0.04, 0.46, 0.64, t0, t1, 14, mats["steel"])
	_add_arc_mesh(root, cx, 0.0, rail_in - 0.028, rail_in + 0.028, 0.64, 0.78, t0, t1, 14, mats["yellow"])
	_add_arc_mesh(root, cx, 0.0, rail_out - 0.028, rail_out + 0.028, 0.64, 0.78, t0, t1, 14, mats["yellow"])
	# Patins courbes au sol
	var sa: float = lerpf(t0, t1, 0.14)
	var sb: float = lerpf(t0, t1, 0.86)
	_add_arc_mesh(root, cx, 0.0, rail_in - 0.032, rail_in + 0.032, 0.025, 0.075, sa, sb, 10, mats["steel"])
	_add_arc_mesh(root, cx, 0.0, rail_out - 0.032, rail_out + 0.032, 0.025, 0.075, sa, sb, 10, mats["steel"])
	# Bandeaux LED Cobalt sur courbes
	_add_arc_mesh(root, cx, 0.0, rail_out + 0.038, rail_out + 0.052, 0.535, 0.565, lerpf(t0, t1, 0.18), lerpf(t0, t1, 0.45), 6, mats["cobalt"])
	_add_arc_mesh(root, cx, 0.0, rail_out + 0.038, rail_out + 0.052, 0.535, 0.565, lerpf(t0, t1, 0.55), lerpf(t0, t1, 0.82), 6, mats["cobalt"])

	# Pieds de support radiaux posés sur Y = 0.0
	for frac: float in [0.14, 0.50, 0.86]:
		var th: float = lerpf(t0, t1, frac)
		var ct: float = cos(th)
		var st: float = sin(th)
		var flow_yaw: float = (-th) if turn_right else (PI - th)
		var mx: float = cx + radius * ct
		var mz: float = radius * st
		_add_box(root, Vector3(mx, 0.48, mz), Vector3(0.72, 0.07, 0.07), mats["steel"], Vector3(0.0, flow_yaw, 0.0))
		_add_box(root, Vector3(mx, 0.14, mz), Vector3(0.68, 0.05, 0.05), mats["steel"], Vector3(0.0, flow_yaw, 0.0))
		for rr: float in [rail_in, rail_out]:
			var lx: float = cx + rr * ct
			var lz: float = rr * st
			_add_box(root, Vector3(lx, 0.25, lz), Vector3(0.075, 0.42, 0.075), mats["steel"], Vector3(0.0, flow_yaw, 0.0))
			_add_box(root, Vector3(lx, 0.02, lz), Vector3(0.18, 0.04, 0.18), mats["steel"], Vector3(0.0, flow_yaw, 0.0))

	# Micro-moteur & poignée latérale au milieu de la courbe
	var th_mid: float = lerpf(t0, t1, 0.50)
	var mid_flow_yaw: float = (-th_mid) if turn_right else (PI - th_mid)
	_add_micro_motor(root, Vector3(cx + rail_in * cos(th_mid), 0.48, rail_in * sin(th_mid)), mid_flow_yaw, mats)
	var outer_side: float = 1.0 if turn_right else -1.0
	_add_carry_handle(
		root,
		Vector3(cx + (rail_out + 0.028) * cos(th_mid), 0.71, (rail_out + 0.028) * sin(th_mid)),
		mid_flow_yaw,
		0.0,
		outer_side,
		mats["chrome"]
	)

	# Tasseaux radiaux + chevrons Cobalt sur le dessus
	for i: int in range(8):
		var frac: float = 0.08 + float(i) * (0.84 / 7.0)
		var th: float = lerpf(t0, t1, frac)
		var flow_yaw: float = (-th) if turn_right else (PI - th)
		_add_box(root, Vector3(cx + radius * cos(th), belt_y + 0.008, radius * sin(th)), Vector3(belt_half * 2.0 - 0.04, 0.016, 0.026), mats["rubber"], Vector3(0.0, flow_yaw, 0.0))

	for frac: float in [0.25, 0.50, 0.75]:
		var th: float = lerpf(t0, t1, frac)
		var flow_yaw: float = (-th) if turn_right else (PI - th)
		_add_top_chevron(root, Vector3(cx + radius * cos(th), belt_y + 0.005, radius * sin(th)), Vector3(0.0, flow_yaw, 0.0), mats["cobalt"])


static func _build_ramp(root: Node3D, mats: Dictionary, going_up: bool) -> void:
	var length: float = 2.0
	var y0: float = 0.62 if going_up else 1.22
	var y1: float = 1.22 if going_up else 0.62
	var dy: float = y1 - y0
	var slope_len: float = sqrt((length - 0.12) * (length - 0.12) + dy * dy)
	# En Godot : rotation X négative lève l'axe +Z vers +Y
	var pitch: float = -atan2(dy, length - 0.12)
	var mid_z: float = length * 0.5
	var mid_y: float = (y0 + y1) * 0.5
	var belt_w: float = 0.62
	var rail_x: float = 0.35

	# Connecteurs horizontaux à l'entrée et à la sortie
	_add_snap_port(root, Vector3(0.0, y0, 0.0), 0.0, false, mats)
	_add_snap_port(root, Vector3(0.0, y1, length), 0.0, true, mats)

	# Rails inclinés, garde-corps jaunes, poignées et flèches
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(sx * rail_x, mid_y - 0.07, mid_z), Vector3(0.08, 0.18, slope_len), mats["steel"], Vector3(pitch, 0.0, 0.0))
		_add_box(root, Vector3(sx * rail_x, mid_y + 0.09, mid_z), Vector3(0.055, 0.15, slope_len - 0.02), mats["yellow"], Vector3(pitch, 0.0, 0.0))
		_add_box(root, Vector3(sx * (rail_x + 0.01), mid_y + 0.168, mid_z), Vector3(0.08, 0.025, slope_len), mats["yellow"], Vector3(pitch, 0.0, 0.0))
		_add_box(root, Vector3(sx * rail_x, 0.05, mid_z), Vector3(0.065, 0.05, 1.46), mats["steel"])
		_add_carry_handle(root, Vector3(sx * (rail_x + 0.028), mid_y + 0.09, mid_z), 0.0, pitch, sx, mats["chrome"])
		for frac: float in [0.25, 0.75]:
			var az: float = length * frac
			var ay: float = lerpf(y0, y1, frac)
			_add_side_arrow(root, Vector3(sx * (rail_x + 0.036), ay + 0.09, az), 0.0, pitch, mats["cobalt"])
			_add_box(root, Vector3(sx * (rail_x + 0.044), ay - 0.07, az), Vector3(0.014, 0.026, 0.34), mats["cobalt"], Vector3(pitch, 0.0, 0.0))

	# Pieds adaptés à la pente (court d'un côté, grand contreventé de l'autre)
	for lz: float in [0.28, 1.72]:
		var frac: float = lz / length
		var y_rail: float = lerpf(y0, y1, frac) - 0.15
		var leg_h: float = maxf(0.18, y_rail - 0.04)
		for sx: float in [-1.0, 1.0]:
			_add_box(root, Vector3(sx * rail_x, 0.04 + leg_h * 0.5, lz), Vector3(0.075, leg_h, 0.075), mats["steel"])
			_add_box(root, Vector3(sx * rail_x, 0.02, lz), Vector3(0.18, 0.04, 0.18), mats["steel"])
		_add_box(root, Vector3(0.0, 0.14, lz), Vector3(rail_x * 2.0 - 0.06, 0.05, 0.05), mats["steel"])
		_add_box(root, Vector3(0.0, y_rail + 0.02, lz), Vector3(rail_x * 2.0, 0.07, 0.07), mats["steel"])
		if leg_h > 0.7:
			_add_box(root, Vector3(0.0, 0.56, lz), Vector3(rail_x * 2.0 - 0.06, 0.05, 0.05), mats["steel"])

	# Micro-moteur autonome
	_add_micro_motor(root, Vector3(-rail_x, minf(y0, y1) - 0.10, 0.42 if going_up else 1.58), 0.0, mats)

	# Rouleaux d'extrémité
	_add_cylinder(root, Vector3(0.0, y0 - 0.04, 0.08), 0.055, 0.055, belt_w + 0.06, mats["chrome"], Vector3(0.0, 0.0, PI * 0.5))
	_add_cylinder(root, Vector3(0.0, y1 - 0.04, length - 0.08), 0.055, 0.055, belt_w + 0.06, mats["chrome"], Vector3(0.0, 0.0, PI * 0.5))

	# Bande inclinée + tasseaux antidérapants renforcés + chevrons Cobalt
	_add_box(root, Vector3(0.0, mid_y - 0.04, mid_z), Vector3(belt_w, 0.08, slope_len), mats["rubber"], Vector3(pitch, 0.0, 0.0))
	for i: int in range(9):
		var frac: float = 0.08 + float(i) * (0.84 / 8.0)
		_add_box(root, Vector3(0.0, lerpf(y0, y1, frac) + 0.015, length * frac), Vector3(belt_w - 0.04, 0.03, 0.032), mats["rubber"], Vector3(pitch, 0.0, 0.0))
	for frac: float in [0.25, 0.50, 0.75]:
		_add_top_chevron(root, Vector3(0.0, lerpf(y0, y1, frac) + 0.006, length * frac), Vector3(pitch, 0.0, 0.0), mats["cobalt"])


static func _add_snap_port(parent: Node3D, origin: Vector3, yaw: float, is_outlet: bool, mats: Dictionary) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = origin
	holder.rotation.y = yaw
	parent.add_child(holder)

	var dir_s: float = 1.0 if is_outlet else -1.0
	_add_box(holder, Vector3(0.0, -0.14, 0.0), Vector3(0.86, 0.055, 0.06), mats["steel"])
	_add_box(holder, Vector3(0.0, -0.14, dir_s * 0.034), Vector3(0.54, 0.024, 0.016), mats["cobalt"])
	for sx: float in [-1.0, 1.0]:
		_add_box(holder, Vector3(sx * 0.405, -0.02, 0.0), Vector3(0.065, 0.25, 0.065), mats["steel"])
		if is_outlet:
			_add_cylinder(holder, Vector3(sx * 0.405, -0.04, 0.055), 0.018, 0.018, 0.06, mats["chrome"], Vector3(PI * 0.5, 0.0, 0.0))
			_add_box(holder, Vector3(sx * 0.442, -0.04, 0.02), Vector3(0.016, 0.075, 0.055), mats["cobalt"])
		else:
			_add_box(holder, Vector3(sx * 0.405, -0.04, -0.038), Vector3(0.055, 0.075, 0.035), mats["chrome"])
			_add_box(holder, Vector3(sx * 0.442, -0.04, -0.02), Vector3(0.016, 0.075, 0.055), mats["cobalt"])


static func _add_micro_motor(parent: Node3D, pos: Vector3, yaw: float, mats: Dictionary) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	_add_box(holder, Vector3(-0.05, 0.0, 0.0), Vector3(0.10, 0.11, 0.20), mats["steel"])
	_add_cylinder(holder, Vector3(-0.16, 0.0, 0.0), 0.075, 0.075, 0.22, mats["steel"], Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(holder, Vector3(-0.15, 0.085, 0.0), Vector3(0.09, 0.05, 0.11), mats["yellow"])
	_add_box(holder, Vector3(-0.20, 0.085, 0.0), Vector3(0.014, 0.022, 0.045), mats["cobalt"])


static func _add_carry_handle(parent: Node3D, pos: Vector3, yaw: float, pitch: float, side: float, mat: Material) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(holder)
	for dz: float in [-0.11, 0.11]:
		_add_box(holder, Vector3(side * 0.028, 0.0, dz), Vector3(0.056, 0.022, 0.022), mat)
	_add_box(holder, Vector3(side * 0.052, 0.0, 0.0), Vector3(0.022, 0.024, 0.25), mat)


static func _add_top_chevron(parent: Node3D, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation = rot
	parent.add_child(holder)
	var angle: float = deg_to_rad(32.0)
	for sx: float in [-1.0, 1.0]:
		_add_box(holder, Vector3(sx * 0.042, 0.0, 0.0), Vector3(0.024, 0.010, 0.15), mat, Vector3(0.0, sx * angle, 0.0))


static func _add_side_arrow(parent: Node3D, pos: Vector3, yaw: float, pitch: float, mat: Material) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(holder)
	var angle: float = deg_to_rad(32.0)
	for sy: float in [-1.0, 1.0]:
		_add_box(holder, Vector3(0.0, sy * 0.024, 0.0), Vector3(0.014, 0.018, 0.088), mat, Vector3(sy * angle, 0.0, 0.0))


static func _add_arc_mesh(
	parent: Node3D,
	cx: float,
	cz: float,
	r_in: float,
	r_out: float,
	y_bot: float,
	y_top: float,
	t0: float,
	t1: float,
	segs: int,
	mat: Material
) -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var rings: Array = []

	for i: int in range(segs + 1):
		var th: float = lerpf(t0, t1, float(i) / float(segs))
		var ct: float = cos(th)
		var st: float = sin(th)
		var p0: Vector3 = Vector3(cx + r_in * ct, y_bot, cz + r_in * st)
		var p1: Vector3 = Vector3(cx + r_out * ct, y_bot, cz + r_out * st)
		var p2: Vector3 = Vector3(cx + r_out * ct, y_top, cz + r_out * st)
		var p3: Vector3 = Vector3(cx + r_in * ct, y_top, cz + r_in * st)
		rings.append([p0, p1, p2, p3])

	var flip: bool = t1 > t0
	for i: int in range(segs):
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		if not flip:
			_push_quad(verts, normals, a[0], a[1], b[1], b[0]) # bottom
			_push_quad(verts, normals, a[1], a[2], b[2], b[1]) # outer
			_push_quad(verts, normals, a[2], a[3], b[3], b[2]) # top
			_push_quad(verts, normals, a[3], a[0], b[0], b[3]) # inner
		else:
			_push_quad(verts, normals, b[0], b[1], a[1], a[0])
			_push_quad(verts, normals, b[1], b[2], a[2], a[1])
			_push_quad(verts, normals, b[2], b[3], a[3], a[2])
			_push_quad(verts, normals, b[3], b[0], a[0], a[3])

	# End caps
	var r0: Array = rings[0]
	var rn: Array = rings[segs]
	if not flip:
		_push_quad(verts, normals, r0[0], r0[3], r0[2], r0[1])
		_push_quad(verts, normals, rn[0], rn[1], rn[2], rn[3])
	else:
		_push_quad(verts, normals, r0[0], r0[1], r0[2], r0[3])
		_push_quad(verts, normals, rn[0], rn[3], rn[2], rn[1])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


static func _push_quad(verts: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	verts.append(a)
	verts.append(b)
	verts.append(c)
	normals.append(n)
	normals.append(n)
	normals.append(n)
	verts.append(a)
	verts.append(c)
	verts.append(d)
	normals.append(n)
	normals.append(n)
	normals.append(n)


static func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat


static func _make_emissive_mat(col: Color, em_col: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.2
	mat.metallic = 0.1
	mat.emission_enabled = true
	mat.emission = em_col
	mat.emission_energy_multiplier = energy
	return mat


static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cylinder(
	parent: Node3D,
	pos: Vector3,
	top_r: float,
	bot_r: float,
	height: float,
	mat: Material,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi
