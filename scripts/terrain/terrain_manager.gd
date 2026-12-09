class_name TerrainManager
extends Node3D

## Gestionnaire du monde destructible Marching Cubes.
## Gère l'instanciation paresseuse des chunks, la synchronisation des bordures partagées,
## le creusage sphérique avec contrôle de dureté et la reconstruction optimisée.

signal terrain_modified(world_center: Vector3, radius: float)
signal dig_blocked(world_pos: Vector3, required_hardness: int)
signal chunk_created(chunk_coord: Vector3i)

const MAX_SYNC_REBUILDS: int = 8
const MAX_FRAME_REBUILDS: int = 3

var generator: TerrainGenerator
var _terrain_material: ShaderMaterial
var _chunks: Dictionary = {} # Vector3i -> TerrainChunk
var _dirty_queue: Array[Vector3i] = []
var _dirty_set: Dictionary = {} # Vector3i -> true


func _ready() -> void:
	generator = TerrainGenerator.new(GameConfig.WORLD_SEED)
	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = load("res://shaders/terrain_rock.gdshader") as Shader
	_build_bedrock_safety_floor()
	_generate_initial_surface()


func _build_bedrock_safety_floor() -> void:
	# Dalle de collision physique indestructible sous la couche bedrock :
	# garantit qu'il est mathématiquement impossible de tomber dans le vide sous la carte.
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "BedrockSafetyFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.add_to_group("terrain")
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var full_span: float = GameConfig.WORLD_HALF_EXTENT * 2.2
	box.size = Vector3(full_span, 4.0, full_span)
	col.shape = box
	col.position = Vector3(0.0, GameConfig.BEDROCK_Y - 2.0, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)


func _physics_process(_delta: float) -> void:
	if _dirty_queue.is_empty():
		return
	var rebuilt: int = 0
	while not _dirty_queue.is_empty() and rebuilt < MAX_FRAME_REBUILDS:
		var coord: Vector3i = _dirty_queue.pop_front()
		_dirty_set.erase(coord)
		var chunk: TerrainChunk = _chunks.get(coord, null)
		if chunk != null and is_instance_valid(chunk) and chunk.is_dirty:
			chunk.rebuild_mesh()
			rebuilt += 1


func _generate_initial_surface() -> void:
	# Génère uniquement la couche de surface (cy = 0) au démarrage :
	# les chunks souterrains (cy <= -1) sont instanciés paresseusement au minage
	# pour garantir un démarrage rapide et 60 FPS sur GPU intégré (144 chunks 108x108 m).
	for cx: int in range(GameConfig.CHUNK_MIN_X, GameConfig.CHUNK_MAX_X + 1):
		for cz: int in range(GameConfig.CHUNK_MIN_Z, GameConfig.CHUNK_MAX_Z + 1):
			var chunk: TerrainChunk = _ensure_chunk(Vector3i(cx, 0, cz))
			if chunk != null and chunk.is_dirty:
				chunk.rebuild_mesh()


func _is_coord_in_bounds(coord: Vector3i) -> bool:
	return (
		coord.x >= GameConfig.CHUNK_MIN_X and coord.x <= GameConfig.CHUNK_MAX_X
		and coord.y >= GameConfig.CHUNK_MIN_Y and coord.y <= GameConfig.CHUNK_MAX_Y
		and coord.z >= GameConfig.CHUNK_MIN_Z and coord.z <= GameConfig.CHUNK_MAX_Z
	)


func _ensure_chunk(coord: Vector3i) -> TerrainChunk:
	if not _is_coord_in_bounds(coord):
		return null
	if _chunks.has(coord):
		return _chunks[coord] as TerrainChunk

	var chunk: TerrainChunk = TerrainChunk.new()
	chunk.setup(coord, generator, _terrain_material)
	add_child(chunk)
	_chunks[coord] = chunk
	chunk_created.emit(coord)
	return chunk


func _ensure_neighborhood(center_coord: Vector3i) -> void:
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			for dz: int in range(-1, 2):
				var nc: Vector3i = center_coord + Vector3i(dx, dy, dz)
				if not _chunks.has(nc) and _is_coord_in_bounds(nc):
					var chunk: TerrainChunk = _ensure_chunk(nc)
					if chunk != null and chunk.is_dirty:
						_enqueue_dirty(nc)


