class_name MiningRobot
extends Node3D

## Robot mineur humanoïde autonome piloté par IA (machine à états à 6 états) :
## SEARCHING -> MOVING_TO_ORE -> MINING -> TELEPORTING_TO_SELL -> SELLING -> IDLE.
## Stockage interne indépendant de 50 items, réservation de filon anti-conflit,
## détection de blocage, téléportation avec VFX procéduraux vers le magasin et vente directe.

signal robot_sold_cargo(robot_id: int, items_sold: int, total_value: int)
signal robot_state_changed(robot_id: int, new_state: int)

enum State {
	SEARCHING = 0,
	MOVING_TO_ORE = 1,
	MINING = 2,
	TELEPORTING_TO_SELL = 3,
	SELLING = 4,
	IDLE = 5,
}

@onready var body_pivot: Node3D = $BodyPivot
@onready var status_label: Label3D = $StatusLabel
@onready var halo_light: OmniLight3D = $HaloLight

var robot_id: int = 0
var current_state: int = State.SEARCHING

var _terrain: TerrainManager
var _spawner: ResourceSpawner
var _outpost: Node3D
var _vfx_container: Node

var _visual_root: Node3D
var _right_arm_pivot: Node3D
var _jetpack_flames: Node3D
var _mining_beam_pivot: Node3D

# Stockage interne indépendant (capacité RobotConfig.STORAGE_CAPACITY = 50)
var _inventory: Dictionary = {} # OreType -> int
var _stored_count: int = 0

# Cible & navigation
var _target_ore: OreNode = null
var _velocity: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _mine_timer: float = 0.0
var _tunnel_dig_timer: float = 0.0
var _idle_timer: float = 0.0
var _sell_timer: float = 0.0

# Téléportation (0 = charge départ, 1 = matérialisation arrivée)
var _tp_phase: int = 0
var _tp_timer: float = 0.0
var _tp_arrival_pos: Vector3 = Vector3.ZERO

# Anti-blocage & liste d'exclusion temporaire (instance_id -> expiration_time)
var _travel_elapsed: float = 0.0
var _stuck_timer: float = 0.0
var _best_dist_to_target: float = INF
var _blacklisted_ores: Dictionary = {}

# Animation pioche & jetpack
var _swing_phase: float = 0.0
var _is_airborne_thrust: bool = false
var _is_tunneling: bool = false


func _ready() -> void:
	_time = randf_range(0.0, TAU)
	_reset_inventory()
	var parts: Dictionary = MiningRobotMeshBuilder.build_robot(body_pivot)
	_visual_root = parts["root"] as Node3D
	_right_arm_pivot = parts["right_arm"] as Node3D
	_jetpack_flames = parts["jetpack_flames"] as Node3D
	_setup_mining_beam()
	_refresh_status_label()


func _exit_tree() -> void:
	_release_target()


func setup(
	id: int,
	terrain: TerrainManager,
	spawner: ResourceSpawner,
	outpost_node: Node3D,
	vfx_parent: Node
) -> void:
	robot_id = id
	_terrain = terrain
	_spawner = spawner
	_outpost = outpost_node
	_vfx_container = vfx_parent
	_enter_state(State.SEARCHING)


func get_stored_count() -> int:
	return _stored_count


func get_storage_capacity() -> int:
	return RobotConfig.STORAGE_CAPACITY


func get_state_display_name(state_id: int = -1) -> String:
	var s: int = current_state if state_id < 0 else state_id
	match s:
		State.SEARCHING:
			return "Recherche"
		State.MOVING_TO_ORE:
			return "Creusage" if _is_tunneling else "Trajet"
		State.MINING:
			return "Minage"
		State.TELEPORTING_TO_SELL:
			return "Téléportation"
		State.SELLING:
			return "Vente"
		_:
			return "Attente"


