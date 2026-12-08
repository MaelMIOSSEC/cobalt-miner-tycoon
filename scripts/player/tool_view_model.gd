class_name ToolViewModel
extends Node3D

## Modèles 3D procéduraux des 4 paliers d'outils en vue FPS :
## 1. Pelle -> 2. Pioche -> 3. Marteau-piqueur -> 4. Foreuse laser (+ faisceau).

var _current_tier: int = 0
var _model_root: Node3D
var _chisel_node: Node3D
var _spinner_node: Node3D
var _muzzle_node: Node3D

var _beam_pivot: Node3D
var _beam_core: MeshInstance3D
var _beam_impact_light: OmniLight3D

var _rest_pos: Vector3 = Vector3(0.36, -0.32, -0.52)
var _rest_rot: Vector3 = Vector3(-0.18, 0.25, 0.08)
var _swing_time: float = 0.0
var _is_swinging: bool = false
var _vibration_time: float = 0.0
var _spin_speed: float = 1.5


func _ready() -> void:
	position = _rest_pos
	rotation = _rest_rot

	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)

	_setup_laser_beam()
	GameState.equipment_changed.connect(_on_equipment_changed)
	rebuild_for_tier(GameState.tool_tier)


func _on_equipment_changed() -> void:
	if GameState.tool_tier != _current_tier:
		rebuild_for_tier(GameState.tool_tier)


func trigger_swing() -> void:
	_is_swinging = true
	_swing_time = 0.0


func update_view_model(
	delta: float,
	horiz_speed: float,
	on_floor: bool,
	is_mining: bool,
	has_hit: bool,
	hit_world_pos: Vector3
) -> void:
	var target_pos: Vector3 = _rest_pos
	var target_rot: Vector3 = _rest_rot

	# Balancement léger à la marche
	if horiz_speed > 0.3 and on_floor:
		var t: float = float(Time.get_ticks_msec()) * 0.009
		target_pos.x += cos(t) * 0.015
		target_pos.y += absf(sin(t)) * 0.018

	# Animations spécifiques à chaque palier d'outil
	if _current_tier == 1 or _current_tier == 2:
		if _is_swinging:
			var speed: float = 10.5 if _current_tier == 2 else 9.2
			_swing_time += delta * speed
			if _swing_time >= PI:
				_is_swinging = false
			else:
				var s: float = sin(_swing_time)
				target_pos.z -= s * (0.15 if _current_tier == 2 else 0.12)
				target_pos.y -= s * (0.10 if _current_tier == 2 else 0.06)
				target_rot.x -= s * (0.78 if _current_tier == 2 else 0.52)
				if _current_tier == 2:
					target_rot.z += s * 0.16
	elif _current_tier == 3:
		# Marteau-piqueur : vibrations haute fréquence + va-et-vient du burin
		if is_mining:
			_vibration_time += delta * 58.0
			target_pos.x += sin(_vibration_time * 1.3) * 0.012
			target_pos.y += cos(_vibration_time * 1.7) * 0.014
			target_pos.z += sin(_vibration_time) * 0.022
			if is_instance_valid(_chisel_node):
				_chisel_node.position.z = -0.30 - sin(_vibration_time) * 0.055
		elif is_instance_valid(_chisel_node):
			_chisel_node.position.z = lerpf(_chisel_node.position.z, -0.30, clampf(delta * 15.0, 0.0, 1.0))
	elif _current_tier == 4:
		# Foreuse laser : rotation des anneaux + recul léger + faisceau laser actif
		var target_spin: float = 14.0 if is_mining else 1.8
		_spin_speed = lerpf(_spin_speed, target_spin, clampf(delta * 7.0, 0.0, 1.0))
		if is_instance_valid(_spinner_node):
			_spinner_node.rotate_z(_spin_speed * delta)
		if is_mining:
			_vibration_time += delta * 36.0
			target_pos.z += 0.032 + sin(_vibration_time) * 0.005
			target_pos.y += cos(_vibration_time * 1.4) * 0.004

	position = position.lerp(target_pos, clampf(delta * 20.0, 0.0, 1.0))
	rotation = rotation.lerp(target_rot, clampf(delta * 20.0, 0.0, 1.0))

	# Gestion du faisceau laser (Palier 4 uniquement)
	var show_beam: bool = (_current_tier == 4 and is_mining and has_hit and is_instance_valid(_muzzle_node))
	_beam_pivot.visible = show_beam
	_beam_impact_light.visible = show_beam
	if show_beam:
		var start_pos: Vector3 = _muzzle_node.global_position
		var dist: float = start_pos.distance_to(hit_world_pos)
		if dist > 0.05:
			var dir: Vector3 = (hit_world_pos - start_pos) / dist
			var safe_up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			_beam_pivot.look_at_from_position(start_pos, hit_world_pos, safe_up)
			var pulse: float = 1.0 + sin(float(Time.get_ticks_msec()) * 0.045) * 0.22
			_beam_pivot.scale = Vector3(pulse, pulse, dist)
			_beam_impact_light.global_position = hit_world_pos - dir * 0.12
			_beam_impact_light.light_energy = 2.6 + pulse * 0.8
		else:
			_beam_pivot.visible = false
			_beam_impact_light.visible = false


