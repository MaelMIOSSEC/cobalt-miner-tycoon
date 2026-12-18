class_name CaveDetailSpawner
extends Node3D

## Micro-décors procéduraux pour les grottes et galeries (MultiMeshInstance3D) :
## - Cailloux anguleux et blocs d'éboulis sur les sols plats, teintés selon la strate locale
## - Stalactites sculptées suspendues aux plafonds voûtés des grottes
## - Touffes de petits champignons ambrés en bord de galerie (émissif doux sans lumière dynamique)
## - Coussinets de mousse (grottes hautes) ou stalagmites sombres (grottes profondes)
## Zéro collision, ombres désactivées, et masquage automatique dès que le sol ou plafond est creusé.

var _terrain: TerrainManager
var _pebble_mesh: ArrayMesh
var _moss_mesh: ArrayMesh
var _spike_mesh: ArrayMesh
var _stalactite_mesh: ArrayMesh
var _mushroom_mesh: ArrayMesh
var _mat_matte: StandardMaterial3D
var _mat_deep: StandardMaterial3D
var _mat_mushroom: StandardMaterial3D

var _populated_chunks: Dictionary = {} # Vector3i -> true
var _chunk_records: Dictionary = {}    # Vector3i -> Dictionary (nodes + instance entries)


func setup(terrain: TerrainManager) -> void:
	clear_all()
	_terrain = terrain
	if _terrain == null:
		return

	_setup_shared_resources()

	for coord: Vector3i in _terrain.get_loaded_chunk_coords():
		_populate_chunk(coord)

	if not _terrain.chunk_created.is_connected(_on_chunk_created):
		_terrain.chunk_created.connect(_on_chunk_created)
	if not _terrain.terrain_modified.is_connected(_on_terrain_modified):
		_terrain.terrain_modified.connect(_on_terrain_modified)


func clear_all() -> void:
	if _terrain != null:
		if _terrain.chunk_created.is_connected(_on_chunk_created):
			_terrain.chunk_created.disconnect(_on_chunk_created)
		if _terrain.terrain_modified.is_connected(_on_terrain_modified):
			_terrain.terrain_modified.disconnect(_on_terrain_modified)

	for rec_var: Variant in _chunk_records.values():
		var rec: Dictionary = rec_var as Dictionary
		var nodes: Array = rec["nodes"] as Array
		for n_var: Variant in nodes:
			if is_instance_valid(n_var):
				(n_var as Node).queue_free()
	_chunk_records.clear()
	_populated_chunks.clear()


func _setup_shared_resources() -> void:
	if _pebble_mesh == null:
		_pebble_mesh = _build_pebble_mesh()
	if _moss_mesh == null:
		_moss_mesh = _build_moss_cushion_mesh()
	if _spike_mesh == null:
		_spike_mesh = _build_rock_spike_mesh()
	if _stalactite_mesh == null:
		_stalactite_mesh = _build_stalactite_mesh()
	if _mushroom_mesh == null:
		_mushroom_mesh = _build_mushroom_cluster_mesh()

	if _mat_matte == null:
		_mat_matte = StandardMaterial3D.new()
		_mat_matte.vertex_color_use_as_albedo = true
		_mat_matte.roughness = 0.88
		_mat_matte.metallic = 0.04

	if _mat_deep == null:
		_mat_deep = StandardMaterial3D.new()
		_mat_deep.vertex_color_use_as_albedo = true
		_mat_deep.roughness = 0.56
		_mat_deep.metallic = 0.14

	if _mat_mushroom == null:
		_mat_mushroom = StandardMaterial3D.new()
		_mat_mushroom.vertex_color_use_as_albedo = true
		_mat_mushroom.roughness = 0.64
		_mat_mushroom.metallic = 0.02
		_mat_mushroom.emission_enabled = true
		_mat_mushroom.emission = Color(0.92, 0.66, 0.22)
		_mat_mushroom.emission_energy_multiplier = 0.24


func _on_chunk_created(coord: Vector3i) -> void:
	_populate_chunk(coord)