func _physics_process(delta: float) -> void:
	if _terrain == null or _spawner == null:
		return

	_time += delta
	_prune_blacklist()

	match current_state:
		State.SEARCHING:
			_process_searching()
		State.MOVING_TO_ORE:
			_process_moving_to_ore(delta)
		State.MINING:
			_process_mining(delta)
		State.TELEPORTING_TO_SELL:
			_process_teleporting(delta)
		State.SELLING:
			_process_selling(delta)
		State.IDLE:
			_process_idle(delta)

	_update_visual_animations(delta)


# ==============================================================================
# TRANSITIONS D'ÉTAT (FSM)
# ==============================================================================

func _enter_state(next_state: int) -> void:
	current_state = next_state
	_set_mining_beam(false, Vector3.ZERO)
	_is_airborne_thrust = false
	_is_tunneling = false

	match next_state:
		State.SEARCHING:
			_mine_timer = 0.0
		State.MOVING_TO_ORE:
			_travel_elapsed = 0.0
			_stuck_timer = 0.0
			_tunnel_dig_timer = 0.0
			_best_dist_to_target = INF
			if is_instance_valid(_target_ore):
				_best_dist_to_target = global_position.distance_to(_target_ore.global_position)
		State.MINING:
			_velocity = Vector3.ZERO
			_mine_timer = 0.0
		State.TELEPORTING_TO_SELL:
			_release_target()
			_velocity = Vector3.ZERO
			_tp_phase = 0
			_tp_timer = 0.0
			_tp_arrival_pos = _compute_shop_arrival_position()
			_spawn_teleport_vfx(global_position, false)
		State.SELLING:
			_velocity = Vector3.ZERO
			_sell_timer = 0.0
			if is_instance_valid(_visual_root):
				_visual_root.scale = Vector3.ONE * MiningRobotMeshBuilder.ROBOT_SCALE
			_face_shop_counter()
		State.IDLE:
			_release_target()
			_velocity = Vector3.ZERO
			_idle_timer = RobotConfig.IDLE_RETRY_INTERVAL

	_refresh_status_label()
	robot_state_changed.emit(robot_id, current_state)


# ==============================================================================
# 1. SEARCHING : Localise et réserve le minerai disponible le plus proche
# ==============================================================================

func _process_searching() -> void:
	if _stored_count >= RobotConfig.STORAGE_CAPACITY:
		_enter_state(State.TELEPORTING_TO_SELL)
		return

	_release_target()

	# Le robot peut forer au moins la roche calcaire (dureté 2) ou suivre le palier joueur
	var robot_hardness: int = maxi(2, GameState.tool_tier)
	var candidate: OreNode = _spawner.find_nearest_available_ore(
		global_position,
		robot_id,
		robot_hardness,
		_blacklisted_ores
	)

	if candidate != null and candidate.try_reserve_for_robot(robot_id):
		_target_ore = candidate
		_enter_state(State.MOVING_TO_ORE)
		return

	# Aucun minerai accessible : vend le stock existant s'il transporte au moins 1 item
	if _stored_count > 0:
		_enter_state(State.TELEPORTING_TO_SELL)
	else:
		_enter_state(State.IDLE)


# ==============================================================================
# 2. MOVING_TO_ORE : Déplacement autonome (jetpack + évitement SDF + percement)
# ==============================================================================

