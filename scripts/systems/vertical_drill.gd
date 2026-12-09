class_name VerticalDrill
extends StaticBody3D

## Foreuse verticale posable (max 3 simultanées) :
## extrait automatiquement des minerais en profondeur sous sa colonne
## et les déverse sur tout tapis roulant connecté à son port de sortie (+Z).

const AUTOMATION_CONFIG: Script = preload("res://scripts/data/automation_config.gd")
const DRILL_MESH_BUILDER: Script = preload("res://scripts/systems/vertical_drill_mesh_builder.gd")

var drill_index: int = 0
var drill_depth: float = 1.5
var _extract_timer: float = 0.8
var _output_buffer: Array[int] = [] # Array[OreType]
var _auger_pivot: Node3D
var _beacon_mat: StandardMaterial3D
var _cobalt_mat: StandardMaterial3D
var _status_label: Label3D
var _pulse_time: float = 0.0
var _is_working: bool = false
var _is_blocked: bool = false
var _total_extracted: int = 0

var _terrain_manager: TerrainManager
var _resource_spawner: ResourceSpawner


func setup(index: int, terrain_mgr: TerrainManager, spawner: ResourceSpawner) -> void:
	drill_index = index
	_terrain_manager = terrain_mgr
	_resource_spawner = spawner
	_update_status_label()


func _ready() -> void:
	add_to_group("automation_piece")
	add_to_group("vertical_drill")
	collision_layer = 6 # Couche 2 (structures) + Couche 4 (automation)
	collision_mask = 0

	var parts: Dictionary = DRILL_MESH_BUILDER.call("build_drill", self) as Dictionary
	_auger_pivot = parts["auger_pivot"] as Node3D
	_beacon_mat = parts["beacon_mat"] as StandardMaterial3D
	_cobalt_mat = parts["cobalt_mat"] as StandardMaterial3D

	# Collision simple englobant le portique pour marcher autour et viser au démontage
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.85, 3.2, 1.95)
	col.shape = shape
	col.position = Vector3(0.0, 1.6, 0.1)
	add_child(col)

	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, 3.68, 0.0)
	_status_label.font_size = 34
	_status_label.outline_size = 7
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.no_depth_test = false
	add_child(_status_label)
	_update_status_label()


func get_outlet_pos() -> Vector3:
	return to_global(Vector3(0.0, 0.62, 1.06))


func get_outlet_forward() -> Vector3:
	return (global_transform.basis.z).normalized()


func step_drill(delta: float, automation_mgr: Node) -> void:
	_pulse_time += delta

	# Essaye d'évacuer le tampon de sortie dès qu'un tapis est connecté et libre
	var pushed: bool = false
	if not _output_buffer.is_empty():
		var next_ore: int = _output_buffer[0]
		if bool(automation_mgr.call("try_push_from_drill", self, next_ore)):
			_output_buffer.pop_front()
			pushed = true

	var buffer_max: int = int(AUTOMATION_CONFIG.call("get_val", "DRILL_OUTPUT_BUFFER_MAX"))
	var has_space: bool = _output_buffer.size() < buffer_max

	if has_space:
		_is_working = true
		_is_blocked = false
		_extract_timer -= delta
		if _extract_timer <= 0.0:
			_extract_timer = float(AUTOMATION_CONFIG.call("get_val", "DRILL_EXTRACT_INTERVAL"))
			var ore_type: int = _sample_extracted_ore()
			drill_depth = minf(
				float(AUTOMATION_CONFIG.call("get_val", "DRILL_MAX_DEPTH")),
				drill_depth + float(AUTOMATION_CONFIG.call("get_val", "DRILL_DEPTH_PER_CYCLE"))
			)
			_total_extracted += 1
			if not bool(automation_mgr.call("try_push_from_drill", self, ore_type)):
				_output_buffer.append(ore_type)
			_update_status_label()
	else:
		_is_working = false
		_is_blocked = true
		if pushed:
			_update_status_label()

	# Animation foret + gyrophare
	if is_instance_valid(_auger_pivot) and _is_working:
		_auger_pivot.rotate_y(delta * 7.5)
	if _beacon_mat != null:
		if _is_blocked:
			_beacon_mat.emission = Color(1.0, 0.18, 0.05)
			_beacon_mat.emission_energy_multiplier = 2.0 + absf(sin(_pulse_time * 7.0)) * 3.5
		else:
			_beacon_mat.emission = Color(1.0, 0.42, 0.04)
			_beacon_mat.emission_energy_multiplier = 2.2 + absf(sin(_pulse_time * 3.8)) * 2.2
	if _cobalt_mat != null:
		_cobalt_mat.emission_energy_multiplier = 2.4 + sin(_pulse_time * 3.0) * 0.6

	if _is_blocked:
		_update_status_label()


func _sample_extracted_ore() -> int:
	# Si la foreuse est déjà en profondeur dans une caverne, ajoute la profondeur réelle
	var base_depth: float = drill_depth
	if _terrain_manager != null:
		var surf_y: float = _terrain_manager.get_surface_height(global_position.x, global_position.z)
		base_depth += maxf(0.0, surf_y - global_position.y)

	# Bonus : vérifie s'il existe un filon réel dans la colonne verticale sous la foreuse
	if _resource_spawner != null and _resource_spawner.has_method("get_all_ores"):
		var ores: Array = _resource_spawner.call("get_all_ores") as Array
		for item: Variant in ores:
			if item is OreNode and is_instance_valid(item):
				var ore: OreNode = item as OreNode
				if ore.is_collected:
					continue
				var horiz: float = Vector2(
					ore.global_position.x - global_position.x,
					ore.global_position.z - global_position.z
				).length()
				if horiz <= 3.6 and ore.global_position.y < global_position.y:
					if randf() < 0.35:
						return ore.ore_type

	# Table progressive réaliste selon la profondeur forée
	var roll: float = randf()
	if base_depth >= 44.0:
		if roll < 0.14:
			return OreData.OreType.DIAMOND
		elif roll < 0.56:
			return OreData.OreType.COBALT
		elif roll < 0.84:
			return OreData.OreType.GOLD
		return OreData.OreType.IRON
	elif base_depth >= 22.0:
		if roll < 0.44:
			return OreData.OreType.COBALT
		elif roll < 0.78:
			return OreData.OreType.GOLD
		return OreData.OreType.IRON
	elif base_depth >= 10.0:
		if roll < 0.18:
			return OreData.OreType.COBALT
		elif roll < 0.60:
			return OreData.OreType.GOLD
		return OreData.OreType.IRON
	else:
		if roll < 0.25:
			return OreData.OreType.GOLD
		return OreData.OreType.IRON


func _update_status_label() -> void:
	if not is_instance_valid(_status_label):
		return
	if _is_blocked:
		_status_label.text = "Foreuse #%d | %.0f m\nCONNECTEZ UN TAPIS !" % [drill_index + 1, drill_depth]
		_status_label.modulate = Color(1.0, 0.52, 0.28)
	else:
		_status_label.text = "Foreuse #%d | %.0f m | EN MARCHE\nExtrait : %d" % [drill_index + 1, drill_depth, _total_extracted]
		_status_label.modulate = Color(0.58, 0.94, 1.0)