func _populate_chunk(coord: Vector3i) -> void:
	if _populated_chunks.has(coord) or _terrain == null:
		return
	var cfg: MineGenerationConfig = _terrain.get_config()
	if cfg != null and not cfg.enable_cave_details:
		return
	if not _terrain.chunk_has_cave_surface(coord):
		return

	_populated_chunks[coord] = true

	var chunk_size_m: float = _terrain.get_chunk_world_size()
	var world_seed: int = cfg.world_seed if cfg != null else GameConfig.WORLD_SEED
	var bedrock_y: float = cfg.bedrock_y if cfg != null else GameConfig.BEDROCK_Y
	var playable_half: float = cfg.playable_half_extent if cfg != null else GameConfig.PLAYABLE_HALF_EXTENT
	var limit: float = playable_half - 1.8

	var chunk_origin: Vector3 = Vector3(
		float(coord.x) * chunk_size_m,
		float(coord.y) * chunk_size_m,
		float(coord.z) * chunk_size_m
	)
	var chunk_mid_y: float = chunk_origin.y + chunk_size_m * 0.5
	var is_deep_biome: bool = chunk_mid_y <= -28.0
	var allow_mushrooms: bool = chunk_mid_y > -46.0

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(hash(Vector4i(coord.x, coord.y, coord.z, world_seed + 6197)))

	var pebble_xforms: Array[Transform3D] = []
	var pebble_cols: Array[Color] = []
	var pebble_anchors: Array[Vector3] = []

	var accent_xforms: Array[Transform3D] = []
	var accent_cols: Array[Color] = []
	var accent_anchors: Array[Vector3] = []

	var stalactite_xforms: Array[Transform3D] = []
	var stalactite_cols: Array[Color] = []
	var stalactite_anchors: Array[Vector3] = []

	var mushroom_xforms: Array[Transform3D] = []
	var mushroom_cols: Array[Color] = []
	var mushroom_anchors: Array[Vector3] = []

	var pebble_target: int = 20
	var accent_target: int = 6 if not is_deep_biome else 7
	var stalactite_target: int = 10
	var mushroom_target: int = 5 if allow_mushrooms else 0

	# 1. Cailloux plats & blocs d'éboulis sur le sol des grottes
	for _i: int in range(pebble_target * 5):
		if pebble_xforms.size() >= pebble_target:
			break
		var cand: Vector3 = chunk_origin + Vector3(
			rng.randf_range(0.5, chunk_size_m - 0.5),
			rng.randf_range(0.5, chunk_size_m - 0.5),
			rng.randf_range(0.5, chunk_size_m - 0.5)
		)
		var snapped: Dictionary = _snap_to_cave_floor(cand, coord, limit, bedrock_y, 0.58)
		if not bool(snapped["valid"]):
			continue

		var fpos: Vector3 = snapped["pos"] as Vector3
		var fnorm: Vector3 = snapped["normal"] as Vector3
		var is_boulder: bool = rng.randf() < 0.24
		var sx: float = rng.randf_range(0.28, 0.52) if is_boulder else rng.randf_range(0.12, 0.30)
		var sy: float = sx * (rng.randf_range(0.55, 0.92) if is_boulder else rng.randf_range(0.32, 0.65))
		var sz: float = sx * rng.randf_range(0.75, 1.32)
		var basis: Basis = _make_surface_basis(fnorm, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz))

		pebble_xforms.append(Transform3D(basis, fpos - fnorm * 0.03))
		pebble_cols.append(_pick_pebble_color(fpos.y, rng, cfg))
		pebble_anchors.append(fpos - fnorm * 0.25)

	# 2. Coussinets de mousse (grottes hautes) ou stalagmites sombres (grottes profondes)
	for _j: int in range(accent_target * 6):
		if accent_xforms.size() >= accent_target:
			break
		var cand: Vector3 = chunk_origin + Vector3(
			rng.randf_range(0.6, chunk_size_m - 0.6),
			rng.randf_range(0.6, chunk_size_m - 0.6),
			rng.randf_range(0.6, chunk_size_m - 0.6)
		)
		var min_ny: float = 0.55 if not is_deep_biome else 0.72
		var snapped: Dictionary = _snap_to_cave_floor(cand, coord, limit, bedrock_y, min_ny)
		if not bool(snapped["valid"]):
			continue

		var fpos: Vector3 = snapped["pos"] as Vector3
		var fnorm: Vector3 = snapped["normal"] as Vector3
		var basis: Basis
		var col: Color
		if not is_deep_biome:
			var rad: float = rng.randf_range(0.24, 0.52)
			var h: float = rng.randf_range(0.05, 0.12)
			basis = _make_surface_basis(fnorm, rng.randf_range(0.0, TAU)).scaled(Vector3(rad, h, rad * rng.randf_range(0.8, 1.25)))
			col = Color(0.14, 0.26, 0.12).lerp(Color(0.24, 0.36, 0.15), rng.randf())
		else:
			var rad: float = rng.randf_range(0.16, 0.30)
			var h: float = rng.randf_range(0.26, 0.64)
			basis = _make_surface_basis(fnorm, rng.randf_range(0.0, TAU)).scaled(Vector3(rad, h, rad))
			col = Color(0.14, 0.16, 0.21).lerp(Color(0.24, 0.27, 0.34), rng.randf())

		accent_xforms.append(Transform3D(basis, fpos - fnorm * 0.03))
		accent_cols.append(col)
		accent_anchors.append(fpos - fnorm * 0.25)

	# 3. Stalactites suspendues aux plafonds voûtés des grottes
	for _k: int in range(stalactite_target * 6):
		if stalactite_xforms.size() >= stalactite_target:
			break
		var cand: Vector3 = chunk_origin + Vector3(
			rng.randf_range(0.7, chunk_size_m - 0.7),
			rng.randf_range(0.7, chunk_size_m - 0.7),
			rng.randf_range(0.7, chunk_size_m - 0.7)
		)
		var snapped: Dictionary = _snap_to_cave_ceiling(cand, coord, limit, bedrock_y, -0.58)
		if not bool(snapped["valid"]):
			continue

		var cpos: Vector3 = snapped["pos"] as Vector3
		var cnorm: Vector3 = snapped["normal"] as Vector3
		# Pend verticalement par gravité (léger suivi de l'inclinaison du plafond)
		var hang_dir: Vector3 = cnorm.lerp(Vector3.DOWN, 0.78).normalized()
		var rad: float = rng.randf_range(0.14, 0.30)
		var length: float = rng.randf_range(0.55, 1.35)
		var basis: Basis = _make_surface_basis(hang_dir, rng.randf_range(0.0, TAU)).scaled(Vector3(rad, length, rad * rng.randf_range(0.82, 1.18)))

		stalactite_xforms.append(Transform3D(basis, cpos - cnorm * 0.12))
		stalactite_cols.append(_pick_stalactite_color(cpos.y, rng, cfg))
		stalactite_anchors.append(cpos - cnorm * 0.28)

	# 4. Petites touffes de champignons ambrés de grotte (sans lumière dynamique)
	for _m: int in range(mushroom_target * 7):
		if mushroom_xforms.size() >= mushroom_target:
			break
		var cand: Vector3 = chunk_origin + Vector3(
			rng.randf_range(0.6, chunk_size_m - 0.6),
			rng.randf_range(0.6, chunk_size_m - 0.6),
			rng.randf_range(0.6, chunk_size_m - 0.6)
		)
		var snapped: Dictionary = _snap_to_cave_floor(cand, coord, limit, bedrock_y, 0.74)
		if not bool(snapped["valid"]):
			continue

		var mpos: Vector3 = snapped["pos"] as Vector3
		var mnorm: Vector3 = snapped["normal"] as Vector3
		var sc: float = rng.randf_range(0.16, 0.29)
		var basis: Basis = _make_surface_basis(mnorm, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc))
		var col: Color = Color(0.98, 0.84, 0.44).lerp(Color(0.92, 0.62, 0.22), rng.randf())

		mushroom_xforms.append(Transform3D(basis, mpos - mnorm * 0.02))
		mushroom_cols.append(col)
		mushroom_anchors.append(mpos - mnorm * 0.25)

	if pebble_xforms.is_empty() and accent_xforms.is_empty() and stalactite_xforms.is_empty() and mushroom_xforms.is_empty():
		return

	var created_nodes: Array[Node] = []
	var groups: Array[Dictionary] = []

	if not pebble_xforms.is_empty():
		var p_pair: Dictionary = _create_multimesh_group(
			"CavePebbles_%d_%d_%d" % [coord.x, coord.y, coord.z],
			_pebble_mesh,
			_mat_matte,
			pebble_xforms,
			pebble_cols,
			pebble_anchors
		)
		created_nodes.append(p_pair["node"] as Node)
		groups.append(p_pair)

	if not accent_xforms.is_empty():
		var accent_mesh: ArrayMesh = _spike_mesh if is_deep_biome else _moss_mesh
		var accent_mat: Material = _mat_deep if is_deep_biome else _mat_matte
		var a_pair: Dictionary = _create_multimesh_group(
			"CaveBiomeAccent_%d_%d_%d" % [coord.x, coord.y, coord.z],
			accent_mesh,
			accent_mat,
			accent_xforms,
			accent_cols,
			accent_anchors
		)
		created_nodes.append(a_pair["node"] as Node)
		groups.append(a_pair)

	if not stalactite_xforms.is_empty():
		var s_mat: Material = _mat_deep if chunk_mid_y <= -48.0 else _mat_matte
		var s_pair: Dictionary = _create_multimesh_group(
			"CaveStalactites_%d_%d_%d" % [coord.x, coord.y, coord.z],
			_stalactite_mesh,
			s_mat,
			stalactite_xforms,
			stalactite_cols,
			stalactite_anchors
		)
		created_nodes.append(s_pair["node"] as Node)
		groups.append(s_pair)

	if not mushroom_xforms.is_empty():
		var m_pair: Dictionary = _create_multimesh_group(
			"CaveMushrooms_%d_%d_%d" % [coord.x, coord.y, coord.z],
			_mushroom_mesh,
			_mat_mushroom,
			mushroom_xforms,
			mushroom_cols,
			mushroom_anchors
		)
		created_nodes.append(m_pair["node"] as Node)
		groups.append(m_pair)

	_chunk_records[coord] = {
		"nodes": created_nodes,
		"groups": groups,
	}


