class_name DrillArmMeshBuilder
extends RefCounted

## Génère en pur code (ArrayMesh + matériaux procéduraux PBR) le bras-foreuse
## laser au Cobalt modélisé dans Blender : buse de focalisation à 3 griffes,
## canon en titane à ailettes, anneau gyroscopique rotatif sur pivot dédié,
## noyau énergétique Cobalt exposé sous arceaux, blindage d'avant-bras bleu
## Cobalt, vérins chromés et manchette néoprène creuse.


static func build_drill_arm(parent: Node3D) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "BrasForeuse_Root"
	parent.add_child(root)

	var mat_ti: StandardMaterial3D = _create_titanium_material()
	var mat_silver: StandardMaterial3D = _create_silver_material()
	var mat_armor: StandardMaterial3D = _create_cobalt_armor_material()
	var mat_cobalt: StandardMaterial3D = _create_emissive_cobalt_material()
	var mat_rubber: StandardMaterial3D = _create_rubber_material()

	_add_mesh_part(root, "BF_Buse_Laser", _build_nozzle_mesh(), mat_ti)
	_add_mesh_part(root, "BF_Canon_Titane", _build_barrel_mesh(), mat_ti)
	_add_mesh_part(root, "BF_Noyau_Cobalt", _build_cobalt_core_mesh(), mat_cobalt)
	_add_mesh_part(root, "BF_Chassis_Bras", _build_chassis_mesh(), mat_ti)
	_add_mesh_part(root, "BF_Blindage_Cobalt", _build_cobalt_armor_mesh(), mat_armor)
	_add_mesh_part(root, "BF_Verins", _build_pistons_mesh(), mat_silver)
	_add_mesh_part(root, "BF_Manchette_Caoutchouc", _build_cuff_mesh(), mat_rubber)

	# Pivot dédié à l'anneau gyroscopique rotatif (axe local Y)
	var rotor_pivot: Node3D = Node3D.new()
	rotor_pivot.name = "BF_Rotor_Pivot"
	rotor_pivot.position = Vector3(0.0, 0.238, 0.0)
	root.add_child(rotor_pivot)
	_add_mesh_part(rotor_pivot, "BF_Anneau_Cobalt", _build_rotor_torus_mesh(), mat_cobalt)
	_add_mesh_part(rotor_pivot, "BF_Ailettes_Rotor", _build_rotor_fins_mesh(), mat_silver)

	# Point d'émission exact du faisceau laser au sommet du cristal Cobalt frontal
	var muzzle_node: Node3D = Node3D.new()
	muzzle_node.name = "BF_Muzzle"
	muzzle_node.position = Vector3(0.0, 0.012, 0.0)
	root.add_child(muzzle_node)

	return {
		"root": root,
		"spinner": rotor_pivot,
		"muzzle": muzzle_node,
	}


