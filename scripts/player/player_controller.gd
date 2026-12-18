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
const PLAYER_MESH_BUILDER: Script = preload("res://scripts/player/player_mesh_builder.gd")
const MAX_WORLD_TORCHES: int = 48
const RECALL_HOLD_DURATION: float = 1.5
const BASE_FOV: float = 78.0
const JETPACK_FOV: float = 82.0
const THIRD_PERSON_ARM_LENGTH: float = 3.1
const THIRD_PERSON_SHOULDER_OFFSET: Vector3 = Vector3(0.42, 0.22, 0.0)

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
var build_controller: Node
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

# Corps 3D du joueur + bascule 1re / 3e personne [V]
var _is_third_person: bool = false
var _camera_spring: SpringArm3D
var _body_root: Node3D
var _body_head_pivot: Node3D
var _left_leg_pivot: Node3D
var _right_leg_pivot: Node3D
var _left_arm_pivot: Node3D
var _right_arm_pivot: Node3D
var _right_hand_socket: Node3D
var _jetpack_flames: Node3D
var _cobalt_crystals: Node3D
var _hip_dynamite: Node3D
var _hip_torch: Node3D
var _headlamp_lens_mat: StandardMaterial3D
var _tp_tool_tier: int = 0
var _tp_tool_level: int = 0
var _tp_weapon_id: String = ""
var _tp_weapon_muzzle: Node3D = null
var _walk_cycle: float = 0.0
var _tp_swing_timer: float = 0.0
var _body_anim_time: float = 0.0

# Santé & combat (HealthComponent attaché dynamiquement)
var health_component: HealthComponent
var _attack_cooldown: float = 0.0
var _combat_regen_delay: float = 0.0
var _shot_tracers: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25

	dig_ray.target_position = Vector3(0.0, 0.0, -GameConfig.BASE_DIG_RANGE)
	_setup_health_component()
	_setup_fx_resources()
	_setup_player_body_and_camera()

	jetpack.fuel_depleted.connect(_on_jetpack_fuel_depleted)
	GameState.headlamp_changed.connect(_on_headlamp_changed)
	GameState.backpack_changed.connect(_on_player_gear_changed_3)
	GameState.dynamite_changed.connect(_on_player_gear_changed_1)
	GameState.torches_changed.connect(_on_player_gear_changed_2)
	GameState.equipment_changed.connect(_sync_third_person_tool)
	EventBus.weapon_state_changed.connect(_on_weapon_state_changed)
	_sync_headlamp()
	_sync_player_gear_visuals()
	_sync_third_person_tool()
	_apply_camera_mode()
	camera.fov = GameSettings.base_fov


func set_terrain_manager(manager: TerrainManager) -> void:
	terrain_manager = manager


func set_resource_spawner(spawner: ResourceSpawner) -> void:
	resource_spawner = spawner


func set_torch_container(container: Node3D) -> void:
	torch_container = container


func set_entities_container(container: Node3D) -> void:
	entities_container = container


func set_build_controller(controller: Node) -> void:
	build_controller = controller


func _is_build_mode_active() -> bool:
	return build_controller != null and is_instance_valid(build_controller) and bool(build_controller.call("is_active"))


func set_mouse_captured(captured: bool) -> void:
	_mouse_captured = captured
	if captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_ensure_cursor_visible_deferred.call_deferred()
	cursor_mode_changed.emit(captured)