func _enqueue_dirty(coord: Vector3i) -> void:
	if _dirty_set.has(coord):
		return
	_dirty_set[coord] = true
	_dirty_queue.append(coord)


func get_surface_height(x: float, z: float) -> float:
	return generator.get_surface_height(x, z)


func get_layer_at(world_pos: Vector3) -> int:
	return generator.get_layer_at(world_pos)


func get_hardness_at(world_pos: Vector3) -> int:
	return generator.get_hardness_at(world_pos)


func get_density_at(world_pos: Vector3) -> float:
	var vs: float = GameConfig.VOXEL_SIZE
	var fx: float = world_pos.x / vs
	var fy: float = world_pos.y / vs
	var fz: float = world_pos.z / vs

	var gx: int = floori(fx)
	var gy: int = floori(fy)
	var gz: int = floori(fz)

	var s: int = GameConfig.CHUNK_SIZE
	var cx: int = floori(float(gx) / float(s))
	var cy: int = floori(float(gy) / float(s))
	var cz: int = floori(float(gz) / float(s))

	var chunk: TerrainChunk = _chunks.get(Vector3i(cx, cy, cz), null)
	if chunk == null:
		return generator.sample_initial_density(world_pos)

	var lx: int = gx - cx * s
	var ly: int = gy - cy * s
	var lz: int = gz - cz * s

	var tx: float = fx - float(gx)
	var ty: float = fy - float(gy)
	var tz: float = fz - float(gz)

	var d000: float = chunk.get_local_density(lx, ly, lz)
	var d100: float = chunk.get_local_density(lx + 1, ly, lz)
	var d010: float = chunk.get_local_density(lx, ly + 1, lz)
	var d110: float = chunk.get_local_density(lx + 1, ly + 1, lz)
	var d001: float = chunk.get_local_density(lx, ly, lz + 1)
	var d101: float = chunk.get_local_density(lx + 1, ly, lz + 1)
	var d011: float = chunk.get_local_density(lx, ly + 1, lz + 1)
	var d111: float = chunk.get_local_density(lx + 1, ly + 1, lz + 1)

	var dx00: float = lerpf(d000, d100, tx)
	var dx10: float = lerpf(d010, d110, tx)
	var dx01: float = lerpf(d001, d101, tx)
	var dx11: float = lerpf(d011, d111, tx)

	var dxy0: float = lerpf(dx00, dx10, ty)
	var dxy1: float = lerpf(dx01, dx11, ty)
	return lerpf(dxy0, dxy1, tz)


