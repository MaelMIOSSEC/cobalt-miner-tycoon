class_name Watchtower
extends Node3D

## Mirador nocturne avec VisualPlaceholder + SpotLight3D rotatif :
## - Occupé la nuit par un garde (GuardPlaceholder) avec balayage lumineux de la plaine.
## - Détection dans le cône de lumière (angle + distance + RayCast3D anti-obstacles).
## - Tire régulièrement sur le joueur uniquement s'il porte une arme illégale visible
##   en main (lumière rouge d'alerte + traceur de tir + dégâts).

const DETECTION_RANGE: float = 38.0
const DETECTION_CHECK_INTERVAL: float = 0.10
const FIRE_INTERVAL: float = 0.75
const SHOT_DAMAGE: float = 14.0
const PITCH_DOWN_DEG: float = -22.0

const CALM_LIGHT_COLOR: Color = Color(1.0, 0.92, 0.74)
const ALERT_LIGHT_COLOR: Color = Color(1.0, 0.14, 0.10)
const CALM_CONE_COLOR: Color = Color(1.0, 0.92, 0.72, 0.085)
const ALERT_CONE_COLOR: Color = Color(1.0, 0.16, 0.12, 0.19)

@onready var visual_placeholder: Node3D = $VisualPlaceholder
@onready var guard_placeholder: Node3D = $VisualPlaceholder/GuardPlaceholder
@onready var searchlight_pivot: Node3D = $SearchlightPivot
@onready var spot_light: SpotLight3D = $SearchlightPivot/SpotLight3D
@onready var light_cone: MeshInstance3D = $SearchlightPivot/LightCone
@onready var los_ray: RayCast3D = $SearchlightPivot/LosRayCast

var _player: Node3D
var _is_night_active: bool = false
var _paused: bool = false
var _base_yaw: float = 0.0
var _sweep_arc_rad: float = deg_to_rad(52.0)
var _sweep_speed: float = 0.42
var _sweep_time: float = 0.0
var _detect_timer: float = 0.0
var _fire_timer: float = 0.0
var _is_locked_on: bool = false

var _cone_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _active_tracers: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("watchtower")
	_build_visual_placeholder()
	_setup_cone_material()
	set_night_active(false)


func setup(
	player_ref: Node3D,
	base_yaw_rad: float,
	sweep_arc_deg: float = 52.0,
	sweep_speed: float = 0.42,
	phase_offset: float = 0.0
) -> void:
	_player = player_ref
	_base_yaw = base_yaw_rad
	_sweep_arc_rad = deg_to_rad(sweep_arc_deg)
	_sweep_speed = sweep_speed
	_sweep_time = phase_offset
	if is_instance_valid(searchlight_pivot):
		searchlight_pivot.rotation = Vector3(deg_to_rad(PITCH_DOWN_DEG), _base_yaw, 0.0)


func set_night_active(active: bool) -> void:
	_is_night_active = active
	if is_instance_valid(guard_placeholder):
		guard_placeholder.visible = active
	if is_instance_valid(spot_light):
		spot_light.visible = active
	if is_instance_valid(light_cone):
		light_cone.visible = active
	if not active:
		_set_locked_state(false)
		_fire_timer = 0.0


func set_paused(paused: bool) -> void:
	_paused = paused


func is_alerted() -> bool:
	return _is_night_active and _is_locked_on


