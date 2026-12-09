class_name VerticalDrillMeshBuilder
extends RefCounted

## Génère en 100 % procédural la foreuse verticale industrielle (style Blender ForeuseVerticale) :
## portique 4 colonnes, stabilisateurs posés sur Y=0, tête hydraulique jaune/cobalt,
## double vérin chrome, double foret hélicoïdal rotatif, gyrophare ambre et port de sortie universel (+Z).


static func build_drill(parent: Node3D, ghost_mat: Material = null) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "VerticalDrillVisual"
	parent.add_child(root)

	var mat_steel_dark: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.11, 0.13, 0.16), 0.42, 0.85)
	var mat_yellow: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.92, 0.68, 0.08), 0.34, 0.18)
	var mat_cobalt_armor: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.08, 0.28, 0.72), 0.28, 0.76)
	var mat_chrome: Material = ghost_mat if ghost_mat != null else _make_mat(Color(0.74, 0.78, 0.84), 0.22, 0.94)
	var mat_cobalt_glow: StandardMaterial3D = _make_emissive_mat(Color(0.06, 0.48, 1.0), Color(0.05, 0.44, 1.0), 2.8)
	var mat_beacon: StandardMaterial3D = _make_emissive_mat(Color(1.0, 0.48, 0.06), Color(1.0, 0.38, 0.02), 3.2)

	var use_cobalt_glow: Material = ghost_mat if ghost_mat != null else mat_cobalt_glow
	var use_beacon: Material = ghost_mat if ghost_mat != null else mat_beacon

	# 1. Collerette de forage + 4 pieds stabilisateurs posés sur Y = 0.0
	_add_cylinder(root, Vector3(0.0, 0.22, 0.0), 0.54, 0.58, 0.36, mat_steel_dark)
	_add_box(root, Vector3(0.0, 0.42, 0.0), Vector3(1.42, 0.18, 1.42), mat_steel_dark)

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			# Bras stabilisateur incliné vers le coin extérieur
			var arm_pos: Vector3 = Vector3(sx * 0.82, 0.28, sz * 0.82)
			var yaw: float = atan2(sx, sz)
			_add_box(root, arm_pos, Vector3(0.16, 0.16, 0.62), mat_steel_dark, Vector3(0.28, yaw, 0.0))
			# Pied vertical + patin large au sol (Y = 0.0 .. 0.08)
			_add_box(root, Vector3(sx * 0.98, 0.16, sz * 0.98), Vector3(0.14, 0.24, 0.14), mat_steel_dark)
			_add_box(root, Vector3(sx * 0.98, 0.04, sz * 0.98), Vector3(0.32, 0.08, 0.32), mat_steel_dark)

	# 2. Portique vertical 4 colonnes + croisillons de renfort + couronne supérieure
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(sx * 0.64, 1.66, sz * 0.64), Vector3(0.14, 2.52, 0.14), mat_steel_dark)
			# Glissières chromées le long des colonnes
			_add_box(root, Vector3(sx * 0.64, 2.24, sz * 0.64), Vector3(0.19, 0.44, 0.19), mat_chrome)

	# Croisillons latéraux (-X, +X, -Z) — face +Z ouverte pour la goulotte de déversement
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(sx * 0.64, 1.18, 0.0), Vector3(0.06, 0.07, 1.54), mat_steel_dark, Vector3(0.68, 0.0, 0.0))
		_add_box(root, Vector3(sx * 0.64, 1.18, 0.0), Vector3(0.06, 0.07, 1.54), mat_steel_dark, Vector3(-0.68, 0.0, 0.0))
	_add_box(root, Vector3(0.0, 1.18, -0.64), Vector3(1.54, 0.07, 0.06), mat_steel_dark, Vector3(0.0, 0.0, 0.68))
	_add_box(root, Vector3(0.0, 1.18, -0.64), Vector3(1.54, 0.07, 0.06), mat_steel_dark, Vector3(0.0, 0.0, -0.68))

	# Couronne supérieure & chapeau blindé
	_add_box(root, Vector3(0.0, 2.94, 0.0), Vector3(1.52, 0.18, 1.52), mat_steel_dark)
	_add_box(root, Vector3(0.0, 3.06, 0.0), Vector3(1.06, 0.10, 1.06), mat_cobalt_armor)

	# 3. Tête moteur hydraulique jaune + carénages Cobalt + jauges lumineuses
	_add_box(root, Vector3(0.0, 2.28, 0.0), Vector3(1.16, 0.84, 1.16), mat_yellow)
	for sz: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.0, 2.28, sz * 0.61), Vector3(0.76, 0.52, 0.08), mat_yellow)
		_add_box(root, Vector3(0.0, 2.28, sz * 0.66), Vector3(0.56, 0.30, 0.04), mat_cobalt_armor)
		_add_box(root, Vector3(0.0, 2.28, sz * 0.69), Vector3(0.42, 0.12, 0.025), use_cobalt_glow)
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(sx * 0.60, 2.28, 0.0), Vector3(0.04, 0.12, 0.50), use_cobalt_glow)

	# 4. Double vérin hydraulique latéral en acier chromé
	for sx: float in [-1.0, 1.0]:
		_add_cylinder(root, Vector3(sx * 0.50, 1.48, 0.0), 0.075, 0.075, 1.05, mat_steel_dark)
		_add_cylinder(root, Vector3(sx * 0.50, 1.10, 0.0), 0.048, 0.048, 1.32, mat_chrome)

	# 5. Gyrophare ambre au sommet
	_add_cylinder(root, Vector3(0.0, 3.14, 0.0), 0.14, 0.16, 0.08, mat_steel_dark)
	_add_cylinder(root, Vector3(0.0, 3.28, 0.0), 0.09, 0.12, 0.20, use_beacon)

	# 6. Séparateur de minerais, goulotte de déversement (+Z) & port de connexion universel
	_add_box(root, Vector3(0.0, 0.86, 0.68), Vector3(0.68, 0.32, 0.44), mat_steel_dark)
	_add_box(root, Vector3(0.0, 1.06, 0.68), Vector3(0.72, 0.12, 0.48), mat_yellow)
	# Goulotte inclinée vers +Z sortant au niveau de la bande (Y = 0.62..0.72)
	_add_box(root, Vector3(0.0, 0.68, 0.90), Vector3(0.56, 0.06, 0.38), mat_steel_dark, Vector3(0.28, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(sx * 0.30, 0.76, 0.90), Vector3(0.06, 0.18, 0.38), mat_steel_dark, Vector3(0.28, 0.0, 0.0))
		_add_box(root, Vector3(sx * 0.36, 0.60, 0.95), Vector3(0.06, 0.16, 0.22), mat_steel_dark)

	# Connecteur magnétique universel mâle à Z = +1.06, Y = 0.62
	var port_z: float = 1.06
	var port_y: float = 0.62
	_add_box(root, Vector3(0.0, port_y - 0.14, port_z), Vector3(0.86, 0.055, 0.06), mat_steel_dark)
	_add_box(root, Vector3(0.0, port_y - 0.14, port_z + 0.035), Vector3(0.54, 0.026, 0.016), use_cobalt_glow)
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(sx * 0.405, port_y - 0.02, port_z), Vector3(0.065, 0.25, 0.065), mat_steel_dark)
		_add_cylinder(root, Vector3(sx * 0.405, port_y - 0.04, port_z + 0.055), 0.018, 0.018, 0.065, mat_chrome, Vector3(PI * 0.5, 0.0, 0.0))
		_add_box(root, Vector3(sx * 0.442, port_y - 0.04, port_z + 0.02), Vector3(0.016, 0.075, 0.055), use_cobalt_glow)

	# 7. Pivot du foret rotatif (arbre + pointe carbure + double hélice spirale ArrayMesh)
	var auger_pivot: Node3D = Node3D.new()
	auger_pivot.name = "AugerPivot"
	root.add_child(auger_pivot)

	_add_cylinder(auger_pivot, Vector3(0.0, 1.05, 0.0), 0.11, 0.11, 1.72, mat_chrome)
	_add_cylinder(auger_pivot, Vector3(0.0, 0.11, 0.0), 0.12, 0.015, 0.22, mat_steel_dark)

	var helix_inst: MeshInstance3D = MeshInstance3D.new()
	helix_inst.name = "DoubleHelixAuger"
	helix_inst.mesh = _build_double_helix_mesh()
	helix_inst.material_override = mat_chrome
	auger_pivot.add_child(helix_inst)

	return {
		"root": root,
		"auger_pivot": auger_pivot,
		"beacon_mat": mat_beacon,
		"cobalt_mat": mat_cobalt_glow,
	}


