class_name ShovelMeshBuilder
extends RefCounted

## Génère en pur code (ArrayMesh + matériaux procéduraux PBR) la pelle pointue
## à poignée en D modélisée dans Blender : lame concave à repose-pieds repliés,
## nervure centrale, douille conique rivetée, manche en frêne et étrier en D.

const BLADE_HEIGHT: float = 0.285
const BLADE_HALF_THICK: float = 0.0017 # Épaisseur totale 3,4 mm


static func build_shovel(parent: Node3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Pelle_Root"
	parent.add_child(root)

	var mat_blade: StandardMaterial3D = _create_blade_material()
	var mat_forged: StandardMaterial3D = _create_forged_steel_material()
	var mat_rivets: StandardMaterial3D = _create_rivet_material()
	var mat_wood_shaft: StandardMaterial3D = _create_wood_material(Vector3(6.5, 0.75, 1.0))
	var mat_wood_grip: StandardMaterial3D = _create_wood_material(Vector3(6.5, 0.55, 1.0))

	_add_mesh_part(root, "Pelle_Lame", _build_blade_mesh(), mat_blade)
	_add_mesh_part(root, "Pelle_Douille", _build_socket_mesh(), mat_forged)
	_add_mesh_part(root, "Pelle_Manche", _build_shaft_mesh(), mat_wood_shaft)
	_add_mesh_part(root, "Pelle_Poignee_Etrier", _build_yoke_mesh(), mat_forged)
	_add_mesh_part(root, "Pelle_Poignee_Bois", _build_cross_grip_mesh(), mat_wood_grip)
	_add_mesh_part(root, "Pelle_Rivets", _build_rivets_mesh(), mat_rivets)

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
# 1. LAME CONCAVE POINTUE + REPOSE-PIEDS REPLIÉS (Pelle_Lame)
# ==============================================================================

static func _blade_half_width(t: float) -> float:
	var w: float = 0.0
	if t < 0.62:
		w = pow(sin((t / 0.62) * PI * 0.5), 0.72)
	else:
		var u_top: float = (t - 0.62) / 0.38
		w = 1.0 - 0.055 * (u_top * u_top)
	return 0.009 + 0.103 * w


static func _blade_surface_point(u: float, t: float) -> Vector3:
	var hw: float = _blade_half_width(t)
	var bx: float = u * hw
	var bz: float = t * BLADE_HEIGHT
	bz -= 0.007 * (u * u) * smoothstep(0.75, 1.0, t)

	var by_rake: float = -0.044 * pow(1.0 - t, 1.25)

	var dish_env: float = sin(minf(1.0, t / 0.72) * PI * 0.5)
	dish_env *= (1.0 - 0.12 * smoothstep(0.72, 1.0, t))
	var by_dish: float = -0.028 * dish_env * (u * u)

	var spine_t: float = smoothstep(0.38, 1.0, t)
	var spine_u: float = exp(-pow(u / 0.16, 2.0))
	var by_spine: float = 0.015 * pow(spine_t, 1.2) * spine_u

	var by: float = by_rake + by_dish + by_spine
	# Conversion Blender (bx, by, bz) -> Godot Y-up (bx, bz, -by)
	return Vector3(bx, bz, -by)


static func _blade_wear_color(pos: Vector3) -> Color:
	# Patine acier forgé foncé + bord tranchant inférieur usé/poli
	var organic_jitter: float = sin(pos.x * 42.0) * 0.012 + cos(pos.x * 19.0 + pos.y * 28.0) * 0.009
	var y_eff: float = pos.y + organic_jitter
	var wear: float = 1.0 - smoothstep(0.045, 0.135, y_eff)
	var edge_polish: float = smoothstep(0.075, 0.112, absf(pos.x)) * (1.0 - smoothstep(0.22, 0.285, pos.y)) * 0.35
	var bright: float = clampf(wear + edge_polish, 0.0, 1.0)

	var dark_steel: Color = Color(0.34, 0.37, 0.42)
	var worn_steel: Color = Color(0.92, 0.95, 1.0)
	return dark_steel.lerp(worn_steel, bright)


static func _build_blade_mesh() -> ArrayMesh:
	var nu: int = 28
	var nt: int = 24
	var tread_offsets: Array[Vector3] = [
		# (dz_tread, dy_tread_blender, dz_neck)
		Vector3(0.0035, -0.0045, 0.005),
		Vector3(0.0050, -0.0105, 0.010),
		Vector3(0.0052, -0.0165, 0.015),
		Vector3(0.0044, -0.0205, 0.019),
	]
	var n_tread: int = tread_offsets.size()
	var total_rows: int = nt + 1 + n_tread
	var cols: int = nu + 1

	# Grille de surface médiane
	var mid_pts: PackedVector3Array = PackedVector3Array()
	mid_pts.resize(total_rows * cols)
	var grid_uvs: PackedVector2Array = PackedVector2Array()
	grid_uvs.resize(total_rows * cols)

	for j: int in range(nt + 1):
		var t: float = float(j) / float(nt)
		for i: int in range(cols):
			var u: float = -1.0 + 2.0 * (float(i) / float(nu))
			var idx: int = j * cols + i
			mid_pts[idx] = _blade_surface_point(u, t)
			grid_uvs[idx] = Vector2(float(i) / float(nu), t * 0.9)

	for k: int in range(n_tread):
		var off: Vector3 = tread_offsets[k]
		var frac: float = float(k + 1) / float(n_tread)
		var row_idx: int = nt + 1 + k
		for i: int in range(cols):
			var base: Vector3 = mid_pts[nt * cols + i]
			var ax: float = absf(base.x)
			var tread_mask: float = smoothstep(0.021, 0.038, ax)
			var corner_fade: float = 1.0 - 0.14 * smoothstep(0.092, 0.110, ax)

			# En coordonnées Godot : -by_blender = +z_godot
			var dz_godot: float = -off.y * tread_mask * corner_fade
			var dy_godot: float = off.x * tread_mask + off.z * (1.0 - tread_mask)

			# Dans le col central, ramène vers le centre de la douille (z_godot = -0.004)
			var dz_neck: float = (-0.004 - base.z) * frac * (1.0 - tread_mask)
			var x_val: float = base.x * (1.0 - 0.12 * frac * (1.0 - tread_mask))

			var idx: int = row_idx * cols + i
			mid_pts[idx] = Vector3(x_val, base.y + dy_godot, base.z + dz_godot + dz_neck)
			grid_uvs[idx] = Vector2(float(i) / float(nu), 0.9 + 0.1 * frac)

	# Normales de la surface médiane (orientées vers la face avant +Z)
	var mid_norms: PackedVector3Array = PackedVector3Array()
	mid_norms.resize(total_rows * cols)
	for j: int in range(total_rows):
		var j_prev: int = maxi(0, j - 1)
		var j_next: int = mini(total_rows - 1, j + 1)
		for i: int in range(cols):
			var i_prev: int = maxi(0, i - 1)
			var i_next: int = mini(cols - 1, i + 1)
			var du: Vector3 = mid_pts[j * cols + i_next] - mid_pts[j * cols + i_prev]
			var dv: Vector3 = mid_pts[j_next * cols + i] - mid_pts[j_prev * cols + i]
			# du ≈ +X, dv ≈ +Y => du.cross(dv) ≈ +Z (face concave avant)
			var n: Vector3 = du.cross(dv)
			if n.length_squared() < 1e-10:
				n = Vector3(0.0, 0.0, 1.0)
			else:
				n = n.normalized()
			mid_norms[j * cols + i] = n

	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols_arr: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	var grid_count: int = total_rows * cols
	# Sommets face avant (0 .. grid_count - 1)
	for idx: int in range(grid_count):
		var p: Vector3 = mid_pts[idx] + mid_norms[idx] * BLADE_HALF_THICK
		verts.append(p)
		norms.append(mid_norms[idx])
		uvs.append(grid_uvs[idx])
		cols_arr.append(_blade_wear_color(p))

	# Sommets face arrière (grid_count .. 2 * grid_count - 1)
	for idx: int in range(grid_count):
		var p: Vector3 = mid_pts[idx] - mid_norms[idx] * BLADE_HALF_THICK
		verts.append(p)
		norms.append(-mid_norms[idx])
		uvs.append(grid_uvs[idx])
		cols_arr.append(_blade_wear_color(p))

	# Triangles face avant (CW -> normale +Z) et face arrière (inversé -> normale -Z)
	for j: int in range(total_rows - 1):
		for i: int in range(nu):
			var a: int = j * cols + i
			var b: int = a + 1
			var d: int = (j + 1) * cols + i
			var c: int = d + 1
			# Face avant
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)
			# Face arrière
			var ba: int = grid_count + a
			var bb: int = grid_count + b
			var bd: int = grid_count + d
			var bc: int = grid_count + c
			indices.append(ba)
			indices.append(bb)
			indices.append(bd)
			indices.append(bd)
			indices.append(bb)
			indices.append(bc)

	# Tranche périmétrique (solidify rim) avec normales nettes sur le bord
	var border_loop: Array[int] = []
	for i: int in range(cols):
		border_loop.append(i) # Bord inférieur (pointe)
	for j: int in range(1, total_rows):
		border_loop.append(j * cols + nu) # Bord droit
	for i: int in range(nu - 1, -1, -1):
		border_loop.append((total_rows - 1) * cols + i) # Bord supérieur
	for j: int in range(total_rows - 2, -1, -1):
		border_loop.append(j * cols) # Bord gauche

	for k: int in range(border_loop.size() - 1):
		var id0: int = border_loop[k]
		var id1: int = border_loop[k + 1]
		var f0: Vector3 = verts[id0]
		var f1: Vector3 = verts[id1]
		var b0: Vector3 = verts[grid_count + id0]
		var b1: Vector3 = verts[grid_count + id1]
		# En longeant le bord dans le sens anti-horaire vu de +Z (bas->droite->haut->gauche) :
		# (b0 - f0) × (f1 - f0) pointe vers l'extérieur de la tranche.
		# Enroulement CW Godot : (f0, f1, b0) => (b0 - f0).cross(f1 - f0) = extérieur !
		var rim_n: Vector3 = (b0 - f0).cross(f1 - f0)
		if rim_n.length_squared() < 1e-12:
			continue
		rim_n = rim_n.normalized()

		var base_v: int = verts.size()
		var c0: Color = cols_arr[id0]
		var c1: Color = cols_arr[id1]
		verts.append(f0)
		verts.append(f1)
		verts.append(b0)
		verts.append(b1)
		for _r: int in range(4):
			norms.append(rim_n)
		uvs.append(grid_uvs[id0])
		uvs.append(grid_uvs[id1])
		uvs.append(grid_uvs[id0])
		uvs.append(grid_uvs[id1])
		cols_arr.append(c0)
		cols_arr.append(c1)
		cols_arr.append(c0)
		cols_arr.append(c1)

		indices.append(base_v)
		indices.append(base_v + 1)
		indices.append(base_v + 2)
		indices.append(base_v + 1)
		indices.append(base_v + 3)
		indices.append(base_v + 2)

	return _commit_array_mesh(verts, norms, uvs, cols_arr, indices)


