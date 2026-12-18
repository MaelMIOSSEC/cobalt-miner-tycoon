class_name Guard
extends CharacterBody3D

## Garde patrouilleur de jour :
## - Patrouille le long de waypoints sur la plaine.
## - Cône de vision + RayCast3D anti-obstacles (fréquence allégée pour 60 FPS).
## - Ignore le joueur sans arme illégale visible ; poursuit et arrête le joueur
##   s'il brandit une arme illégale (EventBus.player_arrested).

enum State {
	PATROL = 0,
	CHASE = 1,
}

const PATROL_SPEED: float = 3.2
const CHASE_SPEED: float = 6.5
const GRAVITY: float = 18.0
const VISION_RANGE: float = 22.0
const CHASE_MAX_RANGE: float = 32.0
const VISION_HALF_ANGLE_DEG: float = 55.0
const CLOSE_AWARENESS_RANGE: float = 4.2
const ARREST_RANGE: float = 2.35
const LOSE_SIGHT_TIMEOUT: float = 3.6
const VISION_CHECK_INTERVAL: float = 0.12

@onready var vision_ray: RayCast3D = $VisionRayCast
@onready var visual_placeholder: Node3D = $VisualPlaceholder

var state: int = State.PATROL
var patrol_waypoints: Array[Vector3] = []

var _player: Node3D
var _terrain: TerrainManager
var _patrol_active: bool = true
var _paused: bool = false
var _waypoint_idx: int = 0
var _wait_timer: float = 0.0
var _vision_timer: float = 0.0
var _lost_sight_timer: float = 0.0
var _arrest_cooldown: float = 0.0
var _walk_anim_time: float = 0.0

var _visor_mat: StandardMaterial3D
var _alert_marker: MeshInstance3D


func _ready() -> void:
	add_to_group("guard")
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25
	_build_visual_placeholder()
	_sync_alert_visuals()


func setup(waypoints: Array[Vector3], player_ref: Node3D, terrain_ref: TerrainManager) -> void:
	patrol_waypoints = waypoints.duplicate()
	_player = player_ref
	_terrain = terrain_ref
	_waypoint_idx = 0
	if not patrol_waypoints.is_empty():
		global_position = _snap_to_surface(patrol_waypoints[0])


func set_patrol_active(active: bool) -> void:
	_patrol_active = active
	visible = active
	set_physics_process(active)
	collision_layer = 64 if active else 0
	if not active:
		state = State.PATROL
		_lost_sight_timer = 0.0
		velocity = Vector3.ZERO
		_sync_alert_visuals()
	elif not patrol_waypoints.is_empty():
		global_position = _snap_to_surface(patrol_waypoints[_waypoint_idx])


func set_paused(paused: bool) -> void:
	_paused = paused


func is_chasing() -> bool:
	return _patrol_active and state == State.CHASE


func reset_alert() -> void:
	state = State.PATROL
	_lost_sight_timer = 0.0
	_arrest_cooldown = 2.0
	_sync_alert_visuals()


