class_name JetpackController
extends Node

## Contrôle la poussée verticale du jetpack en l'air, la consommation de carburant,
## la recharge automatique au comptoir et les particules procédurales de propulsion.

signal fuel_depleted

const FUEL_RECHARGE_RATE: float = 54.0

var is_active: bool = false
var is_recharging: bool = false

var _air_time: float = 0.0
var _fx_timer: float = 0.0
var _empty_warn_cooldown: float = 0.0
var _jet_particles: Array[Dictionary] = []
var _jet_mesh: SphereMesh
var _jet_mat: StandardMaterial3D


func _ready() -> void:
	_jet_mesh = SphereMesh.new()
	_jet_mesh.radius = 0.09
	_jet_mesh.height = 0.18
	_jet_mesh.radial_segments = 6
	_jet_mesh.rings = 3

	_jet_mat = StandardMaterial3D.new()
	_jet_mat.albedo_color = Color(0.45, 0.88, 1.0)
	_jet_mat.emission_enabled = true
	_jet_mat.emission = Color(0.25, 0.78, 1.0)
	_jet_mat.emission_energy_multiplier = 3.2


func update_jetpack(delta: float, player: CharacterBody3D, can_control: bool) -> bool:
	_update_particles(delta)
	if _empty_warn_cooldown > 0.0:
		_empty_warn_cooldown -= delta

	if player.is_on_floor():
		_air_time = 0.0
		is_active = false
		return false

	_air_time += delta
	var wants_thrust: bool = (
		can_control
		and Input.is_action_pressed("jump")
		and (_air_time >= 0.20 or player.velocity.y < 1.5)
	)

	if not wants_thrust:
		is_active = false
		return false

	var burn: float = GameState.get_jetpack_burn_rate() * delta
	if GameState.fuel <= 0.0:
		is_active = false
		if _empty_warn_cooldown <= 0.0:
			fuel_depleted.emit()
			_empty_warn_cooldown = 1.6
		return false

	GameState.consume_fuel(burn)
	var thrust: float = GameState.get_jetpack_thrust()
	var max_rise: float = GameState.get_jetpack_max_rise_speed()
	player.velocity.y = minf(max_rise, player.velocity.y + thrust * delta)

	is_active = true
	_fx_timer -= delta
	if _fx_timer <= 0.0:
		_fx_timer = 0.045
		_spawn_thruster_puff(player)

	return true


func update_recharge(delta: float, in_recharge_zone: bool) -> bool:
	if not in_recharge_zone:
		is_recharging = false
		return false
	is_recharging = GameState.recharge_fuel(FUEL_RECHARGE_RATE * delta)
	return is_recharging


func _spawn_thruster_puff(player: CharacterBody3D) -> void:
	var world_root: Node = player.get_parent()
	if world_root == null:
		return

	var puff: MeshInstance3D = MeshInstance3D.new()
	puff.mesh = _jet_mesh
	puff.material_override = _jet_mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(puff)

	var back_offset: Vector3 = player.global_transform.basis.z * 0.35 + Vector3(randf_range(-0.14, 0.14), 0.35, randf_range(-0.14, 0.14))
	puff.global_position = player.global_position + back_offset
	_jet_particles.append({
		"node": puff,
		"vel": Vector3(randf_range(-0.6, 0.6), -3.8, randf_range(-0.6, 0.6)),
		"life": 0.0,
		"max_life": 0.24,
	})


func _update_particles(delta: float) -> void:
	if _jet_particles.is_empty():
		return
	var idx: int = _jet_particles.size() - 1
	while idx >= 0:
		var item: Dictionary = _jet_particles[idx]
		var node: MeshInstance3D = item["node"]
		if not is_instance_valid(node):
			_jet_particles.remove_at(idx)
			idx -= 1
			continue

		var life: float = float(item["life"]) + delta
		var max_life: float = float(item["max_life"])
		item["life"] = life
		if life >= max_life:
			node.queue_free()
			_jet_particles.remove_at(idx)
		else:
			var vel: Vector3 = item["vel"]
			node.global_position += vel * delta
			var ratio: float = 1.0 - (life / max_life)
			node.scale = Vector3.ONE * maxf(0.05, ratio * 1.15)
		idx -= 1
