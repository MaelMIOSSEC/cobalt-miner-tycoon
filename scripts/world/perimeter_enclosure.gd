class_name PerimeterEnclosure
extends Node3D

## Enceinte monumentale stylisée (style prison industrielle Panoptique / Moon Sweepers)
## épousant les 4 bordures de la plaine (174 m x 174 m) :
## - Soubassement béton gris ardoise (#2A2D34) + bande de chantier diagonale noir/ambre (#F59E0B)
## - Contreforts métalliques inclinés, poutrelles d'acier sombre, barreaux et grilles inclinées
##   regroupés en MultiMeshInstance3D pour garantir 60 FPS sur Intel UHD
## - 4 miradors d'angle avec projecteurs dirigés vers la plaine
## - Dôme monolithique en verre et acier (verrière radiale + anneaux + lanterneau central)
##   laissant passer le ciel et la lumière naturelle sans projeter d'ombre sur le terrain
## - Ouverture réservée au centre du mur Nord pour la Trémie Murale des Geôliers
## - Collisions BoxShape3D épousant exactement les murs et la courbure du dôme (anti-Jetpack).

const WALL_HEIGHT: float = 12.4
const PLINTH_HEIGHT: float = 3.8
const PLINTH_DEPTH_BELOW: float = 6.5
const WALL_THICKNESS: float = 2.2
const CHUTE_GAP_HALF_WIDTH: float = 4.2
const CHUTE_GAP_HEIGHT: float = 5.6
const BUTTRESS_SPACING: float = 6.0

# --- Dôme monolithique en verre ---
const DOME_BASE_OFFSET_Y: float = 15.0  # Repose au sommet des murs (12.4 m + assise verrière)
const DOME_RISE_HEIGHT: float = 41.0    # Culmine à ~56 m au-dessus du sol
const DOME_OCULUS_RADIUS: float = 13.5  # Lanterneau central vitré
const DOME_SECTORS: int = 24            # 24 nervures radiales d'acier
const DOME_RINGS: int = 5               # 5 anneaux concentriques

var _mat_concrete: StandardMaterial3D
var _mat_concrete_upper: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_steel_trim: StandardMaterial3D
var _mat_amber: StandardMaterial3D
var _mat_window_glow: StandardMaterial3D
var _mat_beacon_red: StandardMaterial3D
var _mat_cone_light: StandardMaterial3D
var _mat_dome_glass: StandardMaterial3D
var _mat_dome_oculus_glass: StandardMaterial3D
var _mat_hazard: ShaderMaterial


func build_enclosure(ground_y: float = 1.65) -> void:
	_setup_materials()
	var half: float = GameConfig.ENCLOSURE_HALF_EXTENT

	_build_four_walls(half, ground_y)
	_build_multimesh_details(half, ground_y)
	_build_corner_watchtowers(half, ground_y)
	_build_glass_dome(half, ground_y)
	_build_anti_escape_collisions(half, ground_y)


func _setup_materials() -> void:
	# Béton gris ardoise mat (#2A2D34)
	_mat_concrete = StandardMaterial3D.new()
	_mat_concrete.albedo_color = Color(0.165, 0.176, 0.204)
	_mat_concrete.roughness = 0.88
	_mat_concrete.metallic = 0.05

	# Panneaux supérieurs légèrement plus clairs pour le contraste architectural
	_mat_concrete_upper = StandardMaterial3D.new()
	_mat_concrete_upper.albedo_color = Color(0.215, 0.230, 0.262)
	_mat_concrete_upper.roughness = 0.84
	_mat_concrete_upper.metallic = 0.10

	# Acier structurel sombre satiné
	_mat_steel = StandardMaterial3D.new()
	_mat_steel.albedo_color = Color(0.105, 0.118, 0.142)
	_mat_steel.roughness = 0.46
	_mat_steel.metallic = 0.72

	# Acier brossé moyen (barreaux & grilles)
	_mat_steel_trim = StandardMaterial3D.new()
	_mat_steel_trim.albedo_color = Color(0.26, 0.29, 0.34)
	_mat_steel_trim.roughness = 0.40
	_mat_steel_trim.metallic = 0.78

	# Accent ambre chantier (#F59E0B)
	_mat_amber = StandardMaterial3D.new()
	_mat_amber.albedo_color = Color(0.961, 0.620, 0.043)
	_mat_amber.roughness = 0.42
	_mat_amber.metallic = 0.25

	# Vitres lumineuses chaudes des miradors
	_mat_window_glow = StandardMaterial3D.new()
	_mat_window_glow.albedo_color = Color(1.0, 0.84, 0.48)
	_mat_window_glow.emission_enabled = true
	_mat_window_glow.emission = Color(1.0, 0.72, 0.26)
	_mat_window_glow.emission_energy_multiplier = 2.6

	# Balise rouge-orangé d'alerte au sommet des miradors
	_mat_beacon_red = StandardMaterial3D.new()
	_mat_beacon_red.albedo_color = Color(1.0, 0.36, 0.18)
	_mat_beacon_red.emission_enabled = true
	_mat_beacon_red.emission = Color(0.96, 0.28, 0.12)
	_mat_beacon_red.emission_energy_multiplier = 3.8

	# Faisceaux lumineux volumétriques très légers (unshaded alpha, coût GPU minimal)
	_mat_cone_light = StandardMaterial3D.new()
	_mat_cone_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cone_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cone_light.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cone_light.albedo_color = Color(1.0, 0.92, 0.72, 0.075)

	# Verre translucide du dôme monolithique : teinte bleu-ardoise très légère,
	# laisse passer 100 % du ciel et du soleil (cast_shadow désactivé sur le MeshInstance3D).
	_mat_dome_glass = StandardMaterial3D.new()
	_mat_dome_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_dome_glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_dome_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_dome_glass.albedo_color = Color(0.68, 0.82, 0.94, 0.14)
	_mat_dome_glass.roughness = 0.08
	_mat_dome_glass.metallic = 0.14

	# Verre légèrement plus clair pour le lanterneau central (oculus)
	_mat_dome_oculus_glass = StandardMaterial3D.new()
	_mat_dome_oculus_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_dome_oculus_glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_dome_oculus_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_dome_oculus_glass.albedo_color = Color(0.86, 0.93, 1.0, 0.11)
	_mat_dome_oculus_glass.roughness = 0.05
	_mat_dome_oculus_glass.metallic = 0.08

	# Bande de chantier diagonale 3D noir & ambre
	_mat_hazard = ShaderMaterial.new()
	_mat_hazard.shader = load("res://shaders/hazard_stripe_3d.gdshader") as Shader