func _create_multimesh_group(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	xforms: Array[Transform3D],
	cols: Array[Color],
	anchors: Array[Vector3]
) -> Dictionary:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()

	var entries: Array[Dictionary] = []
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
		entries.append({
			"idx": i,
			"pos": anchors[i],
			"hidden": false,
		})

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

	return {
		"node": mmi,
		"mm": mm,
		"entries": entries,
	}


func _snap_to_cave_floor(
	start_pos: Vector3,
	expected_coord: Vector3i,
	limit: float,
	bedrock_y: float,
	min_normal_y: float
) -> Dictionary:
	var d0: float = _terrain.get_density_at(start_pos)
	if d0 <= -1.45 or d0 >= 1.45:
		return {"valid": false}

	var vs: float = _terrain.get_voxel_size()
	var cur: Vector3 = start_pos
	var cur_d: float = d0
	var normal: Vector3 = Vector3.UP

	for _step: int in range(4):
		var grad: Vector3 = _sample_density_gradient(cur, vs * 0.65)
		var g_len_sq: float = grad.length_squared()
		if g_len_sq < 0.0001:
			return {"valid": false}
		normal = grad / sqrt(g_len_sq)
		if absf(cur_d) < 0.06:
			break
		cur -= normal * clampf(cur_d * vs * 0.80, -0.90, 0.90)
		cur_d = _terrain.get_density_at(cur)

	if absf(cur_d) > 0.16 or normal.y < min_normal_y:
		return {"valid": false}
	if absf(cur.x) > limit or absf(cur.z) > limit or cur.y <= bedrock_y + 1.5:
		return {"valid": false}

	var cws: float = _terrain.get_chunk_world_size()
	var actual_coord: Vector3i = Vector3i(floori(cur.x / cws), floori(cur.y / cws), floori(cur.z / cws))
	if actual_coord != expected_coord:
		return {"valid": false}

	var surf_y: float = _terrain.get_surface_height(cur.x, cur.z)
	if cur.y > surf_y - 5.5:
		return {"valid": false}

	# Sol solide en dessous + espace libre au-dessus
	if _terrain.get_density_at(cur - normal * 0.40) >= -0.15:
		return {"valid": false}
	if _terrain.get_density_at(cur + normal * 0.45) <= 0.10:
		return {"valid": false}

	return {
		"valid": true,
		"pos": cur,
		"normal": normal,
	}