func _physics_process(delta: float) -> void:
	if not _patrol_active or _paused:
		return

	if _arrest_cooldown > 0.0:
		_arrest_cooldown = maxf(0.0, _arrest_cooldown - delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	_vision_timer -= delta
	if _vision_timer <= 0.0:
		_vision_timer = VISION_CHECK_INTERVAL
		_update_perception(VISION_CHECK_INTERVAL)

	match state:
		State.PATROL:
			_process_patrol(delta)
		State.CHASE:
			_process_chase(delta)

	move_and_slide()
	_clamp_inside_enclosure()
	_animate_placeholder(delta)


func _update_perception(dt: float) -> void:
	if not is_instance_valid(_player):
		return

	var has_illegal: bool = GameState.has_illegal_weapon_visible()
	var can_see_player: bool = _check_line_of_sight(has_illegal)

	if state == State.PATROL:
		if has_illegal and can_see_player and _arrest_cooldown <= 0.0:
			state = State.CHASE
			_lost_sight_timer = 0.0
			_sync_alert_visuals()
			EventBus.combat_feedback.emit("Un garde a repéré votre arme illégale ! Rengainez [H] et fuyez !", true)
	elif state == State.CHASE:
		var dist: float = global_position.distance_to(_player.global_position)
		if can_see_player and has_illegal:
			_lost_sight_timer = 0.0
		else:
			var decay_mult: float = 1.6 if (not has_illegal and dist > 9.0) else 1.0
			_lost_sight_timer += dt * decay_mult
			if _lost_sight_timer >= LOSE_SIGHT_TIMEOUT or dist > CHASE_MAX_RANGE:
				state = State.PATROL
				_lost_sight_timer = 0.0
				_sync_alert_visuals()


func _check_line_of_sight(require_wide_check: bool) -> bool:
	if not is_instance_valid(_player):
		return false
	var eye_origin: Vector3 = global_position + Vector3(0.0, 1.52, 0.0)
	var target_pos: Vector3 = _player.global_position + Vector3(0.0, 1.32, 0.0)
	var to_player: Vector3 = target_pos - eye_origin
	var dist: float = to_player.length()
	var max_dist: float = CHASE_MAX_RANGE if state == State.CHASE else VISION_RANGE
	if dist > max_dist or dist < 0.01:
		return false

	# Vérifie le cône de vision en PATROL (ou rayon de proximité immédiate)
	if state == State.PATROL and dist > CLOSE_AWARENESS_RANGE:
		var flat_dir: Vector3 = Vector3(to_player.x, 0.0, to_player.z).normalized()
		var forward: Vector3 = -global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() > 0.001:
			forward = forward.normalized()
		var cos_limit: float = cos(deg_to_rad(VISION_HALF_ANGLE_DEG))
		if forward.dot(flat_dir) < cos_limit:
			return false
	elif not require_wide_check and state == State.PATROL:
		return false

	# Vérification RayCast3D anti-murs / rochers / relief
	vision_ray.global_position = eye_origin
	vision_ray.target_position = vision_ray.to_local(target_pos)
	vision_ray.force_raycast_update()
	return not vision_ray.is_colliding()


func _process_patrol(delta: float) -> void:
	if patrol_waypoints.is_empty():
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		return

	if _wait_timer > 0.0:
		_wait_timer -= delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		return

	var wp: Vector3 = patrol_waypoints[_waypoint_idx]
	var to_wp: Vector3 = Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
	if to_wp.length() < 1.35:
		_waypoint_idx = (_waypoint_idx + 1) % patrol_waypoints.size()
		_wait_timer = 0.9
		return

	_steer_towards(to_wp.normalized(), PATROL_SPEED, delta)


func _process_chase(delta: float) -> void:
	if not is_instance_valid(_player):
		state = State.PATROL
		_sync_alert_visuals()
		return

	var dist: float = global_position.distance_to(_player.global_position)
	if dist <= ARREST_RANGE and _arrest_cooldown <= 0.0:
		_arrest_cooldown = 4.5
		state = State.PATROL
		_lost_sight_timer = 0.0
		velocity = Vector3.ZERO
		_sync_alert_visuals()
		EventBus.player_arrested.emit(self)
		return

	var to_p: Vector3 = Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	if to_p.length_squared() > 0.01:
		_steer_towards(to_p.normalized(), CHASE_SPEED, delta)


func _steer_towards(dir: Vector3, speed: float, delta: float) -> void:
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(delta * 9.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(delta * 9.0, 0.0, 1.0))
	var target_yaw: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))

	if is_on_wall() and is_on_floor():
		velocity.y = 4.6


func _clamp_inside_enclosure() -> void:
	var lim: float = GameConfig.PLAYABLE_HALF_EXTENT - 2.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)
	if _terrain != null:
		var surf_y: float = _terrain.get_surface_height(global_position.x, global_position.z)
		if global_position.y < surf_y - 4.0:
			global_position.y = surf_y + 0.2
			velocity.y = 0.0


func _snap_to_surface(pos: Vector3) -> Vector3:
	if _terrain == null:
		return pos
	return Vector3(pos.x, _terrain.get_surface_height(pos.x, pos.z) + 0.1, pos.z)


