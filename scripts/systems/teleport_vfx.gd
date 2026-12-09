class_name TeleportVFX
extends Node3D

## Effet de particules procédural léger pour la téléportation des robots mineurs
## (départ bleu Cobalt / arrivée cyan-or). Utilise uniquement des primitives MeshInstance3D
## partagées (zéro asset externe, 100 % stable Metal/Forward+, auto-libéré après lecture).

const TOTAL_DURATION: float = 0.85
const SPARK_COUNT: int = 20

var _elapsed: float = 0.0
var _is_arrival: bool = false
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _beam_mesh: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _flash_light: OmniLight3D
var _sparks: Array[Dictionary] = []


static func spawn(parent: Node, world_pos: Vector3, is_arrival: bool) -> TeleportVFX:
	if not is_instance_valid(parent) or not world_pos.is_finite():
		return null
	var fx: TeleportVFX = TeleportVFX.new()
	fx.name = "TeleportVFX_Arrive" if is_arrival else "TeleportVFX_Depart"
	fx._is_arrival = is_arrival
	parent.add_child(fx)
	fx.global_position = world_pos
	fx._build_effect()
	return fx


func _build_effect() -> void:
	var primary_col: Color = Color(0.25, 0.96, 0.85) if _is_arrival else Color(0.16, 0.68, 1.0)
	var accent_col: Color = Color(1.0, 0.88, 0.38) if _is_arrival else Color(0.55, 0.92, 1.0)

	# 1. Particules 3D procédurales légères en vortex (même pattern fiable que dynamite.gd)
	var spark_box: BoxMesh = BoxMesh.new()
	spark_box.size = Vector3(0.085, 0.085, 0.085)

	var spark_mat: StandardMaterial3D = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = accent_col
	spark_mat.emission_enabled = true
	spark_mat.emission = primary_col
	spark_mat.emission_energy_multiplier = 4.2

	for i: int in range(SPARK_COUNT):
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = spark_box
		m.material_override = spark_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var angle: float = (TAU * float(i) / float(SPARK_COUNT)) + randf_range(-0.2, 0.2)
		var radius_start: float = randf_range(0.18, 0.58) if not _is_arrival else randf_range(0.12, 0.30)
		var y_start: float = randf_range(0.12, 1.45)
		m.position = Vector3(cos(angle) * radius_start, y_start, sin(angle) * radius_start)
		_sparks.append({
			"node": m,
			"angle": angle,
			"radius": radius_start,
			"rad_speed": randf_range(1.6, 3.4) if _is_arrival else randf_range(-0.9, -0.35),
			"ang_speed": randf_range(3.5, 6.5) * (1.0 if (i % 2 == 0) else -1.0),
			"y_vel": randf_range(1.4, 3.2) if not _is_arrival else randf_range(0.4, 1.8),
		})

	# 2. Anneau énergétique en expansion / contraction
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(primary_col.r, primary_col.g, primary_col.b, 0.88)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = primary_col
	_ring_mat.emission_energy_multiplier = 5.0

	_ring_mesh = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.68
	torus.rings = 16
	torus.ring_segments = 8
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mesh.position = Vector3(0.0, 0.12, 0.0)
	add_child(_ring_mesh)

	# 3. Colonne lumineuse verticale de téléportation
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.52)
	_beam_mat.emission_enabled = true
	_beam_mat.emission = primary_col
	_beam_mat.emission_energy_multiplier = 4.0

	_beam_mesh = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.46
	cyl.height = 2.6
	cyl.radial_segments = 12
	_beam_mesh.mesh = cyl
	_beam_mesh.material_override = _beam_mat
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.position = Vector3(0.0, 1.3, 0.0)
	add_child(_beam_mesh)

	# 4. Flash lumineux local
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = primary_col
	_flash_light.light_energy = 5.5
	_flash_light.omni_range = 7.5
	_flash_light.position = Vector3(0.0, 1.0, 0.0)
	add_child(_flash_light)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / TOTAL_DURATION, 0.0, 1.0)
	var inv_t: float = 1.0 - t

	for item: Dictionary in _sparks:
		var m: MeshInstance3D = item["node"] as MeshInstance3D
		if not is_instance_valid(m):
			continue
		var angle: float = float(item["angle"]) + float(item["ang_speed"]) * delta
		var radius: float = maxf(0.06, float(item["radius"]) + float(item["rad_speed"]) * delta)
		item["angle"] = angle
		item["radius"] = radius
		m.position.x = cos(angle) * radius
		m.position.z = sin(angle) * radius
		m.position.y += float(item["y_vel"]) * delta
		m.rotate_x(delta * 6.0)
		m.rotate_y(delta * 8.0)
		m.scale = Vector3.ONE * maxf(0.05, inv_t * 1.15)

	if is_instance_valid(_ring_mesh):
		var s: float = lerpf(0.35, 2.25, t) if _is_arrival else lerpf(1.75, 0.25, t)
		_ring_mesh.scale = Vector3(s, 1.0, s)
		_ring_mesh.position.y = lerpf(0.12, 1.85, t) if not _is_arrival else lerpf(1.55, 0.10, t)
		_ring_mat.albedo_color.a = inv_t * 0.85

	if is_instance_valid(_beam_mesh):
		var b_rad: float = maxf(0.02, inv_t * 1.15)
		_beam_mesh.scale = Vector3(b_rad, 1.0 + t * 0.4, b_rad)
		_beam_mat.albedo_color.a = inv_t * 0.48

	if is_instance_valid(_flash_light):
		_flash_light.light_energy = maxf(0.0, inv_t * inv_t * 5.5)

	if _elapsed >= TOTAL_DURATION:
		_sparks.clear()
		queue_free()
