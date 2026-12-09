extends Node

## État global persistant de la partie (Autoload: GameState).
## Centralise l'argent ($), le sac à dos limité, l'équipement, le carburant,
## les torches, la lampe frontale et les coûts exponentiels des améliorations.

signal money_changed(new_money: int)
signal backpack_changed(used_weight: int, capacity: int, total_value: int)
signal fuel_changed(current: float, maximum: float)
signal torches_changed(current: int, maximum: int)
signal headlamp_changed(unlocked: bool, enabled: bool, level: int)
signal dynamite_changed(count: int)
signal drones_changed(count: int, reserve_value: int)
signal equipment_changed
signal stats_changed

const MAX_DIG_POWER_LEVEL: int = 10
const MAX_BACKPACK_LEVEL: int = 9
const MAX_JETPACK_LEVEL: int = 8
const MAX_LIGHTING_LEVEL: int = 6
const MAX_DRONES: int = 8
const DYNAMITE_PACK_SIZE: int = 3
const DYNAMITE_PACK_COST: int = 45
const MAX_DYNAMITE: int = 30

const BACKPACK_CAPACITIES: Array[int] = [15, 25, 40, 60, 85, 120, 165, 220, 300]

var money: int = 0
var backpack_ores: Dictionary = {}
var drone_reserve_value: int = 0
var drone_reserve_ores_count: int = 0

var tool_tier: int = 1 # 1=Pelle, 2=Pioche, 3=Marteau-piqueur, 4=Foreuse laser
var dig_power_level: int = 1
var backpack_level: int = 1
var jetpack_level: int = 1
var lighting_level: int = 0 # 0=torches seules, 1+=lampe frontale débloquée & améliorée
var dynamite_count: int = 0
var drone_count: int = 0

var fuel: float = 100.0
var torches: int = 12
var headlamp_enabled: bool = false

# --- Statistiques de session ---
var has_started_game: bool = false
var play_time_seconds: float = 0.0
var max_depth_reached: float = 0.0
var total_money_earned: int = 0
var total_money_spent: int = 0
var total_ores_mined: Dictionary = {}
var total_chests_opened: int = 0
var total_torches_placed: int = 0
var total_dynamites_thrown: int = 0
var total_recalls: int = 0
var total_upgrades_bought: int = 0


func _ready() -> void:
	_reset_backpack_dict()
	_reset_stats_ores_dict()
	fuel = get_max_fuel()
	torches = get_max_torches()


func _reset_backpack_dict() -> void:
	backpack_ores.clear()
	for ore_type: int in OreData.ALL_TYPES:
		backpack_ores[ore_type] = 0


func _reset_stats_ores_dict() -> void:
	total_ores_mined.clear()
	for ore_type: int in OreData.ALL_TYPES:
		total_ores_mined[ore_type] = 0


# --- Suivi des statistiques ---
func mark_game_started() -> void:
	if not has_started_game:
		has_started_game = true
		stats_changed.emit()


func record_play_time(delta: float) -> void:
	if delta > 0.0:
		play_time_seconds += delta


func record_depth(depth: float) -> void:
	if depth > max_depth_reached:
		max_depth_reached = depth


func record_chest_opened() -> void:
	total_chests_opened += 1
	stats_changed.emit()


func get_ore_mined_count(ore_type: int) -> int:
	return int(total_ores_mined.get(ore_type, 0))


func get_total_ores_mined_count() -> int:
	var total: int = 0
	for ore_type: int in OreData.ALL_TYPES:
		total += get_ore_mined_count(ore_type)
	return total


func format_play_time() -> String:
	var total_sec: int = int(floor(play_time_seconds))
	var hours: int = floori(float(total_sec) / 3600.0)
	var minutes: int = floori(float(total_sec % 3600) / 60.0)
	var secs: int = total_sec % 60
	if hours > 0:
		return "%dh %02dm %02ds" % [hours, minutes, secs]
	return "%02dm %02ds" % [minutes, secs]


# --- Argent & Économie ---
func add_money(amount: int) -> void:
	if amount <= 0:
		return
	money += amount
	total_money_earned += amount
	money_changed.emit(money)
	stats_changed.emit()


func spend_money(amount: int) -> bool:
	if amount < 0 or money < amount:
		return false
	money -= amount
	total_money_spent += amount
	money_changed.emit(money)
	stats_changed.emit()
	return true