func _animate_placeholder(delta: float) -> void:
	if not is_instance_valid(visual_placeholder):
		return
	var horiz: float = Vector2(velocity.x, velocity.z).length()
	if horiz > 0.25:
		_walk_anim_time += delta * (horiz * 2.2)
		visual_placeholder.position.y = absf(sin(_walk_anim_time)) * 0.055
	else:
		visual_placeholder.position.y = lerpf(visual_placeholder.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	if is_instance_valid(_alert_marker) and _alert_marker.visible:
		_alert_marker.rotate_y(delta * 3.8)


func _sync_alert_visuals() -> void:
	var chasing: bool = (state == State.CHASE)
	if _visor_mat != null:
		if chasing:
			_visor_mat.albedo_color = Color(1.0, 0.20, 0.16)
			_visor_mat.emission = Color(1.0, 0.14, 0.10)
			_visor_mat.emission_energy_multiplier = 4.5
		else:
			_visor_mat.albedo_color = Color(0.98, 0.68, 0.12)
			_visor_mat.emission = Color(0.96, 0.56, 0.06)
			_visor_mat.emission_energy_multiplier = 2.2
	if is_instance_valid(_alert_marker):
		_alert_marker.visible = chasing


func _build_visual_placeholder() -> void:
	var mat_armor: StandardMaterial3D = StandardMaterial3D.new()
	mat_armor.albedo_color = Color(0.118, 0.125, 0.141) # #1E2024 ardoise mat
	mat_armor.roughness = 0.62
	mat_armor.metallic = 0.28

	var mat_trim: StandardMaterial3D = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.9608, 0.6196, 0.0431) # #F59E0B ambre chantier
	mat_trim.roughness = 0.42
	mat_trim.metallic = 0.25

	_visor_mat = StandardMaterial3D.new()
	_visor_mat.albedo_color = Color(0.98, 0.68, 0.12)
	_visor_mat.emission_enabled = true
	_visor_mat.emission = Color(0.96, 0.56, 0.06)
	_visor_mat.emission_energy_multiplier = 2.2
	_visor_mat.roughness = 0.2

	# Corps / Jambes / Torse / Casque (primitives simples)
	_add_mesh(CylinderMesh.new(), Vector3(0.0, 0.44, 0.0), Vector3(0.56, 0.44, 0.56), mat_armor)
	var torso: BoxMesh = BoxMesh.new()
	torso.size = Vector3(0.62, 0.68, 0.36)
	_add_box_mesh(torso, Vector3(0.0, 1.08, 0.0), mat_armor)

	# Épaulières ambre geôlier
	for side: float in [-1.0, 1.0]:
		var sh: BoxMesh = BoxMesh.new()
		sh.size = Vector3(0.18, 0.14, 0.38)
		_add_box_mesh(sh, Vector3(side * 0.36, 1.34, 0.0), mat_trim)

	# Casque + visière lumineuse orientée vers -Z
	var head_box: BoxMesh = BoxMesh.new()
	head_box.size = Vector3(0.34, 0.32, 0.34)
	_add_box_mesh(head_box, Vector3(0.0, 1.60, 0.0), mat_armor)

	var visor: BoxMesh = BoxMesh.new()
	visor.size = Vector3(0.28, 0.09, 0.06)
	_add_box_mesh(visor, Vector3(0.0, 1.60, -0.17), _visor_mat)

	# Matraque / fusil de garde placeholder côté droit
	var baton: BoxMesh = BoxMesh.new()
	baton.size = Vector3(0.08, 0.12, 0.62)
	_add_box_mesh(baton, Vector3(0.36, 1.04, -0.22), mat_armor)

	# Marqueur losange d'alerte rouge au-dessus de la tête (visible en CHASE)
	_alert_marker = MeshInstance3D.new()
	var prism: BoxMesh = BoxMesh.new()
	prism.size = Vector3(0.18, 0.32, 0.18)
	_alert_marker.mesh = prism
	var alert_mat: StandardMaterial3D = StandardMaterial3D.new()
	alert_mat.albedo_color = Color(1.0, 0.22, 0.18)
	alert_mat.emission_enabled = true
	alert_mat.emission = Color(1.0, 0.16, 0.12)
	alert_mat.emission_energy_multiplier = 4.2
	_alert_marker.material_override = alert_mat
	_alert_marker.position = Vector3(0.0, 2.18, 0.0)
	_alert_marker.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	_alert_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_alert_marker.visible = false
	visual_placeholder.add_child(_alert_marker)


func _add_box_mesh(box: BoxMesh, pos: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	visual_placeholder.add_child(inst)


func _add_mesh(cyl: CylinderMesh, pos: Vector3, scale_v: Vector3, mat: Material) -> void:
	cyl.radial_segments = 10
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.scale = scale_v
	visual_placeholder.add_child(inst)
