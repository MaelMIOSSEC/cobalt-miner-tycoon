class_name TreasureChest
extends StaticBody3D

## Coffre au trésor enfoui sous terre (100 % primitives procédurales).
## Se révèle quand la roche autour est creusée, s'ouvre avec [E] et offre
## un gros bonus d'argent + un lot de minerais rares adaptés à la profondeur.

signal chest_opened(summary_text: String)

@onready var visual_root: Node3D = $VisualRoot
@onready var lid_pivot: Node3D = $VisualRoot/LidPivot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var glow_light: OmniLight3D = $GlowLight

var chunk_coord: Vector3i = Vector3i.ZERO
var is_revealed: bool = false
var is_opened: bool = false

var _reveal_progress: float = 0.0
var _open_progress: float = 0.0
var _pulse_time: float = 0.0
var _sparks: Array[Dictionary] = []
var _spark_mat: StandardMaterial3D
var _spark_mesh: BoxMesh


func _ready() -> void:
	add_to_group("treasure_chest")
	_build_procedural_chest()
	visible = false
	collision_shape.disabled = true
	glow_light.visible = false
	set_process(false)


func setup(coord: Vector3i, yaw: float) -> void:
	chunk_coord = coord
	rotation.y = yaw


func reveal() -> void:
	if is_revealed:
		return
	is_revealed = true
	visible = true
	collision_shape.disabled = false
	glow_light.visible = true
	visual_root.scale = Vector3.ONE * 0.1
	_reveal_progress = 0.0
	set_process(true)


func interact_open() -> void:
	if not is_revealed or is_opened:
		return
	is_opened = true
	# Passe sur la couche décor statique (non-interactif) tout en restant solide
	collision_layer = 2
	_open_progress = 0.0
	set_process(true)

	var depth: float = maxf(0.0, -global_position.y)
	var cash_bonus: int = int(round(95.0 + depth * 9.5 + randf_range(-10.0, 40.0)))
	var bonus_ores: Array[int] = _roll_bonus_ores(depth)

	var added_counts: Dictionary = {}
	var overflow_cash: int = 0

	for ore_type: int in bonus_ores:
		var added: int = GameState.add_ore(ore_type, 1)
		if added > 0:
			added_counts[ore_type] = int(added_counts.get(ore_type, 0)) + added
		else:
			overflow_cash += OreData.get_value(ore_type)

	var total_cash: int = cash_bonus + overflow_cash
	GameState.add_money(total_cash)
	GameState.record_chest_opened()

	var parts: Array[String] = ["+$%d" % total_cash]
	for ore_type: int in added_counts.keys():
		parts.append("+%d %s" % [int(added_counts[ore_type]), OreData.get_ore_name(ore_type)])

	var summary: String = "Coffre au trésor ouvert ! " + ", ".join(parts)
	if overflow_cash > 0:
		summary += " (surplus converti en $)"

	_spawn_gold_fountain()
	chest_opened.emit(summary)


func _roll_bonus_ores(depth: float) -> Array[int]:
	var result: Array[int] = []
	var count: int = 2 if depth < 20.0 else (3 if depth < 46.0 else 4)
	for i: int in range(count):
		var r: float = randf()
		if depth >= 45.0:
			if r < 0.40:
				result.append(OreData.OreType.DIAMOND)
			else:
				result.append(OreData.OreType.COBALT)
		elif depth >= 22.0:
			if r < 0.58:
				result.append(OreData.OreType.COBALT)
			else:
				result.append(OreData.OreType.GOLD)
		else:
			if r < 0.68:
				result.append(OreData.OreType.GOLD)
			else:
				result.append(OreData.OreType.IRON)
	return result


