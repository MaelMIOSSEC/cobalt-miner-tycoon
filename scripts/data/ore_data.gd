class_name OreData
extends RefCounted

## Définitions des 4 types de minerais souterrains (Fer, Or, Cobalt, Diamant) :
## profondeurs d'apparition, poids en sac, valeur en $, apparence procédurale.

enum OreType {
	IRON = 0,
	GOLD = 1,
	COBALT = 2,
	DIAMOND = 3,
}

const ALL_TYPES: Array[int] = [
	OreType.IRON,
	OreType.GOLD,
	OreType.COBALT,
	OreType.DIAMOND,
]

const SPECS: Dictionary = {
	OreType.IRON: {
		"name": "Fer",
		"value": 12,
		"weight": 1,
		"min_y": -32.0,
		"max_y": -1.8,
		"color": Color(0.68, 0.72, 0.78),
		"emission": Color(0.20, 0.24, 0.30),
		"emission_energy": 0.25,
		"metallic": 0.85,
		"roughness": 0.32,
		"has_light": false,
		"light_color": Color(0.7, 0.75, 0.8),
		"scale": 0.95,
	},
	OreType.GOLD: {
		"name": "Or",
		"value": 40,
		"weight": 2,
		"min_y": -52.0,
		"max_y": -10.5,
		"color": Color(1.0, 0.80, 0.22),
		"emission": Color(0.95, 0.68, 0.12),
		"emission_energy": 0.55,
		"metallic": 0.92,
		"roughness": 0.22,
		"has_light": false,
		"light_color": Color(1.0, 0.82, 0.3),
		"scale": 1.0,
	},
	OreType.COBALT: {
		"name": "Cobalt",
		"value": 110,
		"weight": 2,
		"min_y": -77.5,
		"max_y": -21.0,
		"color": Color(0.18, 0.62, 1.0),
		"emission": Color(0.14, 0.56, 1.0),
		"emission_energy": 2.8,
		"metallic": 0.65,
		"roughness": 0.18,
		"has_light": true,
		"light_color": Color(0.22, 0.66, 1.0),
		"scale": 1.12,
	},
	OreType.DIAMOND: {
		"name": "Diamant",
		"value": 320,
		"weight": 3,
		"min_y": -77.5,
		"max_y": -44.0,
		"color": Color(0.76, 0.97, 1.0),
		"emission": Color(0.58, 0.94, 1.0),
		"emission_energy": 3.4,
		"metallic": 0.35,
		"roughness": 0.08,
		"has_light": true,
		"light_color": Color(0.68, 0.96, 1.0),
		"scale": 1.05,
	},
}


static func get_spec(ore_type: int) -> Dictionary:
	return SPECS.get(ore_type, SPECS[OreType.IRON])


static func get_ore_name(ore_type: int) -> String:
	return String(get_spec(ore_type)["name"])


static func get_value(ore_type: int) -> int:
	return int(get_spec(ore_type)["value"])


static func get_weight(ore_type: int) -> int:
	return int(get_spec(ore_type)["weight"])


static func get_color(ore_type: int) -> Color:
	return get_spec(ore_type)["color"] as Color
