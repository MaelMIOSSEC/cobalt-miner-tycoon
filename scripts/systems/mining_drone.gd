class_name MiningDrone
extends Node3D

## Drone mineur autonome : suit le joueur en surface et dans les galeries,
## évite les parois via le champ SDF, scanne et mine les filons/parois proches
## avec un faisceau visible, et envoie ses gains au sac ou à la réserve du comptoir.

signal drone_harvested(message: String)

enum DroneState {
	FOLLOW = 0,
	MINE_ORE = 1,
	MINE_WALL = 2,
}

@onready var body_pivot: Node3D = $BodyPivot
@onready var halo_light: OmniLight3D = $HaloLight

var drone_index: int = 0
var _terrain: TerrainManager
var _spawner: ResourceSpawner
var _player: Node3D

var _state: int = DroneState.FOLLOW
var _target_ore: OreNode = null
var _wall_target_pos: Vector3 = Vector3.ZERO
var _ring_node: Node3D
var _beam_pivot: Node3D

var _time: float = 0.0
var _scan_timer: float = 0.25
var _mine_timer: float = 0.0
var _wall_pulses_left: int = 0
var _velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	_time = randf_range(0.0, TAU)
	_build_drone_mesh()
	_setup_mining_beam()


func setup(index: int, terrain: TerrainManager, spawner: ResourceSpawner, player: Node3D) -> void:
	drone_index = index
	_terrain = terrain
	_spawner = spawner
	_player = player
	_scan_timer = 0.2 + float(index) * 0.15


func _process(delta: float) -> void:
	if _player == null or _terrain == null:
		return

	_time += delta
	if is_instance_valid(_ring_node):
		_ring_node.rotate_y(delta * 4.5)

	# Téléportation de sécurité si le joueur s'éloigne trop (ex. rappel surface / jetpack)
	var player_anchor: Vector3 = _player.global_position + Vector3(0.0, 1.9, 0.0)
	if global_position.distance_to(player_anchor) > 19.0:
		global_position = player_anchor + Vector3(cos(float(drone_index) * 1.4) * 1.6, 0.5, sin(float(drone_index) * 1.4) * 1.6)
		_velocity = Vector3.ZERO
		_clear_targets()

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.45
		_select_target()

	match _state:
		DroneState.MINE_ORE:
			_process_mine_ore(delta)
		DroneState.MINE_WALL:
			_process_mine_wall(delta)
		_:
			_process_follow(delta, player_anchor)

	# Orientation fluide du fuselage vers la cible ou la direction de vol
	var look_target: Vector3 = Vector3.ZERO
	var has_look: bool = false
	if _state == DroneState.MINE_ORE and is_instance_valid(_target_ore):
		look_target = _target_ore.global_position
		has_look = true
	elif _state == DroneState.MINE_WALL:
		look_target = _wall_target_pos
		has_look = true
	elif _velocity.length_squared() > 0.08:
		look_target = global_position + _velocity
		has_look = true

	if has_look:
		var flat_dir: Vector3 = look_target - global_position
		if flat_dir.length_squared() > 0.01:
			var target_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
			body_pivot.rotation.y = lerp_angle(body_pivot.rotation.y, target_yaw, clampf(delta * 7.5, 0.0, 1.0))

	body_pivot.position.y = sin(_time * 3.4) * 0.09


func _select_target() -> void:
	# 1. Priorité aux filons de minerais exposés proches
	if _spawner != null:
		var best_ore: OreNode = _spawner.find_nearest_exposed_ore(global_position, 11.5)
		if best_ore != null and is_instance_valid(best_ore) and not best_ore.is_collected:
			if _target_ore != best_ore:
				_target_ore = best_ore
				_mine_timer = 0.0
			_state = DroneState.MINE_ORE
			return

	# 2. Sinon, si le joueur est sous terre (ou creuse), cherche une paroi minable à proximité
	var surface_y: float = _terrain.get_surface_height(_player.global_position.x, _player.global_position.z)
	var player_depth: float = surface_y - _player.global_position.y
	if player_depth >= 2.0:
		if _state == DroneState.MINE_WALL and _wall_pulses_left > 0:
			return
		var wall_pt: Variant = _find_diggable_wall_near_player()
		if wall_pt != null:
			_wall_target_pos = wall_pt as Vector3
			_wall_pulses_left = 3
			_mine_timer = 0.0
			_state = DroneState.MINE_WALL
			return

	_clear_targets()