func dig_sphere(
	world_center: Vector3,
	radius: float,
	strength: float,
	tool_tier: int,
	defer_rebuild: bool = false
) -> Dictionary:
	var vs: float = GameConfig.VOXEL_SIZE
	var s: int = GameConfig.CHUNK_SIZE
	var pad_radius: float = radius + vs * 0.5

	var gx_min: int = floori((world_center.x - pad_radius) / vs)
	var gx_max: int = ceili((world_center.x + pad_radius) / vs)
	var gy_min: int = floori((world_center.y - pad_radius) / vs)
	var gy_max: int = ceili((world_center.y + pad_radius) / vs)
	var gz_min: int = floori((world_center.z - pad_radius) / vs)
	var gz_max: int = ceili((world_center.z + pad_radius) / vs)

	# Inclut les chunks partageant exactement une bordure de grille (lx == 12 / lx == 0)
	var cx_min: int = floori(float(gx_min) / float(s))
	if gx_min == cx_min * s:
		cx_min -= 1
	var cx_max: int = floori(float(gx_max) / float(s))

	var cy_min: int = floori(float(gy_min) / float(s))
	if gy_min == cy_min * s:
		cy_min -= 1
	var cy_max: int = floori(float(gy_max) / float(s))

	var cz_min: int = floori(float(gz_min) / float(s))
	if gz_min == cz_min * s:
		cz_min -= 1
	var cz_max: int = floori(float(gz_max) / float(s))

	var touched_chunks: Array[Vector3i] = []
	var voxels_carved: int = 0
	var blocked: bool = false
	var lowest_blocking_hardness: int = 9999
	var r_sq: float = radius * radius

	for cx: int in range(cx_min, cx_max + 1):
		for cy: int in range(cy_min, cy_max + 1):
			for cz: int in range(cz_min, cz_max + 1):
				var coord: Vector3i = Vector3i(cx, cy, cz)
				var chunk: TerrainChunk = _ensure_chunk(coord)
				if chunk == null:
					continue

				var chunk_gx0: int = cx * s
				var chunk_gy0: int = cy * s
				var chunk_gz0: int = cz * s

				var lx_start: int = maxi(0, gx_min - chunk_gx0)
				var lx_end: int = mini(s, gx_max - chunk_gx0)
				var ly_start: int = maxi(0, gy_min - chunk_gy0)
				var ly_end: int = mini(s, gy_max - chunk_gy0)
				var lz_start: int = maxi(0, gz_min - chunk_gz0)
				var lz_end: int = mini(s, gz_max - chunk_gz0)

				var chunk_changed: bool = false

				for lz: int in range(lz_start, lz_end + 1):
					var wz: float = float(chunk_gz0 + lz) * vs
					var dz: float = wz - world_center.z
					var dz_sq: float = dz * dz
					if dz_sq > r_sq:
						continue
					for ly: int in range(ly_start, ly_end + 1):
						var wy: float = float(chunk_gy0 + ly) * vs
						var dy: float = wy - world_center.y
						var dyz_sq: float = dz_sq + dy * dy
						if dyz_sq > r_sq:
							continue
						for lx: int in range(lx_start, lx_end + 1):
							var wx: float = float(chunk_gx0 + lx) * vs
							var dx: float = wx - world_center.x
							var dist_sq: float = dyz_sq + dx * dx
							if dist_sq >= r_sq:
								continue

							var old_d: float = chunk.get_local_density(lx, ly, lz)
							if old_d >= GameConfig.DENSITY_MAX - 0.001:
								continue

							var gpos: Vector3 = Vector3(wx, wy, wz)
							var hardness: int = generator.get_hardness_at(gpos)
							if hardness > tool_tier:
								if old_d < GameConfig.ISO_LEVEL:
									blocked = true
									if hardness < lowest_blocking_hardness:
										lowest_blocking_hardness = hardness
								continue

							var dist: float = sqrt(dist_sq)
							var falloff: float = 1.0 - (dist / radius)
							# Creusage progressif : pousse la densité vers l'air (+) et marque l'usure du sol
							var new_d: float = minf(GameConfig.DENSITY_MAX, old_d + strength * falloff)
							if new_d > old_d + 0.0001:
								chunk.set_local_density(lx, ly, lz, new_d)
								chunk.add_local_wear(lx, ly, lz, clampf(falloff * 1.15, 0.20, 1.0))
								chunk_changed = true
								if old_d < GameConfig.ISO_LEVEL:
									voxels_carved += 1

				if chunk_changed:
					chunk.is_dirty = true
					touched_chunks.append(coord)

	# Charge paresseusement le voisinage des chunks modifiés pour éviter tout vide
	for coord: Vector3i in touched_chunks:
		_ensure_neighborhood(coord)

	# Reconstruction synchrone pour le joueur, ou lissée en file pour les robots autonomes
	# afin d'éviter les pics Jolt Physics (create_trimesh_shape) en concurrence.
	var sync_count: int = 0
	for coord: Vector3i in touched_chunks:
		var chunk: TerrainChunk = _chunks.get(coord, null)
		if chunk != null and is_instance_valid(chunk) and chunk.is_dirty:
			if not defer_rebuild and sync_count < MAX_SYNC_REBUILDS:
				chunk.rebuild_mesh()
				sync_count += 1
			else:
				_enqueue_dirty(coord)

	var was_modified: bool = not touched_chunks.is_empty()
	if was_modified:
		terrain_modified.emit(world_center, radius)
	elif blocked:
		var req: int = lowest_blocking_hardness if lowest_blocking_hardness < 9999 else 999
		dig_blocked.emit(world_center, req)

	return {
		"modified": was_modified,
		"blocked": blocked and not was_modified,
		"required_hardness": lowest_blocking_hardness if lowest_blocking_hardness < 9999 else 0,
		"voxels_carved": voxels_carved,
	}


func get_loaded_chunk_count() -> int:
	return _chunks.size()


func get_loaded_chunk_coords() -> Array[Vector3i]:
	var coords: Array[Vector3i] = []
	for key: Variant in _chunks.keys():
		coords.append(key as Vector3i)
	return coords