func _build_four_walls(half: float, ground_y: float) -> void:
	var full_span: float = half * 2.0 + WALL_THICKNESS
	var wall_center_offset: float = half + WALL_THICKNESS * 0.5
	var plinth_total_h: float = PLINTH_HEIGHT + PLINTH_DEPTH_BELOW
	var plinth_center_y: float = ground_y + (PLINTH_HEIGHT - PLINTH_DEPTH_BELOW) * 0.5
	var upper_h: float = WALL_HEIGHT - PLINTH_HEIGHT
	var upper_center_y: float = ground_y + PLINTH_HEIGHT + upper_h * 0.5

	# --- Murs Sud (+Z), Ouest (-X), Est (+X) : continus ---
	# Mur Sud (+Z)
	_build_wall_segment(Vector3(0.0, 0.0, wall_center_offset), full_span, true, ground_y, plinth_total_h, plinth_center_y, upper_h, upper_center_y, -1.0)
	# Mur Ouest (-X)
	_build_wall_segment(Vector3(-wall_center_offset, 0.0, 0.0), full_span, false, ground_y, plinth_total_h, plinth_center_y, upper_h, upper_center_y, 1.0)
	# Mur Est (+X)
	_build_wall_segment(Vector3(wall_center_offset, 0.0, 0.0), full_span, false, ground_y, plinth_total_h, plinth_center_y, upper_h, upper_center_y, -1.0)

	# --- Mur Nord (-Z) : scindé de part et d'autre de la Trémie Murale des Geôliers ---
	var side_span: float = (half + WALL_THICKNESS * 0.5) - CHUTE_GAP_HALF_WIDTH
	var side_center_x: float = CHUTE_GAP_HALF_WIDTH + side_span * 0.5
	_build_wall_segment(Vector3(-side_center_x, 0.0, -wall_center_offset), side_span, true, ground_y, plinth_total_h, plinth_center_y, upper_h, upper_center_y, 1.0)
	_build_wall_segment(Vector3(side_center_x, 0.0, -wall_center_offset), side_span, true, ground_y, plinth_total_h, plinth_center_y, upper_h, upper_center_y, 1.0)

	# Linteau massif + fondation basse au-dessus/en dessous de l'ouverture centrale de la Trémie
	var gap_w: float = CHUTE_GAP_HALF_WIDTH * 2.0 + 0.2
	var lintel_h: float = WALL_HEIGHT - CHUTE_GAP_HEIGHT
	_add_box(self, Vector3(gap_w, lintel_h, WALL_THICKNESS), Vector3(0.0, ground_y + CHUTE_GAP_HEIGHT + lintel_h * 0.5, -wall_center_offset), _mat_concrete_upper)
	_add_box(self, Vector3(gap_w, PLINTH_DEPTH_BELOW, WALL_THICKNESS), Vector3(0.0, ground_y - PLINTH_DEPTH_BELOW * 0.5, -wall_center_offset), _mat_concrete)
	# Poutrelle horizontale supérieure traversant au-dessus de la trémie
	_add_box(self, Vector3(gap_w, 0.55, WALL_THICKNESS + 0.45), Vector3(0.0, ground_y + WALL_HEIGHT, -wall_center_offset), _mat_steel)
	_add_box(self, Vector3(gap_w, 0.45, WALL_THICKNESS + 0.35), Vector3(0.0, ground_y + CHUTE_GAP_HEIGHT, -wall_center_offset), _mat_steel)