func _ensure_cursor_visible_deferred() -> void:
	if not _mouse_captured or is_ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)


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
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sens: float = GameConfig.MOUSE_SENSITIVITY * GameSettings.mouse_sensitivity_mult
		var y_sign: float = 1.0 if GameSettings.invert_y else -1.0
		rotate_y(-mm.relative.x * sens)
		_pitch = clampf(_pitch + mm.relative.y * sens * y_sign, deg_to_rad(-86.0), deg_to_rad(86.0))
		head.rotation.x = _pitch
		return

	if event.is_action_pressed("toggle_build_mode"):
		if build_controller != null and is_instance_valid(build_controller):
			build_controller.call("toggle_build_mode")
		return

	if _handle_build_slot_input(event):
		return

	if _is_build_mode_active():
		if event.is_action_pressed("rotate_build"):
			build_controller.call("rotate_preview", 1)
			return
		if event.is_action_pressed("dismantle_build"):
			build_controller.call("try_dismantle_or_cancel", false)
			return
		if event is InputEventMouseButton:
			var mb_build: InputEventMouseButton = event as InputEventMouseButton
			if mb_build.pressed:
				if mb_build.button_index == MOUSE_BUTTON_LEFT:
					build_controller.call("try_place_current")
					return
				elif mb_build.button_index == MOUSE_BUTTON_RIGHT:
					build_controller.call("try_dismantle_or_cancel", true)
					return
				elif mb_build.button_index == MOUSE_BUTTON_WHEEL_UP:
					build_controller.call("rotate_preview", 1)
					return
				elif mb_build.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					build_controller.call("rotate_preview", -1)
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

	if event.is_action_pressed("toggle_camera_view"):
		_toggle_camera_view()
		return

	if event.is_action_pressed("holster_weapon"):
		GameState.toggle_weapon_holster()
		return

	if event.is_action_pressed("cycle_weapon"):
		GameState.cycle_weapon()
		return

	if event.is_action_pressed("weapon_slot_1"):
		GameState.equip_weapon("knife")
		return

	if event.is_action_pressed("weapon_slot_2"):
		GameState.equip_weapon("sword")
		return

	if event.is_action_pressed("weapon_slot_3"):
		GameState.equip_weapon("pistol")
		return

	if event.is_action_pressed("interact") and is_instance_valid(_aimed_chest) and not _aimed_chest.is_opened:
		_aimed_chest.interact_open()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_update_particles(delta)
	_update_shot_tracers(delta)
	_update_camera_shake(delta)

	if _dig_cooldown > 0.0:
		_dig_cooldown -= delta
	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta
	if _blocked_msg_cooldown > 0.0:
		_blocked_msg_cooldown -= delta
	if _dynamite_cooldown > 0.0:
		_dynamite_cooldown -= delta
	if _combat_regen_delay > 0.0:
		_combat_regen_delay = maxf(0.0, _combat_regen_delay - delta)
	elif health_component != null and not health_component.is_dead and health_component.current_health < health_component.max_health:
		health_component.heal(2.5 * delta)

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
		var walk_speed: float = GameConfig.PLAYER_WALK_SPEED * GameState.get_rest_speed_multiplier()
		if move_dir != Vector3.ZERO:
			velocity.x = lerpf(velocity.x, move_dir.x * walk_speed, clampf(accel * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, move_dir.z * walk_speed, clampf(accel * delta, 0.0, 1.0))
		else:
			var decel: float = 14.0 if is_on_floor() else 3.0
			velocity.x = lerpf(velocity.x, 0.0, clampf(decel * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(decel * delta, 0.0, 1.0))

		var active_weapon: WeaponData = GameState.get_active_weapon_data()
		var action_held: bool = Input.is_action_pressed("dig") and not _is_build_mode_active()
		if action_held:
			if active_weapon != null:
				if _attack_cooldown <= 0.0:
					_perform_weapon_attack(active_weapon)
			else:
				is_mining_held = true
				dig_ray.force_raycast_update()
				if dig_ray.is_colliding():
					var col: Object = dig_ray.get_collider()
					if col is Node and ((col as Node).is_in_group("terrain") or (col as Node).is_in_group("ore_node")):
						has_mine_hit = true
						mine_hit_pos = dig_ray.get_collision_point()
				if _dig_cooldown <= 0.0:
					if not _try_tool_melee_mob():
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
	_update_player_body_animation(delta, horiz_speed, is_on_floor(), jetpack_active, is_mining_held)
	_update_camera_rig(delta)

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
		_tp_swing_timer = 0.28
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
		GameState.equipped_tool_tier
	)

	_dig_cooldown = interval
	tool_view.trigger_swing()
	_tp_swing_timer = 0.28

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


func _handle_build_slot_input(event: InputEvent) -> bool:
	# En mode Construction [B] : les touches 1..6 sélectionnent uniquement les pièces en stock
	if _is_build_mode_active():
		for slot_idx: int in range(6):
			if event.is_action_pressed("build_slot_%d" % (slot_idx + 1)):
				build_controller.call("select_piece", slot_idx)
				return true
		return false

	# Hors mode Construction : les touches 1..5 sélectionnent uniquement les outils déjà débloqués
	for slot_idx: int in range(5):
		if event.is_action_pressed("build_slot_%d" % (slot_idx + 1)):
			GameState.select_equipped_tool(slot_idx + 1)
			return true
	return false


func _on_headlamp_changed(_unlocked: bool, _enabled: bool, _level: int) -> void:
	_sync_headlamp()


func _sync_headlamp() -> void:
	var is_on: bool = GameState.is_headlamp_unlocked() and GameState.headlamp_enabled
	headlamp_light.visible = is_on
	if is_on:
		headlamp_light.spot_range = GameState.get_headlamp_range()
		headlamp_light.spot_angle = GameState.get_headlamp_angle()
		headlamp_light.light_energy = GameState.get_headlamp_energy()
	if _headlamp_lens_mat != null:
		_headlamp_lens_mat.emission_energy_multiplier = 6.5 if is_on else 0.35


# ==============================================================================
# CORPS 3D DU JOUEUR, ANIMATIONS & CAMÉRA 1RE / 3E PERSONNE [V]
# ==============================================================================

func _setup_player_body_and_camera() -> void:
	# SpringArm3D pour la vue 3e personne (évite tout passage dans les parois)
	_camera_spring = SpringArm3D.new()
	_camera_spring.name = "ThirdPersonSpringArm"
	_camera_spring.collision_mask = 3 # Terrain (1) + Avant-poste (2)
	_camera_spring.spring_length = 0.0
	_camera_spring.margin = 0.22
	_camera_spring.add_excluded_object(get_rid())
	head.add_child(_camera_spring)

	var parts: Dictionary = PLAYER_MESH_BUILDER.call("build_player", self) as Dictionary
	_body_root = parts["root"] as Node3D
	_body_head_pivot = parts["head"] as Node3D
	_left_leg_pivot = parts["left_leg"] as Node3D
	_right_leg_pivot = parts["right_leg"] as Node3D
	_left_arm_pivot = parts["left_arm"] as Node3D
	_right_arm_pivot = parts["right_arm"] as Node3D
	_right_hand_socket = parts["right_hand_socket"] as Node3D
	_jetpack_flames = parts["jetpack_flames"] as Node3D
	_cobalt_crystals = parts["cobalt_crystals"] as Node3D
	_hip_dynamite = parts["dynamite_node"] as Node3D
	_hip_torch = parts["torch_node"] as Node3D
	_headlamp_lens_mat = parts["headlamp_mat"] as StandardMaterial3D


func _toggle_camera_view() -> void:
	_is_third_person = not _is_third_person
	_apply_camera_mode()
	var mode_txt: String = "Caméra 3e personne [V]" if _is_third_person else "Caméra 1re personne [V]"
	dig_feedback.emit(mode_txt, false)


func _apply_camera_mode() -> void:
	if is_instance_valid(_body_root):
		_body_root.visible = _is_third_person
	if is_instance_valid(tool_view):
		tool_view.visible = not _is_third_person

	if is_instance_valid(_camera_spring) and is_instance_valid(camera):
		if _is_third_person:
			if camera.get_parent() != _camera_spring:
				camera.reparent(_camera_spring, false)
			_camera_spring.position = THIRD_PERSON_SHOULDER_OFFSET
			_camera_spring.spring_length = THIRD_PERSON_ARM_LENGTH
			camera.position = Vector3.ZERO
			camera.rotation = Vector3.ZERO
		else:
			if camera.get_parent() != head:
				camera.reparent(head, false)
			_camera_spring.position = Vector3.ZERO
			_camera_spring.spring_length = 0.0
			camera.position = Vector3.ZERO
			camera.rotation = Vector3.ZERO


func _update_camera_rig(_delta: float) -> void:
	if not is_instance_valid(dig_ray):
		return
	var extra_dist: float = camera.global_position.distance_to(head.global_position) if _is_third_person else 0.0
	dig_ray.target_position = Vector3(0.0, 0.0, -(GameConfig.BASE_DIG_RANGE + extra_dist))


func _update_player_body_animation(
	delta: float,
	horiz_speed: float,
	on_floor: bool,
	jetpack_active: bool,
	is_mining_held: bool
) -> void:
	_body_anim_time += delta
	if _tp_swing_timer > 0.0:
		_tp_swing_timer = maxf(0.0, _tp_swing_timer - delta)

	if not _is_third_person or not is_instance_valid(_body_root):
		return

	if is_instance_valid(_body_head_pivot):
		_body_head_pivot.rotation.x = clampf(_pitch * 0.55, deg_to_rad(-38.0), deg_to_rad(38.0))

	# Cycle de marche / vol
	var target_l_leg: float = 0.0
	var target_r_leg: float = 0.0
	var target_l_arm: float = 0.0
	var target_r_arm: float = 0.0

	if not on_floor:
		target_l_leg = 0.24
		target_r_leg = -0.18
		target_l_arm = -0.25
		target_r_arm = 0.35
	elif horiz_speed > 0.35:
		_walk_cycle += delta * (horiz_speed * 2.1)
		var stride: float = sin(_walk_cycle) * clampf(horiz_speed / GameConfig.PLAYER_WALK_SPEED, 0.25, 1.0)
		target_l_leg = stride * 0.58
		target_r_leg = -stride * 0.58
		target_l_arm = -stride * 0.42
		target_r_arm = stride * 0.32

	# Bras droit tendu / animé pour tenir l'outil et frapper au minage
	if is_mining_held or _tp_swing_timer > 0.0:
		var swing_wave: float = sin(_body_anim_time * 16.0) * 0.52
		target_r_arm = 0.95 + _pitch * 0.55 + swing_wave
	else:
		target_r_arm = maxf(target_r_arm, 0.48 + _pitch * 0.25)

	var blend: float = clampf(delta * 14.0, 0.0, 1.0)
	if is_instance_valid(_left_leg_pivot):
		_left_leg_pivot.rotation.x = lerpf(_left_leg_pivot.rotation.x, target_l_leg, blend)
	if is_instance_valid(_right_leg_pivot):
		_right_leg_pivot.rotation.x = lerpf(_right_leg_pivot.rotation.x, target_r_leg, blend)
	if is_instance_valid(_left_arm_pivot):
		_left_arm_pivot.rotation.x = lerpf(_left_arm_pivot.rotation.x, target_l_arm, blend)
	if is_instance_valid(_right_arm_pivot):
		_right_arm_pivot.rotation.x = lerpf(_right_arm_pivot.rotation.x, target_r_arm, blend)

	# Flammes du jetpack dorsal lors de la poussée
	if is_instance_valid(_jetpack_flames):
		_jetpack_flames.visible = jetpack_active
		if jetpack_active:
			var flicker: float = 0.85 + sin(_body_anim_time * 48.0) * 0.28
			_jetpack_flames.scale = Vector3(1.0, flicker, 1.0)


func _on_player_gear_changed_1(_v: int) -> void:
	_sync_player_gear_visuals()


func _on_player_gear_changed_2(_a: int, _b: int) -> void:
	_sync_player_gear_visuals()


func _on_player_gear_changed_3(_u: int, _c: int, _v: int) -> void:
	_sync_player_gear_visuals()


func _sync_player_gear_visuals() -> void:
	if is_instance_valid(_hip_dynamite):
		_hip_dynamite.visible = GameState.dynamite_count > 0
	if is_instance_valid(_hip_torch):
		_hip_torch.visible = GameState.torches > 0
	if is_instance_valid(_cobalt_crystals):
		var used: float = float(GameState.get_backpack_used_weight())
		var cap: float = maxf(1.0, float(GameState.get_backpack_capacity()))
		var ratio: float = clampf(used / cap, 0.0, 1.0)
		_cobalt_crystals.visible = used > 0.0
		_cobalt_crystals.scale = Vector3.ONE * lerpf(0.35, 1.15, ratio)


func _sync_third_person_tool() -> void:
	if not is_instance_valid(_right_hand_socket):
		return
	var active_weapon: WeaponData = GameState.get_active_weapon_data()
	var target_weapon_id: String = active_weapon.weapon_id if active_weapon != null else ""
	var target_tier: int = GameState.equipped_tool_tier
	var target_level: int = maxi(1, GameState.get_tool_level(target_tier))
	if _tp_weapon_id == target_weapon_id and _tp_tool_tier == target_tier and _tp_tool_level == target_level:
		return
	_tp_weapon_id = target_weapon_id
	_tp_weapon_muzzle = null
	_tp_tool_tier = target_tier
	_tp_tool_level = target_level

	for child: Node in _right_hand_socket.get_children():
		_right_hand_socket.remove_child(child)
		child.queue_free()

	var holder: Node3D = Node3D.new()
	holder.name = "ThirdPersonToolHolder"
	_right_hand_socket.add_child(holder)

	if active_weapon != null:
		_build_third_person_weapon(holder, active_weapon)
		return

	var parts: Dictionary = ToolModelLoader.instantiate_tool(holder, target_tier, target_level, false)
	var is_glb: bool = bool(parts["is_glb"])
	var tool_root: Node3D = parts["root"] as Node3D

	if is_glb:
		match target_tier:
			1:
				holder.basis = Basis(Vector3.RIGHT, deg_to_rad(14.0))
				holder.scale = Vector3.ONE * 0.82
			2:
				holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-18.0))
				holder.scale = Vector3.ONE * 0.85
			3:
				holder.basis = Basis.IDENTITY
				holder.scale = Vector3.ONE * 0.76
			_:
				holder.basis = Basis.IDENTITY
				holder.scale = Vector3.ONE * 0.80
	else:
		match target_tier:
			1:
				holder.basis = Basis(Vector3.RIGHT, deg_to_rad(100.0)) * Basis(Vector3.UP, PI)
				holder.scale = Vector3.ONE * 0.82
				tool_root.position = Vector3(0.0, -0.78, 0.0)
			2:
				holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-18.0)) * Basis(Vector3.UP, PI * 0.5)
				holder.scale = Vector3.ONE * 0.85
				tool_root.position = Vector3(0.0, -0.34, 0.0)
			3:
				holder.basis = Basis(Vector3.RIGHT, PI * 0.5)
				holder.scale = Vector3.ONE * 0.72
				tool_root.position = Vector3(0.0, -0.68, 0.0)
			_:
				holder.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI)
				holder.scale = Vector3.ONE * 0.78
				tool_root.position = Vector3(0.0, -0.66, 0.0)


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


