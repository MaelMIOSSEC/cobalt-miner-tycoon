class_name ResourceSpawner
extends Node3D

## Génère de façon procédurale et déterministe les filons de minerais
## (Fer, Or, Cobalt, Diamant) et les coffres au trésor enfouis par chunk,
## les révèle lorsque le terrain autour est creusé et gère leur collecte.

signal resource_feedback(message: String, is_warning: bool)

const ORE_SCENE: PackedScene = preload("res://scenes/world/ore_node.tscn")
const CHEST_SCENE: PackedScene = preload("res://scenes/world/treasure_chest.tscn")

const PROBE_OFFSETS: Array[Vector3] = [
	Vector3(0.55, 0.0, 0.0),
	Vector3(-0.55, 0.0, 0.0),
	Vector3(0.0, 0.55, 0.0),
	Vector3(0.0, -0.55, 0.0),
	Vector3(0.0, 0.0, 0.55),
	Vector3(0.0, 0.0, -0.55),
]

var _terrain: TerrainManager
var _player: Node3D
var _ore_materials: Dictionary = {} # OreType -> StandardMaterial3D
var _populated_chunks: Dictionary = {} # Vector3i -> true
var _chunk_ores: Dictionary = {} # Vector3i -> Array[OreNode]
var _chunk_chests: Dictionary = {} # Vector3i -> Array[TreasureChest]
var _full_warn_cooldown: float = 0.0


func setup(terrain: TerrainManager, player: Node3D) -> void:
	_terrain = terrain
	_player = player
	_setup_shared_materials()

	# Peuple les chunks déjà créés au démarrage
	for coord: Vector3i in _terrain.get_loaded_chunk_coords():
		_populate_chunk(coord)

	if not _terrain.chunk_created.is_connected(_on_chunk_created):
		_terrain.chunk_created.connect(_on_chunk_created)
	if not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func reset_resources() -> void:
	for ores_var: Variant in _chunk_ores.values():
		var ores: Array = ores_var as Array
		for raw_ore: Variant in ores:
			if is_instance_valid(raw_ore):
				(raw_ore as Node).queue_free()
	for chests_var: Variant in _chunk_chests.values():
		var chests: Array = chests_var as Array
		for raw_chest: Variant in chests:
			if is_instance_valid(raw_chest):
				(raw_chest as Node).queue_free()
	_chunk_ores.clear()
	_chunk_chests.clear()
	_populated_chunks.clear()
	if _terrain != null:
		for coord: Vector3i in _terrain.get_loaded_chunk_coords():
			_populate_chunk(coord)


func _process(delta: float) -> void:
	if _full_warn_cooldown > 0.0:
		_full_warn_cooldown -= delta


func _setup_shared_materials() -> void:
	for ore_type: int in OreData.ALL_TYPES:
		var spec: Dictionary = OreData.get_spec(ore_type)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = spec["color"] as Color
		mat.metallic = float(spec["metallic"])
		mat.roughness = float(spec["roughness"])
		var em_energy: float = float(spec["emission_energy"])
		if em_energy > 0.0:
			mat.emission_enabled = true
			mat.emission = spec["emission"] as Color
			mat.emission_energy_multiplier = em_energy
		_ore_materials[ore_type] = mat


func _on_chunk_created(coord: Vector3i) -> void:
	_populate_chunk(coord)


