class_name TerrainChunk
extends StaticBody3D

## Représente un chunk Marching Cubes de taille configurable (ex. 12×12×12 ou 16×16×16 cellules),
## son rendu ArrayMesh lissé (normales de gradient continues entre chunks voisins, vertex colors
## avec filons de cobalt et gangue) et sa collision trimesh synchronisée au rebuild.

var chunk_size: int = GameConfig.CHUNK_SIZE
var grid_size: int = GameConfig.GRID_SIZE
var grid_slice: int = GameConfig.GRID_SIZE * GameConfig.GRID_SIZE
var voxel_size: float = GameConfig.VOXEL_SIZE
var chunk_world_size: float = GameConfig.CHUNK_WORLD_SIZE
var iso_level: float = GameConfig.ISO_LEVEL

var chunk_coord: Vector3i = Vector3i.ZERO
var world_origin: Vector3 = Vector3.ZERO
var densities: PackedFloat32Array = PackedFloat32Array()
var wear: PackedFloat32Array = PackedFloat32Array()
var is_dirty: bool = false
var has_geometry: bool = false

var _mesh_instance: MeshInstance3D
var _collision_shape: CollisionShape3D
var _generator: TerrainGenerator
var _neighbor_density_sampler: Callable = Callable()
var _surface_heights: PackedFloat32Array = PackedFloat32Array()

# Buffers réutilisés à chaque rebuild (zéro allocation en boucle serrée)
var _c_val: PackedFloat32Array = PackedFloat32Array()
var _c_wear: PackedFloat32Array = PackedFloat32Array()
var _c_surf: PackedFloat32Array = PackedFloat32Array()
var _c_pos: PackedVector3Array = PackedVector3Array()
var _c_norm: PackedVector3Array = PackedVector3Array()
var _edge_verts: PackedVector3Array = PackedVector3Array()
var _edge_norms: PackedVector3Array = PackedVector3Array()
var _edge_cols: PackedColorArray = PackedColorArray()


func setup(
	coord: Vector3i,
	generator: TerrainGenerator,
	material: Material,
	neighbor_density_sampler: Callable = Callable()
) -> void:
	chunk_coord = coord
	_generator = generator
	_neighbor_density_sampler = neighbor_density_sampler

	var cfg: MineGenerationConfig = _generator.config
	chunk_size = cfg.chunk_size
	grid_size = cfg.get_grid_size()
	grid_slice = grid_size * grid_size
	voxel_size = cfg.voxel_size
	chunk_world_size = cfg.get_chunk_world_size()
	iso_level = cfg.iso_level

	world_origin = Vector3(
		float(coord.x) * chunk_world_size,
		float(coord.y) * chunk_world_size,
		float(coord.z) * chunk_world_size
	)
	name = "Chunk_%d_%d_%d" % [coord.x, coord.y, coord.z]
	position = world_origin
	collision_layer = 1
	collision_mask = 0
	add_to_group("terrain")

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "MeshInstance3D"
	_mesh_instance.material_override = material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh_instance)

	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "CollisionShape3D"
	_collision_shape.disabled = true
	add_child(_collision_shape)

	_allocate_buffers()
	initialize_densities()


func set_material(material: Material) -> void:
	if is_instance_valid(_mesh_instance):
		_mesh_instance.material_override = material


func _allocate_buffers() -> void:
	var total_pts: int = grid_size * grid_size * grid_size
	densities.resize(total_pts)
	wear.resize(total_pts)
	wear.fill(0.0)
	_surface_heights.resize(grid_size * grid_size)

	_c_val.resize(8)
	_c_wear.resize(8)
	_c_surf.resize(8)
	_c_pos.resize(8)
	_c_norm.resize(8)
	_edge_verts.resize(12)
	_edge_norms.resize(12)
	_edge_cols.resize(12)


func initialize_densities() -> void:
	var has_solid: bool = false
	var has_air: bool = false
	var ox: float = world_origin.x
	var oy: float = world_origin.y
	var oz: float = world_origin.z
	var vs: float = voxel_size
	var gs: int = grid_size
	var g_slice: int = grid_slice

	# Précalcule la hauteur de surface une seule fois par colonne (x, z)
	for z: int in range(gs):
		var wz: float = oz + float(z) * vs
		var col_row: int = z * gs
		for x: int in range(gs):
			var wx: float = ox + float(x) * vs
			_surface_heights[col_row + x] = _generator.get_surface_height(wx, wz)

	# Index spatial O(1) des galeries/salles Minecraft 1.7 traversant ce chunk (coût nul si plein)
	var cave_cache: Dictionary = _generator.gather_caves_for_chunk(chunk_coord)

	for z: int in range(gs):
		var wz: float = oz + float(z) * vs
		var z_offset: int = z * g_slice
		var col_row: int = z * gs
		for y: int in range(gs):
			var wy: float = oy + float(y) * vs
			var yz_offset: int = z_offset + y * gs
			for x: int in range(gs):
				var wx: float = ox + float(x) * vs
				var surf_y: float = _surface_heights[col_row + x]
				var d: float = _generator.sample_initial_density_cached(Vector3(wx, wy, wz), surf_y, cave_cache)
				densities[yz_offset + x] = d
				if d < iso_level:
					has_solid = true
				else:
					has_air = true

	is_dirty = has_solid and has_air


func get_local_density(lx: int, ly: int, lz: int) -> float:
	return densities[lx + ly * grid_size + lz * grid_slice]


func set_local_density(lx: int, ly: int, lz: int, value: float) -> void:
	densities[lx + ly * grid_size + lz * grid_slice] = value


func get_local_surface_height(lx: int, lz: int) -> float:
	return _surface_heights[lx + lz * grid_size]


func get_local_wear(lx: int, ly: int, lz: int) -> float:
	return wear[lx + ly * grid_size + lz * grid_slice]


func add_local_wear(lx: int, ly: int, lz: int, amount: float) -> void:
	var idx: int = lx + ly * grid_size + lz * grid_slice
	wear[idx] = minf(1.0, wear[idx] + amount)