# --- Sac à dos limité ---
func get_backpack_capacity() -> int:
	return get_backpack_capacity_for_level(backpack_level)


func get_backpack_capacity_for_level(level: int) -> int:
	var idx: int = clampi(level - 1, 0, BACKPACK_CAPACITIES.size() - 1)
	return BACKPACK_CAPACITIES[idx]


func get_ore_count(ore_type: int) -> int:
	return int(backpack_ores.get(ore_type, 0))


func get_backpack_used_weight() -> int:
	var total: int = 0
	for ore_type: int in OreData.ALL_TYPES:
		total += get_ore_count(ore_type) * OreData.get_weight(ore_type)
	return total


func get_backpack_free_weight() -> int:
	return maxi(0, get_backpack_capacity() - get_backpack_used_weight())


func get_backpack_total_value() -> int:
	var total: int = 0
	for ore_type: int in OreData.ALL_TYPES:
		total += get_ore_count(ore_type) * OreData.get_value(ore_type)
	return total


func can_fit_ore(ore_type: int, count: int = 1) -> bool:
	return get_backpack_free_weight() >= OreData.get_weight(ore_type) * count


func add_ore(ore_type: int, count: int = 1) -> int:
	if count <= 0:
		return 0
	var unit_w: int = maxi(1, OreData.get_weight(ore_type))
	var max_add: int = int(floor(float(get_backpack_free_weight()) / float(unit_w)))
	var actual_add: int = mini(count, max_add)
	if actual_add <= 0:
		return 0
	backpack_ores[ore_type] = get_ore_count(ore_type) + actual_add
	total_ores_mined[ore_type] = get_ore_mined_count(ore_type) + actual_add
	_emit_backpack_changed()
	stats_changed.emit()
	return actual_add


func sell_all_backpack() -> int:
	var bag_val: int = get_backpack_total_value()
	var reserve_val: int = drone_reserve_value
	var total_val: int = bag_val + reserve_val
	if total_val <= 0:
		return 0
	if bag_val > 0:
		_reset_backpack_dict()
		_emit_backpack_changed()
	if reserve_val > 0:
		drone_reserve_value = 0
		drone_reserve_ores_count = 0
		drones_changed.emit(drone_count, drone_reserve_value)
	add_money(total_val)
	return total_val


# --- Dynamite (consommable) ---
func can_buy_dynamite() -> bool:
	return dynamite_count < MAX_DYNAMITE and money >= DYNAMITE_PACK_COST


func buy_dynamite_pack() -> bool:
	if dynamite_count >= MAX_DYNAMITE:
		return false
	if not spend_money(DYNAMITE_PACK_COST):
		return false
	dynamite_count = mini(MAX_DYNAMITE, dynamite_count + DYNAMITE_PACK_SIZE)
	dynamite_changed.emit(dynamite_count)
	return true


func consume_dynamite() -> bool:
	if dynamite_count <= 0:
		return false
	dynamite_count -= 1
	total_dynamites_thrown += 1
	dynamite_changed.emit(dynamite_count)
	stats_changed.emit()
	return true


# --- Drones mineurs autonomes ---
func is_drones_maxed() -> bool:
	return drone_count >= MAX_DRONES


func get_next_drone_cost() -> int:
	return int(round(220.0 * pow(1.75, float(drone_count))))


func buy_mining_drone() -> bool:
	if is_drones_maxed():
		return false
	if not spend_money(get_next_drone_cost()):
		return false
	drone_count += 1
	total_upgrades_bought += 1
	drones_changed.emit(drone_count, drone_reserve_value)
	equipment_changed.emit()
	stats_changed.emit()
	return true


func add_ore_from_drone(ore_type: int, count: int = 1) -> String:
	# Envoie d'abord dans le sac s'il y a de la place, sinon dans la réserve drones du comptoir
	var added_to_bag: int = add_ore(ore_type, count)
	var remaining: int = count - added_to_bag
	if remaining > 0:
		total_ores_mined[ore_type] = get_ore_mined_count(ore_type) + remaining
		drone_reserve_value += OreData.get_value(ore_type) * remaining
		drone_reserve_ores_count += remaining
		drones_changed.emit(drone_count, drone_reserve_value)
		stats_changed.emit()
		return "reserve" if added_to_bag == 0 else "mixed"
	return "bag"