func _populate_chunk(coord: Vector3i) -> void:
	if _populated_chunks.has(coord) or _terrain == null:
		return
	_populated_chunks[coord] = true

	var cfg: MineGenerationConfig = _terrain.get_config()
	var chunk_size_m: float = _terrain.get_chunk_world_size()
	var world_seed: int = cfg.world_seed if cfg != null else GameConfig.WORLD_SEED
	var bedrock_y: float = cfg.bedrock_y if cfg != null else GameConfig.BEDROCK_Y
	var playable_half: float = cfg.playable_half_extent if cfg != null else GameConfig.PLAYABLE_HALF_EXTENT

	var chunk_origin: Vector3 = Vector3(
		float(coord.x) * chunk_size_m,
		float(coord.y) * chunk_size_m,
		float(coord.z) * chunk_size_m
	)
	var chunk_mid_y: float = chunk_origin.y + chunk_size_m * 0.5

	# Pas de filons au-dessus de la surface ni sous le socle
	if chunk_origin.y > 4.0 or chunk_origin.y + chunk_size_m < bedrock_y + 1.0:
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(hash(Vector4i(coord.x, coord.y, coord.z, world_seed + 515)))

	# Nombre total de filons par chunk (volontairement mesuré pour valoriser l'exploration)
	var ore_count: int = 3 if chunk_mid_y > -12.0 else (4 if chunk_mid_y > -35.0 else 6)
	var ores_in_chunk: Array[OreNode] = []
	var placed_positions: Array[Vector3] = []
	var limit: float = playable_half - 1.6

	# 1. Filons visibles ancrés directement sur les parois des grottes naturelles
	if _terrain.chunk_has_cave_surface(coord):
		_spawn_cave_wall_ores(
			coord,
			chunk_origin,
			chunk_size_m,
			chunk_mid_y,
			limit,
			bedrock_y,
			rng,
			ores_in_chunk,
			placed_positions
		)

	# 2. Filons enfouis dans la roche solide (révélés uniquement au minage)
	for i: int in range(ore_count * 3):
		if ores_in_chunk.size() >= ore_count:
			break
		var pos: Vector3 = chunk_origin + Vector3(
			rng.randf_range(0.9, chunk_size_m - 0.9),
			rng.randf_range(0.9, chunk_size_m - 0.9),
			rng.randf_range(0.9, chunk_size_m - 0.9)
		)
		if absf(pos.x) > limit or absf(pos.z) > limit:
			continue
		if pos.y <= bedrock_y + 1.2:
			continue
		if _terrain.generator.is_chute_protected(pos):
			continue

		var surface_y: float = _terrain.get_surface_height(pos.x, pos.z)
		if pos.y > surface_y - 1.7:
			continue
		if _terrain.get_density_at(pos) > -0.35:
			continue
		# Ne laisse pas un filon enfoui s'exposer directement sur la paroi d'une grotte
		if _is_position_exposed(pos, 0.75):
			continue

		var too_close: bool = false
		for p: Vector3 in placed_positions:
			if p.distance_squared_to(pos) < 7.5:
				too_close = true
				break
		if too_close:
			continue

		var ore_type: int = _pick_ore_type_for_depth(pos.y, surface_y, rng)
		if ore_type < 0:
			continue

		placed_positions.append(pos)
		var node: OreNode = ORE_SCENE.instantiate() as OreNode
		add_child(node)
		node.global_position = pos
		node.setup(ore_type, coord, rng.randi(), _ore_materials[ore_type] as StandardMaterial3D)
		node.ore_collected.connect(_on_ore_collected)
		ores_in_chunk.append(node)

	if not ores_in_chunk.is_empty():
		_chunk_ores[coord] = ores_in_chunk

	# Coffres au trésor enfouis (rares, répartis aléatoirement sous terre)
	if coord.y <= -1 and rng.randf() < 0.22:
		for attempt: int in range(8):
			var cpos: Vector3 = chunk_origin + Vector3(
				rng.randf_range(1.5, chunk_size_m - 1.5),
				rng.randf_range(1.5, chunk_size_m - 1.5),
				rng.randf_range(1.5, chunk_size_m - 1.5)
			)
			if absf(cpos.x) > limit - 1.0 or absf(cpos.z) > limit - 1.0:
				continue
			if cpos.y <= bedrock_y + 2.0:
				continue
			if _terrain.generator.is_chute_protected(cpos):
				continue
			var sy: float = _terrain.get_surface_height(cpos.x, cpos.z)
			if cpos.y > sy - 4.2:
				continue
			if _terrain.get_density_at(cpos) > -0.35:
				continue

			var chest: TreasureChest = CHEST_SCENE.instantiate() as TreasureChest
			add_child(chest)
			chest.global_position = cpos
			chest.setup(coord, rng.randf_range(0.0, TAU))
			chest.chest_opened.connect(_on_chest_opened)
			var chests_arr: Array[TreasureChest] = [chest]
			_chunk_chests[coord] = chests_arr
			break


