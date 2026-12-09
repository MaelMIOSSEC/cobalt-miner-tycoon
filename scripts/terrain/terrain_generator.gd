class_name TerrainGenerator
extends RefCounted

## Générateur SDF procédural : relief de surface vallonné, plateau du comptoir,
## strates géologiques ondulées et palettes de couleurs sans textures externes.

var _height_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _strata_noise: FastNoiseLite
var _color_noise: FastNoiseLite


func _init(seed_value: int = GameConfig.WORLD_SEED) -> void:
	_height_noise = FastNoiseLite.new()
	_height_noise.seed = seed_value
	_height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_height_noise.frequency = 0.032
	_height_noise.fractal_octaves = 3

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = seed_value + 101
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.11
	_detail_noise.fractal_octaves = 2

	_strata_noise = FastNoiseLite.new()
	_strata_noise.seed = seed_value + 202
	_strata_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_strata_noise.frequency = 0.055
	_strata_noise.fractal_octaves = 2

	_color_noise = FastNoiseLite.new()
	_color_noise.seed = seed_value + 303
	_color_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_color_noise.frequency = 0.24
	_color_noise.fractal_octaves = 2


func get_surface_height(x: float, z: float) -> float:
	var h_main: float = _height_noise.get_noise_2d(x, z) * 2.1
	var h_fine: float = _detail_noise.get_noise_2d(x, z) * 0.45
	var raw_height: float = 1.85 + h_main + h_fine

	# Légère cuvette naturelle : remonte doucement en bordure de carte
	var edge_dist: float = maxf(absf(x), absf(z))
	if edge_dist > GameConfig.PLAYABLE_HALF_EXTENT - 4.0:
		var edge_t: float = clampf((edge_dist - (GameConfig.PLAYABLE_HALF_EXTENT - 4.0)) / 6.5, 0.0, 1.0)
		raw_height += edge_t * edge_t * 3.4

	# Aplatissement progressif autour de l'avant-poste / comptoir
	var dx: float = x - GameConfig.OUTPOST_POSITION.x
	var dz: float = z - GameConfig.OUTPOST_POSITION.z
	var dist_outpost: float = sqrt(dx * dx + dz * dz)
	var plateau_height: float = 1.6

	if dist_outpost <= GameConfig.OUTPOST_FLAT_RADIUS:
		return plateau_height
	if dist_outpost < GameConfig.OUTPOST_BLEND_RADIUS:
		var t: float = (dist_outpost - GameConfig.OUTPOST_FLAT_RADIUS) / (GameConfig.OUTPOST_BLEND_RADIUS - GameConfig.OUTPOST_FLAT_RADIUS)
		var smooth_t: float = t * t * (3.0 - 2.0 * t)
		return lerpf(plateau_height, raw_height, smooth_t)

	return clampf(raw_height, 0.45, 7.2)


func sample_initial_density(world_pos: Vector3) -> float:
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)
	# Convention : density < 0 = solide, density > 0 = air
	var signed_dist: float = (world_pos.y - surface_y) / GameConfig.VOXEL_SIZE
	return clampf(signed_dist, GameConfig.DENSITY_MIN, GameConfig.DENSITY_MAX)


func is_outpost_protected(world_pos: Vector3) -> bool:
	if world_pos.y < GameConfig.OUTPOST_PROTECTED_MIN_Y:
		return false
	var dx: float = world_pos.x - GameConfig.OUTPOST_POSITION.x
	var dz: float = world_pos.z - GameConfig.OUTPOST_POSITION.z
	return (dx * dx + dz * dz) <= (GameConfig.OUTPOST_PROTECTED_RADIUS * GameConfig.OUTPOST_PROTECTED_RADIUS)


func get_effective_depth(world_pos: Vector3) -> float:
	var undulation: float = _strata_noise.get_noise_3d(world_pos.x, world_pos.y * 0.5, world_pos.z) * 2.0
	return world_pos.y + undulation


func get_layer_at(world_pos: Vector3) -> int:
	if world_pos.y <= GameConfig.BEDROCK_Y:
		return StrataData.LayerId.BEDROCK
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)
	if world_pos.y >= surface_y - 0.7:
		return StrataData.LayerId.GRASS
	return StrataData.get_layer_at_depth(get_effective_depth(world_pos))


func get_hardness_at(world_pos: Vector3) -> int:
	if absf(world_pos.x) > GameConfig.PLAYABLE_HALF_EXTENT or absf(world_pos.z) > GameConfig.PLAYABLE_HALF_EXTENT:
		return 999
	if world_pos.y <= GameConfig.BEDROCK_Y:
		return 999
	if is_outpost_protected(world_pos):
		return 999
	var layer_id: int = StrataData.get_layer_at_depth(get_effective_depth(world_pos))
	return StrataData.get_hardness_for_layer(layer_id)


func get_surface_color(world_pos: Vector3, normal: Vector3) -> Color:
	var n_val: float = (_color_noise.get_noise_3d(world_pos.x, world_pos.y, world_pos.z) + 1.0) * 0.5
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)

	# Dalle de terre/gravier tassé sous l'avant-poste (alpha = 0.42 => terre battue propre)
	var dx: float = world_pos.x - GameConfig.OUTPOST_POSITION.x
	var dz: float = world_pos.z - GameConfig.OUTPOST_POSITION.z
	var dist_outpost_sq: float = dx * dx + dz * dz
	if world_pos.y >= surface_y - 0.65 and normal.y > 0.52:
		if dist_outpost_sq < (GameConfig.OUTPOST_PROTECTED_RADIUS * GameConfig.OUTPOST_PROTECTED_RADIUS):
			var pad_col: Color = Color(0.56, 0.49, 0.41, 0.42).lerp(Color(0.49, 0.43, 0.36, 0.42), n_val)
			return pad_col
		var grass_col: Color = StrataData.COLOR_GRASS_A.lerp(StrataData.COLOR_GRASS_B, n_val)
		var slope_t: float = clampf((normal.y - 0.52) / 0.24, 0.0, 1.0)
		var dirt_col: Color = StrataData.COLOR_DIRT_A.lerp(StrataData.COLOR_DIRT_B, n_val)
		var res_col: Color = dirt_col.lerp(grass_col, slope_t)
		res_col.a = 0.0
		return res_col

	# Couches géologiques souterraines avec transitions douces
	var eff_y: float = get_effective_depth(world_pos)
	if world_pos.y <= GameConfig.BEDROCK_Y:
		return StrataData.COLOR_BEDROCK

	var c_dirt: Color = StrataData.COLOR_DIRT_A.lerp(StrataData.COLOR_DIRT_B, n_val)
	var c_lime: Color = StrataData.COLOR_LIMESTONE_A.lerp(StrataData.COLOR_LIMESTONE_B, n_val)
	var c_gran: Color = StrataData.COLOR_GRANITE_A.lerp(StrataData.COLOR_GRANITE_B, n_val)
	var c_basa: Color = StrataData.COLOR_BASALT_A.lerp(StrataData.COLOR_BASALT_B, n_val)

	if eff_y > StrataData.DIRT_MAX_DEPTH + 1.2:
		return c_dirt
	if eff_y > StrataData.DIRT_MAX_DEPTH - 1.2:
		var t: float = (eff_y - (StrataData.DIRT_MAX_DEPTH - 1.2)) / 2.4
		return c_lime.lerp(c_dirt, clampf(t, 0.0, 1.0))

	if eff_y > StrataData.LIMESTONE_MAX_DEPTH + 1.4:
		return c_lime
	if eff_y > StrataData.LIMESTONE_MAX_DEPTH - 1.4:
		var t: float = (eff_y - (StrataData.LIMESTONE_MAX_DEPTH - 1.4)) / 2.8
		return c_gran.lerp(c_lime, clampf(t, 0.0, 1.0))

	if eff_y > StrataData.GRANITE_MAX_DEPTH + 1.6:
		return c_gran
	if eff_y > StrataData.GRANITE_MAX_DEPTH - 1.6:
		var t: float = (eff_y - (StrataData.GRANITE_MAX_DEPTH - 1.6)) / 3.2
		return c_basa.lerp(c_gran, clampf(t, 0.0, 1.0))

	return c_basa
