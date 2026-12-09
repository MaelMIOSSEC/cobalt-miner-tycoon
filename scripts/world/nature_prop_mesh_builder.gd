class_name NaturePropMeshBuilder
extends RefCounted

## Génère en 100 % procédural (ArrayMesh multi-surfaces strictement partagés, zéro asset externe)
## les 4 types de pierres et 4 types de buissons stylisés modélisés dans Blender.

enum RockType {
	MOSSY_BOULDER = 0,
	RUBBLE_CLUSTER = 1,
	LAYERED_SLAB = 2,
	COBALT_BASALT = 3,
}

enum BushType {
	GREEN_SHRUB = 0,
	BERRY_SHRUB = 1,
	AUTUMN_SHRUB = 2,
	FERN_TUFT = 3,
}


static func build_all_rock_meshes() -> Dictionary:
	return {
		RockType.MOSSY_BOULDER: build_mossy_boulder_mesh(),
		RockType.RUBBLE_CLUSTER: build_rubble_cluster_mesh(),
		RockType.LAYERED_SLAB: build_layered_slab_mesh(),
		RockType.COBALT_BASALT: build_cobalt_basalt_mesh(),
	}


static func build_all_bush_meshes() -> Dictionary:
	return {
		BushType.GREEN_SHRUB: build_green_shrub_mesh(),
		BushType.BERRY_SHRUB: build_berry_shrub_mesh(),
		BushType.AUTUMN_SHRUB: build_autumn_shrub_mesh(),
		BushType.FERN_TUFT: build_fern_tuft_mesh(),
	}


# ==============================================================================
# 4 TYPES DE PIERRES / ROCHERS (base posée sur Y = 0.0)
# ==============================================================================
static func build_mossy_boulder_mesh() -> ArrayMesh:
	var v_rock: PackedVector3Array = PackedVector3Array()
	var n_rock: PackedVector3Array = PackedVector3Array()
	var v_moss: PackedVector3Array = PackedVector3Array()
	var n_moss: PackedVector3Array = PackedVector3Array()

	_add_faceted_rock(v_rock, n_rock, Vector3(0.0, 0.0, 0.0), 0.62, Vector3(1.18, 0.78, 0.96), 101)
	_add_faceted_rock(v_rock, n_rock, Vector3(0.52, 0.0, 0.24), 0.26, Vector3(1.15, 0.65, 0.95), 102)
	_add_puff(v_moss, n_moss, Vector3(-0.08, 0.84, 0.04), 0.45, Vector3(1.12, 0.36, 0.95), 103, false)
	_add_puff(v_moss, n_moss, Vector3(0.24, 0.74, -0.10), 0.26, Vector3(1.05, 0.38, 0.95), 104, false)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_rock, n_rock, _make_mat(Color(0.46, 0.47, 0.49), 0.88))
	_commit_surface(mesh, v_moss, n_moss, _make_mat(Color(0.26, 0.48, 0.16), 0.86))
	return mesh


static func build_rubble_cluster_mesh() -> ArrayMesh:
	var v_dark: PackedVector3Array = PackedVector3Array()
	var n_dark: PackedVector3Array = PackedVector3Array()
	var v_light: PackedVector3Array = PackedVector3Array()
	var n_light: PackedVector3Array = PackedVector3Array()

	_add_faceted_rock(v_dark, n_dark, Vector3(-0.12, 0.0, -0.06), 0.44, Vector3(1.10, 1.08, 0.88), 201)
	_add_faceted_rock(v_dark, n_dark, Vector3(0.36, 0.0, -0.20), 0.24, Vector3(1.20, 0.68, 0.92), 202)
	_add_faceted_rock(v_light, n_light, Vector3(0.28, 0.0, 0.22), 0.36, Vector3(1.15, 0.72, 0.96), 203)
	_add_faceted_rock(v_light, n_light, Vector3(-0.38, 0.0, 0.28), 0.22, Vector3(1.08, 0.62, 1.02), 204)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_dark, n_dark, _make_mat(Color(0.36, 0.39, 0.44), 0.85))
	_commit_surface(mesh, v_light, n_light, _make_mat(Color(0.62, 0.60, 0.56), 0.86))
	return mesh