func rebuild_for_tier(tier: int) -> void:
	_current_tier = tier
	_chisel_node = null
	_spinner_node = null
	_muzzle_node = null
	_beam_pivot.visible = false
	_beam_impact_light.visible = false

	for child: Node in _model_root.get_children():
		child.queue_free()

	match tier:
		1:
			_rest_pos = Vector3(0.36, -0.32, -0.52)
			_rest_rot = Vector3(-0.18, 0.25, 0.08)
			_build_shovel()
		2:
			_rest_pos = Vector3(0.38, -0.30, -0.54)
			_rest_rot = Vector3(-0.14, 0.20, 0.06)
			_build_pickaxe()
		3:
			_rest_pos = Vector3(0.34, -0.34, -0.52)
			_rest_rot = Vector3(-0.08, 0.14, 0.04)
			_build_jackhammer()
		_:
			_rest_pos = Vector3(0.35, -0.30, -0.54)
			_rest_rot = Vector3(-0.04, 0.10, 0.0)
			_build_laser_drill()


func _build_shovel() -> void:
	var mat_wood: StandardMaterial3D = _make_mat(Color(0.48, 0.31, 0.17), 0.85, 0.0)
	var mat_iron: StandardMaterial3D = _make_mat(Color(0.64, 0.68, 0.72), 0.36, 0.78)
	var mat_grip: StandardMaterial3D = _make_mat(Color(0.22, 0.22, 0.24), 0.7, 0.2)

	_add_cylinder(_model_root, 0.022, 0.024, 0.56, Vector3.ZERO, Vector3(58.0, 0.0, 0.0), mat_wood)
	_add_box(_model_root, Vector3(0.11, 0.026, 0.026), Vector3(0.0, -0.15, 0.24), Vector3.ZERO, mat_grip)
	_add_box(_model_root, Vector3(0.165, 0.024, 0.23), Vector3(0.0, 0.17, -0.32), Vector3(-32.0, 0.0, 0.0), mat_iron)
	_add_box(_model_root, Vector3(0.055, 0.04, 0.08), Vector3(0.0, 0.13, -0.22), Vector3(-32.0, 0.0, 0.0), mat_iron)


func _build_pickaxe() -> void:
	var mat_wood: StandardMaterial3D = _make_mat(Color(0.42, 0.25, 0.13), 0.85, 0.0)
	var mat_steel: StandardMaterial3D = _make_mat(Color(0.72, 0.76, 0.82), 0.26, 0.88)
	var mat_dark: StandardMaterial3D = _make_mat(Color(0.22, 0.24, 0.28), 0.45, 0.7)

	# Manche vertical-incliné
	_add_cylinder(_model_root, 0.023, 0.025, 0.62, Vector3(0.0, -0.02, 0.0), Vector3(16.0, 0.0, 0.0), mat_wood)
	# Tête centrale
	_add_box(_model_root, Vector3(0.08, 0.085, 0.10), Vector3(0.0, 0.26, -0.08), Vector3(16.0, 0.0, 0.0), mat_dark)
	# Pointe avant longue et affûtée
	_add_box(_model_root, Vector3(0.045, 0.052, 0.24), Vector3(0.0, 0.25, -0.22), Vector3(28.0, 0.0, 0.0), mat_steel)
	var front_tip: MeshInstance3D = MeshInstance3D.new()
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(0.042, 0.12, 0.048)
	front_tip.mesh = prism
	front_tip.material_override = mat_steel
	front_tip.position = Vector3(0.0, 0.19, -0.36)
	front_tip.rotation_degrees = Vector3(-72.0, 0.0, 0.0)
	_model_root.add_child(front_tip)
	# Contre-pointe arrière
	_add_box(_model_root, Vector3(0.05, 0.048, 0.18), Vector3(0.0, 0.28, 0.05), Vector3(-6.0, 0.0, 0.0), mat_steel)


func _build_jackhammer() -> void:
	var mat_yellow: StandardMaterial3D = _make_mat(Color(0.95, 0.70, 0.12), 0.38, 0.35)
	var mat_steel: StandardMaterial3D = _make_mat(Color(0.60, 0.64, 0.70), 0.30, 0.85)
	var mat_dark: StandardMaterial3D = _make_mat(Color(0.16, 0.17, 0.20), 0.65, 0.35)
	var mat_tip: StandardMaterial3D = _make_emissive(Color(1.0, 0.68, 0.25), Color(1.0, 0.45, 0.10), 1.6)

	# Bloc moteur jaune chantier
	_add_box(_model_root, Vector3(0.14, 0.15, 0.28), Vector3(0.0, 0.04, 0.02), Vector3.ZERO, mat_yellow)
	_add_box(_model_root, Vector3(0.155, 0.035, 0.20), Vector3(0.0, 0.04, 0.02), Vector3.ZERO, mat_dark)
	# Poignées latérales
	_add_cylinder(_model_root, 0.018, 0.018, 0.32, Vector3(0.0, 0.10, 0.14), Vector3(0.0, 0.0, 90.0), mat_dark)
	# Cylindre pneumatique avant
	_add_cylinder(_model_root, 0.052, 0.058, 0.18, Vector3(0.0, 0.03, -0.18), Vector3(90.0, 0.0, 0.0), mat_dark)

	# Burin vibrant animé
	_chisel_node = Node3D.new()
	_chisel_node.position = Vector3(0.0, 0.03, -0.30)
	_model_root.add_child(_chisel_node)
	_add_cylinder(_chisel_node, 0.022, 0.026, 0.24, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), mat_steel)
	_add_cylinder(_chisel_node, 0.004, 0.022, 0.08, Vector3(0.0, 0.0, -0.15), Vector3(90.0, 0.0, 0.0), mat_tip)


func _build_laser_drill() -> void:
	var mat_titanium: StandardMaterial3D = _make_mat(Color(0.24, 0.28, 0.35), 0.28, 0.85)
	var mat_silver: StandardMaterial3D = _make_mat(Color(0.75, 0.80, 0.88), 0.22, 0.9)
	var mat_cobalt: StandardMaterial3D = _make_emissive(Color(0.22, 0.72, 1.0), Color(0.14, 0.62, 1.0), 3.4)

	# Châssis futuriste titane
	_add_box(_model_root, Vector3(0.14, 0.14, 0.34), Vector3(0.0, 0.03, 0.02), Vector3.ZERO, mat_titanium)
	_add_box(_model_root, Vector3(0.155, 0.045, 0.26), Vector3(0.0, 0.05, 0.0), Vector3.ZERO, mat_silver)
	# Noyau énergétique bleu Cobalt
	_add_cylinder(_model_root, 0.036, 0.036, 0.24, Vector3(0.0, 0.09, -0.02), Vector3(90.0, 0.0, 0.0), mat_cobalt)
	# Canon avant
	_add_cylinder(_model_root, 0.044, 0.056, 0.24, Vector3(0.0, 0.03, -0.24), Vector3(90.0, 0.0, 0.0), mat_titanium)

	# Anneaux rotatifs lumineux autour du canon
	_spinner_node = Node3D.new()
	_spinner_node.position = Vector3(0.0, 0.03, -0.26)
	_model_root.add_child(_spinner_node)

	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.058
	torus.outer_radius = 0.078
	ring.mesh = torus
	ring.material_override = mat_cobalt
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_spinner_node.add_child(ring)

	for angle_deg: float in [0.0, 120.0, 240.0]:
		var rad: float = deg_to_rad(angle_deg)
		_add_box(
			_spinner_node,
			Vector3(0.024, 0.024, 0.11),
			Vector3(cos(rad) * 0.072, sin(rad) * 0.072, -0.02),
			Vector3.ZERO,
			mat_silver
		)

	# Buse d'émission du faisceau
	_muzzle_node = Node3D.new()
	_muzzle_node.position = Vector3(0.0, 0.03, -0.39)
	_model_root.add_child(_muzzle_node)
	_add_cylinder(_muzzle_node, 0.024, 0.038, 0.06, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), mat_cobalt)


func _setup_laser_beam() -> void:
	_beam_pivot = Node3D.new()
	_beam_pivot.name = "LaserBeamPivot"
	_beam_pivot.top_level = true
	_beam_pivot.visible = false
	add_child(_beam_pivot)

	var beam_mat: StandardMaterial3D = _make_emissive(Color(0.52, 0.92, 1.0), Color(0.18, 0.74, 1.0), 5.2)
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_beam_core = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.026
	cyl.height = 1.0
	cyl.radial_segments = 8
	_beam_core.mesh = cyl
	_beam_core.material_override = beam_mat
	_beam_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_beam_core.position = Vector3(0.0, 0.0, -0.5)
	_beam_pivot.add_child(_beam_core)

	_beam_impact_light = OmniLight3D.new()
	_beam_impact_light.top_level = true
	_beam_impact_light.visible = false
	_beam_impact_light.light_color = Color(0.28, 0.80, 1.0)
	_beam_impact_light.light_energy = 3.0
	_beam_impact_light.omni_range = 6.5
	add_child(_beam_impact_light)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _make_emissive(col: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.2
	return mat


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


func _add_cylinder(
	parent: Node3D,
	top_r: float,
	bot_r: float,
	height: float,
	pos: Vector3,
	rot_deg: Vector3,
	mat: Material
) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = height
	cyl.radial_segments = 10
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
