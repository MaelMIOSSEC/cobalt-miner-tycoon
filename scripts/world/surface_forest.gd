class_name SurfaceForest
extends Node3D

## Génère une forêt procédurale d'arbres et rochers stylisés en surface,
## optimisée pour PC modestes (Intel UHD 60 FPS) :
## - Meshes et matériaux mats/satinés strictement partagés (zéro duplication par instance)
## - Formes de collision primitives simples partagées (CapsuleShape3D / BoxShape3D, jamais de trimesh)
## - Chute et disparition propres des arbres/rochers lorsque le terrain dessous est creusé.

var _terrain: TerrainManager
var _trees: Array[Dictionary] = []
var _falling_trees: Array[Dictionary] = []

# Matériaux partagés
var _trunk_material: StandardMaterial3D
var _foliage_materials: Array[StandardMaterial3D] = []
var _rock_material: StandardMaterial3D

# Meshes et collisions simples partagés
var _shared_trunk_mesh: CylinderMesh
var _shared_cone_meshes: Array[CylinderMesh] = []
var _shared_boulder_mesh: SphereMesh
var _shared_trunk_shape: CapsuleShape3D
var _shared_boulder_shape: BoxShape3D


func build_forest(terrain: TerrainManager) -> void:
	_terrain = terrain
	_setup_shared_resources()
	_spawn_trees()
	_spawn_decorative_boulders()

	if not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func _setup_shared_resources() -> void:
	# 1. Matériaux stylisés mats/satinés partagés
	_trunk_material = StandardMaterial3D.new()
	_trunk_material.albedo_color = Color(0.42, 0.27, 0.17)
	_trunk_material.roughness = 0.88
	_trunk_material.metallic = 0.0

	_foliage_materials.clear()
	var foliage_colors: Array[Color] = [
		Color(0.17, 0.48, 0.24),
		Color(0.22, 0.56, 0.27),
		Color(0.14, 0.41, 0.22),
	]
	for col: Color in foliage_colors:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.82
		mat.metallic = 0.0
		_foliage_materials.append(mat)

	_rock_material = StandardMaterial3D.new()
	_rock_material.albedo_color = Color(0.52, 0.52, 0.50)
	_rock_material.roughness = 0.88
	_rock_material.metallic = 0.02

	# 2. Meshes unitaires partagés (échelle appliquée sur le nœud parent)
	_shared_trunk_mesh = CylinderMesh.new()
	_shared_trunk_mesh.top_radius = 0.156
	_shared_trunk_mesh.bottom_radius = 0.24
	_shared_trunk_mesh.height = 2.6
	_shared_trunk_mesh.radial_segments = 8
	_shared_trunk_mesh.rings = 1

	_shared_cone_meshes.clear()
	var tier_heights: Array[float] = [2.2, 1.9, 1.5]
	var tier_radii: Array[float] = [1.55, 1.22, 0.85]
	for idx: int in range(3):
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = tier_radii[idx]
		cone.height = tier_heights[idx]
		cone.radial_segments = 7
		cone.rings = 1
		_shared_cone_meshes.append(cone)

	_shared_boulder_mesh = SphereMesh.new()
	_shared_boulder_mesh.radial_segments = 8
	_shared_boulder_mesh.rings = 4
	_shared_boulder_mesh.radius = 0.5
	_shared_boulder_mesh.height = 1.0

	# 3. Colliders primitifs simples partagés (CapsuleShape3D pour troncs, BoxShape3D pour cailloux)
	_shared_trunk_shape = CapsuleShape3D.new()
	_shared_trunk_shape.radius = 0.24
	_shared_trunk_shape.height = 2.6

	_shared_boulder_shape = BoxShape3D.new()
	_shared_boulder_shape.size = Vector3(0.76, 0.72, 0.76)


