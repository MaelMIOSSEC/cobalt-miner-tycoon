class_name ToolTierData
extends RefCounted

## Définitions des 4 paliers d'outils principaux :
## Pelle -> Pioche -> Marteau-piqueur -> Foreuse laser.

const MAX_TIER: int = 4

const TIERS: Dictionary = {
	1: {
		"name": "Pelle",
		"cost": 0,
		"hardness": 1,
		"radius_bonus": 0.0,
		"strength_bonus": 0.0,
		"interval_mult": 1.0,
		"desc": "Creuse l'herbe et la terre (Dureté 1).",
	},
	2: {
		"name": "Pioche",
		"cost": 120,
		"hardness": 2,
		"radius_bonus": 0.25,
		"strength_bonus": 1.4,
		"interval_mult": 0.92,
		"desc": "Brise la Roche calcaire (Dureté 2) + meilleur rayon.",
	},
	3: {
		"name": "Marteau-piqueur",
		"cost": 650,
		"hardness": 3,
		"radius_bonus": 0.55,
		"strength_bonus": 3.1,
		"interval_mult": 0.80,
		"desc": "Perce le Granit profond (Dureté 3) rapidement.",
	},
	4: {
		"name": "Foreuse laser",
		"cost": 2600,
		"hardness": 4,
		"radius_bonus": 0.95,
		"strength_bonus": 5.4,
		"interval_mult": 0.68,
		"desc": "Pulvérise le Basalte de Cobalt (Dureté 4) à grande vitesse.",
	},
}


static func get_tier_info(tier: int) -> Dictionary:
	var clamped: int = clampi(tier, 1, MAX_TIER)
	return TIERS[clamped]


static func get_tier_name(tier: int) -> String:
	return String(get_tier_info(tier)["name"])


static func get_tier_cost(tier: int) -> int:
	return int(get_tier_info(tier)["cost"])


static func get_tier_description(tier: int) -> String:
	return String(get_tier_info(tier)["desc"])
