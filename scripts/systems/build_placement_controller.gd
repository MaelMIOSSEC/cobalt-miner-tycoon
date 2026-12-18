class_name BuildPlacementController
extends Node3D

## Contrôleur de pose manuelle en mode Construction [B] / [1..6] :
## aperçu holographique 3D, snap magnétique automatique sur les ports de foreuse / tapis / trémie,
## rotation 90° [T / Molette], pose [Clic G] et démontage avec récupération [X / Clic D].

signal build_mode_changed(active: bool, selected_piece: int)
signal build_feedback(message: String, is_warning: bool)

const AUTOMATION_CONFIG: Script = preload("res://scripts/data/automation_config.gd")
const DRILL_MESH_BUILDER: Script = preload("res://scripts/systems/vertical_drill_mesh_builder.gd")
const CONVEYOR_MESH_BUILDER: Script = preload("res://scripts/systems/conveyor_mesh_builder.gd")
const CONVEYOR_BELT_SCRIPT: Script = preload("res://scripts/systems/conveyor_belt.gd")

var _player: PlayerController
var _terrain_manager: TerrainManager
var _outpost: Node3D
var _automation_mgr: Node

var _is_active: bool = false
var _selected_piece: int = 0 # AutomationConfig.BuildPiece
var _manual_yaw_steps: int = 0 # Multiple de 90° (0..3)

var _ghost_root: Node3D
var _ghost_label: Label3D
var _ghost_built_piece: int = -99
var _mat_valid: StandardMaterial3D
var _mat_snapped: StandardMaterial3D
var _mat_invalid: StandardMaterial3D

var _has_placement: bool = false
var _is_valid_placement: bool = false
var _is_snapped: bool = false
var _invalid_reason: String = ""
var _target_pos: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _aimed_piece: Node = null


func setup(player_ref: PlayerController, terrain_mgr: TerrainManager, outpost_ref: Node3D, automation_ref: Node) -> void:
	_player = player_ref
	_terrain_manager = terrain_mgr
	_outpost = outpost_ref
	_automation_mgr = automation_ref
	_create_ghost_materials()
	_ghost_root = Node3D.new()
	_ghost_root.name = "BuildGhostPreview"
	_ghost_root.visible = false
	add_child(_ghost_root)

	_ghost_label = Label3D.new()
	_ghost_label.font_size = 32
	_ghost_label.outline_size = 6
	_ghost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ghost_label.no_depth_test = true
	_ghost_root.add_child(_ghost_label)


func is_active() -> bool:
	return _is_active


func get_selected_piece() -> int:
	return _selected_piece


func has_stock_for_piece(piece: int) -> bool:
	if piece == 0:
		return GameState.drill_inventory > 0
	if piece >= 1 and piece <= 5:
		return GameState.conveyor_inventory > 0
	return false


func toggle_build_mode() -> void:
	if _is_active:
		exit_build_mode()
	else:
		if GameState.drill_inventory > 0:
			select_piece(0)
		elif GameState.conveyor_inventory > 0:
			select_piece(1)
		else:
			build_feedback.emit("Aucun équipement en stock (achetez une Foreuse ou des Tapis à l'Établi [TAB]).", true)


func exit_build_mode() -> void:
	if not _is_active:
		return
	_is_active = false
	if is_instance_valid(_ghost_root):
		_ghost_root.visible = false
	build_mode_changed.emit(false, -1)


func select_piece(piece: int) -> bool:
	var clamped: int = clampi(piece, 0, 5)
	if not has_stock_for_piece(clamped):
		return false
	_is_active = true
	_selected_piece = clamped
	_rebuild_ghost_mesh()
	build_mode_changed.emit(true, _selected_piece)
	return true


func rotate_preview(step: int = 1) -> void:
	if not _is_active:
		return
	_manual_yaw_steps = posmod(_manual_yaw_steps + step, 4)