static func build_layered_slab_mesh() -> ArrayMesh:
	var v_slab: PackedVector3Array = PackedVector3Array()
	var n_slab: PackedVector3Array = PackedVector3Array()

	_add_faceted_rock(v_slab, n_slab, Vector3(0.0, 0.0, 0.0), 0.64, Vector3(1.28, 0.36, 1.02), 301)
	_add_faceted_rock(v_slab, n_slab, Vector3(-0.12, 0.26, -0.06), 0.46, Vector3(1.20, 0.34, 0.96), 302)
	_add_faceted_rock(v_slab, n_slab, Vector3(-0.22, 0.48, -0.10), 0.28, Vector3(1.12, 0.32, 0.92), 303)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_slab, n_slab, _make_mat(Color(0.60, 0.58, 0.54), 0.86))
	return mesh


static func build_cobalt_basalt_mesh() -> ArrayMesh:
	var v_rock: PackedVector3Array = PackedVector3Array()
	var n_rock: PackedVector3Array = PackedVector3Array()
	var v_crys: PackedVector3Array = PackedVector3Array()
	var n_crys: PackedVector3Array = PackedVector3Array()

	_add_faceted_rock(v_rock, n_rock, Vector3(0.0, 0.0, 0.0), 0.56, Vector3(1.14, 0.88, 1.02), 401)
	_add_faceted_rock(v_rock, n_rock, Vector3(-0.42, 0.0, 0.26), 0.24, Vector3(1.10, 0.72, 0.95), 402)

	_add_crystal_spire(v_crys, n_crys, Vector3(0.04, 0.78, 0.02), 0.48, 0.13, Vector3(0.14, 0.2, -0.18))
	_add_crystal_spire(v_crys, n_crys, Vector3(0.22, 0.68, 0.14), 0.36, 0.10, Vector3(0.36, 1.1, 0.30))
	_add_crystal_spire(v_crys, n_crys, Vector3(-0.16, 0.66, 0.16), 0.34, 0.095, Vector3(0.34, 2.3, -0.40))
	_add_crystal_spire(v_crys, n_crys, Vector3(0.08, 0.62, -0.22), 0.30, 0.085, Vector3(-0.40, 0.8, 0.22))

	var mat_cobalt: StandardMaterial3D = _make_mat(Color(0.10, 0.48, 1.0), 0.16, 0.25)
	mat_cobalt.emission_enabled = true
	mat_cobalt.emission = Color(0.08, 0.44, 1.0)
	mat_cobalt.emission_energy_multiplier = 2.0

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_rock, n_rock, _make_mat(Color(0.20, 0.22, 0.27), 0.84, 0.12))
	_commit_surface(mesh, v_crys, n_crys, mat_cobalt)
	return mesh


# ==============================================================================
# 4 TYPES DE BUISSONS (base posée sur Y = 0.0)
# ==============================================================================
static func build_green_shrub_mesh() -> ArrayMesh:
	var v_base: PackedVector3Array = PackedVector3Array()
	var n_base: PackedVector3Array = PackedVector3Array()
	var v_top: PackedVector3Array = PackedVector3Array()
	var n_top: PackedVector3Array = PackedVector3Array()

	_add_puff(v_base, n_base, Vector3(0.0, 0.34, 0.0), 0.44, Vector3(1.18, 0.85, 1.12), 501)
	_add_puff(v_base, n_base, Vector3(0.42, 0.25, 0.16), 0.32, Vector3(1.08, 0.84, 1.05), 502)
	_add_puff(v_base, n_base, Vector3(-0.40, 0.27, 0.18), 0.34, Vector3(1.12, 0.84, 1.04), 503)
	_add_puff(v_base, n_base, Vector3(-0.12, 0.26, -0.36), 0.32, Vector3(1.05, 0.82, 1.12), 504)

	_add_puff(v_top, n_top, Vector3(0.06, 0.62, 0.06), 0.34, Vector3(1.10, 0.82, 1.06), 505)
	_add_puff(v_top, n_top, Vector3(-0.28, 0.48, -0.06), 0.25, Vector3(1.05, 0.82, 1.05), 506)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_base, n_base, _make_mat(Color(0.18, 0.44, 0.15), 0.80))
	_commit_surface(mesh, v_top, n_top, _make_mat(Color(0.32, 0.58, 0.20), 0.76))
	return mesh