func rebuild_mesh() -> void:
	is_dirty = false

	# Court-circuit rapide si le chunk est homogène (100 % plein ou 100 % air)
	var has_solid: bool = false
	var has_air: bool = false
	var total_pts: int = densities.size()
	for idx: int in range(total_pts):
		if densities[idx] < iso_level:
			has_solid = true
		else:
			has_air = true
		if has_solid and has_air:
			break

	if not (has_solid and has_air):
		_clear_mesh()
		return

	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()

	var edge_table: Array[int] = MarchingCubesTables.EDGE_TABLE
	var tri_table: Array = MarchingCubesTables.TRI_TABLE
	var edge_a: Array[int] = MarchingCubesTables.EDGE_CORNER_A
	var edge_b: Array[int] = MarchingCubesTables.EDGE_CORNER_B

	var cs: int = chunk_size
	var gs: int = grid_size
	var g_slice: int = grid_slice
	var vs: float = voxel_size
	var iso: float = iso_level
	var origin: Vector3 = world_origin

	for z: int in range(cs):
		var z1_i: int = z + 1
		var z0: int = z * g_slice
		var z1: int = z1_i * g_slice
		var col_z0: int = z * gs
		var col_z1: int = z1_i * gs
		var fz0: float = float(z) * vs
		var fz1: float = float(z1_i) * vs

		for y: int in range(cs):
			var y1_i: int = y + 1
			var y0: int = y * gs
			var y1: int = y1_i * gs
			var fy0: float = float(y) * vs
			var fy1: float = float(y1_i) * vs

			var y0z0: int = y0 + z0
			var y0z1: int = y0 + z1
			var y1z0: int = y1 + z0
			var y1z1: int = y1 + z1

			for x: int in range(cs):
				var x1: int = x + 1

				var d0: float = densities[x + y0z0]
				var d1: float = densities[x1 + y0z0]
				var d2: float = densities[x1 + y0z1]
				var d3: float = densities[x + y0z1]
				var d4: float = densities[x + y1z0]
				var d5: float = densities[x1 + y1z0]
				var d6: float = densities[x1 + y1z1]
				var d7: float = densities[x + y1z1]

				var cube_index: int = 0
				if d0 < iso:
					cube_index |= 1
				if d1 < iso:
					cube_index |= 2
				if d2 < iso:
					cube_index |= 4
				if d3 < iso:
					cube_index |= 8
				if d4 < iso:
					cube_index |= 16
				if d5 < iso:
					cube_index |= 32
				if d6 < iso:
					cube_index |= 64
				if d7 < iso:
					cube_index |= 128

				if cube_index == 0 or cube_index == 255:
					continue

				var edge_mask: int = edge_table[cube_index]
				if edge_mask == 0:
					continue

				_c_val[0] = d0
				_c_val[1] = d1
				_c_val[2] = d2
				_c_val[3] = d3
				_c_val[4] = d4
				_c_val[5] = d5
				_c_val[6] = d6
				_c_val[7] = d7

				_c_wear[0] = wear[x + y0z0]
				_c_wear[1] = wear[x1 + y0z0]
				_c_wear[2] = wear[x1 + y0z1]
				_c_wear[3] = wear[x + y0z1]
				_c_wear[4] = wear[x + y1z0]
				_c_wear[5] = wear[x1 + y1z0]
				_c_wear[6] = wear[x1 + y1z1]
				_c_wear[7] = wear[x + y1z1]

				var sh00: float = _surface_heights[x + col_z0]
				var sh10: float = _surface_heights[x1 + col_z0]
				var sh11: float = _surface_heights[x1 + col_z1]
				var sh01: float = _surface_heights[x + col_z1]
				_c_surf[0] = sh00
				_c_surf[1] = sh10
				_c_surf[2] = sh11
				_c_surf[3] = sh01
				_c_surf[4] = sh00
				_c_surf[5] = sh10
				_c_surf[6] = sh11
				_c_surf[7] = sh01

				var fx0: float = float(x) * vs
				var fx1: float = float(x1) * vs
				_c_pos[0] = Vector3(fx0, fy0, fz0)
				_c_pos[1] = Vector3(fx1, fy0, fz0)
				_c_pos[2] = Vector3(fx1, fy0, fz1)
				_c_pos[3] = Vector3(fx0, fy0, fz1)
				_c_pos[4] = Vector3(fx0, fy1, fz0)
				_c_pos[5] = Vector3(fx1, fy1, fz0)
				_c_pos[6] = Vector3(fx1, fy1, fz1)
				_c_pos[7] = Vector3(fx0, fy1, fz1)

				# Normales lissées par gradient de densité aux 8 coins de la cellule active
				_c_norm[0] = _calc_gradient_normal(x, y, z)
				_c_norm[1] = _calc_gradient_normal(x1, y, z)
				_c_norm[2] = _calc_gradient_normal(x1, y, z1_i)
				_c_norm[3] = _calc_gradient_normal(x, y, z1_i)
				_c_norm[4] = _calc_gradient_normal(x, y1_i, z)
				_c_norm[5] = _calc_gradient_normal(x1, y1_i, z)
				_c_norm[6] = _calc_gradient_normal(x1, y1_i, z1_i)
				_c_norm[7] = _calc_gradient_normal(x, y1_i, z1_i)

				for e: int in range(12):
					if (edge_mask & (1 << e)) != 0:
						var ia: int = edge_a[e]
						var ib: int = edge_b[e]
						var va: float = _c_val[ia]
						var vb: float = _c_val[ib]
						var denom: float = vb - va
						var t: float = 0.5
						if absf(denom) > 0.00001:
							t = clampf((iso - va) / denom, 0.0, 1.0)
						var ev: Vector3 = _c_pos[ia].lerp(_c_pos[ib], t)
						var en: Vector3 = _c_norm[ia].lerp(_c_norm[ib], t)
						var en_len_sq: float = en.length_squared()
						en = (en / sqrt(en_len_sq)) if en_len_sq > 0.00001 else Vector3.UP
						_edge_verts[e] = ev
						_edge_norms[e] = en

						var ew: Vector3 = origin + ev
						var surf_y: float = lerpf(_c_surf[ia], _c_surf[ib], t)
						var interp_wear: float = lerpf(_c_wear[ia], _c_wear[ib], t)
						var ec: Color = _generator.get_surface_color(ew, en, surf_y, interp_wear)
						var depth_exp: float = smoothstep(0.18, 2.35, maxf(0.0, surf_y - ew.y))
						ec.a = clampf(maxf(ec.a, maxf(interp_wear, depth_exp)), 0.0, 1.0)
						_edge_cols[e] = ec

				var tris: Array = tri_table[cube_index]
				var tri_len: int = tris.size()
				var i: int = 0
				while i < tri_len:
					var e0: int = int(tris[i])
					var e1: int = int(tris[i + 1])
					var e2: int = int(tris[i + 2])
					i += 3

					var v0: Vector3 = _edge_verts[e0]
					var v1: Vector3 = _edge_verts[e1]
					var v2: Vector3 = _edge_verts[e2]

					# Ignore les triangles dégénérés
					if (v2 - v0).cross(v1 - v0).length_squared() < 0.0000001:
						continue

					vertices.append(v0)
					vertices.append(v1)
					vertices.append(v2)
					normals.append(_edge_norms[e0])
					normals.append(_edge_norms[e1])
					normals.append(_edge_norms[e2])
					colors.append(_edge_cols[e0])
					colors.append(_edge_cols[e1])
					colors.append(_edge_cols[e2])

	if vertices.is_empty():
		_clear_mesh()
		return

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors

	var array_mesh: ArrayMesh = ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	_mesh_instance.mesh = array_mesh
	_collision_shape.shape = array_mesh.create_trimesh_shape()
	_collision_shape.disabled = false
	has_geometry = true