# ==============================================================================
# 2. DOUILLE MÉTALLIQUE CONIQUE (Pelle_Douille)
# ==============================================================================

static func _build_socket_mesh() -> ArrayMesh:
	# Profil (y_godot, z_center_godot, rx, rz) — identique au profil Blender
	var profile: Array[Vector4] = [
		Vector4(0.230, -0.004, 0.0155, 0.0105),
		Vector4(0.255, -0.004, 0.0185, 0.0145),
		Vector4(0.285, -0.002, 0.0198, 0.0185),
		Vector4(0.315,  0.000, 0.0200, 0.0198),
		Vector4(0.380,  0.000, 0.0202, 0.0202),
		Vector4(0.440,  0.000, 0.0204, 0.0204),
		Vector4(0.448,  0.000, 0.0216, 0.0216),
		Vector4(0.455,  0.000, 0.0212, 0.0212),
		Vector4(0.455,  0.000, 0.0172, 0.0172),
		Vector4(0.445,  0.000, 0.0168, 0.0168),
	]
	return _build_y_lathe_elliptic(profile, 32, true, true)


# ==============================================================================
# 3. MANCHE EN BOIS DE FRÊNE (Pelle_Manche)
# ==============================================================================

static func _build_shaft_mesh() -> ArrayMesh:
	var profile: Array[Vector4] = [
		Vector4(0.285, 0.0, 0.0158, 0.0158),
		Vector4(0.340, 0.0, 0.0166, 0.0166),
		Vector4(0.450, 0.0, 0.0170, 0.0170),
		Vector4(0.550, 0.0, 0.0175, 0.0175),
		Vector4(0.680, 0.0, 0.0179, 0.0179),
		Vector4(0.820, 0.0, 0.0175, 0.0175),
		Vector4(0.935, 0.0, 0.0170, 0.0170),
		Vector4(0.988, 0.0, 0.0166, 0.0166),
	]
	return _build_y_lathe_elliptic(profile, 32, true, true)