func _find_diggable_wall_near_player() -> Variant:
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	var tool_tier: int = GameState.tool_tier
	for attempt: int in range(10):
		var angle: float = randf_range(0.0, TAU)
		var dir: Vector3 = Vector3(cos(angle), randf_range(-0.55, 0.25), sin(angle)).normalized()
		for step_i: int in range(2, 9):
			var dist: float = float(step_i) * 0.85
			var sample: Vector3 = origin + dir * dist
			if _terrain.get_density_at(sample) < -0.1:
				var hardness: int = _terrain.get_hardness_at(sample)
				if hardness <= tool_tier:
					return sample
				break
	return null


func _process_follow(delta: float, player_anchor: Vector3) -> void:
	_set_beam_active(false, Vector3.ZERO)
	var angle: float = _time * 0.6 + float(drone_index) * (TAU / maxf(1.0, float(GameState.drone_count)))
	var radius: float = 2.1 + float(drone_index % 3) * 0.45
	var desired: Vector3 = player_anchor + Vector3(
		cos(angle) * radius,
		0.45 + float(drone_index % 2) * 0.4,
		sin(angle) * radius
	)
	_steer_towards(desired, delta, 5.8)


func _process_mine_ore(delta: float) -> void:
	if not is_instance_valid(_target_ore) or _target_ore.is_collected:
		_clear_targets()
		return

	var ore_pos: Vector3 = _target_ore.global_position
	var to_drone: Vector3 = global_position - ore_pos
	var dist: float = to_drone.length()
	var standoff_dir: Vector3 = (to_drone / dist) if dist > 0.05 else Vector3.UP
	var desired: Vector3 = ore_pos + standoff_dir * 2.1 + Vector3(0.0, 0.4, 0.0)
	_steer_towards(desired, delta, 6.4)

	if dist <= 5.5:
		_set_beam_active(true, ore_pos)
		_mine_timer += delta
		if _mine_timer >= 0.95:
			var ore_name: String = OreData.get_ore_name(_target_ore.ore_type)
			var val: int = OreData.get_value(_target_ore.ore_type)
			var dest: String = _target_ore.try_collect_by_drone(self)
			if dest == "bag":
				drone_harvested.emit("Drone : +1 %s dans votre sac (+$%d)" % [ore_name, val])
			elif dest == "reserve" or dest == "mixed":
				drone_harvested.emit("Drone : +1 %s envoyé en réserve (+$%d)" % [ore_name, val])
			_clear_targets()
	else:
		_set_beam_active(false, Vector3.ZERO)


func _process_mine_wall(delta: float) -> void:
	var dist: float = global_position.distance_to(_wall_target_pos)
	if dist > 14.0 or _wall_pulses_left <= 0:
		_clear_targets()
		return

	var to_drone: Vector3 = (global_position - _wall_target_pos).normalized()
	if to_drone.length_squared() < 0.01:
		to_drone = Vector3.UP
	var desired: Vector3 = _wall_target_pos + to_drone * 2.6
	_steer_towards(desired, delta, 5.6)

	if dist <= 6.2:
		_set_beam_active(true, _wall_target_pos)
		_mine_timer += delta
		if _mine_timer >= 0.55:
			_mine_timer = 0.0
			_wall_pulses_left -= 1
			var res: Dictionary = _terrain.dig_sphere(_wall_target_pos, 1.05, 1.85, GameState.tool_tier)
			if bool(res["modified"]):
				var depth: float = maxf(0.0, -_wall_target_pos.y)
				var dust_cash: int = maxi(3, int(round(3.0 + depth * 0.16)))
				GameState.add_drone_reserve_cash(dust_cash)
			else:
				_wall_pulses_left = 0
	else:
		_set_beam_active(false, Vector3.ZERO)


func _steer_towards(desired_pos: Vector3, delta: float, max_speed: float) -> void:
	var to_target: Vector3 = desired_pos - global_position
	var desired_vel: Vector3 = to_target * 2.4
	if desired_vel.length() > max_speed:
		desired_vel = desired_vel.normalized() * max_speed

	# Répulsion douce hors de la roche (gradient SDF local)
	var avoid: Vector3 = _compute_sdf_avoidance(global_position)
	desired_vel += avoid * 5.2

	_velocity = _velocity.lerp(desired_vel, clampf(delta * 6.0, 0.0, 1.0))
	var next_pos: Vector3 = global_position + _velocity * delta
	if _terrain.get_density_at(next_pos) < 0.12:
		var push: Vector3 = _compute_sdf_avoidance(next_pos)
		next_pos += push * 0.35
	global_position = next_pos


