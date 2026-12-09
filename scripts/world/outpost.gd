class_name Outpost
extends Node3D

## Cabane / comptoir d'avant-poste en surface (100 % primitives procédurales).
## Fournit une zone d'interaction [E] (prête pour la boutique au Jalon 3)
## et une zone de recharge en surface (prête pour le jetpack/torches au Jalon 2).

signal player_entered_zone
signal player_exited_zone
signal recharge_zone_entered
signal recharge_zone_exited
signal shop_interaction_requested

@onready var interaction_area: Area3D = $InteractionArea
@onready var recharge_area: Area3D = $RechargeArea

var is_player_in_zone: bool = false
var is_player_in_recharge_zone: bool = false
var _pad_ring_material: StandardMaterial3D
var _hopper_label: Label3D
var _pulse_time: float = 0.0


func _ready() -> void:
	_build_procedural_cabin()
	_build_receiving_hopper()
	interaction_area.body_entered.connect(_on_body_entered)
	interaction_area.body_exited.connect(_on_body_exited)
	recharge_area.body_entered.connect(_on_recharge_entered)
	recharge_area.body_exited.connect(_on_recharge_exited)
	GameState.automation_changed.connect(_on_automation_changed)
	_refresh_hopper_label()


func _process(delta: float) -> void:
	if _pad_ring_material == null:
		return
	_pulse_time += delta * (6.0 if is_player_in_recharge_zone else 2.2)
	var base_e: float = 2.6 if is_player_in_recharge_zone else 1.4
	_pad_ring_material.emission_energy_multiplier = base_e + sin(_pulse_time) * 0.55


func interact() -> void:
	shop_interaction_requested.emit()


func get_hopper_intake_pos() -> Vector3:
	return to_global(Vector3(-4.45, 0.62, 1.45))


func get_hopper_intake_forward() -> Vector3:
	# Un tapis venant de -X vers +X entre droit dans la trémie
	return (global_transform.basis.x).normalized()


func _on_automation_changed(_dp: int, _ds: int, _md: int, _cp: int, _cs: int, _earn: int) -> void:
	_refresh_hopper_label()


func _refresh_hopper_label() -> void:
	if is_instance_valid(_hopper_label):
		_hopper_label.text = "TRÉMIE VENTE AUTO\nConnectez vos tapis\n+$%d" % GameState.automation_total_earnings


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		is_player_in_zone = true
		player_entered_zone.emit()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		is_player_in_zone = false
		player_exited_zone.emit()


func _on_recharge_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		is_player_in_recharge_zone = true
		recharge_zone_entered.emit()


func _on_recharge_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		is_player_in_recharge_zone = false
		recharge_zone_exited.emit()