# ==============================================================================
# 4. ÉTRIER FORGÉ EN D + COLLERETTE + BOSSAGES (Pelle_Poignee_Etrier)
# ==============================================================================

static func _build_yoke_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# 4a. Collerette supérieure entourant le manche (y = 0.932..0.998)
	var collar_profile: Array[Vector4] = [
		Vector4(0.935, 0.0, 0.0168, 0.0168),
		Vector4(0.932, 0.0, 0.0173, 0.0173),
		Vector4(0.932, 0.0, 0.0210, 0.0210),
		Vector4(0.938, 0.0, 0.0214, 0.0214),
		Vector4(0.946, 0.0, 0.0204, 0.0204),
		Vector4(0.975, 0.0, 0.0202, 0.0202),
		Vector4(0.990, 0.0, 0.0195, 0.0195),
		Vector4(0.996, 0.0, 0.0145, 0.0145),
		Vector4(0.998, 0.0, 0.0080, 0.0080),
	]
	_append_y_lathe_elliptic(verts, uvs, indices, collar_profile, 28, true, true)

	# 4b. Deux bras forgés courbes (Bézier cubique + section superellipse) + bossages
	_append_yoke_arm(verts, uvs, indices, 1.0)
	_append_yoke_arm(verts, uvs, indices, -1.0)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


