class_name MiningRobotMeshBuilder
extends RefCounted

## Construit en pur code (primitives + PickaxeMeshBuilder + matériaux PBR procéduraux)
## le robot mineur humanoïde modélisé dans Blender : blindage jaune chantier,
## squelette titane sombre, accents bleu Cobalt, visière/réacteur lumineux,
## jetpack dorsal bi-réacteur et pioche forgée animable dans la main droite.
## Orienté face à -Z (convention Godot), bottes posées sur Y = 0.

const ROBOT_SCALE: float = 0.78 # ~1.40 m de haut en jeu pour circuler aisément dans les galeries


static func build_robot(parent: Node3D) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "RobotVisualRoot"
	root.scale = Vector3.ONE * ROBOT_SCALE
	parent.add_child(root)

	var mat_ti: StandardMaterial3D = _make_mat(Color(0.20, 0.23, 0.28), 0.36, 0.88)
	var mat_yel: StandardMaterial3D = _make_mat(Color(0.95, 0.64, 0.06), 0.32, 0.30)
	var mat_blu: StandardMaterial3D = _make_mat(Color(0.10, 0.32, 0.68), 0.26, 0.72)
	var mat_glow: StandardMaterial3D = _make_emissive(Color(0.18, 0.75, 1.0), Color(0.08, 0.56, 1.0), 4.2)
	var mat_lamp: StandardMaterial3D = _make_emissive(Color(1.0, 0.94, 0.78), Color(1.0, 0.88, 0.58), 5.5)

	# --- Jambes & Bottes (Y = 0.0 .. 0.88) ---
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.145
		# Semelle + botte blindée
		_add_box(root, Vector3(0.135, 0.042, 0.250), Vector3(x, 0.021, -0.028), Vector3(0.0, side * 8.0, 0.0), mat_ti)
		_add_box(root, Vector3(0.125, 0.078, 0.210), Vector3(x, 0.075, -0.020), Vector3(0.0, side * 8.0, 0.0), mat_yel)
		# Articulations cheville, genou, hanche
		_add_sphere(root, 0.045, Vector3(x, 0.115, 0.0), mat_ti)
		_add_sphere(root, 0.052, Vector3(x, 0.485, -0.010), mat_ti)
		_add_sphere(root, 0.056, Vector3(side * 0.135, 0.865, 0.0), mat_ti)
		# Jambière & cuissarde blindées + genouillère
		_add_box(root, Vector3(0.122, 0.305, 0.132), Vector3(x, 0.295, -0.006), Vector3.ZERO, mat_yel)
		_add_box(root, Vector3(0.095, 0.105, 0.040), Vector3(x, 0.490, -0.068), Vector3(-8.0, 0.0, 0.0), mat_ti)
		_add_box(root, Vector3(0.135, 0.310, 0.142), Vector3(side * 0.140, 0.680, -0.005), Vector3.ZERO, mat_yel)

	# --- Bassin, Taille & Torse blindé (Y = 0.82 .. 1.44) ---
	_add_box(root, Vector3(0.260, 0.130, 0.195), Vector3(0.0, 0.885, 0.0), Vector3.ZERO, mat_ti)
	_add_box(root, Vector3(0.092, 0.062, 0.028), Vector3(0.0, 0.895, -0.104), Vector3.ZERO, mat_blu)
	_add_cylinder(root, 0.072, 0.066, 0.18, Vector3(0.0, 0.995, 0.0), Vector3.ZERO, mat_ti)

	# Plastron héroïque jaune chantier
	_add_box(root, Vector3(0.390, 0.365, 0.255), Vector3(0.0, 1.245, 0.0), Vector3.ZERO, mat_yel)
	_add_box(root, Vector3(0.240, 0.062, 0.036), Vector3(0.0, 1.375, -0.128), Vector3(-14.0, 0.0, 0.0), mat_blu)

	# Réacteur pectoral bleu Cobalt
	_add_cylinder(root, 0.056, 0.058, 0.036, Vector3(0.0, 1.270, -0.132), Vector3(90.0, 0.0, 0.0), mat_ti)
	_add_cylinder(root, 0.040, 0.040, 0.020, Vector3(0.0, 1.270, -0.146), Vector3(90.0, 0.0, 0.0), mat_glow)

	# Épaulières gauche & droite
	for side: float in [-1.0, 1.0]:
		_add_sphere(root, 0.058, Vector3(side * 0.265, 1.365, 0.0), mat_ti)
		_add_box(root, Vector3(0.155, 0.128, 0.178), Vector3(side * 0.275, 1.380, 0.0), Vector3(0.0, 0.0, -side * 8.0), mat_yel)
		_add_box(root, Vector3(0.026, 0.075, 0.115), Vector3(side * 0.348, 1.378, 0.0), Vector3(0.0, 0.0, -side * 14.0), mat_blu)

	# --- Cou & Casque de mineur (Y = 1.42 .. 1.82) ---
	_add_cylinder(root, 0.048, 0.056, 0.11, Vector3(0.0, 1.465, 0.0), Vector3.ZERO, mat_ti)
	_add_box(root, Vector3(0.165, 0.088, 0.188), Vector3(0.0, 1.540, -0.008), Vector3.ZERO, mat_ti)
	_add_box(root, Vector3(0.205, 0.165, 0.225), Vector3(0.0, 1.658, 0.004), Vector3.ZERO, mat_yel)
	_add_box(root, Vector3(0.052, 0.026, 0.165), Vector3(0.0, 1.748, 0.015), Vector3.ZERO, mat_blu)

	# Visière LED Cobalt + Lampe frontale + Antenne gauche
	_add_box(root, Vector3(0.154, 0.054, 0.028), Vector3(0.0, 1.615, -0.114), Vector3.ZERO, mat_glow)
	_add_cylinder(root, 0.028, 0.030, 0.044, Vector3(0.0, 1.695, -0.112), Vector3(90.0, 0.0, 0.0), mat_ti)
	_add_cylinder(root, 0.021, 0.021, 0.014, Vector3(0.0, 1.695, -0.132), Vector3(90.0, 0.0, 0.0), mat_lamp)
	for side: float in [-1.0, 1.0]:
		_add_cylinder(root, 0.032, 0.032, 0.035, Vector3(side * 0.110, 1.615, 0.0), Vector3(0.0, 0.0, 90.0), mat_ti)
	_add_cylinder(root, 0.004, 0.006, 0.18, Vector3(-0.120, 1.730, 0.015), Vector3(0.0, 0.0, 4.0), mat_ti)

	# --- Bras gauche (pose de garde détendue) ---
	var left_arm: Node3D = Node3D.new()
	left_arm.name = "LeftArmPivot"
	left_arm.position = Vector3(-0.270, 1.365, 0.0)
	root.add_child(left_arm)
	_add_box(left_arm, Vector3(0.102, 0.255, 0.108), Vector3(-0.025, -0.145, 0.012), Vector3(5.0, 0.0, -8.0), mat_yel)
	_add_sphere(left_arm, 0.042, Vector3(-0.045, -0.285, 0.022), mat_ti)
	_add_box(left_arm, Vector3(0.094, 0.235, 0.098), Vector3(-0.035, -0.405, -0.042), Vector3(-24.0, 0.0, 4.0), mat_yel)
	_add_box(left_arm, Vector3(0.052, 0.088, 0.072), Vector3(-0.028, -0.545, -0.098), Vector3(-18.0, 0.0, 0.0), mat_ti)

	# --- Bras droit articulé + Pioche forgée en main (animé au minage !) ---
	var right_arm_pivot: Node3D = Node3D.new()
	right_arm_pivot.name = "RightArmPivot"
	right_arm_pivot.position = Vector3(0.270, 1.365, 0.0)
	root.add_child(right_arm_pivot)

	_add_box(right_arm_pivot, Vector3(0.102, 0.255, 0.108), Vector3(0.032, -0.140, -0.018), Vector3(-8.0, 0.0, 10.0), mat_yel)
	_add_sphere(right_arm_pivot, 0.044, Vector3(0.058, -0.270, -0.030), mat_ti)
	_add_box(right_arm_pivot, Vector3(0.098, 0.225, 0.102), Vector3(0.052, -0.300, -0.140), Vector3(-76.0, 0.0, 0.0), mat_yel)
	_add_box(right_arm_pivot, Vector3(0.068, 0.082, 0.078), Vector3(0.052, -0.320, -0.285), Vector3.ZERO, mat_ti)

	# Pioche forgée (réutilise directement PickaxeMeshBuilder !)
	var pick_holder: Node3D = Node3D.new()
	pick_holder.name = "HeldPickaxeHolder"
	pick_holder.position = Vector3(0.054, -0.320, -0.295)
	# Pointe longue effilée vers l'avant (-Z), inclinée légèrement en avant (-20°) et vers l'extérieur (-12°)
	pick_holder.basis = Basis(Vector3.BACK, deg_to_rad(-12.0)) * Basis(Vector3.RIGHT, deg_to_rad(-22.0)) * Basis(Vector3.UP, PI * 0.5)
	right_arm_pivot.add_child(pick_holder)

	var pickaxe: Node3D = PickaxeMeshBuilder.build_pickaxe(pick_holder)
	pickaxe.position = Vector3(0.0, -0.34, 0.0)

	# --- Jetpack dorsal bi-réacteur (côté +Z derrière le torse) ---
	var jp_root: Node3D = Node3D.new()
	jp_root.name = "JetpackRoot"
	root.add_child(jp_root)

	_add_box(jp_root, Vector3(0.240, 0.320, 0.095), Vector3(0.0, 1.255, 0.175), Vector3.ZERO, mat_ti)
	_add_box(jp_root, Vector3(0.118, 0.280, 0.068), Vector3(0.0, 1.265, 0.215), Vector3.ZERO, mat_ti)
	_add_box(jp_root, Vector3(0.108, 0.048, 0.056), Vector3(0.0, 1.400, 0.228), Vector3.ZERO, mat_blu)
	_add_box(jp_root, Vector3(0.036, 0.190, 0.016), Vector3(0.0, 1.260, 0.252), Vector3.ZERO, mat_glow)

	var jetpack_flames: Node3D = Node3D.new()
	jetpack_flames.name = "JetpackFlames"
	jp_root.add_child(jetpack_flames)

	for side: float in [-1.0, 1.0]:
		var tx: float = side * 0.128
		# Sangle d'épaule + réservoir jaune + brides
		_add_box(jp_root, Vector3(0.044, 0.036, 0.165), Vector3(side * 0.115, 1.425, 0.090), Vector3(12.0, 0.0, 0.0), mat_ti)
		_add_cylinder(jp_root, 0.068, 0.068, 0.355, Vector3(tx, 1.275, 0.232), Vector3.ZERO, mat_yel)
		_add_sphere(jp_root, 0.066, Vector3(tx, 1.452, 0.232), mat_yel)
		_add_cylinder(jp_root, 0.073, 0.073, 0.026, Vector3(tx, 1.155, 0.232), Vector3.ZERO, mat_ti)
		_add_cylinder(jp_root, 0.073, 0.073, 0.026, Vector3(tx, 1.375, 0.232), Vector3.ZERO, mat_ti)
		# Aileron stabilisateur bleu Cobalt
		_add_box(jp_root, Vector3(0.130, 0.185, 0.036), Vector3(side * 0.245, 1.335, 0.252), Vector3(0.0, -side * 16.0, side * 12.0), mat_blu)
		# Tuyère en cloche inclinée vers l'arrière (+Z)
		_add_cylinder(jp_root, 0.038, 0.060, 0.135, Vector3(tx, 1.015, 0.248), Vector3(14.0, 0.0, side * 7.0), mat_ti)

		# Cône de plasma bleu Cobalt animable
		var flame_holder: Node3D = Node3D.new()
		flame_holder.position = Vector3(tx, 0.945, 0.265)
		flame_holder.rotation_degrees = Vector3(14.0, 0.0, side * 7.0)
		jetpack_flames.add_child(flame_holder)
		_add_cylinder(flame_holder, 0.046, 0.005, 0.220, Vector3(0.0, -0.105, 0.0), Vector3.ZERO, mat_glow)

	return {
		"root": root,
		"right_arm": right_arm_pivot,
		"jetpack_flames": jetpack_flames,
	}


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
	mat.roughness = 0.15
	return mat


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	cyl.radial_segments = 12
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 12
	sph.rings = 6
	inst.mesh = sph
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
