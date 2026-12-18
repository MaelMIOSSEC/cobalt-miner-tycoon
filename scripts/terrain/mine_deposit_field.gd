class_name MineDepositField
extends RefCounted

## Champ géologique 3D déterministe :
## - Réseau de grottes inspiré de Minecraft 1.7 (MapGenCaves) : galeries sinueuses
##   en courbes de marche aléatoire, effilement sinusoïdal aux extrémités,
##   bifurcations en T, salles circulaires centrales et sol plat praticable (dy > -0.65).
## - Indexation spatiale O(1) par chunk + tableaux plats Packed*Array pour 60 FPS sur Intel UHD.
## - Données de concentration en cobalt brut et en gangue/impuretés (pour dig_sphere).

enum DepositType {
	ROCK = 0,
	GANGUE = 1,
	COBALT = 2,
	MIXED_COBALT_GANGUE = 3,
}

var _empty_indices: PackedInt32Array = PackedInt32Array()

var config: MineGenerationConfig

var _cobalt_vein_noise: FastNoiseLite
var _cobalt_cluster_noise: FastNoiseLite
var _gangue_noise: FastNoiseLite
var _cave_warp_noise: FastNoiseLite

# Primitives de grottes stockées en tableaux plats (zéro lookup Dictionary en boucle serrée)
var _room_centers: PackedVector3Array = PackedVector3Array()
var _room_r_xz: PackedFloat32Array = PackedFloat32Array()
var _room_r_y: PackedFloat32Array = PackedFloat32Array()

var _seg_a: PackedVector3Array = PackedVector3Array()
var _seg_b: PackedVector3Array = PackedVector3Array()
var _seg_r_xz: PackedFloat32Array = PackedFloat32Array()
var _seg_r_y: PackedFloat32Array = PackedFloat32Array()
var _seg_min: PackedVector3Array = PackedVector3Array()
var _seg_max: PackedVector3Array = PackedVector3Array()

# Index spatial par coordonnée de chunk (Vector3i -> PackedInt32Array)
var _chunk_rooms: Dictionary = {}
var _chunk_segments: Dictionary = {}


func _init(cfg: MineGenerationConfig) -> void:
	config = cfg if cfg != null else MineGenerationConfig.create_default()
	var base_seed: int = config.world_seed

	_cobalt_vein_noise = FastNoiseLite.new()
	_cobalt_vein_noise.seed = base_seed + 409
	_cobalt_vein_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cobalt_vein_noise.frequency = config.cobalt_vein_frequency
	_cobalt_vein_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_cobalt_vein_noise.fractal_octaves = 2

	_cobalt_cluster_noise = FastNoiseLite.new()
	_cobalt_cluster_noise.seed = base_seed + 613
	_cobalt_cluster_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cobalt_cluster_noise.frequency = config.cobalt_cluster_frequency
	_cobalt_cluster_noise.fractal_octaves = 2

	_gangue_noise = FastNoiseLite.new()
	_gangue_noise.seed = base_seed + 827
	_gangue_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_gangue_noise.frequency = config.gangue_noise_frequency
	_gangue_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_gangue_noise.fractal_octaves = 2

	# Micro-relief rocheux très discret (1 octave lisse) sur les parois des tunnels
	_cave_warp_noise = FastNoiseLite.new()
	_cave_warp_noise.seed = base_seed + 1151
	_cave_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cave_warp_noise.frequency = 0.16
	_cave_warp_noise.fractal_octaves = 1

	if config.enable_caves:
		_build_minecraft_17_caves()