func _compute_sdf_avoidance(pos: Vector3) -> Vector3:
	var d_here: float = _terrain.get_density_at(pos)
	if d_here > 0.65:
		return Vector3.ZERO
	var step: float = 0.65
	var gx: float = _terrain.get_density_at(pos + Vector3(step, 0.0, 0.0)) - _terrain.get_density_at(pos - Vector3(step, 0.0, 0.0))
	var gy: float = _terrain.get_density_at(pos + Vector3(0.0, step, 0.0)) - _terrain.get_density_at(pos - Vector3(0.0, step, 0.0))
	var gz: float = _terrain.get_density_at(pos + Vector3(0.0, 0.0, step)) - _terrain.get_density_at(pos - Vector3(0.0, 0.0, step))
	var grad: Vector3 = Vector3(gx, gy, gz)
	if grad.length_squared() < 0.0001:
		return Vector3.UP * 0.5
	var weight: float = clampf((0.65 - d_here) / 0.85, 0.0, 1.4)
	return grad.normalized() * weight


func _clear_targets() -> void:
	_state = DroneState.FOLLOW
	_target_ore = null
	_wall_pulses_left = 0
	_mine_timer = 0.0
	_set_beam_active(false, Vector3.ZERO)


func _set_beam_active(active: bool, target_pos: Vector3) -> void:
	_beam_pivot.visible = active
	if not active:
		return
	var start_pos: Vector3 = global_position + Vector3(0.0, body_pivot.position.y, 0.0)
	var dist: float = start_pos.distance_to(target_pos)
	if dist < 0.1:
		_beam_pivot.visible = false
		return
	var dir: Vector3 = (target_pos - start_pos) / dist
	var safe_up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	_beam_pivot.look_at_from_position(start_pos, target_pos, safe_up)
	var pulse: float = 0.85 + sin(_time * 32.0) * 0.25
	_beam_pivot.scale = Vector3(pulse, pulse, dist)


func _build_drone_mesh() -> void:
	var mat_hull: StandardMaterial3D = StandardMaterial3D.new()
	mat_hull.albedo_color = Color(0.26, 0.30, 0.38)
	mat_hull.metallic = 0.82
	mat_hull.roughness = 0.28

	var mat_trim: StandardMaterial3D = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.74, 0.79, 0.86)
	mat_trim.metallic = 0.88
	mat_trim.roughness = 0.22

	var mat_glow: StandardMaterial3D = StandardMaterial3D.new()
	mat_glow.albedo_color = Color(0.32, 0.88, 1.0)
	mat_glow.emission_enabled = true
	mat_glow.emission = Color(0.18, 0.72, 1.0)
	mat_glow.emission_energy_multiplier = 3.6

	# Sphère centrale du drone
	var core: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.42
	sph.radial_segments = 12
	sph.rings = 6
	core.mesh = sph
	core.material_override = mat_hull
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_pivot.add_child(core)

	# Visière / lentille laser avant (-Z)
	var lens: MeshInstance3D = MeshInstance3D.new()
	var lcyl: CylinderMesh = CylinderMesh.new()
	lcyl.top_radius = 0.07
	lcyl.bottom_radius = 0.09
	lcyl.height = 0.14
	lens.mesh = lcyl
	lens.material_override = mat_glow
	lens.position = Vector3(0.0, 0.0, -0.22)
	lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_pivot.add_child(lens)

	# 2 propulseurs latéraux
	for sx: float in [-0.30, 0.30]:
		var pod: MeshInstance3D = MeshInstance3D.new()
		var pbox: BoxMesh = BoxMesh.new()
		pbox.size = Vector3(0.10, 0.12, 0.24)
		pod.mesh = pbox
		pod.material_override = mat_trim
		pod.position = Vector3(sx, 0.02, 0.02)
		pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body_pivot.add_child(pod)

	# Anneau de propulsion rotatif bleu Cobalt
	_ring_node = Node3D.new()
	body_pivot.add_child(_ring_node)
	var ring_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.31
	torus.outer_radius = 0.36
	ring_mesh_inst.mesh = torus
	ring_mesh_inst.material_override = mat_glow
	ring_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_node.add_child(ring_mesh_inst)


func _setup_mining_beam() -> void:
	_beam_pivot = Node3D.new()
	_beam_pivot.name = "DroneBeamPivot"
	_beam_pivot.top_level = true
	_beam_pivot.visible = false
	add_child(_beam_pivot)

	var mat_beam: StandardMaterial3D = StandardMaterial3D.new()
	mat_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_beam.albedo_color = Color(0.45, 0.92, 1.0)
	mat_beam.emission_enabled = true
	mat_beam.emission = Color(0.20, 0.80, 1.0)
	mat_beam.emission_energy_multiplier = 4.6

	var beam: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.022
	cyl.height = 1.0
	cyl.radial_segments = 6
	beam.mesh = cyl
	beam.material_override = mat_beam
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	beam.position = Vector3(0.0, 0.0, -0.5)
	_beam_pivot.add_child(beam)
