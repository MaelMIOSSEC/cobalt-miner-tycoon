class_name ToolTierData
extends RefCounted

## Définitions des 4 paliers d'outils principaux, chacun évolutif sur 3 niveaux d'alliage
## (Niv. 1 Fer -> Niv. 2 Titane -> Niv. 3 Cobalt) :
## 1. Pelle -> 2. Pioche -> 3. Marteau-piqueur -> 4. Foreuse laser.

const MAX_TIER: int = 4
const MAX_TOOL_LEVEL: int = 3

const ALLOY_NAMES: Array[String] = ["Fer", "Titane", "Cobalt"]

const TIERS: Dictionary = {
	1: {
		"name": "Pelle",
		"cost": 0,
		"level_costs": [0, 80, 260],
		"hardness": 1,
		"radius_bonus": 0.0,
		"strength_bonus": 0.0,
		"interval_mult": 1.0,
		"desc": "Creuse l'herbe et la terre (Dureté 1).",
		"model_paths": [
			"res://assets/models/tools/shovel_lvl1.glb",
			"res://assets/models/tools/shovel_lvl2.glb",
			"res://assets/models/tools/shovel_lvl3.glb",
		],
	},
	2: {
		"name": "Pioche",
		"cost": 180,
		"level_costs": [180, 520, 1400],
		"hardness": 2,
		"radius_bonus": 0.25,
		"strength_bonus": 1.4,
		"interval_mult": 0.92,
		"desc": "Brise la Roche calcaire (Dureté 2) + meilleur rayon.",
		"model_paths": [
			"res://assets/models/tools/pickaxe_lvl1.glb",
			"res://assets/models/tools/pickaxe_lvl2.glb",
			"res://assets/models/tools/pickaxe_lvl3.glb",
		],
	},
	3: {
		"name": "Marteau-piqueur",
		"cost": 950,
		"level_costs": [950, 2400, 5200],
		"hardness": 3,
		"radius_bonus": 0.55,
		"strength_bonus": 3.1,
		"interval_mult": 0.80,
		"desc": "Perce le Granit profond (Dureté 3) rapidement.",
		"model_paths": [
			"res://assets/models/tools/jackhammer_lvl1.glb",
			"res://assets/models/tools/jackhammer_lvl2.glb",
			"res://assets/models/tools/jackhammer_lvl3.glb",
		],
	},
	4: {
		"name": "Foreuse laser",
		"cost": 3600,
		"level_costs": [3600, 8800, 19500],
		"hardness": 4,
		"radius_bonus": 0.95,
		"strength_bonus": 5.4,
		"interval_mult": 0.68,
		"desc": "Pulvérise le Basalte de Cobalt (Dureté 4) à grande vitesse.",
		"model_paths": [
			"res://assets/models/tools/laser_drill_lvl1.glb",
			"res://assets/models/tools/laser_drill_lvl2.glb",
			"res://assets/models/tools/laser_drill_lvl3.glb",
		],
	},
}


static func get_tier_info(tier: int) -> Dictionary:
	var clamped: int = clampi(tier, 1, MAX_TIER)
	return TIERS[clamped]


static func get_tier_name(tier: int) -> String:
	return String(get_tier_info(tier)["name"])


static func get_tier_cost(tier: int) -> int:
	return int(get_tier_info(tier)["cost"])


static func get_level_cost(tier: int, target_level: int) -> int:
	var info: Dictionary = get_tier_info(tier)
	var costs: Array = info["level_costs"] as Array
	var idx: int = clampi(target_level - 1, 0, costs.size() - 1)
	return int(costs[idx])


static func get_alloy_name(level: int) -> String:
	var idx: int = clampi(level - 1, 0, ALLOY_NAMES.size() - 1)
	return ALLOY_NAMES[idx]


static func get_tier_description(tier: int) -> String:
	return String(get_tier_info(tier)["desc"])


static func get_model_path(tier: int, level: int) -> String:
	var info: Dictionary = get_tier_info(tier)
	var paths: Array = info.get("model_paths", []) as Array
	if paths.is_empty():
		return ""
	var idx: int = clampi(level - 1, 0, paths.size() - 1)
	return String(paths[idx])