static func _cubic_bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return (u * u * u) * p0 + (3.0 * u * u * t) * p1 + (3.0 * u * t * t) * p2 + (t * t * t) * p3


static func _cubic_bezier_tangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return (3.0 * u * u) * (p1 - p0) + (6.0 * u * t) * (p2 - p1) + (3.0 * t * t) * (p3 - p2)


static func _append_yoke_arm(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	side: float
) -> void:
	# En Godot Y-up : X = largeur, Y = hauteur, Z = profondeur
	var p0: Vector3 = Vector3(side * 0.011, 0.978, 0.0)
	var p1: Vector3 = Vector3(side * 0.045, 0.985, 0.0)
	var p2: Vector3 = Vector3(side * 0.072, 1.022, 0.0)
	var p3: Vector3 = Vector3(side * 0.072, 1.095, 0.0)

	var n_steps: int = 22
	var n_prof: int = 16
	var stride: int = n_prof + 1
	var base_v: int = verts.size()

	for s: int in range(n_steps + 1):
		var t: float = float(s) / float(n_steps)
		var pos: Vector3 = _cubic_bezier(p0, p1, p2, p3, t)
		var tan_v: Vector3 = _cubic_bezier_tangent(p0, p1, p2, p3, t).normalized()
		# Repère droitier local : z_ax = (0, 0, 1), n_ax = tan_v.cross(z_ax)
		# Vérification : z_ax.cross(n_ax) = tan_v (repère direct : X_loc=z_ax, Y_loc=n_ax, Z_loc=tan_v)
		var z_ax: Vector3 = Vector3(0.0, 0.0, 1.0)
		var n_ax: Vector3 = tan_v.cross(z_ax).normalized()

		var half_z: float = 0.0095 - 0.0010 * t
		var half_n: float = 0.0052 - 0.0006 * t

		for i: int in range(stride):
			var frac: float = float(i) / float(n_prof)
			var ang: float = TAU * frac
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			var sz: float = signf(ca) * pow(absf(ca), 0.78) * half_z
			var sn: float = signf(sa) * pow(absf(sa), 0.78) * half_n
			verts.append(pos + z_ax * sz + n_ax * sn)
			uvs.append(Vector2(frac, t))

	# Enroulement CW sortant le long de tan_v :
	# À ang=0 : radial = +z_ax, dp/dang = +n_ax, dp/dt = +tan_v.
	# (dp/dt).cross(dp/dang) = tan_v.cross(n_ax) = -z_ax (intérieur)
	# (dp/dang).cross(dp/dt) = n_ax.cross(tan_v) = +z_ax (EXTÉRIEUR) => (a, d, b) et (d, c, b) !
	for s: int in range(n_steps):
		for i: int in range(n_prof):
			var a: int = base_v + s * stride + i
			var b: int = a + 1
			var d: int = base_v + (s + 1) * stride + i
			var c: int = d + 1
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)

	# 4c. Bossage cylindrique en tête de bras (autour de x = side * 0.072, y = 1.095)
	var boss_profile: Array[Vector2] = [
		Vector2(0.0665, 0.0130),
		Vector2(0.0665, 0.0160),
		Vector2(0.0680, 0.0172),
		Vector2(0.0755, 0.0172),
		Vector2(0.0772, 0.0158),
		Vector2(0.0772, 0.0055),
	]
	var x_prof: Array[Vector2] = []
	if side > 0.0:
		for pt: Vector2 in boss_profile:
			x_prof.append(Vector2(pt.x, pt.y))
	else:
		# Ordre croissant en X (-0.0772 -> -0.0665) pour conserver l'enroulement CW sortant !
		for k: int in range(boss_profile.size() - 1, -1, -1):
			var pt: Vector2 = boss_profile[k]
			x_prof.append(Vector2(-pt.x, pt.y))
	_append_x_lathe(verts, uvs, indices, x_prof, 1.095, 24, true, true)