# ==============================================================================
# SANTÉ (HealthComponent), COMBAT MÊLÉE / DISTANCE & EFFETS DE TIR
# ==============================================================================

func _setup_health_component() -> void:
	health_component = HealthComponent.new()
	health_component.name = "HealthComponent"
	health_component.max_health = 100.0
	health_component.invulnerability_duration = 0.25
	add_child(health_component)
	health_component.health_changed.connect(_on_health_changed)
	health_component.damaged.connect(_on_health_damaged)
	health_component.died.connect(_on_health_died)
	health_component.initialize(100.0)


func apply_damage(amount: float, attacker: Node = null) -> void:
	if health_component == null:
		return
	var dealt: float = health_component.apply_damage(amount, attacker)
	if dealt > 0.0:
		_combat_regen_delay = 5.0


func heal_full() -> void:
	if health_component != null:
		health_component.reset_full()


func _on_health_changed(current: float, maximum: float) -> void:
	EventBus.player_health_changed.emit(current, maximum)


func _on_health_damaged(amount: float, attacker: Node) -> void:
	EventBus.player_damaged.emit(amount, attacker)


func _on_health_died(killer: Node) -> void:
	EventBus.player_died.emit(killer)


func _on_weapon_state_changed(_weapon_data: WeaponData, _is_drawn: bool) -> void:
	_sync_third_person_tool()