static func _add_mesh_part(parent: Node3D, part_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = part_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


# ==============================================================================
# 1. BUSE DE FOCALISATION & 3 GRIFFES BLINDÉES (BF_Buse_Laser)
# ==============================================================================

static func _build_nozzle_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var nozzle_prof: Array[Vector2] = [
		Vector2(0.055, 0.024),
		Vector2(0.050, 0.032),
		Vector2(0.062, 0.038),
		Vector2(0.095, 0.042),
		Vector2(0.105, 0.052),
		Vector2(0.145, 0.054),
		Vector2(0.155, 0.062),
		Vector2(0.185, 0.062),
	]
	_append_y_lathe(verts, uvs, indices, nozzle_prof, 24, false, true, true)

	# 3 griffes de focalisation (120° d'écart) descendant jusqu'à y = 0.0
	var claw_steps: Array[Vector4] = [
		# (y, r_in, r_out, half_width_tan)
		Vector4(0.175, 0.050, 0.072, 0.015),
		Vector4(0.120, 0.042, 0.066, 0.014),
		Vector4(0.065, 0.032, 0.052, 0.011),
		Vector4(0.022, 0.022, 0.034, 0.007),
		Vector4(0.000, 0.016, 0.022, 0.0035),
	]
	for idx: int in range(3):
		var ang: float = deg_to_rad(float(idx) * 120.0 + 30.0)
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		var rad_dir: Vector3 = Vector3(ca, 0.0, -sa)
		var tan_dir: Vector3 = Vector3(-sa, 0.0, -ca)
		var rings: Array = []
		for st: Vector4 in claw_steps:
			var yc: float = st.x
			var ri: float = st.y
			var ro: float = st.z
			var hw: float = st.w
			var ring: Array[Vector3] = [
				rad_dir * ri - tan_dir * hw + Vector3(0.0, yc, 0.0),
				rad_dir * ri + tan_dir * hw + Vector3(0.0, yc, 0.0),
				rad_dir * ro + tan_dir * (hw * 0.72) + Vector3(0.0, yc, 0.0),
				rad_dir * ro - tan_dir * (hw * 0.72) + Vector3(0.0, yc, 0.0),
			]
			rings.append(ring)
		_append_quad_tube(verts, uvs, indices, rings, true, true)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 2. CANON EN TITANE + AILETTES DE DISSIPATION (BF_Canon_Titane)
# ==============================================================================

static func _build_barrel_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var barrel_prof: Array[Vector2] = [
		Vector2(0.175, 0.056),
		Vector2(0.190, 0.064),
		Vector2(0.285, 0.064),
		Vector2(0.295, 0.058),
	]
	for f: int in range(5):
		var yb: float = 0.308 + float(f) * 0.024
		barrel_prof.append(Vector2(yb, 0.058))
		barrel_prof.append(Vector2(yb + 0.003, 0.072))
		barrel_prof.append(Vector2(yb + 0.012, 0.072))
		barrel_prof.append(Vector2(yb + 0.015, 0.058))
	barrel_prof.append(Vector2(0.442, 0.066))
	barrel_prof.append(Vector2(0.460, 0.076))
	barrel_prof.append(Vector2(0.510, 0.078))
	_append_y_lathe(verts, uvs, indices, barrel_prof, 28, false, true, true)

	# 3 rails longitudinaux de renfort
	for idx: int in range(3):
		var ang: float = deg_to_rad(float(idx) * 120.0 + 90.0)
		var rot_y: Basis = Basis(Vector3.UP, ang)
		var pos: Vector3 = rot_y * Vector3(0.070, 0.385, 0.0)
		_append_box_xform(verts, uvs, indices, Transform3D(rot_y, pos), Vector3(0.014, 0.180, 0.016))

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 3. ROTOR GYROSCOPIQUE : ANNEAU COBALT + 3 AILETTES (BF_Rotor_Pivot)
# ==============================================================================

static func _build_rotor_torus_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_torus_y(verts, uvs, indices, 0.088, 0.0125, 0.0, 36, 14)
	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


static func _build_rotor_fins_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var fin_steps: Array[Vector4] = [
		# (y_local, r_in, r_out, half_thick)
		Vector4(-0.052, 0.062, 0.098, 0.008),
		Vector4(-0.018, 0.064, 0.116, 0.010),
		Vector4( 0.024, 0.064, 0.114, 0.010),
		Vector4( 0.058, 0.062, 0.092, 0.007),
	]
	for idx: int in range(3):
		var ang: float = deg_to_rad(float(idx) * 120.0)
		var rot_y: Basis = Basis(Vector3.UP, ang)
		var rings: Array = []
		for st: Vector4 in fin_steps:
			var yf: float = st.x
			var ri: float = st.y
			var ro: float = st.z
			var ht: float = st.w
			var ring: Array[Vector3] = [
				rot_y * Vector3(ri, yf,  ht),
				rot_y * Vector3(ro, yf,  ht * 0.45),
				rot_y * Vector3(ro, yf, -ht * 0.45),
				rot_y * Vector3(ri, yf, -ht),
			]
			rings.append(ring)
		_append_quad_tube(verts, uvs, indices, rings, true, true)

		# Bride de serrage autour du tore lumineux
		var clamp_pos: Vector3 = rot_y * Vector3(0.088, 0.0, 0.0)
		_append_box_xform(verts, uvs, indices, Transform3D(rot_y, clamp_pos), Vector3(0.032, 0.034, 0.030))

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 4. NOYAU ÉNERGÉTIQUE COBALT, CRISTAL ÉMETTEUR & CONDUITS (BF_Noyau_Cobalt)
# ==============================================================================

static func _build_cobalt_core_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# 4a. Cristal émetteur frontal dans la buse
	var emitter_prof: Array[Vector2] = [
		Vector2(0.014, 0.007),
		Vector2(0.028, 0.018),
		Vector2(0.056, 0.024),
		Vector2(0.088, 0.027),
	]
	_append_y_lathe(verts, uvs, indices, emitter_prof, 20, false, true, true)

	# 4b. Réacteur cylindrique Cobalt exposé (Blender y=-0.072 => Godot z=+0.072)
	_append_cylinder_y_at(verts, uvs, indices, 0.0, 0.072, 0.515, 0.745, 0.030, 24)

	# 4c. Deux conduits latéraux lumineux
	for side: float in [-1.0, 1.0]:
		_append_cylinder_y_at(verts, uvs, indices, side * 0.068, 0.018, 0.275, 0.525, 0.0085, 14)

	# 4d. Bandes lumineuses de statut sur les flancs
	for side: float in [-1.0, 1.0]:
		_append_box(verts, uvs, indices, Vector3(side * 0.092, 0.635, 0.015), Vector3(0.006, 0.145, 0.022))

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 5. CHÂSSIS BLINDÉ D'AVANT-BRAS & ARCEAUX DE CONFINEMENT (BF_Chassis_Bras)
# ==============================================================================

static func _build_chassis_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var chassis_prof: Array[Vector4] = [
		Vector4(0.480, 0.072, 0.068, 0.024),
		Vector4(0.505, 0.086, 0.080, 0.025),
		Vector4(0.560, 0.091, 0.085, 0.024),
		Vector4(0.735, 0.092, 0.086, 0.024),
		Vector4(0.775, 0.085, 0.080, 0.026),
		Vector4(0.790, 0.076, 0.072, 0.024),
	]
	_append_oct_box_lathe(verts, uvs, indices, chassis_prof)

	# 4 arceaux incurvés protégeant le réacteur Cobalt exposé (autour de z = +0.072)
	var rib_ys: Array[float] = [0.545, 0.602, 0.658, 0.715]
	var n_arc: int = 14
	for yr: float in rib_ys:
		var rings: Array = []
		for a_idx: int in range(n_arc + 1):
			var ang: float = PI * (float(a_idx) / float(n_arc))
			var rad: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var c_pt: Vector3 = Vector3(0.0, yr, 0.072) + rad * 0.037
			var hw_y: float = 0.0065
			var ht_r: float = 0.0055
			var ring: Array[Vector3] = [
				c_pt - rad * ht_r - Vector3(0.0, hw_y, 0.0),
				c_pt + rad * ht_r - Vector3(0.0, hw_y, 0.0),
				c_pt + rad * ht_r + Vector3(0.0, hw_y, 0.0),
				c_pt - rad * ht_r + Vector3(0.0, hw_y, 0.0),
			]
			rings.append(ring)
		_append_quad_tube(verts, uvs, indices, rings, true, true)

	# Embouts inférieur & supérieur du berceau réacteur
	_append_cylinder_y_at(verts, uvs, indices, 0.0, 0.072, 0.503, 0.521, 0.036, 20)
	_append_cylinder_y_at(verts, uvs, indices, 0.0, 0.072, 0.739, 0.757, 0.036, 20)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 6. BLINDAGE BLEU COBALT & BOUCLIER DE COUDE (BF_Blindage_Cobalt)
# ==============================================================================

static func _build_cobalt_armor_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# Plaques blindées latérales gauche & droite
	var plate_steps: Array = [
		[0.525, 0.080, 0.095, 0.045, -0.045],
		[0.560, 0.084, 0.102, 0.056, -0.058],
		[0.730, 0.084, 0.104, 0.056, -0.062],
		[0.780, 0.078, 0.096, 0.042, -0.055],
	]
	for side: float in [-1.0, 1.0]:
		var rings: Array = []
		for st: Array in plate_steps:
			var yp: float = float(st[0])
			var xi: float = side * float(st[1])
			var xo: float = side * float(st[2])
			var zf: float = float(st[3])
			var zb: float = float(st[4])
			var ring: Array[Vector3] = []
			if side > 0.0:
				ring = [
					Vector3(xi, yp, zf),
					Vector3(xo, yp, zf * 0.78),
					Vector3(xo, yp, zb * 0.78),
					Vector3(xi, yp, zb),
				]
			else:
				ring = [
					Vector3(xi, yp, zb),
					Vector3(xo, yp, zb * 0.78),
					Vector3(xo, yp, zf * 0.78),
					Vector3(xi, yp, zf),
				]
			rings.append(ring)
		_append_quad_tube(verts, uvs, indices, rings, true, true)

	# Bouclier dorsal incurvé de coude (centré sur -Z en Godot)
	var shield_segs: int = 12
	var shield_layers: Array[Vector4] = [
		Vector4(0.755, 0.080, 0.093, 62.0),
		Vector4(0.810, 0.083, 0.098, 60.0),
		Vector4(0.885, 0.085, 0.100, 52.0),
		Vector4(0.942, 0.086, 0.096, 36.0),
	]
	var n_l: int = shield_layers.size()
	var stride: int = shield_segs + 1
	var base_out: int = verts.size()
	for k: int in range(n_l):
		var ly: Vector4 = shield_layers[k]
		var ys: float = ly.x
		var ro: float = ly.z
		var ah: float = ly.w
		for i: int in range(stride):
			var u: float = float(i) / float(shield_segs)
			var ang: float = deg_to_rad(90.0 - ah + 2.0 * ah * u)
			verts.append(Vector3(ro * cos(ang), ys, -ro * sin(ang)))
			uvs.append(Vector2(u, float(k) / float(n_l - 1)))

	var base_in: int = verts.size()
	for k: int in range(n_l):
		var ly: Vector4 = shield_layers[k]
		var ys: float = ly.x
		var ri: float = ly.y
		var ah: float = ly.w
		for i: int in range(stride):
			var u: float = float(i) / float(shield_segs)
			var ang: float = deg_to_rad(90.0 - ah + 2.0 * ah * u)
			verts.append(Vector3(ri * cos(ang), ys, -ri * sin(ang)))
			uvs.append(Vector2(u, float(k) / float(n_l - 1)))

	for k: int in range(n_l - 1):
		for i: int in range(shield_segs):
			var o00: int = base_out + k * stride + i
			var o01: int = o00 + 1
			var o10: int = base_out + (k + 1) * stride + i
			var o11: int = o10 + 1
			# Face externe (-Z) : (o00, o10, o01) et (o10, o11, o01)
			indices.append(o00)
			indices.append(o10)
			indices.append(o01)
			indices.append(o10)
			indices.append(o11)
			indices.append(o01)

			var i00: int = base_in + k * stride + i
			var i01: int = i00 + 1
			var i10: int = base_in + (k + 1) * stride + i
			var i11: int = i10 + 1
			# Face interne (+Z)
			indices.append(i00)
			indices.append(i01)
			indices.append(i10)
			indices.append(i01)
			indices.append(i11)
			indices.append(i10)

		# Tranches latérales droite (i=0) et gauche (i=shield_segs)
		var ro0: int = base_out + k * stride
		var ro1: int = base_out + (k + 1) * stride
		var ri0: int = base_in + k * stride
		var ri1: int = base_in + (k + 1) * stride
		indices.append(ri0)
		indices.append(ri1)
		indices.append(ro0)
		indices.append(ri1)
		indices.append(ro1)
		indices.append(ro0)

		var lo0: int = base_out + k * stride + shield_segs
		var lo1: int = base_out + (k + 1) * stride + shield_segs
		var li0: int = base_in + k * stride + shield_segs
		var li1: int = base_in + (k + 1) * stride + shield_segs
		indices.append(lo0)
		indices.append(lo1)
		indices.append(li0)
		indices.append(lo1)
		indices.append(li1)
		indices.append(li0)

	# Tranches basse (k=0) et haute (k=n_l-1)
	for i: int in range(shield_segs):
		var bo0: int = base_out + i
		var bo1: int = bo0 + 1
		var bi0: int = base_in + i
		var bi1: int = bi0 + 1
		indices.append(bo0)
		indices.append(bo1)
		indices.append(bi0)
		indices.append(bo1)
		indices.append(bi1)
		indices.append(bi0)

		var to0: int = base_out + (n_l - 1) * stride + i
		var to1: int = to0 + 1
		var ti0: int = base_in + (n_l - 1) * stride + i
		var ti1: int = ti0 + 1
		indices.append(ti0)
		indices.append(ti1)
		indices.append(to0)
		indices.append(ti1)
		indices.append(to1)
		indices.append(to0)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 7. VÉRINS HYDRAULIQUES CHROMÉS & BAGUE ARGENTÉE (BF_Verins)
# ==============================================================================

static func _build_pistons_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	for side: float in [-1.0, 1.0]:
		var px: float = side * 0.088
		var pz: float = -0.044
		# Corps supérieur du vérin
		_append_cylinder_y_at(verts, uvs, indices, px, pz, 0.560, 0.740, 0.0155, 16)
		# Tige chromée inférieure
		_append_cylinder_y_at(verts, uvs, indices, px, pz, 0.390, 0.570, 0.0085, 14)
		# Chapes d'ancrage
		_append_box(verts, uvs, indices, Vector3(side * 0.078, 0.395, pz), Vector3(0.032, 0.022, 0.022))
		_append_box(verts, uvs, indices, Vector3(side * 0.078, 0.740, pz), Vector3(0.032, 0.022, 0.022))

	# Bague de finition argentée à la jonction de la manchette (y = 0.775)
	var trim_prof: Array[Vector2] = [
		Vector2(0.768, 0.083),
		Vector2(0.772, 0.089),
		Vector2(0.786, 0.089),
		Vector2(0.790, 0.083),
	]
	_append_y_lathe(verts, uvs, indices, trim_prof, 28, true, false, false)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 8. MANCHETTE CREUSE EN NÉOPRÈNE & POIGNÉE INTERNE (BF_Manchette_Caoutchouc)
# ==============================================================================

static func _build_cuff_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var cuff_prof: Array[Vector2] = [
		Vector2(0.775, 0.081),
		Vector2(0.795, 0.084),
		Vector2(0.812, 0.080),
		Vector2(0.832, 0.084),
		Vector2(0.855, 0.081),
		Vector2(0.895, 0.084),
		Vector2(0.912, 0.082),
		Vector2(0.918, 0.072),
		Vector2(0.912, 0.062),
		Vector2(0.840, 0.060),
		Vector2(0.775, 0.058),
	]
	_append_y_lathe(verts, uvs, indices, cuff_prof, 28, true, false, false)

	# Poignée interne horizontale de maintien dans la manchette
	var grip_prof: Array[Vector2] = [Vector2(-0.062, 0.015), Vector2(0.062, 0.015)]
	_append_x_lathe_at(verts, uvs, indices, grip_prof, 0.805, 0.0, 14)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, indices)