func _spawn_trees() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GameConfig.WORLD_SEED + 777

	var placed_positions: Array[Vector2] = []
	var attempts: int = 0
	var max_attempts: int = GameConfig.FOREST_TREE_COUNT * 14
	var limit: float = GameConfig.ENCLOSURE_HALF_EXTENT - 4.2
	var chute_xz: Vector2 = Vector2(GameConfig.CHUTE_FORECOURT_CENTER.x, GameConfig.CHUTE_FORECOURT_CENTER.z)

	while placed_positions.size() < GameConfig.FOREST_TREE_COUNT and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)

		# Évite le parvis de la Trémie Murale des Geôliers
		if pos_xz.distance_to(chute_xz) < GameConfig.CHUTE_FLAT_RADIUS + 2.8:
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
		var scale_factor: float = rng.randf_range(0.85, 1.38)
		var foliage_mat: StandardMaterial3D = _foliage_materials[rng.randi() % _foliage_materials.size()]
		var tree_node: Node3D = _create_pine_tree(scale_factor, foliage_mat, rng.randf_range(0.0, TAU))
		tree_node.position = Vector3(x, ground_y - 0.15, z)
		add_child(tree_node)

		_trees.append({
			"node": tree_node,
			"base_pos": Vector3(x, ground_y - 0.35, z),
			"falling": false,
		})


func _spawn_decorative_boulders() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GameConfig.WORLD_SEED + 999
	var limit: float = GameConfig.ENCLOSURE_HALF_EXTENT - 4.0
	var chute_xz: Vector2 = Vector2(GameConfig.CHUTE_FORECOURT_CENTER.x, GameConfig.CHUTE_FORECOURT_CENTER.z)

	for i: int in range(26):
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)
		if pos_xz.distance_to(chute_xz) < GameConfig.CHUTE_FLAT_RADIUS + 2.0:
			continue
		if pos_xz.distance_to(GameConfig.PLAYER_SPAWN_XZ) < 5.5:
			continue

		var ground_y: float = _terrain.get_surface_height(x, z)
		var diameter: float = rng.randf_range(0.70, 1.50)
		var height_ratio: float = rng.randf_range(0.58, 0.82)

		var rock_root: Node3D = Node3D.new()
		rock_root.position = Vector3(x, ground_y - diameter * 0.18, z)
		rock_root.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0, TAU), rng.randf_range(-0.25, 0.25))
		rock_root.scale = Vector3(diameter, diameter * height_ratio, diameter * rng.randf_range(0.85, 1.15))

		var rock_body: StaticBody3D = StaticBody3D.new()
		rock_body.name = "TrunkBody"
		rock_body.collision_layer = 2
		rock_body.collision_mask = 0
		rock_root.add_child(rock_body)

		var rock_mesh: MeshInstance3D = MeshInstance3D.new()
		rock_mesh.mesh = _shared_boulder_mesh
		rock_mesh.material_override = _rock_material
		# Désactive les ombres portées sur les petits cailloux pour soulager les GPU intégrés
		if diameter < 0.95:
			rock_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock_body.add_child(rock_mesh)

		var rock_col: CollisionShape3D = CollisionShape3D.new()
		rock_col.shape = _shared_boulder_shape
		rock_body.add_child(rock_col)

		add_child(rock_root)

		_trees.append({
			"node": rock_root,
			"base_pos": Vector3(x, ground_y - 0.35, z),
			"falling": false,
		})


func _create_pine_tree(scale_factor: float, foliage_mat: StandardMaterial3D, yaw: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.rotation.y = yaw
	root.scale = Vector3.ONE * scale_factor

	# Tronc (StaticBody3D avec CapsuleShape3D partagée)
	var trunk_body: StaticBody3D = StaticBody3D.new()
	trunk_body.name = "TrunkBody"
	trunk_body.collision_layer = 2
	trunk_body.collision_mask = 0
	root.add_child(trunk_body)

	var trunk_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	trunk_mesh_inst.mesh = _shared_trunk_mesh
	trunk_mesh_inst.material_override = _trunk_material
	trunk_mesh_inst.position = Vector3(0.0, 1.3, 0.0)
	trunk_body.add_child(trunk_mesh_inst)

	var trunk_col: CollisionShape3D = CollisionShape3D.new()
	trunk_col.shape = _shared_trunk_shape
	trunk_col.position = Vector3(0.0, 1.3, 0.0)
	trunk_body.add_child(trunk_col)

	# 3 étages de feuillage coniques stylisés (meshes et matériaux partagés)
	var tier_y: Array[float] = [2.4, 3.55, 4.5]
	for idx: int in range(3):
		var cone_inst: MeshInstance3D = MeshInstance3D.new()
		cone_inst.mesh = _shared_cone_meshes[idx]
		cone_inst.material_override = foliage_mat
		cone_inst.position = Vector3(0.0, tier_y[idx], 0.0)
		cone_inst.rotation.y = float(idx) * 0.45
		root.add_child(cone_inst)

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