func _try_tool_melee_mob() -> bool:
	if _attack_cooldown > 0.0:
		return false
	var melee_range: float = 3.3
	var hit: Dictionary = _raycast_combat(melee_range)
	var mob: Node = null
	var hit_pos: Vector3 = Vector3.ZERO
	var hit_normal: Vector3 = Vector3.UP

	if not hit.is_empty():
		var col: Object = hit.get("collider", null)
		if col is Node and (col as Node).is_in_group("damageable"):
			mob = col as Node
			hit_pos = hit["position"] as Vector3
			hit_normal = hit["normal"] as Vector3

	if mob == null:
		mob = _find_melee_cone_mob(melee_range, 0.90)
		if mob is Node3D:
			hit_pos = (mob as Node3D).global_position + Vector3(0.0, 0.95, 0.0)
			hit_normal = -(-camera.global_transform.basis.z)

	if mob == null:
		return false

	var dmg: float = GameState.get_tool_melee_damage()
	var forward: Vector3 = -camera.global_transform.basis.z
	var knockback: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized() * 4.0
	if mob.has_method("take_damage"):
		mob.call("take_damage", dmg, self, knockback)
	_attack_cooldown = maxf(0.32, GameState.get_dig_interval() * 4.5)
	_dig_cooldown = _attack_cooldown
	tool_view.trigger_swing()
	_tp_swing_timer = 0.28
	_spawn_burst(hit_pos, hit_normal, Color(0.95, 0.24, 0.22), 7, false)
	return true