func _snap_to_cave_ceiling(
	start_pos: Vector3,
	expected_coord: Vector3i,
	limit: float,
	bedrock_y: float,
	max_normal_y: float
) -> Dictionary:
	var d0: float = _terrain.get_density_at(start_pos)
	if d0 <= -1.45 or d0 >= 1.45:
		return {"valid": false}

	var vs: float = _terrain.get_voxel_size()
	var cur: Vector3 = start_pos
	var cur_d: float = d0
	var normal: Vector3 = Vector3.DOWN

	for _step: int in range(4):
		var grad: Vector3 = _sample_density_gradient(cur, vs * 0.65)
		var g_len_sq: float = grad.length_squared()
		if g_len_sq < 0.0001:
			return {"valid": false}
		normal = grad / sqrt(g_len_sq)
		if absf(cur_d) < 0.06:
			break
		cur -= normal * clampf(cur_d * vs * 0.80, -0.90, 0.90)
		cur_d = _terrain.get_density_at(cur)

	# Au plafond, le gradient (solide '-' -> air '+') pointe vers le bas (normal.y < 0)
	if absf(cur_d) > 0.16 or normal.y > max_normal_y:
		return {"valid": false}
	if absf(cur.x) > limit or absf(cur.z) > limit or cur.y <= bedrock_y + 3.0:
		return {"valid": false}

	var cws: float = _terrain.get_chunk_world_size()
	var actual_coord: Vector3i = Vector3i(floori(cur.x / cws), floori(cur.y / cws), floori(cur.z / cws))
	if actual_coord != expected_coord:
		return {"valid": false}

	var surf_y: float = _terrain.get_surface_height(cur.x, cur.z)
	if cur.y > surf_y - 6.5:
		return {"valid": false}

	# Roche solide au-dessus (-normal) + hauteur libre suffisante sous le plafond (+normal / bas)
	if _terrain.get_density_at(cur - normal * 0.42) >= -0.15:
		return {"valid": false}
	if _terrain.get_density_at(cur + Vector3.DOWN * 0.95) <= 0.12:
		return {"valid": false}
	if _terrain.get_density_at(cur + Vector3.DOWN * 2.15) <= 0.08:
		return {"valid": false}

	return {
		"valid": true,
		"pos": cur,
		"normal": normal,
	}


