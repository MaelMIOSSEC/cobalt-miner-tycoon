class_name TerrainChunk
extends StaticBody3D

## Représente un chunk Marching Cubes de 12×12×12 cellules (grille de 13×13×13 densités),
## son rendu ArrayMesh lissé (normales de gradient interpolées par sommet, couleurs douces) et sa collision trimesh.

const CHUNK_SIZE: int = GameConfig.CHUNK_SIZE
const GRID_SIZE: int = GameConfig.GRID_SIZE
const GRID_SLICE: int = GRID_SIZE * GRID_SIZE
const VOXEL_SIZE: float = GameConfig.VOXEL_SIZE
const ISO_LEVEL: float = GameConfig.ISO_LEVEL

var chunk_coord: Vector3i = Vector3i.ZERO
var world_origin: Vector3 = Vector3.ZERO
var densities: PackedFloat32Array = PackedFloat32Array()
var wear: PackedFloat32Array = PackedFloat32Array()
var is_dirty: bool = false
var has_geometry: bool = false

var _mesh_instance: MeshInstance3D
var _collision_shape: CollisionShape3D
var _generator: TerrainGenerator


func setup(coord: Vector3i, generator: TerrainGenerator, material: Material) -> void:
	chunk_coord = coord
	_generator = generator
	world_origin = Vector3(
		float(coord.x) * GameConfig.CHUNK_WORLD_SIZE,
		float(coord.y) * GameConfig.CHUNK_WORLD_SIZE,
		float(coord.z) * GameConfig.CHUNK_WORLD_SIZE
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

	densities.resize(GRID_SIZE * GRID_SIZE * GRID_SIZE)
	wear.resize(GRID_SIZE * GRID_SIZE * GRID_SIZE)
	wear.fill(0.0)
	initialize_densities()


func initialize_densities() -> void:
	var has_solid: bool = false
	var has_air: bool = false
	var ox: float = world_origin.x
	var oy: float = world_origin.y
	var oz: float = world_origin.z

	for z: int in range(GRID_SIZE):
		var wz: float = oz + float(z) * VOXEL_SIZE
		var z_offset: int = z * GRID_SLICE
		for y: int in range(GRID_SIZE):
			var wy: float = oy + float(y) * VOXEL_SIZE
			var yz_offset: int = z_offset + y * GRID_SIZE
			for x: int in range(GRID_SIZE):
				var wx: float = ox + float(x) * VOXEL_SIZE
				var d: float = _generator.sample_initial_density(Vector3(wx, wy, wz))
				densities[yz_offset + x] = d
				if d < ISO_LEVEL:
					has_solid = true
				else:
					has_air = true

	is_dirty = has_solid and has_air


func get_local_density(lx: int, ly: int, lz: int) -> float:
	return densities[lx + ly * GRID_SIZE + lz * GRID_SLICE]


func set_local_density(lx: int, ly: int, lz: int, value: float) -> void:
	densities[lx + ly * GRID_SIZE + lz * GRID_SLICE] = value


func get_local_wear(lx: int, ly: int, lz: int) -> float:
	return wear[lx + ly * GRID_SIZE + lz * GRID_SLICE]


func add_local_wear(lx: int, ly: int, lz: int, amount: float) -> void:
	var idx: int = lx + ly * GRID_SIZE + lz * GRID_SLICE
	wear[idx] = minf(1.0, wear[idx] + amount)


func rebuild_mesh() -> void:
	is_dirty = false

	# Court-circuit rapide si le chunk est homogène (100 % plein ou 100 % air)
	var has_solid: bool = false
	var has_air: bool = false
	var total_pts: int = densities.size()
	for idx: int in range(total_pts):
		if densities[idx] < ISO_LEVEL:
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

	# Buffers réutilisés par cellule (zéro allocation en boucle serrée)
	var c_val: PackedFloat32Array = PackedFloat32Array()
	c_val.resize(8)
	var c_wear: PackedFloat32Array = PackedFloat32Array()
	c_wear.resize(8)
	var c_pos: PackedVector3Array = PackedVector3Array()
	c_pos.resize(8)
	var c_norm: PackedVector3Array = PackedVector3Array()
	c_norm.resize(8)
	var edge_verts: PackedVector3Array = PackedVector3Array()
	edge_verts.resize(12)
	var edge_norms: PackedVector3Array = PackedVector3Array()
	edge_norms.resize(12)
	var edge_cols: PackedColorArray = PackedColorArray()
	edge_cols.resize(12)

	var vs: float = VOXEL_SIZE
	var origin: Vector3 = world_origin

	for z: int in range(CHUNK_SIZE):
		var z0: int = z * GRID_SLICE
		var z1: int = (z + 1) * GRID_SLICE
		var fz0: float = float(z) * vs
		var fz1: float = float(z + 1) * vs

		for y: int in range(CHUNK_SIZE):
			var y0: int = y * GRID_SIZE
			var y1: int = (y + 1) * GRID_SIZE
			var fy0: float = float(y) * vs
			var fy1: float = float(y + 1) * vs

			var y0z0: int = y0 + z0
			var y0z1: int = y0 + z1
			var y1z0: int = y1 + z0
			var y1z1: int = y1 + z1

			for x: int in range(CHUNK_SIZE):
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
				if d0 < ISO_LEVEL:
					cube_index |= 1
				if d1 < ISO_LEVEL:
					cube_index |= 2
				if d2 < ISO_LEVEL:
					cube_index |= 4
				if d3 < ISO_LEVEL:
					cube_index |= 8
				if d4 < ISO_LEVEL:
					cube_index |= 16
				if d5 < ISO_LEVEL:
					cube_index |= 32
				if d6 < ISO_LEVEL:
					cube_index |= 64
				if d7 < ISO_LEVEL:
					cube_index |= 128

				if cube_index == 0 or cube_index == 255:
					continue

				var edge_mask: int = edge_table[cube_index]
				if edge_mask == 0:
					continue

				c_val[0] = d0
				c_val[1] = d1
				c_val[2] = d2
				c_val[3] = d3
				c_val[4] = d4
				c_val[5] = d5
				c_val[6] = d6
				c_val[7] = d7

				c_wear[0] = wear[x + y0z0]
				c_wear[1] = wear[x1 + y0z0]
				c_wear[2] = wear[x1 + y0z1]
				c_wear[3] = wear[x + y0z1]
				c_wear[4] = wear[x + y1z0]
				c_wear[5] = wear[x1 + y1z0]
				c_wear[6] = wear[x1 + y1z1]
				c_wear[7] = wear[x + y1z1]

				var fx0: float = float(x) * vs
				var fx1: float = float(x1) * vs
				c_pos[0] = Vector3(fx0, fy0, fz0)
				c_pos[1] = Vector3(fx1, fy0, fz0)
				c_pos[2] = Vector3(fx1, fy0, fz1)
				c_pos[3] = Vector3(fx0, fy0, fz1)
				c_pos[4] = Vector3(fx0, fy1, fz0)
				c_pos[5] = Vector3(fx1, fy1, fz0)
				c_pos[6] = Vector3(fx1, fy1, fz1)
				c_pos[7] = Vector3(fx0, fy1, fz1)

				# Normales lissées par gradient de densité aux 8 coins de la cellule active
				var y1_i: int = y + 1
				var z1_i: int = z + 1
				c_norm[0] = _calc_gradient_normal(x, y, z)
				c_norm[1] = _calc_gradient_normal(x1, y, z)
				c_norm[2] = _calc_gradient_normal(x1, y, z1_i)
				c_norm[3] = _calc_gradient_normal(x, y, z1_i)
				c_norm[4] = _calc_gradient_normal(x, y1_i, z)
				c_norm[5] = _calc_gradient_normal(x1, y1_i, z)
				c_norm[6] = _calc_gradient_normal(x1, y1_i, z1_i)
				c_norm[7] = _calc_gradient_normal(x, y1_i, z1_i)

				for e: int in range(12):
					if (edge_mask & (1 << e)) != 0:
						var ia: int = edge_a[e]
						var ib: int = edge_b[e]
						var va: float = c_val[ia]
						var vb: float = c_val[ib]
						var denom: float = vb - va
						var t: float = 0.5
						if absf(denom) > 0.00001:
							t = clampf((ISO_LEVEL - va) / denom, 0.0, 1.0)
						var ev: Vector3 = c_pos[ia].lerp(c_pos[ib], t)
						var en: Vector3 = c_norm[ia].lerp(c_norm[ib], t)
						var en_len_sq: float = en.length_squared()
						en = (en / sqrt(en_len_sq)) if en_len_sq > 0.00001 else Vector3.UP
						edge_verts[e] = ev
						edge_norms[e] = en

						var ew: Vector3 = origin + ev
						var ec: Color = _generator.get_surface_color(ew, en)
						var surf_y: float = _generator.get_surface_height(ew.x, ew.z)
						var depth_exp: float = smoothstep(0.18, 2.35, maxf(0.0, surf_y - ew.y))
						var interp_wear: float = lerpf(c_wear[ia], c_wear[ib], t)
						ec.a = clampf(maxf(ec.a, maxf(interp_wear, depth_exp)), 0.0, 1.0)
						edge_cols[e] = ec

				var tris: Array = tri_table[cube_index]
				var tri_len: int = tris.size()
				var i: int = 0
				while i < tri_len:
					var e0: int = int(tris[i])
					var e1: int = int(tris[i + 1])
					var e2: int = int(tris[i + 2])
					i += 3

					var v0: Vector3 = edge_verts[e0]
					var v1: Vector3 = edge_verts[e1]
					var v2: Vector3 = edge_verts[e2]

					# Ignore les triangles dégénérés
					if (v2 - v0).cross(v1 - v0).length_squared() < 0.0000001:
						continue

					vertices.append(v0)
					vertices.append(v1)
					vertices.append(v2)
					normals.append(edge_norms[e0])
					normals.append(edge_norms[e1])
					normals.append(edge_norms[e2])
					colors.append(edge_cols[e0])
					colors.append(edge_cols[e1])
					colors.append(edge_cols[e2])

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
	if lx >= 0 and lx < GRID_SIZE and ly >= 0 and ly < GRID_SIZE and lz >= 0 and lz < GRID_SIZE:
		return densities[lx + ly * GRID_SIZE + lz * GRID_SLICE]
	var wpos: Vector3 = world_origin + Vector3(float(lx) * VOXEL_SIZE, float(ly) * VOXEL_SIZE, float(lz) * VOXEL_SIZE)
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
