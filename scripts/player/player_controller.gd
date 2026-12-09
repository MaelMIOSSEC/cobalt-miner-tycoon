class_name PlayerController
extends CharacterBody3D

## Contrôleur FPS (CharacterBody3D) : déplacement ZQSD/WASD, saut, jetpack,
## vue souris, creusage sphérique, outils procéduraux 4 paliers, torches,
## lampe frontale, lancer de dynamite [G], coffres [E] et rappel surface [R].

signal dig_feedback(message: String, is_warning: bool)
signal cursor_mode_changed(captured: bool)
signal recall_progress_changed(ratio: float)
signal emergency_recall_triggered
signal target_prompt_changed(prompt: String)

const TORCH_SCENE: PackedScene = preload("res://scenes/player/torch.tscn")
const DYNAMITE_SCENE: PackedScene = preload("res://scenes/entities/dynamite.tscn")
const MAX_WORLD_TORCHES: int = 48
const RECALL_HOLD_DURATION: float = 1.5
const BASE_FOV: float = 78.0
const JETPACK_FOV: float = 82.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var dig_ray: RayCast3D = $Head/Camera3D/DigRayCast3D
@onready var tool_view: ToolViewModel = $Head/Camera3D/HandPivot
@onready var headlamp_light: SpotLight3D = $Head/Camera3D/HeadlampLight
@onready var jetpack: JetpackController = $JetpackController

var terrain_manager: TerrainManager
var resource_spawner: ResourceSpawner
var torch_container: Node3D
var entities_container: Node3D
var is_ui_open: bool = false

var _mouse_captured: bool = false
var _pitch: float = 0.0
var _dig_cooldown: float = 0.0
var _blocked_msg_cooldown: float = 0.0
var _dynamite_cooldown: float = 0.0
var _recall_hold_time: float = 0.0
var _camera_shake: float = 0.0
var _aimed_chest: TreasureChest = null
var _last_target_prompt: String = ""

var _placed_torches: Array[WallTorch] = []
var _spark_material: StandardMaterial3D
var _debris_mesh: BoxMesh
var _active_particles: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25

	dig_ray.target_position = Vector3(0.0, 0.0, -GameConfig.BASE_DIG_RANGE)
	_setup_fx_resources()

	jetpack.fuel_depleted.connect(_on_jetpack_fuel_depleted)
	GameState.headlamp_changed.connect(_on_headlamp_changed)
	_sync_headlamp()
	camera.fov = GameSettings.base_fov


func set_terrain_manager(manager: TerrainManager) -> void:
	terrain_manager = manager


func set_resource_spawner(spawner: ResourceSpawner) -> void:
	resource_spawner = spawner


func set_torch_container(container: Node3D) -> void:
	torch_container = container


func set_entities_container(container: Node3D) -> void:
	entities_container = container


func set_mouse_captured(captured: bool) -> void:
	_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	cursor_mode_changed.emit(captured)


func is_mouse_captured() -> bool:
	return _mouse_captured


func add_camera_shake(intensity: float) -> void:
	_camera_shake = maxf(_camera_shake, clampf(intensity, 0.0, 0.5))


