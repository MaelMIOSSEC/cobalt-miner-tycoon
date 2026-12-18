class_name MenuMinerAvatar
extends Node3D

## Avatar 3D du mineur présenté sur l'écran d'accueil :
## utilise directement le modèle procédural PlayerMeshBuilder de la branche evol/automatisation
## équipé de la vraie pelle procédurale (ShovelMeshBuilder).

const PLAYER_MESH_BUILDER: Script = preload("res://scripts/player/player_mesh_builder.gd")

var _avatar_holder: Node3D
var _head_pivot: Node3D
var _left_arm_pivot: Node3D
var _right_arm_pivot: Node3D
var _cobalt_light: OmniLight3D
var _idle_time: float = 0.0


func _ready() -> void:
	_build_miner()


func _process(delta: float) -> void:
	if not visible:
		return
	_idle_time += delta
	var breath: float = sin(_idle_time * 1.9)
	if is_instance_valid(_avatar_holder):
		_avatar_holder.position.y = breath * 0.012
	if is_instance_valid(_head_pivot):
		_head_pivot.rotation.y = sin(_idle_time * 0.7) * 0.09
		_head_pivot.rotation.x = sin(_idle_time * 1.1) * 0.03
	if is_instance_valid(_left_arm_pivot):
		_left_arm_pivot.rotation.z = deg_to_rad(-6.0) + breath * 0.025
	if is_instance_valid(_cobalt_light):
		_cobalt_light.light_energy = 1.45 + sin(_idle_time * 3.1) * 0.25


func get_badge_world_position() -> Vector3:
	return global_position + Vector3(0.0, -0.05, 0.0)


func _build_miner() -> void:
	# PlayerMeshBuilder fait face à -Z ; on pivote de 180° pour faire face à la caméra du menu (+Z)
	_avatar_holder = Node3D.new()
	_avatar_holder.name = "MinerEntityHolder"
	_avatar_holder.rotation.y = PI
	add_child(_avatar_holder)

	var parts: Dictionary = PLAYER_MESH_BUILDER.call("build_player", _avatar_holder) as Dictionary
	_head_pivot = parts["head"] as Node3D
	_left_arm_pivot = parts["left_arm"] as Node3D
	_right_arm_pivot = parts["right_arm"] as Node3D

	var jetpack_flames: Node3D = parts["jetpack_flames"] as Node3D
	if is_instance_valid(jetpack_flames):
		jetpack_flames.visible = false
	var cobalt_crystals: Node3D = parts["cobalt_crystals"] as Node3D
	if is_instance_valid(cobalt_crystals):
		cobalt_crystals.visible = true
		cobalt_crystals.scale = Vector3.ONE * 0.95

	# Pose détendue tenant la pelle dans la main droite
	if is_instance_valid(_right_arm_pivot):
		_right_arm_pivot.rotation.x = deg_to_rad(32.0)
	var hand_socket: Node3D = parts["right_hand_socket"] as Node3D
	if is_instance_valid(hand_socket):
		var tool_holder: Node3D = Node3D.new()
		hand_socket.add_child(tool_holder)
		var tool_parts: Dictionary = ToolModelLoader.instantiate_tool(tool_holder, 1, 1, false)
		var is_glb: bool = bool(tool_parts["is_glb"])
		var shovel: Node3D = tool_parts["root"] as Node3D
		if is_glb:
			tool_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(14.0))
			tool_holder.scale = Vector3.ONE * 0.90
		else:
			tool_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(100.0)) * Basis(Vector3.UP, PI)
			tool_holder.scale = Vector3.ONE * 0.90
			shovel.position = Vector3(0.0, -0.78, 0.0)

	# Halo bleu Cobalt subtil dans le dos du sac/jetpack
	_cobalt_light = OmniLight3D.new()
	_cobalt_light.light_color = Color(0.24, 0.74, 1.0)
	_cobalt_light.light_energy = 1.45
	_cobalt_light.omni_range = 4.2
	_cobalt_light.position = Vector3(0.0, 1.25, -0.45)
	add_child(_cobalt_light)