# ==============================================================================
# UTILITAIRES GÉOMÉTRIQUES (ENROULEMENT HORAIRE CW GODOT 4)
# ==============================================================================

static func _append_y_lathe(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector2],
	segs: int,
	closed_loop: bool,
	cap_bottom: bool,
	cap_top: bool
) -> void:
	var n_rings: int = profile.size()
	var stride: int = segs + 1
	var base_v: int = verts.size()
	var y_min: float = profile[0].x
	var y_max: float = profile[0].x
	for p: Vector2 in profile:
		y_min = minf(y_min, p.x)
		y_max = maxf(y_max, p.x)
	var y_span: float = maxf(0.001, y_max - y_min)

	for k: int in range(n_rings):
		var py: float = profile[k].x
		var r: float = profile[k].y
		var v_coord: float = clampf((py - y_min) / y_span, 0.0, 1.0)
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = TAU * u_coord
			verts.append(Vector3(r * cos(ang), py, -r * sin(ang)))
			uvs.append(Vector2(u_coord, v_coord))

	var pairs: int = n_rings if closed_loop else (n_rings - 1)
	for k: int in range(pairs):
		var kn: int = (k + 1) % n_rings
		for i: int in range(segs):
			var a: int = base_v + k * stride + i
			var b: int = a + 1
			var d: int = base_v + kn * stride + i
			var c: int = d + 1
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)

	if cap_bottom:
		var cb: int = verts.size()
		verts.append(Vector3(0.0, profile[0].x, 0.0))
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(segs):
			indices.append(cb)
			indices.append(base_v + i)
			indices.append(base_v + i + 1)

	if cap_top:
		var ct: int = verts.size()
		verts.append(Vector3(0.0, profile[n_rings - 1].x, 0.0))
		uvs.append(Vector2(0.5, 1.0))
		var top_base: int = base_v + (n_rings - 1) * stride
		for i: int in range(segs):
			indices.append(ct)
			indices.append(top_base + i + 1)
			indices.append(top_base + i)


