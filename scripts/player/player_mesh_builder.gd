class_name PlayerMeshBuilder
extends RefCounted

## Construit en pur code (primitives + matériaux PBR procéduraux, zéro asset externe)
## le personnage joueur modélisé dans Blender : mineur stylisé (~1,72 m) avec combinaison
## bleu indigo, gilet haute visibilité orange à bandes réfléchissantes, casque jaune à
## lampe frontale, lunettes teintées, ceinture (dynamite + torche), sac à dos rempli de
## cristaux de Cobalt et jetpack bi-réacteur intégré avec flammes animables.
## Orienté face à -Z (convention Godot), bottes posées à Y = 0.


static func build_player(parent: Node3D) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "PlayerBodyVisual"
	parent.add_child(root)

	var mat_skin: StandardMaterial3D = _make_mat(Color(0.76, 0.50, 0.36), 0.56, 0.0)
	var mat_hair: StandardMaterial3D = _make_mat(Color(0.14, 0.08, 0.045), 0.78, 0.0)
	var mat_suit: StandardMaterial3D = _make_mat(Color(0.08, 0.14, 0.28), 0.78, 0.0)
	var mat_vest: StandardMaterial3D = _make_mat(Color(0.92, 0.28, 0.025), 0.55, 0.0)
	var mat_reflect: StandardMaterial3D = _make_mat(Color(0.86, 0.90, 0.96), 0.22, 0.72)
	var mat_helmet: StandardMaterial3D = _make_mat(Color(0.96, 0.66, 0.02), 0.24, 0.08)
	mat_helmet.clearcoat_enabled = true
	mat_helmet.clearcoat = 0.45
	var mat_leather: StandardMaterial3D = _make_mat(Color(0.26, 0.13, 0.055), 0.62, 0.0)
	var mat_rubber: StandardMaterial3D = _make_mat(Color(0.06, 0.065, 0.075), 0.80, 0.0)
	var mat_goggles: StandardMaterial3D = _make_mat(Color(0.10, 0.46, 0.66), 0.10, 0.38)
	var mat_pack: StandardMaterial3D = _make_mat(Color(0.14, 0.17, 0.13), 0.82, 0.0)
	var mat_jetpack: StandardMaterial3D = _make_mat(Color(0.22, 0.26, 0.32), 0.32, 0.88)
	var mat_cobalt: StandardMaterial3D = _make_emissive(Color(0.12, 0.62, 1.0), Color(0.06, 0.48, 1.0), 3.6)
	var mat_lamp: StandardMaterial3D = _make_emissive(Color(1.0, 0.94, 0.78), Color(1.0, 0.88, 0.58), 0.8)
	var mat_dyn: StandardMaterial3D = _make_mat(Color(0.84, 0.12, 0.08), 0.55, 0.0)
	var mat_torch: StandardMaterial3D = _make_mat(Color(0.38, 0.24, 0.11), 0.72, 0.0)
	var mat_brass: StandardMaterial3D = _make_mat(Color(0.82, 0.58, 0.18), 0.24, 0.94)

	# ==========================================================================
	# 1. TORSE, GILET HAUTE VISIBILITÉ & CEINTURE UTILITAIRE
	# ==========================================================================
	# Bassin + torse combinaison
	_add_capsule(root, 0.145, 0.52, Vector3(0.0, 1.12, 0.0), Vector3.ZERO, mat_suit, Vector3(1.18, 1.0, 0.76))
	# Gilet orange sécurité + bandes réfléchissantes + fermeture
	_add_box(root, Vector3(0.375, 0.410, 0.242), Vector3(0.0, 1.180, -0.004), Vector3.ZERO, mat_vest)
	_add_box(root, Vector3(0.386, 0.032, 0.250), Vector3(0.0, 1.045, -0.004), Vector3.ZERO, mat_reflect)
	_add_box(root, Vector3(0.388, 0.032, 0.252), Vector3(0.0, 1.125, -0.004), Vector3.ZERO, mat_reflect)
	_add_box(root, Vector3(0.016, 0.414, 0.016), Vector3(0.0, 1.180, -0.125), Vector3.ZERO, mat_leather)

	# Ceinture cuir + boucle laiton + bretelles du sac
	_add_box(root, Vector3(0.335, 0.058, 0.232), Vector3(0.0, 0.935, 0.0), Vector3.ZERO, mat_leather)
	_add_box(root, Vector3(0.072, 0.056, 0.022), Vector3(0.0, 0.935, -0.118), Vector3.ZERO, mat_brass)
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.068, 0.082, 0.044), Vector3(side * 0.132, 0.925, -0.095), Vector3(0.0, side * 26.0, 0.0), mat_leather)
		_add_box(root, Vector3(0.036, 0.405, 0.020), Vector3(side * 0.112, 1.180, -0.126), Vector3.ZERO, mat_leather)
		_add_box(root, Vector3(0.042, 0.028, 0.018), Vector3(side * 0.112, 1.245, -0.136), Vector3.ZERO, mat_brass)
		_add_box(root, Vector3(0.038, 0.024, 0.250), Vector3(side * 0.110, 1.392, 0.004), Vector3.ZERO, mat_leather)

	# Dynamite à la hanche gauche (-X) et torche à la hanche droite (+X)
	var dynamite_node: Node3D = Node3D.new()
	dynamite_node.name = "HipDynamite"
	dynamite_node.position = Vector3(-0.172, 0.880, -0.010)
	dynamite_node.rotation_degrees = Vector3(8.0, 0.0, 12.0)
	root.add_child(dynamite_node)
	for off: Vector2 in [Vector2(0.0, 0.014), Vector2(-0.013, -0.010), Vector2(0.013, -0.010)]:
		_add_cylinder(dynamite_node, 0.014, 0.014, 0.16, Vector3(off.x, 0.0, off.y), Vector3.ZERO, mat_dyn)

	var torch_node: Node3D = Node3D.new()
	torch_node.name = "HipTorch"
	torch_node.position = Vector3(0.174, 0.885, -0.005)
	torch_node.rotation_degrees = Vector3(10.0, 0.0, -14.0)
	root.add_child(torch_node)
	_add_cylinder(torch_node, 0.022, 0.014, 0.21, Vector3.ZERO, Vector3.ZERO, mat_torch)

	# ==========================================================================
	# 2. TÊTE, BARBE, LUNETTES & CASQUE À LAMPE FRONTALE (head_pivot)
	# ==========================================================================
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.430, 0.0)
	root.add_child(head_pivot)

	# Cou + tête + nez + oreilles
	_add_cylinder(head_pivot, 0.050, 0.054, 0.10, Vector3(0.0, 0.030, 0.0), Vector3.ZERO, mat_skin)
	_add_sphere(head_pivot, 0.095, Vector3(0.0, 0.155, -0.004), mat_skin, Vector3(0.92, 1.15, 1.02))
	_add_sphere(head_pivot, 0.016, Vector3(0.0, 0.135, -0.098), mat_skin, Vector3(0.85, 1.05, 1.15))
	for side: float in [-1.0, 1.0]:
		_add_sphere(head_pivot, 0.020, Vector3(side * 0.088, 0.145, 0.004), mat_skin, Vector3(0.48, 1.20, 0.82))

	# Barbe + moustache + cheveux nuque
	_add_sphere(head_pivot, 0.082, Vector3(0.0, 0.092, -0.014), mat_hair, Vector3(1.02, 0.72, 1.04))
	for side: float in [-1.0, 1.0]:
		_add_sphere(head_pivot, 0.015, Vector3(side * 0.022, 0.106, -0.092), mat_hair, Vector3(1.55, 0.65, 0.72))
	_add_sphere(head_pivot, 0.086, Vector3(0.0, 0.175, 0.028), mat_hair, Vector3(1.02, 0.68, 0.90))

	# Lunettes teintées bleu-cyan + sangle
	for side: float in [-1.0, 1.0]:
		_add_cylinder(head_pivot, 0.026, 0.026, 0.026, Vector3(side * 0.038, 0.158, -0.096), Vector3(90.0, 0.0, 0.0), mat_rubber)
		_add_cylinder(head_pivot, 0.020, 0.020, 0.012, Vector3(side * 0.038, 0.158, -0.106), Vector3(90.0, 0.0, 0.0), mat_goggles)
	_add_box(head_pivot, Vector3(0.032, 0.014, 0.014), Vector3(0.0, 0.160, -0.102), Vector3.ZERO, mat_rubber)
	_add_cylinder(head_pivot, 0.095, 0.095, 0.022, Vector3(0.0, 0.158, 0.002), Vector3.ZERO, mat_rubber)

	# Casque de chantier jaune à nervure + visière avant (-Z)
	_add_sphere(head_pivot, 0.112, Vector3(0.0, 0.220, 0.004), mat_helmet, Vector3(1.0, 0.88, 1.08))
	_add_cylinder(head_pivot, 0.118, 0.122, 0.018, Vector3(0.0, 0.198, -0.018), Vector3.ZERO, mat_helmet)
	_add_box(head_pivot, Vector3(0.032, 0.034, 0.205), Vector3(0.0, 0.305, 0.002), Vector3.ZERO, mat_helmet)

	# Lampe frontale + lentille lumineuse dynamique
	_add_cylinder(head_pivot, 0.112, 0.112, 0.020, Vector3(0.0, 0.252, 0.004), Vector3.ZERO, mat_rubber)
	_add_cylinder(head_pivot, 0.028, 0.032, 0.034, Vector3(0.0, 0.256, -0.120), Vector3(90.0, 0.0, 0.0), mat_rubber)
	_add_cylinder(head_pivot, 0.022, 0.022, 0.012, Vector3(0.0, 0.256, -0.135), Vector3(90.0, 0.0, 0.0), mat_lamp)

	# ==========================================================================
	# 3. JAMBES ARTICULÉES, GENOUILLÈRES & BOTTES (left_leg / right_leg)
	# ==========================================================================
	var left_leg: Node3D = _build_leg(root, -1.0, mat_suit, mat_leather, mat_rubber)
	var right_leg: Node3D = _build_leg(root, 1.0, mat_suit, mat_leather, mat_rubber)

	# ==========================================================================
	# 4. BRAS ARTICULÉS & GANTS DE TRAVAIL (left_arm / right_arm + hand_socket)
	# ==========================================================================
	var left_arm: Node3D = _build_arm(root, -1.0, mat_suit, mat_leather)
	var right_arm: Node3D = _build_arm(root, 1.0, mat_suit, mat_leather)

	var right_hand_socket: Node3D = Node3D.new()
	right_hand_socket.name = "RightHandSocket"
	right_hand_socket.position = Vector3(0.068, -0.545, -0.090)
	right_arm.add_child(right_hand_socket)

	# ==========================================================================
	# 5. SAC À DOS DE MINEUR + CRISTAUX COBALT + JETPACK BI-RÉACTEUR (+Z)
	# ==========================================================================
	var pack_root: Node3D = Node3D.new()
	pack_root.name = "BackpackJetpackRoot"
	root.add_child(pack_root)

	_add_box(pack_root, Vector3(0.250, 0.370, 0.165), Vector3(0.0, 1.185, 0.205), Vector3.ZERO, mat_pack)
	_add_cylinder(pack_root, 0.044, 0.044, 0.230, Vector3(0.0, 1.005, 0.235), Vector3(0.0, 0.0, 90.0), mat_pack)
	_add_box(pack_root, Vector3(0.265, 0.042, 0.175), Vector3(0.0, 1.375, 0.215), Vector3.ZERO, mat_pack)

	# Cristaux de Cobalt dépassant du sac (mis à l'échelle selon le remplissage du sac !)
	var cobalt_crystals: Node3D = Node3D.new()
	cobalt_crystals.name = "BackpackCobaltCrystals"
	cobalt_crystals.position = Vector3(0.0, 1.385, 0.210)
	pack_root.add_child(cobalt_crystals)
	var cryst_specs: Array = [
		[Vector3(-0.055, 0.045,  0.000), Vector3( 12.0, 20.0,  18.0), Vector3(0.065, 0.155, 0.065)],
		[Vector3( 0.015, 0.062,  0.015), Vector3( -8.0, 55.0, -10.0), Vector3(0.078, 0.180, 0.078)],
		[Vector3( 0.068, 0.038, -0.010), Vector3( 15.0, 10.0, -22.0), Vector3(0.058, 0.140, 0.058)],
	]
	for cs: Array in cryst_specs:
		var inst: MeshInstance3D = MeshInstance3D.new()
		var prism: PrismMesh = PrismMesh.new()
		prism.size = cs[2] as Vector3
		inst.mesh = prism
		inst.material_override = mat_cobalt
		inst.position = cs[0] as Vector3
		inst.rotation_degrees = cs[1] as Vector3
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cobalt_crystals.add_child(inst)

	# Propulseurs latéraux jetpack + jauges cyan + flammes dynamiques
	var jetpack_flames: Node3D = Node3D.new()
	jetpack_flames.name = "JetpackFlames"
	jetpack_flames.visible = false
	pack_root.add_child(jetpack_flames)

	for side: float in [-1.0, 1.0]:
		var jx: float = side * 0.165
		var jy: float = 0.215
		_add_cylinder(pack_root, 0.054, 0.054, 0.300, Vector3(jx, 1.205, jy), Vector3.ZERO, mat_jetpack)
		_add_sphere(pack_root, 0.052, Vector3(jx, 1.355, jy), mat_jetpack)
		_add_box(pack_root, Vector3(0.068, 0.026, 0.032), Vector3(side * 0.130, 1.115, jy), Vector3.ZERO, mat_jetpack)
		_add_box(pack_root, Vector3(0.068, 0.026, 0.032), Vector3(side * 0.130, 1.305, jy), Vector3.ZERO, mat_jetpack)
		_add_box(pack_root, Vector3(0.012, 0.185, 0.020), Vector3(side * 0.216, 1.210, jy), Vector3.ZERO, mat_cobalt)
		_add_cylinder(pack_root, 0.034, 0.052, 0.115, Vector3(jx, 0.990, jy + 0.014), Vector3(14.0, 0.0, side * 6.0), mat_jetpack)

		var flame_holder: Node3D = Node3D.new()
		flame_holder.position = Vector3(jx, 0.935, jy + 0.030)
		flame_holder.rotation_degrees = Vector3(14.0, 0.0, side * 6.0)
		jetpack_flames.add_child(flame_holder)
		_add_cylinder(flame_holder, 0.044, 0.005, 0.260, Vector3(0.0, -0.125, 0.0), Vector3.ZERO, mat_cobalt)

	return {
		"root": root,
		"head": head_pivot,
		"left_leg": left_leg,
		"right_leg": right_leg,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"right_hand_socket": right_hand_socket,
		"jetpack_flames": jetpack_flames,
		"cobalt_crystals": cobalt_crystals,
		"dynamite_node": dynamite_node,
		"torch_node": torch_node,
		"headlamp_mat": mat_lamp,
	}


