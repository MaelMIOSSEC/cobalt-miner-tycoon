class_name NightMob
extends CharacterBody3D

## Créature hostile nocturne (gameplay uniquement, visuel temporaire VisualPlaceholder) :
## - Machine à états : IDLE / WANDER -> CHASE -> ATTACK.
## - Inflige des dégâts pouvant tuer le joueur ; peut être blessée et tuée
##   avec les outils de minage ou les armes.

enum State {
	IDLE = 0,
	WANDER = 1,
	CHASE = 2,
	ATTACK = 3,
}

const WANDER_SPEED: float = 2.6
const CHASE_SPEED: float = 5.1
const GRAVITY: float = 18.0
const AGGRO_RADIUS: float = 19.0
const DEAGGRO_RADIUS: float = 29.0
const ATTACK_RANGE: float = 2.05
const ATTACK_DAMAGE: float = 15.0
const ATTACK_COOLDOWN: float = 1.05

@onready var health_component: HealthComponent = $HealthComponent
@onready var visual_placeholder: Node3D = $VisualPlaceholder

var state: int = State.IDLE

var _player: Node3D
var _terrain: TerrainManager
var _paused: bool = false
var _wander_target: Vector3 = Vector3.ZERO
var _state_timer: float = 1.4
var _attack_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _anim_time: float = 0.0

var _body_mat: StandardMaterial3D
var _hp_bar_root: Node3D
var _hp_bar_fill: MeshInstance3D


func _ready() -> void:
	add_to_group("mob")
	add_to_group("damageable")
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25

	_build_visual_placeholder()
	health_component.initialize(65.0)
	health_component.health_changed.connect(_on_health_changed)
	health_component.died.connect(_on_died)


func setup(player_ref: Node3D, terrain_ref: TerrainManager) -> void:
	_player = player_ref
	_terrain = terrain_ref
	_pick_new_wander_target()


func set_paused(paused: bool) -> void:
	_paused = paused


func take_damage(amount: float, attacker: Node = null, knockback: Vector3 = Vector3.ZERO) -> bool:
	if health_component.is_dead:
		return false
	var dealt: float = health_component.apply_damage(amount, attacker)
	if dealt <= 0.0:
		return false

	_hit_flash_timer = 0.14
	if _body_mat != null:
		_body_mat.albedo_color = Color(1.0, 0.32, 0.28)
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(1.0, 0.22, 0.18)
		_body_mat.emission_energy_multiplier = 2.0

	velocity.x += knockback.x
	velocity.z += knockback.z
	if is_on_floor():
		velocity.y = maxf(velocity.y, 2.4)

	# Passe immédiatement en poursuite si attaqué à distance
	if state == State.IDLE or state == State.WANDER:
		state = State.CHASE
	return true


func _physics_process(delta: float) -> void:
	if _paused or health_component.is_dead:
		return

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and _body_mat != null:
			_body_mat.albedo_color = Color(0.18, 0.14, 0.24)
			_body_mat.emission_enabled = false

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	_update_state_machine(delta)
	move_and_slide()
	_clamp_inside_enclosure()
	_animate_placeholder(delta)


func _update_state_machine(delta: float) -> void:
	var has_player: bool = is_instance_valid(_player)
	var dist_to_player: float = global_position.distance_to(_player.global_position) if has_player else 999.0
	var player_near_surface: bool = has_player and absf(_player.global_position.y - global_position.y) < 7.5

	match state:
		State.IDLE:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			if player_near_surface and dist_to_player <= AGGRO_RADIUS:
				state = State.CHASE
				return
			_state_timer -= delta
			if _state_timer <= 0.0:
				_pick_new_wander_target()
				state = State.WANDER
				_state_timer = randf_range(3.5, 6.5)

		State.WANDER:
			if player_near_surface and dist_to_player <= AGGRO_RADIUS:
				state = State.CHASE
				return
			_state_timer -= delta
			var to_t: Vector3 = Vector3(_wander_target.x - global_position.x, 0.0, _wander_target.z - global_position.z)
			if to_t.length() < 1.5 or _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = randf_range(1.2, 2.6)
				return
			_steer_towards(to_t.normalized(), WANDER_SPEED, delta)

		State.CHASE:
			if not has_player or dist_to_player > DEAGGRO_RADIUS or not player_near_surface:
				state = State.WANDER
				_pick_new_wander_target()
				_state_timer = 4.0
				return
			if dist_to_player <= ATTACK_RANGE:
				state = State.ATTACK
				return
			var to_p: Vector3 = Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
			if to_p.length_squared() > 0.01:
				_steer_towards(to_p.normalized(), CHASE_SPEED, delta)

		State.ATTACK:
			if not has_player or dist_to_player > ATTACK_RANGE * 1.25:
				state = State.CHASE
				return
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			var face: Vector3 = Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
			if face.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), clampf(delta * 12.0, 0.0, 1.0))
			if _attack_timer <= 0.0:
				_attack_timer = ATTACK_COOLDOWN
				if _player.has_method("apply_damage"):
					_player.call("apply_damage", ATTACK_DAMAGE, self)
				if _player.has_method("add_camera_shake"):
					_player.call("add_camera_shake", 0.24)
				if is_instance_valid(visual_placeholder):
					visual_placeholder.position.z = -0.22


func _steer_towards(dir: Vector3, speed: float, delta: float) -> void:
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(delta * 8.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(delta * 8.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0.0, 1.0))
	if is_on_wall() and is_on_floor():
		velocity.y = 4.8


func _pick_new_wander_target() -> void:
	var lim: float = GameConfig.PLAYABLE_HALF_EXTENT - 5.0
	for _attempt: int in range(8):
		var tx: float = clampf(global_position.x + randf_range(-16.0, 16.0), -lim, lim)
		var tz: float = clampf(global_position.z + randf_range(-16.0, 16.0), -lim, lim)
		var dist_chute: float = Vector2(tx - GameConfig.CHUTE_FORECOURT_CENTER.x, tz - GameConfig.CHUTE_FORECOURT_CENTER.z).length()
		if dist_chute > GameConfig.CHUTE_PROTECTED_RADIUS + 3.0:
			_wander_target = Vector3(tx, global_position.y, tz)
			return
	_wander_target = Vector3(0.0, global_position.y, 0.0)


func _clamp_inside_enclosure() -> void:
	var lim: float = GameConfig.PLAYABLE_HALF_EXTENT - 2.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)
	if _terrain != null:
		var surf_y: float = _terrain.get_surface_height(global_position.x, global_position.z)
		if global_position.y < surf_y - 4.0:
			global_position.y = surf_y + 0.25
			velocity.y = 0.0


func _animate_placeholder(delta: float) -> void:
	if not is_instance_valid(visual_placeholder):
		return
	var horiz: float = Vector2(velocity.x, velocity.z).length()
	_anim_time += delta * (4.0 + horiz * 1.6)
	visual_placeholder.position.y = absf(sin(_anim_time)) * (0.07 if horiz > 0.3 else 0.025)
	visual_placeholder.position.z = lerpf(visual_placeholder.position.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	if is_instance_valid(_hp_bar_root) and _hp_bar_root.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			_hp_bar_root.look_at(cam.global_position, Vector3.UP)


func _on_health_changed(current: float, maximum: float) -> void:
	if not is_instance_valid(_hp_bar_root) or not is_instance_valid(_hp_bar_fill):
		return
	var ratio: float = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	_hp_bar_root.visible = ratio < 0.999 and ratio > 0.0
	_hp_bar_fill.scale.x = maxf(0.02, ratio)
	_hp_bar_fill.position.x = -(1.0 - ratio) * 0.42


func _on_died(killer: Node) -> void:
	EventBus.mob_killed.emit(self, killer)
	queue_free()


func _build_visual_placeholder() -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.18, 0.14, 0.24)
	_body_mat.roughness = 0.72
	_body_mat.metallic = 0.15

	var mat_spine: StandardMaterial3D = StandardMaterial3D.new()
	mat_spine.albedo_color = Color(0.32, 0.12, 0.36)
	mat_spine.roughness = 0.55

	var mat_eyes: StandardMaterial3D = StandardMaterial3D.new()
	mat_eyes.albedo_color = Color(1.0, 0.22, 0.26)
	mat_eyes.emission_enabled = true
	mat_eyes.emission = Color(1.0, 0.12, 0.18)
	mat_eyes.emission_energy_multiplier = 4.6

	# Corps voûté temporaire (primitives légères uniquement)
	var body_cap: CapsuleMesh = CapsuleMesh.new()
	body_cap.radius = 0.34
	body_cap.height = 1.12
	body_cap.radial_segments = 10
	body_cap.rings = 4
	var body_inst: MeshInstance3D = MeshInstance3D.new()
	body_inst.mesh = body_cap
	body_inst.material_override = _body_mat
	body_inst.position = Vector3(0.0, 0.72, 0.0)
	visual_placeholder.add_child(body_inst)

	# Tête + 2 yeux rouges lumineux orientés vers -Z
	var head: BoxMesh = BoxMesh.new()
	head.size = Vector3(0.42, 0.34, 0.42)
	var head_inst: MeshInstance3D = MeshInstance3D.new()
	head_inst.mesh = head
	head_inst.material_override = mat_spine
	head_inst.position = Vector3(0.0, 1.32, -0.10)
	visual_placeholder.add_child(head_inst)

	for side: float in [-1.0, 1.0]:
		var eye: BoxMesh = BoxMesh.new()
		eye.size = Vector3(0.09, 0.06, 0.05)
		var eye_inst: MeshInstance3D = MeshInstance3D.new()
		eye_inst.mesh = eye
		eye_inst.material_override = mat_eyes
		eye_inst.position = Vector3(side * 0.11, 1.34, -0.31)
		visual_placeholder.add_child(eye_inst)

		# Bras griffus simples
		var arm: BoxMesh = BoxMesh.new()
		arm.size = Vector3(0.14, 0.62, 0.16)
		var arm_inst: MeshInstance3D = MeshInstance3D.new()
		arm_inst.mesh = arm
		arm_inst.material_override = _body_mat
		arm_inst.position = Vector3(side * 0.44, 0.88, -0.14)
		arm_inst.rotation_degrees = Vector3(28.0, 0.0, side * 10.0)
		visual_placeholder.add_child(arm_inst)

	# Barre de vie 3D flottante ultra-légère (affichée uniquement une fois blessé)
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 1.85, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg: MeshInstance3D = MeshInstance3D.new()
	var bg_box: BoxMesh = BoxMesh.new()
	bg_box.size = Vector3(0.88, 0.09, 0.02)
	bg.mesh = bg_box
	var bg_mat: StandardMaterial3D = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color(0.08, 0.09, 0.11)
	bg.material_override = bg_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fill_box: BoxMesh = BoxMesh.new()
	fill_box.size = Vector3(0.84, 0.06, 0.03)
	_hp_bar_fill.mesh = fill_box
	var fill_mat: StandardMaterial3D = StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.albedo_color = Color(0.94, 0.24, 0.24)
	_hp_bar_fill.material_override = fill_mat
	_hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(_hp_bar_fill)