func _perform_weapon_attack(weapon: WeaponData) -> void:
	_attack_cooldown = weapon.attack_cooldown
	tool_view.trigger_swing()
	_tp_swing_timer = 0.26

	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z.normalized()
	var hit: Dictionary = _raycast_combat(weapon.attack_range)
	var end_pos: Vector3 = origin + forward * weapon.attack_range
	var hit_mob: Node = null
	var hit_normal: Vector3 = -forward

	if not hit.is_empty():
		end_pos = hit["position"] as Vector3
		hit_normal = hit["normal"] as Vector3
		var col: Object = hit.get("collider", null)
		if col is Node and (col as Node).is_in_group("damageable"):
			hit_mob = col as Node

	if weapon.weapon_type == WeaponData.WeaponType.MELEE and hit_mob == null:
		hit_mob = _find_melee_cone_mob(weapon.attack_range, 0.85)
		if hit_mob is Node3D:
			end_pos = (hit_mob as Node3D).global_position + Vector3(0.0, 0.95, 0.0)

	if hit_mob != null and hit_mob.has_method("take_damage"):
		var kb_force: float = 5.5 if weapon.weapon_type == WeaponData.WeaponType.MELEE else 3.2
		var kb: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized() * kb_force
		hit_mob.call("take_damage", weapon.damage, self, kb)
		_spawn_burst(end_pos, hit_normal, Color(0.95, 0.22, 0.22), 9, false)
	elif not hit.is_empty() and weapon.weapon_type == WeaponData.WeaponType.RANGED:
		_spawn_burst(end_pos + hit_normal * 0.05, hit_normal, Color(1.0, 0.78, 0.30), 6, true)

	if weapon.weapon_type == WeaponData.WeaponType.RANGED:
		add_camera_shake(0.07)
		var muzzle_pos: Vector3
		if not _is_third_person and is_instance_valid(tool_view):
			muzzle_pos = tool_view.get_weapon_muzzle_position()
		elif is_instance_valid(_tp_weapon_muzzle):
			muzzle_pos = _tp_weapon_muzzle.global_position
		else:
			muzzle_pos = camera.global_position + forward * 0.65 + camera.global_transform.basis.x * 0.22
		_spawn_pistol_tracer(muzzle_pos, end_pos)