func _build_wall_segment(
	center_xz: Vector3,
	length: float,
	along_x: bool,
	ground_y: float,
	plinth_total_h: float,
	plinth_center_y: float,
	upper_h: float,
	upper_center_y: float,
	inward_sign: float
) -> void:
	var sz_plinth: Vector3 = Vector3(length, plinth_total_h, WALL_THICKNESS) if along_x else Vector3(WALL_THICKNESS, plinth_total_h, length)
	_add_box(self, sz_plinth, Vector3(center_xz.x, plinth_center_y, center_xz.z), _mat_concrete)

	var sz_upper: Vector3 = Vector3(length, upper_h, WALL_THICKNESS - 0.35) if along_x else Vector3(WALL_THICKNESS - 0.35, upper_h, length)
	_add_box(self, sz_upper, Vector3(center_xz.x, upper_center_y, center_xz.z), _mat_concrete_upper)

	# Bande de chantier rayée noir & ambre à la base de la face intérieure
	var inner_off: float = inward_sign * (WALL_THICKNESS * 0.5 + 0.04)
	var haz_pos: Vector3 = Vector3(center_xz.x, ground_y + 0.50, center_xz.z + inner_off) if along_x else Vector3(center_xz.x + inner_off, ground_y + 0.50, center_xz.z)
	var haz_sz: Vector3 = Vector3(length - 0.1, 0.96, 0.10) if along_x else Vector3(0.10, 0.96, length - 0.1)
	_add_box(self, haz_sz, haz_pos, _mat_hazard, false)

	# 3 poutrelles horizontales en acier sombre (base supérieure du socle, mi-hauteur, couronnement)
	for beam_y: float in [ground_y + PLINTH_HEIGHT, ground_y + 8.0, ground_y + WALL_HEIGHT]:
		var beam_h: float = 0.52 if beam_y > ground_y + 11.0 else 0.36
		var beam_sz: Vector3 = Vector3(length, beam_h, WALL_THICKNESS + 0.36) if along_x else Vector3(WALL_THICKNESS + 0.36, beam_h, length)
		_add_box(self, beam_sz, Vector3(center_xz.x, beam_y, center_xz.z), _mat_steel)

	# Rails horizontaux de la grille de sécurité inclinée vers l'intérieur au sommet
	for rail_idx: int in range(3):
		var frac: float = float(rail_idx + 1) / 3.0
		var ry: float = ground_y + WALL_HEIGHT + 1.15 + frac * 1.95
		var in_shift: float = inward_sign * (WALL_THICKNESS * 0.35 + frac * 1.95)
		var rpos: Vector3 = Vector3(center_xz.x, ry, center_xz.z + in_shift) if along_x else Vector3(center_xz.x + in_shift, ry, center_xz.z)
		var rsz: Vector3 = Vector3(length, 0.11, 0.11) if along_x else Vector3(0.11, 0.11, length)
		_add_box(self, rsz, rpos, _mat_steel_trim, false)


