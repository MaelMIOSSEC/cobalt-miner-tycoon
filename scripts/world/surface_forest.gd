class_name SurfaceForest
extends Node3D

## Génère une forêt procédurale d'arbres et rochers stylisés en surface,
## optimisée pour PC modestes (Intel UHD 60 FPS) :
## - Meshes et matériaux mats/satinés strictement partagés (zéro duplication par instance)
## - Formes de collision primitives simples partagées (CapsuleShape3D / BoxShape3D, jamais de trimesh)
## - Chute et disparition propres des arbres/rochers lorsque le terrain dessous est creusé.

const TREE_MESH_BUILDER: Script = preload("res://scripts/world/tree_mesh_builder.gd")
const NATURE_PROP_BUILDER: Script = preload("res://scripts/world/nature_prop_mesh_builder.gd")

const ROCK_COUNT: int = 96
const BUSH_COUNT: int = 160

var _terrain: TerrainManager
var _trees: Array[Dictionary] = []
var _falling_trees: Array[Dictionary] = []

# Meshes multi-surfaces strictement partagés (4 arbres + 4 pierres + 4 buissons)
var _species_meshes: Dictionary = {} # Tree Species -> ArrayMesh
var _rock_meshes: Dictionary = {}    # RockType -> ArrayMesh
var _bush_meshes: Dictionary = {}    # BushType -> ArrayMesh
var _shared_trunk_shape: CapsuleShape3D
var _shared_boulder_shape: BoxShape3D
var _foliage_detail: SurfaceFoliageDetail


func build_forest(terrain: TerrainManager) -> void:
	_terrain = terrain
	_setup_shared_resources()
	_spawn_trees()
	_spawn_decorative_boulders()
	_spawn_bushes()

	_foliage_detail = SurfaceFoliageDetail.new()
	_foliage_detail.name = "SurfaceFoliageDetail"
	add_child(_foliage_detail)
	_foliage_detail.build_foliage(terrain)

	if not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func _setup_shared_resources() -> void:
	# 1. Meshes multi-surfaces partagés (4 arbres, 4 pierres, 4 buissons)
	_species_meshes = TREE_MESH_BUILDER.call("build_all_species_meshes") as Dictionary
	_rock_meshes = NATURE_PROP_BUILDER.call("build_all_rock_meshes") as Dictionary
	_bush_meshes = NATURE_PROP_BUILDER.call("build_all_bush_meshes") as Dictionary

	# 2. Colliders primitifs simples partagés (CapsuleShape3D pour troncs, BoxShape3D pour rochers)
	_shared_trunk_shape = CapsuleShape3D.new()
	_shared_trunk_shape.radius = 0.26
	_shared_trunk_shape.height = 2.6

	_shared_boulder_shape = BoxShape3D.new()
	_shared_boulder_shape.size = Vector3(1.10, 0.72, 1.05)


