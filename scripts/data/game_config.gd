class_name GameConfig
extends RefCounted

## Configuration globale et constantes d'équilibrage de Mine de Cobalt.

# --- Terrain & Marching Cubes ---
const WORLD_SEED: int = 42731
const CHUNK_SIZE: int = 12
const GRID_SIZE: int = CHUNK_SIZE + 1 # 13 sommets par axe
const VOXEL_SIZE: float = 0.75
const CHUNK_WORLD_SIZE: float = float(CHUNK_SIZE) * VOXEL_SIZE # 9.0 m
const ISO_LEVEL: float = 0.0
const DENSITY_MIN: float = -2.0
const DENSITY_MAX: float = 2.0

# Étendue du monde en coordonnées de chunks
const CHUNK_MIN_X: int = -3 # -27 m
const CHUNK_MAX_X: int = 2  # +27 m (6 chunks = 54 m)
const CHUNK_MIN_Z: int = -3 # -27 m
const CHUNK_MAX_Z: int = 2  # +27 m (6 chunks = 54 m)
const CHUNK_MIN_Y: int = -9 # -81 m
const CHUNK_MAX_Y: int = 0  # +9 m

const PLAYABLE_HALF_EXTENT: float = 24.5 # Laisse une bordure solide en périphérie
const BEDROCK_Y: float = -78.0

# --- Avant-poste & Surface ---
const OUTPOST_POSITION: Vector3 = Vector3(0.0, 0.0, -10.5)
const OUTPOST_FLAT_RADIUS: float = 7.5
const OUTPOST_BLEND_RADIUS: float = 13.0
const OUTPOST_PROTECTED_RADIUS: float = 5.6
const OUTPOST_PROTECTED_MIN_Y: float = -2.5

const PLAYER_SPAWN_XZ: Vector2 = Vector2(0.0, 1.5)
const FOREST_TREE_COUNT: int = 46
const FOREST_CLEAR_SPAWN_RADIUS: float = 6.5

# --- Paramètres de base du joueur (Jalon 1, évoluent ensuite via GameState) ---
const PLAYER_WALK_SPEED: float = 6.2
const PLAYER_JUMP_VELOCITY: float = 6.6
const PLAYER_GRAVITY: float = 18.0
const MOUSE_SENSITIVITY: float = 0.0022

const BASE_DIG_RADIUS: float = 1.45
const BASE_DIG_STRENGTH: float = 3.4
const BASE_DIG_RANGE: float = 5.2
const BASE_DIG_INTERVAL: float = 0.07
const BASE_TOOL_TIER: int = 1 # 1 = Pelle