func _process_moving_to_ore(delta: float) -> void:
	if not _is_target_still_valid():
		_release_target()
		_enter_state(State.SEARCHING)
		return

	var ore_pos: Vector3 = _target_ore.global_position
	var anchor_pos: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
	var dist: float = anchor_pos.distance_to(ore_pos)

	if dist <= RobotConfig.APPROACH_DISTANCE:
		_enter_state(State.MINING)
		return

	# Détection de blocage de trajet (timeout global ou absence de rapprochement)
	_travel_elapsed += delta
	if dist < _best_dist_to_target - RobotConfig.STUCK_MIN_PROGRESS:
		_best_dist_to_target = dist
		_stuck_timer = 0.0
	else:
		_stuck_timer += delta

	if _stuck_timer >= RobotConfig.MOVE_STUCK_TIMEOUT or _travel_elapsed >= RobotConfig.MOVE_MAX_TRAVEL_TIME:
		_blacklist_target(_target_ore)
		_release_target()
		_enter_state(State.SEARCHING)
		return

	_is_airborne_thrust = true

	# 1. Quitte d'abord le plateau protégé de l'avant-poste en surface avant de plonger sous terre
	var move_goal: Vector3 = ore_pos + Vector3(0.0, -0.55, 0.0)
	if _is_near_outpost_protected(global_position) and ore_pos.y < global_position.y - 0.5:
		var out_xz: Vector2 = Vector2(ore_pos.x - GameConfig.CHUTE_FORECOURT_CENTER.x, ore_pos.z - GameConfig.CHUTE_FORECOURT_CENTER.z)
		if out_xz.length_squared() < 0.01:
			out_xz = Vector2(0.0, 1.0)
		var exit_xz: Vector2 = Vector2(GameConfig.CHUTE_FORECOURT_CENTER.x, GameConfig.CHUTE_FORECOURT_CENTER.z) + out_xz.normalized() * (GameConfig.CHUTE_PROTECTED_RADIUS + 2.2)
		var exit_y: float = _terrain.get_surface_height(exit_xz.x, exit_xz.y) + 0.55
		move_goal = Vector3(exit_xz.x, exit_y, exit_xz.y)

	var goal_anchor: Vector3 = move_goal + Vector3(0.0, 0.75, 0.0)
	var to_goal: Vector3 = goal_anchor - anchor_pos
	var dir_to_goal: Vector3 = to_goal.normalized() if to_goal.length_squared() > 0.001 else Vector3.DOWN

	# 2. Vérifie s'il y a de la terre/roche solide autour ou devant le robot : si oui, on s'arrête et on CREUSE !
	var probe_near: Vector3 = anchor_pos + dir_to_goal * minf(0.85, dist)
	var probe_ahead: Vector3 = anchor_pos + dir_to_goal * minf(1.45, dist)
	var d_body: float = _terrain.get_density_at(anchor_pos)
	var d_near: float = _terrain.get_density_at(probe_near)
	var d_ahead: float = _terrain.get_density_at(probe_ahead)
	var rock_blocking: bool = (d_body < 0.02) or (d_near < 0.05) or (d_ahead < -0.02)

	if rock_blocking:
		if not _is_tunneling:
			_is_tunneling = true
			_refresh_status_label()
		# S'arrête face à la paroi (ne traverse JAMAIS la roche) et pioche pour ouvrir la galerie
		_velocity = _velocity.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		var dig_point: Vector3 = anchor_pos if d_body < 0.02 else (probe_near if d_near < 0.05 else probe_ahead)
		_face_point(dig_point, delta)
		_set_mining_beam(true, dig_point)
		_swing_phase += delta * 8.8

		_tunnel_dig_timer -= delta
		if _tunnel_dig_timer <= 0.0:
			_tunnel_dig_timer = RobotConfig.TUNNEL_DIG_INTERVAL
			var dig_tier: int = maxi(2, GameState.tool_tier)
			var res: Dictionary = _terrain.dig_sphere(
				dig_point,
				RobotConfig.TUNNEL_DIG_RADIUS,
				RobotConfig.TUNNEL_DIG_STRENGTH,
				dig_tier,
				true
			)
			if bool(res["modified"]):
				# Creusage actif : le robot progresse en ouvrant sa galerie
				_stuck_timer = 0.0
			elif bool(res["blocked"]):
				# Zone protégée ou strate trop dure : abandonne ce filon
				_blacklist_target(_target_ore)
				_release_target()
				_enter_state(State.SEARCHING)
				return
	else:
		if _is_tunneling:
			_is_tunneling = false
			_refresh_status_label()
		_set_mining_beam(false, Vector3.ZERO)
		_steer_towards(move_goal, delta)
		_face_point(goal_anchor, delta)


