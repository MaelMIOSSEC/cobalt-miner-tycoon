class_name JailerChute
extends Node3D

## Sas de Livraison / Trémie Murale Blindée des Geôliers intégrée au centre du mur Nord :
## - Ouverture renforcée dans le mur d'enceinte avec cadre acier, barreaux espacés et tunnel sombre
## - Trémie blindée + convoyeur incliné évacuant les minerais vers l'extérieur de l'enclos
## - Boîtier d'interphone des geôliers ([E] pour vendre & accéder au terminal d'améliorations)
## - Voyant lumineux dynamique (ambre -> flash bleu cobalt/ambre + minerais animés + bip procédural)
## - Point d'ancrage dédié (`CableAnchor`, groupe "cable_anchor") pour les futurs câbles d'automatisation
## - Dalle de recharge énergétique de surface intégrée sur le parvis bétonné.

signal player_entered_zone
signal player_exited_zone
signal recharge_zone_entered
signal recharge_zone_exited
signal delivery_terminal_requested

@onready var interaction_area: Area3D = $InteractionArea
@onready var recharge_area: Area3D = $RechargeArea
@onready var cable_anchor: Node3D = $CableAnchor
@onready var audio_player: AudioStreamPlayer3D = $AudioFeedback

var is_player_in_zone: bool = false
var is_player_in_recharge_zone: bool = false

var _beacon_material: StandardMaterial3D
var _chute_strip_material: StandardMaterial3D
var _pad_ring_material: StandardMaterial3D
var _beacon_light: OmniLight3D
var _pulse_time: float = 0.0
var _delivery_flash_timer: float = 0.0
var _belt_slats: Array[MeshInstance3D] = []
var _sliding_ores: Array[Dictionary] = []
var _ore_chunk_mesh: BoxMesh
var _ore_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	add_to_group("delivery_chute")
	cable_anchor.add_to_group("cable_anchor")

	_build_procedural_chute()
	_setup_audio_generator()

	interaction_area.body_entered.connect(_on_body_entered)
	interaction_area.body_exited.connect(_on_body_exited)
	recharge_area.body_entered.connect(_on_recharge_entered)
	recharge_area.body_exited.connect(_on_recharge_exited)


func get_cable_anchor_world_position() -> Vector3:
	return cable_anchor.global_position


func get_hopper_intake_pos() -> Vector3:
	# Bouche avant de la trémie blindée : les tapis roulants viennent s'y clipser automatiquement
	return to_global(Vector3(0.0, 0.62, 2.55))


func get_hopper_intake_forward() -> Vector3:
	# Flux entrant vers le fond de la trémie (-Z local)
	return (-global_transform.basis.z).normalized()


func interact() -> void:
	_play_industrial_chime(false)
	delivery_terminal_requested.emit()


func trigger_delivery_fx(earned_amount: int) -> void:
	# Retour visuel + sonore lors de l'envoi/vente des minerais hors de l'enclos
	_delivery_flash_timer = 2.4
	_play_industrial_chime(true)
	var chunk_count: int = clampi(4 + int(floor(float(earned_amount) / 65.0)), 4, 14)
	_spawn_sliding_ores(chunk_count)