static func build_berry_shrub_mesh() -> ArrayMesh:
	var v_fol: PackedVector3Array = PackedVector3Array()
	var n_fol: PackedVector3Array = PackedVector3Array()
	var v_ber: PackedVector3Array = PackedVector3Array()
	var n_ber: PackedVector3Array = PackedVector3Array()

	_add_puff(v_fol, n_fol, Vector3(0.0, 0.36, 0.0), 0.46, Vector3(1.15, 0.88, 1.08), 601)
	_add_puff(v_fol, n_fol, Vector3(0.38, 0.26, -0.14), 0.32, Vector3(1.08, 0.84, 1.04), 602)
	_add_puff(v_fol, n_fol, Vector3(-0.36, 0.28, 0.14), 0.34, Vector3(1.06, 0.86, 1.08), 603)
	_add_puff(v_fol, n_fol, Vector3(0.04, 0.54, 0.26), 0.30, Vector3(1.05, 0.82, 1.02), 604)

	var spots: Array[Vector3] = [
		Vector3(0.18, 0.48, 0.46), Vector3(-0.24, 0.40, 0.44), Vector3(0.44, 0.36, 0.16),
		Vector3(-0.46, 0.34, 0.22), Vector3(0.04, 0.66, 0.48), Vector3(0.28, 0.40, -0.36),
		Vector3(-0.22, 0.42, -0.38), Vector3(0.08, 0.76, 0.12), Vector3(-0.32, 0.54, 0.32),
		Vector3(0.36, 0.44, 0.32), Vector3(-0.10, 0.32, 0.52), Vector3(0.48, 0.28, -0.18),
	]
	for idx: int in range(spots.size()):
		_add_puff(v_ber, n_ber, spots[idx], 0.058, Vector3.ONE, 620 + idx, false, false)

	var mat_berry: StandardMaterial3D = _make_mat(Color(0.92, 0.28, 0.10), 0.26)
	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_fol, n_fol, _make_mat(Color(0.13, 0.34, 0.14), 0.78))
	_commit_surface(mesh, v_ber, n_ber, mat_berry)
	return mesh


static func build_autumn_shrub_mesh() -> ArrayMesh:
	var v_amb: PackedVector3Array = PackedVector3Array()
	var n_amb: PackedVector3Array = PackedVector3Array()
	var v_gold: PackedVector3Array = PackedVector3Array()
	var n_gold: PackedVector3Array = PackedVector3Array()

	_add_puff(v_amb, n_amb, Vector3(0.0, 0.30, 0.0), 0.42, Vector3(1.25, 0.76, 1.15), 701)
	_add_puff(v_amb, n_amb, Vector3(-0.42, 0.22, -0.10), 0.30, Vector3(1.15, 0.74, 1.05), 702)
	_add_puff(v_amb, n_amb, Vector3(0.40, 0.24, 0.18), 0.32, Vector3(1.12, 0.74, 1.08), 703)

	_add_puff(v_gold, n_gold, Vector3(0.08, 0.52, 0.06), 0.32, Vector3(1.16, 0.76, 1.10), 704)
	_add_puff(v_gold, n_gold, Vector3(-0.26, 0.38, 0.24), 0.26, Vector3(1.08, 0.78, 1.06), 705)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_amb, n_amb, _make_mat(Color(0.76, 0.38, 0.09), 0.78))
	_commit_surface(mesh, v_gold, n_gold, _make_mat(Color(0.88, 0.68, 0.15), 0.74))
	return mesh


static func build_fern_tuft_mesh() -> ArrayMesh:
	var v_out: PackedVector3Array = PackedVector3Array()
	var n_out: PackedVector3Array = PackedVector3Array()
	var v_in: PackedVector3Array = PackedVector3Array()
	var n_in: PackedVector3Array = PackedVector3Array()

	for i: int in range(7):
		var yaw: float = (float(i) / 7.0) * TAU + 0.15
		_add_fern_frond(v_out, n_out, yaw, 0.76, 0.40, 0.17, 5)
	for i: int in range(5):
		var yaw: float = (float(i) / 5.0) * TAU + 0.55
		_add_fern_frond(v_in, n_in, yaw, 0.52, 0.56, 0.14, 5)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_out, n_out, _make_mat(Color(0.16, 0.42, 0.15), 0.74))
	_commit_surface(mesh, v_in, n_in, _make_mat(Color(0.32, 0.58, 0.19), 0.70))
	return mesh


