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
signal robots_changed(active_count: int, max_count: int, total_earnings: int)
signal robot_sale_credited(robot_id: int, items_sold: int, earned_value: int)
signal automation_changed(drills_placed: int, drills_stock: int, max_drills: int, conveyors_placed: int, conveyors_stock: int, total_earnings: int)
signal automation_sale_credited(ore_type: int, earned_value: int)
signal stash_changed(used_weight: int, capacity: int, total_value: int)
signal vitality_changed(current: float, maximum: float)
signal warmth_buff_changed(remaining_seconds: float, max_seconds: float)
signal equipment_changed
signal stats_changed

const AUTOMATION_CONFIG: Script = preload("res://scripts/data/automation_config.gd")
const MAX_DIG_POWER_LEVEL: int = 10
const MAX_BACKPACK_LEVEL: int = 9
const MAX_JETPACK_LEVEL: int = 8
const MAX_LIGHTING_LEVEL: int = 6
const MAX_ROBOTS: int = RobotConfig.MAX_ROBOTS
const MAX_DRILLS: int = 3
const MAX_CONVEYORS: int = 80
const DYNAMITE_PACK_SIZE: int = 3
const DYNAMITE_PACK_COST: int = 45
const MAX_DYNAMITE: int = 30

const BACKPACK_CAPACITIES: Array[int] = [15, 25, 40, 60, 85, 120, 165, 220, 300]
const WEAPON_IDS: Array[String] = ["knife", "sword", "pistol"]
const WEAPON_RESOURCE_PATHS: Dictionary = {
	"knife": "res://resources/weapons/knife.tres",
	"sword": "res://resources/weapons/sword.tres",
	"pistol": "res://resources/weapons/pistol.tres",
}
const CABIN_STASH_CAPACITY: int = 250
const MAX_VITALITY: float = 100.0
const MAX_WARMTH_BUFF_DURATION: float = 120.0
const REST_SPEED_BONUS: float = 0.15
const REST_DIG_BONUS: float = 0.15
const REST_FUEL_DISCOUNT: float = 0.20

var money: int = 100000
var backpack_ores: Dictionary = {}
var cabin_stash_ores: Dictionary = {}
var robot_total_earnings: int = 0
var vitality: float = MAX_VITALITY
var warmth_buff_remaining: float = 0.0

var _weapon_catalog: Dictionary = {} # weapon_id -> WeaponData
var owned_weapons: Array[String] = ["knife", "sword", "pistol"]
var selected_weapon_id: String = "knife"
var is_weapon_drawn: bool = false

var tool_tier: int = 1 # Palier max débloqué : 1=Pelle, 2=Pioche, 3=Marteau-piqueur, 4=Foreuse laser
var equipped_tool_tier: int = 1 # Outil actuellement équipé en main (1 .. tool_tier)
var tool_levels: Dictionary = {1: 1, 2: 0, 3: 0, 4: 0} # Niveau d'alliage par outil : 0=verrouillé, 1=Fer, 2=Titane, 3=Cobalt
var dig_power_level: int = 1
var backpack_level: int = 1
var jetpack_level: int = 1
var lighting_level: int = 0 # 0=torches seules, 1+=lampe frontale débloquée & améliorée
var dynamite_count: int = 0
var robot_count: int = 0
var drill_inventory: int = 0
var drills_placed: int = 0
var conveyor_inventory: int = 0
var conveyors_placed: int = 0
var automation_total_earnings: int = 0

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
	_load_weapon_catalog()
	_reset_backpack_dict()
	_reset_stash_dict()
	_reset_stats_ores_dict()
	fuel = get_max_fuel()
	torches = get_max_torches()
	vitality = MAX_VITALITY
	warmth_buff_remaining = 0.0


