class_name OreNode
extends StaticBody3D

## Filon de minerai procédural enfoui dans la roche (Fer, Or, Cobalt, Diamant).
## Invisible tant qu'il est sous terre, se révèle dès qu'on creuse à proximité,
## puis s'extrait avec une animation d'aspiration vers le joueur.

signal ore_collected(ore_type: int, amount: int)

@onready var visual_root: Node3D = $VisualRoot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var glow_light: OmniLight3D = $GlowLight

var ore_type: int = OreData.OreType.IRON
var chunk_coord: Vector3i = Vector3i.ZERO
var is_revealed: bool = false
var is_collected: bool = false
var reserved_by_robot_id: int = -1
var remaining_robot_items: int = RobotConfig.ORE_VEIN_ROBOT_YIELD

var _reveal_progress: float = 0.0
var _flying: bool = false
var _fly_timer: float = 0.0
var _fly_start_pos: Vector3 = Vector3.ZERO
var _fly_target: Node3D
var _fly_target_offset: Vector3 = Vector3(0.0, 1.15, 0.0)
var _base_scale: float = 1.0


func _ready() -> void:
	add_to_group("ore_node")
	visible = false
	collision_shape.disabled = true
	glow_light.visible = false
	set_process(false)


func setup(type: int, coord: Vector3i, seed_val: int, shared_material: StandardMaterial3D) -> void:
	ore_type = type
	chunk_coord = coord
	var spec: Dictionary = OreData.get_spec(type)
	_base_scale = float(spec["scale"])

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var is_crystal: bool = (type == OreData.OreType.COBALT or type == OreData.OreType.DIAMOND)
	var shard_count: int = 5 if is_crystal else 4

	for i: int in range(shard_count):
		var shard: MeshInstance3D = MeshInstance3D.new()
		if is_crystal:
			var prism: PrismMesh = PrismMesh.new()
			var w: float = rng.randf_range(0.16, 0.28)
			var h: float = rng.randf_range(0.36, 0.62)
			prism.size = Vector3(w, h, w)
			shard.mesh = prism
		else:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(
				rng.randf_range(0.22, 0.36),
				rng.randf_range(0.20, 0.34),
				rng.randf_range(0.22, 0.36)
			)
			shard.mesh = box

		shard.material_override = shared_material
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dir: Vector3 = Vector3(
			rng.randf_range(-1.0, 1.0),
			rng.randf_range(-1.0, 1.0),
			rng.randf_range(-1.0, 1.0)
		).normalized()
		shard.position = dir * rng.randf_range(0.06, 0.22)
		shard.rotation = Vector3(
			rng.randf_range(0.0, TAU),
			rng.randf_range(0.0, TAU),
			rng.randf_range(0.0, TAU)
		)
		visual_root.add_child(shard)

	if bool(spec["has_light"]):
		glow_light.light_color = spec["light_color"] as Color
		glow_light.light_energy = 1.15 if type == OreData.OreType.COBALT else 1.35
		glow_light.omni_range = 4.2


func reveal() -> void:
	if is_revealed or is_collected:
		return
	is_revealed = true
	visible = true
	collision_shape.set_deferred("disabled", false)
	var spec: Dictionary = OreData.get_spec(ore_type)
	glow_light.visible = bool(spec["has_light"])
	visual_root.scale = Vector3.ONE * 0.1
	_reveal_progress = 0.0
	set_process(true)


func try_collect(collector: Node3D) -> String:
	if is_collected:
		return "already"

	var added: int = GameState.add_ore(ore_type, 1)
	if added <= 0:
		return "full"

	is_collected = true
	reserved_by_robot_id = -1
	remaining_robot_items = 0
	is_revealed = true
	visible = true
	collision_shape.set_deferred("disabled", true)
	collision_layer = 0
	ore_collected.emit(ore_type, added)

	_flying = true
	_fly_timer = 0.0
	_fly_start_pos = global_position
	_fly_target = collector
	_fly_target_offset = Vector3(0.0, 1.15, 0.0)
	set_process(true)
	return "collected"


func is_available_for_robot(robot_id: int) -> bool:
	if is_collected or remaining_robot_items <= 0:
		return false
	return reserved_by_robot_id == -1 or reserved_by_robot_id == robot_id


func try_reserve_for_robot(robot_id: int) -> bool:
	if not is_available_for_robot(robot_id):
		return false
	reserved_by_robot_id = robot_id
	return true


func release_reservation(robot_id: int) -> void:
	if reserved_by_robot_id == robot_id:
		reserved_by_robot_id = -1


func extract_item_for_robot(robot_id: int, robot_node: Node3D) -> int:
	if not is_available_for_robot(robot_id):
		return -1

	if not is_revealed:
		reveal()

	remaining_robot_items -= 1
	var ratio: float = clampf(float(remaining_robot_items) / float(maxi(1, RobotConfig.ORE_VEIN_ROBOT_YIELD)), 0.0, 1.0)

	if remaining_robot_items <= 0:
		is_collected = true
		reserved_by_robot_id = -1
		visible = true
		collision_shape.set_deferred("disabled", true)
		collision_layer = 0

		_flying = true
		_fly_timer = 0.0
		_fly_start_pos = global_position
		_fly_target = robot_node
		_fly_target_offset = Vector3(0.0, 1.0, 0.0)
		set_process(true)
	else:
		# Réduction visuelle progressive du filon au fur et à mesure de l'extraction
		visual_root.scale = Vector3.ONE * _base_scale * lerpf(0.45, 1.0, ratio)

	return ore_type


func get_display_name() -> String:
	return "Filon de %s ($%d)" % [OreData.get_ore_name(ore_type), OreData.get_value(ore_type)]


func _process(delta: float) -> void:
	if _flying:
		_fly_timer += delta
		var duration: float = 0.26
		var t: float = clampf(_fly_timer / duration, 0.0, 1.0)
		var smooth_t: float = t * t * (3.0 - 2.0 * t)
		var target_pos: Vector3 = _fly_start_pos + Vector3(0.0, 0.6, 0.0)
		if is_instance_valid(_fly_target):
			target_pos = _fly_target.global_position + _fly_target_offset
		global_position = _fly_start_pos.lerp(target_pos, smooth_t)
		visual_root.rotate_y(delta * 10.0)
		visual_root.scale = Vector3.ONE * _base_scale * maxf(0.08, 1.0 - smooth_t * 0.85)
		if glow_light.visible:
			glow_light.light_energy = maxf(0.0, 1.2 * (1.0 - smooth_t))
		if t >= 1.0:
			queue_free()
		return

	if _reveal_progress < 1.0:
		_reveal_progress = minf(1.0, _reveal_progress + delta * 5.0)
		var s: float = lerpf(0.1, _base_scale, _reveal_progress)
		visual_root.scale = Vector3.ONE * s
		if _reveal_progress >= 1.0:
			set_process(false)
