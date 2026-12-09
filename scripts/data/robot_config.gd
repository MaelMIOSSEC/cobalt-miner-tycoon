class_name RobotConfig
extends RefCounted

## Configuration centralisée des robots mineurs autonomes pilotés par IA.
## Toutes les limites, vitesses, capacités et emplacements d'arrivée sont regroupés ici.

# --- Limites & Capacité ---
const MAX_ROBOTS: int = 4
const STORAGE_CAPACITY: int = 50
const ORE_VEIN_ROBOT_YIELD: int = 5 # Nombre d'items extraits d'un filon par un robot avant épuisement

# --- Économie & Déploiement ---
const BASE_ROBOT_COST: int = 220
const ROBOT_COST_MULTIPLIER: float = 1.85

# --- Déplacements & Navigation ---
const MOVE_SPEED: float = 2.85
const APPROACH_DISTANCE: float = 1.95
const SEARCH_RANGE_EXPOSED: float = 48.0
const SEARCH_RANGE_BURIED: float = 32.0
const MOVE_STUCK_TIMEOUT: float = 10.0 # Secondes sans progression ni creusage avant abandon de cible
const MOVE_MAX_TRAVEL_TIME: float = 60.0 # Timeout global maximal d'un trajet (creusage de galerie inclus)
const STUCK_MIN_PROGRESS: float = 0.45 # Distance minimale de rapprochement attendue par fenêtre
const BLACKLIST_DURATION: float = 18.0 # Durée d'exclusion temporaire d'un filon inaccessible

# --- Minage ---
const MINING_INTERVAL: float = 0.68 # Intervalle entre deux extractions d'item
const TUNNEL_DIG_INTERVAL: float = 0.42 # Cadence des coups de pioche pour creuser un tunnel vers le minerai
const TUNNEL_DIG_RADIUS: float = 1.55 # Galerie propre de ~3 m de diamètre (zéro traversée de mur)
const TUNNEL_DIG_STRENGTH: float = 4.2 # Force suffisante pour dégager nettement la terre/roche en 1-2 coups

# --- Téléportation & Vente ---
const TELEPORT_DEPART_DURATION: float = 0.55
const TELEPORT_ARRIVE_DURATION: float = 0.45
const SELL_DURATION: float = 0.85
const IDLE_RETRY_INTERVAL: float = 2.2

# --- Emplacements d'arrivée dédiés sur le parvis devant la Trémie (anti-superposition des 4 robots) ---
# Coordonnées relatives à JailerChute.global_position (parvis bétonné protégé devant la trémie +Z)
const SHOP_ARRIVAL_OFFSETS: Array[Vector3] = [
	Vector3(-3.10, 0.0, 4.80),
	Vector3(-1.85, 0.0, 5.85),
	Vector3( 1.85, 0.0, 5.85),
	Vector3( 3.10, 0.0, 4.80),
]


static func get_next_robot_cost(current_count: int) -> int:
	return int(round(float(BASE_ROBOT_COST) * pow(ROBOT_COST_MULTIPLIER, float(maxi(0, current_count)))))


static func get_shop_arrival_offset(robot_id: int) -> Vector3:
	var idx: int = posmod(robot_id, SHOP_ARRIVAL_OFFSETS.size())
	return SHOP_ARRIVAL_OFFSETS[idx]