static func _append_torus_y(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	major_r: float,
	minor_r: float,
	y_center: float,
	maj_segs: int,
	min_segs: int
) -> void:
	var m_stride: int = min_segs + 1
	var base_v: int = verts.size()
	for i: int in range(maj_segs + 1):
		var u: float = float(i) / float(maj_segs)
		var theta: float = TAU * u
		var ct: float = cos(theta)
		var st: float = sin(theta)
		for j: int in range(m_stride):
			var v: float = float(j) / float(min_segs)
			var phi: float = TAU * v
			var r: float = major_r + minor_r * cos(phi)
			verts.append(Vector3(r * ct, y_center + minor_r * sin(phi), -r * st))
			uvs.append(Vector2(u, v))

	for i: int in range(maj_segs):
		for j: int in range(min_segs):
			var a: int = base_v + i * m_stride + j
			var b: int = base_v + (i + 1) * m_stride + j
			var d: int = a + 1
			var c: int = b + 1
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)


static func _append_quad_tube(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	rings: Array,
	cap_start: bool,
	cap_end: bool
) -> void:
	var n_rings: int = rings.size()
	var base_v: int = verts.size()
	for k: int in range(n_rings):
		var ring: Array = rings[k]
		var v_coord: float = float(k) / float(maxi(1, n_rings - 1))
		for i: int in range(5):
			verts.append(ring[i % 4])
			uvs.append(Vector2(float(i) * 0.25, v_coord))

	for k: int in range(n_rings - 1):
		for i: int in range(4):
			var a: int = base_v + k * 5 + i
			var b: int = a + 1
			var d: int = base_v + (k + 1) * 5 + i
			var c: int = d + 1
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)

	if cap_start:
		var r0: Array = rings[0]
		var c0: Vector3 = (r0[0] + r0[1] + r0[2] + r0[3]) * 0.25
		var c_idx: int = verts.size()
		verts.append(c0)
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(4):
			indices.append(c_idx)
			indices.append(base_v + i)
			indices.append(base_v + i + 1)

	if cap_end:
		var re: Array = rings[n_rings - 1]
		var ce: Vector3 = (re[0] + re[1] + re[2] + re[3]) * 0.25
		var c_idx: int = verts.size()
		verts.append(ce)
		uvs.append(Vector2(0.5, 1.0))
		var end_base: int = base_v + (n_rings - 1) * 5
		for i: int in range(4):
			indices.append(c_idx)
			indices.append(end_base + i + 1)
			indices.append(end_base + i)