func _pick_pebble_color(y: float, rng: RandomNumberGenerator, cfg: MineGenerationConfig) -> Color:
	var t: float = rng.randf()
	if cfg == null:
		return Color(0.48, 0.39, 0.25).lerp(Color(0.28, 0.24, 0.18), t)
	if y > cfg.dirt_max_depth:
		return Color(0.50, 0.39, 0.24).lerp(Color(0.32, 0.24, 0.15), t)
	if y > cfg.limestone_max_depth:
		return Color(0.56, 0.44, 0.26).lerp(Color(0.38, 0.30, 0.19), t)
	if y > cfg.granite_max_depth:
		var base: Color = cfg.color_slate_rock_a.lerp(cfg.color_slate_rock_b, t)
		if rng.randf() < 0.24:
			return base.lerp(Color(0.45, 0.32, 0.18), 0.45) # Éclat poussière ocre/cuivre
		return base
	return cfg.color_deep_basalt_a.lerp(cfg.color_deep_basalt_b, t)


func _pick_stalactite_color(y: float, rng: RandomNumberGenerator, cfg: MineGenerationConfig) -> Color:
	var t: float = rng.randf()
	if y > -28.0:
		# Ocre-grès chaud accordé aux voûtes sculptées
		return Color(0.52, 0.41, 0.24).lerp(Color(0.36, 0.27, 0.16), t)
	if y > -52.0:
		if cfg != null:
			return cfg.color_slate_rock_a.lerp(cfg.color_slate_rock_b, t)
		return Color(0.26, 0.28, 0.31).lerp(Color(0.16, 0.17, 0.20), t)
	if cfg != null:
		return cfg.color_deep_basalt_a.lerp(cfg.color_deep_basalt_b, t)
	return Color(0.14, 0.16, 0.20).lerp(Color(0.09, 0.11, 0.15), t)


func _sample_density_gradient(pos: Vector3, eps: float) -> Vector3:
	var dx: float = _terrain.get_density_at(pos + Vector3(eps, 0.0, 0.0)) - _terrain.get_density_at(pos - Vector3(eps, 0.0, 0.0))
	var dy: float = _terrain.get_density_at(pos + Vector3(0.0, eps, 0.0)) - _terrain.get_density_at(pos - Vector3(0.0, eps, 0.0))
	var dz: float = _terrain.get_density_at(pos + Vector3(0.0, 0.0, eps)) - _terrain.get_density_at(pos - Vector3(0.0, 0.0, eps))
	return Vector3(dx, dy, dz)


