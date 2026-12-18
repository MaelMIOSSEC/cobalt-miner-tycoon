class_name TerrainManager
extends Node3D

## Gestionnaire de la mine procédurale Marching Cubes.
## Piloté par une ressource MineGenerationConfig (.tres), il gère l'instanciation
## paresseuse des chunks, la synchronisation des bordures partagées, le creusage
## sphérique avec extraction volumétrique (cobalt brut / gangue) et la reconstruction optimisée.

signal terrain_modified(world_center: Vector3, radius: float)
signal dig_blocked(world_pos: Vector3, required_hardness: int)
signal chunk_created(chunk_coord: Vector3i)
signal resources_extracted(world_center: Vector3, raw_cobalt: float, gangue: float, details: Dictionary)
signal mine_reset(new_seed: int)

const DEFAULT_CONFIG_PATH: String = "res://resources/default_mine_config.tres"
const CAVE_STREAM_INTERVAL: float = 0.14
const MAX_STREAM_CREATES_PER_TICK: int = 2
const TERRAIN_TEXTURE_PARAMS: Dictionary = {
	"grass_albedo": "res://assets/textures/terrain/grass_albedo.png",
	"grass_normal": "res://assets/textures/terrain/grass_normal.png",
	"grass_roughness": "res://assets/textures/terrain/grass_roughness.png",
	"dirt_albedo": "res://assets/textures/terrain/dirt_albedo.png",
	"dirt_normal": "res://assets/textures/terrain/dirt_normal.png",
	"dirt_roughness": "res://assets/textures/terrain/dirt_roughness.png",
	"limestone_albedo": "res://assets/textures/terrain/limestone_albedo.png",
	"limestone_normal": "res://assets/textures/terrain/limestone_normal.png",
	"limestone_roughness": "res://assets/textures/terrain/limestone_roughness.png",
	"slate_albedo": "res://assets/textures/terrain/slate_albedo.png",
	"slate_normal": "res://assets/textures/terrain/slate_normal.png",
	"slate_roughness": "res://assets/textures/terrain/slate_roughness.png",
	"basalt_albedo": "res://assets/textures/terrain/basalt_albedo.png",
	"basalt_normal": "res://assets/textures/terrain/basalt_normal.png",
	"basalt_roughness": "res://assets/textures/terrain/basalt_roughness.png",
}

@export var config: MineGenerationConfig

var generator: TerrainGenerator
var _terrain_material: Material
var _bedrock_floor: StaticBody3D
var _cave_details: Node3D
var _chunks: Dictionary = {} # Vector3i -> TerrainChunk
var _dirty_queue: Array[Vector3i] = []
var _dirty_set: Dictionary = {} # Vector3i -> true
var _stream_timer: float = 0.0


func _ready() -> void:
	_ensure_config()
	_initialize_mine()


func _ensure_config() -> void:
	if config != null:
		return
	if ResourceLoader.exists(DEFAULT_CONFIG_PATH):
		var loaded: Resource = load(DEFAULT_CONFIG_PATH)
		if loaded is MineGenerationConfig:
			config = (loaded as MineGenerationConfig).duplicate() as MineGenerationConfig
			return
	config = MineGenerationConfig.create_default()


func _initialize_mine() -> void:
	generator = TerrainGenerator.from_config(config)
	_terrain_material = _create_terrain_material(config.material_mode)
	_build_bedrock_safety_floor()
	_generate_initial_surface()
	_setup_cave_details()


func _setup_cave_details() -> void:
	if is_instance_valid(_cave_details):
		_cave_details.call("clear_all")
		_cave_details.queue_free()
		_cave_details = null
	if not config.enable_caves or not config.enable_cave_details:
		return
	var script_path: String = "res://scripts/world/cave_detail_spawner.gd"
	if not ResourceLoader.exists(script_path):
		return
	var detail_script: Script = load(script_path) as Script
	if detail_script == null:
		return
	_cave_details = detail_script.new() as Node3D
	_cave_details.name = "CaveDetailSpawner"
	add_child(_cave_details)
	_cave_details.call("setup", self)