func teleport_to_surface(target_pos: Vector3) -> void:
	global_position = target_pos
	velocity = Vector3.ZERO
	_recall_hold_time = 0.0
	recall_progress_changed.emit(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if is_ui_open:
		return

	if event.is_action_pressed("pause"):
		set_mouse_captured(not _mouse_captured)
		return

	if not _mouse_captured:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				set_mouse_captured(true)
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sens: float = GameConfig.MOUSE_SENSITIVITY * GameSettings.mouse_sensitivity_mult
		var y_sign: float = 1.0 if GameSettings.invert_y else -1.0
		rotate_y(-mm.relative.x * sens)
		_pitch = clampf(_pitch + mm.relative.y * sens * y_sign, deg_to_rad(-86.0), deg_to_rad(86.0))
		head.rotation.x = _pitch
		return

	if event.is_action_pressed("place_torch"):
		_try_place_torch()
		return

	if event.is_action_pressed("toggle_headlamp"):
		_try_toggle_headlamp()
		return

	if event.is_action_pressed("throw_dynamite"):
		_try_throw_dynamite()
		return

	if event.is_action_pressed("interact") and is_instance_valid(_aimed_chest) and not _aimed_chest.is_opened:
		_aimed_chest.interact_open()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_update_particles(delta)
	_update_camera_shake(delta)

	if _dig_cooldown > 0.0:
		_dig_cooldown -= delta
	if _blocked_msg_cooldown > 0.0:
		_blocked_msg_cooldown -= delta
	if _dynamite_cooldown > 0.0:
		_dynamite_cooldown -= delta

	var can_control: bool = _mouse_captured and not is_ui_open

	# Gravité
	if not is_on_floor():
		velocity.y -= GameConfig.PLAYER_GRAVITY * delta

	# Saut au sol
	if can_control and Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = GameConfig.PLAYER_JUMP_VELOCITY

	# Jetpack en l'air (maintenir Espace)
	var jetpack_active: bool = jetpack.update_jetpack(delta, self, can_control)
	var base_fov: float = GameSettings.base_fov
	var target_fov: float = (base_fov + 4.5) if jetpack_active else base_fov
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 8.0, 0.0, 1.0))

	var is_mining_held: bool = false
	var has_mine_hit: bool = false
	var mine_hit_pos: Vector3 = Vector3.ZERO

	if can_control:
		var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		var move_dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

		var accel: float = 16.0 if is_on_floor() else (9.5 if jetpack_active else 6.0)
		if move_dir != Vector3.ZERO:
			velocity.x = lerpf(velocity.x, move_dir.x * GameConfig.PLAYER_WALK_SPEED, clampf(accel * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, move_dir.z * GameConfig.PLAYER_WALK_SPEED, clampf(accel * delta, 0.0, 1.0))
		else:
			var decel: float = 14.0 if is_on_floor() else 3.0
			velocity.x = lerpf(velocity.x, 0.0, clampf(decel * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(decel * delta, 0.0, 1.0))

		is_mining_held = Input.is_action_pressed("dig")
		if is_mining_held:
			dig_ray.force_raycast_update()
			if dig_ray.is_colliding():
				var col: Object = dig_ray.get_collider()
				if col is Node and ((col as Node).is_in_group("terrain") or (col as Node).is_in_group("ore_node")):
					has_mine_hit = true
					mine_hit_pos = dig_ray.get_collision_point()
			if _dig_cooldown <= 0.0:
				_try_dig()

		_update_recall_hold(delta)
		_update_aim_target()
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		if _recall_hold_time > 0.0:
			_recall_hold_time = 0.0
			recall_progress_changed.emit(0.0)
		_clear_aim_target()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	tool_view.update_view_model(delta, horiz_speed, is_on_floor(), is_mining_held, has_mine_hit, mine_hit_pos)

	move_and_slide()


func _update_camera_shake(delta: float) -> void:
	if _camera_shake > 0.001:
		camera.h_offset = randf_range(-_camera_shake, _camera_shake) * 0.32
		camera.v_offset = randf_range(-_camera_shake, _camera_shake) * 0.32
		_camera_shake = maxf(0.0, _camera_shake - delta * 1.4)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _update_recall_hold(delta: float) -> void:
	if Input.is_action_pressed("surface_recall"):
		_recall_hold_time += delta
		var ratio: float = clampf(_recall_hold_time / RECALL_HOLD_DURATION, 0.0, 1.0)
		recall_progress_changed.emit(ratio)
		if _recall_hold_time >= RECALL_HOLD_DURATION:
			_recall_hold_time = 0.0
			recall_progress_changed.emit(0.0)
			emergency_recall_triggered.emit()
	elif _recall_hold_time > 0.0:
		_recall_hold_time = 0.0
		recall_progress_changed.emit(0.0)


func _try_dig() -> void:
	if terrain_manager == null:
		return

	dig_ray.force_raycast_update()
	if not dig_ray.is_colliding():
		return

	var collider: Object = dig_ray.get_collider()
	if not (collider is Node):
		return

	var col_node: Node = collider as Node
	var hit_point: Vector3 = dig_ray.get_collision_point()
	var hit_normal: Vector3 = dig_ray.get_collision_normal()

	# Extraction directe d'un filon de minerai exposé
	if col_node.is_in_group("ore_node"):
		var ore: OreNode = col_node as OreNode
		_dig_cooldown = GameState.get_dig_interval()
		tool_view.trigger_swing()
		var status: String = ore.try_collect(self)
		if status == "collected":
			_spawn_burst(hit_point + hit_normal * 0.08, hit_normal, OreData.get_color(ore.ore_type), 10, false)
		elif status == "full" and _blocked_msg_cooldown <= 0.0:
			dig_feedback.emit("Sac à dos plein ! Remontez vendre au comptoir.", true)
			_blocked_msg_cooldown = 1.0
		return

	if not col_node.is_in_group("terrain"):
		return

	var dig_center: Vector3 = hit_point - hit_normal * 0.25
	var interval: float = GameState.get_dig_interval()
	var result: Dictionary = terrain_manager.dig_sphere(
		dig_center,
		GameState.get_dig_radius(),
		GameState.get_dig_strength() * interval * 3.5,
		GameState.tool_tier
	)

	_dig_cooldown = interval
	tool_view.trigger_swing()

	if bool(result["modified"]):
		var col: Color = terrain_manager.generator.get_surface_color(hit_point, hit_normal)
		_spawn_burst(hit_point + hit_normal * 0.08, hit_normal, col, 6, false)
	elif bool(result["blocked"]):
		_spawn_burst(hit_point + hit_normal * 0.08, hit_normal, Color(1.0, 0.72, 0.2), 9, true)
		if _blocked_msg_cooldown <= 0.0:
			var req_hardness: int = int(result["required_hardness"])
			if req_hardness >= 999:
				dig_feedback.emit("Zone protégée ou socle indestructible !", true)
			else:
				var tool_name: String = StrataData.get_required_tool_name(req_hardness)
				dig_feedback.emit("Roche trop dure ! Outil requis : %s" % tool_name, true)
			_blocked_msg_cooldown = 0.85


func _try_throw_dynamite() -> void:
	if _dynamite_cooldown > 0.0 or terrain_manager == null:
		return
	if not GameState.consume_dynamite():
		dig_feedback.emit("Aucune dynamite ! Achetez-en à la boutique du comptoir [E].", true)
		return

	_dynamite_cooldown = 0.45
	var parent_node: Node = entities_container if entities_container != null else get_parent()
	if parent_node == null:
		return

	var dyn: DynamiteProjectile = DYNAMITE_SCENE.instantiate() as DynamiteProjectile
	parent_node.add_child(dyn)

	var forward: Vector3 = -camera.global_transform.basis.z
	dyn.global_position = camera.global_position + forward * 0.72
	var throw_vel: Vector3 = forward * 13.5 + Vector3.UP * 3.0 + velocity * 0.35
	dyn.launch(terrain_manager, resource_spawner, self, throw_vel)


func _try_place_torch() -> void:
	if terrain_manager == null:
		return

	dig_ray.force_raycast_update()
	if not dig_ray.is_colliding():
		return

	var collider: Object = dig_ray.get_collider()
	if not (collider is Node) or not (collider as Node).is_in_group("terrain"):
		return

	if not GameState.consume_torch():
		dig_feedback.emit("Plus de torches ! Revenez au comptoir pour recharger.", true)
		return

	var hit_point: Vector3 = dig_ray.get_collision_point()
	var hit_normal: Vector3 = dig_ray.get_collision_normal()

	var parent_node: Node = torch_container if torch_container != null else get_parent()
	if parent_node == null:
		return

	var torch: WallTorch = TORCH_SCENE.instantiate() as WallTorch
	parent_node.add_child(torch)
	torch.place_on_surface(hit_point, hit_normal, terrain_manager)

	_cleanup_torch_list()
	_placed_torches.append(torch)
	while _placed_torches.size() > MAX_WORLD_TORCHES:
		var oldest: WallTorch = _placed_torches.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


func _cleanup_torch_list() -> void:
	var idx: int = _placed_torches.size() - 1
	while idx >= 0:
		if not is_instance_valid(_placed_torches[idx]):
			_placed_torches.remove_at(idx)
		idx -= 1


func _try_toggle_headlamp() -> void:
	if not GameState.toggle_headlamp():
		dig_feedback.emit("Lampe frontale verrouillée — Débloquez-la au comptoir [E].", true)


func _on_headlamp_changed(_unlocked: bool, _enabled: bool, _level: int) -> void:
	_sync_headlamp()


func _sync_headlamp() -> void:
	var is_on: bool = GameState.is_headlamp_unlocked() and GameState.headlamp_enabled
	headlamp_light.visible = is_on
	if is_on:
		headlamp_light.spot_range = GameState.get_headlamp_range()
		headlamp_light.spot_angle = GameState.get_headlamp_angle()
		headlamp_light.light_energy = GameState.get_headlamp_energy()


func _on_jetpack_fuel_depleted() -> void:
	dig_feedback.emit("Carburant jetpack épuisé ! Maintenez [R] pour rappeler en surface.", true)


func _update_aim_target() -> void:
	_aimed_chest = null
	var new_prompt: String = ""

	if dig_ray.is_colliding():
		var col: Object = dig_ray.get_collider()
		if col is Node:
			var col_node: Node = col as Node
			if col_node.is_in_group("treasure_chest"):
				var chest: TreasureChest = col_node as TreasureChest
				if chest.is_revealed and not chest.is_opened:
					_aimed_chest = chest
					new_prompt = "[E] Ouvrir le coffre au trésor"
			elif col_node.is_in_group("ore_node"):
				var ore: OreNode = col_node as OreNode
				if ore.is_revealed and not ore.is_collected:
					new_prompt = "%s — Clic gauche pour extraire" % ore.get_display_name()

	if new_prompt != _last_target_prompt:
		_last_target_prompt = new_prompt
		target_prompt_changed.emit(new_prompt)


func _clear_aim_target() -> void:
	_aimed_chest = null
	if not _last_target_prompt.is_empty():
		_last_target_prompt = ""
		target_prompt_changed.emit("")


func _setup_fx_resources() -> void:
	_spark_material = StandardMaterial3D.new()
	_spark_material.albedo_color = Color(1.0, 0.85, 0.35)
	_spark_material.emission_enabled = true
	_spark_material.emission = Color(1.0, 0.65, 0.15)
	_spark_material.emission_energy_multiplier = 4.0

	_debris_mesh = BoxMesh.new()
	_debris_mesh.size = Vector3(0.08, 0.08, 0.08)


func _spawn_burst(origin: Vector3, normal: Vector3, color: Color, count: int, is_spark: bool) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return

	var mat: StandardMaterial3D
	if is_spark:
		mat = _spark_material
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9

	for i: int in range(count):
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = _debris_mesh
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.scale = Vector3.ONE * (0.55 if is_spark else randf_range(0.7, 1.35))
		parent_node.add_child(p)
		p.global_position = origin + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1))

		var spread: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.2), randf_range(-1.0, 1.0))
		var vel: Vector3 = (normal * (3.8 if is_spark else 2.2) + spread * (2.6 if is_spark else 1.8))
		_active_particles.append({
			"node": p,
			"vel": vel,
			"life": 0.0,
			"max_life": 0.28 if is_spark else 0.45,
		})


func _update_particles(delta: float) -> void:
	if _active_particles.is_empty():
		return
	var idx: int = _active_particles.size() - 1
	while idx >= 0:
		var item: Dictionary = _active_particles[idx]
		var node: MeshInstance3D = item["node"]
		if not is_instance_valid(node):
			_active_particles.remove_at(idx)
			idx -= 1
			continue

		var life: float = float(item["life"]) + delta
		var max_life: float = float(item["max_life"])
		item["life"] = life

		if life >= max_life:
			node.queue_free()
			_active_particles.remove_at(idx)
		else:
			var vel: Vector3 = item["vel"]
			vel.y -= 13.0 * delta
			item["vel"] = vel
			node.global_position += vel * delta
			var ratio: float = 1.0 - (life / max_life)
			node.scale = Vector3.ONE * maxf(0.05, ratio)
		idx -= 1