func _make_surface_basis(up_normal: Vector3, yaw: float) -> Basis:
	var up_dir: Vector3 = up_normal.normalized()
	var ref_vec: Vector3 = Vector3.RIGHT if absf(up_dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis: Vector3 = up_dir.cross(ref_vec).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	return Basis(x_axis, up_dir, z_axis) * Basis(Vector3.UP, yaw)


func _on_terrain_modified(world_center: Vector3, radius: float) -> void:
	if _terrain == null or _chunk_records.is_empty():
		return
	var cws: float = _terrain.get_chunk_world_size()
	var check_r: float = radius + 0.9
	var check_r_sq: float = check_r * check_r
	var iso: float = _terrain.get_config().iso_level if _terrain.get_config() != null else GameConfig.ISO_LEVEL
	var zero_xf: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -500.0, 0.0))

	var c_min: Vector3i = Vector3i(
		floori((world_center.x - check_r) / cws),
		floori((world_center.y - check_r) / cws),
		floori((world_center.z - check_r) / cws)
	)
	var c_max: Vector3i = Vector3i(
		floori((world_center.x + check_r) / cws),
		floori((world_center.y + check_r) / cws),
		floori((world_center.z + check_r) / cws)
	)

	for cx: int in range(c_min.x, c_max.x + 1):
		for cy: int in range(c_min.y, c_max.y + 1):
			for cz: int in range(c_min.z, c_max.z + 1):
				var coord: Vector3i = Vector3i(cx, cy, cz)
				if not _chunk_records.has(coord):
					continue
				var rec: Dictionary = _chunk_records[coord] as Dictionary
				var groups: Array = rec["groups"] as Array
				for g_var: Variant in groups:
					var grp: Dictionary = g_var as Dictionary
					var mm: MultiMesh = grp["mm"] as MultiMesh
					var entries: Array = grp["entries"] as Array
					for e_var: Variant in entries:
						var entry: Dictionary = e_var as Dictionary
						if bool(entry["hidden"]):
							continue
						var pos: Vector3 = entry["pos"] as Vector3
						if pos.distance_squared_to(world_center) > check_r_sq:
							continue
						if _terrain.get_density_at(pos) > iso:
							entry["hidden"] = true
							mm.set_instance_transform(int(entry["idx"]), zero_xf)


func _build_pebble_mesh() -> ArrayMesh:
	# Caillou / bloc rocheux facetté anguleux (6 côtés, 18 triangles)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	var base_ring: Array[Vector3] = [
		Vector3(0.95, 0.0, 0.0),
		Vector3(0.45, 0.0, 0.85),
		Vector3(-0.55, 0.0, 0.78),
		Vector3(-0.92, 0.0, -0.10),
		Vector3(-0.40, 0.0, -0.82),
		Vector3(0.55, 0.0, -0.76),
	]
	var top_ring: Array[Vector3] = [
		Vector3(0.48, 0.82, 0.06),
		Vector3(0.18, 0.92, 0.44),
		Vector3(-0.34, 0.78, 0.36),
		Vector3(-0.46, 0.72, -0.08),
		Vector3(-0.16, 0.88, -0.40),
		Vector3(0.32, 0.84, -0.34),
	]
	var top_center: Vector3 = Vector3(0.02, 0.96, 0.0)
	var shade_base: Color = Color(0.74, 0.72, 0.70)
	var shade_top: Color = Color(1.0, 1.0, 1.0)

	for i: int in range(6):
		var nxt: int = (i + 1) % 6
		_push_tri(verts, norms, cols, base_ring[i], base_ring[nxt], top_ring[nxt], shade_base, shade_base, shade_top)
		_push_tri(verts, norms, cols, base_ring[i], top_ring[nxt], top_ring[i], shade_base, shade_top, shade_top)
		_push_tri(verts, norms, cols, top_ring[i], top_ring[nxt], top_center, shade_top, shade_top, shade_top)

	return _finalize_array_mesh(verts, norms, cols)


func _build_stalactite_mesh() -> ArrayMesh:
	# Stalactite sculptée segmentée (1 pointe principale + 1 petite pointe accolée, orientée vers +Y puis retournée)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	var parts: Array[Dictionary] = [
		{"off": Vector3(0.0, 0.0, 0.0), "r0": 0.95, "r1": 0.52, "r2": 0.22, "h1": 0.36, "h2": 0.72, "ht": 1.0, "tilt": Vector3(0.06, 0.0, -0.04)},
		{"off": Vector3(0.55, 0.0, 0.25), "r0": 0.52, "r1": 0.28, "r2": 0.12, "h1": 0.24, "h2": 0.46, "ht": 0.64, "tilt": Vector3(-0.04, 0.0, 0.05)},
	]
	var c_root: Color = Color(0.68, 0.65, 0.62)
	var c_mid: Color = Color(0.88, 0.86, 0.84)
	var c_tip: Color = Color(1.04, 1.02, 0.98)

	var segs: int = 5
	for part_var: Variant in parts:
		var p: Dictionary = part_var as Dictionary
		var o: Vector3 = p["off"] as Vector3
		var tilt: Vector3 = p["tilt"] as Vector3
		var r0: float = float(p["r0"])
		var r1: float = float(p["r1"])
		var r2: float = float(p["r2"])
		var h1: float = float(p["h1"])
		var h2: float = float(p["h2"])
		var ht: float = float(p["ht"])

		var ring0: Array[Vector3] = []
		var ring1: Array[Vector3] = []
		var ring2: Array[Vector3] = []
		for i: int in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			var jitter: float = 1.0 + (0.12 if (i % 2 == 0) else -0.08)
			var ca: float = cos(a) * jitter
			var sa: float = sin(a) * jitter
			ring0.append(o + Vector3(ca * r0, 0.0, sa * r0))
			ring1.append(o + tilt * 0.35 + Vector3(ca * r1, h1, sa * r1))
			ring2.append(o + tilt * 0.72 + Vector3(ca * r2, h2, sa * r2))
		var tip: Vector3 = o + tilt + Vector3(0.0, ht, 0.0)

		for i: int in range(segs):
			var nxt: int = (i + 1) % segs
			_push_tri(verts, norms, cols, ring0[i], ring0[nxt], ring1[nxt], c_root, c_root, c_mid)
			_push_tri(verts, norms, cols, ring0[i], ring1[nxt], ring1[i], c_root, c_mid, c_mid)
			_push_tri(verts, norms, cols, ring1[i], ring1[nxt], ring2[nxt], c_mid, c_mid, c_tip)
			_push_tri(verts, norms, cols, ring1[i], ring2[nxt], ring2[i], c_mid, c_tip, c_tip)
			_push_tri(verts, norms, cols, ring2[i], ring2[nxt], tip, c_tip, c_tip, c_tip)

	return _finalize_array_mesh(verts, norms, cols)


func _build_mushroom_cluster_mesh() -> ArrayMesh:
	# Touffe stylisée de 3 petits champignons de grotte (pieds crème + chapeaux bombés chauds)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	var shrooms: Array[Dictionary] = [
		{"off": Vector3(0.0, 0.0, 0.0), "stem_r": 0.14, "stem_h": 0.62, "cap_r": 0.44, "cap_h": 0.34, "lean": Vector3(0.05, 0.0, 0.02)},
		{"off": Vector3(0.48, 0.0, 0.28), "stem_r": 0.10, "stem_h": 0.44, "cap_r": 0.32, "cap_h": 0.24, "lean": Vector3(0.08, 0.0, 0.06)},
		{"off": Vector3(-0.36, 0.0, 0.34), "stem_r": 0.09, "stem_h": 0.34, "cap_r": 0.25, "cap_h": 0.20, "lean": Vector3(-0.07, 0.0, 0.05)},
	]
	var c_stem_bot: Color = Color(0.55, 0.48, 0.38)
	var c_stem_top: Color = Color(0.84, 0.78, 0.66)
	var c_cap_rim: Color = Color(0.88, 0.76, 0.56)
	var c_cap_top: Color = Color(1.0, 0.98, 0.88)

	var segs: int = 5
	for sh_var: Variant in shrooms:
		var sh: Dictionary = sh_var as Dictionary
		var o: Vector3 = sh["off"] as Vector3
		var lean: Vector3 = sh["lean"] as Vector3
		var sr: float = float(sh["stem_r"])
		var sh_h: float = float(sh["stem_h"])
		var cr: float = float(sh["cap_r"])
		var ch: float = float(sh["cap_h"])

		var s_bot: Array[Vector3] = []
		var s_top: Array[Vector3] = []
		var c_rim: Array[Vector3] = []
		for i: int in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			var ca: float = cos(a)
			var sa: float = sin(a)
			s_bot.append(o + Vector3(ca * sr * 1.15, 0.0, sa * sr * 1.15))
			s_top.append(o + lean + Vector3(ca * sr * 0.82, sh_h, sa * sr * 0.82))
			c_rim.append(o + lean + Vector3(ca * cr, sh_h - ch * 0.12, sa * cr))
		var cap_apex: Vector3 = o + lean + Vector3(0.0, sh_h + ch, 0.0)
		var gill_center: Vector3 = o + lean + Vector3(0.0, sh_h - ch * 0.04, 0.0)
		var c_gill: Color = Color(0.62, 0.50, 0.34)

		for i: int in range(segs):
			var nxt: int = (i + 1) % segs
			# Pied
			_push_tri(verts, norms, cols, s_bot[i], s_bot[nxt], s_top[nxt], c_stem_bot, c_stem_bot, c_stem_top)
			_push_tri(verts, norms, cols, s_bot[i], s_top[nxt], s_top[i], c_stem_bot, c_stem_top, c_stem_top)
			# Dessus et dessous du chapeau bombé
			_push_tri(verts, norms, cols, c_rim[i], c_rim[nxt], cap_apex, c_cap_rim, c_cap_rim, c_cap_top)
			_push_tri(verts, norms, cols, c_rim[nxt], c_rim[i], gill_center, c_gill, c_gill, c_stem_top)

	return _finalize_array_mesh(verts, norms, cols)


