class_name MainWorld
extends Node3D

## Scène principale : orchestre le terrain Marching Cubes, la forêt,
## les minerais/coffres souterrains, l'avant-poste, l'éclairage, le joueur et l'UI.

const MINING_ROBOT_SCENE: PackedScene = preload("res://scenes/entities/mining_robot.tscn")
const AUTOMATION_MANAGER_SCRIPT: Script = preload("res://scripts/systems/automation_manager.gd")
const BUILD_PLACEMENT_SCRIPT: Script = preload("res://scripts/systems/build_placement_controller.gd")

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var lighting_manager: LightingManager = $LightingManager
@onready var terrain_manager: TerrainManager = $TerrainManager
@onready var surface_forest: SurfaceForest = $SurfaceForest
@onready var resource_spawner: ResourceSpawner = $ResourceSpawner
@onready var torches_container: Node3D = $Torches
@onready var entities_container: Node3D = $Entities
@onready var drones_container: Node3D = $Drones
@onready var outpost: Outpost = $Outpost
@onready var player: PlayerController = $Player
@onready var hud: HUD = $HUD
@onready var shop_ui: ShopUI = $ShopUI

var _current_target_prompt: String = ""
var _active_robots: Array[MiningRobot] = []
var _automation_manager: Node3D
var _build_controller: Node3D


func _ready() -> void:
	_ensure_input_actions()

	# Place l'avant-poste sur le plateau aplati
	var outpost_y: float = terrain_manager.get_surface_height(
		GameConfig.OUTPOST_POSITION.x,
		GameConfig.OUTPOST_POSITION.z
	)
	outpost.position = Vector3(GameConfig.OUTPOST_POSITION.x, outpost_y, GameConfig.OUTPOST_POSITION.z)

	# Génère la forêt procédurale sur le relief
	surface_forest.build_forest(terrain_manager)

	# Place le joueur dans la clairière face au comptoir
	player.position = _get_surface_spawn_pos()
	player.rotation.y = 0.0
	player.set_terrain_manager(terrain_manager)
	player.set_resource_spawner(resource_spawner)
	player.set_torch_container(torches_container)
	player.set_entities_container(entities_container)

	# Initialise les ressources souterraines (Fer, Or, Cobalt, Diamant, Coffres)
	resource_spawner.setup(terrain_manager, player)

	# Initialise les foreuses verticales (max 3), tapis roulants modulaires et pose manuelle
	_automation_manager = AUTOMATION_MANAGER_SCRIPT.new() as Node3D
	_automation_manager.name = "AutomationManager"
	add_child(_automation_manager)
	_automation_manager.call("setup", terrain_manager, resource_spawner, outpost)
	_automation_manager.connect("automation_feedback", _on_feedback)

	_build_controller = BUILD_PLACEMENT_SCRIPT.new() as Node3D
	_build_controller.name = "BuildPlacementController"
	add_child(_build_controller)
	_build_controller.call("setup", player, terrain_manager, outpost, _automation_manager)
	_build_controller.connect("build_feedback", _on_feedback)
	_build_controller.connect("build_mode_changed", _on_build_mode_changed)
	player.set_build_controller(_build_controller)

	# Initialise la transition dynamique d'obscurité en profondeur
	lighting_manager.setup(world_environment, sun_light, player, terrain_manager)

	# Connexion des signaux
	player.dig_feedback.connect(_on_feedback)
	player.cursor_mode_changed.connect(_on_cursor_mode_changed)
	player.recall_progress_changed.connect(_on_recall_progress_changed)
	player.emergency_recall_triggered.connect(_perform_emergency_recall)
	player.target_prompt_changed.connect(_on_target_prompt_changed)

	resource_spawner.resource_feedback.connect(_on_feedback)
	GameState.robots_changed.connect(_on_robots_changed)
	GameState.robot_sale_credited.connect(_on_robot_sale_credited)
	_sync_robots()

	outpost.player_entered_zone.connect(_refresh_prompt)
	outpost.player_exited_zone.connect(_refresh_prompt)
	outpost.recharge_zone_entered.connect(_on_recharge_zone_entered)
	outpost.shop_interaction_requested.connect(_open_outpost_shop)

	shop_ui.shop_closed.connect(_on_shop_closed)
	shop_ui.transaction_feedback.connect(_on_shop_transaction)

	hud.resume_requested.connect(_on_resume_requested)
	hud.recall_requested.connect(_perform_emergency_recall)


func _process(delta: float) -> void:
	var surface_y: float = terrain_manager.get_surface_height(player.global_position.x, player.global_position.z)
	var layer_id: int = terrain_manager.get_layer_at(player.global_position)
	hud.update_depth(player.global_position.y, surface_y, layer_id)

	var is_recharging: bool = player.jetpack.update_recharge(delta, outpost.is_player_in_recharge_zone)
	hud.set_recharging(is_recharging)


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_open:
		return
	if event.is_action_pressed("interact") and outpost.is_player_in_zone and player.is_mouse_captured():
		outpost.interact()
		get_viewport().set_input_as_handled()


func _get_surface_spawn_pos() -> Vector3:
	var spawn_x: float = GameConfig.PLAYER_SPAWN_XZ.x
	var spawn_z: float = GameConfig.PLAYER_SPAWN_XZ.y
	var spawn_y: float = terrain_manager.get_surface_height(spawn_x, spawn_z)
	return Vector3(spawn_x, spawn_y + 0.25, spawn_z)