func _spawn_trees() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GameConfig.WORLD_SEED + 777

	var placed_positions: Array[Vector2] = []
	var attempts: int = 0
	var max_attempts: int = GameConfig.FOREST_TREE_COUNT * 14
	var limit: float = GameConfig.ENCLOSURE_HALF_EXTENT - 4.2
	var chute_xz: Vector2 = Vector2(GameConfig.CHUTE_FORECOURT_CENTER.x, GameConfig.CHUTE_FORECOURT_CENTER.z)
	var cabin_xz: Vector2 = Vector2(GameConfig.CABIN_POSITION.x, GameConfig.CABIN_POSITION.z)

	while placed_positions.size() < GameConfig.FOREST_TREE_COUNT and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)

		# Évite le parvis de la Trémie Murale des Geôliers
		if pos_xz.distance_to(chute_xz) < GameConfig.CHUTE_FLAT_RADIUS + 2.8:
			continue

		# Évite l'emprise de la Cabane de refuge (angle Sud-Est) et son couloir d'accès vers le centre
		if _is_in_cabin_clearance(pos_xz, cabin_xz, GameConfig.CABIN_FLAT_RADIUS + 3.2, 6.2, 20.0):
			continue

		# Évite la clairière centrale et la zone de départ
		if pos_xz.distance_to(GameConfig.PLAYER_SPAWN_XZ) < GameConfig.FOREST_CLEAR_SPAWN_RADIUS:
			continue
		if pos_xz.length() < 11.0:
			continue

		# Évite le couloir de vue entre la caméra menu / spawn et la Trémie Murale
		if absf(x) < 6.5 and z < GameConfig.PLAYER_SPAWN_XZ.y + 4.0 and z > GameConfig.CHUTE_POSITION.z:
			continue

		# Espacement minimal entre arbres
		var too_close: bool = false
		for existing: Vector2 in placed_positions:
			if existing.distance_to(pos_xz) < 4.4:
				too_close = true
				break
		if too_close:
			continue

		placed_positions.append(pos_xz)
		var ground_y: float = _terrain.get_surface_height(x, z)
		var species: int = _pick_tree_species(rng, pos_xz, limit)
		var scale_factor: float = rng.randf_range(0.88, 1.32)
		var tree_node: Node3D = _create_stylized_tree(species, scale_factor, rng.randf_range(0.0, TAU))
		tree_node.position = Vector3(x, ground_y - 0.12, z)
		add_child(tree_node)

		_trees.append({
			"node": tree_node,
			"base_pos": Vector3(x, ground_y - 0.35, z),
			"falling": false,
		})


func _spawn_decorative_boulders() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GameConfig.WORLD_SEED + 999
	var limit: float = GameConfig.ENCLOSURE_HALF_EXTENT - 3.6
	var chute_xz: Vector2 = Vector2(GameConfig.CHUTE_FORECOURT_CENTER.x, GameConfig.CHUTE_FORECOURT_CENTER.z)
	var cabin_xz: Vector2 = Vector2(GameConfig.CABIN_POSITION.x, GameConfig.CABIN_POSITION.z)

	var spawned: int = 0
	var attempts: int = 0
	while spawned < ROCK_COUNT and attempts < ROCK_COUNT * 8:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)
		if pos_xz.distance_to(chute_xz) < GameConfig.CHUTE_FLAT_RADIUS + 2.2:
			continue
		if _is_in_cabin_clearance(pos_xz, cabin_xz, GameConfig.CABIN_FLAT_RADIUS + 2.2, 5.0, 16.0):
			continue
		if pos_xz.distance_to(GameConfig.PLAYER_SPAWN_XZ) < 5.5:
			continue
		if absf(x) < 5.5 and z < GameConfig.PLAYER_SPAWN_XZ.y + 3.0 and z > GameConfig.CHUTE_POSITION.z:
			continue

		spawned += 1
		var ground_y: float = _terrain.get_surface_height(x, z)
		var rock_scale: float = rng.randf_range(0.75, 1.38)
		var rock_type: int = _pick_rock_type(rng)

		var rock_root: Node3D = Node3D.new()
		rock_root.position = Vector3(x, ground_y - 0.08, z)
		rock_root.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
		rock_root.scale = Vector3.ONE * rock_scale

		var rock_body: StaticBody3D = StaticBody3D.new()
		rock_body.name = "TrunkBody"
		rock_body.collision_layer = 2
		rock_body.collision_mask = 0
		rock_root.add_child(rock_body)

		var rock_mesh: MeshInstance3D = MeshInstance3D.new()
		rock_mesh.mesh = _rock_meshes.get(rock_type, _rock_meshes[0]) as ArrayMesh
		if rock_scale < 0.92:
			rock_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock_body.add_child(rock_mesh)

		var rock_col: CollisionShape3D = CollisionShape3D.new()
		rock_col.shape = _shared_boulder_shape
		rock_col.position = Vector3(0.0, 0.36, 0.0)
		rock_body.add_child(rock_col)

		add_child(rock_root)

		_trees.append({
			"node": rock_root,
			"base_pos": Vector3(x, ground_y - 0.35, z),
			"falling": false,
		})