func _process(delta: float) -> void:
	_pulse_time += delta

	# Animation continue du convoyeur incliné (accélère lors d'une livraison)
	var belt_speed: float = 2.4 if _delivery_flash_timer > 0.0 else 0.55
	var slat_count: int = _belt_slats.size()
	for i: int in range(slat_count):
		var slat: MeshInstance3D = _belt_slats[i]
		var phase: float = fposmod(float(i) / float(slat_count) + _pulse_time * belt_speed * 0.28, 1.0)
		# Descend de la bouche avant (+2.3 m) vers le fond du tunnel (-2.4 m)
		var local_z: float = lerpf(2.35, -2.35, phase)
		var local_y: float = lerpf(1.42, 0.52, phase)
		slat.position = Vector3(0.0, local_y, local_z)

	# Lueur du voyant + rampe lumineuse de la trémie (ambre au repos -> bleu cobalt électrique à la vente)
	if _delivery_flash_timer > 0.0:
		_delivery_flash_timer = maxf(0.0, _delivery_flash_timer - delta)
		var flash: float = 0.5 + 0.5 * sin(_pulse_time * 18.0)
		var col: Color = Color(0.20, 0.72, 1.0).lerp(Color(0.98, 0.68, 0.14), flash * 0.45)
		_beacon_material.albedo_color = col
		_beacon_material.emission = col
		_beacon_material.emission_energy_multiplier = 4.5 + flash * 2.0
		_chute_strip_material.albedo_color = Color(0.26, 0.80, 1.0)
		_chute_strip_material.emission = Color(0.18, 0.72, 1.0)
		_chute_strip_material.emission_energy_multiplier = 4.2 + flash * 1.6
		_beacon_light.light_color = col
		_beacon_light.light_energy = 3.2 + flash * 1.4
	else:
		var idle_pulse: float = 0.5 + 0.5 * sin(_pulse_time * 2.4)
		var amber: Color = Color(0.96, 0.62, 0.06)
		_beacon_material.albedo_color = amber
		_beacon_material.emission = amber
		_beacon_material.emission_energy_multiplier = 1.8 + idle_pulse * 0.75
		var cobalt: Color = Color(0.18, 0.64, 1.0)
		_chute_strip_material.albedo_color = cobalt
		_chute_strip_material.emission = cobalt
		_chute_strip_material.emission_energy_multiplier = 1.6 + idle_pulse * 0.6
		_beacon_light.light_color = Color(1.0, 0.78, 0.38)
		_beacon_light.light_energy = 1.6 + idle_pulse * 0.35

	# Anneau de la dalle de recharge énergétique
	if _pad_ring_material != null:
		var pad_speed: float = 6.0 if is_player_in_recharge_zone else 2.2
		var pad_base: float = 2.6 if is_player_in_recharge_zone else 1.5
		_pad_ring_material.emission_energy_multiplier = pad_base + sin(_pulse_time * pad_speed) * 0.5

	_update_sliding_ores(delta)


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