func _perform_emergency_recall() -> void:
	var safe_pos: Vector3 = Vector3(
		GameConfig.OUTPOST_POSITION.x,
		terrain_manager.get_surface_height(GameConfig.OUTPOST_POSITION.x, GameConfig.OUTPOST_POSITION.z + 4.5) + 0.35,
		GameConfig.OUTPOST_POSITION.z + 4.5
	)
	player.teleport_to_surface(safe_pos)
	var lost_value: int = GameState.apply_emergency_recall_penalty()
	player.is_ui_open = false
	shop_ui.visible = false
	player.set_mouse_captured(true)
	if lost_value > 0:
		hud.show_feedback("Rappel d'urgence : retour en surface (sac vidé : -$%d)" % lost_value, true, 3.2)
	else:
		hud.show_feedback("Rappel d'urgence : retour devant le comptoir !", false, 2.5)


func _open_outpost_shop() -> void:
	if player.is_ui_open:
		return
	if is_instance_valid(_build_controller):
		_build_controller.call("exit_build_mode")
	player.is_ui_open = true
	player.set_mouse_captured(false)
	hud.set_pause_visible(false)
	hud.set_interact_prompt("")
	shop_ui.open_shop()


func _on_shop_closed() -> void:
	player.is_ui_open = false
	player.set_mouse_captured(true)
	_refresh_prompt()


func _on_shop_transaction(message: String, is_warning: bool) -> void:
	hud.show_feedback(message, is_warning, 2.6)


func _on_resume_requested() -> void:
	player.set_mouse_captured(true)


func _on_feedback(message: String, is_warning: bool) -> void:
	hud.show_feedback(message, is_warning, 2.4)


func _on_build_mode_changed(active: bool, selected_piece: int) -> void:
	hud.set_build_mode_status(active, selected_piece)


func _on_cursor_mode_changed(captured: bool) -> void:
	hud.set_pause_visible(not captured and not player.is_ui_open)


func _on_recall_progress_changed(ratio: float) -> void:
	hud.set_recall_progress(ratio)


func _on_target_prompt_changed(prompt: String) -> void:
	_current_target_prompt = prompt
	_refresh_prompt()


func _refresh_prompt() -> void:
	if player.is_ui_open:
		hud.set_interact_prompt("")
		return
	if not _current_target_prompt.is_empty():
		hud.set_interact_prompt(_current_target_prompt)
	elif outpost.is_player_in_zone:
		hud.set_interact_prompt("[E] Comptoir d'avant-poste (Vente & Boutique)")
	else:
		hud.set_interact_prompt("")


func _on_recharge_zone_entered() -> void:
	var refilled_torches: bool = GameState.refill_torches()
	if refilled_torches:
		hud.show_feedback("Torches rechargées à %d / %d !" % [GameState.torches, GameState.get_max_torches()], false, 1.8)


func _on_robots_changed(_active_count: int, _max_count: int, _total_earnings: int) -> void:
	_sync_robots()


func _sync_robots() -> void:
	var target_count: int = mini(GameState.robot_count, RobotConfig.MAX_ROBOTS)
	while _active_robots.size() < target_count:
		var idx: int = _active_robots.size()
		var robot: MiningRobot = MINING_ROBOT_SCENE.instantiate() as MiningRobot
		drones_container.add_child(robot)
		var slot_offset: Vector3 = RobotConfig.get_shop_arrival_offset(idx)
		var spawn_x: float = outpost.global_position.x + slot_offset.x
		var spawn_z: float = outpost.global_position.z + slot_offset.z
		var spawn_y: float = terrain_manager.get_surface_height(spawn_x, spawn_z) + 0.04
		robot.global_position = Vector3(spawn_x, spawn_y, spawn_z)
		robot.setup(idx, terrain_manager, resource_spawner, outpost, entities_container)
		TeleportVFX.spawn(entities_container, robot.global_position, true)
		_active_robots.append(robot)


func _on_robot_sale_credited(robot_id: int, items_sold: int, earned_value: int) -> void:
	hud.show_feedback(
		"Robot #%d : %d minerais vendus au comptoir (+$%d) !" % [robot_id + 1, items_sold, earned_value],
		false,
		2.6
	)


func _ensure_input_actions() -> void:
	var key_bindings: Dictionary = {
		"move_forward": [KEY_W, KEY_UP],
		"move_backward": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"place_torch": [KEY_F],
		"toggle_headlamp": [KEY_L],
		"interact": [KEY_E],
		"throw_dynamite": [KEY_G],
		"surface_recall": [KEY_R],
		"toggle_camera_view": [KEY_V],
		"toggle_build_mode": [KEY_B],
		"rotate_build": [KEY_T],
		"dismantle_build": [KEY_X],
		"build_slot_1": [KEY_1],
		"build_slot_2": [KEY_2],
		"build_slot_3": [KEY_3],
		"build_slot_4": [KEY_4],
		"build_slot_5": [KEY_5],
		"build_slot_6": [KEY_6],
		"pause": [KEY_ESCAPE],
	}

	for action_name: String in key_bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var keys: Array = key_bindings[action_name]
			for key_code: int in keys:
				var ev: InputEventKey = InputEventKey.new()
				ev.physical_keycode = key_code as Key
				InputMap.action_add_event(action_name, ev)

	if not InputMap.has_action("dig"):
		InputMap.add_action("dig")
	if InputMap.action_get_events("dig").is_empty():
		var dig_ev: InputEventMouseButton = InputEventMouseButton.new()
		dig_ev.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("dig", dig_ev)

	if InputMap.has_action("place_torch"):
		var has_rmb: bool = false
		for existing: InputEvent in InputMap.action_get_events("place_torch"):
			if existing is InputEventMouseButton and (existing as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
				has_rmb = true
				break
		if not has_rmb:
			var rmb_ev: InputEventMouseButton = InputEventMouseButton.new()
			rmb_ev.button_index = MOUSE_BUTTON_RIGHT
			InputMap.action_add_event("place_torch", rmb_ev)