# ==============================================================================
# 3. MINING : Récolte jusqu'à épuisement du filon ou remplissage (50/50)
# ==============================================================================

func _process_mining(delta: float) -> void:
	if _stored_count >= RobotConfig.STORAGE_CAPACITY:
		_enter_state(State.TELEPORTING_TO_SELL)
		return

	if not _is_target_still_valid():
		_release_target()
		_enter_state(State.SEARCHING)
		return

	var ore_pos: Vector3 = _target_ore.global_position
	var anchor_pos: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
	if anchor_pos.distance_to(ore_pos) > RobotConfig.APPROACH_DISTANCE + 1.1:
		_enter_state(State.MOVING_TO_ORE)
		return

	_face_point(ore_pos, delta)
	_set_mining_beam(true, ore_pos)
	_swing_phase += delta * 7.5

	# Dégage la roche autour du filon s'il n'est pas encore révélé (rebuild différé Jolt-safe)
	if not _target_ore.is_revealed:
		_terrain.dig_sphere(ore_pos, 1.0, 2.4, maxi(2, GameState.tool_tier), true)
		if not _is_target_still_valid():
			_release_target()
			_enter_state(State.SEARCHING)
			return
		_target_ore.reveal()

	_mine_timer += delta
	if _mine_timer >= RobotConfig.MINING_INTERVAL:
		_mine_timer -= RobotConfig.MINING_INTERVAL
		var extracted_type: int = _target_ore.extract_item_for_robot(robot_id, self)
		if extracted_type >= 0:
			_store_item(extracted_type)
			_refresh_status_label()
			if _stored_count >= RobotConfig.STORAGE_CAPACITY:
				_enter_state(State.TELEPORTING_TO_SELL)
				return
			if not _is_target_still_valid():
				_release_target()
				_enter_state(State.SEARCHING)
		else:
			_release_target()
			_enter_state(State.SEARCHING)


# ==============================================================================
# 4. TELEPORTING_TO_SELL : VFX départ -> téléportation magasin -> VFX arrivée
# ==============================================================================

func _process_teleporting(delta: float) -> void:
	_tp_timer += delta
	var base_s: float = MiningRobotMeshBuilder.ROBOT_SCALE

	if _tp_phase == 0:
		var t: float = clampf(_tp_timer / RobotConfig.TELEPORT_DEPART_DURATION, 0.0, 1.0)
		if is_instance_valid(_visual_root):
			var xz: float = maxf(0.05, 1.0 - t * 0.88)
			var sy: float = 1.0 + t * 0.45
			_visual_root.scale = Vector3(base_s * xz, base_s * sy, base_s * xz)
		halo_light.light_energy = 1.4 + t * 5.0

		if _tp_timer >= RobotConfig.TELEPORT_DEPART_DURATION:
			# Téléportation instantanée + réinitialisation stricte de la vélocité
			_velocity = Vector3.ZERO
			global_position = _tp_arrival_pos
			_face_shop_counter()
			_spawn_teleport_vfx(global_position, true)
			_tp_phase = 1
			_tp_timer = 0.0
	else:
		var t: float = clampf(_tp_timer / RobotConfig.TELEPORT_ARRIVE_DURATION, 0.0, 1.0)
		var smooth: float = t * t * (3.0 - 2.0 * t)
		if is_instance_valid(_visual_root):
			var xz: float = lerpf(0.12, 1.0, smooth)
			var sy: float = lerpf(1.42, 1.0, smooth)
			_visual_root.scale = Vector3(base_s * xz, base_s * sy, base_s * xz)
		halo_light.light_energy = lerpf(6.0, 1.4, smooth)

		if _tp_timer >= RobotConfig.TELEPORT_ARRIVE_DURATION:
			if is_instance_valid(_visual_root):
				_visual_root.scale = Vector3.ONE * base_s
			halo_light.light_energy = 1.4
			_enter_state(State.SELLING)