func _create_terrain_material(mode: MineGenerationConfig.MaterialMode) -> Material:
	if mode == MineGenerationConfig.MaterialMode.SHADER and ResourceLoader.exists(config.shader_path):
		var shader_res: Shader = load(config.shader_path) as Shader
		if shader_res != null:
			var shader_mat: ShaderMaterial = ShaderMaterial.new()
			shader_mat.shader = shader_res
			_bind_terrain_textures(shader_mat)
			return shader_mat

	# Matériau léger 100 % procédural à vertex colors (60 FPS sur GPU intégré Intel UHD)
	var std_mat: StandardMaterial3D = StandardMaterial3D.new()
	std_mat.vertex_color_use_as_albedo = true
	std_mat.roughness = 0.88
	std_mat.metallic = 0.05
	return std_mat


func _bind_terrain_textures(shader_mat: ShaderMaterial) -> void:
	var loaded_count: int = 0
	for param_key: Variant in TERRAIN_TEXTURE_PARAMS.keys():
		var param_name: String = str(param_key)
		var tex_path: String = str(TERRAIN_TEXTURE_PARAMS[param_key])
		if not ResourceLoader.exists(tex_path):
			continue
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			shader_mat.set_shader_parameter(param_name, tex)
			loaded_count += 1
	var all_loaded: bool = loaded_count == TERRAIN_TEXTURE_PARAMS.size()
	shader_mat.set_shader_parameter("use_textures", all_loaded)
	if not all_loaded:
		push_warning("TerrainManager: %d/%d textures PBR chargées — repli procédural activé." % [loaded_count, TERRAIN_TEXTURE_PARAMS.size()])


func apply_material_mode(mode: MineGenerationConfig.MaterialMode) -> void:
	_ensure_config()
	config.material_mode = mode
	_terrain_material = _create_terrain_material(mode)
	for chunk_var: Variant in _chunks.values():
		var chunk: TerrainChunk = chunk_var as TerrainChunk
		if chunk != null and is_instance_valid(chunk):
			chunk.set_material(_terrain_material)


func reset_mine(new_seed: int = -1) -> void:
	_ensure_config()
	if new_seed >= 0:
		config.world_seed = new_seed

	_dirty_queue.clear()
	_dirty_set.clear()
	for chunk_var: Variant in _chunks.values():
		var chunk: TerrainChunk = chunk_var as TerrainChunk
		if chunk != null and is_instance_valid(chunk):
			chunk.queue_free()
	_chunks.clear()

	if is_instance_valid(_bedrock_floor):
		_bedrock_floor.queue_free()
		_bedrock_floor = null

	if is_instance_valid(_cave_details):
		_cave_details.call("clear_all")
		_cave_details.queue_free()
		_cave_details = null

	_initialize_mine()
	mine_reset.emit(config.world_seed)


func _build_bedrock_safety_floor() -> void:
	# Dalle de collision physique indestructible sous la couche bedrock :
	# garantit qu'il est mathématiquement impossible de tomber dans le vide sous la carte.
	if is_instance_valid(_bedrock_floor):
		_bedrock_floor.queue_free()
	_bedrock_floor = StaticBody3D.new()
	_bedrock_floor.name = "BedrockSafetyFloor"
	_bedrock_floor.collision_layer = 1
	_bedrock_floor.collision_mask = 0
	_bedrock_floor.add_to_group("terrain")
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var full_span: float = config.get_world_half_extent() * 2.2
	box.size = Vector3(full_span, 4.0, full_span)
	col.shape = box
	col.position = Vector3(0.0, config.bedrock_y - 2.0, 0.0)
	_bedrock_floor.add_child(col)
	add_child(_bedrock_floor)


func _physics_process(delta: float) -> void:
	if not _dirty_queue.is_empty():
		var max_frame: int = config.max_frame_rebuilds if config != null else 3
		var rebuilt: int = 0
		while not _dirty_queue.is_empty() and rebuilt < max_frame:
			var coord: Vector3i = _dirty_queue.pop_front()
			_dirty_set.erase(coord)
			var chunk: TerrainChunk = _chunks.get(coord, null) as TerrainChunk
			if chunk != null and is_instance_valid(chunk) and chunk.is_dirty:
				chunk.rebuild_mesh()
				rebuilt += 1

	if config != null and config.enable_caves:
		_stream_timer += delta
		if _stream_timer >= CAVE_STREAM_INTERVAL:
			_stream_timer = 0.0
			_stream_caves_around_active_camera()


