class_name TreeMeshBuilder
extends RefCounted

## Construit 4 espèces d'arbres stylisés en ArrayMesh multi-surfaces partagés
## (100 % procédural, zéro asset externe, fidèles aux modèles Blender) :
## 0 = Sapin Boréal, 1 = Chêne Feuillu, 2 = Bouleau d'Automne, 3 = Arbre Sec de Carrière.

enum Species {
	PINE = 0,
	OAK = 1,
	BIRCH = 2,
	DEAD = 3,
}


static func build_all_species_meshes() -> Dictionary:
	return {
		Species.PINE: build_pine_mesh(),
		Species.OAK: build_oak_mesh(),
		Species.BIRCH: build_birch_mesh(),
		Species.DEAD: build_dead_tree_mesh(),
	}


# ==============================================================================
# 1. SAPIN BORÉAL (Tronc + racines + 5 étages d'aiguilles dentelées 2 tons)
# ==============================================================================
static func build_pine_mesh() -> ArrayMesh:
	var v_trunk: PackedVector3Array = PackedVector3Array()
	var n_trunk: PackedVector3Array = PackedVector3Array()
	var v_dark: PackedVector3Array = PackedVector3Array()
	var n_dark: PackedVector3Array = PackedVector3Array()
	var v_light: PackedVector3Array = PackedVector3Array()
	var n_light: PackedVector3Array = PackedVector3Array()

	_add_tube(v_trunk, n_trunk, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.02, 1.2, -0.01),
		Vector3(-0.01, 2.6, 0.02),
		Vector3(0.0, 4.1, 0.0),
	], [0.24, 0.17, 0.11, 0.04], 8)
	_add_root_flares(v_trunk, n_trunk, 0.22, 4, 0.38, 0.34, 11)

	_add_pine_tier(v_dark, n_dark, 1.05, 1.25, 1.28, 0.36, 12, 0.16, 0.0, 101)
	_add_pine_tier(v_dark, n_dark, 1.88, 1.18, 1.05, 0.28, 12, 0.14, 0.31, 102)
	_add_pine_tier(v_light, n_light, 2.64, 1.08, 0.82, 0.22, 10, 0.11, 0.62, 103)
	_add_pine_tier(v_light, n_light, 3.32, 0.96, 0.58, 0.14, 10, 0.08, 0.95, 104)
	_add_pine_tier(v_light, n_light, 3.92, 0.86, 0.36, 0.02, 8, 0.05, 1.20, 105)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_trunk, n_trunk, _make_mat(Color(0.32, 0.19, 0.11), 0.88))
	_commit_surface(mesh, v_dark, n_dark, _make_mat(Color(0.11, 0.31, 0.17), 0.80))
	_commit_surface(mesh, v_light, n_light, _make_mat(Color(0.18, 0.44, 0.23), 0.78))
	return mesh