func _build_moss_cushion_mesh() -> ArrayMesh:
	# Coussinet de mousse souterraine plat et organique (8 segments)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	var center: Vector3 = Vector3(0.0, 1.0, 0.0)
	var ring: Array[Vector3] = []
	var segs: int = 8
	for i: int in range(segs):
		var a: float = (float(i) / float(segs)) * TAU
		var r: float = 0.88 + (0.14 if (i % 2 == 0) else -0.06)
		ring.append(Vector3(cos(a) * r, 0.0, sin(a) * r))

	var edge_col: Color = Color(0.66, 0.74, 0.62)
	var top_col: Color = Color(1.0, 1.0, 0.96)
	for i: int in range(segs):
		var nxt: int = (i + 1) % segs
		_push_tri(verts, norms, cols, ring[i], ring[nxt], center, edge_col, edge_col, top_col)

	return _finalize_array_mesh(verts, norms, cols)


func _build_rock_spike_mesh() -> ArrayMesh:
	# Petit groupe de 2 pointes rocheuses / stalagmites sombres pour grottes profondes
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()

	var cones: Array[Dictionary] = [
		{"off": Vector3(0.0, 0.0, 0.0), "r": 0.55, "h": 1.0},
		{"off": Vector3(0.42, 0.0, 0.24), "r": 0.34, "h": 0.62},
	]
	var base_c: Color = Color(0.68, 0.70, 0.74)
	var tip_c: Color = Color(1.0, 1.02, 1.06)

	for cone_var: Variant in cones:
		var cone: Dictionary = cone_var as Dictionary
		var o: Vector3 = cone["off"] as Vector3
		var r: float = float(cone["r"])
		var h: float = float(cone["h"])
		var tip: Vector3 = o + Vector3(0.04, h, -0.02)
		var ring: Array[Vector3] = []
		for i: int in range(5):
			var a: float = (float(i) / 5.0) * TAU
			ring.append(o + Vector3(cos(a) * r, 0.0, sin(a) * r))
		for i: int in range(5):
			var nxt: int = (i + 1) % 5
			_push_tri(verts, norms, cols, ring[i], ring[nxt], tip, base_c, base_c, tip_c)

	return _finalize_array_mesh(verts, norms, cols)


func _push_tri(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	c0: Color,
	c1: Color,
	c2: Color
) -> void:
	# Orientation sens horaire (CW) cohérente avec Godot 4 (normale sortante)
	var n: Vector3 = (v2 - v0).cross(v1 - v0)
	var len_sq: float = n.length_squared()
	var normal: Vector3 = (n / sqrt(len_sq)) if len_sq > 0.00001 else Vector3.UP
	verts.append(v0)
	verts.append(v1)
	verts.append(v2)
	norms.append(normal)
	norms.append(normal)
	norms.append(normal)
	cols.append(c0)
	cols.append(c1)
	cols.append(c2)


func _finalize_array_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray
) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
