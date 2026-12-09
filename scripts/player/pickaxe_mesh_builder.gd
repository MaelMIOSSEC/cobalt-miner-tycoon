class_name PickaxeMeshBuilder
extends RefCounted

## Génère en pur code (ArrayMesh + matériaux procéduraux PBR) la pioche de mineur
## modélisée dans Blender : manche ergonomique ovale en hickory, tête forgée à œil
## central avec pointe longue courbée (+X) et panne/burin plat élargi (-X),
## collerette pare-faux-coups rivetée et coin de blocage supérieur.


static func build_pickaxe(parent: Node3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Pioche_Root"
	parent.add_child(root)

	var mat_head: StandardMaterial3D = _create_head_material()
	var mat_guard: StandardMaterial3D = _create_forged_guard_material()
	var mat_rivets: StandardMaterial3D = _create_rivet_material()
	var mat_wood: StandardMaterial3D = _create_hickory_material()

	_add_mesh_part(root, "Pioche_Manche", _build_handle_mesh(), mat_wood)
	_add_mesh_part(root, "Pioche_Tete", _build_head_mesh(), mat_head)
	_add_mesh_part(root, "Pioche_Bague", _build_guard_mesh(), mat_guard)
	_add_mesh_part(root, "Pioche_Coin", _build_wedge_mesh(), mat_guard)
	_add_mesh_part(root, "Pioche_Rivets", _build_rivets_mesh(), mat_rivets)

	return root


static func _add_mesh_part(parent: Node3D, part_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = part_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


# ==============================================================================
# 1. MANCHE ERGONOMIQUE OVALE EN HICKORY (Pioche_Manche)
# ==============================================================================

static func _build_handle_mesh() -> ArrayMesh:
	# Profil (y_godot, rx_plan_tete, rz_epaisseur, exp_superellipse)
	var profile: Array[Vector4] = [
		Vector4(0.000, 0.0150, 0.0105, 0.94),
		Vector4(0.006, 0.0225, 0.0155, 0.94),
		Vector4(0.022, 0.0258, 0.0176, 0.94),
		Vector4(0.065, 0.0242, 0.0166, 0.94),
		Vector4(0.140, 0.0218, 0.0150, 0.94),
		Vector4(0.280, 0.0212, 0.0146, 0.94),
		Vector4(0.450, 0.0220, 0.0152, 0.94),
		Vector4(0.620, 0.0235, 0.0162, 0.94),
		Vector4(0.735, 0.0255, 0.0174, 0.94),
		Vector4(0.798, 0.0278, 0.0188, 0.94),
		Vector4(0.845, 0.0286, 0.0192, 0.94),
		Vector4(0.888, 0.0290, 0.0194, 0.94),
		Vector4(0.898, 0.0265, 0.0178, 0.94),
		Vector4(0.904, 0.0200, 0.0135, 0.94),
	]
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_y_lathe_superellipse(verts, uvs, indices, profile, 32, false, true, true)
	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 2. TÊTE FORGÉE : ŒIL CENTRAL + POINTE COURBÉE (+X) + PANNE PLATE (-X)
# ==============================================================================

static func _head_steel_color(pos: Vector3) -> Color:
	# Acier forgé sombre au centre, pointes affûtées/polies plus claires aux deux extrémités
	var jitter: float = sin(pos.y * 55.0 + pos.z * 48.0) * 0.010 + cos(pos.x * 32.0) * 0.008
	var dist_x: float = absf(pos.x) + jitter
	var tip_polish: float = smoothstep(0.155, 0.235, dist_x)
	var dark_forged: Color = Color(0.28, 0.31, 0.36)
	var bright_tip: Color = Color(0.94, 0.97, 1.0)
	return dark_forged.lerp(bright_tip, tip_polish)


static func _forged_section_ccw(hu: float, hv: float, bevel_frac: float) -> Array[Vector2]:
	# 8 sommets chanfreinés en sens anti-horaire dans le plan (u_ax, v_ax)
	var bu: float = hu * (1.0 - bevel_frac)
	var bv: float = hv * (1.0 - bevel_frac)
	return [
		Vector2( hu, -bv),
		Vector2( hu,  bv),
		Vector2( bu,  hv),
		Vector2(-bu,  hv),
		Vector2(-hu,  bv),
		Vector2(-hu, -bv),
		Vector2(-bu, -hv),
		Vector2( bu, -hv),
	]


static func _build_head_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# 2a. Œil central forgé creux (boucle fermée)
	var eye_profile: Array[Vector4] = [
		Vector4(0.795, 0.0365, 0.0250, 0.86),
		Vector4(0.802, 0.0410, 0.0295, 0.84),
		Vector4(0.822, 0.0435, 0.0320, 0.82),
		Vector4(0.842, 0.0445, 0.0328, 0.82),
		Vector4(0.862, 0.0435, 0.0320, 0.82),
		Vector4(0.882, 0.0410, 0.0295, 0.84),
		Vector4(0.890, 0.0365, 0.0252, 0.86),
		Vector4(0.890, 0.0286, 0.0190, 0.94),
		Vector4(0.842, 0.0282, 0.0188, 0.94),
		Vector4(0.795, 0.0274, 0.0184, 0.94),
	]
	_append_y_lathe_superellipse(verts, uvs, indices, eye_profile, 32, true, false, false)

	# 2b. Pointe longue courbée et effilée (+X : 0.024 -> 0.308)
	_append_pick_arm(verts, uvs, indices)

	# 2c. Panne / burin plat élargi (-X : -0.024 -> -0.258)
	_append_chisel_arm(verts, uvs, indices)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	var cols: PackedColorArray = PackedColorArray()
	cols.resize(verts.size())
	for i: int in range(verts.size()):
		cols[i] = _head_steel_color(verts[i])

	return _commit_array_mesh(verts, norms, uvs, cols, indices)


static func _append_pick_arm(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> void:
	var n_steps: int = 20
	var n_sec: int = 8
	var stride: int = n_sec + 1
	var base_v: int = verts.size()
	var u_ax: Vector3 = Vector3(0.0, 0.0, 1.0)

	for k: int in range(n_steps + 1):
		var s: float = float(k) / float(n_steps)
		var x: float = 0.024 + 0.284 * s
		var y: float = 0.842 - 0.072 * pow(s, 1.68)
		var dx: float = 0.284
		var dy: float = -0.072 * 1.68 * pow(maxf(s, 0.0001), 0.68)
		var tan_v: Vector3 = Vector3(dx, dy, 0.0).normalized()
		var v_ax: Vector3 = u_ax.cross(tan_v).normalized()

		var taper: float = pow(1.0 - s, 0.88)
		var hu: float = 0.0014 + 0.0225 * taper
		var hv: float = 0.0014 + 0.0255 * taper
		var bev: float = 0.26 - 0.08 * smoothstep(0.65, 1.0, s)
		var sec_pts: Array[Vector2] = _forged_section_ccw(hu, hv, bev)
		var center: Vector3 = Vector3(x, y, 0.0)

		for i: int in range(stride):
			var pt2: Vector2 = sec_pts[i % n_sec]
			verts.append(center + u_ax * pt2.x + v_ax * pt2.y)
			uvs.append(Vector2(float(i) / float(n_sec), s))

	_stitch_forged_arm(verts, uvs, indices, base_v, n_steps, n_sec, Vector3(0.024, 0.842, 0.0), Vector3(0.308, 0.770, 0.0))


static func _append_chisel_arm(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> void:
	var n_steps: int = 20
	var n_sec: int = 8
	var stride: int = n_sec + 1
	var base_v: int = verts.size()
	var u_ax: Vector3 = Vector3(0.0, 0.0, -1.0)

	for k: int in range(n_steps + 1):
		var s: float = float(k) / float(n_steps)
		var x: float = -0.024 - 0.234 * s
		var y: float = 0.842 - 0.060 * pow(s, 1.65)
		var dx: float = -0.234
		var dy: float = -0.060 * 1.65 * pow(maxf(s, 0.0001), 0.65)
		var tan_v: Vector3 = Vector3(dx, dy, 0.0).normalized()
		var v_ax: Vector3 = u_ax.cross(tan_v).normalized()

		var flare: float = smoothstep(0.15, 0.90, s)
		var corner_round: float = 1.0 - 0.05 * smoothstep(0.92, 1.0, s)
		var hu: float = (0.0215 + 0.0085 * flare) * corner_round

		var hv: float = 0.0014 + 0.0245 * pow(1.0 - s, 1.28)
		if s > 0.82:
			var edge_t: float = (s - 0.82) / 0.18
			hv = maxf(0.0011, hv * (1.0 - 0.35 * edge_t))

		var bev: float = 0.24 - 0.12 * smoothstep(0.4, 1.0, s)
		var sec_pts: Array[Vector2] = _forged_section_ccw(hu, hv, bev)
		var center: Vector3 = Vector3(x, y, 0.0)

		for i: int in range(stride):
			var pt2: Vector2 = sec_pts[i % n_sec]
			verts.append(center + u_ax * pt2.x + v_ax * pt2.y)
			uvs.append(Vector2(float(i) / float(n_sec), s))

	_stitch_forged_arm(verts, uvs, indices, base_v, n_steps, n_sec, Vector3(-0.024, 0.842, 0.0), Vector3(-0.258, 0.782, 0.0))


static func _stitch_forged_arm(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	base_v: int,
	n_steps: int,
	n_sec: int,
	start_center: Vector3,
	end_center: Vector3
) -> void:
	var stride: int = n_sec + 1
	# Enroulement CW sortant vérifié : (a, b, d) et (b, c, d)
	for k: int in range(n_steps):
		for i: int in range(n_sec):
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

	# Fermeture base (dans l'œil, normale -tan_v)
	var c_start: int = verts.size()
	verts.append(start_center)
	uvs.append(Vector2(0.5, 0.0))
	for i: int in range(n_sec):
		var a: int = base_v + i
		var b: int = a + 1
		indices.append(c_start)
		indices.append(b)
		indices.append(a)

	# Fermeture pointe (normale +tan_v)
	var c_end: int = verts.size()
	verts.append(end_center)
	uvs.append(Vector2(0.5, 1.0))
	var end_base: int = base_v + n_steps * stride
	for i: int in range(n_sec):
		var a: int = end_base + i
		var b: int = a + 1
		indices.append(c_end)
		indices.append(a)
		indices.append(b)


# ==============================================================================
# 3. COLLERETTE PARE-FAUX-COUPS (Pioche_Bague)
# ==============================================================================

static func _build_guard_mesh() -> ArrayMesh:
	var profile: Array[Vector4] = [
		Vector4(0.724, 0.0246, 0.0168, 0.92),
		Vector4(0.720, 0.0255, 0.0175, 0.92),
		Vector4(0.720, 0.0285, 0.0198, 0.92),
		Vector4(0.728, 0.0288, 0.0200, 0.92),
		Vector4(0.760, 0.0296, 0.0206, 0.92),
		Vector4(0.792, 0.0308, 0.0214, 0.92),
		Vector4(0.798, 0.0305, 0.0212, 0.92),
		Vector4(0.798, 0.0274, 0.0184, 0.92),
	]
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_y_lathe_superellipse(verts, uvs, indices, profile, 32, true, false, false)
	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 4. COIN DE BLOCAGE EN ACIER AU SOMMET DU MANCHE (Pioche_Coin)
# ==============================================================================

static func _build_wedge_mesh() -> ArrayMesh:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.036, 0.013, 0.0045)
	var raw_arrays: Array = box.get_mesh_arrays()
	var src_verts: PackedVector3Array = raw_arrays[Mesh.ARRAY_VERTEX]
	var shifted: PackedVector3Array = PackedVector3Array()
	shifted.resize(src_verts.size())
	var offset: Vector3 = Vector3(0.0, 0.899, 0.0)
	for i: int in range(src_verts.size()):
		shifted[i] = src_verts[i] + offset
	raw_arrays[Mesh.ARRAY_VERTEX] = shifted

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, raw_arrays)
	return mesh


# ==============================================================================
# 5. RIVETS BOMBÉS DE LA COLLERETTE (Pioche_Rivets)
# ==============================================================================

static func _build_rivets_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	var pairs: Array[Vector2] = [
		Vector2(0.742, 0.0202),
		Vector2(0.776, 0.0209),
	]
	for p: Vector2 in pairs:
		_append_ellipsoid(verts, uvs, indices, Vector3(0.0, p.x,  p.y), Vector3(0.0044, 0.0044, 0.0026), 16, 10)
		_append_ellipsoid(verts, uvs, indices, Vector3(0.0, p.x, -p.y), Vector3(0.0044, 0.0044, 0.0026), 16, 10)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# UTILITAIRES GÉOMÉTRIQUES (ENROULEMENT HORAIRE CW GODOT 4)
# ==============================================================================

static func _append_y_lathe_superellipse(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector4],
	segs: int,
	closed_loop: bool,
	cap_start: bool,
	cap_end: bool
) -> void:
	var n_rings: int = profile.size()
	var stride: int = segs + 1
	var base_v: int = verts.size()
	var y_min: float = profile[0].x
	var y_max: float = profile[0].x
	for p: Vector4 in profile:
		y_min = minf(y_min, p.x)
		y_max = maxf(y_max, p.x)
	var y_span: float = maxf(0.001, y_max - y_min)

	for k: int in range(n_rings):
		var p: Vector4 = profile[k]
		var py: float = p.x
		var rx: float = p.y
		var rz: float = p.z
		var ex: float = p.w
		var v_coord: float = clampf((py - y_min) / y_span, 0.0, 1.0)
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = TAU * u_coord
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			var px: float = signf(ca) * pow(absf(ca), ex) * rx
			var pz: float = -signf(sa) * pow(absf(sa), ex) * rz
			verts.append(Vector3(px, py, pz))
			uvs.append(Vector2(u_coord, v_coord))

	var ring_pairs: int = n_rings if closed_loop else (n_rings - 1)
	for k: int in range(ring_pairs):
		var k_next: int = (k + 1) % n_rings
		for i: int in range(segs):
			var a: int = base_v + k * stride + i
			var b: int = a + 1
			var d: int = base_v + k_next * stride + i
			var c: int = d + 1
			# CW sortant : (a, d, b) et (d, c, b)
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)

	if cap_start:
		var c_idx: int = verts.size()
		verts.append(Vector3(0.0, profile[0].x, 0.0))
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(segs):
			var a: int = base_v + i
			var b: int = a + 1
			indices.append(c_idx)
			indices.append(a)
			indices.append(b)

	if cap_end:
		var c_idx: int = verts.size()
		verts.append(Vector3(0.0, profile[n_rings - 1].x, 0.0))
		uvs.append(Vector2(0.5, 1.0))
		var top_base: int = base_v + (n_rings - 1) * stride
		for i: int in range(segs):
			var a: int = top_base + i
			var b: int = a + 1
			indices.append(c_idx)
			indices.append(b)
			indices.append(a)