# ==============================================================================
# 2. CHÊNE FEUILLU (Tronc noueux + 5 racines + 4 branches + canopée 2 tons)
# ==============================================================================
static func build_oak_mesh() -> ArrayMesh:
	var v_trunk: PackedVector3Array = PackedVector3Array()
	var n_trunk: PackedVector3Array = PackedVector3Array()
	var v_base: PackedVector3Array = PackedVector3Array()
	var n_base: PackedVector3Array = PackedVector3Array()
	var v_top: PackedVector3Array = PackedVector3Array()
	var n_top: PackedVector3Array = PackedVector3Array()

	_add_tube(v_trunk, n_trunk, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.05, 0.75, -0.04),
		Vector3(-0.04, 1.55, 0.03),
		Vector3(0.02, 2.30, 0.02),
	], [0.34, 0.25, 0.21, 0.16], 8)
	_add_root_flares(v_trunk, n_trunk, 0.32, 5, 0.52, 0.45, 21)

	_add_tube(v_trunk, n_trunk, [Vector3(0.0, 1.95, 0.0), Vector3(0.58, 2.55, 0.34), Vector3(1.02, 2.92, 0.52)], [0.14, 0.10, 0.06], 6)
	_add_tube(v_trunk, n_trunk, [Vector3(0.0, 2.02, 0.0), Vector3(-0.64, 2.62, 0.28), Vector3(-1.05, 3.04, 0.44)], [0.14, 0.10, 0.06], 6)
	_add_tube(v_trunk, n_trunk, [Vector3(0.0, 2.08, 0.0), Vector3(0.08, 2.68, -0.62), Vector3(0.14, 3.08, -1.00)], [0.13, 0.09, 0.055], 6)
	_add_tube(v_trunk, n_trunk, [Vector3(0.02, 2.25, 0.02), Vector3(-0.12, 3.05, 0.08)], [0.13, 0.07], 6)

	var base_puffs: Array = [
		[Vector3(0.92, 2.95, 0.48), 0.78, Vector3(1.12, 0.78, 1.05), 201],
		[Vector3(-0.94, 3.06, 0.42), 0.80, Vector3(1.10, 0.80, 1.08), 202],
		[Vector3(0.12, 3.08, -0.92), 0.76, Vector3(1.08, 0.78, 1.05), 203],
		[Vector3(0.36, 3.16, 0.86), 0.72, Vector3(1.04, 0.80, 1.02), 204],
		[Vector3(-0.55, 3.10, -0.62), 0.72, Vector3(1.05, 0.78, 1.04), 205],
	]
	for p: Array in base_puffs:
		_add_faceted_puff(v_base, n_base, p[0] as Vector3, float(p[1]), p[2] as Vector3, int(p[3]))

	var top_puffs: Array = [
		[Vector3(0.0, 3.72, 0.04), 0.92, Vector3(1.16, 0.82, 1.12), 206],
		[Vector3(0.64, 3.48, -0.24), 0.68, Vector3(1.08, 0.78, 1.04), 207],
		[Vector3(-0.52, 3.55, 0.22), 0.70, Vector3(1.06, 0.80, 1.04), 208],
		[Vector3(0.08, 4.02, 0.42), 0.56, Vector3(1.05, 0.76, 1.05), 209],
	]
	for p: Array in top_puffs:
		_add_faceted_puff(v_top, n_top, p[0] as Vector3, float(p[1]), p[2] as Vector3, int(p[3]))

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_trunk, n_trunk, _make_mat(Color(0.37, 0.24, 0.14), 0.90))
	_commit_surface(mesh, v_base, n_base, _make_mat(Color(0.20, 0.46, 0.16), 0.80))
	_commit_surface(mesh, v_top, n_top, _make_mat(Color(0.34, 0.60, 0.21), 0.76))
	return mesh


