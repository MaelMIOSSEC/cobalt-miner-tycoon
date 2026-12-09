class_name TerrainGenerator
extends RefCounted

## Générateur SDF procédural : plaine vallonnée de 108 m x 108 m,
## parvis aplati devant la Trémie Murale des Geôliers, assise plane sous les murs
## d'enceinte, strates géologiques ondulées et socle (bedrock) indestructible.

var _height_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _strata_noise: FastNoiseLite
var _color_noise: FastNoiseLite


func _init(seed_value: int = GameConfig.WORLD_SEED) -> void:
	_height_noise = FastNoiseLite.new()
	_height_noise.seed = seed_value
	_height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_height_noise.frequency = 0.028
	_height_noise.fractal_octaves = 3

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = seed_value + 101
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.095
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
	var h_main: float = _height_noise.get_noise_2d(x, z) * 2.2
	var h_fine: float = _detail_noise.get_noise_2d(x, z) * 0.42
	var raw_height: float = clampf(2.05 + h_main + h_fine, 0.75, 6.2)

	# Assise nivelée en périphérie pour que les 4 murs d'enceinte reposent proprement sur le sol
	var wall_level: float = 1.65
	var edge_dist: float = maxf(absf(x), absf(z))
	if edge_dist >= GameConfig.ENCLOSURE_HALF_EXTENT - 2.0:
		raw_height = wall_level
	elif edge_dist > GameConfig.ENCLOSURE_HALF_EXTENT - 9.5:
		var edge_t: float = (edge_dist - (GameConfig.ENCLOSURE_HALF_EXTENT - 9.5)) / 7.5
		var smooth_edge: float = edge_t * edge_t * (3.0 - 2.0 * edge_t)
		raw_height = lerpf(raw_height, wall_level, smooth_edge)

	# Parvis plat devant la Trémie Murale des Geôliers (mur Nord)
	var dx: float = x - GameConfig.CHUTE_FORECOURT_CENTER.x
	var dz: float = z - GameConfig.CHUTE_FORECOURT_CENTER.z
	var dist_chute: float = sqrt(dx * dx + dz * dz)
	if dist_chute <= GameConfig.CHUTE_FLAT_RADIUS:
		return wall_level
	if dist_chute < GameConfig.CHUTE_BLEND_RADIUS:
		var t: float = (dist_chute - GameConfig.CHUTE_FLAT_RADIUS) / (GameConfig.CHUTE_BLEND_RADIUS - GameConfig.CHUTE_FLAT_RADIUS)
		var smooth_t: float = t * t * (3.0 - 2.0 * t)
		return lerpf(wall_level, raw_height, smooth_t)

	return raw_height


func sample_initial_density(world_pos: Vector3) -> float:
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)
	# Convention : density < 0 = solide, density > 0 = air
	var signed_dist: float = (world_pos.y - surface_y) / GameConfig.VOXEL_SIZE
	return clampf(signed_dist, GameConfig.DENSITY_MIN, GameConfig.DENSITY_MAX)


func is_chute_protected(world_pos: Vector3) -> bool:
	if world_pos.y < GameConfig.CHUTE_PROTECTED_MIN_Y:
		return false
	var dx: float = world_pos.x - GameConfig.CHUTE_FORECOURT_CENTER.x
	var dz: float = world_pos.z - GameConfig.CHUTE_FORECOURT_CENTER.z
	return (dx * dx + dz * dz) <= (GameConfig.CHUTE_PROTECTED_RADIUS * GameConfig.CHUTE_PROTECTED_RADIUS)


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
	# Empêche de creuser sous les fondations des murs d'enceinte ou à travers le socle bedrock
	if absf(world_pos.x) >= GameConfig.PLAYABLE_HALF_EXTENT or absf(world_pos.z) >= GameConfig.PLAYABLE_HALF_EXTENT:
		return 999
	if world_pos.y <= GameConfig.BEDROCK_Y + GameConfig.VOXEL_SIZE:
		return 999
	if is_chute_protected(world_pos):
		return 999
	var layer_id: int = StrataData.get_layer_at_depth(get_effective_depth(world_pos))
	return StrataData.get_hardness_for_layer(layer_id)


func get_surface_color(world_pos: Vector3, normal: Vector3) -> Color:
	var n_val: float = (_color_noise.get_noise_3d(world_pos.x, world_pos.y, world_pos.z) + 1.0) * 0.5
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)

	# Dalle de terre/gravier tassé sur le parvis de la Trémie Murale et le long des fondations des murs
	var dx: float = world_pos.x - GameConfig.CHUTE_FORECOURT_CENTER.x
	var dz: float = world_pos.z - GameConfig.CHUTE_FORECOURT_CENTER.z
	var dist_chute_sq: float = dx * dx + dz * dz
	var edge_dist: float = maxf(absf(world_pos.x), absf(world_pos.z))
	if world_pos.y >= surface_y - 0.65 and normal.y > 0.52:
		if dist_chute_sq < (GameConfig.CHUTE_PROTECTED_RADIUS * GameConfig.CHUTE_PROTECTED_RADIUS) or edge_dist > GameConfig.ENCLOSURE_HALF_EXTENT - 2.6:
			var pad_col: Color = Color(0.50, 0.46, 0.41, 0.44).lerp(Color(0.43, 0.40, 0.36, 0.44), n_val)
			return pad_col
		var grass_col: Color = StrataData.COLOR_GRASS_A.lerp(StrataData.COLOR_GRASS_B, n_val)
		var slope_t: float = clampf((normal.y - 0.52) / 0.24, 0.0, 1.0)
		var dirt_col: Color = StrataData.COLOR_DIRT_A.lerp(StrataData.COLOR_DIRT_B, n_val)
		var res_col: Color = dirt_col.lerp(grass_col, slope_t)
		res_col.a = 0.0
		return res_col

	# Couches géologiques souterraines avec transitions douces
	var eff_y: float = get_effective_depth(world_pos)
	if world_pos.y <= GameConfig.BEDROCK_Y + GameConfig.VOXEL_SIZE:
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