func _spawn_cave_wall_ores(
	coord: Vector3i,
	chunk_origin: Vector3,
	chunk_size_m: float,
	chunk_mid_y: float,
	limit: float,
	bedrock_y: float,
	rng: RandomNumberGenerator,
	ores_in_chunk: Array[OreNode],
	placed_positions: Array[Vector3]
) -> void:
	var wall_target: int = 0
	if chunk_mid_y > -16.0:
		wall_target = 1 if rng.randf() < 0.45 else 0
	elif chunk_mid_y > -38.0:
		wall_target = 1 if rng.randf() < 0.70 else 0
	else:
		wall_target = 1 + (1 if rng.randf() < 0.50 else 0)
	if wall_target <= 0:
		return
	var wall_spawned: int = 0
	var max_attempts: int = wall_target * 16

	for attempt: int in range(max_attempts):
		if wall_spawned >= wall_target:
			break
		var candidate: Vector3 = chunk_origin + Vector3(
			rng.randf_range(0.65, chunk_size_m - 0.65),
			rng.randf_range(0.65, chunk_size_m - 0.65),
			rng.randf_range(0.65, chunk_size_m - 0.65)
		)
		if absf(candidate.x) > limit or absf(candidate.z) > limit:
			continue
		if candidate.y <= bedrock_y + 1.5:
			continue
		if _terrain.generator.is_chute_protected(candidate):
			continue

		var d0: float = _terrain.get_density_at(candidate)
		if d0 <= -1.55 or d0 >= 1.55:
			continue

		var snapped: Dictionary = _snap_to_cave_wall(candidate, limit, bedrock_y)
		if not bool(snapped["valid"]):
			continue

		var wall_pos: Vector3 = snapped["pos"] as Vector3
		var wall_normal: Vector3 = snapped["normal"] as Vector3
		var surface_y: float = float(snapped["surface_y"])
		if _world_to_chunk(wall_pos) != coord:
			continue

		var too_close: bool = false
		for p: Vector3 in placed_positions:
			if p.distance_squared_to(wall_pos) < 18.0:
				too_close = true
				break
		if too_close:
			continue

		var ore_type: int = _pick_ore_type_for_depth(wall_pos.y, surface_y, rng)
		if ore_type < 0:
			ore_type = OreData.OreType.IRON

		placed_positions.append(wall_pos)
		var node: OreNode = ORE_SCENE.instantiate() as OreNode
		add_child(node)
		node.global_position = wall_pos
		_align_node_to_normal(node, wall_normal, rng)
		node.setup(ore_type, coord, rng.randi(), _ore_materials[ore_type] as StandardMaterial3D)
		node.ore_collected.connect(_on_ore_collected)
		node.reveal()
		ores_in_chunk.append(node)
		wall_spawned += 1


