class_name JackhammerMeshBuilder
extends RefCounted

## Génère en pur code (ArrayMesh + matériaux procéduraux PBR) le marteau-piqueur
## pneumatique modélisé dans Blender : burin hexagonal amovible (animable),
## mandrin à étrier de verrouillage, cylindre à 5 ailettes, carter jaune chantier
## protégé par bandes caoutchouc, 4 tirants boulonnés, poignées en T rainurées,
## gâchette rouge et raccord pneumatique en laiton.


static func build_jackhammer(parent: Node3D) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "MarteauPiqueur_Root"
	parent.add_child(root)

	var mat_yellow: StandardMaterial3D = _create_yellow_housing_material()
	var mat_cast: StandardMaterial3D = _create_cast_iron_material()
	var mat_chisel: StandardMaterial3D = _create_chisel_material()
	var mat_bolts: StandardMaterial3D = _create_bolts_material()
	var mat_rubber: StandardMaterial3D = _create_rubber_material()
	var mat_red: StandardMaterial3D = _create_trigger_material()
	var mat_brass: StandardMaterial3D = _create_brass_material()

	# Pivot dédié au burin pour l'animation de va-et-vient le long de son axe local Y
	var chisel_pivot: Node3D = Node3D.new()
	chisel_pivot.name = "MP_Burin_Pivot"
	root.add_child(chisel_pivot)
	_add_mesh_part(chisel_pivot, "MP_Burin", _build_chisel_mesh(), mat_chisel)

	_add_mesh_part(root, "MP_Mandrin", _build_chuck_mesh(), mat_cast)
	_add_mesh_part(root, "MP_Cylindre_Ailettes", _build_cast_body_mesh(), mat_cast)
	_add_mesh_part(root, "MP_Corps_Jaune", _build_yellow_casing_mesh(), mat_yellow)
	_add_mesh_part(root, "MP_Protection_Caoutchouc", _build_rubber_armor_mesh(), mat_rubber)
	_add_mesh_part(root, "MP_Boulons", _build_tie_bolts_mesh(), mat_bolts)
	_add_mesh_part(root, "MP_Tete_Poignee", _build_handle_bridge_mesh(), mat_cast)
	_add_mesh_part(root, "MP_Poignees_Caoutchouc", _build_rubber_grips_mesh(), mat_rubber)
	_add_mesh_part(root, "MP_Gachette", _build_trigger_mesh(), mat_red)
	_add_mesh_part(root, "MP_Raccord_Air", _build_air_valve_mesh(), mat_brass)

	return {
		"root": root,
		"chisel": chisel_pivot,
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
# 1. BURIN HEXAGONAL À POINTE TREMPÉE (MP_Burin)
# ==============================================================================

static func _build_chisel_mesh() -> ArrayMesh:
	var profile: Array[Vector2] = [
		Vector2(0.000, 0.0018),
		Vector2(0.068, 0.0155),
		Vector2(0.078, 0.0162),
		Vector2(0.248, 0.0162),
		Vector2(0.256, 0.0235),
		Vector2(0.278, 0.0235),
		Vector2(0.286, 0.0165),
		Vector2(0.355, 0.0165),
	]
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_y_lathe_poly(verts, uvs, indices, profile, 6, PI / 6.0, true, true)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	var cols: PackedColorArray = PackedColorArray()
	cols.resize(verts.size())
	var body_col: Color = Color(0.56, 0.60, 0.66)
	var tip_col: Color = Color(0.96, 0.78, 0.52)
	for i: int in range(verts.size()):
		var vy: float = verts[i].y
		var jitter: float = sin(verts[i].x * 90.0 + verts[i].z * 90.0) * 0.008
		var tip_f: float = 1.0 - smoothstep(0.055, 0.135, vy + jitter)
		cols[i] = body_col.lerp(tip_col, tip_f)

	return _commit_array_mesh(verts, norms, uvs, cols, indices)


# ==============================================================================
# 2. MANDRIN AVANT + ÉTRIER DE VERROUILLAGE (MP_Mandrin)
# ==============================================================================

static func _build_chuck_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var chuck_prof: Array[Vector2] = [
		Vector2(0.285, 0.0185),
		Vector2(0.283, 0.0280),
		Vector2(0.290, 0.0310),
		Vector2(0.328, 0.0325),
		Vector2(0.335, 0.0380),
		Vector2(0.358, 0.0385),
		Vector2(0.368, 0.0445),
		Vector2(0.415, 0.0455),
		Vector2(0.422, 0.0560),
		Vector2(0.448, 0.0565),
	]
	_append_y_lathe_poly(verts, uvs, indices, chuck_prof, 28, 0.0, true, true)

	# Oreilles pivot latérales (en Godot : Blender -Y => Godot +Z)
	for side: float in [-1.0, 1.0]:
		_append_box(verts, uvs, indices, Vector3(side * 0.049, 0.345, 0.006), Vector3(0.018, 0.032, 0.026))
		# Bras de l'étrier de retenue
		_append_box(verts, uvs, indices, Vector3(side * 0.044, 0.305, 0.022), Vector3(0.008, 0.072, 0.014))

	# Traverse inférieure de l'étrier sous le mandrin
	_append_box(verts, uvs, indices, Vector3(0.0, 0.274, 0.025), Vector3(0.096, 0.014, 0.016))

	# Axe pivot traversant
	var pin_prof: Array[Vector2] = [Vector2(-0.056, 0.0075), Vector2(0.056, 0.0075)]
	_append_x_lathe_at(verts, uvs, indices, pin_prof, 0.344, 0.012, 16, true, true)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 3. CYLINDRE À 5 AILETTES + CULASSE + GRILLES D'AÉRATION (MP_Cylindre_Ailettes)
# ==============================================================================

static func _build_cast_body_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# 3a. Cylindre pneumatique inférieur avec 5 ailettes
	var fin_prof: Array[Vector2] = [Vector2(0.445, 0.0565)]
	for f: int in range(5):
		var yb: float = 0.458 + float(f) * 0.0185
		fin_prof.append(Vector2(yb, 0.0565))
		fin_prof.append(Vector2(yb + 0.002, 0.0655))
		fin_prof.append(Vector2(yb + 0.008, 0.0655))
		fin_prof.append(Vector2(yb + 0.010, 0.0565))
	fin_prof.append(Vector2(0.562, 0.0585))
	_append_y_lathe_poly(verts, uvs, indices, fin_prof, 28, 0.0, true, true)

	# 3b. Culasse supérieure chanfreinée (y = 0.788..0.848)
	var head_prof: Array[Vector4] = [
		Vector4(0.788, 0.072, 0.068, 0.018),
		Vector4(0.798, 0.076, 0.072, 0.020),
		Vector4(0.834, 0.076, 0.072, 0.020),
		Vector4(0.844, 0.066, 0.062, 0.018),
		Vector4(0.848, 0.054, 0.050, 0.014),
	]
	_append_oct_box_lathe(verts, uvs, indices, head_prof)

	# 3c. Grilles d'échappement avant (+Z) et arrière (-Z)
	for side_z: float in [-1.0, 1.0]:
		_append_box(verts, uvs, indices, Vector3(0.0, 0.675, side_z * 0.070), Vector3(0.072, 0.095, 0.008))
		for sl: int in range(5):
			var yl: float = 0.640 + float(sl) * 0.0175
			_append_box(verts, uvs, indices, Vector3(0.0, yl, side_z * 0.0755), Vector3(0.064, 0.0065, 0.007))

	# 3d. Sortie échappement latérale cylindrique (+X)
	var exh_prof: Array[Vector2] = [Vector2(0.067, 0.022), Vector2(0.093, 0.019)]
	_append_x_lathe_at(verts, uvs, indices, exh_prof, 0.680, 0.0, 20, true, true)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 4. CARTER MOTEUR JAUNE CHANTIER (MP_Corps_Jaune)
# ==============================================================================

static func _build_yellow_casing_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var body_prof: Array[Vector4] = [
		Vector4(0.554, 0.062, 0.059, 0.020),
		Vector4(0.568, 0.072, 0.068, 0.020),
		Vector4(0.610, 0.076, 0.071, 0.019),
		Vector4(0.745, 0.076, 0.071, 0.019),
		Vector4(0.784, 0.073, 0.069, 0.019),
		Vector4(0.794, 0.067, 0.063, 0.018),
	]
	_append_oct_box_lathe(verts, uvs, indices, body_prof)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 5. BANDES PARE-CHOCS CAOUTCHOUC (MP_Protection_Caoutchouc)
# ==============================================================================

static func _build_rubber_armor_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var bands: Array[Vector2] = [Vector2(0.578, 0.606), Vector2(0.748, 0.776)]
	for b: Vector2 in bands:
		var band_prof: Array[Vector4] = [
			Vector4(b.x,         0.074, 0.070, 0.020),
			Vector4(b.x + 0.004, 0.080, 0.075, 0.021),
			Vector4(b.y - 0.004, 0.080, 0.075, 0.021),
			Vector4(b.y,         0.074, 0.070, 0.020),
		]
		_append_oct_box_lathe(verts, uvs, indices, band_prof)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 6. 4 TIRANTS EXTERNES EN ACIER + ÉCROUS HEXAGONAUX (MP_Boulons)
# ==============================================================================

static func _build_tie_bolts_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var corners: Array[Vector2] = [
		Vector2( 0.056,  0.052),
		Vector2(-0.056,  0.052),
		Vector2(-0.056, -0.052),
		Vector2( 0.056, -0.052),
	]
	for c: Vector2 in corners:
		# Tige filetée verticale
		_append_cylinder_y_at(verts, uvs, indices, c.x, c.y, 0.422, 0.854, 0.0055, 10)
		# Écrou bas & écrou haut (6 pans)
		_append_cylinder_y_at(verts, uvs, indices, c.x, c.y, 0.419, 0.431, 0.0105, 6)
		_append_cylinder_y_at(verts, uvs, indices, c.x, c.y, 0.842, 0.854, 0.0105, 6)
		# Manchon ressort inférieur
		_append_cylinder_y_at(verts, uvs, indices, c.x, c.y, 0.438, 0.474, 0.0092, 12)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 7. PONT SUPÉRIEUR DES POIGNÉES (MP_Tete_Poignee)
# ==============================================================================

static func _build_handle_bridge_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	for side: float in [-1.0, 1.0]:
		_append_box(verts, uvs, indices, Vector3(side * 0.048, 0.875, 0.0), Vector3(0.026, 0.082, 0.036))

	var bar_prof: Array[Vector2] = [
		Vector2(-0.095, 0.0175),
		Vector2(-0.068, 0.0215),
		Vector2(-0.030, 0.0240),
		Vector2( 0.000, 0.0260),
		Vector2( 0.030, 0.0240),
		Vector2( 0.068, 0.0215),
		Vector2( 0.095, 0.0175),
	]
	_append_x_lathe_at(verts, uvs, indices, bar_prof, 0.915, 0.0, 24, true, true)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 8. POIGNÉES EN T CAOUTCHOUC RAINURÉ + SOUFFLETS (MP_Poignees_Caoutchouc)
# ==============================================================================

static func _build_rubber_grips_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var right_prof: Array[Vector2] = [
		Vector2(0.084, 0.0175),
		Vector2(0.088, 0.0235),
		Vector2(0.094, 0.0185),
		Vector2(0.100, 0.0235),
		Vector2(0.106, 0.0190),
		Vector2(0.110, 0.0270),
		Vector2(0.118, 0.0270),
		Vector2(0.122, 0.0210),
	]
	for r_idx: int in range(7):
		var x0: float = 0.124 + float(r_idx) * 0.0145
		right_prof.append(Vector2(x0,          0.0210))
		right_prof.append(Vector2(x0 + 0.0035, 0.0226))
		right_prof.append(Vector2(x0 + 0.0095, 0.0226))
		right_prof.append(Vector2(x0 + 0.0125, 0.0204))
	right_prof.append(Vector2(0.228, 0.0215))
	right_prof.append(Vector2(0.232, 0.0265))
	right_prof.append(Vector2(0.240, 0.0265))
	right_prof.append(Vector2(0.245, 0.0210))
	right_prof.append(Vector2(0.248, 0.0120))

	_append_x_lathe_at(verts, uvs, indices, right_prof, 0.915, 0.0, 24, true, true)

	var left_prof: Array[Vector2] = []
	for k: int in range(right_prof.size() - 1, -1, -1):
		var pt: Vector2 = right_prof[k]
		left_prof.append(Vector2(-pt.x, pt.y))
	_append_x_lathe_at(verts, uvs, indices, left_prof, 0.915, 0.0, 24, true, true)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 9. GÂCHETTE ROUGE SOUS LA POIGNÉE DROITE (MP_Gachette)
# ==============================================================================

static func _build_trigger_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# Support pivot
	_append_box(verts, uvs, indices, Vector3(0.118, 0.892, 0.0), Vector3(0.018, 0.022, 0.016))

	# Levier incliné de -10° autour de Z (descend légèrement vers l'extérieur +X)
	var lever_basis: Basis = Basis(Vector3.BACK, deg_to_rad(-10.0))
	_append_box_xform(verts, uvs, indices, Transform3D(lever_basis, Vector3(0.168, 0.876, 0.0)), Vector3(0.095, 0.011, 0.014))

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 10. RACCORD PNEUMATIQUE EN LAITON (MP_Raccord_Air)
# ==============================================================================

static func _build_air_valve_mesh() -> ArrayMesh:
	var raw_verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var air_prof: Array[Vector2] = [
		Vector2(0.000, 0.0145),
		Vector2(0.010, 0.0145),
		Vector2(0.012, 0.0180),
		Vector2(0.026, 0.0180),
		Vector2(0.028, 0.0140),
		Vector2(0.044, 0.0140),
		Vector2(0.046, 0.0110),
		Vector2(0.052, 0.0128),
		Vector2(0.056, 0.0102),
		Vector2(0.062, 0.0120),
		Vector2(0.068, 0.0095),
	]
	_append_x_lathe_at(raw_verts, uvs, indices, air_prof, 0.0, 0.0, 16, true, true)

	# Oriente le raccord vers (-X, légèrement -Y vers le bas et -Z vers l'arrière)
	var rot_basis: Basis = Basis(Vector3.UP, deg_to_rad(165.0)) * Basis(Vector3.BACK, deg_to_rad(-24.0))
	var origin: Vector3 = Vector3(-0.068, 0.818, -0.018)
	var verts: PackedVector3Array = PackedVector3Array()
	verts.resize(raw_verts.size())
	for i: int in range(raw_verts.size()):
		verts[i] = origin + rot_basis * raw_verts[i]

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# UTILITAIRES GÉOMÉTRIQUES (ENROULEMENT HORAIRE CW GODOT 4)
# ==============================================================================

static func _append_y_lathe_poly(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector2],
	segs: int,
	angle_offset: float,
	cap_bottom: bool,
	cap_top: bool
) -> void:
	var n_rings: int = profile.size()
	var stride: int = segs + 1
	var base_v: int = verts.size()
	var y_min: float = profile[0].x
	var y_max: float = profile[n_rings - 1].x
	var y_span: float = maxf(0.001, absf(y_max - y_min))

	for k: int in range(n_rings):
		var py: float = profile[k].x
		var r: float = profile[k].y
		var v_coord: float = clampf((py - y_min) / y_span, 0.0, 1.0)
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = angle_offset + TAU * u_coord
			verts.append(Vector3(r * cos(ang), py, -r * sin(ang)))
			uvs.append(Vector2(u_coord, v_coord))

	for k: int in range(n_rings - 1):
		for i: int in range(segs):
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

	if cap_bottom:
		var c_idx: int = verts.size()
		verts.append(Vector3(0.0, profile[0].x, 0.0))
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(segs):
			indices.append(c_idx)
			indices.append(base_v + i)
			indices.append(base_v + i + 1)

	if cap_top:
		var c_idx: int = verts.size()
		verts.append(Vector3(0.0, profile[n_rings - 1].x, 0.0))
		uvs.append(Vector2(0.5, 1.0))
		var top_base: int = base_v + (n_rings - 1) * stride
		for i: int in range(segs):
			indices.append(c_idx)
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