static func _append_oct_box_lathe(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector4]
) -> void:
	var n_rings: int = profile.size()
	var n_pts: int = 8
	var stride: int = n_pts + 1
	var base_v: int = verts.size()
	var y_min: float = profile[0].x
	var y_max: float = profile[n_rings - 1].x
	var y_span: float = maxf(0.001, absf(y_max - y_min))

	for k: int in range(n_rings):
		var p: Vector4 = profile[k]
		var py: float = p.x
		var hx: float = p.y
		var hz: float = p.z
		var ch: float = p.w
		var v_coord: float = clampf((py - y_min) / y_span, 0.0, 1.0)
		var ring_pts: Array[Vector2] = [
			Vector2( hx,       hz - ch),
			Vector2( hx,      -hz + ch),
			Vector2( hx - ch, -hz),
			Vector2(-hx + ch, -hz),
			Vector2(-hx,      -hz + ch),
			Vector2(-hx,       hz - ch),
			Vector2(-hx + ch,  hz),
			Vector2( hx - ch,  hz),
		]
		for i: int in range(stride):
			var pt2: Vector2 = ring_pts[i % n_pts]
			verts.append(Vector3(pt2.x, py, pt2.y))
			uvs.append(Vector2(float(i) / float(n_pts), v_coord))

	for k: int in range(n_rings - 1):
		for i: int in range(n_pts):
			var a: int = base_v + k * stride + i
			var b: int = a + 1
			var d: int = base_v + (k + 1) * stride + i
			var c: int = d + 1
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)

	var cb: int = verts.size()
	verts.append(Vector3(0.0, profile[0].x, 0.0))
	uvs.append(Vector2(0.5, 0.0))
	for i: int in range(n_pts):
		indices.append(cb)
		indices.append(base_v + i)
		indices.append(base_v + i + 1)

	var ct: int = verts.size()
	verts.append(Vector3(0.0, profile[n_rings - 1].x, 0.0))
	uvs.append(Vector2(0.5, 1.0))
	var top_base: int = base_v + (n_rings - 1) * stride
	for i: int in range(n_pts):
		indices.append(ct)
		indices.append(top_base + i + 1)
		indices.append(top_base + i)


