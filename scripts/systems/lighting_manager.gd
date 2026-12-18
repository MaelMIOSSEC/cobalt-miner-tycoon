class_name LightingManager
extends Node

## Gère l'éclairage stylisé de surface (cycle Jour/Nuit fluide via DayNightManager),
## la transition progressive d'obscurité en profondeur,
## et l'application dynamique des préréglages graphiques (Faible / Moyen / Élevé).

const SURFACE_SUN_ENERGY: float = 1.35
const SURFACE_SUN_COLOR: Color = Color(1.0, 0.9608, 0.8941)
const NIGHT_SUN_ENERGY: float = 0.16
const NIGHT_SUN_COLOR: Color = Color(0.42, 0.58, 0.88)

const SURFACE_AMBIENT_ENERGY: float = 0.82
const NIGHT_AMBIENT_ENERGY: float = 0.26
const SURFACE_SKY_CONTRIBUTION: float = 0.52
const NIGHT_SKY_CONTRIBUTION: float = 0.24
const DEEP_AMBIENT_ENERGY: float = 0.065

const SURFACE_AMBIENT_COLOR: Color = Color(0.58, 0.68, 0.80)
const NIGHT_AMBIENT_COLOR: Color = Color(0.09, 0.13, 0.23)
const DEEP_AMBIENT_COLOR: Color = Color(0.03, 0.048, 0.085)

const SURFACE_FOG_COLOR: Color = Color(0.82, 0.87, 0.91)
const NIGHT_FOG_COLOR: Color = Color(0.055, 0.078, 0.135)
const DEEP_FOG_COLOR: Color = Color(0.018, 0.026, 0.05)

const SURFACE_FOG_DENSITY: float = 0.0026
const NIGHT_FOG_DENSITY: float = 0.0068
const DEEP_FOG_DENSITY: float = 0.034

const DAY_SKY_TOP: Color = Color(0.32, 0.62, 0.94)
const DAY_SKY_HORIZON: Color = Color(0.88, 0.87, 0.82)
const NIGHT_SKY_TOP: Color = Color(0.03, 0.05, 0.11)
const NIGHT_SKY_HORIZON: Color = Color(0.08, 0.11, 0.20)

var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _player: Node3D
var _terrain: TerrainManager
var _day_night: DayNightManager
var _darkness: float = 0.0
var _sun_base_yaw: float = -0.56


func setup(world_env: WorldEnvironment, sun: DirectionalLight3D, player: Node3D, terrain: TerrainManager) -> void:
	_world_env = world_env
	_sun = sun
	_player = player
	_terrain = terrain

	if _sun != null:
		_sun_base_yaw = _sun.rotation.y

	if _world_env != null and _world_env.environment != null:
		_env = _world_env.environment.duplicate() as Environment
		if _env.sky != null:
			var sky_dup: Sky = _env.sky.duplicate() as Sky
			if sky_dup.sky_material is ProceduralSkyMaterial:
				_sky_mat = (sky_dup.sky_material as ProceduralSkyMaterial).duplicate() as ProceduralSkyMaterial
				sky_dup.sky_material = _sky_mat
			_env.sky = sky_dup
		_world_env.environment = _env
		apply_graphics_preset(GameSettings.graphics_quality)


func set_day_night_manager(manager: DayNightManager) -> void:
	_day_night = manager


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

	var night_f: float = _day_night.get_night_factor() if _day_night != null else 0.0
	_apply_lighting(_darkness, night_f)


func _apply_lighting(d: float, night_f: float) -> void:
	var surf_sun_energy: float = lerpf(SURFACE_SUN_ENERGY, NIGHT_SUN_ENERGY, night_f)
	var surf_sun_col: Color = SURFACE_SUN_COLOR.lerp(NIGHT_SUN_COLOR, night_f)
	var surf_amb_col: Color = SURFACE_AMBIENT_COLOR.lerp(NIGHT_AMBIENT_COLOR, night_f)
	var surf_amb_energy: float = lerpf(SURFACE_AMBIENT_ENERGY, NIGHT_AMBIENT_ENERGY, night_f)
	var surf_sky_contrib: float = lerpf(SURFACE_SKY_CONTRIBUTION, NIGHT_SKY_CONTRIBUTION, night_f)
	var surf_fog_col: Color = SURFACE_FOG_COLOR.lerp(NIGHT_FOG_COLOR, night_f)
	var surf_fog_dens: float = lerpf(SURFACE_FOG_DENSITY, NIGHT_FOG_DENSITY, night_f)
	var surf_bg_mult: float = lerpf(1.0, 0.22, night_f)

	if _sun != null:
		var sun_energy: float = lerpf(surf_sun_energy, 0.0, clampf(d * 1.28, 0.0, 1.0))
		_sun.light_energy = sun_energy
		_sun.light_color = surf_sun_col
		_sun.visible = sun_energy > 0.01
		if _day_night != null:
			_sun.rotation = Vector3(deg_to_rad(_day_night.get_sun_pitch_deg()), _sun_base_yaw, 0.0)

	if _sky_mat != null:
		_sky_mat.sky_top_color = DAY_SKY_TOP.lerp(NIGHT_SKY_TOP, night_f)
		_sky_mat.sky_horizon_color = DAY_SKY_HORIZON.lerp(NIGHT_SKY_HORIZON, night_f)
		_sky_mat.ground_horizon_color = DAY_SKY_HORIZON.lerp(NIGHT_SKY_HORIZON, night_f)

	_env.ambient_light_sky_contribution = lerpf(surf_sky_contrib, 0.0, d)
	_env.ambient_light_color = surf_amb_col.lerp(DEEP_AMBIENT_COLOR, d)
	_env.ambient_light_energy = lerpf(surf_amb_energy, DEEP_AMBIENT_ENERGY, d)
	_env.background_energy_multiplier = lerpf(surf_bg_mult, 0.03, d)
	_env.fog_light_color = surf_fog_col.lerp(DEEP_FOG_COLOR, d)
	_env.fog_density = lerpf(surf_fog_dens, DEEP_FOG_DENSITY, d)