func _snap_to_cave_wall(start_pos: Vector3, limit: float, bedrock_y: float) -> Dictionary:
	var vs: float = _terrain.get_voxel_size()
	var cur: Vector3 = start_pos
	var cur_d: float = _terrain.get_density_at(cur)
	var normal: Vector3 = Vector3.UP

	for step_i: int in range(4):
		var grad: Vector3 = _sample_density_gradient(cur, vs * 0.65)
		var g_len_sq: float = grad.length_squared()
		if g_len_sq < 0.0001:
			return {"valid": false}
		normal = grad / sqrt(g_len_sq)
		if absf(cur_d) < 0.06:
			break
		cur -= normal * clampf(cur_d * vs * 0.80, -0.90, 0.90)
		cur_d = _terrain.get_density_at(cur)

	if absf(cur_d) > 0.18:
		return {"valid": false}
	if absf(cur.x) > limit or absf(cur.z) > limit:
		return {"valid": false}
	if cur.y <= bedrock_y + 1.4 or _terrain.generator.is_chute_protected(cur):
		return {"valid": false}

	var surface_y: float = _terrain.get_surface_height(cur.x, cur.z)
	if cur.y > surface_y - 4.5:
		return {"valid": false}

	# Privilégie les parois latérales et voûtes (évite le milieu du sol plat et les plafonds horizontaux)
	if absf(normal.y) > 0.78:
		return {"valid": false}

	# Garantit un vrai ancrage dans la roche solide et de l'air libre côté grotte (jamais flottant)
	var behind_d: float = _terrain.get_density_at(cur - normal * 0.45)
	var front_d: float = _terrain.get_density_at(cur + normal * 0.48)
	if behind_d >= -0.15 or front_d <= 0.08:
		return {"valid": false}

	return {
		"valid": true,
		"pos": cur - normal * 0.06,
		"normal": normal,
		"surface_y": surface_y,
	}


func _sample_density_gradient(pos: Vector3, eps: float) -> Vector3:
	var dx: float = _terrain.get_density_at(pos + Vector3(eps, 0.0, 0.0)) - _terrain.get_density_at(pos - Vector3(eps, 0.0, 0.0))
	var dy: float = _terrain.get_density_at(pos + Vector3(0.0, eps, 0.0)) - _terrain.get_density_at(pos - Vector3(0.0, eps, 0.0))
	var dz: float = _terrain.get_density_at(pos + Vector3(0.0, 0.0, eps)) - _terrain.get_density_at(pos - Vector3(0.0, 0.0, eps))
	return Vector3(dx, dy, dz)


func _align_node_to_normal(node: Node3D, normal: Vector3, rng: RandomNumberGenerator) -> void:
	var up_dir: Vector3 = normal.normalized()
	var ref_vec: Vector3 = Vector3.RIGHT if absf(up_dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis: Vector3 = up_dir.cross(ref_vec).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	node.basis = Basis(x_axis, up_dir, z_axis) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))


func _pick_ore_type_for_depth(y: float, surface_y: float, rng: RandomNumberGenerator) -> int:
	# Distribution pondérée par palier de profondeur (Fer -> Or -> Cobalt -> Diamant)
	var depth: float = maxf(0.0, surface_y - y)
	var weights: Dictionary = {}
	if depth >= 1.5 and y >= -32.0:
		weights[OreData.OreType.IRON] = lerpf(1.0, 0.25, clampf(depth / 32.0, 0.0, 1.0))
	if y <= -10.5 and y >= -52.0:
		weights[OreData.OreType.GOLD] = lerpf(0.55, 0.95, clampf((-y - 10.5) / 20.0, 0.0, 1.0))
	if y <= -21.0 and y >= -77.5:
		# Le Cobalt devient de plus en plus dense avec la profondeur
		weights[OreData.OreType.COBALT] = lerpf(0.45, 2.4, clampf((-y - 21.0) / 52.0, 0.0, 1.0))
	if y <= -44.0 and y >= -77.5:
		weights[OreData.OreType.DIAMOND] = lerpf(0.18, 0.65, clampf((-y - 44.0) / 32.0, 0.0, 1.0))

	if weights.is_empty():
		return -1

	var total_w: float = 0.0
	for w: Variant in weights.values():
		total_w += float(w)

	var roll: float = rng.randf_range(0.0, total_w)
	var acc: float = 0.0
	for ore_type: int in weights.keys():
		acc += float(weights[ore_type])
		if roll <= acc:
			return ore_type
	return OreData.OreType.IRON


func _on_terrain_modified(world_center: Vector3, radius: float) -> void:
	var check_r: float = radius + 1.4
	var c_min: Vector3i = _world_to_chunk(world_center - Vector3.ONE * check_r)
	var c_max: Vector3i = _world_to_chunk(world_center + Vector3.ONE * check_r)
	var check_r_sq: float = check_r * check_r

	for cx: int in range(c_min.x, c_max.x + 1):
		for cy: int in range(c_min.y, c_max.y + 1):
			for cz: int in range(c_min.z, c_max.z + 1):
				var coord: Vector3i = Vector3i(cx, cy, cz)
				_check_chunk_ores(coord, world_center, radius, check_r_sq)
				_check_chunk_chests(coord, world_center, check_r_sq)


