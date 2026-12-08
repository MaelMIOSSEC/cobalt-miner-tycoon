class_name DynamiteProjectile
extends RigidBody3D

## Projectile de dynamite lancé avec [G] : rebondit physiquement dans les galeries,
## explose après 2 s en creusant un large cratère sphérique et en collectant les minerais.

const FUSE_DURATION: float = 2.0
const CRATER_RADIUS: float = 3.4
const CRATER_STRENGTH: float = 9.5

@onready var visual_root: Node3D = $VisualRoot
@onready var spark_mesh: MeshInstance3D = $VisualRoot/SparkMesh
@onready var fuse_light: OmniLight3D = $FuseLight
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var _terrain: TerrainManager
var _spawner: ResourceSpawner
var _player: Node3D
var _timer: float = 0.0
var _exploded: bool = false
var _fx_timer: float = 0.0

var _blast_sphere: MeshInstance3D
var _blast_mat: StandardMaterial3D
var _debris: Array[Dictionary] = []


func _ready() -> void:
	_build_dynamite_bundle()


func launch(
	terrain: TerrainManager,
	spawner: ResourceSpawner,
	player: Node3D,
	initial_velocity: Vector3
) -> void:
	_terrain = terrain
	_spawner = spawner
	_player = player
	linear_velocity = initial_velocity
	angular_velocity = Vector3(
		randf_range(-7.0, 7.0),
		randf_range(-4.0, 4.0),
		randf_range(-7.0, 7.0)
	)


func _build_dynamite_bundle() -> void:
	var mat_red: StandardMaterial3D = StandardMaterial3D.new()
	mat_red.albedo_color = Color(0.84, 0.14, 0.12)
	mat_red.roughness = 0.65

	var mat_tape: StandardMaterial3D = StandardMaterial3D.new()
	mat_tape.albedo_color = Color(0.14, 0.14, 0.16)
	mat_tape.roughness = 0.85

	var mat_fuse: StandardMaterial3D = StandardMaterial3D.new()
	mat_fuse.albedo_color = Color(0.76, 0.68, 0.52)
	mat_fuse.roughness = 0.9

	var mat_spark: StandardMaterial3D = StandardMaterial3D.new()
	mat_spark.albedo_color = Color(1.0, 0.92, 0.45)
	mat_spark.emission_enabled = true
	mat_spark.emission = Color(1.0, 0.65, 0.15)
	mat_spark.emission_energy_multiplier = 6.0

	# Fagot de 3 bâtons rouges
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.038),
		Vector3(-0.034, 0.0, -0.024),
		Vector3(0.034, 0.0, -0.024),
	]
	for off: Vector3 in offsets:
		var stick: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.034
		cyl.bottom_radius = 0.034
		cyl.height = 0.34
		cyl.radial_segments = 8
		stick.mesh = cyl
		stick.material_override = mat_red
		stick.position = off
		visual_root.add_child(stick)

	# 2 bandes noires de serrage
	for ty: float in [-0.08, 0.08]:
		var band: MeshInstance3D = MeshInstance3D.new()
		var bcyl: CylinderMesh = CylinderMesh.new()
		bcyl.top_radius = 0.075
		bcyl.bottom_radius = 0.075
		bcyl.height = 0.032
		bcyl.radial_segments = 10
		band.mesh = bcyl
		band.material_override = mat_tape
		band.position = Vector3(0.0, ty, 0.0)
		visual_root.add_child(band)

	# Mèche + étincelle
	var fuse: MeshInstance3D = MeshInstance3D.new()
	var fcyl: CylinderMesh = CylinderMesh.new()
	fcyl.top_radius = 0.008
	fcyl.bottom_radius = 0.008
	fcyl.height = 0.12
	fuse.mesh = fcyl
	fuse.material_override = mat_fuse
	fuse.position = Vector3(0.0, 0.22, 0.0)
	fuse.rotation_degrees = Vector3(0.0, 0.0, 14.0)
	visual_root.add_child(fuse)

	var smesh: SphereMesh = SphereMesh.new()
	smesh.radius = 0.042
	smesh.height = 0.084
	spark_mesh.mesh = smesh
	spark_mesh.material_override = mat_spark
	spark_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	if not _exploded:
		_timer += delta
		var ratio: float = clampf(_timer / FUSE_DURATION, 0.0, 1.0)
		var blink_freq: float = lerpf(10.0, 38.0, ratio)
		var pulse: float = 0.5 + 0.5 * sin(_timer * blink_freq)
		fuse_light.light_energy = 1.6 + pulse * 3.0
		spark_mesh.scale = Vector3.ONE * (0.75 + pulse * 0.75)

		if _timer >= FUSE_DURATION:
			_explode()
		return

	# Animation de l'explosion (onde de choc + flash + débris)
	_fx_timer += delta
	var fx_duration: float = 0.58
	var t: float = clampf(_fx_timer / fx_duration, 0.0, 1.0)

	if is_instance_valid(_blast_sphere):
		var s: float = lerpf(0.5, CRATER_RADIUS * 1.12, 1.0 - pow(1.0 - t, 2.5))
		_blast_sphere.scale = Vector3.ONE * s
		_blast_mat.albedo_color.a = maxf(0.0, (1.0 - t) * 0.72)
		_blast_mat.emission_energy_multiplier = maxf(0.0, (1.0 - t) * 5.5)

	fuse_light.light_energy = maxf(0.0, (1.0 - t * 1.4) * 14.0)
	_update_debris(delta)

	if _fx_timer >= fx_duration:
		_cleanup_debris()
		queue_free()