static func _append_ellipsoid(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	radii: Vector3,
	u_segs: int,
	v_segs: int
) -> void:
	var stride: int = u_segs + 1
	var base_v: int = verts.size()
	for j: int in range(v_segs + 1):
		var v_frac: float = float(j) / float(v_segs)
		var phi: float = -PI * 0.5 + PI * v_frac
		var cp: float = cos(phi)
		var sp: float = sin(phi)
		for i: int in range(stride):
			var u_frac: float = float(i) / float(u_segs)
			var theta: float = TAU * u_frac
			var local_p: Vector3 = Vector3(
				cp * cos(theta) * radii.x,
				sp * radii.y,
				-cp * sin(theta) * radii.z
			)
			verts.append(center + local_p)
			uvs.append(Vector2(u_frac, v_frac))

	for j: int in range(v_segs):
		for i: int in range(u_segs):
			var a: int = base_v + j * stride + i
			var b: int = a + 1
			var d: int = base_v + (j + 1) * stride + i
			var c: int = d + 1
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)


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

static func _create_head_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.90, 0.92, 0.96)
	mat.metallic = 0.92
	mat.roughness = 0.32

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.055
	noise.fractal_octaves = 4
	noise.seed = 617

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.74, 0.76, 0.80),
		Color(0.92, 0.94, 0.97),
		Color(1.0, 1.0, 1.0),
	])

	var tex_a: NoiseTexture2D = NoiseTexture2D.new()
	tex_a.width = 256
	tex_a.height = 256
	tex_a.seamless = true
	tex_a.noise = noise
	tex_a.color_ramp = grad
	mat.albedo_texture = tex_a

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 256
	tex_n.height = 256
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 2.0
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.30

	return mat


static func _create_forged_guard_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.29, 0.32, 0.37)
	mat.metallic = 0.91
	mat.roughness = 0.36

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.075
	noise.fractal_octaves = 4
	noise.seed = 809

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 192
	tex_n.height = 192
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.8
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.26

	return mat


static func _create_rivet_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.66, 0.69, 0.74)
	mat.metallic = 0.95
	mat.roughness = 0.24
	return mat


static func _create_hickory_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.metallic = 0.0
	mat.roughness = 0.42
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.16
	mat.clearcoat_roughness = 0.26
	mat.uv1_scale = Vector3(6.2, 0.72, 1.0)

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.034
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.56
	noise.seed = 941

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.26, 0.54, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(0.24, 0.13, 0.055),
		Color(0.42, 0.24, 0.105),
		Color(0.58, 0.37, 0.185),
		Color(0.39, 0.22, 0.095),
		Color(0.62, 0.41, 0.215),
	])

	var tex_a: NoiseTexture2D = NoiseTexture2D.new()
	tex_a.width = 256
	tex_a.height = 256
	tex_a.seamless = true
	tex_a.noise = noise
	tex_a.color_ramp = grad
	mat.albedo_texture = tex_a

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 256
	tex_n.height = 256
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.5
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.24

	return mat
