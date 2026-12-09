class_name MenuMinerAvatar
extends Node3D

## Avatar 3D procédural du mineur présenté sur l'écran d'accueil (zéro asset externe).
## Porte un casque de chantier ambre avec lampe frontale, un gilet industriel,
## un jetpack à réservoir bleu cobalt lumineux et tient la vraie pelle procédurale.

var _torso_pivot: Node3D
var _head_pivot: Node3D
var _right_arm_pivot: Node3D
var _left_arm_pivot: Node3D
var _cobalt_light: OmniLight3D
var _idle_time: float = 0.0


func _ready() -> void:
	_build_miner()


func _process(delta: float) -> void:
	if not visible:
		return
	_idle_time += delta
	var breath: float = sin(_idle_time * 1.9)
	if is_instance_valid(_torso_pivot):
		_torso_pivot.position.y = 0.90 + breath * 0.016
	if is_instance_valid(_head_pivot):
		_head_pivot.rotation.y = sin(_idle_time * 0.7) * 0.08
		_head_pivot.rotation.x = sin(_idle_time * 1.1) * 0.03
	if is_instance_valid(_left_arm_pivot):
		_left_arm_pivot.rotation.z = deg_to_rad(-8.0) + breath * 0.025
	if is_instance_valid(_cobalt_light):
		_cobalt_light.light_energy = 1.45 + sin(_idle_time * 3.1) * 0.25


func get_badge_world_position() -> Vector3:
	return global_position + Vector3(0.0, -0.05, 0.0)


