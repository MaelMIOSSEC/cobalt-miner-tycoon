class_name SurfaceForest
extends Node3D

## Génère une forêt procédurale d'arbres stylisés (primitives) en surface
## et fait tomber / disparaître tout arbre dont le sol est creusé.

var _terrain: TerrainManager
var _trees: Array[Dictionary] = []
var _falling_trees: Array[Dictionary] = []

var _trunk_material: StandardMaterial3D
var _foliage_materials: Array[StandardMaterial3D] = []
var _rock_material: StandardMaterial3D


func build_forest(terrain: TerrainManager) -> void:
	_terrain = terrain
	_setup_materials()
	_spawn_trees()
	_spawn_decorative_boulders()

	if not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func _setup_materials() -> void:
	_trunk_material = StandardMaterial3D.new()
	_trunk_material.albedo_color = Color(0.35, 0.22, 0.13)
	_trunk_material.roughness = 0.92

	var foliage_colors: Array[Color] = [
		Color(0.14, 0.42, 0.18),
		Color(0.18, 0.48, 0.20),
		Color(0.11, 0.36, 0.16),
	]
	for col: Color in foliage_colors:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.85
		_foliage_materials.append(mat)

	_rock_material = StandardMaterial3D.new()
	_rock_material.albedo_color = Color(0.48, 0.48, 0.46)
	_rock_material.roughness = 0.9


func _spawn_trees() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GameConfig.WORLD_SEED + 777

	var placed_positions: Array[Vector2] = []
	var attempts: int = 0
	var max_attempts: int = GameConfig.FOREST_TREE_COUNT * 14
	var limit: float = GameConfig.PLAYABLE_HALF_EXTENT - 2.0

	while placed_positions.size() < GameConfig.FOREST_TREE_COUNT and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)

		# Évite la zone de l'avant-poste
		var outpost_xz: Vector2 = Vector2(GameConfig.OUTPOST_POSITION.x, GameConfig.OUTPOST_POSITION.z)
		if pos_xz.distance_to(outpost_xz) < GameConfig.OUTPOST_FLAT_RADIUS + 1.8:
			continue

		# Évite la clairière centrale de départ (zone de minage accueillante)
		if pos_xz.distance_to(GameConfig.PLAYER_SPAWN_XZ) < GameConfig.FOREST_CLEAR_SPAWN_RADIUS:
			continue

		# Évite le couloir entre spawn et comptoir
		if absf(x) < 3.5 and z > GameConfig.OUTPOST_POSITION.z and z < GameConfig.PLAYER_SPAWN_XZ.y + 1.5:
			continue

		# Espacement minimal entre arbres
		var too_close: bool = false
		for existing: Vector2 in placed_positions:
			if existing.distance_to(pos_xz) < 3.4:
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
	var limit: float = GameConfig.PLAYABLE_HALF_EXTENT - 2.5

	for i: int in range(14):
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		var pos_xz: Vector2 = Vector2(x, z)
		var outpost_xz: Vector2 = Vector2(GameConfig.OUTPOST_POSITION.x, GameConfig.OUTPOST_POSITION.z)
		if pos_xz.distance_to(outpost_xz) < GameConfig.OUTPOST_FLAT_RADIUS + 1.0:
			continue
		if pos_xz.distance_to(GameConfig.PLAYER_SPAWN_XZ) < 4.5:
			continue

		var ground_y: float = _terrain.get_surface_height(x, z)
		var rock: MeshInstance3D = MeshInstance3D.new()
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radial_segments = 7
		mesh.rings = 4
		mesh.radius = rng.randf_range(0.35, 0.75)
		mesh.height = mesh.radius * rng.randf_range(1.1, 1.5)
		rock.mesh = mesh
		rock.material_override = _rock_material
		rock.position = Vector3(x, ground_y - mesh.radius * 0.35, z)
		rock.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))
		add_child(rock)

		_trees.append({
			"node": rock,
			"base_pos": Vector3(x, ground_y - 0.35, z),
			"falling": false,
		})


func _create_pine_tree(scale_factor: float, foliage_mat: StandardMaterial3D, yaw: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.rotation.y = yaw

	# Tronc (StaticBody3D pour collision simple)
	var trunk_body: StaticBody3D = StaticBody3D.new()
	trunk_body.name = "TrunkBody"
	trunk_body.collision_layer = 2
	trunk_body.collision_mask = 0
	root.add_child(trunk_body)

	var trunk_height: float = 2.6 * scale_factor
	var trunk_radius: float = 0.24 * scale_factor

	var trunk_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var trunk_mesh: CylinderMesh = CylinderMesh.new()
	trunk_mesh.top_radius = trunk_radius * 0.65
	trunk_mesh.bottom_radius = trunk_radius
	trunk_mesh.height = trunk_height
	trunk_mesh.radial_segments = 8
	trunk_mesh_inst.mesh = trunk_mesh
	trunk_mesh_inst.material_override = _trunk_material
	trunk_mesh_inst.position = Vector3(0.0, trunk_height * 0.5, 0.0)
	trunk_body.add_child(trunk_mesh_inst)

	var trunk_col: CollisionShape3D = CollisionShape3D.new()
	var col_shape: CylinderShape3D = CylinderShape3D.new()
	col_shape.radius = trunk_radius
	col_shape.height = trunk_height
	trunk_col.shape = col_shape
	trunk_col.position = Vector3(0.0, trunk_height * 0.5, 0.0)
	trunk_body.add_child(trunk_col)

	# 3 étages de feuillage coniques stylisés
	var tier_heights: Array[float] = [2.2, 1.9, 1.5]
	var tier_radii: Array[float] = [1.55, 1.22, 0.85]
	var tier_y: Array[float] = [2.4, 3.55, 4.5]

	for idx: int in range(3):
		var cone_inst: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = tier_radii[idx] * scale_factor
		cone.height = tier_heights[idx] * scale_factor
		cone.radial_segments = 7
		cone_inst.mesh = cone
		cone_inst.material_override = foliage_mat
		cone_inst.position = Vector3(0.0, tier_y[idx] * scale_factor, 0.0)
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