func _build_minecraft_17_caves() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(hash(Vector2i(config.world_seed, 1707)))

	var limit_xz: float = maxf(10.0, config.playable_half_extent - config.cave_wall_margin)
	var min_y: float = config.bedrock_y + config.cave_bedrock_margin + 2.5
	var max_y: float = -maxf(9.5, config.cave_min_depth_below_surface + 2.0)
	if min_y >= max_y:
		return

	var system_count: int = maxi(1, config.cave_system_count)
	var depth_span: float = max_y - min_y

	# Répartit les réseaux de grottes sur tous les paliers de profondeur (calcaire -> granit -> basalte)
	for s_idx: int in range(system_count):
		var band_t0: float = float(s_idx) / float(system_count)
		var band_t1: float = float(s_idx + 1) / float(system_count)
		var sy: float = max_y - rng.randf_range(band_t0, band_t1) * depth_span
		var sx: float = rng.randf_range(-limit_xz + 6.0, limit_xz - 6.0)
		var sz: float = rng.randf_range(-limit_xz + 6.0, limit_xz - 6.0)

		# Évite de démarrer directement sous le parvis protégé de la Trémie Nord
		var dx_chute: float = sx - config.chute_forecourt_center.x
		var dz_chute: float = sz - config.chute_forecourt_center.z
		if (dx_chute * dx_chute + dz_chute * dz_chute) < pow(config.chute_protected_radius + 4.0, 2.0) and sy > -16.0:
			sz += 14.0

		var tunnel_count: int = 1 + rng.randi_range(0, 2)

		# Salle circulaire centrale typique de Minecraft 1.7 (generateLargeCaveNode)
		if rng.randf() < config.cave_hub_room_chance:
			var hub_r: float = rng.randf_range(config.cave_hub_min_radius, config.cave_hub_max_radius)
			_register_hub_room(Vector3(sx, sy, sz), hub_r, hub_r * 0.62)
			tunnel_count += rng.randi_range(1, 2)

		for _t_i: int in range(tunnel_count):
			var yaw: float = rng.randf_range(0.0, TAU)
			var pitch: float = rng.randf_range(-0.22, 0.22)
			var base_width: float = rng.randf_range(config.cave_tunnel_min_width, config.cave_tunnel_max_width)
			if rng.randf() < 0.14:
				base_width *= rng.randf_range(1.15, 1.38)
			var max_steps: int = rng.randi_range(config.cave_tunnel_min_steps, config.cave_tunnel_max_steps)
			_carve_mc17_tunnel(
				rng,
				Vector3(sx, sy, sz),
				base_width,
				yaw,
				pitch,
				0,
				max_steps,
				0.86,
				true,
				limit_xz,
				min_y,
				max_y
			)


func _carve_mc17_tunnel(
	rng: RandomNumberGenerator,
	start_pos: Vector3,
	base_width: float,
	start_yaw: float,
	start_pitch: float,
	step_start: int,
	max_steps: int,
	y_scale: float,
	can_branch: bool,
	limit_xz: float,
	min_y: float,
	max_y: float
) -> void:
	var pos: Vector3 = start_pos
	var yaw: float = start_yaw
	var pitch: float = start_pitch
	var yaw_vel: float = 0.0
	var pitch_vel: float = 0.0

	var steep_damp: float = 0.90 if rng.randi_range(0, 5) == 0 else 0.70
	var branch_step: int = -1
	if can_branch and max_steps >= 8 and rng.randf() < config.cave_branch_chance:
		branch_step = rng.randi_range(floori(float(max_steps) * 0.25), floori(float(max_steps) * 0.75))

	var step_len: float = config.cave_tunnel_step_length

	for step: int in range(step_start, max_steps):
		# Signature Minecraft 1.7 : rayon modulé par sin(t * PI) (effilement naturel aux extrémités)
		var t_len: float = float(step) / float(maxi(1, max_steps))
		var r_xz: float = 1.15 + sin(t_len * PI) * base_width
		var r_y: float = r_xz * y_scale

		var cos_p: float = cos(pitch)
		var sin_p: float = sin(pitch)
		var next_pos: Vector3 = pos + Vector3(cos(yaw) * cos_p, sin_p, sin(yaw) * cos_p) * step_len

		# Courbe doucement vers l'intérieur si le tunnel approche des murs d'enceinte ou limites Y
		if absf(next_pos.x) > limit_xz - 4.0 or absf(next_pos.z) > limit_xz - 4.0:
			var to_center: float = atan2(-pos.z, -pos.x)
			yaw = lerp_angle(yaw, to_center, 0.28)
		if next_pos.y > max_y - 2.0:
			pitch -= 0.14
		elif next_pos.y < min_y + 3.0:
			pitch += 0.14

		# Amortissement angulaire caractéristique de MapGenCaves (courbes en S fluides)
		pitch = clampf(pitch * steep_damp + pitch_vel * 0.12, -0.58, 0.58)
		yaw += yaw_vel * 0.12
		pitch_vel = pitch_vel * 0.85 + (rng.randf() - rng.randf()) * rng.randf() * 1.4
		yaw_vel = yaw_vel * 0.75 + (rng.randf() - rng.randf()) * rng.randf() * 2.8

		if absf(next_pos.x) < limit_xz and absf(next_pos.z) < limit_xz and next_pos.y > min_y and next_pos.y < max_y:
			_register_tunnel_segment(pos, next_pos, r_xz, r_y)

		# Bifurcation en T typique de Minecraft 1.7
		if can_branch and step == branch_step and base_width > 0.95:
			_carve_mc17_tunnel(
				rng,
				next_pos,
				rng.randf_range(0.65, 1.15),
				yaw - PI * 0.5,
				pitch * 0.35,
				step,
				max_steps,
				0.88,
				false,
				limit_xz,
				min_y,
				max_y
			)
			_carve_mc17_tunnel(
				rng,
				next_pos,
				rng.randf_range(0.65, 1.15),
				yaw + PI * 0.5,
				pitch * 0.35,
				step,
				max_steps,
				0.88,
				false,
				limit_xz,
				min_y,
				max_y
			)
			return

		pos = next_pos


