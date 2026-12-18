class_name MainWorld
extends Node3D

## Scène principale : orchestre la plaine Marching Cubes (180x180 m), les murs
## d'enceinte et le dôme monolithique en verre, la Trémie Murale des Geôliers (Nord),
## la Cabane de refuge / Safe Zone (Sud), la forêt, les minerais, l'éclairage,
## le joueur, l'écran d'accueil, le HUD, la boutique et les modales.

const MINING_ROBOT_SCENE: PackedScene = preload("res://scenes/entities/mining_robot.tscn")
const AUTOMATION_MANAGER_SCRIPT: Script = preload("res://scripts/systems/automation_manager.gd")
const BUILD_PLACEMENT_SCRIPT: Script = preload("res://scripts/systems/build_placement_controller.gd")
const CONFIRM_QUIT_MODAL_SCRIPT: Script = preload("res://scripts/ui/confirm_quit_modal.gd")

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var lighting_manager: LightingManager = $LightingManager
@onready var terrain_manager: TerrainManager = $TerrainManager
@onready var perimeter_enclosure: PerimeterEnclosure = $PerimeterEnclosure
@onready var surface_forest: SurfaceForest = $SurfaceForest
@onready var resource_spawner: ResourceSpawner = $ResourceSpawner
@onready var torches_container: Node3D = $Torches
@onready var entities_container: Node3D = $Entities
@onready var drones_container: Node3D = $Drones
@onready var jailer_chute: JailerChute = $JailerChute
@onready var safe_zone_cabin: SafeZoneCabin = $SafeZoneCabin
@onready var player: PlayerController = $Player
@onready var menu_miner_avatar: MenuMinerAvatar = $MenuMinerAvatar
@onready var menu_camera: Camera3D = $MenuCamera
@onready var hud: HUD = $HUD
@onready var shop_ui: ShopUI = $ShopUI
@onready var main_menu: MainMenu = $MainMenu
@onready var stats_modal: StatsModal = $StatsModal
@onready var settings_modal: SettingsModal = $SettingsModal
@onready var how_to_play_modal: HowToPlayModal = $HowToPlayModal

var _current_target_prompt: String = ""
var _current_cabin_prompt: String = ""
var _active_robots: Array[MiningRobot] = []
var _automation_manager: Node3D
var _build_controller: Node3D
var _day_night_manager: DayNightManager
var _security_manager: SecurityAndMobManager
var _confirm_quit_modal: CanvasLayer
var _in_main_menu: bool = true
var _menu_cam_time: float = 0.0
var _modal_return_target: String = "" # "menu" ou "pause"