func _build_procedural_chute() -> void:
	var mat_steel_dark: StandardMaterial3D = _make_mat(Color(0.11, 0.125, 0.15), 0.44, 0.78)
	var mat_steel_mid: StandardMaterial3D = _make_mat(Color(0.24, 0.27, 0.32), 0.38, 0.80)
	var mat_concrete: StandardMaterial3D = _make_mat(Color(0.18, 0.19, 0.22), 0.88, 0.06)
	var mat_rubber: StandardMaterial3D = _make_mat(Color(0.08, 0.085, 0.095), 0.92, 0.05)
	var mat_shaft_void: StandardMaterial3D = _make_mat(Color(0.025, 0.03, 0.04), 0.96, 0.0)
	var mat_copper: StandardMaterial3D = _make_mat(Color(0.76, 0.46, 0.22), 0.36, 0.72)

	var mat_hazard: ShaderMaterial = ShaderMaterial.new()
	mat_hazard.shader = load("res://shaders/hazard_stripe_3d.gdshader") as Shader

	_beacon_material = StandardMaterial3D.new()
	_beacon_material.albedo_color = Color(0.96, 0.62, 0.06)
	_beacon_material.emission_enabled = true
	_beacon_material.emission = Color(0.96, 0.62, 0.06)
	_beacon_material.emission_energy_multiplier = 2.2
	_beacon_material.roughness = 0.22

	_chute_strip_material = StandardMaterial3D.new()
	_chute_strip_material.albedo_color = Color(0.20, 0.68, 1.0)
	_chute_strip_material.emission_enabled = true
	_chute_strip_material.emission = Color(0.18, 0.64, 1.0)
	_chute_strip_material.emission_energy_multiplier = 2.0
	_chute_strip_material.roughness = 0.2

	_pad_ring_material = StandardMaterial3D.new()
	_pad_ring_material.albedo_color = Color(0.18, 0.80, 1.0)
	_pad_ring_material.emission_enabled = true
	_pad_ring_material.emission = Color(0.14, 0.74, 1.0)
	_pad_ring_material.emission_energy_multiplier = 1.8

	var structure: StaticBody3D = StaticBody3D.new()
	structure.name = "ChuteStructure"
	structure.collision_layer = 2
	structure.collision_mask = 0
	add_child(structure)

	# 1. Parvis bétonné renforcé devant la trémie (affleurant au sol)
	_add_box(structure, Vector3(13.0, 0.40, 8.6), Vector3(0.5, -0.14, 4.0), mat_concrete, true)

	# 2. Cadre blindé massif encastré dans l'ouverture du mur Nord (z = 0 face interne du mur)
	_add_box(structure, Vector3(0.95, 5.8, 2.8), Vector3(-3.95, 2.9, -0.2), mat_steel_dark, true) # Montant gauche
	_add_box(structure, Vector3(0.95, 5.8, 2.8), Vector3(3.95, 2.9, -0.2), mat_steel_dark, true)  # Montant droit
	_add_box(structure, Vector3(8.85, 0.95, 3.0), Vector3(0.0, 5.45, -0.1), mat_steel_dark, true) # Linteau blindé
	# Bande de chantier diagonale sur le linteau supérieur + les deux montants
	_add_box(structure, Vector3(7.2, 0.42, 0.14), Vector3(0.0, 5.05, 1.38), mat_hazard, false)
	_add_box(structure, Vector3(0.50, 1.05, 0.14), Vector3(-3.95, 0.55, 1.24), mat_hazard, false)
	_add_box(structure, Vector3(0.50, 1.05, 0.14), Vector3(3.95, 0.55, 1.24), mat_hazard, false)

	# 3. Fond du tunnel blindé d'évacuation vers l'extérieur (-Z)
	_add_box(structure, Vector3(7.0, 4.9, 0.4), Vector3(0.0, 2.55, -3.4), mat_shaft_void, true)
	_add_box(structure, Vector3(0.35, 4.9, 3.6), Vector3(-3.35, 2.55, -1.7), mat_steel_dark, true)
	_add_box(structure, Vector3(0.35, 4.9, 3.6), Vector3(3.35, 2.55, -1.7), mat_steel_dark, true)
	_add_box(structure, Vector3(7.0, 0.35, 3.6), Vector3(0.0, 4.95, -1.7), mat_steel_dark, false)

	# 4. Barreaux d'acier verticaux espacés barrant l'accès au sas (les minerais passent dessous)
	for i: int in range(7):
		var bx: float = lerpf(-2.7, 2.7, float(i) / 6.0)
		var bar: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.085
		cyl.bottom_radius = 0.085
		cyl.height = 3.15
		cyl.radial_segments = 8
		bar.mesh = cyl
		bar.material_override = mat_steel_mid
		bar.position = Vector3(bx, 3.45, 0.65)
		structure.add_child(bar)
	# Traverse horizontale des barreaux + collision barrant le tunnel
	_add_box(structure, Vector3(6.8, 0.18, 0.20), Vector3(0.0, 2.05, 0.65), mat_steel_dark, false)
	_add_box(structure, Vector3(6.8, 0.18, 0.20), Vector3(0.0, 3.55, 0.65), mat_steel_dark, false)
	_add_box_col_only(structure, Vector3(6.8, 4.8, 0.8), Vector3(0.0, 2.4, 0.65))

	# 5. Trémie blindée & convoyeur incliné vers l'extérieur
	# Flancs latéraux de la trémie saillante
	_add_box(structure, Vector3(0.38, 1.55, 3.4), Vector3(-2.35, 0.85, 1.45), mat_steel_dark, true)
	_add_box(structure, Vector3(0.38, 1.55, 3.4), Vector3(2.35, 0.85, 1.45), mat_steel_dark, true)
	# Rebord avant évasé (lèvre de versement des minerais)
	_add_box(structure, Vector3(5.08, 1.05, 0.42), Vector3(0.0, 0.56, 3.05), mat_steel_mid, true)
	_add_box(structure, Vector3(4.9, 0.16, 0.22), Vector3(0.0, 1.12, 3.15), mat_hazard, false)

	# Bande transporteuse inclinée descendant vers le tunnel (-Z)
	var belt_bed: MeshInstance3D = MeshInstance3D.new()
	var bed_box: BoxMesh = BoxMesh.new()
	bed_box.size = Vector3(4.3, 0.24, 5.2)
	belt_bed.mesh = bed_box
	belt_bed.material_override = mat_rubber
	belt_bed.position = Vector3(0.0, 0.92, 0.0)
	belt_bed.rotation_degrees = Vector3(11.0, 0.0, 0.0)
	structure.add_child(belt_bed)

	# Traverses animées du tapis convoyeur
	var slat_mesh: BoxMesh = BoxMesh.new()
	slat_mesh.size = Vector3(4.05, 0.07, 0.16)
	for i: int in range(8):
		var slat: MeshInstance3D = MeshInstance3D.new()
		slat.mesh = slat_mesh
		slat.material_override = mat_steel_mid
		slat.rotation_degrees = Vector3(11.0, 0.0, 0.0)
		slat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(slat)
		_belt_slats.append(slat)

	# Rampes lumineuses bleu cobalt guidant les minerais dans la trémie
	for sx: float in [-2.12, 2.12]:
		var strip: MeshInstance3D = MeshInstance3D.new()
		var sbox: BoxMesh = BoxMesh.new()
		sbox.size = Vector3(0.10, 0.12, 4.6)
		strip.mesh = sbox
		strip.material_override = _chute_strip_material
		strip.position = Vector3(sx, 1.15, 0.25)
		strip.rotation_degrees = Vector3(11.0, 0.0, 0.0)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strip)

	# 6. Enseigne & voyant lumineux supérieur des Geôliers
	_add_box(structure, Vector3(6.4, 0.82, 0.24), Vector3(0.0, 6.28, 1.15), mat_steel_dark, false)
	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "SAS DE LIVRAISON — GEÔLIERS"
	sign_lbl.font_size = 54
	sign_lbl.outline_size = 10
	sign_lbl.modulate = Color(0.98, 0.80, 0.36)
	sign_lbl.position = Vector3(0.0, 6.28, 1.30)
	add_child(sign_lbl)

	# Voyant lumineux central au-dessus de la trémie
	_add_box(structure, Vector3(0.75, 0.28, 0.75), Vector3(0.0, 5.75, 1.48), mat_steel_mid, false)
	var beacon_inst: MeshInstance3D = MeshInstance3D.new()
	var bcyl: CylinderMesh = CylinderMesh.new()
	bcyl.top_radius = 0.24
	bcyl.bottom_radius = 0.28
	bcyl.height = 0.38
	bcyl.radial_segments = 12
	beacon_inst.mesh = bcyl
	beacon_inst.material_override = _beacon_material
	beacon_inst.position = Vector3(0.0, 5.42, 1.48)
	beacon_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beacon_inst)

	_beacon_light = OmniLight3D.new()
	_beacon_light.light_color = Color(1.0, 0.78, 0.38)
	_beacon_light.light_energy = 1.8
	_beacon_light.omni_range = 12.0
	_beacon_light.position = Vector3(0.0, 4.9, 2.2)
	add_child(_beacon_light)

	# 7. Boîtier d'interphone des Geôliers (à droite de la trémie)
	var intercom_x: float = 3.85
	var intercom_z: float = 2.45
	_add_box(structure, Vector3(0.32, 1.35, 0.32), Vector3(intercom_x, 0.68, intercom_z), mat_steel_dark, true)
	_add_box(structure, Vector3(0.66, 0.84, 0.42), Vector3(intercom_x, 1.56, intercom_z), mat_steel_mid, true)
	# Grille micro/haut-parleur cuivre + écran/bouton lumineux
	_add_box(structure, Vector3(0.46, 0.26, 0.06), Vector3(intercom_x, 1.72, intercom_z + 0.22), mat_copper, false)
	_add_box(structure, Vector3(0.26, 0.14, 0.06), Vector3(intercom_x, 1.38, intercom_z + 0.22), _beacon_material, false)
	var intercom_lbl: Label3D = Label3D.new()
	intercom_lbl.text = "INTERPHONE [E]"
	intercom_lbl.font_size = 30
	intercom_lbl.outline_size = 6
	intercom_lbl.modulate = Color(0.98, 0.84, 0.45)
	intercom_lbl.position = Vector3(intercom_x, 2.25, intercom_z)
	intercom_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(intercom_lbl)

	# 8. Borne d'ancrage des futurs câbles d'automatisation (à gauche de la trémie, sur CableAnchor)
	var port_x: float = -3.75
	var port_z: float = 1.45
	_add_box(structure, Vector3(0.68, 2.55, 0.68), Vector3(port_x, 1.28, port_z), mat_steel_dark, true)
	_add_box(structure, Vector3(0.84, 0.18, 0.84), Vector3(port_x, 2.52, port_z), mat_copper, false)
	# Conduit cuivré reliant la borne directement dans la trémie
	_add_box(structure, Vector3(1.4, 0.22, 0.22), Vector3(port_x + 0.85, 1.85, port_z - 0.15), mat_copper, false)
	# Anneau connecteur bleu cobalt sur le point exact CableAnchor
	var socket_ring: MeshInstance3D = MeshInstance3D.new()
	var storus: TorusMesh = TorusMesh.new()
	storus.inner_radius = 0.16
	storus.outer_radius = 0.26
	socket_ring.mesh = storus
	socket_ring.material_override = _chute_strip_material
	socket_ring.position = cable_anchor.position
	socket_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	socket_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(socket_ring)

	var port_lbl: Label3D = Label3D.new()
	port_lbl.text = "ANCRAGE CÂBLES"
	port_lbl.font_size = 26
	port_lbl.outline_size = 6
	port_lbl.modulate = Color(0.45, 0.86, 1.0)
	port_lbl.position = Vector3(port_x, 2.95, port_z)
	port_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(port_lbl)

	# 9. Borne / dalle de recharge énergétique sur le parvis (droite)
	var pad_pos: Vector3 = Vector3(5.4, 0.06, 5.2)
	var pad_base: MeshInstance3D = MeshInstance3D.new()
	var pad_cyl: CylinderMesh = CylinderMesh.new()
	pad_cyl.top_radius = 1.25
	pad_cyl.bottom_radius = 1.38
	pad_cyl.height = 0.14
	pad_base.mesh = pad_cyl
	pad_base.material_override = mat_steel_dark
	pad_base.position = pad_pos
	add_child(pad_base)

	var pad_ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.92
	ring_mesh.outer_radius = 1.12
	pad_ring.mesh = ring_mesh
	pad_ring.material_override = _pad_ring_material
	pad_ring.position = pad_pos + Vector3(0.0, 0.08, 0.0)
	pad_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad_ring)

	var pad_label: Label3D = Label3D.new()
	pad_label.text = "RECHARGE"
	pad_label.font_size = 28
	pad_label.outline_size = 6
	pad_label.modulate = Color(0.45, 0.92, 1.0)
	pad_label.position = pad_pos + Vector3(0.0, 0.78, 0.0)
	pad_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(pad_label)

	# Ressources partagées pour les minerais animés évacués lors de la vente
	_ore_chunk_mesh = BoxMesh.new()
	_ore_chunk_mesh.size = Vector3(0.24, 0.20, 0.24)
	for ore_type: int in OreData.ALL_TYPES:
		var spec: Dictionary = OreData.get_spec(ore_type)
		var om: StandardMaterial3D = StandardMaterial3D.new()
		om.albedo_color = spec["color"] as Color
		om.metallic = float(spec["metallic"])
		om.roughness = float(spec["roughness"])
		if float(spec["emission_energy"]) > 0.0:
			om.emission_enabled = true
			om.emission = spec["emission"] as Color
			om.emission_energy_multiplier = 2.0
		_ore_materials.append(om)


