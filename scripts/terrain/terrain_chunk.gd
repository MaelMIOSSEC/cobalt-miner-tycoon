class_name TerrainChunk
extends StaticBody3D

## Représente un chunk Marching Cubes de 12×12×12 cellules (grille de 13×13×13 densités),
## son rendu ArrayMesh (couleurs de sommets, normales par facette) et sa collision trimesh.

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
	var c_pos: PackedVector3Array = PackedVector3Array()
	c_pos.resize(8)
	var edge_verts: PackedVector3Array = PackedVector3Array()
	edge_verts.resize(12)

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
						edge_verts[e] = c_pos[ia].lerp(c_pos[ib], t)

				var cell_wear: float = (
					wear[x + y0z0] + wear[x1 + y0z0] + wear[x1 + y0z1] + wear[x + y0z1] +
					wear[x + y1z0] + wear[x1 + y1z0] + wear[x1 + y1z1] + wear[x + y1z1]
				) * 0.125

				var tris: Array = tri_table[cube_index]
				var tri_len: int = tris.size()
				var i: int = 0
				while i < tri_len:
					var v0: Vector3 = edge_verts[int(tris[i])]
					var v1: Vector3 = edge_verts[int(tris[i + 1])]
					var v2: Vector3 = edge_verts[int(tris[i + 2])]
					i += 3

					# Enroulement horaire (CW) Godot 4 : normale sortante = (v2 - v0) × (v1 - v0)
					var raw_normal: Vector3 = (v2 - v0).cross(v1 - v0)
					var len_sq: float = raw_normal.length_squared()
					if len_sq < 0.0000001:
						continue
					var n: Vector3 = raw_normal / sqrt(len_sq)

					var centroid_world: Vector3 = origin + (v0 + v1 + v2) * 0.33333334
					var col: Color = _generator.get_surface_color(centroid_world, n)
					# Encode l'intensité de destruction [0..1] dans le canal alpha pour le shader stylisé
					var surface_y: float = _generator.get_surface_height(centroid_world.x, centroid_world.z)
					var depth_exposed: float = smoothstep(0.18, 2.35, maxf(0.0, surface_y - centroid_world.y))
					col.a = clampf(maxf(col.a, maxf(cell_wear, depth_exposed)), 0.0, 1.0)

					vertices.append(v0)
					vertices.append(v1)
					vertices.append(v2)
					normals.append(n)
					normals.append(n)
					normals.append(n)
					colors.append(col)
					colors.append(col)
					colors.append(col)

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


func _clear_mesh() -> void:
	_mesh_instance.mesh = null
	_collision_shape.shape = null
	_collision_shape.disabled = true
	has_geometry = false