# ==============================================================================
# 5. POIGNÉE TRANSVERSALE EN BOIS TOURNÉ (Pelle_Poignee_Bois)
# ==============================================================================

static func _build_cross_grip_mesh() -> ArrayMesh:
	var n_x: int = 20
	var half_len: float = 0.0685
	var x_prof: Array[Vector2] = []
	for k: int in range(n_x + 1):
		var u: float = -1.0 + 2.0 * (float(k) / float(n_x))
		var x: float = u * half_len
		var r: float = 0.0134 + 0.0040 * pow(cos(u * PI * 0.5), 1.25)
		x_prof.append(Vector2(x, r))

	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_x_lathe(verts, uvs, indices, x_prof, 1.095, 32, true, true)
	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# 6. RIVETS BOMBÉS EN ACIER (Pelle_Rivets)
# ==============================================================================

static func _build_rivets_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	# Rivets de la douille (avant +Z et arrière -Z à y = 0.345 et 0.415)
	for ry: float in [0.345, 0.415]:
		_append_ellipsoid(verts, uvs, indices, Vector3(0.0, ry,  0.0200), Vector3(0.0046, 0.0046, 0.0028), 16, 10)
		_append_ellipsoid(verts, uvs, indices, Vector3(0.0, ry, -0.0200), Vector3(0.0046, 0.0046, 0.0028), 16, 10)

	# Rivets de la collerette supérieure (y = 0.960)
	_append_ellipsoid(verts, uvs, indices, Vector3(0.0, 0.960,  0.0200), Vector3(0.0045, 0.0045, 0.0026), 16, 10)
	_append_ellipsoid(verts, uvs, indices, Vector3(0.0, 0.960, -0.0200), Vector3(0.0045, 0.0045, 0.0026), 16, 10)

	# Rivets extérieurs des bossages de poignée en D (x = ±0.0766, y = 1.095)
	_append_ellipsoid(verts, uvs, indices, Vector3(-0.0766, 1.095, 0.0), Vector3(0.0028, 0.0056, 0.0056), 16, 10)
	_append_ellipsoid(verts, uvs, indices, Vector3( 0.0766, 1.095, 0.0), Vector3(0.0028, 0.0056, 0.0056), 16, 10)

	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