# ==============================================================================
# 3. BOULEAU D'AUTOMNE (Double tronc blanc + stries anthracite + feuillage or/ambre)
# ==============================================================================
static func build_birch_mesh() -> ArrayMesh:
	var v_bark: PackedVector3Array = PackedVector3Array()
	var n_bark: PackedVector3Array = PackedVector3Array()
	var v_stripes: PackedVector3Array = PackedVector3Array()
	var n_stripes: PackedVector3Array = PackedVector3Array()
	var v_gold: PackedVector3Array = PackedVector3Array()
	var n_gold: PackedVector3Array = PackedVector3Array()
	var v_amber: PackedVector3Array = PackedVector3Array()
	var n_amber: PackedVector3Array = PackedVector3Array()

	var stem_main: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.06, 0.95, -0.03),
		Vector3(0.14, 2.05, 0.04),
		Vector3(0.06, 3.15, 0.10),
		Vector3(-0.02, 4.05, 0.06),
	]
	var rad_main: Array[float] = [0.19, 0.145, 0.115, 0.08, 0.035]
	_add_tube(v_bark, n_bark, stem_main, rad_main, 8)

	var stem_sec: Array[Vector3] = [
		Vector3(-0.08, 0.0, 0.04),
		Vector3(-0.28, 1.05, 0.12),
		Vector3(-0.48, 2.15, 0.18),
		Vector3(-0.56, 3.10, 0.12),
	]
	var rad_sec: Array[float] = [0.13, 0.10, 0.075, 0.035]
	_add_tube(v_bark, n_bark, stem_sec, rad_sec, 7)

	_add_root_flares(v_bark, n_bark, 0.18, 4, 0.32, 0.26, 31)
	_add_tube(v_bark, n_bark, [Vector3(0.12, 2.35, 0.05), Vector3(0.52, 3.05, -0.24), Vector3(0.76, 3.55, -0.38)], [0.065, 0.045, 0.025], 6)
	_add_tube(v_bark, n_bark, [Vector3(0.08, 2.85, 0.08), Vector3(-0.24, 3.55, -0.35)], [0.055, 0.028], 6)
	_add_tube(v_bark, n_bark, [Vector3(-0.46, 2.20, 0.16), Vector3(-0.78, 2.85, -0.10)], [0.055, 0.026], 6)

	# Anneaux anthracite caractéristiques du bouleau le long des 2 troncs
	for frac: float in [0.12, 0.24, 0.37, 0.50, 0.64, 0.77]:
		_add_birch_band(v_stripes, n_stripes, stem_main, rad_main, frac, 0.055)
	for frac: float in [0.18, 0.36, 0.56, 0.74]:
		_add_birch_band(v_stripes, n_stripes, stem_sec, rad_sec, frac, 0.045)

	var gold_puffs: Array = [
		[Vector3(0.02, 4.15, 0.08), 0.66, Vector3(0.95, 1.08, 0.92), 301],
		[Vector3(0.68, 3.60, -0.32), 0.62, Vector3(1.02, 0.92, 0.98), 302],
		[Vector3(-0.62, 3.30, 0.16), 0.64, Vector3(0.96, 0.96, 1.02), 303],
		[Vector3(-0.18, 3.65, 0.56), 0.58, Vector3(0.98, 0.96, 0.95), 304],
	]
	for p: Array in gold_puffs:
		_add_faceted_puff(v_gold, n_gold, p[0] as Vector3, float(p[1]), p[2] as Vector3, int(p[3]))

	var amber_puffs: Array = [
		[Vector3(-0.82, 2.95, -0.12), 0.54, Vector3(1.04, 0.88, 0.96), 305],
		[Vector3(0.46, 3.35, 0.34), 0.56, Vector3(0.98, 0.90, 1.02), 306],
		[Vector3(-0.24, 3.62, -0.44), 0.55, Vector3(1.02, 0.92, 0.96), 307],
		[Vector3(0.18, 4.62, 0.02), 0.44, Vector3(0.92, 1.02, 0.92), 308],
	]
	for p: Array in amber_puffs:
		_add_faceted_puff(v_amber, n_amber, p[0] as Vector3, float(p[1]), p[2] as Vector3, int(p[3]))

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_bark, n_bark, _make_mat(Color(0.86, 0.84, 0.79), 0.74))
	_commit_surface(mesh, v_stripes, n_stripes, _make_mat(Color(0.14, 0.13, 0.13), 0.84))
	_commit_surface(mesh, v_gold, n_gold, _make_mat(Color(0.88, 0.67, 0.14), 0.74))
	_commit_surface(mesh, v_amber, n_amber, _make_mat(Color(0.80, 0.43, 0.09), 0.76))
	return mesh