func _build_procedural_chest() -> void:
	var mat_wood: StandardMaterial3D = StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.36, 0.20, 0.10)
	mat_wood.roughness = 0.82

	var mat_gold: StandardMaterial3D = StandardMaterial3D.new()
	mat_gold.albedo_color = Color(1.0, 0.78, 0.22)
	mat_gold.metallic = 0.90
	mat_gold.roughness = 0.22
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(0.85, 0.62, 0.12)
	mat_gold.emission_energy_multiplier = 0.45

	# Corps principal du coffre
	_add_box(visual_root, Vector3(0.84, 0.42, 0.54), Vector3(0.0, 0.21, 0.0), mat_wood)
	# Bandes dorées verticales sur le corps
	for bx: float in [-0.32, 0.32]:
		_add_box(visual_root, Vector3(0.08, 0.44, 0.57), Vector3(bx, 0.21, 0.0), mat_gold)
	# Serrure dorée avant
	_add_box(visual_root, Vector3(0.14, 0.16, 0.06), Vector3(0.0, 0.36, 0.28), mat_gold)

	# Couvercle articulé autour de LidPivot (positionné à y=0.42, z=-0.27)
	_add_box(lid_pivot, Vector3(0.86, 0.16, 0.56), Vector3(0.0, 0.08, 0.27), mat_wood)
	_add_box(lid_pivot, Vector3(0.78, 0.08, 0.42), Vector3(0.0, 0.18, 0.27), mat_wood)
	for bx: float in [-0.32, 0.32]:
		_add_box(lid_pivot, Vector3(0.09, 0.22, 0.58), Vector3(bx, 0.11, 0.27), mat_gold)

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(1.0, 0.88, 0.35)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(1.0, 0.78, 0.18)
	_spark_mat.emission_energy_multiplier = 4.2

	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.075, 0.075, 0.075)


func _add_box(parent_node: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	parent_node.add_child(inst)


func _spawn_gold_fountain() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for i: int in range(18):
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = _spark_mesh
		p.material_override = _spark_mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_node.add_child(p)
		p.global_position = global_position + Vector3(randf_range(-0.25, 0.25), 0.45, randf_range(-0.15, 0.15))
		_sparks.append({
			"node": p,
			"vel": Vector3(randf_range(-2.2, 2.2), randf_range(3.2, 6.2), randf_range(-2.2, 2.2)),
			"life": 0.0,
			"max_life": randf_range(0.55, 0.95),
		})


func _process(delta: float) -> void:
	if _reveal_progress < 1.0:
		_reveal_progress = minf(1.0, _reveal_progress + delta * 4.5)
		visual_root.scale = Vector3.ONE * lerpf(0.1, 1.0, _reveal_progress)

	if not is_opened:
		_pulse_time += delta * 3.2
		glow_light.light_energy = 1.25 + sin(_pulse_time) * 0.32
	else:
		if _open_progress < 1.0:
			_open_progress = minf(1.0, _open_progress + delta * 3.4)
			var smooth_t: float = _open_progress * _open_progress * (3.0 - 2.0 * _open_progress)
			lid_pivot.rotation.x = lerpf(0.0, deg_to_rad(-105.0), smooth_t)
			glow_light.light_energy = lerpf(2.8, 0.22, smooth_t)
		_update_sparks(delta)
		if _open_progress >= 1.0 and _sparks.is_empty():
			set_process(false)


func _update_sparks(delta: float) -> void:
	var idx: int = _sparks.size() - 1
	while idx >= 0:
		var item: Dictionary = _sparks[idx]
		var node: MeshInstance3D = item["node"]
		if not is_instance_valid(node):
			_sparks.remove_at(idx)
			idx -= 1
			continue
		var life: float = float(item["life"]) + delta
		var max_life: float = float(item["max_life"])
		item["life"] = life
		if life >= max_life:
			node.queue_free()
			_sparks.remove_at(idx)
		else:
			var vel: Vector3 = item["vel"]
			vel.y -= 11.0 * delta
			item["vel"] = vel
			node.global_position += vel * delta
			node.rotate_y(delta * 8.0)
			node.scale = Vector3.ONE * maxf(0.05, 1.0 - (life / max_life))
		idx -= 1