func _raycast_combat(max_dist: float) -> Dictionary:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var extra: float = camera.global_position.distance_to(head.global_position) if _is_third_person else 0.0
	var forward: Vector3 = -camera.global_transform.basis.z.normalized()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin,
		origin + forward * (max_dist + extra),
		35 # Terrain (1) + Structures (2) + Mobs (32)
	)
	query.exclude = [get_rid()]
	return space_state.intersect_ray(query)


func _find_melee_cone_mob(max_range: float, min_dot: float) -> Node:
	var origin: Vector3 = head.global_position
	var forward: Vector3 = -camera.global_transform.basis.z.normalized()
	var best_mob: Node = null
	var best_dist: float = max_range
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	for node: Node in get_tree().get_nodes_in_group("damageable"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var target_pos: Vector3 = (node as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
		var to_mob: Vector3 = target_pos - origin
		var d: float = to_mob.length()
		if d > best_dist or d < 0.05:
			continue
		if forward.dot(to_mob / d) < min_dot:
			continue
		# Vérifie qu'aucun mur/rocher ne sépare le joueur du mob
		var los_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target_pos, 3)
		los_q.exclude = [get_rid()]
		if not space_state.intersect_ray(los_q).is_empty():
			continue
		best_dist = d
		best_mob = node
	return best_mob


func _spawn_pistol_tracer(from_pos: Vector3, to_pos: Vector3) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var dist: float = from_pos.distance_to(to_pos)
	if dist < 0.1:
		return

	var pivot: Node3D = Node3D.new()
	pivot.top_level = true
	parent_node.add_child(pivot)
	var dir: Vector3 = (to_pos - from_pos) / dist
	var safe_up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	pivot.look_at_from_position(from_pos, to_pos, safe_up)

	var inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.016
	cyl.bottom_radius = 0.016
	cyl.height = dist
	cyl.radial_segments = 6
	inst.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.36)
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inst.position = Vector3(0.0, 0.0, -dist * 0.5)
	pivot.add_child(inst)

	_shot_tracers.append({"node": pivot, "life": 0.08})