func _check_chunk_ores(coord: Vector3i, world_center: Vector3, dig_radius: float, check_r_sq: float) -> void:
	if not _chunk_ores.has(coord):
		return
	var ores: Array = _chunk_ores[coord]
	var idx: int = ores.size() - 1
	while idx >= 0:
		var raw_ore: Variant = ores[idx]
		if not is_instance_valid(raw_ore):
			ores.remove_at(idx)
			idx -= 1
			continue
		var ore: OreNode = raw_ore as OreNode
		if ore == null or ore.is_collected:
			ores.remove_at(idx)
			idx -= 1
			continue

		var dist_sq: float = ore.global_position.distance_squared_to(world_center)
		if dist_sq <= check_r_sq:
			if not ore.is_revealed and _is_position_exposed(ore.global_position, 0.55):
				ore.reveal()

			# Si le filon est complètement dégagé dans la sphère de creusage, collecte auto
			# (sauf s'il est réservé par un robot mineur en train de le dégager)
			if ore.is_revealed and ore.reserved_by_robot_id == -1 and dist_sq <= (dig_radius + 0.45) * (dig_radius + 0.45):
				if _terrain.get_density_at(ore.global_position) > 0.12:
					var status: String = ore.try_collect(_player)
					if status == "full":
						_notify_backpack_full()
					elif status == "collected":
						ores.remove_at(idx)
		idx -= 1


func _check_chunk_chests(coord: Vector3i, world_center: Vector3, check_r_sq: float) -> void:
	if not _chunk_chests.has(coord):
		return
	var chests: Array = _chunk_chests[coord]
	for item: Variant in chests:
		if not is_instance_valid(item):
			continue
		var chest: TreasureChest = item as TreasureChest
		if chest == null or chest.is_revealed:
			continue
		if chest.global_position.distance_squared_to(world_center) <= check_r_sq:
			if _is_position_exposed(chest.global_position + Vector3(0.0, 0.25, 0.0), 0.72):
				chest.reveal()


func _is_position_exposed(pos: Vector3, probe_dist: float) -> bool:
	if _terrain.get_density_at(pos) > -0.05:
		return true
	var scale_ratio: float = probe_dist / 0.55
	for offset: Vector3 in PROBE_OFFSETS:
		if _terrain.get_density_at(pos + offset * scale_ratio) > -0.05:
			return true
	return false


func collect_ores_in_sphere(world_center: Vector3, radius: float, collector: Node3D) -> int:
	# Utilisé aussi par la dynamite (Jalon 4) pour ramasser les minerais libérés par un cratère
	var c_min: Vector3i = _world_to_chunk(world_center - Vector3.ONE * (radius + 1.0))
	var c_max: Vector3i = _world_to_chunk(world_center + Vector3.ONE * (radius + 1.0))
	var r_sq: float = (radius + 0.6) * (radius + 0.6)
	var collected_count: int = 0

	for cx: int in range(c_min.x, c_max.x + 1):
		for cy: int in range(c_min.y, c_max.y + 1):
			for cz: int in range(c_min.z, c_max.z + 1):
				var coord: Vector3i = Vector3i(cx, cy, cz)
				if not _chunk_ores.has(coord):
					continue
				var ores: Array = _chunk_ores[coord]
				var idx: int = ores.size() - 1
				while idx >= 0:
					var raw_ore: Variant = ores[idx]
					if not is_instance_valid(raw_ore):
						ores.remove_at(idx)
						idx -= 1
						continue
					var ore: OreNode = raw_ore as OreNode
					if ore == null or ore.is_collected:
						ores.remove_at(idx)
						idx -= 1
						continue
					if ore.global_position.distance_squared_to(world_center) <= r_sq:
						ore.reveal()
						var status: String = ore.try_collect(collector)
						if status == "collected":
							collected_count += 1
							ores.remove_at(idx)
						elif status == "full":
							_notify_backpack_full()
					idx -= 1
	return collected_count