func _build_multimesh_details(half: float, ground_y: float) -> void:
	# Regroupe tous les contreforts inclinés, piliers verticaux, barreaux et consoles de grilles
	# en 4 MultiMeshInstance3D (4 draw calls pour tout le périmètre de 408 m !).
	var buttress_xforms: Array[Transform3D] = []
	var pillar_xforms: Array[Transform3D] = []
	var overhang_xforms: Array[Transform3D] = []
	var bar_xforms: Array[Transform3D] = []

	# Décrit les 4 murs : [normal_dir_inward, tangent_dir, center_pos, skip_center_gap]
	var sides: Array[Dictionary] = [
		{"inward": Vector3(0.0, 0.0, 1.0),  "tangent": Vector3(1.0, 0.0, 0.0),  "origin": Vector3(0.0, ground_y, -half), "yaw": 0.0,       "has_chute": true},
		{"inward": Vector3(0.0, 0.0, -1.0), "tangent": Vector3(-1.0, 0.0, 0.0), "origin": Vector3(0.0, ground_y, half),  "yaw": PI,        "has_chute": false},
		{"inward": Vector3(1.0, 0.0, 0.0),  "tangent": Vector3(0.0, 0.0, -1.0), "origin": Vector3(-half, ground_y, 0.0), "yaw": PI * 0.5,  "has_chute": false},
		{"inward": Vector3(-1.0, 0.0, 0.0), "tangent": Vector3(0.0, 0.0, 1.0),  "origin": Vector3(half, ground_y, 0.0),  "yaw": -PI * 0.5, "has_chute": false},
	]

	var max_coord: float = half - 4.5
	for side: Dictionary in sides:
		var inward: Vector3 = side["inward"] as Vector3
		var tangent: Vector3 = side["tangent"] as Vector3
		var origin: Vector3 = side["origin"] as Vector3
		var yaw: float = float(side["yaw"])
		var has_chute: bool = bool(side["has_chute"])
		var yaw_basis: Basis = Basis(Vector3.UP, yaw)

		# 1. Contreforts inclinés, piliers et bras inclinés de la grille tous les 6 m
		var pos_t: float = -max_coord
		while pos_t <= max_coord + 0.01:
			var in_chute_gap: bool = has_chute and absf(pos_t) < CHUTE_GAP_HALF_WIDTH + 1.2
			var base_pt: Vector3 = origin + tangent * pos_t

			if not in_chute_gap:
				# Contrefort métallique incliné au pied du mur
				var b_pos: Vector3 = base_pt + inward * 0.85 + Vector3(0.0, 2.35, 0.0)
				var b_basis: Basis = yaw_basis * Basis(Vector3.RIGHT, deg_to_rad(-22.0))
				buttress_xforms.append(Transform3D(b_basis, b_pos))

				# Pilastre vertical d'acier sur toute la hauteur du mur
				var p_pos: Vector3 = base_pt + inward * 0.16 + Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
				pillar_xforms.append(Transform3D(yaw_basis, p_pos))

			# Console de grille de sécurité inclinée à 38° vers l'intérieur au sommet
			var o_pos: Vector3 = base_pt + inward * 0.95 + Vector3(0.0, WALL_HEIGHT + 2.05, 0.0)
			var o_basis: Basis = yaw_basis * Basis(Vector3.RIGHT, deg_to_rad(38.0))
			overhang_xforms.append(Transform3D(o_basis, o_pos))

			pos_t += BUTTRESS_SPACING

		# 2. Barreaux verticaux épais tout au long du sommet (tous les 1.5 m)
		var bar_t: float = -max_coord
		while bar_t <= max_coord + 0.01:
			var bar_pos: Vector3 = origin + tangent * bar_t + inward * 0.05 + Vector3(0.0, WALL_HEIGHT + 0.85, 0.0)
			bar_xforms.append(Transform3D(yaw_basis, bar_pos))
			bar_t += 1.5

	# Création des 4 MultiMeshInstance3D
	var buttress_mesh: BoxMesh = BoxMesh.new()
	buttress_mesh.size = Vector3(0.62, 5.2, 1.35)
	_add_multimesh("ButtressesMultiMesh", buttress_mesh, _mat_steel, buttress_xforms, true)

	var pillar_mesh: BoxMesh = BoxMesh.new()
	pillar_mesh.size = Vector3(0.54, WALL_HEIGHT + 0.4, 0.56)
	_add_multimesh("PillarsMultiMesh", pillar_mesh, _mat_steel, pillar_xforms, true)

	var overhang_mesh: BoxMesh = BoxMesh.new()
	overhang_mesh.size = Vector3(0.22, 3.1, 0.28)
	_add_multimesh("OverhangBracketsMultiMesh", overhang_mesh, _mat_steel_trim, overhang_xforms, false)

	var bar_mesh: CylinderMesh = CylinderMesh.new()
	bar_mesh.top_radius = 0.065
	bar_mesh.bottom_radius = 0.065
	bar_mesh.height = 1.8
	bar_mesh.radial_segments = 6
	_add_multimesh("TopBarsMultiMesh", bar_mesh, _mat_steel_trim, bar_xforms, false)


func _add_multimesh(
	node_name: String,
	mesh: Mesh,
	mat: Material,
	transforms: Array[Transform3D],
	cast_shadows: bool
) -> void:
	if transforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(mmi)