func _ready() -> void:
	_ensure_input_actions()

	# Construit les murs d'enceinte monumentaux alignés sur l'assise périphérique
	var perimeter_y: float = terrain_manager.get_surface_height(
		GameConfig.CHUTE_POSITION.x,
		GameConfig.CHUTE_POSITION.z
	)
	perimeter_enclosure.build_enclosure(perimeter_y)

	# Encastre la Trémie Murale des Geôliers au centre du mur d'enceinte Nord
	jailer_chute.position = Vector3(GameConfig.CHUTE_POSITION.x, perimeter_y, GameConfig.CHUTE_POSITION.z)

	# Place la Cabane de refuge (Safe Zone) dans l'angle Sud-Est, posée proprement
	# au-dessus de la terrasse plate (CABIN_TERRACE_Y + CABIN_BASE_Y_OFFSET) et orientée vers le centre
	safe_zone_cabin.position = Vector3(
		GameConfig.CABIN_POSITION.x,
		GameConfig.CABIN_TERRACE_Y + GameConfig.CABIN_BASE_Y_OFFSET,
		GameConfig.CABIN_POSITION.z
	)
	safe_zone_cabin.rotation.y = GameConfig.CABIN_YAW

	# Place l'avatar du mineur sur le parvis devant la Trémie (cadré dans les 2/3 droits du menu)
	var miner_x: float = GameConfig.CHUTE_POSITION.x + 1.55
	var miner_z: float = GameConfig.CHUTE_POSITION.z + 6.8
	var miner_y: float = terrain_manager.get_surface_height(miner_x, miner_z)
	menu_miner_avatar.position = Vector3(miner_x, miner_y, miner_z)
	menu_miner_avatar.rotation.y = deg_to_rad(-20.0)

	# Génère la forêt procédurale sur le relief à l'intérieur de l'enclos
	surface_forest.build_forest(terrain_manager)

	# Place le joueur face à la Trémie Murale des Geôliers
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
	_automation_manager.call("setup", terrain_manager, resource_spawner, jailer_chute)
	_automation_manager.connect("automation_feedback", _on_feedback)

	_build_controller = BUILD_PLACEMENT_SCRIPT.new() as Node3D
	_build_controller.name = "BuildPlacementController"
	add_child(_build_controller)
	_build_controller.call("setup", player, terrain_manager, jailer_chute, _automation_manager)
	_build_controller.connect("build_feedback", _on_feedback)
	_build_controller.connect("build_mode_changed", _on_build_mode_changed)
	player.set_build_controller(_build_controller)

	# Initialise le cycle Jour/Nuit, la sécurité (gardes/miradors) et les mobs nocturnes
	_day_night_manager = DayNightManager.new()
	_day_night_manager.name = "DayNightManager"
	add_child(_day_night_manager)

	# Initialise la transition dynamique d'obscurité en profondeur + cycle Jour/Nuit
	lighting_manager.setup(world_environment, sun_light, player, terrain_manager)
	lighting_manager.set_day_night_manager(_day_night_manager)
	GameSettings.settings_changed.connect(_apply_graphics_to_world)
	_apply_graphics_to_world()

	_security_manager = SecurityAndMobManager.new()
	_security_manager.name = "SecurityAndMobManager"
	add_child(_security_manager)
	_security_manager.setup(terrain_manager, player, _day_night_manager.is_night)

	EventBus.player_arrested.connect(_on_player_arrested)
	EventBus.player_died.connect(_on_player_died)
	EventBus.mob_killed.connect(_on_mob_killed)

	# Connexion des signaux joueur / ressources / trémie murale / boutique
	player.dig_feedback.connect(_on_feedback)
	player.cursor_mode_changed.connect(_on_cursor_mode_changed)
	player.recall_progress_changed.connect(_on_recall_progress_changed)
	player.emergency_recall_triggered.connect(_perform_emergency_recall)
	player.target_prompt_changed.connect(_on_target_prompt_changed)

	resource_spawner.resource_feedback.connect(_on_feedback)
	GameState.robots_changed.connect(_on_robots_changed)
	GameState.robot_sale_credited.connect(_on_robot_sale_credited)
	_sync_robots()

	jailer_chute.player_entered_zone.connect(_refresh_prompt)
	jailer_chute.player_exited_zone.connect(_refresh_prompt)
	jailer_chute.recharge_zone_entered.connect(_on_recharge_zone_entered)
	jailer_chute.delivery_terminal_requested.connect(_open_delivery_terminal)

	safe_zone_cabin.player_entered_safe_zone.connect(_on_safe_zone_entered)
	safe_zone_cabin.player_exited_safe_zone.connect(_on_safe_zone_exited)
	safe_zone_cabin.cabin_feedback.connect(_on_feedback)

	shop_ui.shop_closed.connect(_on_shop_closed)
	shop_ui.transaction_feedback.connect(_on_shop_transaction)
	shop_ui.sale_completed.connect(_on_sale_completed)

	# Connexion HUD & Pause
	hud.resume_requested.connect(_on_resume_requested)
	hud.recall_requested.connect(_perform_emergency_recall)
	hud.shop_requested.connect(_open_delivery_terminal)
	hud.stats_requested.connect(func() -> void: _open_shared_modal(stats_modal, "pause"))
	hud.settings_requested.connect(func() -> void: _open_shared_modal(settings_modal, "pause"))
	hud.how_to_play_requested.connect(func() -> void: _open_shared_modal(how_to_play_modal, "pause"))
	hud.main_menu_requested.connect(_enter_main_menu)
	hud.quit_requested.connect(_on_quit_requested)

	# Connexion Écran d'accueil & modales partagées
	main_menu.play_requested.connect(_start_or_resume_from_menu)
	main_menu.new_game_requested.connect(_start_new_game)
	main_menu.stats_requested.connect(func() -> void: _open_shared_modal(stats_modal, "menu"))
	main_menu.settings_requested.connect(func() -> void: _open_shared_modal(settings_modal, "menu"))
	main_menu.how_to_play_requested.connect(func() -> void: _open_shared_modal(how_to_play_modal, "menu"))
	main_menu.quit_requested.connect(_on_quit_requested)

	stats_modal.closed.connect(_on_shared_modal_closed)
	settings_modal.closed.connect(_on_shared_modal_closed)
	how_to_play_modal.closed.connect(_on_shared_modal_closed)

	_confirm_quit_modal = CONFIRM_QUIT_MODAL_SCRIPT.new() as CanvasLayer
	_confirm_quit_modal.name = "ConfirmQuitModal"
	add_child(_confirm_quit_modal)
	_confirm_quit_modal.connect("confirmed", _on_quit_confirmed)
	_confirm_quit_modal.connect("cancelled", _on_quit_cancelled)

	# Démarre proprement sur l'écran d'accueil face à la Trémie Murale et au mineur
	_update_menu_camera(0.0)
	_enter_main_menu()


func _notification(what: int) -> void:
	if what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN or what == Node.NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if is_node_ready() and _is_any_menu_open():
			_ensure_menu_cursor_visible()
			_ensure_menu_cursor_visible.call_deferred()
	elif what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT or what == Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_node_ready() and not _is_any_menu_open() and player.is_mouse_captured():
			player.set_mouse_captured(false)


func _is_any_menu_open() -> bool:
	return (
		_in_main_menu
		or player.is_ui_open
		or hud.pause_overlay.visible
		or shop_ui.visible
		or stats_modal.visible
		or settings_modal.visible
		or how_to_play_modal.visible
		or (is_instance_valid(_confirm_quit_modal) and _confirm_quit_modal.visible)
	)


func _ensure_menu_cursor_visible() -> void:
	if _is_any_menu_open():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)


func _process(delta: float) -> void:
	if _is_any_menu_open() and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		_ensure_menu_cursor_visible()

	if _in_main_menu:
		_update_menu_camera(delta)
		return

	var surface_y: float = terrain_manager.get_surface_height(player.global_position.x, player.global_position.z)
	var layer_id: int = terrain_manager.get_layer_at(player.global_position)
	var depth: float = maxf(0.0, surface_y - player.global_position.y)
	hud.update_depth(player.global_position.y, surface_y, layer_id)

	if not player.is_ui_open and player.is_mouse_captured():
		GameState.record_play_time(delta)
		GameState.record_depth(depth)

	var sim_paused: bool = _in_main_menu or player.is_ui_open or hud.pause_overlay.visible
	if is_instance_valid(_day_night_manager):
		_day_night_manager.set_paused(sim_paused)
	if is_instance_valid(_security_manager):
		_security_manager.set_paused(sim_paused)

	var in_recharge: bool = jailer_chute.is_player_in_recharge_zone or safe_zone_cabin.is_player_inside
	var is_recharging: bool = player.jetpack.update_recharge(delta, in_recharge)
	hud.set_recharging(is_recharging)

	var near_hearth: bool = safe_zone_cabin.is_player_near_hearth(player.global_position)
	GameState.update_safe_zone_recovery(delta, safe_zone_cabin.is_player_inside, near_hearth)
	hud.update_refuge_indicator(player.global_position, player.camera, safe_zone_cabin.get_beacon_world_position())

	# Met à jour l'invite contextuelle [E] des postes interactifs de la cabane (coffre / ravitaillement / poêle)
	var new_cabin_prompt: String = ""
	if safe_zone_cabin.is_player_inside and not player.is_ui_open and player.is_mouse_captured():
		var cam_fwd: Vector3 = -player.camera.global_transform.basis.z
		new_cabin_prompt = safe_zone_cabin.get_interaction_prompt(player.global_position, cam_fwd)
	if new_cabin_prompt != _current_cabin_prompt:
		_current_cabin_prompt = new_cabin_prompt
		_refresh_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _in_main_menu or player.is_ui_open:
		return
	if event.is_action_pressed("debug_toggle_day_night") and player.is_mouse_captured():
		if is_instance_valid(_day_night_manager):
			_day_night_manager.toggle_day_night_instant()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") and player.is_mouse_captured():
		if jailer_chute.is_player_in_zone:
			jailer_chute.interact()
			get_viewport().set_input_as_handled()
		elif safe_zone_cabin.is_player_inside:
			var cam_fwd: Vector3 = -player.camera.global_transform.basis.z
			if safe_zone_cabin.interact(player.global_position, cam_fwd):
				_current_cabin_prompt = safe_zone_cabin.get_interaction_prompt(player.global_position, cam_fwd)
				_refresh_prompt()
				get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_TAB and player.is_mouse_captured():
			_open_delivery_terminal()
			get_viewport().set_input_as_handled()


func _update_menu_camera(delta: float) -> void:
	_menu_cam_time += delta
	# Cadrage net dans les 2/3 droits : met en scène la Trémie Murale Blindée,
	# le mur d'enceinte à bande de chantier, le mirador, le halo cobalt et le mineur.
	var sway_x: float = sin(_menu_cam_time * 0.35) * 0.24
	var sway_y: float = cos(_menu_cam_time * 0.48) * 0.08
	var cam_pos: Vector3 = jailer_chute.global_position + Vector3(0.65 + sway_x, 2.35 + sway_y, 13.8)
	var ground_y: float = terrain_manager.get_surface_height(cam_pos.x, cam_pos.z)
	cam_pos.y = maxf(cam_pos.y, ground_y + 1.65)
	var look_target: Vector3 = jailer_chute.global_position + Vector3(-1.85, 2.25, 1.4)
	menu_camera.look_at_from_position(cam_pos, look_target, Vector3.UP)

	# Projette le badge flottant "TON MINEUR" exactement sous les bottes du personnage
	var badge_world: Vector3 = menu_miner_avatar.get_badge_world_position()
	var in_front: bool = not menu_camera.is_position_behind(badge_world)
	if in_front:
		var screen_pos: Vector2 = menu_camera.unproject_position(badge_world)
		main_menu.set_miner_badge_screen_pos(screen_pos, true)
	else:
		main_menu.set_miner_badge_screen_pos(Vector2.ZERO, false)


func _enter_main_menu() -> void:
	_in_main_menu = true
	_modal_return_target = ""
	if is_instance_valid(_day_night_manager):
		_day_night_manager.set_paused(true)
	if is_instance_valid(_security_manager):
		_security_manager.set_paused(true)
	if is_instance_valid(_build_controller):
		_build_controller.call("exit_build_mode")
	player.is_ui_open = true
	player.set_mouse_captured(false)
	hud.set_pause_visible(false)
	hud.set_interact_prompt("")
	hud.visible = false
	shop_ui.visible = false
	stats_modal.visible = false
	settings_modal.visible = false
	how_to_play_modal.visible = false
	menu_miner_avatar.visible = true
	player.camera.current = false
	menu_camera.current = true
	main_menu.set_input_locked(false)
	main_menu.open_menu()
	_update_menu_camera(0.0)


func _start_or_resume_from_menu() -> void:
	_in_main_menu = false
	_modal_return_target = ""
	GameState.mark_game_started()
	main_menu.set_input_locked(false)
	main_menu.close_menu()
	stats_modal.visible = false
	settings_modal.visible = false
	how_to_play_modal.visible = false
	menu_miner_avatar.visible = false
	menu_camera.current = false
	player.camera.current = true
	hud.visible = true
	hud.set_pause_visible(false)
	player.is_ui_open = false
	player.set_mouse_captured(true)
	if is_instance_valid(_day_night_manager):
		_day_night_manager.set_paused(false)
	if is_instance_valid(_security_manager):
		_security_manager.set_paused(false)
	_refresh_prompt()


func _start_new_game() -> void:
	# Nettoie les robots, foreuses, tapis, torches et projectiles de l'expédition précédente
	if is_instance_valid(_build_controller):
		_build_controller.call("exit_build_mode")
	if is_instance_valid(_automation_manager):
		_automation_manager.call("clear_all")
	for r: MiningRobot in _active_robots:
		if is_instance_valid(r):
			r.queue_free()
	_active_robots.clear()
	for child: Node in torches_container.get_children():
		child.queue_free()
	for child: Node in entities_container.get_children():
		child.queue_free()

	GameState.reset_for_new_game()
	if is_instance_valid(_day_night_manager):
		_day_night_manager.reset_to_morning()
	if is_instance_valid(_security_manager):
		_security_manager.reset_all()
	player.heal_full()
	player.teleport_to_surface(_get_surface_spawn_pos())
	player.rotation.y = 0.0
	_start_or_resume_from_menu()
	hud.show_feedback("Nouvelle expédition lancée !", false, 2.4)


func _open_shared_modal(modal: CanvasLayer, source: String) -> void:
	_modal_return_target = source
	if source == "pause":
		player.is_ui_open = true
		hud.set_pause_visible(false)
	elif source == "menu":
		main_menu.set_input_locked(true)
	if modal.has_method("open_modal"):
		modal.call("open_modal")


func _on_shared_modal_closed() -> void:
	var target: String = _modal_return_target
	_modal_return_target = ""
	if target == "pause" and not _in_main_menu:
		player.is_ui_open = false
		player.set_mouse_captured(false)
		hud.set_pause_visible(true)
	elif _in_main_menu:
		main_menu.set_input_locked(false)
		main_menu.refresh_state()
		_ensure_menu_cursor_visible.call_deferred()


func _on_quit_requested() -> void:
	if _in_main_menu:
		main_menu.set_input_locked(true)
	else:
		player.is_ui_open = true
	if is_instance_valid(_confirm_quit_modal):
		_confirm_quit_modal.call("open_modal")
	else:
		get_tree().quit()


func _on_quit_confirmed() -> void:
	get_tree().quit()


func _on_quit_cancelled() -> void:
	if _in_main_menu:
		main_menu.set_input_locked(false)
	else:
		player.is_ui_open = false
		hud.set_pause_visible(true)


func _apply_graphics_to_world() -> void:
	lighting_manager.apply_graphics_preset(GameSettings.graphics_quality)
	var far_dist: float = GameSettings.get_camera_far()
	if player != null and player.camera != null:
		player.camera.far = far_dist
	if menu_camera != null:
		menu_camera.far = far_dist
	if _is_any_menu_open():
		_ensure_menu_cursor_visible.call_deferred()


func _get_surface_spawn_pos() -> Vector3:
	var spawn_x: float = GameConfig.PLAYER_SPAWN_XZ.x
	var spawn_z: float = GameConfig.PLAYER_SPAWN_XZ.y
	var spawn_y: float = terrain_manager.get_surface_height(spawn_x, spawn_z)
	return Vector3(spawn_x, spawn_y + 0.25, spawn_z)


func _perform_emergency_recall() -> void:
	var recall_x: float = GameConfig.CHUTE_POSITION.x
	var recall_z: float = GameConfig.CHUTE_POSITION.z + 7.2
	var safe_pos: Vector3 = Vector3(
		recall_x,
		terrain_manager.get_surface_height(recall_x, recall_z) + 0.35,
		recall_z
	)
	player.teleport_to_surface(safe_pos)
	var lost_value: int = GameState.apply_emergency_recall_penalty()
	player.is_ui_open = false
	shop_ui.visible = false
	hud.set_pause_visible(false)
	player.set_mouse_captured(true)
	if lost_value > 0:
		hud.show_feedback("Rappel d'urgence : retour devant le sas (sac vidé : -%s)" % UIStyle.format_money(lost_value), true, 3.2)
	else:
		hud.show_feedback("Rappel d'urgence : retour devant la trémie des geôliers !", false, 2.5)


func _open_delivery_terminal() -> void:
	if _in_main_menu or player.is_ui_open:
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


func _on_sale_completed(earned: int) -> void:
	jailer_chute.trigger_delivery_fx(earned)


func _on_resume_requested() -> void:
	hud.set_pause_visible(false)
	player.set_mouse_captured(true)


func _on_feedback(message: String, is_warning: bool) -> void:
	if _in_main_menu:
		return
	hud.show_feedback(message, is_warning, 2.4)


func _on_build_mode_changed(active: bool, selected_piece: int) -> void:
	hud.set_build_mode_status(active, selected_piece)


func _on_cursor_mode_changed(captured: bool) -> void:
	if _in_main_menu:
		hud.set_pause_visible(false)
		return
	hud.set_pause_visible(not captured and not player.is_ui_open)


func _on_recall_progress_changed(ratio: float) -> void:
	hud.set_recall_progress(ratio)


func _on_target_prompt_changed(prompt: String) -> void:
	_current_target_prompt = prompt
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _in_main_menu or player.is_ui_open:
		hud.set_interact_prompt("")
		return
	if not _current_target_prompt.is_empty():
		hud.set_interact_prompt(_current_target_prompt)
	elif not _current_cabin_prompt.is_empty():
		hud.set_interact_prompt(_current_cabin_prompt)
	elif jailer_chute.is_player_in_zone:
		hud.set_interact_prompt("[E] Sas de livraison des Geôliers (Vente & Terminal)")
	else:
		hud.set_interact_prompt("")