func try_place_current() -> void:
	if not _is_active or _automation_mgr == null:
		return
	if not _has_placement:
		build_feedback.emit("Visez le sol ou un connecteur pour poser la pièce.", true)
		return
	if not _is_valid_placement:
		build_feedback.emit(_invalid_reason if not _invalid_reason.is_empty() else "Emplacement invalide.", true)
		return

	if _selected_piece == 0: # VERTICAL_DRILL
		_automation_mgr.call("spawn_drill", _target_pos, _target_yaw)
	else:
		var conv_type: int = int(AUTOMATION_CONFIG.call("piece_to_conveyor_type", _selected_piece))
		_automation_mgr.call("spawn_conveyor", conv_type, _target_pos, _target_yaw)

	# Si le stock de la pièce sélectionnée est épuisé, bascule vers un autre stock ou quitte le mode construction
	if not has_stock_for_piece(_selected_piece):
		if GameState.drill_inventory > 0:
			select_piece(0)
		elif GameState.conveyor_inventory > 0:
			select_piece(1)
		else:
			exit_build_mode()


func try_dismantle_or_cancel(cancel_if_none: bool = false) -> void:
	if not _is_active or _automation_mgr == null:
		return
	if is_instance_valid(_aimed_piece):
		_automation_mgr.call("dismantle_piece", _aimed_piece)
		return
	if cancel_if_none:
		exit_build_mode()


func _physics_process(_delta: float) -> void:
	if not _is_active or _player == null or _player.is_ui_open or not _player.is_mouse_captured():
		if is_instance_valid(_ghost_root):
			_ghost_root.visible = false
		return

	_update_raycast_and_preview()


func _update_raycast_and_preview() -> void:
	var cam: Camera3D = _player.camera
	if not is_instance_valid(cam):
		return

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = cam.global_position
	var forward: Vector3 = -cam.global_transform.basis.z
	var max_range: float = float(AUTOMATION_CONFIG.call("get_val", "PLACEMENT_RANGE"))

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + forward * max_range)
	query.collision_mask = 7 # Terrain (1) + Structures (2) + Automation (4)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)

	_aimed_piece = null
	_has_placement = false
	_is_snapped = false
	_is_valid_placement = false
	_invalid_reason = ""

	if hit.is_empty():
		_ghost_root.visible = false
		return

	var collider: Object = hit["collider"]
	if collider is Node and (collider as Node).is_in_group("automation_piece"):
		_aimed_piece = collider as Node

	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_normal: Vector3 = hit["normal"] as Vector3

	# Base orientation = direction du joueur quantifiée à 90° + rotation manuelle [T / Molette]
	var look_flat: Vector3 = Vector3(forward.x, 0.0, forward.z)
	var base_yaw: float = atan2(look_flat.x, look_flat.z) if look_flat.length_squared() > 0.001 else 0.0
	var snapped_yaw: float = round(base_yaw / (PI * 0.5)) * (PI * 0.5) + float(_manual_yaw_steps) * (PI * 0.5)

	var grid: float = float(AUTOMATION_CONFIG.call("get_val", "GRID_STEP"))
	var place_pos: Vector3 = Vector3(
		round(hit_pos.x / grid) * grid,
		hit_pos.y,
		round(hit_pos.z / grid) * grid
	)
	var place_yaw: float = snapped_yaw

	if _selected_piece != 0: # Tapis roulant -> tente le snap magnétique sur foreuse / tapis / trémie
		var conv_type: int = int(AUTOMATION_CONFIG.call("piece_to_conveyor_type", _selected_piece))
		var snap: Dictionary = _find_magnetic_snap(hit_pos, conv_type, snapped_yaw)
		if bool(snap["found"]):
			place_pos = snap["pos"] as Vector3
			place_yaw = float(snap["yaw"])
			_is_snapped = true
	else:
		# Foreuse verticale posée au sol (hauteur du terrain si visé sur surface)
		if hit_normal.y < 0.55 and _terrain_manager != null:
			place_pos.y = _terrain_manager.get_surface_height(place_pos.x, place_pos.z)

	_has_placement = true
	_target_pos = place_pos
	_target_yaw = place_yaw

	_validate_placement()
	_apply_ghost_visual()