func _stream_caves_around_active_camera() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return

	var cam_pos: Vector3 = cam.global_position
	var world_limit: float = config.get_world_half_extent()
	if absf(cam_pos.x) > world_limit or absf(cam_pos.z) > world_limit:
		return

	var surf_y: float = generator.get_surface_height(cam_pos.x, cam_pos.z)
	if cam_pos.y >= surf_y - 1.5:
		return

	var cws: float = config.get_chunk_world_size()
	var center: Vector3i = Vector3i(
		floori(cam_pos.x / cws),
		floori(cam_pos.y / cws),
		floori(cam_pos.z / cws)
	)
	var radius_xz: int = config.cave_stream_radius
	var created: int = 0

	for dist: int in range(0, radius_xz + 1):
		for dy: int in range(-1, 2):
			for dx: int in range(-dist, dist + 1):
				for dz: int in range(-dist, dist + 1):
					if maxi(absi(dx), absi(dz)) != dist:
						continue
					var coord: Vector3i = center + Vector3i(dx, dy, dz)
					if _chunks.has(coord) or not _is_coord_in_bounds(coord):
						continue
					var chunk: TerrainChunk = _ensure_chunk(coord)
					if chunk != null and chunk.is_dirty:
						_enqueue_dirty(coord)
					created += 1
					if created >= MAX_STREAM_CREATES_PER_TICK:
						return


func find_nearest_cave_point(origin: Vector3, max_radius: float = 34.0) -> Vector3:
	if generator == null:
		return Vector3.ZERO

	var best_pos: Vector3 = generator.deposits.find_nearest_room_center(origin, max_radius)
	var cws: float = config.get_chunk_world_size()
	var center_coord: Vector3i = Vector3i(
		floori(best_pos.x / cws),
		floori(best_pos.y / cws),
		floori(best_pos.z / cws)
	)
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			for dz: int in range(-1, 2):
				var chunk: TerrainChunk = _ensure_chunk(center_coord + Vector3i(dx, dy, dz))
				if chunk != null and chunk.is_dirty:
					chunk.rebuild_mesh()
	return best_pos


func _generate_initial_surface() -> void:
	# Génère uniquement la couche de surface au démarrage (400 chunks 180x180 m) :
	# les chunks souterrains sont instanciés paresseusement au minage / streaming grottes
	# pour garantir un démarrage rapide et 60 FPS sur GPU intégré (Intel UHD).
	var surf_cy: int = config.initial_surface_chunk_y
	for cx: int in range(config.chunk_min.x, config.chunk_max.x + 1):
		for cz: int in range(config.chunk_min.z, config.chunk_max.z + 1):
			var chunk: TerrainChunk = _ensure_chunk(Vector3i(cx, surf_cy, cz))
			if chunk != null and chunk.is_dirty:
				chunk.rebuild_mesh()


func _is_coord_in_bounds(coord: Vector3i) -> bool:
	return config.is_chunk_in_bounds(coord)


func _ensure_chunk(coord: Vector3i) -> TerrainChunk:
	if not _is_coord_in_bounds(coord):
		return null
	if _chunks.has(coord):
		return _chunks[coord] as TerrainChunk

	var chunk: TerrainChunk = TerrainChunk.new()
	chunk.setup(coord, generator, _terrain_material, get_grid_density_for_neighbor)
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


func get_config() -> MineGenerationConfig:
	return config


func get_chunk_size() -> int:
	return config.chunk_size


func get_voxel_size() -> float:
	return config.voxel_size


func get_chunk_world_size() -> float:
	return config.get_chunk_world_size()


func get_surface_height(x: float, z: float) -> float:
	return generator.get_surface_height(x, z)


func get_layer_at(world_pos: Vector3) -> int:
	return generator.get_layer_at(world_pos)


func get_hardness_at(world_pos: Vector3) -> int:
	return generator.get_hardness_at(world_pos)


func sample_deposit_at(world_pos: Vector3) -> Dictionary:
	return generator.sample_voxel_resources(world_pos)


