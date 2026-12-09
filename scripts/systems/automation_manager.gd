class_name AutomationManager
extends Node3D

## Orchestre les foreuses verticales (max 3), les tapis roulants posés à la main,
## le transport physique/visuel des pépites de minerai et leur vente automatique
## dans la trémie de réception du comptoir.

signal automation_feedback(message: String, is_warning: bool)

const AUTOMATION_CONFIG: Script = preload("res://scripts/data/automation_config.gd")
const VERTICAL_DRILL_SCRIPT: Script = preload("res://scripts/systems/vertical_drill.gd")
const CONVEYOR_BELT_SCRIPT: Script = preload("res://scripts/systems/conveyor_belt.gd")

var _terrain_manager: TerrainManager
var _resource_spawner: ResourceSpawner
var _outpost: Node3D
var _delivery_fx_cooldown: float = 0.0

var _drills: Array[Node3D] = []
var _conveyors: Array[Node3D] = []
var _belt_items: Array[Dictionary] = [] # { "node": MeshInstance3D, "belt": Node3D, "t": float, "ore_type": int }
var _sell_sparks: Array[Dictionary] = [] # { "node": MeshInstance3D, "vel": Vector3, "life": float, "max_life": float }

var _ore_meshes: Dictionary = {} # OreType -> Mesh
var _ore_mats: Dictionary = {} # OreType -> StandardMaterial3D
var _spark_mesh: BoxMesh
var _spark_mat: StandardMaterial3D

# Regroupement doux des notifications de ventes auto (évite le spam HUD)
var _pending_sale_count: int = 0
var _pending_sale_value: int = 0
var _sale_banner_timer: float = 0.0


func setup(terrain_mgr: TerrainManager, spawner: ResourceSpawner, outpost_ref: Node3D) -> void:
	_terrain_manager = terrain_mgr
	_resource_spawner = spawner
	_outpost = outpost_ref
	_build_ore_visual_cache()


func get_drills() -> Array[Node3D]:
	return _drills


func get_conveyors() -> Array[Node3D]:
	return _conveyors


func get_drill_count() -> int:
	return _drills.size()


func get_conveyor_count() -> int:
	return _conveyors.size()


func clear_all() -> void:
	for d: Node3D in _drills:
		if is_instance_valid(d):
			d.queue_free()
	_drills.clear()
	for b: Node3D in _conveyors:
		if is_instance_valid(b):
			b.queue_free()
	_conveyors.clear()
	for item: Dictionary in _belt_items:
		var node: MeshInstance3D = item["node"] as MeshInstance3D
		if is_instance_valid(node):
			node.queue_free()
	_belt_items.clear()
	for spark: Dictionary in _sell_sparks:
		var snode: MeshInstance3D = spark["node"] as MeshInstance3D
		if is_instance_valid(snode):
			snode.queue_free()
	_sell_sparks.clear()
	_pending_sale_count = 0
	_pending_sale_value = 0
	_sale_banner_timer = 0.0


func spawn_drill(world_pos: Vector3, yaw: float) -> Node3D:
	if _drills.size() >= GameState.MAX_DRILLS:
		automation_feedback.emit("Limite atteinte : %d / %d foreuses verticales maximum !" % [_drills.size(), GameState.MAX_DRILLS], true)
		return null
	if not GameState.consume_drill_for_placement():
		automation_feedback.emit("Aucune foreuse en stock ! Achetez-en au comptoir [E].", true)
		return null

	var drill: StaticBody3D = VERTICAL_DRILL_SCRIPT.new() as StaticBody3D
	add_child(drill)
	drill.global_position = world_pos
	drill.rotation.y = yaw
	var idx: int = _drills.size()
	drill.call("setup", idx, _terrain_manager, _resource_spawner)
	_drills.append(drill)

	automation_feedback.emit(
		"Foreuse verticale #%d posée (%d / %d) ! Connectez des tapis à sa sortie bleue." % [
			idx + 1,
			_drills.size(),
			GameState.MAX_DRILLS,
		],
		false
	)
	return drill


