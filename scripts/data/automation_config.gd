class_name AutomationConfig
extends RefCounted

## Configuration centralisée des foreuses verticales (limite stricte : 3 max)
## et des tapis roulants modulaires à poser à la main.

enum ConveyorType {
	STRAIGHT = 0,
	CURVE_RIGHT = 1,
	CURVE_LEFT = 2,
	RAMP_UP = 3,
	RAMP_DOWN = 4,
}

enum BuildPiece {
	NONE = -1,
	VERTICAL_DRILL = 0,
	CONVEYOR_STRAIGHT = 1,
	CONVEYOR_CURVE_RIGHT = 2,
	CONVEYOR_CURVE_LEFT = 3,
	CONVEYOR_RAMP_UP = 4,
	CONVEYOR_RAMP_DOWN = 5,
}

# --- Limites strictes ---
const MAX_DRILLS: int = 3
const MAX_CONVEYORS: int = 80

# --- Économie (Boutique du comptoir) ---
const DRILL_BASE_COST: int = 350
const DRILL_COST_MULTIPLIER: float = 1.85
const CONVEYOR_PACK_SIZE: int = 5
const CONVEYOR_PACK_COST: int = 90

# --- Géométrie standardisée (alignée sur les modèles Blender) ---
const BELT_HEIGHT: float = 0.62
const BELT_WIDTH: float = 0.62
const STRAIGHT_LENGTH: float = 2.0
const CURVE_RADIUS: float = 1.20
const RAMP_LENGTH: float = 2.0
const RAMP_HEIGHT_DELTA: float = 0.60
const DRILL_OUTPUT_OFFSET: Vector3 = Vector3(0.0, BELT_HEIGHT, 1.06)

# --- Fonctionnement des foreuses & convoyeurs ---
const DRILL_EXTRACT_INTERVAL: float = 2.6
const DRILL_DEPTH_PER_CYCLE: float = 0.85
const DRILL_MAX_DEPTH: float = 65.0
const DRILL_OUTPUT_BUFFER_MAX: int = 3
const CONVEYOR_SPEED: float = 1.45
const CONVEYOR_MIN_ITEM_SPACING: float = 0.42

# --- Pose manuelle & Snap magnétique ---
const PLACEMENT_RANGE: float = 14.0
const SNAP_CONNECT_RADIUS: float = 1.65
const PORT_TRANSFER_RADIUS: float = 0.88
const OUTPOST_HOPPER_SELL_RADIUS: float = 2.4
const OUTPOST_HOPPER_LOCAL_POS: Vector3 = Vector3(-3.95, 0.0, 1.45)
const GRID_STEP: float = 0.5


static func get_val(key: String) -> Variant:
	match key:
		"MAX_DRILLS":
			return MAX_DRILLS
		"MAX_CONVEYORS":
			return MAX_CONVEYORS
		"CONVEYOR_PACK_SIZE":
			return CONVEYOR_PACK_SIZE
		"CONVEYOR_PACK_COST":
			return CONVEYOR_PACK_COST
		"DRILL_EXTRACT_INTERVAL":
			return DRILL_EXTRACT_INTERVAL
		"DRILL_DEPTH_PER_CYCLE":
			return DRILL_DEPTH_PER_CYCLE
		"DRILL_MAX_DEPTH":
			return DRILL_MAX_DEPTH
		"DRILL_OUTPUT_BUFFER_MAX":
			return DRILL_OUTPUT_BUFFER_MAX
		"CONVEYOR_SPEED":
			return CONVEYOR_SPEED
		"CONVEYOR_MIN_ITEM_SPACING":
			return CONVEYOR_MIN_ITEM_SPACING
		"PLACEMENT_RANGE":
			return PLACEMENT_RANGE
		"SNAP_CONNECT_RADIUS":
			return SNAP_CONNECT_RADIUS
		"PORT_TRANSFER_RADIUS":
			return PORT_TRANSFER_RADIUS
		"OUTPOST_HOPPER_SELL_RADIUS":
			return OUTPOST_HOPPER_SELL_RADIUS
		"GRID_STEP":
			return GRID_STEP
		_:
			return 0


static func get_next_drill_cost(total_owned: int) -> int:
	return int(round(float(DRILL_BASE_COST) * pow(DRILL_COST_MULTIPLIER, float(maxi(0, total_owned)))))


static func get_piece_display_name(piece: int) -> String:
	match piece:
		BuildPiece.VERTICAL_DRILL:
			return "Foreuse Verticale"
		BuildPiece.CONVEYOR_STRAIGHT:
			return "Tapis Droit (2m)"
		BuildPiece.CONVEYOR_CURVE_RIGHT:
			return "Virage 90° Droite"
		BuildPiece.CONVEYOR_CURVE_LEFT:
			return "Virage 90° Gauche"
		BuildPiece.CONVEYOR_RAMP_UP:
			return "Tapis Montant (+0.6m)"
		BuildPiece.CONVEYOR_RAMP_DOWN:
			return "Tapis Descendant (-0.6m)"
		_:
			return "Aucun"


static func piece_to_conveyor_type(piece: int) -> int:
	match piece:
		BuildPiece.CONVEYOR_STRAIGHT:
			return ConveyorType.STRAIGHT
		BuildPiece.CONVEYOR_CURVE_RIGHT:
			return ConveyorType.CURVE_RIGHT
		BuildPiece.CONVEYOR_CURVE_LEFT:
			return ConveyorType.CURVE_LEFT
		BuildPiece.CONVEYOR_RAMP_UP:
			return ConveyorType.RAMP_UP
		BuildPiece.CONVEYOR_RAMP_DOWN:
			return ConveyorType.RAMP_DOWN
		_:
			return ConveyorType.STRAIGHT
