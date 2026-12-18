class_name SafeZoneCabin
extends Node3D

## Cabane / Refuge de mineur industriel (Safe Zone) modélisée dans Blender
## (res://assets/models/safe_cabin.glb — style maquette Moon Sweepers) et placée
## dans l'angle Sud-Est (au plus loin de la Trémie Nord, orientée vers le centre) :
## - Extérieur : socle béton chanfreiné, bardage ardoise nervuré, poutrelles acier,
##   auvent de porche avec rampe d'entrée douce, fenêtres à barreaux, cheminée et mât balise
## - Intérieur : plancher bois + caillebotis central, charpente apparente, 3 postes
##   modélisés directement dans le GLB :
##   1. Coffre blindé de stockage tampon [E] (sécurise les minerais du sac sur place)
##   2. Station de ravitaillement [E] + recharge auto jetpack & torches
##   3. Poêle industriel en fonte [E] (chaleur, régénération vitalité & bonus Repos).

signal player_entered_safe_zone
signal player_exited_safe_zone
signal cabin_feedback(message: String, is_warning: bool)

const CABIN_MODEL_SCENE: PackedScene = preload("res://assets/models/safe_cabin.glb")

const STATION_INTERACT_RADIUS: float = 2.75
const HEARTH_WARMTH_RADIUS: float = 3.35

# Coordonnées locales Godot (X, Y=haut, Z=-Y_blender) alignées 1:1 sur le modèle Blender
const STASH_LOCAL_POS: Vector3 = Vector3(-2.10, 0.65, -1.65)
const SUPPLY_LOCAL_POS: Vector3 = Vector3(-2.05, 1.15, 1.85)
const HEARTH_LOCAL_POS: Vector3 = Vector3(1.75, 0.85, 1.05)
const BEACON_LOCAL_POS: Vector3 = Vector3(-1.65, 6.62, 2.10)

@onready var safe_zone_area: Area3D = $SafeZoneArea
@onready var beacon_marker: Marker3D = $BeaconMarker

var is_player_inside: bool = false

var _ceiling_light: OmniLight3D
var _hearth_light: OmniLight3D
var _porch_light: OmniLight3D
var _beacon_orb: MeshInstance3D
var _beacon_beam: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D
var _stash_led_mat: StandardMaterial3D
var _anim_time: float = 0.0
var _hearth_flare_timer: float = 0.0


func _ready() -> void:
	add_to_group("safe_zone")
	safe_zone_area.add_to_group("safe_zone")

	_instantiate_blender_model()
	_build_primitive_collisions()
	_build_dynamic_station_indicators()
	_build_lighting_and_beacon()

	safe_zone_area.body_entered.connect(_on_safe_zone_body_entered)
	safe_zone_area.body_exited.connect(_on_safe_zone_body_exited)
	GameState.stash_changed.connect(_on_stash_changed)
	_refresh_station_indicators()


func _process(delta: float) -> void:
	_anim_time += delta
	if _hearth_flare_timer > 0.0:
		_hearth_flare_timer = maxf(0.0, _hearth_flare_timer - delta)

	# Scintillement doux du foyer du poêle industriel (s'intensifie lors du repos [E])
	if _hearth_light != null:
		var flicker: float = sin(_anim_time * 6.5) * 0.16 + sin(_anim_time * 13.2) * 0.08
		var flare_boost: float = (_hearth_flare_timer / 1.8) * 1.5
		_hearth_light.light_energy = 2.4 + flicker + flare_boost

	# Pulsation chaleureuse de la balise de refuge au sommet du mât de toit
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.1)
	if _beacon_mat != null:
		_beacon_mat.emission_energy_multiplier = lerpf(2.8, 4.5, pulse)
	if _beam_mat != null:
		_beam_mat.albedo_color = Color(1.0, 0.72, 0.28, lerpf(0.055, 0.105, pulse))
	if _beacon_orb != null:
		_beacon_orb.position.y = BEACON_LOCAL_POS.y + sin(_anim_time * 1.8) * 0.08


func get_beacon_world_position() -> Vector3:
	if beacon_marker != null:
		return beacon_marker.global_position
	return to_global(BEACON_LOCAL_POS)