func _spawn_bushes() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GameConfig.WORLD_SEED + 1441
	var limit: float = GameConfig.ENCLOSURE_HALF_EXTENT - 3.2
	var chute_xz: Vector2 = Vector2(GameConfig.CHUTE_FORECOURT_CENTER.x, GameConfig.CHUTE_FORECOURT_CENTER.z)
	var cabin_xz: Vector2 = Vector2(GameConfig.CABIN_POSITION.x, GameConfig.CABIN_POSITION.z)

	var spawned: int = 0
	var attempts: int = 0
	while spawned < BUSH_COUNT and attempts < BUSH_COUNT * 6:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)
		if pos_xz.distance_to(chute_xz) < GameConfig.CHUTE_FLAT_RADIUS + 1.8:
			continue
		if _is_in_cabin_clearance(pos_xz, cabin_xz, GameConfig.CABIN_FLAT_RADIUS + 1.4, 4.0, 13.0):
			continue
		if pos_xz.distance_to(GameConfig.PLAYER_SPAWN_XZ) < 4.5:
			continue
		if absf(x) < 4.8 and z < GameConfig.PLAYER_SPAWN_XZ.y + 2.5 and z > GameConfig.CHUTE_POSITION.z:
			continue

		spawned += 1
		var ground_y: float = _terrain.get_surface_height(x, z)
		var bush_type: int = _pick_bush_type(rng)
		var bush_scale: float = rng.randf_range(0.72, 1.28)

		var bush_root: Node3D = Node3D.new()
		bush_root.position = Vector3(x, ground_y - 0.06, z)
		bush_root.rotation.y = rng.randf_range(0.0, TAU)
		bush_root.scale = Vector3.ONE * bush_scale

		# Pas de collision physique sur les buissons (passage fluide du joueur & robots)
		var bush_mesh: MeshInstance3D = MeshInstance3D.new()
		bush_mesh.mesh = _bush_meshes.get(bush_type, _bush_meshes[0]) as ArrayMesh
		bush_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bush_root.add_child(bush_mesh)

		add_child(bush_root)

		_trees.append({
			"node": bush_root,
			"base_pos": Vector3(x, ground_y - 0.35, z),
			"falling": false,
		})


func _is_in_cabin_clearance(
	pos_xz: Vector2,
	cabin_xz: Vector2,
	clear_radius: float,
	corridor_half_w: float,
	corridor_len: float
) -> bool:
	var rel: Vector2 = pos_xz - cabin_xz
	if rel.length() < clear_radius:
		return true
	# Couloir dégagé devant la porte orientée vers le centre de la plaine (0, 0)
	var front_dir: Vector2 = (-cabin_xz).normalized()
	var along: float = rel.dot(front_dir)
	if along >= 0.0 and along <= corridor_len:
		var side_dist: float = absf(rel.x * (-front_dir.y) + rel.y * front_dir.x)
		if side_dist < corridor_half_w:
			return true
	return false