func _build_procedural_cabin() -> void:
	var mat_wood_dark: StandardMaterial3D = _make_mat(Color(0.32, 0.21, 0.13), 0.88)
	var mat_wood_light: StandardMaterial3D = _make_mat(Color(0.52, 0.36, 0.22), 0.82)
	var mat_roof: StandardMaterial3D = _make_mat(Color(0.18, 0.22, 0.28), 0.78, 0.15)
	var mat_stone: StandardMaterial3D = _make_mat(Color(0.45, 0.45, 0.43), 0.92)
	var mat_metal: StandardMaterial3D = _make_mat(Color(0.28, 0.31, 0.36), 0.45, 0.75)

	var mat_cobalt_glow: StandardMaterial3D = StandardMaterial3D.new()
	mat_cobalt_glow.albedo_color = Color(0.18, 0.58, 1.0)
	mat_cobalt_glow.emission_enabled = true
	mat_cobalt_glow.emission = Color(0.15, 0.55, 1.0)
	mat_cobalt_glow.emission_energy_multiplier = 2.4
	mat_cobalt_glow.roughness = 0.2
	mat_cobalt_glow.metallic = 0.5

	var mat_lantern: StandardMaterial3D = StandardMaterial3D.new()
	mat_lantern.albedo_color = Color(1.0, 0.86, 0.55)
	mat_lantern.emission_enabled = true
	mat_lantern.emission = Color(1.0, 0.72, 0.30)
	mat_lantern.emission_energy_multiplier = 3.0

	var mat_pad: StandardMaterial3D = StandardMaterial3D.new()
	mat_pad.albedo_color = Color(0.15, 0.85, 0.95)
	mat_pad.emission_enabled = true
	mat_pad.emission = Color(0.10, 0.78, 0.95)
	mat_pad.emission_energy_multiplier = 1.6
	_pad_ring_material = mat_pad

	var structure: StaticBody3D = StaticBody3D.new()
	structure.name = "CabinStructure"
	structure.collision_layer = 2
	structure.collision_mask = 0
	add_child(structure)

	# 1. Plateforme de fondation en pierre/bois (affleurante à +0.12 m pour marcher dessus sans sauter)
	_add_box(structure, Vector3(7.2, 0.6, 5.4), Vector3(0.0, -0.18, 0.0), mat_stone, true)

	# 2. Murs arrière et latéraux de la cabane (ouverte devant vers +Z pour le comptoir)
	_add_box(structure, Vector3(6.4, 2.8, 0.28), Vector3(0.0, 1.52, -2.1), mat_wood_light, true) # Mur arrière
	_add_box(structure, Vector3(0.28, 2.8, 3.8), Vector3(-3.06, 1.52, -0.3), mat_wood_light, true) # Mur gauche
	_add_box(structure, Vector3(0.28, 2.8, 3.8), Vector3(3.06, 1.52, -0.3), mat_wood_light, true) # Mur droit

	# 3. Poteaux d'angle + auvent avant
	for px: float in [-3.05, 3.05]:
		_add_box(structure, Vector3(0.26, 2.9, 0.26), Vector3(px, 1.57, 2.15), mat_wood_dark, true)
	_add_box(structure, Vector3(6.6, 0.22, 0.26), Vector3(0.0, 2.92, 2.15), mat_wood_dark, false)

	# 4. Comptoir de vente central (face au joueur côté +Z)
	_add_box(structure, Vector3(4.6, 1.05, 0.9), Vector3(0.0, 0.64, 0.95), mat_wood_dark, true)
	_add_box(structure, Vector3(4.85, 0.14, 1.1), Vector3(0.0, 1.20, 0.95), mat_wood_light, true)

	# 5. Toit à double pente (PrismMesh)
	var roof_inst: MeshInstance3D = MeshInstance3D.new()
	var roof_mesh: PrismMesh = PrismMesh.new()
	roof_mesh.size = Vector3(7.6, 1.65, 5.8)
	roof_inst.mesh = roof_mesh
	roof_inst.material_override = mat_roof
	roof_inst.position = Vector3(0.0, 3.74, 0.05)
	structure.add_child(roof_inst)

	# 6. Enseigne & cristal de Cobalt décoratif sur le comptoir
	_add_box(structure, Vector3(3.6, 0.65, 0.14), Vector3(0.0, 3.27, 2.35), mat_metal, false)
	var sign_label: Label3D = Label3D.new()
	sign_label.text = "COMPTOIR COBALT"
	sign_label.font_size = 56
	sign_label.outline_size = 8
	sign_label.modulate = Color(0.55, 0.85, 1.0)
	sign_label.position = Vector3(0.0, 3.27, 2.44)
	add_child(sign_label)

	var crystal_base: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.28
	cyl.height = 0.12
	crystal_base.mesh = cyl
	crystal_base.material_override = mat_metal
	crystal_base.position = Vector3(-1.35, 1.33, 0.95)
	add_child(crystal_base)

	var crystal: MeshInstance3D = MeshInstance3D.new()
	var c_mesh: PrismMesh = PrismMesh.new()
	c_mesh.size = Vector3(0.28, 0.52, 0.28)
	crystal.mesh = c_mesh
	crystal.material_override = mat_cobalt_glow
	crystal.position = Vector3(-1.35, 1.64, 0.95)
	crystal.rotation_degrees = Vector3(8.0, 25.0, -10.0)
	add_child(crystal)

	# 7. Lanterne suspendue chaude au-dessus du comptoir
	var lantern_mesh: MeshInstance3D = MeshInstance3D.new()
	var l_box: BoxMesh = BoxMesh.new()
	l_box.size = Vector3(0.26, 0.34, 0.26)
	lantern_mesh.mesh = l_box
	lantern_mesh.material_override = mat_lantern
	lantern_mesh.position = Vector3(0.0, 2.57, 1.65)
	add_child(lantern_mesh)

	var lantern_light: OmniLight3D = OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.82, 0.52)
	lantern_light.light_energy = 1.8
	lantern_light.omni_range = 10.0
	lantern_light.position = Vector3(0.0, 2.47, 1.65)
	add_child(lantern_light)

	# 8. Borne / dalle de recharge énergétique devant le comptoir (posée au sol)
	var pad_base: MeshInstance3D = MeshInstance3D.new()
	var pad_cyl: CylinderMesh = CylinderMesh.new()
	pad_cyl.top_radius = 1.25
	pad_cyl.bottom_radius = 1.35
	pad_cyl.height = 0.14
	pad_base.mesh = pad_cyl
	pad_base.material_override = mat_metal
	pad_base.position = Vector3(2.3, 0.05, 3.65)
	add_child(pad_base)

	var pad_ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.92
	ring_mesh.outer_radius = 1.12
	pad_ring.mesh = ring_mesh
	pad_ring.material_override = mat_pad
	pad_ring.position = Vector3(2.3, 0.13, 3.65)
	add_child(pad_ring)

	var pad_label: Label3D = Label3D.new()
	pad_label.text = "RECHARGE"
	pad_label.font_size = 28
	pad_label.modulate = Color(0.45, 0.92, 1.0)
	pad_label.position = Vector3(2.3, 0.78, 3.65)
	pad_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(pad_label)


