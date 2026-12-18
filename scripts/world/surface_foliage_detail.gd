class_name SurfaceFoliageDetail
extends Node3D

## Micro-décors procéduraux de surface optimisés Intel UHD (2 draw calls au total) :
## - MultiMeshInstance3D #1 : ~950 touffes d'herbe groupées en nappes naturelles avec brise douce
## - MultiMeshInstance3D #2 : ~190 grappes de petites fleurs sauvages (ambre, crème, bleu cobalt)
## Disparaissent instantanément quand le joueur creuse le sol sous elles (zéro herbe flottante).

const GRASS_TARGET_COUNT: int = 1800
const FLOWER_TARGET_COUNT: int = 360
const BUCKET_SIZE: float = 9.0

var _terrain: TerrainManager
var _grass_mmi: MultiMeshInstance3D
var _flower_mmi: MultiMeshInstance3D
var _grass_mm: MultiMesh
var _flower_mm: MultiMesh

# Buckets spatiaux 2D (Vector2i -> Array[Dictionary]) pour masquer en O(1) les brins creusés
var _grass_buckets: Dictionary = {}
var _flower_buckets: Dictionary = {}


func build_foliage(terrain: TerrainManager) -> void:
	clear_all()
	_terrain = terrain
	if _terrain == null:
		return

	var cfg: MineGenerationConfig = _terrain.get_config()
	var world_seed: int = cfg.world_seed if cfg != null else GameConfig.WORLD_SEED
	var enclosure_half: float = cfg.enclosure_half_extent if cfg != null else GameConfig.ENCLOSURE_HALF_EXTENT
	var chute_center: Vector3 = cfg.chute_forecourt_center if cfg != null else GameConfig.CHUTE_FORECOURT_CENTER
	var chute_flat_r: float = cfg.chute_flat_radius if cfg != null else GameConfig.CHUTE_FLAT_RADIUS

	var mat: Material = _create_foliage_material()
	var patch_noise: FastNoiseLite = FastNoiseLite.new()
	patch_noise.seed = world_seed + 2401
	patch_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patch_noise.frequency = 0.085
	patch_noise.fractal_octaves = 2

	_spawn_grass_tufts(world_seed, enclosure_half, chute_center, chute_flat_r, patch_noise, mat)
	_spawn_wildflowers(world_seed, enclosure_half, chute_center, chute_flat_r, patch_noise, mat)

	if not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func clear_all() -> void:
	if _terrain != null and _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.disconnect(_on_terrain_modified)
	if is_instance_valid(_grass_mmi):
		_grass_mmi.queue_free()
	if is_instance_valid(_flower_mmi):
		_flower_mmi.queue_free()
	_grass_mmi = null
	_flower_mmi = null
	_grass_mm = null
	_flower_mm = null
	_grass_buckets.clear()
	_flower_buckets.clear()


func _create_foliage_material() -> Material:
	if ResourceLoader.exists("res://shaders/foliage_sway.gdshader"):
		var sh: Shader = load("res://shaders/foliage_sway.gdshader") as Shader
		if sh != null:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			return sm
	var std: StandardMaterial3D = StandardMaterial3D.new()
	std.vertex_color_use_as_albedo = true
	std.cull_mode = BaseMaterial3D.CULL_DISABLED
	std.roughness = 0.85
	return std