func spawn_conveyor(conv_type: int, world_pos: Vector3, yaw: float) -> Node3D:
	if _conveyors.size() >= GameState.MAX_CONVEYORS:
		automation_feedback.emit("Limite maximale de tapis atteinte (%d)." % GameState.MAX_CONVEYORS, true)
		return null
	if not GameState.consume_conveyor_for_placement():
		automation_feedback.emit("Plus de tapis roulants en stock ! Achetez un pack au comptoir [E].", true)
		return null

	var belt: StaticBody3D = CONVEYOR_BELT_SCRIPT.new() as StaticBody3D
	belt.call("setup", conv_type)
	add_child(belt)
	belt.global_position = world_pos
	belt.rotation.y = yaw
	_conveyors.append(belt)
	return belt


func dismantle_piece(piece: Node) -> bool:
	if not is_instance_valid(piece):
		return false

	if piece.is_in_group("vertical_drill"):
		var idx: int = _drills.find(piece)
		if idx != -1:
			_drills.remove_at(idx)
		piece.queue_free()
		GameState.reclaim_placed_drill()
		# Renumérote proprement les foreuses restantes
		for i: int in range(_drills.size()):
			if is_instance_valid(_drills[i]):
				_drills[i].set("drill_index", i)
				_drills[i].call("_update_status_label")
		automation_feedback.emit("Foreuse récupérée dans votre stock (%d en stock)." % GameState.drill_inventory, false)
		return true

	if piece.is_in_group("conveyor_belt"):
		var idx: int = _conveyors.find(piece)
		if idx != -1:
			_conveyors.remove_at(idx)
		# Supprime les minerais en transit sur ce tronçon
		var i: int = _belt_items.size() - 1
		while i >= 0:
			if _belt_items[i]["belt"] == piece:
				var item_node: MeshInstance3D = _belt_items[i]["node"] as MeshInstance3D
				if is_instance_valid(item_node):
					item_node.queue_free()
				_belt_items.remove_at(i)
			i -= 1
		piece.queue_free()
		GameState.reclaim_placed_conveyor()
		automation_feedback.emit("Tapis roulant récupéré (%d en stock)." % GameState.conveyor_inventory, false)
		return true

	return false


func try_push_from_drill(drill: Node3D, ore_type: int) -> bool:
	var outlet_pos: Vector3 = drill.call("get_outlet_pos") as Vector3
	var target_belt: Node3D = _find_belt_by_inlet(outlet_pos)
	if target_belt == null:
		return false
	if not _is_belt_inlet_clear(target_belt):
		return false
	_spawn_ore_item_on_belt(target_belt, ore_type, 0.02)
	return true


func _physics_process(delta: float) -> void:
	# 1. Mise à jour des foreuses verticales
	for drill: Node3D in _drills:
		if is_instance_valid(drill):
			drill.call("step_drill", delta, self)

	# 2. Avancement fluide des minerais sur les tapis roulants
	_update_belt_items(delta)

	# 3. Particules de vente à la trémie
	_update_sparks(delta)

	if _delivery_fx_cooldown > 0.0:
		_delivery_fx_cooldown = maxf(0.0, _delivery_fx_cooldown - delta)

	# 4. Affichage groupé des gains auto
	if _pending_sale_count > 0:
		_sale_banner_timer -= delta
		if _sale_banner_timer <= 0.0:
			automation_feedback.emit(
				"Tapis roulants : +%d minerai%s vendu%s (+$%d) !" % [
					_pending_sale_count,
					"s" if _pending_sale_count > 1 else "",
					"s" if _pending_sale_count > 1 else "",
					_pending_sale_value,
				],
				false
			)
			_pending_sale_count = 0
			_pending_sale_value = 0


