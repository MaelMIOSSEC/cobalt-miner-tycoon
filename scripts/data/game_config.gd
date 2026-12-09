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

# Étendue du monde en coordonnées de chunks :
# 12 x 12 chunks en X/Z = 108 m x 108 m (plaine intérieure clôturée de 102 m x 102 m)
const CHUNK_MIN_X: int = -6 # -54 m
const CHUNK_MAX_X: int = 5  # +54 m (12 chunks = 108 m)
const CHUNK_MIN_Z: int = -6 # -54 m
const CHUNK_MAX_Z: int = 5  # +54 m (12 chunks = 108 m)
const CHUNK_MIN_Y: int = -9 # -81 m
const CHUNK_MAX_Y: int = 0  # +9 m

const WORLD_HALF_EXTENT: float = 54.0      # Bordure exacte de la grille Marching Cubes
const ENCLOSURE_HALF_EXTENT: float = 51.0  # Face intérieure des murs d'enceinte (102 m x 102 m)
const PLAYABLE_HALF_EXTENT: float = 49.4   # Zone minable (laisse 1,6 m protégé sous les fondations des murs)
const BEDROCK_Y: float = -78.0             # Couche de socle indestructible (empêche toute chute dans le vide)

# --- Trémie Murale des Geôliers (intégrée au mur Nord) & Surface ---
const CHUTE_POSITION: Vector3 = Vector3(0.0, 0.0, -51.0)
const CHUTE_FORECOURT_CENTER: Vector3 = Vector3(0.0, 0.0, -45.5)
const CHUTE_FLAT_RADIUS: float = 9.0
const CHUTE_BLEND_RADIUS: float = 16.5
const CHUTE_PROTECTED_RADIUS: float = 7.2
const CHUTE_PROTECTED_MIN_Y: float = -3.0

const PLAYER_SPAWN_XZ: Vector2 = Vector2(0.0, -38.0)
const FOREST_TREE_COUNT: int = 86
const FOREST_CLEAR_SPAWN_RADIUS: float = 9.0

# --- Paramètres de base du joueur ---
const PLAYER_WALK_SPEED: float = 6.2
const PLAYER_JUMP_VELOCITY: float = 6.6
const PLAYER_GRAVITY: float = 18.0
const MOUSE_SENSITIVITY: float = 0.0022

const BASE_DIG_RADIUS: float = 1.45
const BASE_DIG_STRENGTH: float = 3.4
const BASE_DIG_RANGE: float = 5.2
const BASE_DIG_INTERVAL: float = 0.07
const BASE_TOOL_TIER: int = 1 # 1 = Pelle