func _explode() -> void:
	_exploded = true
	freeze = true
	collision_shape.disabled = true
	visual_root.visible = false

	var blast_pos: Vector3 = global_position
	var blast_tier: int = maxi(GameState.tool_tier + 1, 3)

	if _terrain != null:
		_terrain.dig_sphere(blast_pos, CRATER_RADIUS, CRATER_STRENGTH, blast_tier)

	if _spawner != null and is_instance_valid(_player):
		_spawner.collect_ores_in_sphere(blast_pos, CRATER_RADIUS + 0.8, _player)

	if is_instance_valid(_player) and _player.has_method("add_camera_shake"):
		var dist: float = _player.global_position.distance_to(blast_pos)
		var shake: float = clampf(1.0 - dist / 22.0, 0.0, 1.0) * 0.42
		if shake > 0.01:
			_player.call("add_camera_shake", shake)

	_spawn_explosion_fx(blast_pos)


func _spawn_explosion_fx(blast_pos: Vector3) -> void:
	fuse_light.light_color = Color(1.0, 0.62, 0.18)
	fuse_light.omni_range = 16.0
	fuse_light.light_energy = 14.0

	_blast_mat = StandardMaterial3D.new()
	_blast_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blast_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blast_mat.albedo_color = Color(1.0, 0.65, 0.18, 0.72)
	_blast_mat.emission_enabled = true
	_blast_mat.emission = Color(1.0, 0.48, 0.08)
	_blast_mat.emission_energy_multiplier = 5.5

	_blast_sphere = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 12
	sph.rings = 6
	_blast_sphere.mesh = sph
	_blast_sphere.material_override = _blast_mat
	_blast_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blast_sphere)

	var parent_node: Node = get_parent()
	if parent_node == null:
		return

	var debris_mesh: BoxMesh = BoxMesh.new()
	debris_mesh.size = Vector3(0.16, 0.16, 0.16)

	var mat_fire: StandardMaterial3D = StandardMaterial3D.new()
	mat_fire.albedo_color = Color(1.0, 0.72, 0.22)
	mat_fire.emission_enabled = true
	mat_fire.emission = Color(1.0, 0.45, 0.08)
	mat_fire.emission_energy_multiplier = 4.2

	var mat_rock: StandardMaterial3D = StandardMaterial3D.new()
	mat_rock.albedo_color = Color(0.32, 0.30, 0.28)
	mat_rock.roughness = 0.92

	for i: int in range(24):
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = debris_mesh
		p.material_override = mat_fire if (i % 2 == 0) else mat_rock
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_node.add_child(p)
		p.global_position = blast_pos + Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
		var dir: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 1.2), randf_range(-1.0, 1.0)).normalized()
		_debris.append({
			"node": p,
			"vel": dir * randf_range(4.5, 11.5),
			"life": 0.0,
			"max_life": randf_range(0.35, 0.56),
		})


func _update_debris(delta: float) -> void:
	var idx: int = _debris.size() - 1
	while idx >= 0:
		var item: Dictionary = _debris[idx]
		var node: MeshInstance3D = item["node"]
		if not is_instance_valid(node):
			_debris.remove_at(idx)
			idx -= 1
			continue
		var life: float = float(item["life"]) + delta
		var max_life: float = float(item["max_life"])
		item["life"] = life
		if life >= max_life:
			node.queue_free()
			_debris.remove_at(idx)
		else:
			var vel: Vector3 = item["vel"]
			vel.y -= 16.0 * delta
			item["vel"] = vel
			node.global_position += vel * delta
			node.rotate_x(delta * 9.0)
			node.rotate_y(delta * 7.0)
			node.scale = Vector3.ONE * maxf(0.05, 1.0 - (life / max_life))
		idx -= 1


func _cleanup_debris() -> void:
	for item: Dictionary in _debris:
		var node: MeshInstance3D = item["node"]
		if is_instance_valid(node):
			node.queue_free()
	_debris.clear()