# ==============================================================================
# UTILITAIRES GÉOMÉTRIQUES (ENROULEMENT HORAIRE CW GODOT 4)
# ==============================================================================

static func _build_y_lathe_elliptic(
	profile: Array[Vector4],
	segs: int,
	cap_start: bool,
	cap_end: bool
) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_y_lathe_elliptic(verts, uvs, indices, profile, segs, cap_start, cap_end)
	var norms: PackedVector3Array = _compute_smooth_normals(verts, indices)
	return _commit_array_mesh(verts, norms, uvs, PackedColorArray(), indices)


static func _append_y_lathe_elliptic(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector4],
	segs: int,
	cap_start: bool,
	cap_end: bool
) -> void:
	var n_rings: int = profile.size()
	var stride: int = segs + 1
	var base_v: int = verts.size()
	var y_min: float = profile[0].x
	var y_max: float = profile[n_rings - 1].x
	var y_span: float = maxf(0.001, absf(y_max - y_min))

	for k: int in range(n_rings):
		var p: Vector4 = profile[k]
		var py: float = p.x
		var pz_c: float = p.y
		var rx: float = p.z
		var rz: float = p.w
		var v_coord: float = clampf((py - y_min) / y_span, 0.0, 1.0)
		for i: int in range(stride):
			var u_coord: float = float(i) / float(segs)
			var ang: float = TAU * u_coord
			verts.append(Vector3(rx * cos(ang), py, pz_c - rz * sin(ang)))
			uvs.append(Vector2(u_coord, v_coord))

	for k: int in range(n_rings - 1):
		for i: int in range(segs):
			var a: int = base_v + k * stride + i
			var b: int = a + 1
			var d: int = base_v + (k + 1) * stride + i
			var c: int = d + 1
			# CW sortant : (a, d, b) et (d, c, b)
			indices.append(a)
			indices.append(d)
			indices.append(b)
			indices.append(d)
			indices.append(c)
			indices.append(b)

	if cap_start:
		var p0: Vector4 = profile[0]
		var c_idx: int = verts.size()
		verts.append(Vector3(0.0, p0.x, p0.y))
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(segs):
			var a: int = base_v + i
			var b: int = a + 1
			# Normale -Y : (c, a, b) => (b - c).cross(a - c) = (0, -1, 0)
			indices.append(c_idx)
			indices.append(a)
			indices.append(b)

	if cap_end:
		var pe: Vector4 = profile[n_rings - 1]
		var c_idx: int = verts.size()
		verts.append(Vector3(0.0, pe.x, pe.y))
		uvs.append(Vector2(0.5, 1.0))
		var top_base: int = base_v + (n_rings - 1) * stride
		for i: int in range(segs):
			var a: int = top_base + i
			var b: int = a + 1
			# Normale +Y : (c, b, a) => (a - c).cross(b - c) = (0, +1, 0)
			indices.append(c_idx)
			indices.append(b)
			indices.append(a)