func _build_receiving_hopper() -> void:
	var mat_steel: StandardMaterial3D = _make_mat(Color(0.14, 0.16, 0.20), 0.42, 0.85)
	var mat_yellow: StandardMaterial3D = _make_mat(Color(0.92, 0.68, 0.08), 0.34, 0.20)
	var mat_glow: StandardMaterial3D = StandardMaterial3D.new()
	mat_glow.albedo_color = Color(0.08, 0.56, 1.0)
	mat_glow.emission_enabled = true
	mat_glow.emission = Color(0.06, 0.48, 1.0)
	mat_glow.emission_energy_multiplier = 2.6

	var hopper_body: StaticBody3D = StaticBody3D.new()
	hopper_body.name = "ReceivingHopper"
	hopper_body.collision_layer = 2
	hopper_body.collision_mask = 0
	hopper_body.position = Vector3(-3.95, 0.0, 1.45)
	add_child(hopper_body)

	# Socle + cuve de réception jaune/acier ouverte vers -X et vers le haut
	_add_box(hopper_body, Vector3(1.15, 0.52, 1.25), Vector3(0.0, 0.26, 0.0), mat_steel, true)
	_add_box(hopper_body, Vector3(0.10, 0.65, 1.25), Vector3(0.52, 0.84, 0.0), mat_yellow, true) # Paroi fond (+X)
	_add_box(hopper_body, Vector3(1.10, 0.58, 0.10), Vector3(0.0, 0.80, -0.58), mat_yellow, true) # Paroi -Z
	_add_box(hopper_body, Vector3(1.10, 0.58, 0.10), Vector3(0.0, 0.80, 0.58), mat_yellow, true) # Paroi +Z
	# Port de connexion magnétique femelle face -X à Y = 0.62
	_add_box(hopper_body, Vector3(0.08, 0.06, 0.90), Vector3(-0.52, 0.48, 0.0), mat_steel, false)
	_add_box(hopper_body, Vector3(0.03, 0.03, 0.58), Vector3(-0.57, 0.48, 0.0), mat_glow, false)
	for sz: float in [-0.42, 0.42]:
		_add_box(hopper_body, Vector3(0.08, 0.28, 0.08), Vector3(-0.52, 0.60, sz), mat_steel, false)
		_add_box(hopper_body, Vector3(0.06, 0.08, 0.025), Vector3(-0.52, 0.58, sz * 1.09), mat_glow, false)
	# Cadre lumineux intérieur (zone de télé-vente)
	_add_box(hopper_body, Vector3(0.86, 0.05, 0.96), Vector3(0.02, 0.53, 0.0), mat_glow, false)

	_hopper_label = Label3D.new()
	_hopper_label.font_size = 30
	_hopper_label.outline_size = 6
	_hopper_label.modulate = Color(0.52, 0.94, 1.0)
	_hopper_label.position = Vector3(-3.95, 1.65, 1.45)
	_hopper_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_hopper_label)


func _make_mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _add_box(parent: StaticBody3D, size: Vector3, pos: Vector3, mat: Material, with_collision: bool) -> void:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if with_collision:
		var col: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.position = pos
		parent.add_child(col)