static func _append_oct_box_lathe(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector4]
) -> void:
	# profile: (y, hx, hz, chamfer) — 8 sommets dans le sens anti-horaire vu du dessus (+Y)
	# Ordre des angles croissants en (x = cos, z = -sin) -> identique au tour Y CW sortant !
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

	# Cap bas (-Y) et cap haut (+Y)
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


static func _append_x_lathe_at(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector2],
	y_center: float,
	z_center: float,
	segs: int,
	cap_left: bool,
	cap_right: bool
) -> void:
	var n_rings: int = profile.size()
	var stride: int = segs + 1
	var base_v: int = verts.size()
	var x_min: float = profile[0].x
	var x_max: float = profile[n_rings - 1].x
	var x_span: float = maxf(0.001, absf(x_max - x_min))

	for k: int in range(n_rings):
		var px: float = profile[k].x
		var r: float = profile[k].y
		var v_coord: float = clampf((px - x_min) / x_span, 0.0, 1.0)
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = TAU * u_coord
			verts.append(Vector3(px, y_center + r * sin(ang), z_center + r * cos(ang)))
			uvs.append(Vector2(u_coord, v_coord))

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

	if cap_left:
		var cl: int = verts.size()
		verts.append(Vector3(profile[0].x, y_center, z_center))
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(segs):
			indices.append(cl)
			indices.append(base_v + i + 1)
			indices.append(base_v + i)

	if cap_right:
		var cr: int = verts.size()
		verts.append(Vector3(profile[n_rings - 1].x, y_center, z_center))
		uvs.append(Vector2(0.5, 1.0))
		var end_base: int = base_v + (n_rings - 1) * stride
		for i: int in range(segs):
			indices.append(cr)
			indices.append(end_base + i)
			indices.append(end_base + i + 1)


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
	cols: PackedColorArray,
	indices: PackedInt32Array
) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not cols.is_empty():
		arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ==============================================================================
# MATÉRIAUX PROCÉDURAUX PBR (ZÉRO ASSET EXTERNE)
# ==============================================================================

static func _create_yellow_housing_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.62, 0.06)
	mat.metallic = 0.28
	mat.roughness = 0.34
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.30
	mat.clearcoat_roughness = 0.20

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.06
	noise.fractal_octaves = 4
	noise.seed = 311

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([Color(0.82, 0.72, 0.62), Color(1.0, 1.0, 1.0)])

	var tex_a: NoiseTexture2D = NoiseTexture2D.new()
	tex_a.width = 192
	tex_a.height = 192
	tex_a.seamless = true
	tex_a.noise = noise
	tex_a.color_ramp = grad
	mat.albedo_texture = tex_a

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 192
	tex_n.height = 192
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.2
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.18

	return mat


static func _create_cast_iron_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.26, 0.30)
	mat.metallic = 0.86
	mat.roughness = 0.42

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.11
	noise.fractal_octaves = 4
	noise.seed = 443

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 192
	tex_n.height = 192
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 2.2
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.30

	return mat


static func _create_chisel_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.95, 0.96, 0.98)
	mat.metallic = 0.94
	mat.roughness = 0.24
	return mat


static func _create_bolts_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.75, 0.80)
	mat.metallic = 0.95
	mat.roughness = 0.24
	return mat


static func _create_rubber_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.115, 0.125)
	mat.metallic = 0.0
	mat.roughness = 0.78

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.22
	noise.fractal_octaves = 3
	noise.seed = 677

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 128
	tex_n.height = 128
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.6
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.22

	return mat


static func _create_trigger_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.12, 0.06)
	mat.metallic = 0.30
	mat.roughness = 0.30
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.20
	return mat


static func _create_brass_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.60, 0.18)
	mat.metallic = 0.95
	mat.roughness = 0.24
	return mat