func _spawn_grass_tufts(
	world_seed: int,
	enclosure_half: float,
	chute_center: Vector3,
	chute_flat_r: float,
	patch_noise: FastNoiseLite,
	mat: Material
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world_seed + 3109
	var limit: float = enclosure_half - 2.9
	var chute_xz: Vector2 = Vector2(chute_center.x, chute_center.z)
	var cabin_xz: Vector2 = Vector2(GameConfig.CABIN_POSITION.x, GameConfig.CABIN_POSITION.z)
	var cabin_clear_r: float = GameConfig.CABIN_PROTECTED_RADIUS + 0.8

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var base_positions: Array[Vector3] = []

	var attempts: int = 0
	var max_attempts: int = GRASS_TARGET_COUNT * 4
	while transforms.size() < GRASS_TARGET_COUNT and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		if Vector2(x, z).distance_to(chute_xz) < chute_flat_r + 0.8:
			continue
		if Vector2(x, z).distance_to(cabin_xz) < cabin_clear_r:
			continue

		# Regroupe l'herbe en nappes naturelles (évite une distribution trop artificielle)
		var patch_v: float = (patch_noise.get_noise_2d(x, z) + 1.0) * 0.5
		if rng.randf() > clampf(patch_v * 1.15 + 0.15, 0.15, 0.96):
			continue

		var y: float = _terrain.get_surface_height(x, z)
		var normal: Vector3 = _sample_surface_normal(x, z)
		if normal.y < 0.72:
			continue

		var scale_xz: float = rng.randf_range(0.75, 1.38)
		var scale_y: float = rng.randf_range(0.72, 1.42)
		var basis: Basis = _make_ground_basis(normal, rng.randf_range(0.0, TAU))
		basis = basis.scaled(Vector3(scale_xz, scale_y, scale_xz))
		var pos: Vector3 = Vector3(x, y - 0.05, z)

		transforms.append(Transform3D(basis, pos))
		base_positions.append(Vector3(x, y - 0.25, z))

		# Nuance chaleureuse de prairie (mousse profonde -> vert tendre -> pointe dorée)
		var tint_t: float = clampf(patch_v * 0.65 + rng.randf() * 0.35, 0.0, 1.0)
		var col: Color = Color(0.55, 0.74, 0.42).lerp(Color(0.92, 0.96, 0.56), tint_t)
		colors.append(col)

	if transforms.is_empty():
		return

	_grass_mm = MultiMesh.new()
	_grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	_grass_mm.use_colors = true
	_grass_mm.mesh = _build_grass_tuft_mesh()
	_grass_mm.instance_count = transforms.size()

	for i: int in range(transforms.size()):
		_grass_mm.set_instance_transform(i, transforms[i])
		_grass_mm.set_instance_color(i, colors[i])
		_register_bucket(_grass_buckets, base_positions[i], i)

	_grass_mmi = MultiMeshInstance3D.new()
	_grass_mmi.name = "SurfaceGrassTuftsMultiMesh"
	_grass_mmi.multimesh = _grass_mm
	_grass_mmi.material_override = mat
	_grass_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grass_mmi)