func is_point_safe(world_pos: Vector3) -> bool:
	# Utilisable par le futur système de mobs pour vérifier si un point est protégé
	var local_pt: Vector3 = to_local(world_pos)
	return (
		absf(local_pt.x) <= 3.05
		and local_pt.z >= -3.55
		and local_pt.z <= 3.70
		and local_pt.y >= -0.2
		and local_pt.y <= 4.4
	)


func is_player_near_hearth(player_world_pos: Vector3) -> bool:
	if not is_player_inside:
		return false
	var local_p: Vector3 = to_local(player_world_pos)
	var d_xz: Vector2 = Vector2(local_p.x - HEARTH_LOCAL_POS.x, local_p.z - HEARTH_LOCAL_POS.z)
	return d_xz.length() <= HEARTH_WARMTH_RADIUS


func get_active_station(player_world_pos: Vector3, cam_forward: Vector3) -> String:
	if not is_player_inside:
		return ""
	var local_p: Vector3 = to_local(player_world_pos)
	var local_fwd: Vector3 = (global_transform.basis.inverse() * cam_forward)
	local_fwd.y = 0.0
	if local_fwd.length_squared() > 0.0001:
		local_fwd = local_fwd.normalized()

	var stations: Dictionary = {
		"stash": STASH_LOCAL_POS,
		"supply": SUPPLY_LOCAL_POS,
		"hearth": HEARTH_LOCAL_POS,
	}
	var best_id: String = ""
	var best_score: float = 999.0
	for st_id: String in stations.keys():
		var st_pos: Vector3 = stations[st_id] as Vector3
		var to_st: Vector3 = Vector3(st_pos.x - local_p.x, 0.0, st_pos.z - local_p.z)
		var dist: float = to_st.length()
		if dist > STATION_INTERACT_RADIUS:
			continue
		# Favorise légèrement le poste vers lequel la caméra regarde
		var look_dot: float = local_fwd.dot(to_st.normalized()) if dist > 0.05 else 1.0
		var score: float = dist - look_dot * 0.78
		if score < best_score:
			best_score = score
			best_id = st_id
	return best_id


func get_interaction_prompt(player_world_pos: Vector3, cam_forward: Vector3) -> String:
	var station: String = get_active_station(player_world_pos, cam_forward)
	match station:
		"stash":
			var bag_w: int = GameState.get_backpack_used_weight()
			var bag_val: int = GameState.get_backpack_total_value()
			var stash_w: int = GameState.get_stash_used_weight()
			var stash_free: int = GameState.get_stash_free_weight()
			var stash_val: int = GameState.get_stash_total_value()
			if bag_w > 0 and stash_free > 0:
				return "[E] Coffre Blindé — Déposer %d kg (%s)  •  Stock : %d/%d kg" % [
					bag_w,
					UIStyle.format_money(bag_val),
					stash_w,
					GameState.CABIN_STASH_CAPACITY,
				]
			if stash_w > 0 and GameState.get_backpack_free_weight() > 0:
				return "[E] Coffre Blindé — Récupérer le butin  •  Stock : %d/%d kg (%s)" % [
					stash_w,
					GameState.CABIN_STASH_CAPACITY,
					UIStyle.format_money(stash_val),
				]
			if stash_w <= 0:
				return "[E] Coffre Blindé — Vide (0/%d kg) • Sécurisez vos minerais ici" % GameState.CABIN_STASH_CAPACITY
			return "[E] Coffre Blindé — Sac & Coffre pleins (%d/%d kg)" % [stash_w, GameState.CABIN_STASH_CAPACITY]
		"supply":
			return "[E] Console Ravitaillement — Carburant 100 %% & Torches (%d/%d)" % [
				GameState.torches,
				GameState.get_max_torches(),
			]
		"hearth":
			return "[E] Poêle en fonte — Se réchauffer & Repos (+15 % vitesse/minage, -20 % jetpack)"
		_:
			return ""


func interact(player_world_pos: Vector3, cam_forward: Vector3) -> bool:
	var station: String = get_active_station(player_world_pos, cam_forward)
	if station.is_empty():
		return false

	match station:
		"stash":
			_interact_stash()
			return true
		"supply":
			_interact_supply()
			return true
		"hearth":
			_interact_hearth()
			return true
	return false


