class_name ToolViewModel
extends Node3D

## Affichage 3D en vue FPS des 4 paliers d'outils et de leurs 3 niveaux d'évolution
## (Fer / Titane / Cobalt) chargés dynamiquement depuis les .glb Blender :
## 1. Pelle -> 2. Pioche -> 3. Marteau-piqueur -> 4. Foreuse laser (+ faisceau).

var _current_tier: int = 0
var _current_level: int = 0
var _active_weapon_id: String = ""
var _active_weapon_type: int = -1
var _model_root: Node3D
var _chisel_node: Node3D
var _chisel_base_pos: Vector3 = Vector3.ZERO
var _chisel_uses_z_axis: bool = true
var _spinner_node: Node3D
var _spinner_uses_z_axis: bool = true
var _muzzle_node: Node3D
var _weapon_muzzle: Node3D

var _beam_pivot: Node3D
var _beam_core: MeshInstance3D
var _beam_material: StandardMaterial3D
var _beam_impact_light: OmniLight3D

var _rest_pos: Vector3 = Vector3(0.36, -0.30, -0.52)
var _rest_rot: Vector3 = Vector3(-0.14, 0.22, 0.08)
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
	EventBus.weapon_state_changed.connect(_on_weapon_state_changed)
	_sync_active_visual()


func _on_equipment_changed() -> void:
	_sync_active_visual()


func _on_weapon_state_changed(_weapon_data: WeaponData, _is_drawn: bool) -> void:
	_sync_active_visual()


func _sync_active_visual() -> void:
	var active_weapon: WeaponData = GameState.get_active_weapon_data()
	if active_weapon != null:
		if _active_weapon_id != active_weapon.weapon_id:
			rebuild_for_weapon(active_weapon)
		return
	var target_tier: int = GameState.equipped_tool_tier
	var target_level: int = maxi(1, GameState.get_tool_level(target_tier))
	if not _active_weapon_id.is_empty() or target_tier != _current_tier or target_level != _current_level:
		rebuild_for_tool(target_tier, target_level)


func get_weapon_muzzle_position() -> Vector3:
	if is_instance_valid(_weapon_muzzle):
		return _weapon_muzzle.global_position
	return global_position + (-global_transform.basis.z * 0.45)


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

	# Animations spécifiques aux armes ou aux paliers d'outils
	if not _active_weapon_id.is_empty():
		if _is_swinging:
			var w_speed: float = 18.0 if _active_weapon_type == WeaponData.WeaponType.RANGED else (16.0 if _active_weapon_id == "knife" else 11.2)
			_swing_time += delta * w_speed
			if _swing_time >= PI:
				_is_swinging = false
			else:
				var sw: float = sin(_swing_time)
				if _active_weapon_type == WeaponData.WeaponType.RANGED:
					# Recul net de tir au pistolet
					target_pos.z += sw * 0.085
					target_pos.y += sw * 0.025
					target_rot.x += sw * 0.28
				elif _active_weapon_id == "knife":
					# Estoc rapide au couteau
					target_pos.z -= sw * 0.20
					target_pos.x -= sw * 0.06
					target_rot.x -= sw * 0.35
				else:
					# Taille ample à l'épée
					target_pos.z -= sw * 0.16
					target_pos.x -= sw * 0.18
					target_pos.y -= sw * 0.08
					target_rot.x -= sw * 0.65
					target_rot.y += sw * 0.52
					target_rot.z += sw * 0.42
	elif _current_tier == 1 or _current_tier == 2:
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
				var stroke: float = 0.020 + sin(_vibration_time) * 0.036
				if _chisel_uses_z_axis:
					_chisel_node.position.z = _chisel_base_pos.z - stroke
				else:
					_chisel_node.position.y = _chisel_base_pos.y - stroke
		elif is_instance_valid(_chisel_node):
			var blend_chisel: float = clampf(delta * 15.0, 0.0, 1.0)
			if _chisel_uses_z_axis:
				_chisel_node.position.z = lerpf(_chisel_node.position.z, _chisel_base_pos.z, blend_chisel)
			else:
				_chisel_node.position.y = lerpf(_chisel_node.position.y, _chisel_base_pos.y, blend_chisel)
	elif _current_tier == 4:
		# Foreuse laser : rotation du rotor gyroscopique + recul léger + faisceau laser actif
		var target_spin: float = 14.0 if is_mining else 1.8
		_spin_speed = lerpf(_spin_speed, target_spin, clampf(delta * 7.0, 0.0, 1.0))
		if is_instance_valid(_spinner_node):
			if _spinner_uses_z_axis:
				_spinner_node.rotate_z(_spin_speed * delta)
			else:
				_spinner_node.rotate_y(_spin_speed * delta)
		if is_mining:
			_vibration_time += delta * 36.0
			target_pos.z += 0.032 + sin(_vibration_time) * 0.005
			target_pos.y += cos(_vibration_time * 1.4) * 0.004

	position = position.lerp(target_pos, clampf(delta * 20.0, 0.0, 1.0))
	rotation = rotation.lerp(target_rot, clampf(delta * 20.0, 0.0, 1.0))

	# Gestion du faisceau laser (Palier 4 uniquement, hors arme)
	var show_beam: bool = (_active_weapon_id.is_empty() and _current_tier == 4 and is_mining and has_hit and is_instance_valid(_muzzle_node))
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
	rebuild_for_tool(tier, maxi(1, GameState.get_tool_level(tier)))


func rebuild_for_tool(tier: int, level: int) -> void:
	_active_weapon_id = ""
	_active_weapon_type = -1
	_weapon_muzzle = null
	_current_tier = clampi(tier, 1, ToolTierData.MAX_TIER)
	_current_level = clampi(level, 1, ToolTierData.MAX_TOOL_LEVEL)
	_chisel_node = null
	_chisel_base_pos = Vector3.ZERO
	_chisel_uses_z_axis = true
	_spinner_node = null
	_spinner_uses_z_axis = true
	_muzzle_node = null
	_beam_pivot.visible = false
	_beam_impact_light.visible = false

	for child: Node in _model_root.get_children():
		_model_root.remove_child(child)
		child.queue_free()

	match _current_tier:
		1:
			_rest_pos = Vector3(0.36, -0.30, -0.52)
			_rest_rot = Vector3(-0.14, 0.22, 0.08)
			_build_shovel(_current_level)
		2:
			_rest_pos = Vector3(0.38, -0.32, -0.54)
			_rest_rot = Vector3(-0.14, 0.20, 0.06)
			_build_pickaxe(_current_level)
		3:
			_rest_pos = Vector3(0.34, -0.34, -0.52)
			_rest_rot = Vector3(-0.06, 0.14, 0.04)
			_build_jackhammer(_current_level)
		_:
			_rest_pos = Vector3(0.35, -0.30, -0.54)
			_rest_rot = Vector3(-0.04, 0.10, 0.0)
			_build_laser_drill(_current_level)
			_apply_laser_beam_style(_current_level)


func _build_shovel(level: int) -> void:
	var shovel_holder: Node3D = Node3D.new()
	shovel_holder.name = "ShovelHolder"
	_model_root.add_child(shovel_holder)

	var parts: Dictionary = ToolModelLoader.instantiate_tool(shovel_holder, 1, level, true)
	var is_glb: bool = bool(parts["is_glb"])
	var root: Node3D = parts["root"] as Node3D
	if is_glb:
		# Modèle Blender (.glb) : poignée à (0,0,0), lame vers -Z, creux vers +Y.
		shovel_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(22.0))
		shovel_holder.position = Vector3(0.0, 0.0, 0.08)
		shovel_holder.scale = Vector3.ONE * 0.72
	else:
		shovel_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(122.0)) * Basis(Vector3.UP, PI)
		shovel_holder.scale = Vector3.ONE * 0.72
		root.position = Vector3(0.0, -0.56, 0.0)


func _build_pickaxe(level: int) -> void:
	var pickaxe_holder: Node3D = Node3D.new()
	pickaxe_holder.name = "PickaxeHolder"
	_model_root.add_child(pickaxe_holder)

	var parts: Dictionary = ToolModelLoader.instantiate_tool(pickaxe_holder, 2, level, true)
	var is_glb: bool = bool(parts["is_glb"])
	var root: Node3D = parts["root"] as Node3D
	if is_glb:
		# Modèle Blender (.glb) : poignée à (0,0,0), manche +Y, pointe effilée vers -Z.
		pickaxe_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-12.0))
		pickaxe_holder.position = Vector3(0.0, -0.04, 0.0)
		pickaxe_holder.scale = Vector3.ONE * 0.78
	else:
		pickaxe_holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-14.0)) * Basis(Vector3.UP, PI * 0.5)
		pickaxe_holder.scale = Vector3.ONE * 0.78
		root.position = Vector3(0.0, -0.46, 0.0)


func _build_jackhammer(level: int) -> void:
	var jh_holder: Node3D = Node3D.new()
	jh_holder.name = "JackhammerHolder"
	_model_root.add_child(jh_holder)

	var parts: Dictionary = ToolModelLoader.instantiate_tool(jh_holder, 3, level, true)
	var is_glb: bool = bool(parts["is_glb"])
	var root: Node3D = parts["root"] as Node3D
	_chisel_node = parts["chisel"] as Node3D
	_chisel_uses_z_axis = is_glb
	if is_instance_valid(_chisel_node):
		_chisel_base_pos = _chisel_node.position

	if is_glb:
		# Modèle Blender (.glb) : poignées en T à (0,0,0), burin vers -Z, dessus vers +Y.
		jh_holder.basis = Basis.IDENTITY
		jh_holder.position = Vector3(0.0, 0.0, 0.16)
		jh_holder.scale = Vector3.ONE * 0.78
	else:
		jh_holder.basis = Basis(Vector3.RIGHT, PI * 0.5)
		jh_holder.scale = Vector3.ONE * 0.78
		root.position = Vector3(0.0, -0.58, 0.0)


func _build_laser_drill(level: int) -> void:
	var drill_holder: Node3D = Node3D.new()
	drill_holder.name = "DrillArmHolder"
	_model_root.add_child(drill_holder)

	var parts: Dictionary = ToolModelLoader.instantiate_tool(drill_holder, 4, level, true)
	var is_glb: bool = bool(parts["is_glb"])
	var root: Node3D = parts["root"] as Node3D
	_spinner_node = parts["spinner"] as Node3D
	_spinner_uses_z_axis = is_glb
	_muzzle_node = parts["muzzle"] as Node3D

	if is_glb:
		# Modèle Blender (.glb) : manchette à (0,0,0), canon/buse vers -Z, réacteur sur +Y.
		drill_holder.basis = Basis.IDENTITY
		drill_holder.position = Vector3(0.0, 0.0, 0.14)
		drill_holder.scale = Vector3.ONE * 0.78
	else:
		drill_holder.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI)
		drill_holder.scale = Vector3.ONE * 0.78
		root.position = Vector3(0.0, -0.56, 0.0)


func _apply_laser_beam_style(level: int) -> void:
	if _beam_material == null or not is_instance_valid(_beam_impact_light):
		return
	match level:
		1:
			_beam_material.albedo_color = Color(1.0, 0.88, 0.55)
			_beam_material.emission = Color(0.96, 0.62, 0.06)
			_beam_material.emission_energy_multiplier = 4.2
			_beam_impact_light.light_color = Color(0.98, 0.70, 0.22)
		2:
			_beam_material.albedo_color = Color(1.0, 0.94, 0.68)
			_beam_material.emission = Color(1.0, 0.74, 0.14)
			_beam_material.emission_energy_multiplier = 4.8
			_beam_impact_light.light_color = Color(1.0, 0.78, 0.26)
		_:
			_beam_material.albedo_color = Color(0.52, 0.92, 1.0)
			_beam_material.emission = Color(0.18, 0.74, 1.0)
			_beam_material.emission_energy_multiplier = 5.4
			_beam_impact_light.light_color = Color(0.28, 0.80, 1.0)


func _setup_laser_beam() -> void:
	_beam_pivot = Node3D.new()
	_beam_pivot.name = "LaserBeamPivot"
	_beam_pivot.top_level = true
	_beam_pivot.visible = false
	add_child(_beam_pivot)

	_beam_material = _make_emissive(Color(0.52, 0.92, 1.0), Color(0.18, 0.74, 1.0), 5.4)
	_beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_beam_core = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.026
	cyl.height = 1.0
	cyl.radial_segments = 8
	_beam_core.mesh = cyl
	_beam_core.material_override = _beam_material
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


# ==============================================================================
# VISUELS DES ARMES (.glb Blender DA de base + repli VisualPlaceholder)
# ==============================================================================

func rebuild_for_weapon(weapon: WeaponData) -> void:
	_active_weapon_id = weapon.weapon_id
	_active_weapon_type = int(weapon.weapon_type)
	_chisel_node = null
	_spinner_node = null
	_muzzle_node = null
	_weapon_muzzle = null
	_beam_pivot.visible = false
	_beam_impact_light.visible = false

	for child: Node in _model_root.get_children():
		_model_root.remove_child(child)
		child.queue_free()

	var weapon_holder: Node3D = Node3D.new()
	weapon_holder.name = "WeaponHolder"
	_model_root.add_child(weapon_holder)

	var parts: Dictionary = ToolModelLoader.instantiate_weapon(weapon_holder, weapon, true)
	if bool(parts["is_glb"]):
		_weapon_muzzle = parts["muzzle"] as Node3D
		match weapon.weapon_id:
			"knife":
				# Couteau .glb : poignée à (0,0,0), lame vers -Z, dos vers +Y.
				_rest_pos = Vector3(0.30, -0.25, -0.46)
				_rest_rot = Vector3(-0.08, 0.22, 0.08)
				weapon_holder.scale = Vector3.ONE * 1.10
			"sword":
				# Épée .glb : poignée à (0,0,0), lame vers +Y, tranchant avant vers -Z.
				_rest_pos = Vector3(0.36, -0.34, -0.52)
				_rest_rot = Vector3(-0.16, 0.22, 0.08)
				weapon_holder.scale = Vector3.ONE * 0.88
			_:
				# Pistolet .glb : crosse à (0,0,0), canon vers -Z, nœud Muzzle intégré.
				_rest_pos = Vector3(0.27, -0.24, -0.45)
				_rest_rot = Vector3(0.0, 0.06, 0.0)
				weapon_holder.scale = Vector3.ONE * 1.15
		return

	weapon_holder.queue_free()
	var placeholder: Node3D = Node3D.new()
	placeholder.name = "VisualPlaceholder"
	_model_root.add_child(placeholder)

	var mat_slate: StandardMaterial3D = StandardMaterial3D.new()
	mat_slate.albedo_color = Color(0.118, 0.125, 0.141) # #1E2024
	mat_slate.metallic = 0.45
	mat_slate.roughness = 0.48

	var mat_steel: StandardMaterial3D = StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.76, 0.80, 0.86)
	mat_steel.metallic = 0.90
	mat_steel.roughness = 0.24

	var mat_accent: StandardMaterial3D = StandardMaterial3D.new()
	mat_accent.albedo_color = weapon.accent_color
	mat_accent.metallic = 0.25
	mat_accent.roughness = 0.36

	match weapon.weapon_id:
		"knife":
			_rest_pos = Vector3(0.32, -0.28, -0.46)
			_rest_rot = Vector3(-0.08, 0.18, 0.06)
			_add_placeholder_box(placeholder, Vector3(0.032, 0.042, 0.14), Vector3(0.0, 0.0, 0.05), mat_slate)
			_add_placeholder_box(placeholder, Vector3(0.075, 0.055, 0.022), Vector3(0.0, 0.0, -0.025), mat_accent)
			_add_placeholder_box(placeholder, Vector3(0.016, 0.046, 0.24), Vector3(0.0, 0.004, -0.155), mat_steel)
			_add_placeholder_box(placeholder, Vector3(0.012, 0.026, 0.07), Vector3(0.0, 0.008, -0.295), mat_steel)
		"sword":
			_rest_pos = Vector3(0.36, -0.32, -0.50)
			_rest_rot = Vector3(0.16, 0.20, 0.08)
			_add_placeholder_box(placeholder, Vector3(0.036, 0.18, 0.036), Vector3(0.0, -0.04, 0.0), mat_slate)
			_add_placeholder_box(placeholder, Vector3(0.052, 0.042, 0.052), Vector3(0.0, -0.14, 0.0), mat_accent)
			_add_placeholder_box(placeholder, Vector3(0.19, 0.036, 0.048), Vector3(0.0, 0.06, 0.0), mat_accent)
			_add_placeholder_box(placeholder, Vector3(0.022, 0.68, 0.058), Vector3(0.0, 0.42, 0.0), mat_steel)
			_add_placeholder_box(placeholder, Vector3(0.016, 0.12, 0.032), Vector3(0.0, 0.80, 0.0), mat_steel)
		_:
			# Pistolet placeholder orienté vers -Z avec marqueur WeaponMuzzle
			_rest_pos = Vector3(0.30, -0.25, -0.48)
			_rest_rot = Vector3(0.0, 0.06, 0.0)
			_add_placeholder_box(placeholder, Vector3(0.044, 0.135, 0.064), Vector3(0.0, -0.065, 0.04), mat_slate, Vector3(14.0, 0.0, 0.0))
			_add_placeholder_box(placeholder, Vector3(0.050, 0.064, 0.26), Vector3(0.0, 0.028, -0.04), mat_slate)
			_add_placeholder_box(placeholder, Vector3(0.054, 0.018, 0.22), Vector3(0.0, 0.055, -0.05), mat_accent)
			_add_placeholder_box(placeholder, Vector3(0.026, 0.026, 0.09), Vector3(0.0, 0.030, -0.20), mat_steel)
			_add_placeholder_box(placeholder, Vector3(0.012, 0.020, 0.018), Vector3(0.0, 0.070, -0.15), mat_accent)
			_weapon_muzzle = Node3D.new()
			_weapon_muzzle.name = "WeaponMuzzle"
			_weapon_muzzle.position = Vector3(0.0, 0.030, -0.25)
			placeholder.add_child(_weapon_muzzle)


func _add_placeholder_box(
	parent: Node3D,
	sz: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = sz
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