func _build_miner() -> void:
	var mat_suit: StandardMaterial3D = _make_mat(Color(0.16, 0.18, 0.22), 0.84, 0.08)
	var mat_vest: StandardMaterial3D = _make_mat(Color(0.76, 0.44, 0.16), 0.65, 0.12)
	var mat_boots: StandardMaterial3D = _make_mat(Color(0.10, 0.09, 0.09), 0.78, 0.15)
	var mat_metal: StandardMaterial3D = _make_mat(Color(0.32, 0.35, 0.40), 0.35, 0.85)
	var mat_skin: StandardMaterial3D = _make_mat(Color(0.84, 0.68, 0.56), 0.78, 0.0)
	var mat_helmet: StandardMaterial3D = _make_mat(Color(0.96, 0.66, 0.10), 0.28, 0.15)
	var mat_gloves: StandardMaterial3D = _make_mat(Color(0.22, 0.17, 0.14), 0.85, 0.05)

	var mat_cobalt: StandardMaterial3D = StandardMaterial3D.new()
	mat_cobalt.albedo_color = Color(0.22, 0.74, 1.0)
	mat_cobalt.emission_enabled = true
	mat_cobalt.emission = Color(0.16, 0.66, 1.0)
	mat_cobalt.emission_energy_multiplier = 3.2
	mat_cobalt.roughness = 0.18

	var mat_lamp: StandardMaterial3D = StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(0.95, 0.98, 1.0)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(0.68, 0.90, 1.0)
	mat_lamp.emission_energy_multiplier = 4.0

	# Jambes + bottes lourdes (pieds posés exactement à y = 0.0)
	for side: float in [-1.0, 1.0]:
		var x_off: float = side * 0.14
		# Botte
		_add_box(self, Vector3(0.18, 0.20, 0.28), Vector3(x_off, 0.10, 0.03), mat_boots)
		# Jambe
		_add_cyl(self, 0.09, 0.10, 0.68, Vector3(x_off, 0.52, 0.0), mat_suit)
		# Genouillère renforcée
		_add_box(self, Vector3(0.14, 0.13, 0.06), Vector3(x_off, 0.48, 0.09), mat_metal)

	# Bassin + ceinture industrielle
	_add_box(self, Vector3(0.46, 0.22, 0.28), Vector3(0.0, 0.86, 0.0), mat_suit)
	_add_box(self, Vector3(0.49, 0.08, 0.31), Vector3(0.0, 0.92, 0.0), mat_boots)
	_add_box(self, Vector3(0.11, 0.09, 0.04), Vector3(0.0, 0.92, 0.16), mat_helmet)

	# Torse animé (respiration)
	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0.0, 0.90, 0.0)
	add_child(_torso_pivot)

	# Bustes + gilet de chantier cuivré
	_add_box(_torso_pivot, Vector3(0.48, 0.56, 0.29), Vector3(0.0, 0.30, 0.0), mat_suit)
	_add_box(_torso_pivot, Vector3(0.51, 0.44, 0.32), Vector3(0.0, 0.31, 0.0), mat_vest)
	# Bandes réfléchissantes sur le gilet
	_add_box(_torso_pivot, Vector3(0.53, 0.05, 0.34), Vector3(0.0, 0.20, 0.0), mat_helmet)
	_add_box(_torso_pivot, Vector3(0.53, 0.05, 0.34), Vector3(0.0, 0.38, 0.0), mat_helmet)

	# Sac / Jetpack dans le dos (-Z) avec cylindre de cobalt lumineux
	_add_box(_torso_pivot, Vector3(0.38, 0.46, 0.20), Vector3(0.0, 0.32, -0.24), mat_metal)
	for side: float in [-1.0, 1.0]:
		_add_cyl(_torso_pivot, 0.075, 0.085, 0.44, Vector3(side * 0.13, 0.30, -0.32), mat_metal)
		_add_cyl(_torso_pivot, 0.055, 0.070, 0.10, Vector3(side * 0.13, 0.05, -0.32), mat_boots)
	# Noyau bleu cobalt central du jetpack
	_add_cyl(_torso_pivot, 0.055, 0.055, 0.32, Vector3(0.0, 0.32, -0.35), mat_cobalt)

	_cobalt_light = OmniLight3D.new()
	_cobalt_light.light_color = Color(0.24, 0.74, 1.0)
	_cobalt_light.light_energy = 1.45
	_cobalt_light.omni_range = 4.2
	_cobalt_light.position = Vector3(0.0, 0.35, -0.45)
	_torso_pivot.add_child(_cobalt_light)

	# Tête + casque de mineur + lampe frontale
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.62, 0.0)
	_torso_pivot.add_child(_head_pivot)

	_add_cyl(_head_pivot, 0.08, 0.09, 0.10, Vector3(0.0, 0.04, 0.0), mat_skin)
	var head_inst: MeshInstance3D = MeshInstance3D.new()
	var head_sph: SphereMesh = SphereMesh.new()
	head_sph.radius = 0.175
	head_sph.height = 0.36
	head_inst.mesh = head_sph
	head_inst.material_override = mat_skin
	head_inst.position = Vector3(0.0, 0.20, 0.0)
	_head_pivot.add_child(head_inst)

	# Visière/lunettes de protection sombres
	_add_box(_head_pivot, Vector3(0.26, 0.08, 0.08), Vector3(0.0, 0.21, 0.14), mat_boots)
	_add_box(_head_pivot, Vector3(0.22, 0.05, 0.03), Vector3(0.0, 0.21, 0.175), mat_cobalt)

	# Casque de mineur jaune-ambre + rebord + lampe frontale
	var dome_inst: MeshInstance3D = MeshInstance3D.new()
	var dome_sph: SphereMesh = SphereMesh.new()
	dome_sph.radius = 0.21
	dome_sph.height = 0.28
	dome_inst.mesh = dome_sph
	dome_inst.material_override = mat_helmet
	dome_inst.position = Vector3(0.0, 0.31, 0.0)
	_head_pivot.add_child(dome_inst)

	_add_cyl(_head_pivot, 0.24, 0.25, 0.035, Vector3(0.0, 0.26, 0.02), mat_helmet)
	_add_box(_head_pivot, Vector3(0.09, 0.07, 0.08), Vector3(0.0, 0.34, 0.20), mat_metal)
	_add_cyl(_head_pivot, 0.032, 0.032, 0.03, Vector3(0.0, 0.34, 0.24), mat_lamp, Vector3(90.0, 0.0, 0.0))

	# Bras gauche détendu
	_left_arm_pivot = Node3D.new()
	_left_arm_pivot.position = Vector3(-0.32, 0.50, 0.0)
	_left_arm_pivot.rotation_degrees = Vector3(4.0, 0.0, -8.0)
	_torso_pivot.add_child(_left_arm_pivot)
	_add_cyl(_left_arm_pivot, 0.075, 0.07, 0.52, Vector3(0.0, -0.25, 0.0), mat_suit)
	_add_box(_left_arm_pivot, Vector3(0.11, 0.13, 0.11), Vector3(0.0, -0.53, 0.0), mat_gloves)

	# Bras droit tenant la pelle procédurale (ShovelMeshBuilder)
	_right_arm_pivot = Node3D.new()
	_right_arm_pivot.position = Vector3(0.32, 0.50, 0.02)
	_right_arm_pivot.rotation_degrees = Vector3(-24.0, 0.0, 12.0)
	_torso_pivot.add_child(_right_arm_pivot)
	_add_cyl(_right_arm_pivot, 0.075, 0.07, 0.52, Vector3(0.0, -0.25, 0.0), mat_suit)
	_add_box(_right_arm_pivot, Vector3(0.11, 0.13, 0.11), Vector3(0.0, -0.53, 0.02), mat_gloves)

	# Pelle tenue verticalement côté droit, lame posée près du sol et poignée en D au-dessus de la main
	var shovel_mount: Node3D = Node3D.new()
	shovel_mount.name = "ShovelMount"
	shovel_mount.position = Vector3(0.45, 0.02, 0.24)
	shovel_mount.rotation_degrees = Vector3(-10.0, -28.0, 7.0)
	shovel_mount.scale = Vector3.ONE * 1.18
	add_child(shovel_mount)
	ShovelMeshBuilder.build_shovel(shovel_mount)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = sz
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _add_cyl(
	parent: Node3D,
	top_r: float,
	bot_r: float,
	h: float,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = 14
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst
