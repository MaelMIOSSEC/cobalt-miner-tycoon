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
	rebuild_for_tier(GameState.equipped_tool_tier)


func _on_equipment_changed() -> void:
	if GameState.equipped_tool_tier != _current_tier:
		rebuild_for_tier(GameState.equipped_tool_tier)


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
				_chisel_node.position.y = -0.022 - sin(_vibration_time) * 0.036
		elif is_instance_valid(_chisel_node):
			_chisel_node.position.y = lerpf(_chisel_node.position.y, 0.0, clampf(delta * 15.0, 0.0, 1.0))
	elif _current_tier == 4:
		# Foreuse laser : rotation des anneaux + recul léger + faisceau laser actif
		var target_spin: float = 14.0 if is_mining else 1.8
		_spin_speed = lerpf(_spin_speed, target_spin, clampf(delta * 7.0, 0.0, 1.0))
		if is_instance_valid(_spinner_node):
			_spinner_node.rotate_y(_spin_speed * delta)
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
	var shovel_holder: Node3D = Node3D.new()
	shovel_holder.name = "ShovelHolder"
	# Oriente la pelle Blender (lame en bas Y=0, poignée en D en Y=1.11, creux face +Z)
	# en prise FPS : poignée en main (+Z/-Y), lame pointue vers l'avant (-Z/+Y), creux vers le haut/joueur.
	shovel_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(122.0)) * Basis(Vector3.UP, PI)
	shovel_holder.scale = Vector3.ONE * 0.72
	_model_root.add_child(shovel_holder)

	var shovel: Node3D = ShovelMeshBuilder.build_shovel(shovel_holder)
	shovel.position = Vector3(0.0, -0.56, 0.0)


func _build_pickaxe() -> void:
	var pickaxe_holder: Node3D = Node3D.new()
	pickaxe_holder.name = "PickaxeHolder"
	# Oriente la pioche Blender (manche +Y, pointe effilée +X, panne plate -X)
	# en prise FPS : pointe longue vers l'avant (-Z), panne vers l'arrière (+Z),
	# manche légèrement incliné vers l'avant (-14°) prêt à frapper la roche.
	pickaxe_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-14.0)) * Basis(Vector3.UP, PI * 0.5)
	pickaxe_holder.scale = Vector3.ONE * 0.78
	_model_root.add_child(pickaxe_holder)

	var pickaxe: Node3D = PickaxeMeshBuilder.build_pickaxe(pickaxe_holder)
	pickaxe.position = Vector3(0.0, -0.46, 0.0)


func _build_jackhammer() -> void:
	var jh_holder: Node3D = Node3D.new()
	jh_holder.name = "JackhammerHolder"
	# Oriente le marteau-piqueur Blender (burin -Y, poignées en T +Y, gâchette à droite +X)
	# en prise FPS : burin droit devant (-Z), poignées côté joueur (+Z).
	jh_holder.basis = Basis(Vector3.RIGHT, PI * 0.5)
	jh_holder.scale = Vector3.ONE * 0.78
	_model_root.add_child(jh_holder)

	var parts: Dictionary = JackhammerMeshBuilder.build_jackhammer(jh_holder)
	var jh_root: Node3D = parts["root"] as Node3D
	jh_root.position = Vector3(0.0, -0.58, 0.0)
	_chisel_node = parts["chisel"] as Node3D


func _build_laser_drill() -> void:
	var drill_holder: Node3D = Node3D.new()
	drill_holder.name = "DrillArmHolder"
	# Oriente le bras-foreuse Blender (buse -Y, manchette +Y, réacteur Cobalt +Z)
	# en prise FPS : buse droit devant (-Z), manchette côté bras (+Z), réacteur lumineux sur le dessus (+Y).
	drill_holder.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI)
	drill_holder.scale = Vector3.ONE * 0.78
	_model_root.add_child(drill_holder)

	var parts: Dictionary = DrillArmMeshBuilder.build_drill_arm(drill_holder)
	var drill_root: Node3D = parts["root"] as Node3D
	drill_root.position = Vector3(0.0, -0.56, 0.0)
	_spinner_node = parts["spinner"] as Node3D
	_muzzle_node = parts["muzzle"] as Node3D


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


func _make_emissive(col: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.2
	return mat