# ==============================================================================
# 4. ARBRE SEC DE CARRIÈRE (Tronc tordu grisé + branches mortes + mousse)
# ==============================================================================
static func build_dead_tree_mesh() -> ArrayMesh:
	var v_wood: PackedVector3Array = PackedVector3Array()
	var n_wood: PackedVector3Array = PackedVector3Array()
	var v_moss: PackedVector3Array = PackedVector3Array()
	var n_moss: PackedVector3Array = PackedVector3Array()

	_add_tube(v_wood, n_wood, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.08, 0.72, -0.06),
		Vector3(0.22, 1.55, -0.02),
		Vector3(0.14, 2.45, 0.14),
		Vector3(0.28, 3.25, 0.24),
		Vector3(0.36, 3.72, 0.28),
	], [0.32, 0.24, 0.19, 0.13, 0.075, 0.025], 8)
	_add_root_flares(v_wood, n_wood, 0.30, 5, 0.62, 0.48, 41)

	var limbs: Array = [
		[[Vector3(0.18, 1.68, 0.02), Vector3(0.76, 2.22, -0.32), Vector3(1.18, 2.66, -0.44), Vector3(1.38, 2.98, -0.36)], [0.12, 0.08, 0.045, 0.015]],
		[[Vector3(0.76, 2.22, -0.32), Vector3(0.98, 2.52, -0.78), Vector3(1.12, 2.75, -0.96)], [0.06, 0.035, 0.012]],
		[[Vector3(0.16, 2.02, 0.08), Vector3(-0.48, 2.58, 0.36), Vector3(-0.98, 3.04, 0.56), Vector3(-1.26, 3.22, 0.62)], [0.115, 0.075, 0.04, 0.014]],
		[[Vector3(-0.48, 2.58, 0.36), Vector3(-0.72, 3.12, 0.02), Vector3(-0.82, 3.42, -0.14)], [0.055, 0.032, 0.012]],
		[[Vector3(0.18, 2.52, 0.16), Vector3(0.04, 3.05, 0.72), Vector3(-0.12, 3.48, 1.05)], [0.085, 0.05, 0.016]],
		[[Vector3(0.24, 3.00, 0.22), Vector3(0.72, 3.55, 0.52), Vector3(0.96, 3.85, 0.66)], [0.06, 0.035, 0.014]],
		[[Vector3(0.06, 1.15, -0.04), Vector3(-0.46, 1.48, -0.34), Vector3(-0.64, 1.56, -0.48)], [0.075, 0.045, 0.02]],
	]
	for limb: Array in limbs:
		var pts: Array[Vector3] = []
		for pt: Variant in limb[0] as Array:
			pts.append(pt as Vector3)
		var rads: Array[float] = []
		for rv: Variant in limb[1] as Array:
			rads.append(float(rv))
		_add_tube(v_wood, n_wood, pts, rads, 6)

	_add_faceted_puff(v_moss, n_moss, Vector3(0.28, 0.26, -0.22), 0.18, Vector3(1.2, 0.65, 1.1), 401)
	_add_faceted_puff(v_moss, n_moss, Vector3(-0.34, 0.22, 0.18), 0.16, Vector3(1.15, 0.60, 1.05), 402)
	_add_faceted_puff(v_moss, n_moss, Vector3(0.16, 2.08, 0.08), 0.14, Vector3(1.1, 0.70, 1.1), 403)

	var mesh: ArrayMesh = ArrayMesh.new()
	_commit_surface(mesh, v_wood, n_wood, _make_mat(Color(0.42, 0.39, 0.36), 0.93))
	_commit_surface(mesh, v_moss, n_moss, _make_mat(Color(0.32, 0.40, 0.18), 0.88))
	return mesh


