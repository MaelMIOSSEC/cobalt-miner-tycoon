class_name ProceduralMineDemo
extends Node3D

## Scène de démonstration et de test rapide de la mine procédurale Marching Cubes.
## Permet de survoler la plaine, creuser au clic gauche via dig_sphere(),
## forer un puits de test [T] pour inspecter les strates/filons de cobalt/gangue,
## basculer le mode matériau [M] (Shader / StandardMaterial3D vertex colors)
## et régénérer une nouvelle graine [N].

@onready var mine: TerrainManager = $ProceduralMine
@onready var resource_spawner: ResourceSpawner = $ResourceSpawner
@onready var camera: Camera3D = $Camera3D
@onready var cave_light: OmniLight3D = $Camera3D/CaveLight
@onready var stats_label: Label = $Overlay/StatsLabel
@onready var controls_label: Label = $Overlay/ControlsLabel

var _yaw: float = 0.0
var _pitch: float = -0.38
var _rotating: bool = false
var _dig_radius: float = 2.6
var _dig_strength: float = 4.2
var _dig_cooldown: float = 0.0

var _total_cobalt: float = 0.0
var _total_gangue: float = 0.0
var _total_voxels: int = 0
var _last_rebuild_ms: float = 0.0
var _last_event_text: String = "Prêt — Clic gauche pour creuser ou [T] pour forer un puits de test"
var _foliage_detail: SurfaceFoliageDetail


func _ready() -> void:
	_setup_floating_labels()
	resource_spawner.setup(mine, camera)
	_foliage_detail = SurfaceFoliageDetail.new()
	_foliage_detail.name = "SurfaceFoliageDetail"
	add_child(_foliage_detail)
	_foliage_detail.build_foliage(mine)
	mine.resources_extracted.connect(_on_resources_extracted)
	mine.mine_reset.connect(_on_mine_reset)

	var start_y: float = mine.get_surface_height(0.0, 14.0) + 8.5
	camera.global_position = Vector3(0.0, start_y, 14.0)
	_apply_camera_rotation()
	_refresh_overlay()


func _setup_floating_labels() -> void:
	var outline_col: Color = Color(0.02, 0.02, 0.03, 0.96)
	var shadow_col: Color = Color(0.0, 0.0, 0.0, 0.85)
	for lbl: Label in [stats_label, controls_label]:
		lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
		lbl.add_theme_color_override("font_outline_color", outline_col)
		lbl.add_theme_color_override("font_shadow_color", shadow_col)
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 2)

	controls_label.text = (
		"[Clic G] Creuser  |  [Clic D + Souris] Regarder  |  [WASD/ZQSD + Espace/Shift] Voler\n"
		+ "[Molette] Rayon  |  [T] Puits test  |  [C] Aller dans une grotte  |  [M] Matériau  |  [N] Nouvelle seed"
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rotating = mb.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _rotating else Input.MOUSE_MODE_VISIBLE
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dig_radius = minf(6.0, _dig_radius + 0.35)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dig_radius = maxf(1.2, _dig_radius - 0.35)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_dig_under_cursor()
	elif event is InputEventMouseMotion and _rotating:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.003
		_pitch = clampf(_pitch - mm.relative.y * 0.003, -1.48, 1.48)
		_apply_camera_rotation()
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.physical_keycode == KEY_T:
				_carve_test_shaft()
			elif key_ev.physical_keycode == KEY_C:
				_jump_to_nearest_cave()
			elif key_ev.physical_keycode == KEY_M:
				_toggle_material_mode()
			elif key_ev.physical_keycode == KEY_N:
				var next_seed: int = randi_range(10000, 999999)
				mine.reset_mine(next_seed)
			elif key_ev.physical_keycode == KEY_ESCAPE and _rotating:
				_rotating = false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	_update_free_camera(delta)
	_dig_cooldown = maxf(0.0, _dig_cooldown - delta)

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _dig_cooldown <= 0.0:
		_dig_under_cursor()
		_dig_cooldown = 0.09

	var surf_y: float = mine.get_surface_height(camera.global_position.x, camera.global_position.z)
	var depth: float = maxf(0.0, surf_y - camera.global_position.y)
	cave_light.visible = depth > 1.0
	cave_light.light_energy = clampf(depth * 0.25, 0.8, 3.2)
	_refresh_overlay()


func _update_free_camera(delta: float) -> void:
	var move: Vector3 = Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move -= camera.global_transform.basis.z
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move += camera.global_transform.basis.z
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move -= camera.global_transform.basis.x
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move += camera.global_transform.basis.x
	if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_E):
		move += Vector3.UP
	if Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_Q):
		move += Vector3.DOWN

	if move.length_squared() > 0.001:
		var speed: float = 22.0 if Input.is_physical_key_pressed(KEY_CTRL) else 12.0
		camera.global_position += move.normalized() * speed * delta


func _apply_camera_rotation() -> void:
	camera.rotation = Vector3(_pitch, _yaw, 0.0)