func _sample_density_extended(lx: int, ly: int, lz: int) -> float:
	if lx >= 0 and lx < grid_size and ly >= 0 and ly < grid_size and lz >= 0 and lz < grid_size:
		return densities[lx + ly * grid_size + lz * grid_slice]
	if _neighbor_density_sampler.is_valid():
		return float(_neighbor_density_sampler.call(
			chunk_coord.x * chunk_size + lx,
			chunk_coord.y * chunk_size + ly,
			chunk_coord.z * chunk_size + lz
		))
	var wpos: Vector3 = world_origin + Vector3(float(lx) * voxel_size, float(ly) * voxel_size, float(lz) * voxel_size)
	return _generator.sample_initial_density(wpos)


func _calc_gradient_normal(lx: int, ly: int, lz: int) -> Vector3:
	# Gradient central de densité (solide < 0 -> air > 0 : normale sortante = +grad)
	var dx: float = _sample_density_extended(lx + 1, ly, lz) - _sample_density_extended(lx - 1, ly, lz)
	var dy: float = _sample_density_extended(lx, ly + 1, lz) - _sample_density_extended(lx, ly - 1, lz)
	var dz: float = _sample_density_extended(lx, ly, lz + 1) - _sample_density_extended(lx, ly, lz - 1)
	var g: Vector3 = Vector3(dx, dy, dz)
	var len_sq: float = g.length_squared()
	if len_sq < 0.000001:
		return Vector3.UP
	return g / sqrt(len_sq)


func _clear_mesh() -> void:
	_mesh_instance.mesh = null
	_collision_shape.shape = null
	_collision_shape.disabled = true
	has_geometry = false
