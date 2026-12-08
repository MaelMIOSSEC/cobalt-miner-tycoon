class_name WallTorch
extends Node3D

## Torche posable sur les parois souterraines : mesh procédural + OmniLight3D chaude
## avec léger scintillement organique. Se détache si la roche derrière elle est creusée.

@onready var flame_mesh: MeshInstance3D = $FlameMesh
@onready var omni_light: OmniLight3D = $OmniLight3D

var _base_energy: float = 2.65
var _phase: float = 0.0
var _terrain: TerrainManager
var _anchor_pos: Vector3 = Vector3.ZERO
var _detached: bool = false
var _fall_vel: float = 0.0
var _detach_timer: float = 0.0


func _ready() -> void:
	_phase = randf_range(0.0, TAU)
	_build_procedural_mesh()


func place_on_surface(hit_point: Vector3, hit_normal: Vector3, terrain: TerrainManager) -> void:
	_terrain = terrain
	_anchor_pos = hit_point - hit_normal * 0.20

	var up_dir: Vector3
	if hit_normal.y > 0.72:
		up_dir = Vector3.UP
	elif hit_normal.y < -0.72:
		up_dir = hit_normal.normalized()
	else:
		up_dir = (hit_normal * 0.72 + Vector3.UP * 0.68).normalized()

	var ref_vec: Vector3 = Vector3.RIGHT if absf(up_dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis: Vector3 = up_dir.cross(ref_vec).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()

	global_transform = Transform3D(Basis(x_axis, up_dir, z_axis), hit_point + hit_normal * 0.03)

	if _terrain != null and not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func _build_procedural_mesh() -> void:
	var mat_wood: StandardMaterial3D = StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.36, 0.22, 0.12)
	mat_wood.roughness = 0.9

	var mat_iron: StandardMaterial3D = StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.24, 0.25, 0.28)
	mat_iron.metallic = 0.75
	mat_iron.roughness = 0.45

	var mat_flame: StandardMaterial3D = StandardMaterial3D.new()
	mat_flame.albedo_color = Color(1.0, 0.82, 0.35)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.58, 0.15)
	mat_flame.emission_energy_multiplier = 4.5

	var stick: MeshInstance3D = MeshInstance3D.new()
	var stick_mesh: CylinderMesh = CylinderMesh.new()
	stick_mesh.top_radius = 0.038
	stick_mesh.bottom_radius = 0.028
	stick_mesh.height = 0.44
	stick_mesh.radial_segments = 7
	stick.mesh = stick_mesh
	stick.material_override = mat_wood
	stick.position = Vector3(0.0, 0.20, 0.0)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stick)

	var collar: MeshInstance3D = MeshInstance3D.new()
	var collar_mesh: CylinderMesh = CylinderMesh.new()
	collar_mesh.top_radius = 0.048
	collar_mesh.bottom_radius = 0.044
	collar_mesh.height = 0.07
	collar_mesh.radial_segments = 7
	collar.mesh = collar_mesh
	collar.material_override = mat_iron
	collar.position = Vector3(0.0, 0.39, 0.0)
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(collar)

	var ember: SphereMesh = SphereMesh.new()
	ember.radius = 0.062
	ember.height = 0.14
	ember.radial_segments = 7
	ember.rings = 4
	flame_mesh.mesh = ember
	flame_mesh.material_override = mat_flame
	flame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_phase += delta
	var flicker: float = (
		sin(_phase * 11.3) * 0.07
		+ sin(_phase * 19.7 + 1.4) * 0.05
		+ sin(_phase * 5.1) * 0.04
	)

	if not _detached:
		omni_light.light_energy = _base_energy * (1.0 + flicker)
		var flame_scale: float = 1.0 + flicker * 0.85
		flame_mesh.scale = Vector3(flame_scale, 1.0 + flicker * 1.4, flame_scale)
		return

	# Animation de détachement rapide si la roche support est minée
	_detach_timer += delta
	_fall_vel += 14.0 * delta
	global_position.y -= _fall_vel * delta
	rotate_x(delta * 4.0)
	var fade: float = maxf(0.0, 1.0 - (_detach_timer / 0.65))
	omni_light.light_energy = _base_energy * fade
	scale = Vector3.ONE * maxf(0.05, fade)
	if _detach_timer >= 0.65:
		queue_free()


func _on_terrain_modified(world_center: Vector3, radius: float) -> void:
	if _detached or _terrain == null:
		return
	var check_r: float = radius + 0.6
	if _anchor_pos.distance_squared_to(world_center) > check_r * check_r:
		return
	if _terrain.get_density_at(_anchor_pos) > GameConfig.ISO_LEVEL:
		_detached = true
		if _terrain.terrain_modified.is_connected(_on_terrain_modified):
			_terrain.terrain_modified.disconnect(_on_terrain_modified)