func _interact_stash() -> void:
	var bag_w: int = GameState.get_backpack_used_weight()
	var stash_w: int = GameState.get_stash_used_weight()
	var stash_free: int = GameState.get_stash_free_weight()

	if bag_w > 0 and stash_free > 0:
		var res: Dictionary = GameState.deposit_backpack_to_stash()
		var moved_w: int = int(res["moved_weight"])
		var moved_v: int = int(res["moved_value"])
		if moved_w > 0:
			cabin_feedback.emit(
				"Butin sécurisé dans le coffre blindé : +%d kg (%s) — Stock : %d/%d kg" % [
					moved_w,
					UIStyle.format_money(moved_v),
					GameState.get_stash_used_weight(),
					GameState.CABIN_STASH_CAPACITY,
				],
				false
			)
		else:
			cabin_feedback.emit("Coffre blindé plein (%d/%d kg) !" % [stash_w, GameState.CABIN_STASH_CAPACITY], true)
		return

	if stash_w > 0:
		if GameState.get_backpack_free_weight() <= 0:
			cabin_feedback.emit("Votre sac à dos est déjà plein !", true)
			return
		var res_out: Dictionary = GameState.withdraw_stash_to_backpack()
		var out_w: int = int(res_out["moved_weight"])
		var out_v: int = int(res_out["moved_value"])
		if out_w > 0:
			cabin_feedback.emit(
				"Butin récupéré du coffre : +%d kg (%s) — Reste : %d/%d kg" % [
					out_w,
					UIStyle.format_money(out_v),
					GameState.get_stash_used_weight(),
					GameState.CABIN_STASH_CAPACITY,
				],
				false
			)
		else:
			cabin_feedback.emit("Place insuffisante dans le sac pour les minerais du coffre.", true)
		return

	cabin_feedback.emit("Coffre blindé vide : rapportez des minerais ici pour les sécuriser.", false)


func _interact_supply() -> void:
	var fuel_needed: bool = GameState.fuel < GameState.get_max_fuel() - 0.5
	var torches_refilled: bool = GameState.refill_torches()
	GameState.refill_fuel_instant()
	if fuel_needed or torches_refilled:
		cabin_feedback.emit(
			"Ravitaillement effectué : Jetpack 100 %% & Torches %d/%d !" % [
				GameState.torches,
				GameState.get_max_torches(),
			],
			false
		)
	else:
		cabin_feedback.emit(
			"Équipement déjà au maximum (Jetpack 100 %%, Torches %d/%d)." % [
				GameState.torches,
				GameState.get_max_torches(),
			],
			false
		)


func _interact_hearth() -> void:
	GameState.apply_cabin_hearth_rest(true)
	_hearth_flare_timer = 1.8
	cabin_feedback.emit(
		"Chaleur du poêle : Repos complet ! (+15 % vitesse/minage & -20 % jetpack pendant 2 min)",
		false
	)


func _instantiate_blender_model() -> void:
	var model_root: Node3D = CABIN_MODEL_SCENE.instantiate() as Node3D
	model_root.name = "CabinBlenderModel"
	add_child(model_root)


func _build_primitive_collisions() -> void:
	# Collisions BoxShape3D simples uniquement (layer 2, zéro trimesh), alignées 1:1
	# sur le nouveau modèle industriel Blender (X: ±3.20, Z: -3.60..+3.80, porche -5.15..-3.60).
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "CabinCollisions"
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)

	# 1. Plancher intérieur (face supérieure exactement à Y = +0.14) & dalle de porche (Y = +0.10)
	_add_col_box(body, Vector3(6.40, 0.28, 7.50), Vector3(0.0, 0.00, 0.10))
	_add_col_box(body, Vector3(4.24, 0.22, 1.66), Vector3(0.0, -0.01, -4.35))

	# 2. Rampes d'entrée douces : sol plat (-0.08) -> porche (+0.10) -> plancher intérieur (+0.14)
	_add_col_box(
		body,
		Vector3(2.40, 0.16, 1.15),
		Vector3(0.0, -0.06, -5.38),
		Vector3(deg_to_rad(-8.5), 0.0, 0.0)
	)
	_add_col_box(
		body,
		Vector3(1.85, 0.12, 0.75),
		Vector3(0.0, 0.06, -3.72),
		Vector3(deg_to_rad(-4.0), 0.0, 0.0)
	)

	# 3. Poteaux & auvent du porche (laisse l'accès central X dans [-1.55, +1.55] libre)
	_add_col_box(body, Vector3(0.36, 2.80, 0.36), Vector3(-1.75, 1.45, -4.98))
	_add_col_box(body, Vector3(0.36, 2.80, 0.36), Vector3(1.75, 1.45, -4.98))
	_add_col_box(body, Vector3(4.10, 0.24, 1.85), Vector3(0.0, 2.94, -4.38), Vector3(deg_to_rad(11.0), 0.0, 0.0))

	# 4. Murs principaux (arrière +Z, gauche +X, droite -X)
	_add_col_box(body, Vector3(6.60, 4.90, 0.36), Vector3(0.0, 2.50, 3.80))
	_add_col_box(body, Vector3(0.36, 3.15, 7.60), Vector3(3.20, 1.65, 0.10))
	_add_col_box(body, Vector3(0.36, 3.15, 7.60), Vector3(-3.20, 1.65, 0.10))

	# 5. Mur avant (-Z) scindé autour de la porte ouverte (passage libre : X dans [-0.88, +0.88], Y < 2.48)
	_add_col_box(body, Vector3(2.50, 3.15, 0.36), Vector3(-2.13, 1.65, -3.60))
	_add_col_box(body, Vector3(2.50, 3.15, 0.36), Vector3(2.13, 1.65, -3.60))
	_add_col_box(body, Vector3(2.20, 2.48, 0.36), Vector3(0.0, 3.72, -3.60))

	# 6. Deux pans inclinés de la toiture métallique (~30.3°) + cheminée
	var slope_angle: float = atan2(4.92 - 3.05, 3.20)
	_add_col_box(body, Vector3(4.65, 0.32, 8.80), Vector3(1.94, 3.84, 0.10), Vector3(0.0, 0.0, -slope_angle))
	_add_col_box(body, Vector3(4.65, 0.32, 8.80), Vector3(-1.94, 3.84, 0.10), Vector3(0.0, 0.0, slope_angle))
	_add_col_box(body, Vector3(0.76, 2.50, 0.76), Vector3(1.85, 5.05, 1.05))

	# 7. Accessoires extérieurs collés aux murs (bidons/caisses à droite, abri bois à gauche)
	_add_col_box(body, Vector3(0.72, 1.00, 2.35), Vector3(-3.68, 0.52, 2.15))
	_add_col_box(body, Vector3(0.66, 1.20, 1.56), Vector3(3.62, 0.62, 2.15))

	# 8. Mobilier intérieur contre les murs (allée centrale X dans [-1.50, +1.50] 100 % fluide)
	_add_col_box(body, Vector3(0.98, 0.90, 1.48), Vector3(-2.25, 0.56, -1.65)) # Coffre blindé
	_add_col_box(body, Vector3(1.04, 1.00, 2.24), Vector3(-2.20, 0.60, 1.85))  # Console ravitaillement
	_add_col_box(body, Vector3(1.42, 1.38, 2.65), Vector3(2.05, 0.78, 1.45))   # Poêle fonte + bois
	_add_col_box(body, Vector3(0.92, 0.88, 1.70), Vector3(2.28, 0.56, -1.30))  # Bureau plans
	_add_col_box(body, Vector3(2.04, 0.68, 0.92), Vector3(0.05, 0.44, 3.05))   # Lit de camp


func _build_dynamic_station_indicators() -> void:
	# Seul un fin bandeau LED dynamique est ajouté par code sur la façade du coffre blindé
	# Blender afin de refléter en temps réel la présence de butin stocké (zéro doublon visuel).
	_stash_led_mat = StandardMaterial3D.new()
	_stash_led_mat.albedo_color = Color(0.96, 0.68, 0.18)
	_stash_led_mat.emission_enabled = true
	_stash_led_mat.emission = Color(0.96, 0.64, 0.16)
	_stash_led_mat.emission_energy_multiplier = 1.6

	var led_inst: MeshInstance3D = MeshInstance3D.new()
	led_inst.name = "StashStatusLED"
	var led_box: BoxMesh = BoxMesh.new()
	led_box.size = Vector3(0.05, 0.07, 0.86)
	led_inst.mesh = led_box
	led_inst.material_override = _stash_led_mat
	led_inst.position = Vector3(-1.77, 0.86, -1.65)
	led_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(led_inst)