func _register_hub_room(center: Vector3, r_xz: float, r_y: float) -> void:
	var idx: int = _room_centers.size()
	_room_centers.append(center)
	_room_r_xz.append(r_xz)
	_room_r_y.append(r_y)

	var pad: float = config.cave_wall_roughness + 1.8
	var bmin: Vector3 = center - Vector3(r_xz + pad, r_y + pad, r_xz + pad)
	var bmax: Vector3 = center + Vector3(r_xz + pad, r_y + pad, r_xz + pad)
	_index_primitive_in_chunks(_chunk_rooms, idx, bmin, bmax)


func _register_tunnel_segment(a: Vector3, b: Vector3, r_xz: float, r_y: float) -> void:
	var idx: int = _seg_a.size()
	var support_xz: float = r_xz * 1.75 + config.cave_wall_roughness + 1.2
	var support_y: float = r_y * 1.75 + config.cave_wall_roughness + 1.2
	var bmin: Vector3 = Vector3(
		minf(a.x, b.x) - support_xz,
		minf(a.y, b.y) - support_y,
		minf(a.z, b.z) - support_xz
	)
	var bmax: Vector3 = Vector3(
		maxf(a.x, b.x) + support_xz,
		maxf(a.y, b.y) + support_y,
		maxf(a.z, b.z) + support_xz
	)

	_seg_a.append(a)
	_seg_b.append(b)
	_seg_r_xz.append(r_xz)
	_seg_r_y.append(r_y)
	_seg_min.append(bmin)
	_seg_max.append(bmax)

	_index_primitive_in_chunks(_chunk_segments, idx, bmin, bmax)


func _index_primitive_in_chunks(table: Dictionary, idx: int, bmin: Vector3, bmax: Vector3) -> void:
	var cws: float = config.get_chunk_world_size()
	var vs: float = config.voxel_size
	var cx_min: int = floori((bmin.x - vs) / cws)
	var cx_max: int = floori((bmax.x + vs) / cws)
	var cy_min: int = floori((bmin.y - vs) / cws)
	var cy_max: int = floori((bmax.y + vs) / cws)
	var cz_min: int = floori((bmin.z - vs) / cws)
	var cz_max: int = floori((bmax.z + vs) / cws)

	for cx: int in range(cx_min, cx_max + 1):
		for cy: int in range(cy_min, cy_max + 1):
			for cz: int in range(cz_min, cz_max + 1):
				var key: Vector3i = Vector3i(cx, cy, cz)
				if table.has(key):
					var arr: PackedInt32Array = table[key] as PackedInt32Array
					arr.append(idx)
					table[key] = arr
				else:
					var new_arr: PackedInt32Array = PackedInt32Array()
					new_arr.append(idx)
					table[key] = new_arr


func gather_caves_for_chunk(coord: Vector3i) -> Dictionary:
	return {
		"rooms": _chunk_rooms.get(coord, _empty_indices) as PackedInt32Array,
		"segments": _chunk_segments.get(coord, _empty_indices) as PackedInt32Array,
	}


func gather_caves_for_aabb(aabb_min: Vector3, _aabb_max: Vector3) -> Dictionary:
	var cws: float = config.get_chunk_world_size()
	var coord: Vector3i = Vector3i(
		floori((aabb_min.x + 0.01) / cws),
		floori((aabb_min.y + 0.01) / cws),
		floori((aabb_min.z + 0.01) / cws)
	)
	return gather_caves_for_chunk(coord)


func _compute_safety_envelope(world_pos: Vector3, surface_y: float, is_protected: bool) -> float:
	if not config.enable_caves or is_protected:
		return 0.0

	var depth: float = surface_y - world_pos.y
	if depth < config.cave_min_depth_below_surface:
		return 0.0

	var min_cave_y: float = config.bedrock_y + config.cave_bedrock_margin
	if world_pos.y <= min_cave_y:
		return 0.0

	var wall_limit: float = config.playable_half_extent - config.cave_wall_margin
	var max_xz: float = maxf(absf(world_pos.x), absf(world_pos.z))
	if max_xz >= wall_limit:
		return 0.0

	var depth_span: float = maxf(1.0, config.cave_full_depth_below_surface - config.cave_min_depth_below_surface)
	var top_fade: float = smoothstep(0.0, 1.0, clampf((depth - config.cave_min_depth_below_surface) / depth_span, 0.0, 1.0))
	var bottom_fade: float = smoothstep(0.0, 1.0, clampf((world_pos.y - min_cave_y) / 4.5, 0.0, 1.0))
	var edge_fade: float = smoothstep(0.0, 1.0, clampf((wall_limit - max_xz) / 4.5, 0.0, 1.0))
	return top_fade * bottom_fade * edge_fade


func _warp_cave_point(world_pos: Vector3) -> Vector3:
	var rough: float = config.cave_wall_roughness
	if rough <= 0.001:
		return world_pos
	var wx: float = _cave_warp_noise.get_noise_3d(world_pos.x, world_pos.y, world_pos.z) * rough
	var wy: float = _cave_warp_noise.get_noise_3d(world_pos.x + 31.7, world_pos.y, world_pos.z + 19.3) * (rough * 0.35)
	var wz: float = _cave_warp_noise.get_noise_3d(world_pos.x - 23.1, world_pos.y + 17.5, world_pos.z) * rough
	return Vector3(world_pos.x + wx, world_pos.y + wy, world_pos.z + wz)


func _smooth_min(a: float, b: float, k: float) -> float:
	var h: float = maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


func _smooth_max(a: float, b: float, k: float) -> float:
	var h: float = maxf(k - absf(a - b), 0.0) / k
	return maxf(a, b) + h * h * k * 0.25


func _eval_mc17_ellipsoid_sdf(dx: float, dy: float, dz: float) -> float:
	# Classique Minecraft 1.7 : ellipsoïde + coupe horizontale du sol à dy = -0.65 (sol plat praticable)
	var ell_d: float = (1.0 - sqrt(dx * dx + dy * dy + dz * dz)) * 3.0
	var floor_d: float = (dy + 0.65) * 3.2
	return _smooth_min(ell_d, floor_d, 0.35)


func sample_cave_density_with_cache(
	world_pos: Vector3,
	surface_y: float,
	base_density: float,
	is_protected: bool,
	cave_cache: Dictionary
) -> float:
	var room_ids: PackedInt32Array = cave_cache["rooms"] as PackedInt32Array
	var seg_ids: PackedInt32Array = cave_cache["segments"] as PackedInt32Array
	if room_ids.is_empty() and seg_ids.is_empty():
		return base_density

	var env: float = _compute_safety_envelope(world_pos, surface_y, is_protected)
	if env <= 0.001:
		return base_density

	var p: Vector3 = _warp_cave_point(world_pos)
	var best_sdf: float = config.density_min

	for i: int in range(room_ids.size()):
		var r_idx: int = room_ids[i]
		var center: Vector3 = _room_centers[r_idx]
		var rx: float = _room_r_xz[r_idx]
		var ry: float = _room_r_y[r_idx]
		var dx: float = (p.x - center.x) / rx
		var dy: float = (p.y - center.y) / ry
		var dz: float = (p.z - center.z) / rx
		if dx * dx + dy * dy + dz * dz > 3.2:
			continue
		var r_sdf: float = _eval_mc17_ellipsoid_sdf(dx, dy, dz)
		best_sdf = _smooth_max(best_sdf, r_sdf, 0.40)

	for i: int in range(seg_ids.size()):
		var s_idx: int = seg_ids[i]
		var smin: Vector3 = _seg_min[s_idx]
		var smax: Vector3 = _seg_max[s_idx]
		if (
			p.x < smin.x or p.x > smax.x
			or p.y < smin.y or p.y > smax.y
			or p.z < smin.z or p.z > smax.z
		):
			continue
		var a: Vector3 = _seg_a[s_idx]
		var b: Vector3 = _seg_b[s_idx]
		var ab: Vector3 = b - a
		var ab_len_sq: float = ab.length_squared()
		var t: float = clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0) if ab_len_sq > 0.0001 else 0.0
		var q: Vector3 = a + ab * t
		var rx: float = _seg_r_xz[s_idx]
		var ry: float = _seg_r_y[s_idx]
		var dx: float = (p.x - q.x) / rx
		var dy: float = (p.y - q.y) / ry
		var dz: float = (p.z - q.z) / rx
		if dx * dx + dy * dy + dz * dz > 3.2:
			continue
		var s_sdf: float = _eval_mc17_ellipsoid_sdf(dx, dy, dz)
		best_sdf = _smooth_max(best_sdf, s_sdf, 0.40)

	var clamped_cave: float = clampf(best_sdf, config.density_min, config.density_max)
	var masked_cave: float = lerpf(config.density_min, clamped_cave, env)
	return maxf(base_density, masked_cave)


func sample_cave_density(
	world_pos: Vector3,
	surface_y: float,
	base_density: float,
	is_protected: bool
) -> float:
	if not config.enable_caves:
		return base_density
	var cws: float = config.get_chunk_world_size()
	var coord: Vector3i = Vector3i(
		floori(world_pos.x / cws),
		floori(world_pos.y / cws),
		floori(world_pos.z / cws)
	)
	var cache: Dictionary = gather_caves_for_chunk(coord)
	return sample_cave_density_with_cache(world_pos, surface_y, base_density, is_protected, cache)


func find_nearest_room_center(origin: Vector3, max_radius: float) -> Vector3:
	if not config.enable_caves:
		return Vector3(0.0, -18.0, 0.0)

	var best_pos: Vector3 = Vector3(0.0, -18.0, 0.0)
	var best_dist_sq: float = max_radius * max_radius
	var found: bool = false

	# Priorité aux salles circulaires centrales (hubs) puis aux galeries
	for i: int in range(_room_centers.size()):
		var c: Vector3 = _room_centers[i]
		var d_sq: float = c.distance_squared_to(origin)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_pos = c
			found = true

	if found:
		return best_pos

	for i: int in range(_seg_a.size()):
		if _seg_r_xz[i] < 1.6:
			continue
		var mid: Vector3 = (_seg_a[i] + _seg_b[i]) * 0.5
		var d_sq: float = mid.distance_squared_to(origin)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_pos = mid
			found = true

	if found:
		return best_pos

	if _seg_a.size() > 0:
		return (_seg_a[0] + _seg_b[0]) * 0.5
	return best_pos


func sample_cobalt_concentration(world_pos: Vector3, surface_y: float) -> float:
	if world_pos.y <= config.bedrock_y + config.voxel_size:
		return 0.0

	var depth: float = surface_y - world_pos.y
	if depth < config.cobalt_min_depth_below_surface:
		return 0.0

	var depth_span: float = maxf(1.0, config.cobalt_peak_depth - config.cobalt_min_depth_below_surface)
	var depth_t: float = clampf((depth - config.cobalt_min_depth_below_surface) / depth_span, 0.0, 1.0)

	var ridge: float = 1.0 - absf(_cobalt_vein_noise.get_noise_3d(world_pos.x, world_pos.y * 1.35, world_pos.z))
	var cluster: float = (_cobalt_cluster_noise.get_noise_3d(world_pos.x, world_pos.y * 0.8, world_pos.z) + 1.0) * 0.5
	var vein_signal: float = ridge * (0.62 + cluster * 0.38)

	var threshold: float = lerpf(config.cobalt_shallow_threshold, config.cobalt_deep_threshold, depth_t)
	if vein_signal <= threshold:
		return 0.0

	var denom: float = maxf(0.05, 1.0 - threshold)
	var conc: float = clampf((vein_signal - threshold) / denom, 0.0, 1.0)
	var entry_fade: float = clampf((depth - config.cobalt_min_depth_below_surface) / 3.0, 0.25, 1.0)
	return conc * entry_fade