# ==============================================================================
# PRIMITIVES GÉOMÉTRIQUES PROCEDURALES
# ==============================================================================
static func _add_faceted_rock(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	base_pos: Vector3,
	radius: float,
	scale_xyz: Vector3,
	seed_val: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var ico: Dictionary = _make_icosphere_data(true)
	var pts: Array[Vector3] = ico["verts"] as Array[Vector3]
	var tris: Array = ico["tris"] as Array

	var planes: Array = []
	for _k: int in range(3):
		var pn: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.1, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		planes.append([pn, rng.randf_range(0.68, 0.88)])

	var min_y: float = 999.0
	for i: int in range(pts.size()):
		var p: Vector3 = pts[i] * radius
		p = Vector3(p.x * scale_xyz.x, p.y * scale_xyz.y, p.z * scale_xyz.z)
		p *= rng.randf_range(0.84, 1.16)
		for pl: Array in planes:
			var pn: Vector3 = pl[0] as Vector3
			var lim: float = radius * float(pl[1])
			var d: float = p.dot(pn)
			if d > lim:
				p -= pn * (d - lim) * 0.65
		pts[i] = p
		if p.y < min_y:
			min_y = p.y

	var shift_y: float = base_pos.y - min_y
	var center_est: Vector3 = Vector3(base_pos.x, base_pos.y + radius * scale_xyz.y * 0.5, base_pos.z)
	for i: int in range(pts.size()):
		pts[i] = Vector3(pts[i].x + base_pos.x, maxf(base_pos.y, pts[i].y + shift_y), pts[i].z + base_pos.z)

	for tri: Array in tris:
		var a: Vector3 = pts[int(tri[0])]
		var b: Vector3 = pts[int(tri[1])]
		var c: Vector3 = pts[int(tri[2])]
		_push_tri_outward(verts, normals, a, b, c, ((a + b + c) / 3.0) - center_est)


static func _add_puff(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	center: Vector3,
	radius: float,
	scale_xyz: Vector3,
	seed_val: int,
	ground_clamp: bool = true,
	subdivide: bool = true
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var ico: Dictionary = _make_icosphere_data(subdivide)
	var pts: Array[Vector3] = ico["verts"] as Array[Vector3]
	var tris: Array = ico["tris"] as Array

	for i: int in range(pts.size()):
		var j: float = rng.randf_range(0.87, 1.13)
		var p: Vector3 = pts[i] * (radius * j)
		var wp: Vector3 = Vector3(p.x * scale_xyz.x, p.y * scale_xyz.y, p.z * scale_xyz.z) + center
		if ground_clamp and wp.y < 0.0:
			wp.y = 0.0
		pts[i] = wp

	for tri: Array in tris:
		var a: Vector3 = pts[int(tri[0])]
		var b: Vector3 = pts[int(tri[1])]
		var c: Vector3 = pts[int(tri[2])]
		_push_tri_outward(verts, normals, a, b, c, ((a + b + c) / 3.0) - center)


static func _add_crystal_spire(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	base_pos: Vector3,
	height: float,
	radius: float,
	rot_euler: Vector3
) -> void:
	var basis: Basis = Basis.from_euler(rot_euler)
	var segs: int = 6
	var bot_ring: Array[Vector3] = []
	var top_ring: Array[Vector3] = []
	for s: int in range(segs):
		var a: float = (float(s) / float(segs)) * TAU
		var ca: float = cos(a)
		var sa: float = sin(a)
		bot_ring.append(base_pos + basis * Vector3(radius * ca, -0.10, radius * sa))
		top_ring.append(base_pos + basis * Vector3(radius * 0.14 * ca, height, radius * 0.14 * sa))

	var center_mid: Vector3 = base_pos + basis * Vector3(0.0, height * 0.45, 0.0)
	var tip_center: Vector3 = base_pos + basis * Vector3(0.0, height + 0.04, 0.0)
	var up_dir: Vector3 = (basis * Vector3.UP).normalized()

	for s: int in range(segs):
		var sn: int = (s + 1) % segs
		var hint: Vector3 = ((bot_ring[s] + bot_ring[sn] + top_ring[sn] + top_ring[s]) * 0.25) - center_mid
		_push_quad_outward(verts, normals, bot_ring[s], bot_ring[sn], top_ring[sn], top_ring[s], hint)
		_push_tri_outward(verts, normals, tip_center, top_ring[s], top_ring[sn], up_dir)


static func _add_fern_frond(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	yaw: float,
	length: float,
	arch_h: float,
	max_w: float,
	segs: int
) -> void:
	var rot: Basis = Basis(Vector3.UP, yaw)
	var rings: Array = []

	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var r_dist: float = 0.04 + t * length
		var y: float = sin(t * PI * 0.82) * arch_h + t * 0.06
		if i == segs:
			y = maxf(0.05, y - 0.08)
		var w: float = maxf(0.008, sin(t * PI) * max_w * (1.15 - 0.35 * t))
		var thick: float = 0.018 * (1.0 - 0.65 * t)
		var vl: Vector3 = rot * Vector3(r_dist, y, -w)
		var vr: Vector3 = rot * Vector3(r_dist, y, w)
		var vt: Vector3 = rot * Vector3(r_dist, y + thick, 0.0)
		var vb: Vector3 = rot * Vector3(r_dist, maxf(0.0, y - thick * 0.7), 0.0)
		rings.append([vl, vt, vr, vb])

	for i: int in range(segs):
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var mid: Vector3 = ((a[0] as Vector3) + (a[2] as Vector3) + (b[0] as Vector3) + (b[2] as Vector3)) * 0.25
		_push_quad_outward(verts, normals, a[0] as Vector3, a[1] as Vector3, b[1] as Vector3, b[0] as Vector3, Vector3.UP)
		_push_quad_outward(verts, normals, a[1] as Vector3, a[2] as Vector3, b[2] as Vector3, b[1] as Vector3, Vector3.UP)
		_push_quad_outward(verts, normals, a[2] as Vector3, a[3] as Vector3, b[3] as Vector3, b[2] as Vector3, Vector3.DOWN)
		_push_quad_outward(verts, normals, a[3] as Vector3, a[0] as Vector3, b[0] as Vector3, b[3] as Vector3, Vector3.DOWN)
		if mid.y < -10.0:
			break


static func _make_icosphere_data(subdivide: bool) -> Dictionary:
	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var raw: Array[Vector3] = [
		Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1),
	]
	for i: int in range(raw.size()):
		raw[i] = raw[i].normalized()

	var base_tris: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	if not subdivide:
		return { "verts": raw, "tris": base_tris }

	var pts: Array[Vector3] = raw.duplicate()
	var cache: Dictionary = {}
	var sub_tris: Array = []
	for tri: Array in base_tris:
		var i0: int = int(tri[0])
		var i1: int = int(tri[1])
		var i2: int = int(tri[2])
		var m01: int = _mid_idx(i0, i1, pts, cache)
		var m12: int = _mid_idx(i1, i2, pts, cache)
		var m20: int = _mid_idx(i2, i0, pts, cache)
		sub_tris.append([i0, m01, m20])
		sub_tris.append([i1, m12, m01])
		sub_tris.append([i2, m20, m12])
		sub_tris.append([m01, m12, m20])
	return { "verts": pts, "tris": sub_tris }


static func _mid_idx(a: int, b: int, pts: Array[Vector3], cache: Dictionary) -> int:
	var key: int = (mini(a, b) << 16) | maxi(a, b)
	if cache.has(key):
		return int(cache[key])
	var idx: int = pts.size()
	pts.append(((pts[a] + pts[b]) * 0.5).normalized())
	cache[key] = idx
	return idx


static func _push_quad_outward(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	hint: Vector3
) -> void:
	_push_tri_outward(verts, normals, a, b, c, hint)
	_push_tri_outward(verts, normals, a, c, d, hint)


static func _push_tri_outward(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	hint: Vector3
) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	var vb: Vector3 = b
	var vc: Vector3 = c
	if n.dot(hint) < 0.0:
		vb = c
		vc = b
		n = -n
	n = n.normalized()
	verts.append(a)
	verts.append(vb)
	verts.append(vc)
	normals.append(n)
	normals.append(n)
	normals.append(n)


static func _commit_surface(mesh: ArrayMesh, verts: PackedVector3Array, normals: PackedVector3Array, mat: Material) -> void:
	if verts.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var surf_idx: int = mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(surf_idx, mat)


static func _make_mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat
