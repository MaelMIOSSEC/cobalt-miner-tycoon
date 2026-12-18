class_name TerrainGenerator
extends RefCounted

## Générateur SDF procédural piloté par MineGenerationConfig :
## - plaine vallonnée de 180 m x 180 m avec assise plane sous les murs, parvis plat
##   devant la Trémie Murale des Geôliers (Nord) et terrasse sous la Cabane de refuge (Sud-Est),
## - strates géologiques ondulées (herbe/terre -> calcaire -> roche ardoise -> basalte -> bedrock),
## - poches souterraines, filons de cobalt et zones de gangue via MineDepositField.

var config: MineGenerationConfig
var deposits: MineDepositField

var _height_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _strata_noise: FastNoiseLite
var _color_noise: FastNoiseLite


func _init(seed_value: int = GameConfig.WORLD_SEED, cfg: MineGenerationConfig = null) -> void:
	if cfg != null:
		config = cfg
	else:
		config = MineGenerationConfig.create_default()
		config.world_seed = seed_value

	var actual_seed: int = config.world_seed

	_height_noise = FastNoiseLite.new()
	_height_noise.seed = actual_seed
	_height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_height_noise.frequency = config.surface_main_frequency
	_height_noise.fractal_octaves = 3

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = actual_seed + 101
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = config.surface_detail_frequency
	_detail_noise.fractal_octaves = 2

	_strata_noise = FastNoiseLite.new()
	_strata_noise.seed = actual_seed + 202
	_strata_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_strata_noise.frequency = config.strata_noise_frequency
	_strata_noise.fractal_octaves = 2

	_color_noise = FastNoiseLite.new()
	_color_noise.seed = actual_seed + 303
	_color_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_color_noise.frequency = config.color_noise_frequency
	_color_noise.fractal_octaves = 2

	deposits = MineDepositField.new(config)


static func from_config(cfg: MineGenerationConfig) -> TerrainGenerator:
	var resolved: MineGenerationConfig = cfg if cfg != null else MineGenerationConfig.create_default()
	return TerrainGenerator.new(resolved.world_seed, resolved)


func get_surface_height(x: float, z: float) -> float:
	var h_main: float = _height_noise.get_noise_2d(x, z) * config.surface_main_amplitude
	var h_fine: float = _detail_noise.get_noise_2d(x, z) * config.surface_detail_amplitude
	var raw_height: float = clampf(
		config.surface_base_height + h_main + h_fine,
		config.surface_min_height,
		config.surface_max_height
	)

	# Assise nivelée en périphérie pour que les 4 murs d'enceinte reposent proprement sur le sol
	var wall_level: float = config.wall_level_height
	var edge_dist: float = maxf(absf(x), absf(z))
	if edge_dist >= config.enclosure_half_extent - 2.0:
		raw_height = wall_level
	elif edge_dist > config.enclosure_half_extent - 9.5:
		var edge_t: float = (edge_dist - (config.enclosure_half_extent - 9.5)) / 7.5
		var smooth_edge: float = edge_t * edge_t * (3.0 - 2.0 * edge_t)
		raw_height = lerpf(raw_height, wall_level, smooth_edge)

	# Parvis plat devant la Trémie Murale des Geôliers (mur Nord)
	var dx: float = x - config.chute_forecourt_center.x
	var dz: float = z - config.chute_forecourt_center.z
	var dist_chute: float = sqrt(dx * dx + dz * dz)
	if dist_chute <= config.chute_flat_radius:
		return wall_level
	if dist_chute < config.chute_blend_radius:
		var blend_span: float = maxf(0.001, config.chute_blend_radius - config.chute_flat_radius)
		var t: float = (dist_chute - config.chute_flat_radius) / blend_span
		var smooth_t: float = t * t * (3.0 - 2.0 * t)
		return lerpf(wall_level, raw_height, smooth_t)

	# Plateforme nivelée sous et autour de la Cabane de refuge (angle Sud-Est)
	var cdx: float = x - GameConfig.CABIN_POSITION.x
	var cdz: float = z - GameConfig.CABIN_POSITION.z
	var dist_cabin: float = sqrt(cdx * cdx + cdz * cdz)
	if dist_cabin <= GameConfig.CABIN_FLAT_RADIUS:
		# Légère dépression (-0.45 m) strictement sous le plancher intérieur de la cabane
		# (cachée dans le socle béton) : garantit qu'aucun voxel ne déborde à l'intérieur ni devant le porche.
		var cos_y: float = cos(GameConfig.CABIN_YAW)
		var sin_y: float = sin(GameConfig.CABIN_YAW)
		var lx_signed: float = cdx * cos_y - cdz * sin_y
		var lz_signed: float = cdx * sin_y + cdz * cos_y
		var lx: float = absf(lx_signed)
		if lx < 3.15 and lz_signed > -3.50 and lz_signed < 3.70:
			var tx: float = clampf((3.15 - lx) / 0.55, 0.0, 1.0)
			var tz_front: float = clampf((lz_signed - (-3.50)) / 0.55, 0.0, 1.0)
			var tz_back: float = clampf((3.70 - lz_signed) / 0.55, 0.0, 1.0)
			var recess: float = minf(tx, minf(tz_front, tz_back))
			return wall_level - 0.45 * recess
		return wall_level
	if dist_cabin < GameConfig.CABIN_BLEND_RADIUS:
		var ct: float = (dist_cabin - GameConfig.CABIN_FLAT_RADIUS) / (GameConfig.CABIN_BLEND_RADIUS - GameConfig.CABIN_FLAT_RADIUS)
		var smooth_ct: float = ct * ct * (3.0 - 2.0 * ct)
		return lerpf(wall_level, raw_height, smooth_ct)

	return raw_height


func gather_caves_for_chunk(coord: Vector3i) -> Dictionary:
	return deposits.gather_caves_for_chunk(coord)


func gather_caves_for_aabb(aabb_min: Vector3, aabb_max: Vector3) -> Dictionary:
	return deposits.gather_caves_for_aabb(aabb_min, aabb_max)


func sample_initial_density_cached(
	world_pos: Vector3,
	surface_y: float,
	cave_cache: Dictionary
) -> float:
	# Convention : density < 0 = solide, density > 0 = air
	var signed_dist: float = (world_pos.y - surface_y) / config.voxel_size
	var base_density: float = clampf(signed_dist, config.density_min, config.density_max)
	if base_density >= config.iso_level:
		return base_density

	return deposits.sample_cave_density_with_cache(
		world_pos,
		surface_y,
		base_density,
		is_protected_zone(world_pos),
		cave_cache
	)


func sample_initial_density_with_surface(world_pos: Vector3, surface_y: float) -> float:
	# Convention : density < 0 = solide, density > 0 = air
	var signed_dist: float = (world_pos.y - surface_y) / config.voxel_size
	var base_density: float = clampf(signed_dist, config.density_min, config.density_max)
	if base_density >= config.iso_level:
		return base_density

	return deposits.sample_cave_density(
		world_pos,
		surface_y,
		base_density,
		is_protected_zone(world_pos)
	)


func sample_initial_density(world_pos: Vector3) -> float:
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)
	return sample_initial_density_with_surface(world_pos, surface_y)


func is_chute_protected(world_pos: Vector3) -> bool:
	if world_pos.y < config.chute_protected_min_y:
		return false
	var dx: float = world_pos.x - config.chute_forecourt_center.x
	var dz: float = world_pos.z - config.chute_forecourt_center.z
	return (dx * dx + dz * dz) <= (config.chute_protected_radius * config.chute_protected_radius)


func is_cabin_protected(world_pos: Vector3) -> bool:
	if world_pos.y < GameConfig.CABIN_PROTECTED_MIN_Y:
		return false
	var dx: float = world_pos.x - GameConfig.CABIN_POSITION.x
	var dz: float = world_pos.z - GameConfig.CABIN_POSITION.z
	return (dx * dx + dz * dz) <= (GameConfig.CABIN_PROTECTED_RADIUS * GameConfig.CABIN_PROTECTED_RADIUS)


func is_protected_zone(world_pos: Vector3) -> bool:
	return is_chute_protected(world_pos) or is_cabin_protected(world_pos)


func get_effective_depth(world_pos: Vector3) -> float:
	var undulation: float = _strata_noise.get_noise_3d(
		world_pos.x,
		world_pos.y * 0.5,
		world_pos.z
	) * config.strata_undulation_amplitude
	return world_pos.y + undulation


func get_layer_for_effective_depth(effective_y: float) -> int:
	if effective_y <= config.bedrock_y:
		return StrataData.LayerId.BEDROCK
	if effective_y <= config.granite_max_depth:
		return StrataData.LayerId.COBALT_BASALT
	if effective_y <= config.limestone_max_depth:
		return StrataData.LayerId.DEEP_GRANITE
	if effective_y <= config.dirt_max_depth:
		return StrataData.LayerId.LIMESTONE
	return StrataData.LayerId.DIRT


func get_layer_at(world_pos: Vector3) -> int:
	if world_pos.y <= config.bedrock_y:
		return StrataData.LayerId.BEDROCK
	var surface_y: float = get_surface_height(world_pos.x, world_pos.z)
	if world_pos.y >= surface_y - 0.7:
		return StrataData.LayerId.GRASS
	return get_layer_for_effective_depth(get_effective_depth(world_pos))


func get_hardness_at(world_pos: Vector3) -> int:
	# Empêche de creuser sous les fondations des murs d'enceinte ou à travers le socle bedrock
	if absf(world_pos.x) >= config.playable_half_extent or absf(world_pos.z) >= config.playable_half_extent:
		return 999
	if world_pos.y <= config.bedrock_y + config.voxel_size:
		return 999
	if is_protected_zone(world_pos):
		return 999
	var layer_id: int = get_layer_for_effective_depth(get_effective_depth(world_pos))
	return StrataData.get_hardness_for_layer(layer_id)