static func _build_double_helix_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()

	var turns: float = 3.2
	var steps: int = 44
	var y_start: float = 0.12
	var y_end: float = 1.78
	var r_inner: float = 0.105
	var r_outer_base: float = 0.34
	var half_thick: float = 0.022

	for blade_idx: int in range(2):
		var phase: float = float(blade_idx) * PI
		for i: int in range(steps):
			var t0: float = float(i) / float(steps)
			var t1: float = float(i + 1) / float(steps)

			var a0: float = phase + t0 * turns * TAU
			var a1: float = phase + t1 * turns * TAU
			var y0: float = lerpf(y_start, y_end, t0)
			var y1: float = lerpf(y_start, y_end, t1)
			var r0: float = lerpf(0.15, r_outer_base, clampf(t0 * 3.5, 0.0, 1.0))
			var r1: float = lerpf(0.15, r_outer_base, clampf(t1 * 3.5, 0.0, 1.0))

			var c0: float = cos(a0)
			var s0: float = sin(a0)
			var c1: float = cos(a1)
			var s1: float = sin(a1)

			var in0_t: Vector3 = Vector3(r_inner * c0, y0 + half_thick, r_inner * s0)
			var out0_t: Vector3 = Vector3(r0 * c0, y0 + half_thick, r0 * s0)
			var in1_t: Vector3 = Vector3(r_inner * c1, y1 + half_thick, r_inner * s1)
			var out1_t: Vector3 = Vector3(r1 * c1, y1 + half_thick, r1 * s1)

			var in0_b: Vector3 = Vector3(r_inner * c0, y0 - half_thick, r_inner * s0)
			var out0_b: Vector3 = Vector3(r0 * c0, y0 - half_thick, r0 * s0)
			var in1_b: Vector3 = Vector3(r_inner * c1, y1 - half_thick, r_inner * s1)
			var out1_b: Vector3 = Vector3(r1 * c1, y1 - half_thick, r1 * s1)

			# Face supérieure
			_push_quad(verts, normals, in0_t, out0_t, out1_t, in1_t)
			# Face inférieure
			_push_quad(verts, normals, out0_b, in0_b, in1_b, out1_b)
			# Tranche extérieure
			_push_quad(verts, normals, out0_t, out0_b, out1_b, out1_t)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _push_quad(verts: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n1: Vector3 = (c - a).cross(b - a).normalized()
	if n1.length_squared() < 0.0001:
		n1 = Vector3.UP
	verts.append(a)
	verts.append(b)
	verts.append(c)
	normals.append(n1)
	normals.append(n1)
	normals.append(n1)

	verts.append(a)
	verts.append(c)
	verts.append(d)
	normals.append(n1)
	normals.append(n1)
	normals.append(n1)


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