func get_grid_density_for_neighbor(gx: int, gy: int, gz: int) -> float:
	var s: int = config.chunk_size
	var cx: int = floori(float(gx) / float(s))
	var cy: int = floori(float(gy) / float(s))
	var cz: int = floori(float(gz) / float(s))
	var coord: Vector3i = Vector3i(cx, cy, cz)
	var chunk: TerrainChunk = _chunks.get(coord, null) as TerrainChunk
	if chunk != null and is_instance_valid(chunk):
		return chunk.get_local_density(gx - cx * s, gy - cy * s, gz - cz * s)
	var vs: float = config.voxel_size
	return generator.sample_initial_density(Vector3(float(gx) * vs, float(gy) * vs, float(gz) * vs))


func get_density_at(world_pos: Vector3) -> float:
	var vs: float = config.voxel_size
	var fx: float = world_pos.x / vs
	var fy: float = world_pos.y / vs
	var fz: float = world_pos.z / vs

	var gx: int = floori(fx)
	var gy: int = floori(fy)
	var gz: int = floori(fz)

	var s: int = config.chunk_size
	var cx: int = floori(float(gx) / float(s))
	var cy: int = floori(float(gy) / float(s))
	var cz: int = floori(float(gz) / float(s))

	var chunk: TerrainChunk = _chunks.get(Vector3i(cx, cy, cz), null) as TerrainChunk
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
	tool_tier: int = 99,
	defer_rebuild: bool = false
) -> Dictionary:
	if radius <= 0.001 or strength <= 0.0:
		return {
			"modified": false,
			"blocked": false,
			"required_hardness": 0,
			"voxels_carved": 0,
			"raw_cobalt": 0.0,
			"gangue": 0.0,
			"cobalt_voxels": 0,
			"gangue_voxels": 0,
			"purity": 0.0,
			"chunks_rebuilt": 0,
			"chunks_dirty": 0,
		}

	var vs: float = config.voxel_size
	var s: int = config.chunk_size
	var iso: float = config.iso_level
	var d_max: float = config.density_max
	var pad_radius: float = radius + vs * 0.5

	var gx_min: int = floori((world_center.x - pad_radius) / vs)
	var gx_max: int = ceili((world_center.x + pad_radius) / vs)
	var gy_min: int = floori((world_center.y - pad_radius) / vs)
	var gy_max: int = ceili((world_center.y + pad_radius) / vs)
	var gz_min: int = floori((world_center.z - pad_radius) / vs)
	var gz_max: int = ceili((world_center.z + pad_radius) / vs)

	# Inclut les chunks partageant exactement une bordure de grille (lx == s / lx == 0)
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

	var modified_chunks: Array[Vector3i] = []
	var touched_chunks: Array[Vector3i] = []
	var touched_set: Dictionary = {} # Vector3i -> true
	var normal_neighbors: Dictionary = {} # Vector3i -> true
	var voxels_carved: int = 0
	var cobalt_voxels: int = 0
	var gangue_voxels: int = 0
	var raw_cobalt_total: float = 0.0
	var gangue_total: float = 0.0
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
							if old_d >= d_max - 0.001:
								continue

							var gpos: Vector3 = Vector3(wx, wy, wz)
							var hardness: int = generator.get_hardness_at(gpos)
							if hardness > tool_tier:
								if old_d < iso:
									blocked = true
									if hardness < lowest_blocking_hardness:
										lowest_blocking_hardness = hardness
								continue

							var dist: float = sqrt(dist_sq)
							var falloff: float = 1.0 - (dist / radius)
							# Creusage progressif : pousse la densité vers l'air (+) et marque l'usure du sol
							var new_d: float = minf(d_max, old_d + strength * falloff)
							if new_d > old_d + 0.0001:
								chunk.set_local_density(lx, ly, lz, new_d)
								chunk.add_local_wear(lx, ly, lz, clampf(falloff * 1.15, 0.20, 1.0))
								chunk_changed = true

								# Synchronisation des normales de gradient si le voxel touche le bord d'un chunk voisin
								if lx == 1:
									normal_neighbors[coord + Vector3i(-1, 0, 0)] = true
								elif lx == s - 1:
									normal_neighbors[coord + Vector3i(1, 0, 0)] = true
								if ly == 1:
									normal_neighbors[coord + Vector3i(0, -1, 0)] = true
								elif ly == s - 1:
									normal_neighbors[coord + Vector3i(0, 1, 0)] = true
								if lz == 1:
									normal_neighbors[coord + Vector3i(0, 0, -1)] = true
								elif lz == s - 1:
									normal_neighbors[coord + Vector3i(0, 0, 1)] = true

								# Comptabilise l'extraction une seule fois par voxel global (propriétaire canonique)
								var is_canonical: bool = (lx < s and ly < s and lz < s)
								if is_canonical and old_d < iso and new_d >= iso:
									voxels_carved += 1
									var surf_y: float = chunk.get_local_surface_height(lx, lz)
									var res_sample: Dictionary = generator.sample_voxel_resources(gpos, surf_y)
									var c_amt: float = float(res_sample["raw_cobalt"])
									var g_amt: float = float(res_sample["gangue"])
									if c_amt > 0.001:
										raw_cobalt_total += c_amt
										cobalt_voxels += 1
									if g_amt > 0.001:
										gangue_total += g_amt
										gangue_voxels += 1

				if chunk_changed:
					chunk.is_dirty = true
					modified_chunks.append(coord)
					touched_chunks.append(coord)
					touched_set[coord] = true

	# Marque dirty les chunks voisins déjà chargés dont les normales de bordure sont affectées
	for n_key: Variant in normal_neighbors.keys():
		var n_coord: Vector3i = n_key as Vector3i
		if touched_set.has(n_coord):
			continue
		var n_chunk: TerrainChunk = _chunks.get(n_coord, null) as TerrainChunk
		if n_chunk != null and is_instance_valid(n_chunk) and n_chunk.has_geometry:
			n_chunk.is_dirty = true
			touched_chunks.append(n_coord)
			touched_set[n_coord] = true

	# Charge paresseusement le voisinage des chunks modifiés pour éviter tout vide
	for coord: Vector3i in modified_chunks:
		_ensure_neighborhood(coord)

	# Reconstruction synchrone pour le joueur, ou lissée en file pour les robots autonomes
	# afin d'éviter les pics Jolt Physics (create_trimesh_shape) en concurrence.
	var max_sync: int = config.max_sync_rebuilds
	var sync_count: int = 0
	for coord: Vector3i in touched_chunks:
		var chunk: TerrainChunk = _chunks.get(coord, null) as TerrainChunk
		if chunk != null and is_instance_valid(chunk) and chunk.is_dirty:
			if not defer_rebuild and sync_count < max_sync:
				chunk.rebuild_mesh()
				sync_count += 1
			else:
				_enqueue_dirty(coord)

	var total_mineral: float = raw_cobalt_total + gangue_total
	var purity: float = (raw_cobalt_total / total_mineral) if total_mineral > 0.0001 else 0.0

	var was_modified: bool = not touched_chunks.is_empty()
	if was_modified:
		terrain_modified.emit(world_center, radius)
		if voxels_carved > 0:
			var extraction_details: Dictionary = {
				"voxels_carved": voxels_carved,
				"cobalt_voxels": cobalt_voxels,
				"gangue_voxels": gangue_voxels,
				"raw_cobalt": raw_cobalt_total,
				"gangue": gangue_total,
				"purity": purity,
				"radius": radius,
			}
			resources_extracted.emit(world_center, raw_cobalt_total, gangue_total, extraction_details)
	elif blocked:
		var req: int = lowest_blocking_hardness if lowest_blocking_hardness < 9999 else 999
		dig_blocked.emit(world_center, req)

	return {
		"modified": was_modified,
		"blocked": blocked and not was_modified,
		"required_hardness": lowest_blocking_hardness if lowest_blocking_hardness < 9999 else 0,
		"voxels_carved": voxels_carved,
		"raw_cobalt": raw_cobalt_total,
		"gangue": gangue_total,
		"cobalt_voxels": cobalt_voxels,
		"gangue_voxels": gangue_voxels,
		"purity": purity,
		"chunks_rebuilt": sync_count,
		"chunks_dirty": touched_chunks.size(),
	}


func chunk_has_cave_surface(coord: Vector3i) -> bool:
	if coord.y >= config.initial_surface_chunk_y:
		return false
	var chunk: TerrainChunk = _chunks.get(coord, null) as TerrainChunk
	if chunk == null or not is_instance_valid(chunk):
		return false
	return chunk.is_dirty or chunk.has_geometry


func get_loaded_chunk_count() -> int:
	return _chunks.size()


func get_loaded_chunk_coords() -> Array[Vector3i]:
	var coords: Array[Vector3i] = []
	for key: Variant in _chunks.keys():
		coords.append(key as Vector3i)
	return coords