func _build_corner_watchtowers(half: float, ground_y: float) -> void:
	var corners: Array[Vector2] = [
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(-half, half),
		Vector2(half, half),
	]

	for c: Vector2 in corners:
		var tower: Node3D = Node3D.new()
		tower.position = Vector3(c.x, ground_y, c.y)
		# Oriente chaque mirador vers le centre de la plaine (0, 0)
		var to_center: Vector3 = Vector3(-c.x, 0.0, -c.y).normalized()
		tower.rotation.y = atan2(to_center.x, to_center.z)
		add_child(tower)

		# Pylône d'angle blindé (du sous-sol jusqu'à la cabine)
		_add_box(tower, Vector3(4.6, 15.2 + PLINTH_DEPTH_BELOW, 4.6), Vector3(0.0, (15.2 - PLINTH_DEPTH_BELOW) * 0.5, 0.0), _mat_concrete)
		# Poutrelles d'angle sombres + bandeau ambre de signalisation
		_add_box(tower, Vector3(5.0, 0.55, 5.0), Vector3(0.0, 14.8, 0.0), _mat_steel)
		_add_box(tower, Vector3(4.85, 0.42, 4.85), Vector3(0.0, 12.6, 0.0), _mat_amber, false)

		# Cabine d'observation des geôliers (y = 15.0 .. 19.2)
		_add_box(tower, Vector3(5.4, 3.6, 5.4), Vector3(0.0, 16.9, 0.0), _mat_steel)
		# Bande vitrée lumineuse chaude face à la plaine
		_add_box(tower, Vector3(4.4, 1.05, 5.52), Vector3(0.0, 17.2, 0.0), _mat_window_glow, false)
		_add_box(tower, Vector3(5.52, 1.05, 4.4), Vector3(0.0, 17.2, 0.0), _mat_window_glow, false)

		# Toiture débordante + balise rouge-orangé au sommet
		_add_box(tower, Vector3(6.2, 0.45, 6.2), Vector3(0.0, 18.95, 0.0), _mat_concrete)
		_add_cyl(tower, 0.12, 0.18, 2.2, Vector3(0.0, 20.2, 0.0), _mat_steel_trim, false)
		var beacon: MeshInstance3D = MeshInstance3D.new()
		var bsph: SphereMesh = SphereMesh.new()
		bsph.radius = 0.34
		bsph.height = 0.68
		bsph.radial_segments = 10
		bsph.rings = 5
		beacon.mesh = bsph
		beacon.material_override = _mat_beacon_red
		beacon.position = Vector3(0.0, 21.45, 0.0)
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tower.add_child(beacon)

		# Projecteur orienté vers l'intérieur de la plaine (+Z local du mirador)
		_add_box(tower, Vector3(1.1, 0.75, 0.85), Vector3(0.0, 14.5, 2.8), _mat_steel_trim, false)
		_add_box(tower, Vector3(0.86, 0.52, 0.12), Vector3(0.0, 14.5, 3.24), _mat_window_glow, false)

		# Cône lumineux atmosphérique très léger pointant vers le chantier
		var cone_pivot: Node3D = Node3D.new()
		cone_pivot.position = Vector3(0.0, 14.4, 3.25)
		cone_pivot.rotation_degrees = Vector3(54.0, 0.0, 0.0)
		tower.add_child(cone_pivot)
		var cone_inst: MeshInstance3D = MeshInstance3D.new()
		var cone_mesh: CylinderMesh = CylinderMesh.new()
		cone_mesh.top_radius = 0.42
		cone_mesh.bottom_radius = 5.4
		cone_mesh.height = 24.0
		cone_mesh.radial_segments = 12
		cone_mesh.rings = 1
		cone_inst.mesh = cone_mesh
		cone_inst.material_override = _mat_cone_light
		cone_inst.position = Vector3(0.0, -12.0, 0.0)
		cone_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone_pivot.add_child(cone_inst)


func _dome_point(r_base: float, base_y: float, ring_t: float, angle: float) -> Vector3:
	var r: float = lerpf(r_base, DOME_OCULUS_RADIUS, ring_t)
	var y: float = base_y + DOME_RISE_HEIGHT * sin(ring_t * PI * 0.48)
	return Vector3(cos(angle) * r, y, sin(angle) * r)