# ==============================================================================
# PRIMITIVES GÉOMÉTRIQUES PROCEDURALES (Orientation normale garantie vers l'extérieur)
# ==============================================================================
static func _add_tube(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	points: Array[Vector3],
	radii: Array[float],
	segs: int
) -> void:
	var n_pts: int = points.size()
	var rings: Array = []

	for i: int in range(n_pts):
		var p: Vector3 = points[i]
		var r: float = radii[i]
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - p).normalized()
		elif i == n_pts - 1:
			tangent = (p - points[i - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()

		var ref: Vector3 = Vector3.RIGHT if absf(tangent.y) > 0.92 else Vector3.UP
		var side_x: Vector3 = tangent.cross(ref).normalized()
		var side_z: Vector3 = tangent.cross(side_x).normalized()

		var ring: Array[Vector3] = []
		for s: int in range(segs):
			var a: float = (float(s) / float(segs)) * TAU
			var v: Vector3 = p + (side_x * cos(a) + side_z * sin(a)) * r
			if v.y < 0.0:
				v.y = 0.0
			ring.append(v)
		rings.append(ring)

	for i: int in range(n_pts - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var seg_center: Vector3 = (points[i] + points[i + 1]) * 0.5
		for s: int in range(segs):
			var sn: int = (s + 1) % segs
			var a: Vector3 = r0[s] as Vector3
			var b: Vector3 = r0[sn] as Vector3
			var c: Vector3 = r1[sn] as Vector3
			var d: Vector3 = r1[s] as Vector3
			var hint: Vector3 = ((a + b + c + d) * 0.25) - seg_center
			_push_quad_outward(verts, normals, a, b, c, d, hint)

	# Capuchon supérieur
	var top_ring: Array = rings[n_pts - 1]
	var top_center: Vector3 = points[n_pts - 1]
	var top_dir: Vector3 = (points[n_pts - 1] - points[n_pts - 2]).normalized()
	for s: int in range(segs):
		var sn: int = (s + 1) % segs
		_push_tri_outward(verts, normals, top_center, top_ring[s] as Vector3, top_ring[sn] as Vector3, top_dir)


static func _add_root_flares(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	base_r: float,
	count: int,
	length: float,
	height: float,
	seed_val: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	for i: int in range(count):
		var ang: float = (float(i) / float(count)) * TAU + rng.randf_range(-0.22, 0.22)
		var dx: float = cos(ang)
		var dz: float = sin(ang)
		var pts: Array[Vector3] = [
			Vector3(dx * base_r * 0.45, height, dz * base_r * 0.45),
			Vector3(dx * (base_r + length * 0.50), height * 0.36, dz * (base_r + length * 0.50)),
			Vector3(dx * (base_r + length), 0.0, dz * (base_r + length)),
		]
		var rads: Array[float] = [base_r * 0.52, base_r * 0.34, base_r * 0.14]
		_add_tube(verts, normals, pts, rads, 5)


static func _add_birch_band(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	spine: Array[Vector3],
	radii: Array[float],
	frac: float,
	band_h: float
) -> void:
	var n: int = spine.size() - 1
	var f_scaled: float = clampf(frac, 0.05, 0.92) * float(n)
	var seg_i: int = mini(n - 1, int(floor(f_scaled)))
	var t: float = f_scaled - float(seg_i)
	var center: Vector3 = spine[seg_i].lerp(spine[seg_i + 1], t)
	var r: float = lerpf(radii[seg_i], radii[seg_i + 1], t) + 0.008
	var tangent: Vector3 = (spine[seg_i + 1] - spine[seg_i]).normalized()
	_add_tube(
		verts,
		normals,
		[center - tangent * (band_h * 0.5), center + tangent * (band_h * 0.5)],
		[r, r * 0.98],
		8
	)


static func _add_pine_tier(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	y_bot: float,
	height: float,
	r_bot: float,
	r_top: float,
	segs: int,
	droop: float,
	yaw: float,
	seed_val: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var y_center: float = y_bot + height * 0.5
	var bot_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	var top_ring: Array[Vector3] = []

	for s: int in range(segs):
		var a: float = yaw + (float(s) / float(segs)) * TAU
		var ca: float = cos(a)
		var sa: float = sin(a)
		var tip_mult: float = 1.14 if (s % 2 == 0) else 0.86
		var r_b: float = r_bot * tip_mult * rng.randf_range(0.95, 1.05)
		var y_drop: float = -droop if (s % 2 == 0) else 0.04
		bot_ring.append(Vector3(r_b * ca, y_bot + y_drop, r_b * sa))

		var r_m: float = r_bot * 0.56 * rng.randf_range(0.94, 1.06)
		mid_ring.append(Vector3(r_m * ca, y_center + height * 0.06, r_m * sa))
		top_ring.append(Vector3(r_top * ca, y_bot + height, r_top * sa))

	var c_low: Vector3 = Vector3(0.0, y_bot + height * 0.25, 0.0)
	var c_hi: Vector3 = Vector3(0.0, y_bot + height * 0.72, 0.0)
	var c_bot: Vector3 = Vector3(0.0, y_bot, 0.0)
	var c_top: Vector3 = Vector3(0.0, y_bot + height, 0.0)

	for s: int in range(segs):
		var sn: int = (s + 1) % segs
		var q1_hint: Vector3 = ((bot_ring[s] + bot_ring[sn] + mid_ring[sn] + mid_ring[s]) * 0.25) - c_low
		_push_quad_outward(verts, normals, bot_ring[s], bot_ring[sn], mid_ring[sn], mid_ring[s], q1_hint)
		var q2_hint: Vector3 = ((mid_ring[s] + mid_ring[sn] + top_ring[sn] + top_ring[s]) * 0.25) - c_hi
		_push_quad_outward(verts, normals, mid_ring[s], mid_ring[sn], top_ring[sn], top_ring[s], q2_hint)
		_push_tri_outward(verts, normals, c_bot, bot_ring[s], bot_ring[sn], Vector3.DOWN)
		_push_tri_outward(verts, normals, c_top, top_ring[s], top_ring[sn], Vector3.UP)


static func _add_faceted_puff(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	center: Vector3,
	radius: float,
	scale_xyz: Vector3,
	seed_val: int
) -> void:
	# Icosphère facettée (1 subdivision = 80 faces) légère et stylisée
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var raw_pts: Array[Vector3] = [
		Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1),
	]
	for i: int in range(raw_pts.size()):
		raw_pts[i] = raw_pts[i].normalized()

	var base_tris: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]

	# 1 passe de subdivision pour une silhouette organique low-poly
	var mid_cache: Dictionary = {}
	var pts: Array[Vector3] = raw_pts.duplicate()
	var sub_tris: Array = []

	for tri: Array in base_tris:
		var i0: int = int(tri[0])
		var i1: int = int(tri[1])
		var i2: int = int(tri[2])
		var m01: int = _get_mid_index(i0, i1, pts, mid_cache)
		var m12: int = _get_mid_index(i1, i2, pts, mid_cache)
		var m20: int = _get_mid_index(i2, i0, pts, mid_cache)
		sub_tris.append([i0, m01, m20])
		sub_tris.append([i1, m12, m01])
		sub_tris.append([i2, m20, m12])
		sub_tris.append([m01, m12, m20])

	# Déformation organique légère par sommet
	for i: int in range(pts.size()):
		var j: float = rng.randf_range(0.88, 1.12)
		var p: Vector3 = pts[i] * (radius * j)
		pts[i] = Vector3(p.x * scale_xyz.x, p.y * scale_xyz.y, p.z * scale_xyz.z) + center

	for tri: Array in sub_tris:
		var a: Vector3 = pts[int(tri[0])]
		var b: Vector3 = pts[int(tri[1])]
		var c: Vector3 = pts[int(tri[2])]
		var hint: Vector3 = ((a + b + c) / 3.0) - center
		_push_tri_outward(verts, normals, a, b, c, hint)


static func _get_mid_index(a: int, b: int, pts: Array[Vector3], cache: Dictionary) -> int:
	var k0: int = mini(a, b)
	var k1: int = maxi(a, b)
	var key: int = (k0 << 16) | k1
	if cache.has(key):
		return int(cache[key])
	var mid: Vector3 = ((pts[a] + pts[b]) * 0.5).normalized()
	var idx: int = pts.size()
	pts.append(mid)
	cache[key] = idx
	return idx


static func _push_quad_outward(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	outward_hint: Vector3
) -> void:
	_push_tri_outward(verts, normals, a, b, c, outward_hint)
	_push_tri_outward(verts, normals, a, c, d, outward_hint)


static func _push_tri_outward(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	outward_hint: Vector3
) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	var vb: Vector3 = b
	var vc: Vector3 = c
	if n.dot(outward_hint) < 0.0:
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


static func _make_mat(col: Color, rough: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = 0.0
	return mat