func _find_magnetic_snap(aim_pos: Vector3, conv_type: int, manual_yaw: float) -> Dictionary:
	var snap_radius: float = float(AUTOMATION_CONFIG.call("get_val", "SNAP_CONNECT_RADIUS"))
	var best_dist: float = snap_radius
	var found: bool = false
	var out_pos: Vector3 = Vector3.ZERO
	var out_yaw: float = manual_yaw

	var inlet_local: Vector3 = CONVEYOR_BELT_SCRIPT.call("get_local_inlet_for_type", conv_type) as Vector3
	var outlet_local: Vector3 = CONVEYOR_BELT_SCRIPT.call("get_local_outlet_for_type", conv_type) as Vector3
	var outlet_dir_local: Vector3 = CONVEYOR_BELT_SCRIPT.call("get_local_outlet_dir_for_type", conv_type) as Vector3

	# 1. Snap sur le port de sortie d'une foreuse verticale
	var drills: Array = _automation_mgr.call("get_drills") as Array
	for item: Variant in drills:
		if item is Node3D and is_instance_valid(item):
			var drill: Node3D = item as Node3D
			var port_pos: Vector3 = drill.call("get_outlet_pos") as Vector3
			var port_fwd: Vector3 = drill.call("get_outlet_forward") as Vector3
			var d: float = aim_pos.distance_to(port_pos)
			if d < best_dist:
				best_dist = d
				found = true
				out_yaw = atan2(port_fwd.x, port_fwd.z)
				var rotated_inlet: Vector3 = Basis(Vector3.UP, out_yaw) * inlet_local
				out_pos = port_pos - rotated_inlet

	# 2. Snap sur la sortie d'un tapis roulant déjà posé
	var belts: Array = _automation_mgr.call("get_conveyors") as Array
	for item: Variant in belts:
		if item is Node3D and is_instance_valid(item):
			var belt: Node3D = item as Node3D
			var port_pos: Vector3 = belt.call("get_outlet_pos") as Vector3
			var port_fwd: Vector3 = belt.call("get_outlet_forward") as Vector3
			var d: float = aim_pos.distance_to(port_pos)
			if d < best_dist:
				best_dist = d
				found = true
				out_yaw = atan2(port_fwd.x, port_fwd.z)
				var rotated_inlet: Vector3 = Basis(Vector3.UP, out_yaw) * inlet_local
				out_pos = port_pos - rotated_inlet

	# 3. Snap de la sortie du nouveau tapis directement dans la trémie du comptoir
	if _outpost != null and _outpost.has_method("get_hopper_intake_pos"):
		var hopper_pos: Vector3 = _outpost.call("get_hopper_intake_pos") as Vector3
		var hopper_fwd: Vector3 = _outpost.call("get_hopper_intake_forward") as Vector3
		var d: float = aim_pos.distance_to(hopper_pos)
		if d < best_dist:
			best_dist = d
			found = true
			var target_dir_yaw: float = atan2(hopper_fwd.x, hopper_fwd.z)
			var local_out_yaw: float = atan2(outlet_dir_local.x, outlet_dir_local.z)
			out_yaw = target_dir_yaw - local_out_yaw
			var rotated_outlet: Vector3 = Basis(Vector3.UP, out_yaw) * outlet_local
			out_pos = hopper_pos - rotated_outlet

	return {
		"found": found,
		"pos": out_pos,
		"yaw": out_yaw,
	}