static func _append_cylinder_y_at(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	cx: float,
	cz: float,
	y0: float,
	y1: float,
	r: float,
	segs: int
) -> void:
	var stride: int = segs + 1
	var base_v: int = verts.size()
	for k: int in range(2):
		var py: float = y0 if k == 0 else y1
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = TAU * u_coord
			verts.append(Vector3(cx + r * cos(ang), py, cz - r * sin(ang)))
			uvs.append(Vector2(u_coord, float(k)))

	for i: int in range(segs):
		var a: int = base_v + i
		var b: int = a + 1
		var d: int = base_v + stride + i
		var c: int = d + 1
		indices.append(a)
		indices.append(d)
		indices.append(b)
		indices.append(d)
		indices.append(c)
		indices.append(b)

	var cb: int = verts.size()
	verts.append(Vector3(cx, y0, cz))
	uvs.append(Vector2(0.5, 0.0))
	for i: int in range(segs):
		indices.append(cb)
		indices.append(base_v + i)
		indices.append(base_v + i + 1)

	var ct: int = verts.size()
	verts.append(Vector3(cx, y1, cz))
	uvs.append(Vector2(0.5, 1.0))
	var top_base: int = base_v + stride
	for i: int in range(segs):
		indices.append(ct)
		indices.append(top_base + i + 1)
		indices.append(top_base + i)