func _spawn_sliding_ores(count: int) -> void:
	if _ore_materials.is_empty():
		return
	for i: int in range(count):
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = _ore_chunk_mesh
		inst.material_override = _ore_materials[randi() % _ore_materials.size()]
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.scale = Vector3.ONE * randf_range(0.75, 1.35)
		add_child(inst)
		var lane_x: float = randf_range(-1.55, 1.55)
		var delay: float = float(i) * 0.09
		inst.visible = false
		_sliding_ores.append({
			"node": inst,
			"lane_x": lane_x,
			"time": -delay,
			"duration": randf_range(0.85, 1.15),
			"spin": Vector3(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)),
		})


func _update_sliding_ores(delta: float) -> void:
	if _sliding_ores.is_empty():
		return
	var idx: int = _sliding_ores.size() - 1
	while idx >= 0:
		var item: Dictionary = _sliding_ores[idx]
		var node: MeshInstance3D = item["node"] as MeshInstance3D
		if not is_instance_valid(node):
			_sliding_ores.remove_at(idx)
			idx -= 1
			continue
		var t: float = float(item["time"]) + delta
		item["time"] = t
		var dur: float = float(item["duration"])
		if t < 0.0:
			idx -= 1
			continue
		if t >= dur:
			node.queue_free()
			_sliding_ores.remove_at(idx)
			idx -= 1
			continue
		node.visible = true
		var ratio: float = clampf(t / dur, 0.0, 1.0)
		var lx: float = float(item["lane_x"])
		var lz: float = lerpf(2.55, -2.65, ratio)
		var ly: float = lerpf(1.62, 0.58, ratio) + sin(ratio * PI) * 0.14
		node.position = Vector3(lx, ly, lz)
		var spin: Vector3 = item["spin"] as Vector3
		node.rotation += spin * delta
		idx -= 1