func _dig_under_cursor() -> void:
	var screen_pos: Vector2 = (
		get_viewport().get_visible_rect().size * 0.5
		if _rotating
		else get_viewport().get_mouse_position()
	)
	var ray_origin: Vector3 = camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(screen_pos)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_dir * 90.0
	)
	query.collision_mask = 1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_normal: Vector3 = hit["normal"] as Vector3
	var t0: int = Time.get_ticks_usec()
	var res: Dictionary = mine.dig_sphere(hit_pos - hit_normal * 0.35, _dig_radius, _dig_strength, 99)
	_last_rebuild_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	if bool(res["blocked"]):
		_last_event_text = "Zone bloquée (bordure d'enclos, parvis ou bedrock)."


func _carve_test_shaft() -> void:
	# Fore un puits vertical conique devant la caméra jusqu'à -45 m pour exposer strates & filons
	var target_xz: Vector2 = Vector2(0.0, 0.0)
	var surf_y: float = mine.get_surface_height(target_xz.x, target_xz.y)
	var t0: int = Time.get_ticks_usec()
	var step_y: float = surf_y
	while step_y >= -45.0:
		var shaft_radius: float = 5.4 if step_y > surf_y - 8.0 else 4.2
		mine.dig_sphere(Vector3(target_xz.x, step_y, target_xz.y), shaft_radius, 7.5, 99)
		step_y -= 2.4
	_last_rebuild_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	_last_event_text = "Puits de test foré en (0, 0) jusqu'à -45 m (%.1f ms)" % _last_rebuild_ms


func _jump_to_nearest_cave() -> void:
	var cave_pos: Vector3 = mine.find_nearest_cave_point(camera.global_position, 36.0)
	camera.global_position = cave_pos
	_pitch = -0.05
	_apply_camera_rotation()
	_last_event_text = "Téléporté dans une grotte procédurale en (%.1f, %.1f, %.1f)" % [cave_pos.x, cave_pos.y, cave_pos.z]


func _toggle_material_mode() -> void:
	var cfg: MineGenerationConfig = mine.get_config()
	if cfg.material_mode == MineGenerationConfig.MaterialMode.SHADER:
		mine.apply_material_mode(MineGenerationConfig.MaterialMode.VERTEX_COLOR_STANDARD)
		_last_event_text = "Matériau : StandardMaterial3D (vertex colors)"
	else:
		mine.apply_material_mode(MineGenerationConfig.MaterialMode.SHADER)
		_last_event_text = "Matériau : terrain_rock.gdshader (filons cobalt lumineux)"


func _on_resources_extracted(
	world_center: Vector3,
	raw_cobalt: float,
	gangue: float,
	details: Dictionary
) -> void:
	_total_cobalt += raw_cobalt
	_total_gangue += gangue
	_total_voxels += int(details.get("voxels_carved", 0))
	var purity_pct: float = float(details.get("purity", 0.0)) * 100.0
	_last_event_text = (
		"Extraction (%.1f, %.1f, %.1f) : +%.1f Cobalt brut | +%.1f Gangue | Pureté %.0f%%"
		% [world_center.x, world_center.y, world_center.z, raw_cobalt, gangue, purity_pct]
	)


func _on_mine_reset(new_seed: int) -> void:
	_total_cobalt = 0.0
	_total_gangue = 0.0
	_total_voxels = 0
	resource_spawner.reset_resources()
	if is_instance_valid(_foliage_detail):
		_foliage_detail.build_foliage(mine)
	_last_event_text = "Mine régénérée — Nouvelle seed : %d" % new_seed


func _refresh_overlay() -> void:
	var cfg: MineGenerationConfig = mine.get_config()
	var mat_name: String = (
		"Shader (terrain_rock)"
		if cfg.material_mode == MineGenerationConfig.MaterialMode.SHADER
		else "StandardMaterial3D (Vertex Colors)"
	)
	var surf_y: float = mine.get_surface_height(camera.global_position.x, camera.global_position.z)
	var cam_depth: float = maxf(0.0, surf_y - camera.global_position.y)
	var layer_name: String = StrataData.get_layer_display_name(mine.get_layer_at(camera.global_position))
	stats_label.text = (
		"MINE PROCEDURALE  •  FPS: %d  |  Chunks: %d  |  ChunkSize: %d³  |  Seed: %d\n"
		+ "Profondeur caméra: %.1f m (%s)  |  Rayon: %.1f m  |  Rendu: %s\n"
		+ "Cobalt brut extrait: %.1f  |  Gangue: %.1f  |  Voxels: %d  |  Rebuild: %.1f ms\n"
		+ "%s"
	) % [
		Engine.get_frames_per_second(),
		mine.get_loaded_chunk_count(),
		cfg.chunk_size,
		cfg.world_seed,
		cam_depth,
		layer_name,
		_dig_radius,
		mat_name,
		_total_cobalt,
		_total_gangue,
		_total_voxels,
		_last_rebuild_ms,
		_last_event_text,
	]
