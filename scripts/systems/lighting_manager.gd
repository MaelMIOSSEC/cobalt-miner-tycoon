class_name LightingManager
extends Node

## Gère l'obscurité progressive sous terre : atténue la lumière solaire,
## la contribution du ciel et assombrit le brouillard dès que le joueur
## descend dans un puits ou entre dans une galerie couverte.

const SURFACE_SUN_ENERGY: float = 1.25
const SURFACE_AMBIENT_ENERGY: float = 0.85
const DEEP_AMBIENT_ENERGY: float = 0.055
const SURFACE_AMBIENT_COLOR: Color = Color(0.66, 0.78, 0.92)
const DEEP_AMBIENT_COLOR: Color = Color(0.025, 0.04, 0.075)
const SURFACE_FOG_COLOR: Color = Color(0.68, 0.82, 0.94)
const DEEP_FOG_COLOR: Color = Color(0.015, 0.022, 0.045)
const SURFACE_FOG_DENSITY: float = 0.004
const DEEP_FOG_DENSITY: float = 0.036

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


func get_darkness() -> float:
	return _darkness


func _process(delta: float) -> void:
	if _env == null or _player == null or _terrain == null:
		return

	var pos: Vector3 = _player.global_position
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

	_env.ambient_light_sky_contribution = lerpf(0.75, 0.0, d)
	_env.ambient_light_color = SURFACE_AMBIENT_COLOR.lerp(DEEP_AMBIENT_COLOR, d)
	_env.ambient_light_energy = lerpf(SURFACE_AMBIENT_ENERGY, DEEP_AMBIENT_ENERGY, d)
	_env.background_energy_multiplier = lerpf(1.0, 0.03, d)
	_env.fog_light_color = SURFACE_FOG_COLOR.lerp(DEEP_FOG_COLOR, d)
	_env.fog_density = lerpf(SURFACE_FOG_DENSITY, DEEP_FOG_DENSITY, d)