func _pick_rock_type(rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	if roll < 0.32:
		return 0 # Rocher mousseux
	elif roll < 0.62:
		return 1 # Tas d'éboulis
	elif roll < 0.84:
		return 2 # Dalle stratifiée
	return 3 # Basalte à filon de Cobalt


func _pick_bush_type(rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	if roll < 0.34:
		return 0 # Buisson vert
	elif roll < 0.58:
		return 3 # Fougères
	elif roll < 0.80:
		return 1 # Buisson à baies
	return 2 # Buisson d'automne doré


func _pick_tree_species(rng: RandomNumberGenerator, pos_xz: Vector2, limit: float) -> int:
	# Répartition naturelle : 36 % Sapin, 28 % Chêne, 22 % Bouleau doré, 14 % Arbre sec (un peu plus fréquent près des bords/carrière)
	var edge_ratio: float = maxf(absf(pos_xz.x), absf(pos_xz.y)) / maxf(1.0, limit)
	var dead_chance: float = 0.20 if edge_ratio > 0.72 else 0.11
	var roll: float = rng.randf()
	if roll < dead_chance:
		return 3 # DEAD
	elif roll < dead_chance + 0.36:
		return 0 # PINE
	elif roll < dead_chance + 0.64:
		return 1 # OAK
	return 2 # BIRCH


func _create_stylized_tree(species: int, scale_factor: float, yaw: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.rotation.y = yaw
	root.scale = Vector3.ONE * scale_factor

	# Collision simple sur le tronc (CapsuleShape3D partagée)
	var trunk_body: StaticBody3D = StaticBody3D.new()
	trunk_body.name = "TrunkBody"
	trunk_body.collision_layer = 2
	trunk_body.collision_mask = 0
	root.add_child(trunk_body)

	var trunk_col: CollisionShape3D = CollisionShape3D.new()
	trunk_col.shape = _shared_trunk_shape
	trunk_col.position = Vector3(0.0, 1.3, 0.0)
	trunk_body.add_child(trunk_col)

	# Un seul MeshInstance3D par arbre partageant l'ArrayMesh multi-surfaces de son espèce
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = "TreeMesh"
	mesh_inst.mesh = _species_meshes.get(species, _species_meshes[0]) as ArrayMesh
	root.add_child(mesh_inst)

	return root


func _on_terrain_modified(world_center: Vector3, radius: float) -> void:
	var check_r_sq: float = (radius + 2.0) * (radius + 2.0)
	for entry: Dictionary in _trees:
		if bool(entry["falling"]):
			continue
		var base_pos: Vector3 = entry["base_pos"]
		if base_pos.distance_squared_to(world_center) > check_r_sq:
			continue

		# Vérifie si le terrain directement sous la souche est devenu de l'air
		var density_under: float = _terrain.get_density_at(base_pos)
		if density_under > GameConfig.ISO_LEVEL:
			_start_tree_fall(entry)


func _start_tree_fall(entry: Dictionary) -> void:
	entry["falling"] = true
	var node: Node3D = entry["node"]
	if not is_instance_valid(node):
		return

	# Désactive la collision pendant la chute
	var body: StaticBody3D = node.get_node_or_null("TrunkBody") as StaticBody3D
	if body != null:
		body.collision_layer = 0

	var fall_angle: float = randf_range(0.0, TAU)
	var fall_axis: Vector3 = Vector3(cos(fall_angle), 0.0, sin(fall_angle)).normalized()
	_falling_trees.append({
		"node": node,
		"axis": fall_axis,
		"timer": 0.0,
		"duration": 2.2,
		"fall_speed": 0.0,
		"initial_scale": node.scale,
	})


func _process(delta: float) -> void:
	if _falling_trees.is_empty():
		return

	var idx: int = _falling_trees.size() - 1
	while idx >= 0:
		var item: Dictionary = _falling_trees[idx]
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			_falling_trees.remove_at(idx)
			idx -= 1
			continue

		var t: float = float(item["timer"]) + delta
		item["timer"] = t
		var duration: float = float(item["duration"])

		# Basculement + légère chute verticale
		var axis: Vector3 = item["axis"]
		node.rotate(axis, delta * 1.15)
		var fall_speed: float = float(item["fall_speed"]) + 6.5 * delta
		item["fall_speed"] = fall_speed
		node.position.y -= fall_speed * delta * 0.45

		# Disparition progressive en fin de chute
		if t > duration * 0.55:
			var shrink_t: float = clampf((t - duration * 0.55) / (duration * 0.45), 0.0, 1.0)
			var init_scale: Vector3 = item["initial_scale"]
			node.scale = init_scale * maxf(0.01, 1.0 - shrink_t)

		if t >= duration:
			node.queue_free()
			_falling_trees.remove_at(idx)

		idx -= 1
