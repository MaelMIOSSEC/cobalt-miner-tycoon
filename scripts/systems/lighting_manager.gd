class_name LightingManager
extends Node

## Gère l'éclairage stylisé de surface (soleil chaud #FFF5E4, ambiance bleu-gris
## pour déboucher les ombres), la transition progressive d'obscurité en profondeur,
## et l'application dynamique des préréglages graphiques (Faible / Moyen / Élevé).

const SURFACE_SUN_ENERGY: float = 1.35
const SURFACE_AMBIENT_ENERGY: float = 0.82
const SURFACE_SKY_CONTRIBUTION: float = 0.52
const DEEP_AMBIENT_ENERGY: float = 0.065
const SURFACE_AMBIENT_COLOR: Color = Color(0.58, 0.68, 0.80)
const DEEP_AMBIENT_COLOR: Color = Color(0.03, 0.048, 0.085)
const SURFACE_FOG_COLOR: Color = Color(0.82, 0.87, 0.91)
const DEEP_FOG_COLOR: Color = Color(0.018, 0.026, 0.05)
const SURFACE_FOG_DENSITY: float = 0.0026
const DEEP_FOG_DENSITY: float = 0.034

var _world_env: WorldEnvironment
var _env: Environment
var _sun: DirectionalLight3D
var _player: Node3D
var _terrain: TerrainManager
var _darkness: float = 0.0


func setup(world_env: WorldEnvironment, sun: DirectionalLight3D, player: Node3D, terrain: TerrainManager) -> void:
	_world_env = world_env
	_sun = sun
	_player = player
	_terrain = terrain

	if _world_env != null and _world_env.environment != null:
		_env = _world_env.environment.duplicate() as Environment
		_world_env.environment = _env
		apply_graphics_preset(GameSettings.graphics_quality)


func get_darkness() -> float:
	return _darkness


func apply_graphics_preset(quality: int) -> void:
	if _env != null:
		match quality:
			GameSettings.GraphicsQuality.LOW:
				_env.ssao_enabled = false
				_env.glow_enabled = false
			GameSettings.GraphicsQuality.HIGH:
				_env.ssao_enabled = true
				_env.ssao_radius = 1.35
				_env.ssao_intensity = 1.25
				_env.ssao_power = 1.4
				_env.glow_enabled = true
			_:
				_env.ssao_enabled = false
				_env.glow_enabled = true

	if _sun != null:
		match quality:
			GameSettings.GraphicsQuality.LOW:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				_sun.directional_shadow_max_distance = 48.0
				_sun.directional_shadow_blend_splits = false
			GameSettings.GraphicsQuality.HIGH:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				_sun.directional_shadow_max_distance = 105.0
				_sun.directional_shadow_blend_splits = true
			_:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				_sun.directional_shadow_max_distance = 75.0
				_sun.directional_shadow_blend_splits = false


func _process(delta: float) -> void:
	if _env == null or _player == null or _terrain == null:
		return

	var cam: Camera3D = get_viewport().get_camera_3d()
	var pos: Vector3 = cam.global_position if (cam != null and not cam.is_ancestor_of(_player) and not _player.is_ancestor_of(cam)) else _player.global_position
	var surface_y: float = _terrain.get_surface_height(pos.x, pos.z)
	var depth: float = maxf(0.0, surface_y - pos.y)

	# 1. Obscurité progressive liée à la profondeur (très nette entre 1 m et 9 m)
	var depth_factor: float = smoothstep(0.8, 9.0, depth)

	# 2. Occlusion du plafond : détecte les galeries horizontales sous une colline
	var roof_hits: float = 0.0
	var head_pos: Vector3 = pos + Vector3(0.0, 1.55, 0.0)
	for h: float in [1.8, 4.0, 6.8]:
		if _terrain.get_density_at(head_pos + Vector3(0.0, h, 0.0)) < GameConfig.ISO_LEVEL:
			roof_hits += 1.0
	var roof_factor: float = (roof_hits / 3.0) * 0.72

	var target_darkness: float = clampf(maxf(depth_factor, roof_factor * clampf(depth * 0.45 + 0.35, 0.0, 1.0)), 0.0, 1.0)
	_darkness = lerpf(_darkness, target_darkness, clampf(delta * 4.0, 0.0, 1.0))

	_apply_lighting(_darkness)


func _apply_lighting(d: float) -> void:
	if _sun != null:
		var sun_energy: float = lerpf(SURFACE_SUN_ENERGY, 0.0, clampf(d * 1.28, 0.0, 1.0))
		_sun.light_energy = sun_energy
		_sun.visible = sun_energy > 0.01

	_env.ambient_light_sky_contribution = lerpf(SURFACE_SKY_CONTRIBUTION, 0.0, d)
	_env.ambient_light_color = SURFACE_AMBIENT_COLOR.lerp(DEEP_AMBIENT_COLOR, d)
	_env.ambient_light_energy = lerpf(SURFACE_AMBIENT_ENERGY, DEEP_AMBIENT_ENERGY, d)
	_env.background_energy_multiplier = lerpf(1.0, 0.03, d)
	_env.fog_light_color = SURFACE_FOG_COLOR.lerp(DEEP_FOG_COLOR, d)
	_env.fog_density = lerpf(SURFACE_FOG_DENSITY, DEEP_FOG_DENSITY, d)