func _update_shot_tracers(delta: float) -> void:
	var idx: int = _shot_tracers.size() - 1
	while idx >= 0:
		var item: Dictionary = _shot_tracers[idx]
		var life: float = float(item["life"]) - delta
		item["life"] = life
		if life <= 0.0:
			var n: Node3D = item["node"] as Node3D
			if is_instance_valid(n):
				n.queue_free()
			_shot_tracers.remove_at(idx)
		idx -= 1


func _build_third_person_weapon(holder: Node3D, weapon: WeaponData) -> void:
	var parts: Dictionary = ToolModelLoader.instantiate_weapon(holder, weapon, false)
	if bool(parts["is_glb"]):
		_tp_weapon_muzzle = parts["muzzle"] as Node3D
		match weapon.weapon_id:
			"knife":
				holder.basis = Basis.IDENTITY
				holder.scale = Vector3.ONE * 1.15
			"sword":
				holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-24.0))
				holder.scale = Vector3.ONE * 0.92
			_:
				holder.basis = Basis.IDENTITY
				holder.scale = Vector3.ONE * 1.15
		return

	_build_third_person_weapon_placeholder(holder, weapon)


func _build_third_person_weapon_placeholder(holder: Node3D, weapon: WeaponData) -> void:
	var root: Node3D = Node3D.new()
	root.name = "VisualPlaceholder"
	holder.add_child(root)

	var mat_body: StandardMaterial3D = StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.16, 0.18, 0.21)
	mat_body.metallic = 0.65
	mat_body.roughness = 0.35

	var mat_accent: StandardMaterial3D = StandardMaterial3D.new()
	mat_accent.albedo_color = weapon.accent_color
	mat_accent.roughness = 0.38

	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	match weapon.weapon_id:
		"knife":
			box.size = Vector3(0.035, 0.055, 0.34)
			inst.position = Vector3(0.0, 0.0, -0.15)
		"sword":
			box.size = Vector3(0.045, 0.075, 0.92)
			inst.position = Vector3(0.0, 0.0, -0.44)
		_:
			box.size = Vector3(0.055, 0.14, 0.28)
			inst.position = Vector3(0.0, 0.04, -0.12)
	inst.mesh = box
	inst.material_override = mat_body
	root.add_child(inst)

	var guard_inst: MeshInstance3D = MeshInstance3D.new()
	var gbox: BoxMesh = BoxMesh.new()
	gbox.size = Vector3(0.12 if weapon.weapon_id == "sword" else 0.07, 0.06, 0.05)
	guard_inst.mesh = gbox
	guard_inst.material_override = mat_accent
	guard_inst.position = Vector3(0.0, 0.0, -0.04)
	root.add_child(guard_inst)