func _spawn_wildflowers(
	world_seed: int,
	enclosure_half: float,
	chute_center: Vector3,
	chute_flat_r: float,
	patch_noise: FastNoiseLite,
	mat: Material
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world_seed + 4217
	var limit: float = enclosure_half - 3.2
	var chute_xz: Vector2 = Vector2(chute_center.x, chute_center.z)
	var cabin_xz: Vector2 = Vector2(GameConfig.CABIN_POSITION.x, GameConfig.CABIN_POSITION.z)
	var cabin_clear_r: float = GameConfig.CABIN_PROTECTED_RADIUS + 1.4

	var flower_palette: Array[Color] = [
		Color(0.98, 0.78, 0.24), # Bouton d'or ambre
		Color(0.96, 0.94, 0.86), # Pâquerette crème
		Color(0.46, 0.74, 1.00), # Petite fleur bleue (écho cobalt)
		Color(0.92, 0.54, 0.32), # Trèfle cuivre chaud
	]

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var base_positions: Array[Vector3] = []

	var attempts: int = 0
	var max_attempts: int = FLOWER_TARGET_COUNT * 5
	while transforms.size() < FLOWER_TARGET_COUNT and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		if Vector2(x, z).distance_to(chute_xz) < chute_flat_r + 1.8:
			continue
		if Vector2(x, z).distance_to(cabin_xz) < cabin_clear_r:
			continue

		var patch_v: float = (patch_noise.get_noise_2d(x + 19.0, z - 11.0) + 1.0) * 0.5
		if patch_v < 0.42:
			continue

		var y: float = _terrain.get_surface_height(x, z)
		var normal: Vector3 = _sample_surface_normal(x, z)
		if normal.y < 0.78:
			continue

		var s: float = rng.randf_range(0.75, 1.25)
		var basis: Basis = _make_ground_basis(normal, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * s)
		transforms.append(Transform3D(basis, Vector3(x, y - 0.04, z)))
		base_positions.append(Vector3(x, y - 0.25, z))
		colors.append(flower_palette[rng.randi_range(0, flower_palette.size() - 1)])

	if transforms.is_empty():
		return

	_flower_mm = MultiMesh.new()
	_flower_mm.transform_format = MultiMesh.TRANSFORM_3D
	_flower_mm.use_colors = true
	_flower_mm.mesh = _build_wildflower_mesh()
	_flower_mm.instance_count = transforms.size()

	for i: int in range(transforms.size()):
		_flower_mm.set_instance_transform(i, transforms[i])
		_flower_mm.set_instance_color(i, colors[i])
		_register_bucket(_flower_buckets, base_positions[i], i)

	_flower_mmi = MultiMeshInstance3D.new()
	_flower_mmi.name = "SurfaceWildflowersMultiMesh"
	_flower_mmi.multimesh = _flower_mm
	_flower_mmi.material_override = mat
	_flower_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flower_mmi)


func _build_grass_tuft_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	var root_col: Color = Color(0.32, 0.44, 0.22)
	var tip_col: Color = Color(0.82, 0.96, 0.52)

	# 5 brins rayonnants effilés (5 triangles = ultra-léger)
	var blade_count: int = 5
	for i: int in range(blade_count):
		var angle: float = (float(i) / float(blade_count)) * TAU + float(i % 2) * 0.22
		var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var perp: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var base_off: Vector3 = dir * 0.045
		var half_w: float = 0.055 if (i % 2 == 0) else 0.045
		var h: float = 0.34 if (i % 2 == 0) else 0.25
		var lean: float = 0.12 if (i % 2 == 0) else 0.09

		var v0: Vector3 = base_off - perp * half_w
		var v1: Vector3 = base_off + perp * half_w
		var v2: Vector3 = base_off + dir * lean + Vector3(0.0, h, 0.0)
		var n: Vector3 = (v1 - v0).cross(v2 - v0).normalized()

		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		norms.append(n)
		norms.append(n)
		norms.append(Vector3.UP)
		cols.append(root_col)
		cols.append(root_col)
		cols.append(tip_col)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_wildflower_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	# 3 petites fleurs en grappe (tige verte + corolle claire teintée par MultiMesh.set_instance_color)
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.11, 0.0, 0.07),
		Vector3(-0.09, 0.0, 0.09),
	]
	var heights: Array[float] = [0.28, 0.22, 0.24]
	var stem_col: Color = Color(0.28, 0.48, 0.24)
	var petal_col: Color = Color(1.0, 1.0, 1.0)

	for i: int in range(3):
		var o: Vector3 = offsets[i]
		var h: float = heights[i]
		# Tige fine (1 triangle)
		verts.append(o + Vector3(-0.018, 0.0, 0.0))
		verts.append(o + Vector3(0.018, 0.0, 0.0))
		verts.append(o + Vector3(0.0, h, 0.0))
		norms.append(Vector3.UP)
		norms.append(Vector3.UP)
		norms.append(Vector3.UP)
		cols.append(stem_col)
		cols.append(stem_col)
		cols.append(stem_col)

		# Corolle (losange incliné 2 triangles)
		var top: Vector3 = o + Vector3(0.0, h, 0.0)
		var r: float = 0.068
		var a: Vector3 = top + Vector3(-r, 0.01, 0.0)
		var b: Vector3 = top + Vector3(0.0, 0.03, -r)
		var c: Vector3 = top + Vector3(r, 0.01, 0.0)
		var d: Vector3 = top + Vector3(0.0, 0.03, r)
		verts.append(a)
		verts.append(b)
		verts.append(c)
		verts.append(a)
		verts.append(c)
		verts.append(d)
		for _k: int in range(6):
			norms.append(Vector3.UP)
			cols.append(petal_col)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _sample_surface_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.45
	var h_l: float = _terrain.get_surface_height(x - eps, z)
	var h_r: float = _terrain.get_surface_height(x + eps, z)
	var h_d: float = _terrain.get_surface_height(x, z - eps)
	var h_u: float = _terrain.get_surface_height(x, z + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_d - h_u).normalized()