static func _build_leg(
	parent: Node3D,
	side: float,
	mat_suit: Material,
	mat_leather: Material,
	mat_rubber: Material
) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = "LeftLegPivot" if side < 0.0 else "RightLegPivot"
	pivot.position = Vector3(side * 0.112, 0.870, 0.0)
	parent.add_child(pivot)

	# Jambe combinaison
	_add_capsule(pivot, 0.068, 0.74, Vector3(0.0, -0.360, 0.0), Vector3.ZERO, mat_suit)
	# Genouillère foncée
	_add_box(pivot, Vector3(0.094, 0.110, 0.036), Vector3(0.0, -0.395, -0.066), Vector3(-6.0, 0.0, 0.0), mat_rubber)
	# Botte cuir + semelle caoutchouc posée à Y = 0 (local -0.870)
	_add_box(pivot, Vector3(0.110, 0.132, 0.215), Vector3(0.0, -0.772, -0.022), Vector3(0.0, side * 9.0, 0.0), mat_leather)
	_add_box(pivot, Vector3(0.118, 0.038, 0.232), Vector3(0.0, -0.851, -0.026), Vector3(0.0, side * 9.0, 0.0), mat_rubber)
	return pivot


static func _build_arm(
	parent: Node3D,
	side: float,
	mat_suit: Material,
	mat_leather: Material
) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = "LeftArmPivot" if side < 0.0 else "RightArmPivot"
	pivot.position = Vector3(side * 0.205, 1.345, 0.0)
	parent.add_child(pivot)

	# Manche haute + avant-bras
	_add_capsule(pivot, 0.056, 0.30, Vector3(side * 0.045, -0.140, 0.008), Vector3(4.0, 0.0, -side * 12.0), mat_suit)
	_add_capsule(pivot, 0.048, 0.27, Vector3(side * 0.064, -0.365, -0.038), Vector3(-20.0, 0.0, side * 4.0), mat_suit)
	# Gant de travail cuir
	_add_cylinder(pivot, 0.052, 0.048, 0.052, Vector3(side * 0.064, -0.490, -0.075), Vector3(-20.0, 0.0, 0.0), mat_leather)
	_add_sphere(pivot, 0.046, Vector3(side * 0.064, -0.545, -0.090), mat_leather, Vector3(0.82, 1.15, 1.05))
	return pivot


static func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat


static func _make_emissive(col: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.14
	return mat


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)


static func _add_cylinder(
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
	cyl.radial_segments = 14
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	scale_vec: Vector3 = Vector3.ONE
) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 14
	sph.rings = 8
	inst.mesh = sph
	inst.material_override = mat
	inst.position = pos
	inst.scale = scale_vec
	parent.add_child(inst)


static func _add_capsule(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	rot_deg: Vector3,
	mat: Material,
	scale_vec: Vector3 = Vector3.ONE
) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	cap.radial_segments = 14
	cap.rings = 6
	inst.mesh = cap
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scale_vec
	parent.add_child(inst)