static func _append_x_lathe_at(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector2],
	y_center: float,
	z_center: float,
	segs: int
) -> void:
	var n_rings: int = profile.size()
	var stride: int = segs + 1
	var base_v: int = verts.size()
	for k: int in range(n_rings):
		var px: float = profile[k].x
		var r: float = profile[k].y
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = TAU * u_coord
			verts.append(Vector3(px, y_center + r * sin(ang), z_center + r * cos(ang)))
			uvs.append(Vector2(u_coord, float(k)))

	for k: int in range(n_rings - 1):
		for i: int in range(segs):
			var a: int = base_v + k * stride + i
			var b: int = a + 1
			var d: int = base_v + (k + 1) * stride + i
			var c: int = d + 1
			indices.append(a)
			indices.append(b)
			indices.append(d)
			indices.append(b)
			indices.append(c)
			indices.append(d)


static func _append_box(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	size: Vector3
) -> void:
	_append_box_xform(verts, uvs, indices, Transform3D(Basis.IDENTITY, center), size)


static func _append_box_xform(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	xform: Transform3D,
	size: Vector3
) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var arr: Array = box.get_mesh_arrays()
	var b_verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var b_uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var b_idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base_v: int = verts.size()
	for i: int in range(b_verts.size()):
		verts.append(xform * b_verts[i])
		uvs.append(b_uvs[i])
	for i: int in range(b_idx.size()):
		indices.append(base_v + b_idx[i])


static func _compute_smooth_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var norms: PackedVector3Array = PackedVector3Array()
	norms.resize(verts.size())
	for i: int in range(norms.size()):
		norms[i] = Vector3.ZERO

	var idx_count: int = indices.size()
	var t: int = 0
	while t + 2 < idx_count:
		var i0: int = indices[t]
		var i1: int = indices[t + 1]
		var i2: int = indices[t + 2]
		t += 3
		var face_n: Vector3 = (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
		if face_n.length_squared() < 1e-14:
			continue
		norms[i0] += face_n
		norms[i1] += face_n
		norms[i2] += face_n

	for i: int in range(norms.size()):
		var n: Vector3 = norms[i]
		if n.length_squared() < 1e-12:
			norms[i] = Vector3.UP
		else:
			norms[i] = n.normalized()
	return norms


static func _commit_array_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ==============================================================================
# MATÉRIAUX PROCÉDURAUX PBR (ZÉRO ASSET EXTERNE)
# ==============================================================================

static func _create_titanium_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.26, 0.30, 0.36)
	mat.metallic = 0.90
	mat.roughness = 0.32

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.08
	noise.fractal_octaves = 4
	noise.seed = 211

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 192
	tex_n.height = 192
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.6
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.24

	return mat


static func _create_silver_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.80, 0.86)
	mat.metallic = 0.96
	mat.roughness = 0.20
	return mat


static func _create_cobalt_armor_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.34, 0.72)
	mat.metallic = 0.66
	mat.roughness = 0.28
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.38
	mat.clearcoat_roughness = 0.16
	return mat


static func _create_emissive_cobalt_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.68, 1.0)
	mat.metallic = 0.10
	mat.roughness = 0.12
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.56, 1.0)
	mat.emission_energy_multiplier = 3.8
	return mat


static func _create_rubber_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.12, 0.14)
	mat.metallic = 0.0
	mat.roughness = 0.78

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.20
	noise.fractal_octaves = 3
	noise.seed = 503

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 128
	tex_n.height = 128
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.4
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.20

	return mat