static func _append_x_lathe(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	profile: Array[Vector2],
	y_center: float,
	segs: int,
	cap_start: bool,
	cap_end: bool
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
			verts.append(Vector3(px, y_center + r * sin(ang), r * cos(ang)))
			uvs.append(Vector2(u_coord, v_coord))

	for k: int in range(n_rings - 1):
		for i: int in range(segs):
			var a: int = base_v + k * stride + i
			var b: int = a + 1
			var d: int = base_v + (k + 1) * stride + i
			var c: int = d + 1
			# CW sortant le long de +X : (a, b, d) et (b, c, d)
			indices.append(a)
			indices.append(b)
			indices.append(d)
			indices.append(b)
			indices.append(c)
			indices.append(d)

	if cap_start:
		var c_idx: int = verts.size()
		verts.append(Vector3(profile[0].x, y_center, 0.0))
		uvs.append(Vector2(0.5, 0.0))
		for i: int in range(segs):
			var a: int = base_v + i
			var b: int = a + 1
			# Normale -X : (c, b, a) => (a - c).cross(b - c) = (-1, 0, 0)
			indices.append(c_idx)
			indices.append(b)
			indices.append(a)

	if cap_end:
		var c_idx: int = verts.size()
		verts.append(Vector3(profile[n_rings - 1].x, y_center, 0.0))
		uvs.append(Vector2(0.5, 1.0))
		var end_base: int = base_v + (n_rings - 1) * stride
		for i: int in range(segs):
			var a: int = end_base + i
			var b: int = a + 1
			# Normale +X : (c, a, b) => (b - c).cross(a - c) = (+1, 0, 0)
			indices.append(c_idx)
			indices.append(a)
			indices.append(b)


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

static func _create_blade_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.88, 0.90, 0.94)
	mat.metallic = 0.90
	mat.roughness = 0.34

	var noise_albedo: FastNoiseLite = FastNoiseLite.new()
	noise_albedo.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_albedo.frequency = 0.045
	noise_albedo.fractal_octaves = 4
	noise_albedo.seed = 411

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([
		Color(0.76, 0.78, 0.82),
		Color(0.92, 0.94, 0.97),
		Color(1.0, 1.0, 1.0),
	])

	var tex_albedo: NoiseTexture2D = NoiseTexture2D.new()
	tex_albedo.width = 256
	tex_albedo.height = 256
	tex_albedo.seamless = true
	tex_albedo.noise = noise_albedo
	tex_albedo.color_ramp = grad
	mat.albedo_texture = tex_albedo

	var tex_normal: NoiseTexture2D = NoiseTexture2D.new()
	tex_normal.width = 256
	tex_normal.height = 256
	tex_normal.seamless = true
	tex_normal.as_normal_map = true
	tex_normal.bump_strength = 1.6
	tex_normal.noise = noise_albedo
	mat.normal_enabled = true
	mat.normal_texture = tex_normal
	mat.normal_scale = 0.25

	return mat


static func _create_forged_steel_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.35, 0.40)
	mat.metallic = 0.90
	mat.roughness = 0.38

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.07
	noise.fractal_octaves = 4
	noise.seed = 523

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([
		Color(0.78, 0.80, 0.84),
		Color(1.0, 1.0, 1.0),
	])

	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 192
	tex.height = 192
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	mat.albedo_texture = tex

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 192
	tex_n.height = 192
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.8
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.28

	return mat


static func _create_rivet_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.66, 0.69, 0.74)
	mat.metallic = 0.95
	mat.roughness = 0.24
	return mat


static func _create_wood_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.metallic = 0.0
	mat.roughness = 0.44
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.14
	mat.clearcoat_roughness = 0.28
	mat.uv1_scale = uv_scale

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.032
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.55
	noise.seed = 739

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.56, 0.82, 1.0])
	grad.colors = PackedColorArray([
		Color(0.30, 0.17, 0.075),
		Color(0.49, 0.30, 0.145),
		Color(0.64, 0.43, 0.230),
		Color(0.45, 0.27, 0.125),
		Color(0.68, 0.47, 0.260),
	])

	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	mat.albedo_texture = tex

	var tex_n: NoiseTexture2D = NoiseTexture2D.new()
	tex_n.width = 256
	tex_n.height = 256
	tex_n.seamless = true
	tex_n.as_normal_map = true
	tex_n.bump_strength = 1.4
	tex_n.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = tex_n
	mat.normal_scale = 0.22

	return mat