func _setup_audio_generator() -> void:
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.45
	audio_player.stream = gen


func _play_industrial_chime(is_sale: bool) -> void:
	if audio_player == null or audio_player.stream == null:
		return
	audio_player.play()
	var pb: AudioStreamGeneratorPlayback = audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var sample_rate: float = 22050.0
	var duration: float = 0.34 if is_sale else 0.14
	var total_frames: int = mini(pb.get_frames_available(), int(sample_rate * duration))
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	for i: int in range(total_frames):
		var frac: float = float(i) / maxf(1.0, float(total_frames))
		var freq: float = (520.0 if frac < 0.42 else 780.0) if is_sale else 440.0
		var sub_freq: float = 130.0 if is_sale else 220.0
		var env: float = sin(frac * PI) * (1.0 - frac * 0.35)
		phase_a += (freq / sample_rate) * TAU
		phase_b += (sub_freq / sample_rate) * TAU
		var s: float = (sin(phase_a) * 0.24 + sin(phase_b) * 0.12) * env
		pb.push_frame(Vector2(s, s))


func _make_mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _add_box(parent: StaticBody3D, sz: Vector3, pos: Vector3, mat: Material, with_collision: bool) -> void:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = sz
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if with_collision:
		_add_box_col_only(parent, sz, pos)


func _add_box_col_only(parent: StaticBody3D, sz: Vector3, pos: Vector3) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	col.position = pos
	parent.add_child(col)