func _process(delta: float) -> void:
	_update_tracers(delta)

	if not _is_night_active or _paused:
		return

	_detect_timer -= delta
	if _detect_timer <= 0.0:
		_detect_timer = DETECTION_CHECK_INTERVAL
		_evaluate_spotlight_detection()

	if _is_locked_on and is_instance_valid(_player):
		# Verrouille doucement le projecteur sur le joueur
		var target_pos: Vector3 = _player.global_position + Vector3(0.0, 1.15, 0.0)
		var origin: Vector3 = searchlight_pivot.global_position
		var dir: Vector3 = (target_pos - origin).normalized()
		var desired_yaw: float = atan2(-dir.x, -dir.z)
		var desired_pitch: float = asin(clampf(dir.y, -0.95, 0.3))
		searchlight_pivot.rotation.y = lerp_angle(searchlight_pivot.rotation.y, desired_yaw, clampf(delta * 5.0, 0.0, 1.0))
		searchlight_pivot.rotation.x = lerpf(searchlight_pivot.rotation.x, desired_pitch, clampf(delta * 5.0, 0.0, 1.0))

		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = FIRE_INTERVAL
			_fire_at_player(target_pos)
	else:
		_sweep_time += delta * _sweep_speed
		var target_yaw: float = _base_yaw + sin(_sweep_time) * _sweep_arc_rad
		searchlight_pivot.rotation.y = lerp_angle(searchlight_pivot.rotation.y, target_yaw, clampf(delta * 4.0, 0.0, 1.0))
		searchlight_pivot.rotation.x = lerpf(searchlight_pivot.rotation.x, deg_to_rad(PITCH_DOWN_DEG), clampf(delta * 4.0, 0.0, 1.0))
		_fire_timer = minf(_fire_timer, 0.25)


func _evaluate_spotlight_detection() -> void:
	if not is_instance_valid(_player):
		_set_locked_state(false)
		return

	var target_pos: Vector3 = _player.global_position + Vector3(0.0, 1.25, 0.0)
	var origin: Vector3 = searchlight_pivot.global_position
	var to_player: Vector3 = target_pos - origin
	var dist: float = to_player.length()
	if dist > DETECTION_RANGE or dist < 0.5:
		_set_locked_state(false)
		return

	var beam_dir: Vector3 = -searchlight_pivot.global_transform.basis.z.normalized()
	var dir_to_player: Vector3 = to_player / dist
	var angle_rad: float = acos(clampf(beam_dir.dot(dir_to_player), -1.0, 1.0))
	var max_angle_rad: float = deg_to_rad(spot_light.spot_angle * (1.12 if _is_locked_on else 0.96))
	if angle_rad > max_angle_rad:
		_set_locked_state(false)
		return

	# Vérification RayCast3D pour éviter toute détection à travers murs, rochers ou galeries
	los_ray.global_position = origin
	los_ray.target_position = los_ray.to_local(target_pos)
	los_ray.force_raycast_update()
	if los_ray.is_colliding():
		_set_locked_state(false)
		return

	# Règle clé : tire uniquement si le joueur porte une arme illégale visible en main
	var illegal_visible: bool = GameState.has_illegal_weapon_visible()
	if illegal_visible:
		if not _is_locked_on:
			_fire_timer = 0.35
			EventBus.combat_feedback.emit("MIRADOR EN ALERTE ! Arme détectée dans le faisceau — Rengainez [H] !", true)
		_set_locked_state(true)
	else:
		_set_locked_state(false)


func _set_locked_state(locked: bool) -> void:
	if _is_locked_on == locked and _cone_mat != null:
		return
	_is_locked_on = locked
	if is_instance_valid(spot_light):
		spot_light.light_color = ALERT_LIGHT_COLOR if locked else CALM_LIGHT_COLOR
		spot_light.light_energy = 14.0 if locked else 10.0
	if _cone_mat != null:
		_cone_mat.albedo_color = ALERT_CONE_COLOR if locked else CALM_CONE_COLOR
	if _beacon_mat != null:
		_beacon_mat.emission_energy_multiplier = 6.0 if locked else 2.0


func _fire_at_player(target_pos: Vector3) -> void:
	if not is_instance_valid(_player):
		return
	_spawn_shot_tracer(searchlight_pivot.global_position, target_pos)
	if _player.has_method("apply_damage"):
		_player.call("apply_damage", SHOT_DAMAGE, self)
	if _player.has_method("add_camera_shake"):
		_player.call("add_camera_shake", 0.22)


func _spawn_shot_tracer(from_pos: Vector3, to_pos: Vector3) -> void:
	var dist: float = from_pos.distance_to(to_pos)
	if dist < 0.2:
		return
	var pivot: Node3D = Node3D.new()
	pivot.top_level = true
	add_child(pivot)
	var dir: Vector3 = (to_pos - from_pos) / dist
	var safe_up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	pivot.look_at_from_position(from_pos, to_pos, safe_up)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = dist
	cyl.radial_segments = 6
	mesh_inst.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.36, 0.20)
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mesh_inst.position = Vector3(0.0, 0.0, -dist * 0.5)
	pivot.add_child(mesh_inst)

	_active_tracers.append({"node": pivot, "life": 0.14})