# ==============================================================================
# 5. SELLING : Vend tout le stock, crédite directement le joueur, relance cycle
# ==============================================================================

func _process_selling(delta: float) -> void:
	_sell_timer += delta
	if _sell_timer < RobotConfig.SELL_DURATION:
		return

	# Calcul puis vidage atomique AVANT crédit (garantit zéro duplication en concurrence)
	var total_items: int = _stored_count
	var total_value: int = _compute_inventory_value()
	_reset_inventory()
	_refresh_status_label()

	if total_items > 0 and total_value > 0:
		GameState.credit_robot_sale(robot_id, total_items, total_value)
		robot_sold_cargo.emit(robot_id, total_items, total_value)

	_enter_state(State.SEARCHING)


# ==============================================================================
# 6. IDLE : Attente périodique si aucun minerai disponible et stock vide
# ==============================================================================

func _process_idle(delta: float) -> void:
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		_enter_state(State.SEARCHING)


# ==============================================================================
# STOCKAGE INTERNE & CONCURRENCE
# ==============================================================================

func _reset_inventory() -> void:
	_inventory.clear()
	for ore_type: int in OreData.ALL_TYPES:
		_inventory[ore_type] = 0
	_stored_count = 0


func _store_item(ore_type: int) -> bool:
	if _stored_count >= RobotConfig.STORAGE_CAPACITY:
		return false
	_inventory[ore_type] = int(_inventory.get(ore_type, 0)) + 1
	_stored_count += 1
	return true


func _compute_inventory_value() -> int:
	var total: int = 0
	for ore_type: int in OreData.ALL_TYPES:
		var qty: int = int(_inventory.get(ore_type, 0))
		if qty > 0:
			total += qty * OreData.get_value(ore_type)
	return total


# ==============================================================================
# NAVIGATION SDF, CIBLES & VFX
# ==============================================================================

func _is_target_still_valid() -> bool:
	if not is_instance_valid(_target_ore):
		return false
	return _target_ore.is_available_for_robot(robot_id)


func _release_target() -> void:
	if is_instance_valid(_target_ore):
		_target_ore.release_reservation(robot_id)
	_target_ore = null


func _blacklist_target(ore: OreNode) -> void:
	if is_instance_valid(ore):
		_blacklisted_ores[ore.get_instance_id()] = _time + RobotConfig.BLACKLIST_DURATION


func _prune_blacklist() -> void:
	if _blacklisted_ores.is_empty():
		return
	var expired: Array[int] = []
	for key: Variant in _blacklisted_ores.keys():
		if float(_blacklisted_ores[key]) <= _time:
			expired.append(int(key))
	for k: int in expired:
		_blacklisted_ores.erase(k)


func _steer_towards(desired_pos: Vector3, delta: float) -> void:
	var to_target: Vector3 = desired_pos - global_position
	var desired_vel: Vector3 = to_target * 1.85
	if desired_vel.length() > RobotConfig.MOVE_SPEED:
		desired_vel = desired_vel.normalized() * RobotConfig.MOVE_SPEED

	# Évitement doux des parois rocheuses via gradient SDF
	var sample_center: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
	var avoid: Vector3 = _compute_sdf_avoidance(sample_center)
	desired_vel += avoid * 2.2

	_velocity = _velocity.lerp(desired_vel, clampf(delta * 4.2, 0.0, 1.0))
	var next_pos: Vector3 = global_position + _velocity * delta
	var limit: float = GameConfig.PLAYABLE_HALF_EXTENT - 1.2
	next_pos.x = clampf(next_pos.x, -limit, limit)
	next_pos.z = clampf(next_pos.z, -limit, limit)
	next_pos.y = maxf(GameConfig.BEDROCK_Y + 1.5, next_pos.y)
	# Empêche d'entrer dans de la roche non creusée
	var next_anchor: Vector3 = next_pos + Vector3(0.0, 0.75, 0.0)
	if _terrain.get_density_at(next_anchor) < -0.08:
		_velocity *= 0.25
		return
	global_position = next_pos