func add_drone_reserve_cash(amount: int) -> void:
	if amount <= 0:
		return
	drone_reserve_value += amount
	drones_changed.emit(drone_count, drone_reserve_value)


func _emit_backpack_changed() -> void:
	backpack_changed.emit(get_backpack_used_weight(), get_backpack_capacity(), get_backpack_total_value())


# --- Outil de minage ---
func get_tool_name() -> String:
	return ToolTierData.get_tier_name(tool_tier)


func get_dig_radius() -> float:
	var info: Dictionary = ToolTierData.get_tier_info(tool_tier)
	return GameConfig.BASE_DIG_RADIUS + float(info["radius_bonus"]) + float(dig_power_level - 1) * 0.13


func get_dig_strength() -> float:
	var info: Dictionary = ToolTierData.get_tier_info(tool_tier)
	return GameConfig.BASE_DIG_STRENGTH + float(info["strength_bonus"]) + float(dig_power_level - 1) * 0.72


func get_dig_interval() -> float:
	var info: Dictionary = ToolTierData.get_tier_info(tool_tier)
	var base: float = GameConfig.BASE_DIG_INTERVAL * float(info["interval_mult"])
	return maxf(0.032, base - float(dig_power_level - 1) * 0.004)


# --- Jetpack ---
func get_max_fuel() -> float:
	return get_max_fuel_for_level(jetpack_level)


func get_max_fuel_for_level(level: int) -> float:
	return 100.0 + float(level - 1) * 45.0


func get_jetpack_thrust() -> float:
	return 28.5 + float(jetpack_level - 1) * 3.0


func get_jetpack_max_rise_speed() -> float:
	return 7.6 + float(jetpack_level - 1) * 1.1


func get_jetpack_burn_rate() -> float:
	return 22.0


func consume_fuel(amount: float) -> bool:
	if fuel <= 0.0 or amount <= 0.0:
		return false
	var prev: float = fuel
	fuel = maxf(0.0, fuel - amount)
	if not is_equal_approx(prev, fuel):
		fuel_changed.emit(fuel, get_max_fuel())
	return true


func recharge_fuel(amount: float) -> bool:
	var max_f: float = get_max_fuel()
	if fuel >= max_f - 0.01 or amount <= 0.0:
		return false
	fuel = minf(max_f, fuel + amount)
	fuel_changed.emit(fuel, max_f)
	return true


func refill_fuel_instant() -> void:
	var max_f: float = get_max_fuel()
	if not is_equal_approx(fuel, max_f):
		fuel = max_f
		fuel_changed.emit(fuel, max_f)


# --- Torches ---
func get_max_torches() -> int:
	return get_max_torches_for_level(lighting_level)


func get_max_torches_for_level(level: int) -> int:
	return 12 + level * 6


func consume_torch() -> bool:
	if torches <= 0:
		return false
	torches -= 1
	total_torches_placed += 1
	torches_changed.emit(torches, get_max_torches())
	stats_changed.emit()
	return true


func refill_torches() -> bool:
	var max_t: int = get_max_torches()
	if torches >= max_t:
		return false
	torches = max_t
	torches_changed.emit(torches, max_t)
	return true


# --- Lampe frontale ---
func is_headlamp_unlocked() -> bool:
	return lighting_level >= 1


func toggle_headlamp() -> bool:
	if not is_headlamp_unlocked():
		return false
	headlamp_enabled = not headlamp_enabled
	headlamp_changed.emit(true, headlamp_enabled, lighting_level)
	return true


func get_headlamp_range() -> float:
	return get_headlamp_range_for_level(lighting_level)


func get_headlamp_range_for_level(level: int) -> float:
	if level <= 0:
		return 0.0
	return 18.0 + float(level - 1) * 7.5


func get_headlamp_angle() -> float:
	if lighting_level <= 0:
		return 30.0
	return minf(62.0, 36.0 + float(lighting_level - 1) * 5.0)


func get_headlamp_energy() -> float:
	if lighting_level <= 0:
		return 0.0
	return 3.0 + float(lighting_level - 1) * 1.15


# --- Boutique : coûts exponentiels & achats ---
func is_tool_tier_maxed() -> bool:
	return tool_tier >= ToolTierData.MAX_TIER


func get_next_tool_tier_cost() -> int:
	if is_tool_tier_maxed():
		return 0
	return ToolTierData.get_tier_cost(tool_tier + 1)