func _on_recharge_zone_entered() -> void:
	if _in_main_menu:
		return
	player.heal_full()
	var refilled_torches: bool = GameState.refill_torches()
	if refilled_torches:
		hud.show_feedback("Torches rechargées à %d / %d et PV restaurés !" % [GameState.torches, GameState.get_max_torches()], false, 1.8)


func _on_player_arrested(_guard: Node) -> void:
	if _in_main_menu:
		return
	var lost: Dictionary = GameState.confiscate_player_stuff()
	var lost_ores: int = int(lost["lost_ores_value"])
	var lost_weapons: int = int(lost["lost_weapons"])
	player.teleport_to_surface(_get_surface_spawn_pos())
	player.rotation.y = 0.0
	player.heal_full()
	var details: String = "%d arme(s) confisquée(s)" % lost_weapons
	if lost_ores > 0:
		details += " et sac saisi (-%s)" % UIStyle.format_money(lost_ores)
	hud.show_feedback("ARRÊTÉ PAR UN GARDE ! %s — Rachetez vos armes à l'Établi [TAB]." % details, true, 4.2)


func _on_player_died(_killer: Node) -> void:
	if _in_main_menu:
		return
	var lost_val: int = GameState.apply_emergency_recall_penalty()
	player.heal_full()
	player.teleport_to_surface(_get_surface_spawn_pos())
	player.rotation.y = 0.0
	if lost_val > 0:
		hud.show_feedback("VOUS ÊTES MORT ! Réapparition devant la trémie (sac perdu : -%s)." % UIStyle.format_money(lost_val), true, 3.8)
	else:
		hud.show_feedback("VOUS ÊTES MORT ! Réapparition devant la trémie des geôliers.", true, 3.4)


func _on_mob_killed(_mob: Node, _killer: Node) -> void:
	if _in_main_menu:
		return
	hud.show_feedback("Créature nocturne éliminée !", false, 1.8)


func _on_safe_zone_entered() -> void:
	hud.set_in_safe_zone(true)
	if not _in_main_menu:
		var refilled_torches: bool = GameState.refill_torches()
		if refilled_torches:
			hud.show_feedback("Zone sécurisée — Refuge (Torches rechargées à %d/%d & recharge jetpack)" % [GameState.torches, GameState.get_max_torches()], false, 2.8)
		else:
			hud.show_feedback("Zone sécurisée — Refuge (Coffre, Ravitaillement & Poêle [E])", false, 2.6)


func _on_safe_zone_exited() -> void:
	_current_cabin_prompt = ""
	hud.set_in_safe_zone(false)
	_refresh_prompt()


func _on_robots_changed(_active_count: int, _max_count: int, _total_earnings: int) -> void:
	_sync_robots()


func _sync_robots() -> void:
	var target_count: int = mini(GameState.robot_count, RobotConfig.MAX_ROBOTS)
	while _active_robots.size() < target_count:
		var idx: int = _active_robots.size()
		var robot: MiningRobot = MINING_ROBOT_SCENE.instantiate() as MiningRobot
		drones_container.add_child(robot)
		var slot_offset: Vector3 = RobotConfig.get_shop_arrival_offset(idx)
		var spawn_x: float = jailer_chute.global_position.x + slot_offset.x
		var spawn_z: float = jailer_chute.global_position.z + slot_offset.z
		var spawn_y: float = terrain_manager.get_surface_height(spawn_x, spawn_z) + 0.04
		robot.global_position = Vector3(spawn_x, spawn_y, spawn_z)
		robot.setup(idx, terrain_manager, resource_spawner, jailer_chute, entities_container)
		TeleportVFX.spawn(entities_container, robot.global_position, true)
		_active_robots.append(robot)


func _on_robot_sale_credited(robot_id: int, items_sold: int, earned_value: int) -> void:
	if is_instance_valid(jailer_chute):
		jailer_chute.trigger_delivery_fx(earned_value)
	if _in_main_menu:
		return
	hud.show_feedback(
		"Robot #%d : %d minerais livrés à la trémie (+%s) !" % [robot_id + 1, items_sold, UIStyle.format_money(earned_value)],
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
		"weapon_slot_1": [KEY_7],
		"weapon_slot_2": [KEY_8],
		"weapon_slot_3": [KEY_9],
		"holster_weapon": [KEY_H],
		"cycle_weapon": [KEY_C],
		"debug_toggle_day_night": [KEY_N],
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
