class_name StrataData
extends RefCounted

## Définition des couches géologiques (profondeur, dureté requise et palette de couleurs).

enum LayerId {
	GRASS = 0,
	DIRT = 1,
	LIMESTONE = 2,
	DEEP_GRANITE = 3,
	COBALT_BASALT = 4,
	BEDROCK = 5,
}

const TOOL_NAMES: Dictionary = {
	1: "Pelle",
	2: "Pioche",
	3: "Marteau-piqueur",
	4: "Foreuse laser",
	999: "Indestructible",
}

# Couleurs de base par couche (palette naturelle réaliste et sobre, sans teintes flashy)
const COLOR_GRASS_A: Color = Color(0.18, 0.26, 0.14)
const COLOR_GRASS_B: Color = Color(0.27, 0.35, 0.18)
const COLOR_DIRT_A: Color = Color(0.32, 0.25, 0.19)
const COLOR_DIRT_B: Color = Color(0.24, 0.19, 0.14)
const COLOR_LIMESTONE_A: Color = Color(0.48, 0.46, 0.43)
const COLOR_LIMESTONE_B: Color = Color(0.40, 0.39, 0.36)
const COLOR_GRANITE_A: Color = Color(0.28, 0.29, 0.33)
const COLOR_GRANITE_B: Color = Color(0.22, 0.23, 0.27)
const COLOR_BASALT_A: Color = Color(0.15, 0.18, 0.24)
const COLOR_BASALT_B: Color = Color(0.11, 0.13, 0.19)
const COLOR_BEDROCK: Color = Color(0.08, 0.09, 0.10)

# Seuils de profondeur (en mètres, Y négatif sous la surface)
const DIRT_MAX_DEPTH: float = -12.0
const LIMESTONE_MAX_DEPTH: float = -28.0
const GRANITE_MAX_DEPTH: float = -52.0


static func get_layer_at_depth(effective_y: float) -> int:
	if effective_y <= GameConfig.BEDROCK_Y:
		return LayerId.BEDROCK
	if effective_y <= GRANITE_MAX_DEPTH:
		return LayerId.COBALT_BASALT
	if effective_y <= LIMESTONE_MAX_DEPTH:
		return LayerId.DEEP_GRANITE
	if effective_y <= DIRT_MAX_DEPTH:
		return LayerId.LIMESTONE
	return LayerId.DIRT


static func get_hardness_for_layer(layer_id: int) -> int:
	match layer_id:
		LayerId.GRASS, LayerId.DIRT:
			return 1
		LayerId.LIMESTONE:
			return 2
		LayerId.DEEP_GRANITE:
			return 3
		LayerId.COBALT_BASALT:
			return 4
		_:
			return 999


static func get_required_tool_name(hardness: int) -> String:
	return String(TOOL_NAMES.get(hardness, "Outil supérieur"))


static func get_layer_display_name(layer_id: int) -> String:
	match layer_id:
		LayerId.GRASS:
			return "Surface"
		LayerId.DIRT:
			return "Terre"
		LayerId.LIMESTONE:
			return "Roche calcaire"
		LayerId.DEEP_GRANITE:
			return "Granit profond"
		LayerId.COBALT_BASALT:
			return "Basalte de Cobalt"
		_:
			return "Socle indestructible"