func _build_lighting_and_beacon() -> void:
	# 1. Luminaire suspendu chaleureux au centre du plafond (sans ombres portées -> 60 FPS Intel UHD)
	_ceiling_light = OmniLight3D.new()
	_ceiling_light.name = "CeilingPendantLight"
	_ceiling_light.position = Vector3(0.0, 2.92, -0.30)
	_ceiling_light.light_color = Color(1.0, 0.80, 0.48)
	_ceiling_light.light_energy = 1.95
	_ceiling_light.omni_range = 9.8
	_ceiling_light.omni_attenuation = 1.25
	_ceiling_light.shadow_enabled = false
	add_child(_ceiling_light)

	# 2. Lumière chaude scintillante devant le foyer du poêle en fonte
	_hearth_light = OmniLight3D.new()
	_hearth_light.name = "HearthLight"
	_hearth_light.position = Vector3(1.18, 1.05, 1.05)
	_hearth_light.light_color = Color(1.0, 0.54, 0.16)
	_hearth_light.light_energy = 2.4
	_hearth_light.omni_range = 8.5
	_hearth_light.omni_attenuation = 1.3
	_hearth_light.shadow_enabled = false
	add_child(_hearth_light)

	# 3. Projecteur/lanterne de porche chaleureux devant l'entrée (-Z local)
	_porch_light = OmniLight3D.new()
	_porch_light.name = "PorchLanternLight"
	_porch_light.position = Vector3(0.45, 2.38, -4.35)
	_porch_light.light_color = Color(1.0, 0.74, 0.36)
	_porch_light.light_energy = 2.4
	_porch_light.omni_range = 14.5
	_porch_light.omni_attenuation = 1.15
	_porch_light.shadow_enabled = false
	add_child(_porch_light)

	# 4. Balise lumineuse ambrée au sommet du mât de toit (repérable à 175 m)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(1.0, 0.80, 0.36)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.64, 0.16)
	_beacon_mat.emission_energy_multiplier = 3.6
	_beacon_mat.roughness = 0.25

	_beacon_orb = MeshInstance3D.new()
	_beacon_orb.name = "RefugeBeaconOrb"
	var orb_mesh: SphereMesh = SphereMesh.new()
	orb_mesh.radius = 0.32
	orb_mesh.height = 0.64
	orb_mesh.radial_segments = 10
	orb_mesh.rings = 6
	_beacon_orb.mesh = orb_mesh
	_beacon_orb.material_override = _beacon_mat
	_beacon_orb.position = BEACON_LOCAL_POS
	_beacon_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon_orb)

	# Fin faisceau lumineux vertical (guide visuel discret depuis l'autre bout de la plaine)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.72, 0.28, 0.08)

	_beacon_beam = MeshInstance3D.new()
	_beacon_beam.name = "RefugeBeaconBeam"
	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = 0.12
	beam_mesh.bottom_radius = 0.54
	beam_mesh.height = 17.5
	beam_mesh.radial_segments = 10
	beam_mesh.rings = 1
	_beacon_beam.mesh = beam_mesh
	_beacon_beam.material_override = _beam_mat
	_beacon_beam.position = BEACON_LOCAL_POS + Vector3(0.0, 8.8, 0.0)
	_beacon_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon_beam)


func _on_stash_changed(_used_w: int, _cap: int, _val: int) -> void:
	_refresh_station_indicators()


func _refresh_station_indicators() -> void:
	if _stash_led_mat == null:
		return
	var has_loot: bool = GameState.get_stash_used_weight() > 0
	if has_loot:
		_stash_led_mat.albedo_color = Color(0.24, 0.78, 1.0)
		_stash_led_mat.emission = Color(0.20, 0.74, 1.0)
		_stash_led_mat.emission_energy_multiplier = 2.8
	else:
		_stash_led_mat.albedo_color = Color(0.96, 0.68, 0.18)
		_stash_led_mat.emission = Color(0.96, 0.64, 0.16)
		_stash_led_mat.emission_energy_multiplier = 1.4


func _add_col_box(
	parent: StaticBody3D,
	sz: Vector3,
	pos: Vector3,
	rot_euler: Vector3 = Vector3.ZERO
) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position = pos
	col.rotation = rot_euler
	parent.add_child(col)


func _on_safe_zone_body_entered(body: Node3D) -> void:
	if body is PlayerController or body.name == "Player":
		if not is_player_inside:
			is_player_inside = true
			player_entered_safe_zone.emit()


func _on_safe_zone_body_exited(body: Node3D) -> void:
	if body is PlayerController or body.name == "Player":
		if is_player_inside:
			is_player_inside = false
			player_exited_safe_zone.emit()