func _is_near_outpost_protected(pos: Vector3) -> bool:
	if pos.y >= GameConfig.CHUTE_PROTECTED_MIN_Y - 1.0:
		var dx: float = pos.x - GameConfig.CHUTE_FORECOURT_CENTER.x
		var dz: float = pos.z - GameConfig.CHUTE_FORECOURT_CENTER.z
		var safe_r: float = GameConfig.CHUTE_PROTECTED_RADIUS + 1.4
		if (dx * dx + dz * dz) <= safe_r * safe_r:
			return true
	if pos.y >= GameConfig.CABIN_PROTECTED_MIN_Y - 1.0:
		var cdx: float = pos.x - GameConfig.CABIN_POSITION.x
		var cdz: float = pos.z - GameConfig.CABIN_POSITION.z
		var cabin_r: float = GameConfig.CABIN_PROTECTED_RADIUS + 1.4
		if (cdx * cdx + cdz * cdz) <= cabin_r * cabin_r:
			return true
	return false


func _compute_sdf_avoidance(pos: Vector3) -> Vector3:
	var d_here: float = _terrain.get_density_at(pos)
	if d_here > 0.55:
		return Vector3.ZERO
	var step: float = 0.6
	var gx: float = _terrain.get_density_at(pos + Vector3(step, 0.0, 0.0)) - _terrain.get_density_at(pos - Vector3(step, 0.0, 0.0))
	var gy: float = _terrain.get_density_at(pos + Vector3(0.0, step, 0.0)) - _terrain.get_density_at(pos - Vector3(0.0, step, 0.0))
	var gz: float = _terrain.get_density_at(pos + Vector3(0.0, 0.0, step)) - _terrain.get_density_at(pos - Vector3(0.0, 0.0, step))
	var grad: Vector3 = Vector3(gx, gy, gz)
	if grad.length_squared() < 0.0001:
		return Vector3.UP * 0.4
	var weight: float = clampf((0.55 - d_here) / 0.85, 0.0, 1.2)
	return grad.normalized() * weight


func _compute_shop_arrival_position() -> Vector3:
	var base: Vector3 = _outpost.global_position if is_instance_valid(_outpost) else GameConfig.CHUTE_POSITION
	var offset: Vector3 = RobotConfig.get_shop_arrival_offset(robot_id)
	var wx: float = base.x + offset.x
	var wz: float = base.z + offset.z
	var wy: float = _terrain.get_surface_height(wx, wz) + 0.04
	return Vector3(wx, wy, wz)


func _spawn_teleport_vfx(world_pos: Vector3, is_arrival: bool) -> void:
	var parent_node: Node = _vfx_container if is_instance_valid(_vfx_container) else get_parent()
	if parent_node != null:
		TeleportVFX.spawn(parent_node, world_pos, is_arrival)


func _face_point(target_world: Vector3, delta: float) -> void:
	var flat: Vector3 = target_world - global_position
	flat.y = 0.0
	if flat.length_squared() > 0.01:
		var yaw: float = atan2(-flat.x, -flat.z)
		body_pivot.rotation.y = lerp_angle(body_pivot.rotation.y, yaw, clampf(delta * 9.0, 0.0, 1.0))


func _face_shop_counter() -> void:
	var counter_pos: Vector3 = _outpost.global_position if is_instance_valid(_outpost) else GameConfig.CHUTE_POSITION
	var flat: Vector3 = counter_pos - global_position
	flat.y = 0.0
	if flat.length_squared() > 0.01:
		body_pivot.rotation.y = atan2(-flat.x, -flat.z)


# ==============================================================================
# ANIMATIONS VISUELLES & INDICATEUR 3D
# ==============================================================================