func _build_glass_dome(half: float, ground_y: float) -> void:
	# Construit le dôme monolithique en verre & acier en seulement 3 ArrayMesh légers :
	# 1. Armature métallique sombre (24 nervures radiales, anneaux concentriques, tambour, lanterneau, poutres d'angle)
	# 2. Panneaux de verre translucide de la coupole et des 4 écoinçons d'angle (zéro ombre portée)
	# 3. Verrière lumineuse du lanterneau central (oculus)
	var dome_root: Node3D = Node3D.new()
	dome_root.name = "MonolithicGlassDome"
	add_child(dome_root)

	var base_y: float = ground_y + DOME_BASE_OFFSET_Y
	var r_base: float = half + 0.8
	var outer_half: float = half + WALL_THICKNESS * 0.5

	var frame_verts: PackedVector3Array = PackedVector3Array()
	var frame_norms: PackedVector3Array = PackedVector3Array()
	var glass_verts: PackedVector3Array = PackedVector3Array()
	var glass_norms: PackedVector3Array = PackedVector3Array()
	var oculus_verts: PackedVector3Array = PackedVector3Array()
	var oculus_norms: PackedVector3Array = PackedVector3Array()

	# 1. Coupole principale : 24 secteurs x 5 anneaux
	for r_idx: int in range(DOME_RINGS):
		var t0: float = float(r_idx) / float(DOME_RINGS)
		var t1: float = float(r_idx + 1) / float(DOME_RINGS)
		for s_idx: int in range(DOME_SECTORS):
			var a0: float = float(s_idx) * TAU / float(DOME_SECTORS)
			var a1: float = float(s_idx + 1) * TAU / float(DOME_SECTORS)

			var p00: Vector3 = _dome_point(r_base, base_y, t0, a0)
			var p10: Vector3 = _dome_point(r_base, base_y, t0, a1)
			var p11: Vector3 = _dome_point(r_base, base_y, t1, a1)
			var p01: Vector3 = _dome_point(r_base, base_y, t1, a0)

			# Panneau de verre translucide (face orientée vers l'intérieur + CULL_DISABLED)
			_append_quad(glass_verts, glass_norms, p00, p10, p11, p01)

			# Nervure radiale d'acier (arête s_idx de t0 à t1)
			var rib_w: float = 0.82 if (s_idx % 2 == 0) else 0.46
			var rib_h: float = 0.92 if (s_idx % 2 == 0) else 0.54
			_append_beam(frame_verts, frame_norms, p00, p01, rib_w, rib_h)

			# Anneau concentrique d'acier (poutrelle horizontale à t0)
			var ring_w: float = 1.35 if r_idx == 0 else 0.56
			var ring_h: float = 1.45 if r_idx == 0 else 0.64
			_append_beam(frame_verts, frame_norms, p00, p10, ring_w, ring_h)

			# Poutrelle sommitale de l'oculus (anneau supérieur)
			if r_idx == DOME_RINGS - 1:
				_append_beam(frame_verts, frame_norms, p01, p11, 0.95, 1.15)

	# 2. Lanterneau central (oculus panoptique au sommet du dôme)
	var oculus_base_y: float = _dome_point(r_base, base_y, 1.0, 0.0).y
	var oculus_drum_h: float = 4.6
	var oculus_apex: Vector3 = Vector3(0.0, oculus_base_y + oculus_drum_h + 3.2, 0.0)
	var oculus_segs: int = 12
	for k: int in range(oculus_segs):
		var a0: float = float(k) * TAU / float(oculus_segs)
		var a1: float = float(k + 1) * TAU / float(oculus_segs)
		var b0: Vector3 = Vector3(cos(a0) * DOME_OCULUS_RADIUS, oculus_base_y, sin(a0) * DOME_OCULUS_RADIUS)
		var b1: Vector3 = Vector3(cos(a1) * DOME_OCULUS_RADIUS, oculus_base_y, sin(a1) * DOME_OCULUS_RADIUS)
		var u0: Vector3 = b0 + Vector3(0.0, oculus_drum_h, 0.0)
		var u1: Vector3 = b1 + Vector3(0.0, oculus_drum_h, 0.0)

		# Vitres verticales du lanterneau + toit conique vitré
		_append_quad(oculus_verts, oculus_norms, b0, b1, u1, u0)
		_append_tri(oculus_verts, oculus_norms, u0, u1, oculus_apex)

		# Montants verticaux, couronne et arêtiers du lanterneau
		_append_beam(frame_verts, frame_norms, b0, u0, 0.44, 0.44)
		_append_beam(frame_verts, frame_norms, u0, u1, 0.56, 0.62)
		_append_beam(frame_verts, frame_norms, u0, oculus_apex, 0.36, 0.42)

	# 3. Couronnement carré sur les 4 murs + 4 écoinçons vitrés d'angle (scellent les coins carrés au tambour circulaire)
	var c_nw: Vector3 = Vector3(-outer_half, base_y, -outer_half)
	var c_ne: Vector3 = Vector3(outer_half, base_y, -outer_half)
	var c_se: Vector3 = Vector3(outer_half, base_y, outer_half)
	var c_sw: Vector3 = Vector3(-outer_half, base_y, outer_half)
	_append_beam(frame_verts, frame_norms, c_nw, c_ne, 1.4, 1.4)
	_append_beam(frame_verts, frame_norms, c_ne, c_se, 1.4, 1.4)
	_append_beam(frame_verts, frame_norms, c_se, c_sw, 1.4, 1.4)
	_append_beam(frame_verts, frame_norms, c_sw, c_nw, 1.4, 1.4)

	# Chaque quadrant (6 secteurs de 15°) relie l'arc circulaire au coin carré correspondant
	var corner_pts: Array[Vector3] = [c_se, c_sw, c_nw, c_ne]
	for q: int in range(4):
		var corner: Vector3 = corner_pts[q]
		var s_start: int = q * (DOME_SECTORS / 4)
		var s_end: int = (q + 1) * (DOME_SECTORS / 4)
		for s_idx: int in range(s_start, s_end):
			var a0: float = float(s_idx) * TAU / float(DOME_SECTORS)
			var a1: float = float(s_idx + 1) * TAU / float(DOME_SECTORS)
			var p0: Vector3 = Vector3(cos(a0) * r_base, base_y, sin(a0) * r_base)
			var p1: Vector3 = Vector3(cos(a1) * r_base, base_y, sin(a1) * r_base)
			# Vitre triangulaire d'écoinçon (scelle parfaitement le coin entre mur et tambour)
			_append_tri(glass_verts, glass_norms, corner, p1, p0)
			# Poutrelle métallique diagonale tous les 2 secteurs vers le mirador d'angle
			if s_idx % 2 == 0 or s_idx == s_start:
				_append_beam(frame_verts, frame_norms, corner, p0, 0.65, 0.78)

	# 4. Création des 3 MeshInstance3D optimisés (zéro projection d'ombre pour laisser 100 % du soleil sur le terrain)
	var frame_inst: MeshInstance3D = _create_array_mesh_instance("DomeSteelFrame", frame_verts, frame_norms, _mat_steel)
	frame_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_root.add_child(frame_inst)

	var glass_inst: MeshInstance3D = _create_array_mesh_instance("DomeGlassCanopy", glass_verts, glass_norms, _mat_dome_glass)
	glass_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_root.add_child(glass_inst)

	var oculus_inst: MeshInstance3D = _create_array_mesh_instance("DomeOculusGlass", oculus_verts, oculus_norms, _mat_dome_oculus_glass)
	oculus_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_root.add_child(oculus_inst)

	# Bandeau ambre discret sous la couronne du lanterneau central (signature DA chantier)
	var oculus_ring: MeshInstance3D = MeshInstance3D.new()
	var tor: TorusMesh = TorusMesh.new()
	tor.inner_radius = DOME_OCULUS_RADIUS - 0.35
	tor.outer_radius = DOME_OCULUS_RADIUS + 0.35
	tor.rings = 24
	tor.ring_segments = 6
	oculus_ring.mesh = tor
	oculus_ring.material_override = _mat_amber
	oculus_ring.position = Vector3(0.0, oculus_base_y - 0.35, 0.0)
	oculus_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_root.add_child(oculus_ring)


