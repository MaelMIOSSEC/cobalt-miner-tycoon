class_name MineGenerationConfig
extends Resource

## Configuration complète et sérialisable (.tres) de la génération procédurale
## de la mine Marching Cubes : dimensions, relief de surface, strates géologiques,
## grottes inspirées de Minecraft 1.7 (galeries sinueuses, bifurcations, salles
## circulaires à sol plat), données de cobalt/gangue et rendu.

enum MaterialMode {
	SHADER = 0,
	VERTEX_COLOR_STANDARD = 1,
}

@export_group("Monde & Chunks")
@export var world_seed: int = 42731
@export_range(8, 24, 1) var chunk_size: int = 12
@export_range(0.25, 2.0, 0.05) var voxel_size: float = 0.75
@export var chunk_min: Vector3i = Vector3i(-10, -9, -10)
@export var chunk_max: Vector3i = Vector3i(9, 0, 9)
@export var iso_level: float = 0.0
@export var density_min: float = -2.0
@export var density_max: float = 2.0

@export_group("Surface & Enclos")
@export var enclosure_half_extent: float = 87.0
@export var playable_half_extent: float = 85.4
@export var bedrock_y: float = -78.0
@export var surface_base_height: float = 2.05
@export var surface_min_height: float = 0.75
@export var surface_max_height: float = 6.2
@export var surface_main_amplitude: float = 2.2
@export var surface_detail_amplitude: float = 0.42
@export var surface_main_frequency: float = 0.028
@export var surface_detail_frequency: float = 0.095
@export var wall_level_height: float = 1.65
@export var chute_forecourt_center: Vector3 = Vector3(0.0, 0.0, -81.5)
@export var chute_flat_radius: float = 9.0
@export var chute_blend_radius: float = 16.5
@export var chute_protected_radius: float = 7.2
@export var chute_protected_min_y: float = -3.0

@export_group("Strates Geologiques")
@export var strata_noise_frequency: float = 0.055
@export var strata_undulation_amplitude: float = 2.0
@export var color_noise_frequency: float = 0.24
@export var dirt_max_depth: float = -12.0
@export var limestone_max_depth: float = -28.0
@export var granite_max_depth: float = -52.0

@export_group("Grottes & Galeries")
@export var enable_caves: bool = true
@export var cave_min_depth_below_surface: float = 7.5
@export var cave_full_depth_below_surface: float = 12.0
@export var cave_bedrock_margin: float = 5.5
@export var cave_wall_margin: float = 5.5
@export_range(4, 64, 1) var cave_system_count: int = 36
@export_range(0.0, 1.0, 0.05) var cave_hub_room_chance: float = 0.35
@export_range(2.0, 5.5, 0.1) var cave_hub_min_radius: float = 2.8
@export_range(2.5, 7.0, 0.1) var cave_hub_max_radius: float = 4.2
@export_range(0.4, 2.0, 0.05) var cave_tunnel_min_width: float = 0.75
@export_range(0.8, 3.0, 0.05) var cave_tunnel_max_width: float = 1.45
@export_range(6, 20, 1) var cave_tunnel_min_steps: int = 10
@export_range(10, 32, 1) var cave_tunnel_max_steps: int = 18
@export_range(1.8, 4.5, 0.1) var cave_tunnel_step_length: float = 3.1
@export_range(0.0, 1.0, 0.05) var cave_branch_chance: float = 0.65
@export_range(0.0, 1.0, 0.05) var cave_wall_roughness: float = 0.35
@export_range(1, 3, 1) var cave_stream_radius: int = 2
@export var enable_cave_details: bool = true

@export_group("Filons de Cobalt")
@export var cobalt_min_depth_below_surface: float = 18.0
@export var cobalt_peak_depth: float = 58.0
@export var cobalt_vein_frequency: float = 0.105
@export var cobalt_cluster_frequency: float = 0.042
@export_range(0.1, 0.95, 0.01) var cobalt_shallow_threshold: float = 0.84
@export_range(0.1, 0.95, 0.01) var cobalt_deep_threshold: float = 0.68
@export var cobalt_yield_per_voxel: float = 1.6
@export var cobalt_deep_richness_multiplier: float = 2.6

@export_group("Gangue & Impuretes")
@export var gangue_min_depth_below_surface: float = 2.0
@export var gangue_noise_frequency: float = 0.082
@export_range(0.1, 0.95, 0.01) var gangue_threshold: float = 0.44
@export var gangue_shallow_ratio: float = 0.45
@export var gangue_deep_ratio: float = 1.15
@export var gangue_yield_per_voxel: float = 1.25

@export_group("Rendu & Palette")
@export var material_mode: MaterialMode = MaterialMode.SHADER
@export var shader_path: String = "res://shaders/terrain_rock.gdshader"
@export var tint_deposits_on_terrain: bool = false
@export var color_grass_a: Color = Color(0.18, 0.30, 0.14, 1.0)
@export var color_grass_b: Color = Color(0.32, 0.42, 0.18, 1.0)
@export var color_dirt_a: Color = Color(0.38, 0.28, 0.19, 1.0)
@export var color_dirt_b: Color = Color(0.26, 0.19, 0.13, 1.0)
@export var color_limestone_a: Color = Color(0.55, 0.50, 0.42, 1.0)
@export var color_limestone_b: Color = Color(0.42, 0.39, 0.34, 1.0)
@export var color_slate_rock_a: Color = Color(0.21, 0.225, 0.255, 1.0)
@export var color_slate_rock_b: Color = Color(0.135, 0.145, 0.168, 1.0)
@export var color_deep_basalt_a: Color = Color(0.135, 0.15, 0.185, 1.0)
@export var color_deep_basalt_b: Color = Color(0.088, 0.105, 0.145, 1.0)
@export var color_bedrock: Color = Color(0.06, 0.065, 0.075, 1.0)
@export var color_cobalt_vein: Color = Color(0.08, 0.58, 1.0, 1.0)
@export var color_cobalt_core: Color = Color(0.24, 0.80, 1.0, 1.0)
@export var color_gangue_impurity: Color = Color(0.36, 0.29, 0.20, 1.0)

@export_group("Performance")
@export_range(1, 16, 1) var max_sync_rebuilds: int = 8
@export_range(1, 8, 1) var max_frame_rebuilds: int = 3
@export var initial_surface_chunk_y: int = 0


func get_grid_size() -> int:
	return chunk_size + 1


func get_chunk_world_size() -> float:
	return float(chunk_size) * voxel_size


func get_world_half_extent() -> float:
	var cws: float = get_chunk_world_size()
	var extent_x: float = maxf(absf(float(chunk_min.x) * cws), absf(float(chunk_max.x + 1) * cws))
	var extent_z: float = maxf(absf(float(chunk_min.z) * cws), absf(float(chunk_max.z + 1) * cws))
	return maxf(extent_x, extent_z)


func is_chunk_in_bounds(coord: Vector3i) -> bool:
	return (
		coord.x >= chunk_min.x and coord.x <= chunk_max.x
		and coord.y >= chunk_min.y and coord.y <= chunk_max.y
		and coord.z >= chunk_min.z and coord.z <= chunk_max.z
	)


static func create_default() -> MineGenerationConfig:
	var cfg: MineGenerationConfig = MineGenerationConfig.new()
	return cfg