func _update_visual_animations(delta: float) -> void:
	var is_swinging_pick: bool = (current_state == State.MINING or _is_tunneling)
	if is_instance_valid(_right_arm_pivot):
		if is_swinging_pick:
			var swing: float = sin(_swing_phase) * 0.72
			_right_arm_pivot.rotation.x = lerpf(_right_arm_pivot.rotation.x, -0.25 + swing, clampf(delta * 18.0, 0.0, 1.0))
		else:
			_right_arm_pivot.rotation.x = lerpf(_right_arm_pivot.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	if is_instance_valid(_jetpack_flames):
		var show_flames: bool = _is_airborne_thrust or _is_tunneling or current_state == State.MINING
		_jetpack_flames.visible = show_flames
		if show_flames:
			var flicker: float = 0.78 + sin(_time * 42.0 + float(robot_id)) * 0.24
			var boost: float = 1.15 if (_is_airborne_thrust and not _is_tunneling) else 0.65
			_jetpack_flames.scale = Vector3(1.0, flicker * boost, 1.0)

	# Légère oscillation stationnaire en vol, posé stable au sol devant le magasin
	if _is_airborne_thrust or _is_tunneling or current_state == State.MINING:
		body_pivot.position.y = sin(_time * 4.2 + float(robot_id)) * 0.05
	else:
		body_pivot.position.y = lerpf(body_pivot.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func _refresh_status_label() -> void:
	if not is_instance_valid(status_label):
		return
	status_label.text = "Robot #%d • %s\n%d / %d" % [
		robot_id + 1,
		get_state_display_name(),
		_stored_count,
		RobotConfig.STORAGE_CAPACITY,
	]
	match current_state:
		State.MINING:
			status_label.modulate = Color(1.0, 0.86, 0.35)
		State.MOVING_TO_ORE:
			status_label.modulate = Color(1.0, 0.72, 0.35) if _is_tunneling else Color(0.72, 0.94, 1.0)
		State.TELEPORTING_TO_SELL:
			status_label.modulate = Color(0.35, 0.92, 1.0)
		State.SELLING:
			status_label.modulate = Color(0.42, 1.0, 0.58)
		State.IDLE:
			status_label.modulate = Color(0.75, 0.78, 0.84)
		_:
			status_label.modulate = Color(0.72, 0.94, 1.0)


func _setup_mining_beam() -> void:
	_mining_beam_pivot = Node3D.new()
	_mining_beam_pivot.name = "RobotMiningBeam"
	_mining_beam_pivot.top_level = true
	_mining_beam_pivot.visible = false
	add_child(_mining_beam_pivot)

	var mat_beam: StandardMaterial3D = StandardMaterial3D.new()
	mat_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_beam.albedo_color = Color(0.45, 0.92, 1.0)
	mat_beam.emission_enabled = true
	mat_beam.emission = Color(0.18, 0.72, 1.0)
	mat_beam.emission_energy_multiplier = 4.2

	var beam: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.015
	cyl.bottom_radius = 0.018
	cyl.height = 1.0
	cyl.radial_segments = 6
	beam.mesh = cyl
	beam.material_override = mat_beam
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	beam.position = Vector3(0.0, 0.0, -0.5)
	_mining_beam_pivot.add_child(beam)


func _set_mining_beam(active: bool, target_pos: Vector3) -> void:
	if not is_instance_valid(_mining_beam_pivot) or not _mining_beam_pivot.is_inside_tree():
		return
	_mining_beam_pivot.visible = active
	if not active:
		return
	var start_pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
	if not start_pos.is_finite() or not target_pos.is_finite():
		_mining_beam_pivot.visible = false
		return
	var dist: float = start_pos.distance_to(target_pos)
	if dist < 0.08:
		_mining_beam_pivot.visible = false
		return
	var dir: Vector3 = (target_pos - start_pos) / dist
	var safe_up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	_mining_beam_pivot.look_at_from_position(start_pos, target_pos, safe_up)
	var pulse: float = 0.85 + sin(_time * 30.0) * 0.25
	_mining_beam_pivot.scale = Vector3(pulse, pulse, dist)