func _validate_placement() -> void:
	_is_valid_placement = true
	_invalid_reason = ""

	# Vérification du stock et de la limite stricte de 3 foreuses
	if _selected_piece == 0:
		if GameState.drills_placed >= GameState.MAX_DRILLS:
			_is_valid_placement = false
			_invalid_reason = "LIMITE MAX ATTEINTE (%d / %d foreuses posées)" % [GameState.drills_placed, GameState.MAX_DRILLS]
			return
		if GameState.drill_inventory <= 0:
			_is_valid_placement = false
			_invalid_reason = "Aucune foreuse en stock — Achetez-en au comptoir [E]"
			return
		# Empêche la pose à l'intérieur de la trémie blindée / mur Nord
		if _outpost != null:
			var dist_outpost: float = Vector2(
				_target_pos.x - _outpost.global_position.x,
				_target_pos.z - _outpost.global_position.z
			).length()
			if dist_outpost < 5.2:
				_is_valid_placement = false
				_invalid_reason = "Trop proche de la trémie des geôliers"
				return
		# Empêche le chevauchement entre deux foreuses
		var drills: Array = _automation_mgr.call("get_drills") as Array
		for item: Variant in drills:
			if item is Node3D and is_instance_valid(item):
				if (item as Node3D).global_position.distance_to(_target_pos) < 2.25:
					_is_valid_placement = false
					_invalid_reason = "Trop proche d'une autre foreuse"
					return
	else:
		if GameState.conveyors_placed >= GameState.MAX_CONVEYORS:
			_is_valid_placement = false
			_invalid_reason = "Limite maximale de tapis atteinte (%d)" % GameState.MAX_CONVEYORS
			return
		if GameState.conveyor_inventory <= 0:
			_is_valid_placement = false
			_invalid_reason = "Plus de tapis en stock — Achetez un pack au comptoir [E]"
			return
		# Empêche de superposer exactement deux tapis au même endroit
		var belts: Array = _automation_mgr.call("get_conveyors") as Array
		for item: Variant in belts:
			if item is Node3D and is_instance_valid(item):
				var b: Node3D = item as Node3D
				if b.global_position.distance_to(_target_pos) < 0.45 and absf(angle_difference(b.rotation.y, _target_yaw)) < 0.25:
					_is_valid_placement = false
					_invalid_reason = "Un tapis est déjà posé ici"
					return


func _rebuild_ghost_mesh() -> void:
	if not is_instance_valid(_ghost_root):
		return
	if _ghost_built_piece == _selected_piece:
		return
	_ghost_built_piece = _selected_piece

	for child: Node in _ghost_root.get_children():
		if child != _ghost_label:
			child.queue_free()

	if _selected_piece == 0:
		DRILL_MESH_BUILDER.call("build_drill", _ghost_root, _mat_valid)
		_ghost_label.position = Vector3(0.0, 3.65, 0.0)
	else:
		var conv_type: int = int(AUTOMATION_CONFIG.call("piece_to_conveyor_type", _selected_piece))
		CONVEYOR_MESH_BUILDER.call("build_conveyor", _ghost_root, conv_type, _mat_valid)
		_ghost_label.position = Vector3(0.0, 1.48, 0.85)


func _apply_ghost_visual() -> void:
	_ghost_root.visible = true
	_ghost_root.global_position = _target_pos
	_ghost_root.rotation = Vector3(0.0, _target_yaw, 0.0)

	var mat: StandardMaterial3D = _mat_invalid
	if _is_valid_placement:
		mat = _mat_snapped if _is_snapped else _mat_valid
	_set_material_recursive(_ghost_root, mat)

	var piece_name: String = String(AUTOMATION_CONFIG.call("get_piece_display_name", _selected_piece))
	if not _is_valid_placement:
		_ghost_label.text = "%s\n%s" % [piece_name, _invalid_reason]
		_ghost_label.modulate = Color(1.0, 0.38, 0.30)
	elif _is_snapped:
		_ghost_label.text = "%s — SNAP CONNECTÉ !\n[Clic G] Poser | [T/Molette] Tourner | [X] Démonter" % piece_name
		_ghost_label.modulate = Color(0.35, 1.0, 0.65)
	else:
		_ghost_label.text = "%s\n[Clic G] Poser | [T/Molette] Tourner | [X] Démonter" % piece_name
		_ghost_label.modulate = Color(0.45, 0.92, 1.0)


func _set_material_recursive(node: Node, mat: Material) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = mat
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif child != _ghost_label:
			_set_material_recursive(child, mat)


func _create_ghost_materials() -> void:
	_mat_valid = _make_holo_mat(Color(0.22, 0.78, 1.0, 0.44), Color(0.18, 0.72, 1.0))
	_mat_snapped = _make_holo_mat(Color(0.24, 0.96, 0.56, 0.52), Color(0.18, 0.94, 0.48))
	_mat_invalid = _make_holo_mat(Color(1.0, 0.24, 0.20, 0.46), Color(1.0, 0.18, 0.14))


func _make_holo_mat(albedo: Color, em: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = em
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