func _make_ground_basis(up_normal: Vector3, yaw: float) -> Basis:
	var up_dir: Vector3 = up_normal.normalized()
	var ref_vec: Vector3 = Vector3.RIGHT if absf(up_dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis: Vector3 = up_dir.cross(ref_vec).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	return Basis(x_axis, up_dir, z_axis) * Basis(Vector3.UP, yaw)


func _register_bucket(buckets: Dictionary, base_pos: Vector3, instance_idx: int) -> void:
	var key: Vector2i = Vector2i(floori(base_pos.x / BUCKET_SIZE), floori(base_pos.z / BUCKET_SIZE))
	var entry: Dictionary = {
		"idx": instance_idx,
		"pos": base_pos,
		"hidden": false,
	}
	if buckets.has(key):
		(buckets[key] as Array).append(entry)
	else:
		buckets[key] = [entry]


func _on_terrain_modified(world_center: Vector3, radius: float) -> void:
	if _terrain == null:
		return
	var surf_y: float = _terrain.get_surface_height(world_center.x, world_center.z)
	if world_center.y < surf_y - radius - 2.5:
		return

	var check_r: float = radius + 1.0
	var check_r_sq: float = check_r * check_r
	var bx_min: int = floori((world_center.x - check_r) / BUCKET_SIZE)
	var bx_max: int = floori((world_center.x + check_r) / BUCKET_SIZE)
	var bz_min: int = floori((world_center.z - check_r) / BUCKET_SIZE)
	var bz_max: int = floori((world_center.z + check_r) / BUCKET_SIZE)

	_hide_carved_in_buckets(_grass_buckets, _grass_mm, world_center, check_r_sq, bx_min, bx_max, bz_min, bz_max)
	_hide_carved_in_buckets(_flower_buckets, _flower_mm, world_center, check_r_sq, bx_min, bx_max, bz_min, bz_max)


func _hide_carved_in_buckets(
	buckets: Dictionary,
	mm: MultiMesh,
	world_center: Vector3,
	check_r_sq: float,
	bx_min: int,
	bx_max: int,
	bz_min: int,
	bz_max: int
) -> void:
	if mm == null:
		return
	var iso: float = _terrain.get_config().iso_level if _terrain.get_config() != null else GameConfig.ISO_LEVEL
	var zero_xf: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -500.0, 0.0))

	for bx: int in range(bx_min, bx_max + 1):
		for bz: int in range(bz_min, bz_max + 1):
			var key: Vector2i = Vector2i(bx, bz)
			if not buckets.has(key):
				continue
			var entries: Array = buckets[key] as Array
			for item_var: Variant in entries:
				var entry: Dictionary = item_var as Dictionary
				if bool(entry["hidden"]):
					continue
				var pos: Vector3 = entry["pos"] as Vector3
				if pos.distance_squared_to(world_center) > check_r_sq:
					continue
				if _terrain.get_density_at(pos) > iso:
					entry["hidden"] = true
					mm.set_instance_transform(int(entry["idx"]), zero_xf)