func sample_gangue_concentration(world_pos: Vector3, surface_y: float, cobalt_conc: float = -1.0) -> float:
	if world_pos.y <= config.bedrock_y + config.voxel_size:
		return 0.0

	var depth: float = surface_y - world_pos.y
	if depth < config.gangue_min_depth_below_surface:
		return 0.0

	var actual_cobalt: float = cobalt_conc if cobalt_conc >= 0.0 else sample_cobalt_concentration(world_pos, surface_y)
	var g_raw: float = (_gangue_noise.get_noise_3d(world_pos.x, world_pos.y, world_pos.z) + 1.0) * 0.5
	var depth_t: float = clampf(depth / maxf(1.0, config.cobalt_peak_depth), 0.0, 1.0)

	var pocket_gangue: float = 0.0
	if g_raw > config.gangue_threshold:
		var denom: float = maxf(0.05, 1.0 - config.gangue_threshold)
		pocket_gangue = clampf((g_raw - config.gangue_threshold) / denom, 0.0, 1.0)

	var halo_gangue: float = actual_cobalt * (0.28 + g_raw * 0.32)
	var depth_scale: float = lerpf(config.gangue_shallow_ratio, config.gangue_deep_ratio, depth_t)
	return clampf(maxf(pocket_gangue, halo_gangue) * depth_scale, 0.0, 1.0)


func sample_voxel_resources(world_pos: Vector3, surface_y: float) -> Dictionary:
	var depth: float = maxf(0.0, surface_y - world_pos.y)
	var cobalt_conc: float = sample_cobalt_concentration(world_pos, surface_y)
	var gangue_conc: float = sample_gangue_concentration(world_pos, surface_y, cobalt_conc)

	var depth_span: float = maxf(1.0, config.cobalt_peak_depth - config.cobalt_min_depth_below_surface)
	var depth_t: float = clampf((depth - config.cobalt_min_depth_below_surface) / depth_span, 0.0, 1.0)
	var richness_mult: float = lerpf(1.0, config.cobalt_deep_richness_multiplier, depth_t)

	var raw_cobalt: float = cobalt_conc * config.cobalt_yield_per_voxel * richness_mult
	var gangue: float = gangue_conc * config.gangue_yield_per_voxel

	var deposit_type: int = DepositType.ROCK
	if cobalt_conc >= 0.08 and gangue_conc >= 0.18:
		deposit_type = DepositType.MIXED_COBALT_GANGUE
	elif cobalt_conc >= 0.08:
		deposit_type = DepositType.COBALT
	elif gangue_conc >= 0.18:
		deposit_type = DepositType.GANGUE

	return {
		"deposit_type": deposit_type,
		"cobalt_concentration": cobalt_conc,
		"gangue_concentration": gangue_conc,
		"raw_cobalt": raw_cobalt,
		"gangue": gangue,
		"depth": depth,
	}


func apply_deposit_color(base_color: Color, world_pos: Vector3, surface_y: float, normal: Vector3) -> Color:
	if not config.tint_deposits_on_terrain:
		return base_color
	if world_pos.y <= config.bedrock_y + config.voxel_size:
		return base_color

	var depth: float = surface_y - world_pos.y
	if depth < config.gangue_min_depth_below_surface:
		return base_color
	if world_pos.y >= surface_y - 0.65 and normal.y > 0.52:
		return base_color

	var result: Color = base_color
	var cobalt_conc: float = sample_cobalt_concentration(world_pos, surface_y)
	var gangue_conc: float = sample_gangue_concentration(world_pos, surface_y, cobalt_conc)

	if gangue_conc > 0.08:
		var gangue_blend: float = smoothstep(0.08, 0.72, gangue_conc) * 0.58
		result = result.lerp(config.color_gangue_impurity, gangue_blend)

	if cobalt_conc > 0.04:
		var vein_blend: float = smoothstep(0.04, 0.42, cobalt_conc)
		var core_blend: float = smoothstep(0.45, 0.90, cobalt_conc)
		var cobalt_col: Color = config.color_cobalt_vein.lerp(config.color_cobalt_core, core_blend)
		result = result.lerp(cobalt_col, vein_blend)

	result.a = base_color.a
	return result