func _update_tracers(delta: float) -> void:
	var idx: int = _active_tracers.size() - 1
	while idx >= 0:
		var item: Dictionary = _active_tracers[idx]
		var life: float = float(item["life"]) - delta
		item["life"] = life
		if life <= 0.0:
			var n: Node3D = item["node"] as Node3D
			if is_instance_valid(n):
				n.queue_free()
			_active_tracers.remove_at(idx)
		idx -= 1


func _setup_cone_material() -> void:
	_cone_mat = StandardMaterial3D.new()
	_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_mat.albedo_color = CALM_CONE_COLOR
	if is_instance_valid(light_cone):
		light_cone.material_override = _cone_mat


func _build_visual_placeholder() -> void:
	var mat_steel: StandardMaterial3D = StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.118, 0.125, 0.141) # #1E2024 ardoise mat
	mat_steel.roughness = 0.55
	mat_steel.metallic = 0.60

	var mat_concrete: StandardMaterial3D = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.22, 0.24, 0.28)
	mat_concrete.roughness = 0.85

	var mat_amber: StandardMaterial3D = StandardMaterial3D.new()
	mat_amber.albedo_color = Color(0.9608, 0.6196, 0.0431) # #F59E0B ambre
	mat_amber.roughness = 0.42

	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(1.0, 0.25, 0.18)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.18, 0.12)
	_beacon_mat.emission_energy_multiplier = 2.0

	# Socle + 4 piliers métalliques + plateforme d'observation
	_add_box(visual_placeholder, Vector3(2.9, 1.2, 2.9), Vector3(0.0, 0.6, 0.0), mat_concrete)
	for sx: float in [-1.05, 1.05]:
		for sz: float in [-1.05, 1.05]:
			_add_box(visual_placeholder, Vector3(0.28, 8.2, 0.28), Vector3(sx, 4.4, sz), mat_steel)
	# Bandeau ambre + plancher cabine + toit
	_add_box(visual_placeholder, Vector3(3.3, 0.32, 3.3), Vector3(0.0, 8.45, 0.0), mat_amber)
	_add_box(visual_placeholder, Vector3(3.1, 0.26, 3.1), Vector3(0.0, 10.9, 0.0), mat_steel)
	# Garde-corps bas autour de la cabine
	_add_box(visual_placeholder, Vector3(3.2, 0.85, 0.18), Vector3(0.0, 9.0, -1.5), mat_steel)
	_add_box(visual_placeholder, Vector3(3.2, 0.85, 0.18), Vector3(0.0, 9.0, 1.5), mat_steel)
	_add_box(visual_placeholder, Vector3(0.18, 0.85, 3.0), Vector3(-1.5, 9.0, 0.0), mat_steel)
	_add_box(visual_placeholder, Vector3(0.18, 0.85, 3.0), Vector3(1.5, 9.0, 0.0), mat_steel)
	# Balise lumineuse rouge au sommet
	var beacon: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.48
	sph.radial_segments = 8
	sph.rings = 4
	beacon.mesh = sph
	beacon.material_override = _beacon_mat
	beacon.position = Vector3(0.0, 11.35, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_placeholder.add_child(beacon)

	# Boîtier projecteur sur le pivot rotatif
	_add_box(searchlight_pivot, Vector3(0.68, 0.52, 0.72), Vector3(0.0, 0.0, -0.35), mat_steel)

	# Silhouette temporaire du garde occupant le mirador la nuit
	_add_box(guard_placeholder, Vector3(0.55, 1.15, 0.34), Vector3(0.0, 0.65, 0.0), mat_steel)
	_add_box(guard_placeholder, Vector3(0.32, 0.32, 0.32), Vector3(0.0, 1.42, 0.0), mat_amber)


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = sz
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