func _update_belt_items(delta: float) -> void:
	if _belt_items.is_empty():
		return

	var speed: float = float(AUTOMATION_CONFIG.call("get_val", "CONVEYOR_SPEED"))
	var min_spacing: float = float(AUTOMATION_CONFIG.call("get_val", "CONVEYOR_MIN_ITEM_SPACING"))
	var hopper_pos: Vector3 = _get_hopper_sell_pos()
	var sell_radius: float = float(AUTOMATION_CONFIG.call("get_val", "OUTPOST_HOPPER_SELL_RADIUS"))

	# Trie par avancement décroissant par tapis pour éviter les chevauchements
	var i: int = _belt_items.size() - 1
	while i >= 0:
		var item: Dictionary = _belt_items[i]
		var belt: Node3D = item["belt"] as Node3D
		var node: MeshInstance3D = item["node"] as MeshInstance3D
		if not is_instance_valid(belt) or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_belt_items.remove_at(i)
			i -= 1
			continue

		var path_len: float = maxf(0.5, float(belt.call("get_path_length")))
		var t: float = float(item["t"])
		var min_dt: float = min_spacing / path_len
		var max_allowed_t: float = 1.05

		# Empêche de dépasser l'item juste devant sur le même tapis
		for j: int in range(_belt_items.size()):
			if j == i:
				continue
			var other: Dictionary = _belt_items[j]
			if other["belt"] == belt:
				var other_t: float = float(other["t"])
				if other_t > t:
					max_allowed_t = minf(max_allowed_t, other_t - min_dt)

		var next_t: float = minf(max_allowed_t, t + (speed / path_len) * delta)
		if next_t >= 0.99:
			var outlet_pos: Vector3 = belt.call("get_outlet_pos") as Vector3
			# Priorité 1 : vente automatique au magasin / trémie de réception
			if _outpost != null and (
				outlet_pos.distance_to(hopper_pos) <= sell_radius
				or outlet_pos.distance_to(_outpost.global_position + Vector3(0.0, 0.8, 2.0)) <= 4.0
			):
				var ore_type: int = int(item["ore_type"])
				var val: int = OreData.get_value(ore_type)
				GameState.credit_automation_sale(ore_type, val)
				_spawn_sell_sparks(hopper_pos + Vector3(0.0, 0.35, 0.0), OreData.get_color(ore_type))
				if _delivery_fx_cooldown <= 0.0 and _outpost.has_method("trigger_delivery_fx"):
					_outpost.call("trigger_delivery_fx", val)
					_delivery_fx_cooldown = 1.8
				_pending_sale_count += 1
				_pending_sale_value += val
				if _sale_banner_timer <= 0.0:
					_sale_banner_timer = 1.8
				node.queue_free()
				_belt_items.remove_at(i)
				i -= 1
				continue

			# Priorité 2 : transfert fluide vers le tapis suivant connecté
			var next_belt: Node3D = _find_belt_by_inlet(outlet_pos, belt)
			if next_belt != null and _is_belt_inlet_clear(next_belt):
				item["belt"] = next_belt
				item["t"] = 0.02
				node.global_position = next_belt.call("sample_world_point", 0.02) as Vector3
			else:
				# Attend proprement en bout de tapis jusqu'à ce que le joueur prolonge la ligne
				item["t"] = minf(0.96, max_allowed_t)
				node.global_position = belt.call("sample_world_point", float(item["t"])) as Vector3
		else:
			item["t"] = next_t
			node.global_position = belt.call("sample_world_point", next_t) as Vector3
			node.rotate_y(delta * 0.8)

		i -= 1


func _find_belt_by_inlet(world_pos: Vector3, exclude: Node3D = null) -> Node3D:
	var best: Node3D = null
	var best_dist: float = float(AUTOMATION_CONFIG.call("get_val", "PORT_TRANSFER_RADIUS"))
	for belt: Node3D in _conveyors:
		if belt == exclude or not is_instance_valid(belt):
			continue
		var inlet: Vector3 = belt.call("get_inlet_pos") as Vector3
		var d: float = inlet.distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best = belt
	return best