func _load_weapon_catalog() -> void:
	_weapon_catalog.clear()
	for wid: String in WEAPON_IDS:
		var path: String = String(WEAPON_RESOURCE_PATHS.get(wid, ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is WeaponData:
				_weapon_catalog[wid] = res as WeaponData


func _reset_backpack_dict() -> void:
	backpack_ores.clear()
	for ore_type: int in OreData.ALL_TYPES:
		backpack_ores[ore_type] = 0


func _reset_stash_dict() -> void:
	cabin_stash_ores.clear()
	for ore_type: int in OreData.ALL_TYPES:
		cabin_stash_ores[ore_type] = 0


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
	if bag_val <= 0:
		return 0
	_reset_backpack_dict()
	_emit_backpack_changed()
	add_money(bag_val)
	return bag_val


# --- Coffre de stockage tampon de la Cabane (Safe Zone) ---
func get_stash_ore_count(ore_type: int) -> int:
	return int(cabin_stash_ores.get(ore_type, 0))


func get_stash_used_weight() -> int:
	var total: int = 0
	for ore_type: int in OreData.ALL_TYPES:
		total += get_stash_ore_count(ore_type) * OreData.get_weight(ore_type)
	return total


func get_stash_free_weight() -> int:
	return maxi(0, CABIN_STASH_CAPACITY - get_stash_used_weight())


func get_stash_total_value() -> int:
	var total: int = 0
	for ore_type: int in OreData.ALL_TYPES:
		total += get_stash_ore_count(ore_type) * OreData.get_value(ore_type)
	return total


func deposit_backpack_to_stash() -> Dictionary:
	# Transfère en priorité les minerais les plus précieux du sac vers le coffre sécurisé
	var ordered: Array[int] = [
		OreData.OreType.DIAMOND,
		OreData.OreType.COBALT,
		OreData.OreType.GOLD,
		OreData.OreType.IRON,
	]
	var moved_count: int = 0
	var moved_weight: int = 0
	var moved_value: int = 0
	for ore_type: int in ordered:
		var have: int = get_ore_count(ore_type)
		if have <= 0:
			continue
		var unit_w: int = maxi(1, OreData.get_weight(ore_type))
		var can_move: int = mini(have, int(floor(float(get_stash_free_weight()) / float(unit_w))))
		if can_move <= 0:
			continue
		backpack_ores[ore_type] = have - can_move
		cabin_stash_ores[ore_type] = get_stash_ore_count(ore_type) + can_move
		moved_count += can_move
		moved_weight += can_move * unit_w
		moved_value += can_move * OreData.get_value(ore_type)

	if moved_count > 0:
		_emit_backpack_changed()
		stash_changed.emit(get_stash_used_weight(), CABIN_STASH_CAPACITY, get_stash_total_value())
	return {
		"moved_count": moved_count,
		"moved_weight": moved_weight,
		"moved_value": moved_value,
	}


func withdraw_stash_to_backpack() -> Dictionary:
	# Récupère en priorité les minerais les plus précieux du coffre vers le sac à dos
	var ordered: Array[int] = [
		OreData.OreType.DIAMOND,
		OreData.OreType.COBALT,
		OreData.OreType.GOLD,
		OreData.OreType.IRON,
	]
	var moved_count: int = 0
	var moved_weight: int = 0
	var moved_value: int = 0
	for ore_type: int in ordered:
		var have: int = get_stash_ore_count(ore_type)
		if have <= 0:
			continue
		var unit_w: int = maxi(1, OreData.get_weight(ore_type))
		var can_move: int = mini(have, int(floor(float(get_backpack_free_weight()) / float(unit_w))))
		if can_move <= 0:
			continue
		cabin_stash_ores[ore_type] = have - can_move
		backpack_ores[ore_type] = get_ore_count(ore_type) + can_move
		moved_count += can_move
		moved_weight += can_move * unit_w
		moved_value += can_move * OreData.get_value(ore_type)

	if moved_count > 0:
		_emit_backpack_changed()
		stash_changed.emit(get_stash_used_weight(), CABIN_STASH_CAPACITY, get_stash_total_value())
	return {
		"moved_count": moved_count,
		"moved_weight": moved_weight,
		"moved_value": moved_value,
	}


# --- Chaleur du poêle, Repos & Vitalité (prêt pour le futur système jour/nuit) ---
func is_rested() -> bool:
	return warmth_buff_remaining > 0.05


func get_rest_speed_multiplier() -> float:
	return (1.0 + REST_SPEED_BONUS) if is_rested() else 1.0


func get_rest_dig_multiplier() -> float:
	return (1.0 + REST_DIG_BONUS) if is_rested() else 1.0


func get_rest_fuel_drain_multiplier() -> float:
	return (1.0 - REST_FUEL_DISCOUNT) if is_rested() else 1.0


func apply_cabin_hearth_rest(full_refresh: bool = true) -> void:
	var prev_v: float = vitality
	vitality = MAX_VITALITY
	if not is_equal_approx(prev_v, vitality):
		vitality_changed.emit(vitality, MAX_VITALITY)
	if full_refresh:
		warmth_buff_remaining = MAX_WARMTH_BUFF_DURATION
		warmth_buff_changed.emit(warmth_buff_remaining, MAX_WARMTH_BUFF_DURATION)


func update_safe_zone_recovery(delta: float, in_safe_zone: bool, near_hearth: bool) -> void:
	if delta <= 0.0:
		return
	if in_safe_zone:
		# Régénération progressive de la vitalité (plus rapide près du poêle)
		var regen_rate: float = 22.0 if near_hearth else 12.0
		if vitality < MAX_VITALITY:
			vitality = minf(MAX_VITALITY, vitality + regen_rate * delta)
			vitality_changed.emit(vitality, MAX_VITALITY)
		# Recharge progressive du bonus de chaleur/repos près du poêle
		var warm_rate: float = 18.0 if near_hearth else 6.0
		if warmth_buff_remaining < MAX_WARMTH_BUFF_DURATION:
			warmth_buff_remaining = minf(MAX_WARMTH_BUFF_DURATION, warmth_buff_remaining + warm_rate * delta)
			warmth_buff_changed.emit(warmth_buff_remaining, MAX_WARMTH_BUFF_DURATION)
	elif warmth_buff_remaining > 0.0:
		warmth_buff_remaining = maxf(0.0, warmth_buff_remaining - delta)
		warmth_buff_changed.emit(warmth_buff_remaining, MAX_WARMTH_BUFF_DURATION)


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


# --- Robots mineurs autonomes (limite stricte : RobotConfig.MAX_ROBOTS = 4) ---
func is_robots_maxed() -> bool:
	return robot_count >= MAX_ROBOTS


func can_deploy_robot() -> bool:
	return robot_count < MAX_ROBOTS and money >= get_next_robot_cost()


func get_next_robot_cost() -> int:
	return RobotConfig.get_next_robot_cost(robot_count)


func deploy_mining_robot() -> Dictionary:
	if robot_count >= MAX_ROBOTS:
		return {
			"ok": false,
			"reason": "limit_reached",
			"message": "Limite atteinte : %d / %d robots mineurs actifs maximum !" % [robot_count, MAX_ROBOTS],
		}
	var cost: int = get_next_robot_cost()
	if not spend_money(cost):
		return {
			"ok": false,
			"reason": "insufficient_funds",
			"message": "Fonds insuffisants ($%d requis pour déployer un robot)." % cost,
		}
	robot_count += 1
	total_upgrades_bought += 1
	robots_changed.emit(robot_count, MAX_ROBOTS, robot_total_earnings)
	equipment_changed.emit()
	stats_changed.emit()
	return {
		"ok": true,
		"reason": "",
		"message": "Robot mineur #%d déployé (%d / %d) !" % [robot_count, robot_count, MAX_ROBOTS],
	}


func credit_robot_sale(robot_id: int, items_sold: int, earned_value: int) -> void:
	if items_sold <= 0 or earned_value <= 0:
		return
	robot_total_earnings += earned_value
	add_money(earned_value)
	robots_changed.emit(robot_count, MAX_ROBOTS, robot_total_earnings)
	robot_sale_credited.emit(robot_id, items_sold, earned_value)


# --- Foreuses verticales (limite stricte : 3 max) & Tapis roulants modulaires ---
func get_total_drills_owned() -> int:
	return drills_placed + drill_inventory


func is_drills_maxed() -> bool:
	return get_total_drills_owned() >= MAX_DRILLS


func get_next_drill_cost() -> int:
	return int(AUTOMATION_CONFIG.call("get_next_drill_cost", get_total_drills_owned()))


func buy_vertical_drill() -> Dictionary:
	if get_total_drills_owned() >= MAX_DRILLS:
		return {
			"ok": false,
			"reason": "limit_reached",
			"message": "Limite atteinte : %d / %d foreuses verticales maximum !" % [get_total_drills_owned(), MAX_DRILLS],
		}
	var cost: int = get_next_drill_cost()
	if not spend_money(cost):
		return {
			"ok": false,
			"reason": "insufficient_funds",
			"message": "Fonds insuffisants ($%d requis pour une foreuse verticale)." % cost,
		}
	drill_inventory += 1
	total_upgrades_bought += 1
	_emit_automation_changed()
	stats_changed.emit()
	return {
		"ok": true,
		"reason": "",
		"message": "Foreuse verticale achetée (Stock : %d | Total : %d / %d) — Appuyez sur [B] pour poser !" % [
			drill_inventory,
			get_total_drills_owned(),
			MAX_DRILLS,
		],
	}


func can_place_drill() -> bool:
	return drill_inventory > 0 and drills_placed < MAX_DRILLS


func consume_drill_for_placement() -> bool:
	if not can_place_drill():
		return false
	drill_inventory -= 1
	drills_placed += 1
	_emit_automation_changed()
	return true


func reclaim_placed_drill() -> void:
	if drills_placed <= 0:
		return
	drills_placed -= 1
	drill_inventory += 1
	_emit_automation_changed()


func get_total_conveyors_owned() -> int:
	return conveyors_placed + conveyor_inventory


func is_conveyors_maxed() -> bool:
	return get_total_conveyors_owned() >= MAX_CONVEYORS


func buy_conveyor_pack() -> Dictionary:
	var pack_size: int = int(AUTOMATION_CONFIG.call("get_val", "CONVEYOR_PACK_SIZE"))
	var pack_cost: int = int(AUTOMATION_CONFIG.call("get_val", "CONVEYOR_PACK_COST"))
	if get_total_conveyors_owned() >= MAX_CONVEYORS:
		return {
			"ok": false,
			"reason": "limit_reached",
			"message": "Limite de tapis atteinte (%d / %d max)." % [get_total_conveyors_owned(), MAX_CONVEYORS],
		}
	if not spend_money(pack_cost):
		return {
			"ok": false,
			"reason": "insufficient_funds",
			"message": "Fonds insuffisants ($%d requis pour %d tapis roulants)." % [pack_cost, pack_size],
		}
	var add_count: int = mini(pack_size, MAX_CONVEYORS - get_total_conveyors_owned())
	conveyor_inventory += add_count
	_emit_automation_changed()
	return {
		"ok": true,
		"reason": "",
		"message": "+%d Tapis roulants achetés (Stock : %d) — Appuyez sur [B] pour poser !" % [add_count, conveyor_inventory],
	}


func can_place_conveyor() -> bool:
	return conveyor_inventory > 0 and conveyors_placed < MAX_CONVEYORS


func consume_conveyor_for_placement() -> bool:
	if not can_place_conveyor():
		return false
	conveyor_inventory -= 1
	conveyors_placed += 1
	_emit_automation_changed()
	return true


func reclaim_placed_conveyor() -> void:
	if conveyors_placed <= 0:
		return
	conveyors_placed -= 1
	conveyor_inventory += 1
	_emit_automation_changed()


func credit_automation_sale(ore_type: int, earned_value: int) -> void:
	if earned_value <= 0:
		return
	automation_total_earnings += earned_value
	add_money(earned_value)
	_emit_automation_changed()
	automation_sale_credited.emit(ore_type, earned_value)


func _emit_automation_changed() -> void:
	automation_changed.emit(
		drills_placed,
		drill_inventory,
		MAX_DRILLS,
		conveyors_placed,
		conveyor_inventory,
		automation_total_earnings
	)


func _emit_backpack_changed() -> void:
	backpack_changed.emit(get_backpack_used_weight(), get_backpack_capacity(), get_backpack_total_value())


# --- Outil de minage (progression indépendante 3 niveaux par outil) ---
func get_tool_level(tier: int) -> int:
	return int(tool_levels.get(tier, 0))


func is_tool_unlocked(tier: int) -> bool:
	return get_tool_level(tier) >= 1


func is_tool_maxed(tier: int) -> bool:
	return get_tool_level(tier) >= ToolTierData.MAX_TOOL_LEVEL


func can_unlock_tool(tier: int) -> bool:
	if tier < 1 or tier > ToolTierData.MAX_TIER:
		return false
	if is_tool_unlocked(tier):
		return true
	return tier == 1 or is_tool_unlocked(tier - 1)


func get_tool_next_level_cost(tier: int) -> int:
	var cur_lv: int = get_tool_level(tier)
	if cur_lv >= ToolTierData.MAX_TOOL_LEVEL:
		return 0
	return ToolTierData.get_level_cost(tier, cur_lv + 1)


func upgrade_tool(tier: int) -> Dictionary:
	if tier < 1 or tier > ToolTierData.MAX_TIER:
		return {"ok": false, "message": "Outil invalide."}
	var cur_lv: int = get_tool_level(tier)
	if cur_lv >= ToolTierData.MAX_TOOL_LEVEL:
		return {"ok": false, "message": "%s déjà au niveau maximum (3/3)." % ToolTierData.get_tier_name(tier)}
	if cur_lv == 0 and not can_unlock_tool(tier):
		return {"ok": false, "message": "Débloquez d'abord %s." % ToolTierData.get_tier_name(tier - 1)}

	var next_lv: int = cur_lv + 1
	var cost: int = ToolTierData.get_level_cost(tier, next_lv)
	if not spend_money(cost):
		return {"ok": false, "message": "Fonds insuffisants (%s requis)." % UIStyle.format_money(cost)}

	tool_levels[tier] = next_lv
	tool_tier = maxi(tool_tier, tier)
	equipped_tool_tier = tier
	dig_power_level = next_lv
	if is_weapon_drawn:
		is_weapon_drawn = false
		EventBus.weapon_state_changed.emit(null, false)
	total_upgrades_bought += 1
	equipment_changed.emit()
	stats_changed.emit()

	var t_name: String = ToolTierData.get_tier_name(tier)
	var alloy: String = ToolTierData.get_alloy_name(next_lv)
	if next_lv == 1:
		return {"ok": true, "message": "Nouvel outil forgé : %s (Niv. 1 • %s) !" % [t_name, alloy]}
	return {"ok": true, "message": "%s amélioré au Niv. %d (%s) !" % [t_name, next_lv, alloy]}


func select_equipped_tool(tier: int) -> bool:
	if not is_tool_unlocked(tier):
		return false
	var was_weapon_drawn: bool = is_weapon_drawn
	if was_weapon_drawn:
		is_weapon_drawn = false
		EventBus.weapon_state_changed.emit(null, false)
	if equipped_tool_tier == tier and not was_weapon_drawn:
		return true
	equipped_tool_tier = tier
	dig_power_level = get_tool_level(tier)
	equipment_changed.emit()
	return true


# --- Armes illégales (dégainer / rengainer / achat / confiscation) ---
func get_all_weapon_ids() -> Array[String]:
	return WEAPON_IDS


func get_weapon_data(weapon_id: String) -> WeaponData:
	if _weapon_catalog.has(weapon_id):
		return _weapon_catalog[weapon_id] as WeaponData
	return null


func has_weapon(weapon_id: String) -> bool:
	return owned_weapons.has(weapon_id) and _weapon_catalog.has(weapon_id)


func get_active_weapon_data() -> WeaponData:
	if not is_weapon_drawn or not has_weapon(selected_weapon_id):
		return null
	return get_weapon_data(selected_weapon_id)


func has_illegal_weapon_visible() -> bool:
	var w: WeaponData = get_active_weapon_data()
	return w != null and w.is_illegal


func equip_weapon(weapon_id: String) -> bool:
	if not has_weapon(weapon_id):
		var wd: WeaponData = get_weapon_data(weapon_id)
		var w_label: String = wd.display_name if wd != null else weapon_id
		EventBus.combat_feedback.emit("%s non possédé — Rachetez-le à l'Établi [TAB]." % w_label, true)
		return false
	selected_weapon_id = weapon_id
	is_weapon_drawn = true
	var active_w: WeaponData = get_active_weapon_data()
	EventBus.weapon_state_changed.emit(active_w, true)
	equipment_changed.emit()
	if active_w != null:
		EventBus.combat_feedback.emit("%s en main (ILLÉGAL face aux gardes — [H] pour rengainer)." % active_w.display_name, true)
	return true


func holster_weapon() -> void:
	if not is_weapon_drawn:
		return
	is_weapon_drawn = false
	EventBus.weapon_state_changed.emit(null, false)
	equipment_changed.emit()
	EventBus.combat_feedback.emit("Arme rengainée — Vous ne risquez plus l'arrestation.", false)


func toggle_weapon_holster() -> bool:
	if is_weapon_drawn:
		holster_weapon()
		return true
	if owned_weapons.is_empty():
		EventBus.combat_feedback.emit("Aucune arme possédée — Rachetez-en à l'Établi [TAB].", true)
		return false
	if not has_weapon(selected_weapon_id):
		selected_weapon_id = owned_weapons[0]
	return equip_weapon(selected_weapon_id)


func cycle_weapon() -> bool:
	if owned_weapons.is_empty():
		EventBus.combat_feedback.emit("Aucune arme possédée — Rachetez-en à l'Établi [TAB].", true)
		return false
	if not is_weapon_drawn:
		if not has_weapon(selected_weapon_id):
			selected_weapon_id = owned_weapons[0]
		return equip_weapon(selected_weapon_id)
	var cur_idx: int = owned_weapons.find(selected_weapon_id)
	var next_idx: int = (cur_idx + 1) % owned_weapons.size()
	return equip_weapon(owned_weapons[next_idx])


func buy_weapon(weapon_id: String) -> Dictionary:
	var wd: WeaponData = get_weapon_data(weapon_id)
	if wd == null:
		return {"ok": false, "message": "Arme inconnue."}
	if has_weapon(weapon_id):
		return {"ok": false, "message": "%s déjà en votre possession." % wd.display_name}
	if not spend_money(wd.cost):
		return {"ok": false, "message": "Fonds insuffisants (%s requis)." % UIStyle.format_money(wd.cost)}
	owned_weapons.append(weapon_id)
	selected_weapon_id = weapon_id
	total_upgrades_bought += 1
	equipment_changed.emit()
	stats_changed.emit()
	return {"ok": true, "message": "%s acquis ! Appuyez sur [H] pour dégainer (attention aux gardes)." % wd.display_name}


func confiscate_player_stuff() -> Dictionary:
	var lost_ores_value: int = get_backpack_total_value()
	var lost_weapons: int = owned_weapons.size()
	if lost_ores_value > 0:
		_reset_backpack_dict()
		_emit_backpack_changed()
	owned_weapons.clear()
	selected_weapon_id = ""
	is_weapon_drawn = false
	EventBus.weapon_state_changed.emit(null, false)
	equipment_changed.emit()
	stats_changed.emit()
	return {
		"lost_ores_value": lost_ores_value,
		"lost_weapons": lost_weapons,
	}


func get_tool_melee_damage() -> float:
	var lv: int = maxi(1, get_tool_level(equipped_tool_tier))
	return 10.0 + float(equipped_tool_tier) * 4.0 + float(lv - 1) * 2.5


func get_tool_name() -> String:
	return ToolTierData.get_tier_name(equipped_tool_tier)


func get_dig_radius() -> float:
	var info: Dictionary = ToolTierData.get_tier_info(equipped_tool_tier)
	var lv: int = maxi(1, get_tool_level(equipped_tool_tier))
	return GameConfig.BASE_DIG_RADIUS + float(info["radius_bonus"]) + float(lv - 1) * 0.24


func get_dig_strength() -> float:
	var info: Dictionary = ToolTierData.get_tier_info(equipped_tool_tier)
	var lv: int = maxi(1, get_tool_level(equipped_tool_tier))
	var base: float = GameConfig.BASE_DIG_STRENGTH + float(info["strength_bonus"]) + float(lv - 1) * 1.15
	return base * get_rest_dig_multiplier()


func get_dig_interval() -> float:
	var info: Dictionary = ToolTierData.get_tier_info(equipped_tool_tier)
	var lv: int = maxi(1, get_tool_level(equipped_tool_tier))
	var base: float = GameConfig.BASE_DIG_INTERVAL * float(info["interval_mult"])
	return maxf(0.032, base - float(lv - 1) * 0.008)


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
	return 22.0 * get_rest_fuel_drain_multiplier()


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
	equipped_tool_tier = tool_tier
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
	_reset_stash_dict()
	_reset_stats_ores_dict()
	robot_total_earnings = 0
	automation_total_earnings = 0
	vitality = MAX_VITALITY
	warmth_buff_remaining = 0.0

	tool_tier = 1
	equipped_tool_tier = 1
	tool_levels = {1: 1, 2: 0, 3: 0, 4: 0}
	owned_weapons = ["knife", "sword", "pistol"]
	selected_weapon_id = "knife"
	is_weapon_drawn = false
	dig_power_level = 1
	backpack_level = 1
	jetpack_level = 1
	lighting_level = 0
	dynamite_count = 0
	robot_count = 0
	drill_inventory = 0
	drills_placed = 0
	conveyor_inventory = 0
	conveyors_placed = 0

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
	stash_changed.emit(0, CABIN_STASH_CAPACITY, 0)
	vitality_changed.emit(vitality, MAX_VITALITY)
	warmth_buff_changed.emit(0.0, MAX_WARMTH_BUFF_DURATION)
	fuel_changed.emit(fuel, get_max_fuel())
	torches_changed.emit(torches, get_max_torches())
	headlamp_changed.emit(is_headlamp_unlocked(), headlamp_enabled, lighting_level)
	dynamite_changed.emit(dynamite_count)
	robots_changed.emit(robot_count, MAX_ROBOTS, robot_total_earnings)
	_emit_automation_changed()
	EventBus.weapon_state_changed.emit(null, false)
	equipment_changed.emit()
	stats_changed.emit()
