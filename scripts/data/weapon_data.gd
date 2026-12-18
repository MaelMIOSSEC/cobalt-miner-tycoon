class_name WeaponData
extends Resource

## Données d'une arme (mêlée ou distance) sérialisées en .tres dans res://resources/weapons/.

enum WeaponType {
	MELEE = 0,
	RANGED = 1,
}

@export var weapon_id: String = ""
@export var display_name: String = ""
@export var weapon_type: WeaponType = WeaponType.MELEE
@export var damage: float = 20.0
@export var attack_range: float = 2.6
@export var attack_cooldown: float = 0.35
@export var cost: int = 200
@export var is_illegal: bool = true
@export var description: String = ""
@export var accent_color: Color = Color(0.9608, 0.6196, 0.0431, 1.0)
@export var model_path: String = ""
