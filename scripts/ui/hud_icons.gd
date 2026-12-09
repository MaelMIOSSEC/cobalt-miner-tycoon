class_name HudIcon
extends Control

## Icônes vectorielles procédurales (zéro asset externe) pour le HUD minimaliste :
## - COIN : pièce dorée avec relief et symbole "$"
## - DRONE : silhouette de drone mineur avec anneau bleu cobalt lumineux

enum IconType {
	COIN = 0,
	DRONE = 1,
}

@export var icon_type: IconType = IconType.COIN:
	set(value):
		icon_type = value
		queue_redraw()

@export var primary_color: Color = Color(0.961, 0.651, 0.137, 1.0):
	set(value):
		primary_color = value
		queue_redraw()


func _draw() -> void:
	match icon_type:
		IconType.COIN:
			_draw_coin()
		IconType.DRONE:
			_draw_drone()


func _draw_coin() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.44
	# Ombre portée noire marquée
	draw_circle(c + Vector2(1.5, 2.0), r + 1.5, Color(0.02, 0.02, 0.02, 0.85))
	# Contour sombre net
	draw_circle(c, r + 1.4, Color(0.16, 0.10, 0.02, 1.0))
	# Disque or principal (#F5A623)
	draw_circle(c, r, primary_color)
	# Anneau intérieur lumineux
	draw_arc(c, r * 0.72, 0.0, TAU, 28, Color(1.0, 0.88, 0.48, 0.92), 1.8, true)
	# Barre centrale stylisée (type pièce)
	draw_line(c + Vector2(0.0, -r * 0.46), c + Vector2(0.0, r * 0.46), Color(0.38, 0.22, 0.03, 0.9), 2.0, true)
	draw_arc(c + Vector2(0.0, -r * 0.16), r * 0.20, PI * 0.5, PI * 1.85, 12, Color(0.38, 0.22, 0.03, 0.9), 1.8, true)
	draw_arc(c + Vector2(0.0, r * 0.16), r * 0.20, -PI * 0.5, PI * 0.85, 12, Color(0.38, 0.22, 0.03, 0.9), 1.8, true)


func _draw_drone() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.38
	# Ombre portée
	draw_circle(c + Vector2(1.2, 1.8), r * 1.12, Color(0.02, 0.02, 0.02, 0.82))
	# Anneau de propulsion cyan/cobalt
	draw_arc(c, r * 1.02, 0.0, TAU, 24, Color(0.24, 0.78, 1.0, 0.95), 2.0, true)
	# Bras latéraux
	draw_rect(Rect2(c.x - r * 1.25, c.y - 2.0, r * 2.5, 4.0), Color(0.18, 0.20, 0.24, 1.0))
	# Fuselage ardoise + contour sombre
	draw_circle(c, r * 0.66, Color(0.08, 0.09, 0.11, 1.0))
	draw_circle(c, r * 0.55, Color(0.84, 0.88, 0.94, 1.0))
	# Lentille laser bleu cobalt électrique
	draw_circle(c, r * 0.27, Color(0.18, 0.74, 1.0, 1.0))