func buy_next_tool_tier() -> bool:
	if is_tool_tier_maxed():
		return false
	var cost: int = get_next_tool_tier_cost()
	if not spend_money(cost):
		return false
	tool_tier += 1
	total_upgrades_bought += 1
	equipment_changed.emit()
	stats_changed.emit()
	return true


func is_dig_power_maxed() -> bool:
	return dig_power_level >= MAX_DIG_POWER_LEVEL


func get_dig_power_cost() -> int:
	return int(round(45.0 * pow(1.75, float(dig_power_level - 1))))


func buy_dig_power_upgrade() -> bool:
	if is_dig_power_maxed():
		return false
	if not spend_money(get_dig_power_cost()):
		return false
	dig_power_level += 1
	total_upgrades_bought += 1
	equipment_changed.emit()
	stats_changed.emit()
	return true


func is_backpack_maxed() -> bool:
	return backpack_level >= MAX_BACKPACK_LEVEL


func get_backpack_upgrade_cost() -> int:
	return int(round(50.0 * pow(1.80, float(backpack_level - 1))))


func buy_backpack_upgrade() -> bool:
	if is_backpack_maxed():
		return false
	if not spend_money(get_backpack_upgrade_cost()):
		return false
	backpack_level += 1
	total_upgrades_bought += 1
	_emit_backpack_changed()
	equipment_changed.emit()
	stats_changed.emit()
	return true


func is_jetpack_maxed() -> bool:
	return jetpack_level >= MAX_JETPACK_LEVEL


func get_jetpack_upgrade_cost() -> int:
	return int(round(60.0 * pow(1.85, float(jetpack_level - 1))))


func buy_jetpack_upgrade() -> bool:
	if is_jetpack_maxed():
		return false
	if not spend_money(get_jetpack_upgrade_cost()):
		return false
	jetpack_level += 1
	total_upgrades_bought += 1
	refill_fuel_instant()
	equipment_changed.emit()
	stats_changed.emit()
	return true


func is_lighting_maxed() -> bool:
	return lighting_level >= MAX_LIGHTING_LEVEL


func get_lighting_upgrade_cost() -> int:
	return int(round(75.0 * pow(1.90, float(lighting_level))))


func buy_lighting_upgrade() -> bool:
	if is_lighting_maxed():
		return false
	if not spend_money(get_lighting_upgrade_cost()):
		return false
	lighting_level += 1
	total_upgrades_bought += 1
	if lighting_level == 1:
		headlamp_enabled = true
	torches = get_max_torches()
	torches_changed.emit(torches, get_max_torches())
	headlamp_changed.emit(is_headlamp_unlocked(), headlamp_enabled, lighting_level)
	equipment_changed.emit()
	stats_changed.emit()
	return true


# --- Rappel d'urgence (pénalité : perte du contenu non vendu du sac) ---
func apply_emergency_recall_penalty() -> int:
	total_recalls += 1
	var lost_value: int = get_backpack_total_value()
	if lost_value > 0:
		_reset_backpack_dict()
		_emit_backpack_changed()
	refill_fuel_instant()
	refill_torches()
	stats_changed.emit()
	return lost_value


# --- Réinitialisation complète pour Nouvelle Partie ---
func reset_for_new_game() -> void:
	money = 0
	_reset_backpack_dict()
	_reset_stats_ores_dict()
	drone_reserve_value = 0
	drone_reserve_ores_count = 0

	tool_tier = 1
	dig_power_level = 1
	backpack_level = 1
	jetpack_level = 1
	lighting_level = 0
	dynamite_count = 0
	drone_count = 0

	fuel = get_max_fuel()
	torches = get_max_torches()
	headlamp_enabled = false

	has_started_game = true
	play_time_seconds = 0.0
	max_depth_reached = 0.0
	total_money_earned = 0
	total_money_spent = 0
	total_chests_opened = 0
	total_torches_placed = 0
	total_dynamites_thrown = 0
	total_recalls = 0
	total_upgrades_bought = 0

	money_changed.emit(money)
	_emit_backpack_changed()
	fuel_changed.emit(fuel, get_max_fuel())
	torches_changed.emit(torches, get_max_torches())
	headlamp_changed.emit(is_headlamp_unlocked(), headlamp_enabled, lighting_level)
	dynamite_changed.emit(dynamite_count)
	drones_changed.emit(drone_count, drone_reserve_value)
	equipment_changed.emit()
	stats_changed.emit()