func find_nearest_exposed_ore(from_pos: Vector3, max_range: float) -> OreNode:
	return _find_nearest_ore_internal(from_pos, max_range, -1, 99, {}, true)


func find_nearest_available_ore(
	from_pos: Vector3,
	robot_id: int,
	max_hardness: int,
	excluded_ids: Dictionary
) -> OreNode:
	# 1. Priorité aux filons déjà exposés et non réservés
	var exposed: OreNode = _find_nearest_ore_internal(
		from_pos,
		RobotConfig.SEARCH_RANGE_EXPOSED,
		robot_id,
		max_hardness,
		excluded_ids,
		true
	)
	if exposed != null:
		return exposed

	# 2. Repli : filons enfouis accessibles à la dureté autorisée (le robot creuse le passage)
	return _find_nearest_ore_internal(
		from_pos,
		RobotConfig.SEARCH_RANGE_BURIED,
		robot_id,
		max_hardness,
		excluded_ids,
		false
	)


func _find_nearest_ore_internal(
	from_pos: Vector3,
	max_range: float,
	robot_id: int,
	max_hardness: int,
	excluded_ids: Dictionary,
	only_revealed: bool
) -> OreNode:
	var c_min: Vector3i = _world_to_chunk(from_pos - Vector3.ONE * max_range)
	var c_max: Vector3i = _world_to_chunk(from_pos + Vector3.ONE * max_range)
	var best: OreNode = null
	var best_d_sq: float = max_range * max_range

	for cx: int in range(c_min.x, c_max.x + 1):
		for cy: int in range(c_min.y, c_max.y + 1):
			for cz: int in range(c_min.z, c_max.z + 1):
				var coord: Vector3i = Vector3i(cx, cy, cz)
				if not _chunk_ores.has(coord):
					continue
				var ores: Array = _chunk_ores[coord]
				var idx: int = ores.size() - 1
				while idx >= 0:
					var raw_ore: Variant = ores[idx]
					if not is_instance_valid(raw_ore):
						ores.remove_at(idx)
						idx -= 1
						continue
					var ore: OreNode = raw_ore as OreNode
					if ore == null or ore.is_collected:
						ores.remove_at(idx)
						idx -= 1
						continue
					idx -= 1

					if only_revealed and not ore.is_revealed:
						continue
					if robot_id >= 0 and not ore.is_available_for_robot(robot_id):
						continue
					if not excluded_ids.is_empty() and excluded_ids.has(ore.get_instance_id()):
						continue
					if not only_revealed and _terrain != null:
						if _terrain.get_hardness_at(ore.global_position) > max_hardness:
							continue

					var d_sq: float = from_pos.distance_squared_to(ore.global_position)
					if d_sq < best_d_sq:
						best_d_sq = d_sq
						best = ore
	return best


func _world_to_chunk(pos: Vector3) -> Vector3i:
	var cs: float = _terrain.get_chunk_world_size() if _terrain != null else GameConfig.CHUNK_WORLD_SIZE
	return Vector3i(
		floori(pos.x / cs),
		floori(pos.y / cs),
		floori(pos.z / cs)
	)


func _notify_backpack_full() -> void:
	if _full_warn_cooldown <= 0.0:
		resource_feedback.emit("Sac à dos plein ! Remontez vendre vos minerais au comptoir.", true)
		_full_warn_cooldown = 1.4


func _on_ore_collected(ore_type: int, amount: int) -> void:
	var ore_name: String = OreData.get_ore_name(ore_type)
	var val: int = OreData.get_value(ore_type) * amount
	resource_feedback.emit("+%d %s (+$%d)" % [amount, ore_name, val], false)


func _on_chest_opened(summary_text: String) -> void:
	resource_feedback.emit(summary_text, false)