func _is_belt_inlet_clear(belt: Node3D) -> bool:
	var path_len: float = maxf(0.5, float(belt.call("get_path_length")))
	var clear_t: float = float(AUTOMATION_CONFIG.call("get_val", "CONVEYOR_MIN_ITEM_SPACING")) / path_len
	for item: Dictionary in _belt_items:
		if item["belt"] == belt and float(item["t"]) < clear_t:
			return false
	return true


func _spawn_ore_item_on_belt(belt: Node3D, ore_type: int, t: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _ore_meshes.get(ore_type, _ore_meshes[OreData.OreType.IRON]) as Mesh
	mi.material_override = _ore_mats.get(ore_type, _ore_mats[OreData.OreType.IRON]) as Material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = belt.call("sample_world_point", t) as Vector3
	mi.rotation.y = randf() * TAU
	_belt_items.append({
		"node": mi,
		"belt": belt,
		"t": t,
		"ore_type": ore_type,
	})


func _get_hopper_sell_pos() -> Vector3:
	if _outpost != null and _outpost.has_method("get_hopper_intake_pos"):
		return _outpost.call("get_hopper_intake_pos") as Vector3
	if _outpost != null:
		return _outpost.global_position
	return Vector3.ZERO


func _build_ore_visual_cache() -> void:
	for ore_type: int in OreData.ALL_TYPES:
		var spec: Dictionary = OreData.get_spec(ore_type)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = spec["color"] as Color
		mat.metallic = float(spec["metallic"])
		mat.roughness = float(spec["roughness"])
		var em_energy: float = float(spec["emission_energy"])
		if em_energy > 0.1:
			mat.emission_enabled = true
			mat.emission = spec["emission"] as Color
			mat.emission_energy_multiplier = em_energy
		_ore_mats[ore_type] = mat

		if ore_type == OreData.OreType.COBALT or ore_type == OreData.OreType.DIAMOND:
			var prism: PrismMesh = PrismMesh.new()
			prism.size = Vector3(0.24, 0.28, 0.24)
			_ore_meshes[ore_type] = prism
		else:
			var rock: SphereMesh = SphereMesh.new()
			rock.radius = 0.13
			rock.height = 0.20
			rock.radial_segments = 6
			rock.rings = 3
			_ore_meshes[ore_type] = rock

	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.08, 0.08, 0.08)
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(0.45, 0.92, 1.0)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(0.25, 0.85, 1.0)
	_spark_mat.emission_energy_multiplier = 3.5


func _spawn_sell_sparks(origin: Vector3, ore_color: Color) -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = ore_color
	mat.emission_enabled = true
	mat.emission = ore_color
	mat.emission_energy_multiplier = 3.2

	for _k: int in range(6):
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = _spark_mesh
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.global_position = origin + Vector3(randf_range(-0.18, 0.18), randf_range(-0.05, 0.15), randf_range(-0.18, 0.18))
		var vel: Vector3 = Vector3(randf_range(-1.8, 1.8), randf_range(2.2, 4.2), randf_range(-1.8, 1.8))
		_sell_sparks.append({
			"node": p,
			"vel": vel,
			"life": 0.0,
			"max_life": 0.42,
		})


func _update_sparks(delta: float) -> void:
	if _sell_sparks.is_empty():
		return
	var idx: int = _sell_sparks.size() - 1
	while idx >= 0:
		var item: Dictionary = _sell_sparks[idx]
		var node: MeshInstance3D = item["node"] as MeshInstance3D
		if not is_instance_valid(node):
			_sell_sparks.remove_at(idx)
			idx -= 1
			continue
		var life: float = float(item["life"]) + delta
		var max_life: float = float(item["max_life"])
		item["life"] = life
		if life >= max_life:
			node.queue_free()
			_sell_sparks.remove_at(idx)
		else:
			var vel: Vector3 = item["vel"] as Vector3
			vel.y -= 9.5 * delta
			item["vel"] = vel
			node.global_position += vel * delta
			node.scale = Vector3.ONE * maxf(0.05, 1.0 - (life / max_life))
		idx -= 1