func _create_array_mesh_instance(
	node_name: String,
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	mat: Material
) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	if not verts.is_empty():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.material_override = mat
	return inst


func _append_tri(verts: PackedVector3Array, norms: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		return
	n = n.normalized()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	norms.append(n)
	norms.append(n)
	norms.append(n)


func _append_quad(verts: PackedVector3Array, norms: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_append_tri(verts, norms, a, b, c)
	_append_tri(verts, norms, a, c, d)


func _append_beam(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	p0: Vector3,
	p1: Vector3,
	width: float,
	height: float
) -> void:
	var axis: Vector3 = p1 - p0
	if axis.length_squared() < 0.0001:
		return
	var dir: Vector3 = axis.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	var side: Vector3 = dir.cross(up_ref).normalized() * (width * 0.5)
	var up: Vector3 = side.normalized().cross(dir).normalized() * (height * 0.5)

	var a0: Vector3 = p0 - side - up
	var a1: Vector3 = p0 + side - up
	var a2: Vector3 = p0 + side + up
	var a3: Vector3 = p0 - side + up

	var b0: Vector3 = p1 - side - up
	var b1: Vector3 = p1 + side - up
	var b2: Vector3 = p1 + side + up
	var b3: Vector3 = p1 - side + up

	# 4 faces longitudinales de la poutrelle (pas besoin d'embouts aux jonctions)
	_append_quad(verts, norms, a0, a1, b1, b0) # dessous
	_append_quad(verts, norms, a1, a2, b2, b1) # côté +
	_append_quad(verts, norms, a2, a3, b3, b2) # dessus
	_append_quad(verts, norms, a3, a0, b0, b3) # côté -


func _build_anti_escape_collisions(half: float, ground_y: float) -> void:
	# Un seul StaticBody3D regroupant uniquement des BoxShape3D simples (zéro trimesh !) :
	# - 4 murs verticaux épais et hauts (y = -20..+90) épousant exactement les bordures
	# - 4 rebords bloquants supérieurs à hauteur des grilles inclinées
	# - 4 écoinçons horizontaux + 4 anneaux de dalles inclinées épousant la courbure du dôme
	#   + 1 dalle centrale sous l'oculus (empêche hermétiquement toute sortie au Jetpack).
	var col_body: StaticBody3D = StaticBody3D.new()
	col_body.name = "EnclosureCollisions"
	col_body.collision_layer = 2
	col_body.collision_mask = 0
	add_child(col_body)

	var full_len: float = half * 2.0 + 8.0
	var col_thick: float = 4.0
	var col_h: float = 110.0
	var col_y: float = ground_y + 35.0
	var wall_pos_off: float = half + col_thick * 0.5 - 0.35

	# 4 parois verticales hermétiques (Nord, Sud, Ouest, Est)
	_add_box_col(col_body, Vector3(full_len, col_h, col_thick), Vector3(0.0, col_y, -wall_pos_off))
	_add_box_col(col_body, Vector3(full_len, col_h, col_thick), Vector3(0.0, col_y, wall_pos_off))
	_add_box_col(col_body, Vector3(col_thick, col_h, full_len), Vector3(-wall_pos_off, col_y, 0.0))
	_add_box_col(col_body, Vector3(col_thick, col_h, full_len), Vector3(wall_pos_off, col_y, 0.0))

	# Rebords bloquants supérieurs sous les grilles inclinées
	var eave_y: float = ground_y + WALL_HEIGHT + 2.3
	var eave_w: float = 4.5
	var eave_off: float = half - eave_w * 0.5 + 0.5
	_add_box_col(col_body, Vector3(full_len, 2.2, eave_w), Vector3(0.0, eave_y, -eave_off))
	_add_box_col(col_body, Vector3(full_len, 2.2, eave_w), Vector3(0.0, eave_y, eave_off))
	_add_box_col(col_body, Vector3(eave_w, 2.2, full_len), Vector3(-eave_off, eave_y, 0.0))
	_add_box_col(col_body, Vector3(eave_w, 2.2, full_len), Vector3(eave_off, eave_y, 0.0))

	# Collisions épousant la courbure du dôme en verre (4 anneaux x 16 dalles inclinées)
	var base_y: float = ground_y + DOME_BASE_OFFSET_Y
	var r_base: float = half + 0.8
	var col_rings: int = 4
	var col_sectors: int = 16
	for r_idx: int in range(col_rings):
		var t0: float = float(r_idx) / float(col_rings)
		var t1: float = float(r_idx + 1) / float(col_rings)
		var p_low: Vector3 = _dome_point(r_base, base_y, t0, 0.0)
		var p_high: Vector3 = _dome_point(r_base, base_y, t1, 0.0)
		var r_mid: float = (p_low.x + p_high.x) * 0.5
		var y_mid: float = (p_low.y + p_high.y) * 0.5
		var dr: float = p_low.x - p_high.x
		var dy: float = p_high.y - p_low.y
		var slope_len: float = sqrt(dr * dr + dy * dy) + 2.4
		var slope_pitch: float = atan2(dy, dr) # inclinaison vers le centre
		var outer_r: float = maxf(p_low.x, p_high.x)
		var chord_w: float = 2.0 * outer_r * sin(PI / float(col_sectors)) * 1.18 + 2.0

		for s_idx: int in range(col_sectors):
			var ang: float = (float(s_idx) + 0.5) * TAU / float(col_sectors)
			var slab_pos: Vector3 = Vector3(cos(ang) * r_mid, y_mid + 1.0, sin(ang) * r_mid)
			# Base orientée : +X pointe radialement vers l'extérieur, +Z tangent, +Y normale du dôme
			var radial_out: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var tangent_dir: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))
			var tilt_radial: Vector3 = (radial_out * cos(slope_pitch) - Vector3.UP * sin(slope_pitch)).normalized()
			var dome_normal: Vector3 = (Vector3.UP * cos(slope_pitch) + radial_out * sin(slope_pitch)).normalized()
			var slab_basis: Basis = Basis(tilt_radial, dome_normal, tangent_dir)
			_add_box_col_oriented(col_body, Vector3(slope_len, 2.6, chord_w), slab_pos, slab_basis)

	# 4 dalles d'écoinçons orientées à 45° scellant strictement les angles carrés à l'extérieur du tambour circulaire
	var diag_mid_r: float = (r_base + half * 1.41421356) * 0.5
	var diag_radial_len: float = (half * 1.41421356 - r_base) + 3.2
	var diag_tangent_w: float = half * 0.96
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var diag_dir: Vector3 = Vector3(sx, 0.0, sz).normalized()
			var diag_tan: Vector3 = Vector3(-diag_dir.z, 0.0, diag_dir.x)
			var corner_basis: Basis = Basis(diag_dir, Vector3.UP, diag_tan)
			var corner_pos: Vector3 = diag_dir * diag_mid_r + Vector3(0.0, base_y + 1.1, 0.0)
			_add_box_col_oriented(col_body, Vector3(diag_radial_len, 2.8, diag_tangent_w), corner_pos, corner_basis)

	# Dalle de scellement sous l'oculus central au sommet du dôme
	var oculus_y: float = _dome_point(r_base, base_y, 1.0, 0.0).y + 1.4
	var oculus_span: float = DOME_OCULUS_RADIUS * 2.4
	_add_box_col(col_body, Vector3(oculus_span, 3.0, oculus_span), Vector3(0.0, oculus_y, 0.0))


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_shadows: bool = true) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = sz
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(inst)
	return inst


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, cast_shadows: bool = true) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = 8
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(inst)
	return inst


func _add_box_col(parent: StaticBody3D, sz: Vector3, pos: Vector3) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	col.position = pos
	parent.add_child(col)


func _add_box_col_oriented(parent: StaticBody3D, sz: Vector3, pos: Vector3, basis_rot: Basis) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	col.transform = Transform3D(basis_rot.orthonormalized(), pos)
	parent.add_child(col)