func sample_voxel_resources(world_pos: Vector3, surface_y: float = INF) -> Dictionary:
	var actual_surf_y: float = surface_y if not is_inf(surface_y) else get_surface_height(world_pos.x, world_pos.z)
	return deposits.sample_voxel_resources(world_pos, actual_surf_y)


func get_surface_color(
	world_pos: Vector3,
	normal: Vector3,
	surface_y: float = INF,
	wear_amount: float = 0.0
) -> Color:
	var n_val: float = (_color_noise.get_noise_3d(world_pos.x, world_pos.y, world_pos.z) + 1.0) * 0.5
	var actual_surf_y: float = surface_y if not is_inf(surface_y) else get_surface_height(world_pos.x, world_pos.z)

	# Dalle de terre/gravier tassé sur le parvis de la Trémie Murale, autour de la Cabane et le long des murs
	var dx: float = world_pos.x - config.chute_forecourt_center.x
	var dz: float = world_pos.z - config.chute_forecourt_center.z
	var dist_chute_sq: float = dx * dx + dz * dz
	var cdx: float = world_pos.x - GameConfig.CABIN_POSITION.x
	var cdz: float = world_pos.z - GameConfig.CABIN_POSITION.z
	var dist_cabin_sq: float = cdx * cdx + cdz * cdz
	var edge_dist: float = maxf(absf(world_pos.x), absf(world_pos.z))
	if world_pos.y >= actual_surf_y - 0.65 and normal.y > 0.52:
		if dist_chute_sq < (config.chute_protected_radius * config.chute_protected_radius) or edge_dist > config.enclosure_half_extent - 2.6:
			var pad_col: Color = Color(0.50, 0.46, 0.41, 0.44).lerp(Color(0.43, 0.40, 0.36, 0.44), n_val)
			return pad_col
		if dist_cabin_sq < (GameConfig.CABIN_PROTECTED_RADIUS * GameConfig.CABIN_PROTECTED_RADIUS):
			var yard_col: Color = Color(0.46, 0.39, 0.31, 0.32).lerp(Color(0.39, 0.33, 0.26, 0.32), n_val)
			return yard_col
		var grass_col: Color = config.color_grass_a.lerp(config.color_grass_b, n_val)
		var slope_t: float = clampf((normal.y - 0.52) / 0.24, 0.0, 1.0)
		var dirt_col: Color = config.color_dirt_a.lerp(config.color_dirt_b, n_val)
		var res_col: Color = dirt_col.lerp(grass_col, slope_t)
		if wear_amount > 0.05:
			res_col = res_col.lerp(dirt_col, clampf(wear_amount * 1.2, 0.0, 1.0))
		res_col.a = 0.0
		return res_col

	# Couches géologiques souterraines avec transitions douces (Terre -> Calcaire -> Ardoise #1E2024 -> Basalte)
	if world_pos.y <= config.bedrock_y + config.voxel_size:
		return config.color_bedrock

	var eff_y: float = get_effective_depth(world_pos)
	var c_dirt: Color = config.color_dirt_a.lerp(config.color_dirt_b, n_val)
	var c_lime: Color = config.color_limestone_a.lerp(config.color_limestone_b, n_val)
	var c_slate: Color = config.color_slate_rock_a.lerp(config.color_slate_rock_b, n_val)
	var c_basalt: Color = config.color_deep_basalt_a.lerp(config.color_deep_basalt_b, n_val)

	var base_rock: Color = c_basalt
	if eff_y > config.dirt_max_depth + 1.2:
		base_rock = c_dirt
	elif eff_y > config.dirt_max_depth - 1.2:
		var t_dirt: float = (eff_y - (config.dirt_max_depth - 1.2)) / 2.4
		base_rock = c_lime.lerp(c_dirt, clampf(t_dirt, 0.0, 1.0))
	elif eff_y > config.limestone_max_depth + 1.4:
		base_rock = c_lime
	elif eff_y > config.limestone_max_depth - 1.4:
		var t_lime: float = (eff_y - (config.limestone_max_depth - 1.4)) / 2.8
		base_rock = c_slate.lerp(c_lime, clampf(t_lime, 0.0, 1.0))
	elif eff_y > config.granite_max_depth + 1.6:
		base_rock = c_slate
	elif eff_y > config.granite_max_depth - 1.6:
		var t_gran: float = (eff_y - (config.granite_max_depth - 1.6)) / 3.2
		base_rock = c_basalt.lerp(c_slate, clampf(t_gran, 0.0, 1.0))

	return deposits.apply_deposit_color(base_rock, world_pos, actual_surf_y, normal)
