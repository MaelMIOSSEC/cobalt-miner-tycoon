class_name HudIcon
extends Control

## Icônes vectorielles procédurales (zéro asset externe) fidèles à maquettes_ui.html.
## Nettes à toutes les résolutions via _draw().

enum IconType {
	COIN = 0,
	DRONE = 1,
	STAR = 2,
	WARNING = 3,
	BOLT = 4,
	TREND_UP = 5,
	COBALT_CRYSTAL = 6,
	LOGO_COBALT_O = 7,
	CLOCK = 8,
	SHOVEL = 9,
	PICKAXE = 10,
	JACKHAMMER = 11,
	DRILL_ARM = 12,
	GAUNTLET = 13,
	WRENCH = 14,
	GEAR = 15,
	HELP = 16,
	BAR_CHART = 17,
	SLIDERS = 18,
	KEYBOARD = 19,
	HOPPER = 20,
	DRILL_MACHINE = 21,
	CONVEYOR = 22,
	REFINERY = 23,
	PAUSE_BARS = 24,
	DYNAMITE = 25,
}

@export var icon_type: IconType = IconType.COIN:
	set(value):
		icon_type = value
		queue_redraw()

@export var primary_color: Color = Color(0.9843, 0.7490, 0.1412, 1.0):
	set(value):
		primary_color = value
		queue_redraw()


func _draw() -> void:
	match icon_type:
		IconType.COIN:
			_draw_coin()
		IconType.DRONE:
			_draw_robot()
		IconType.STAR:
			_draw_star()
		IconType.WARNING:
			_draw_warning()
		IconType.BOLT:
			_draw_bolt()
		IconType.TREND_UP:
			_draw_trend_up()
		IconType.COBALT_CRYSTAL:
			_draw_cobalt_crystal()
		IconType.LOGO_COBALT_O:
			_draw_logo_cobalt_o()
		IconType.CLOCK:
			_draw_clock()
		IconType.SHOVEL:
			_draw_shovel()
		IconType.PICKAXE:
			_draw_pickaxe()
		IconType.JACKHAMMER:
			_draw_jackhammer()
		IconType.DRILL_ARM:
			_draw_drill_arm()
		IconType.GAUNTLET:
			_draw_gauntlet()
		IconType.WRENCH:
			_draw_wrench()
		IconType.GEAR:
			_draw_gear()
		IconType.HELP:
			_draw_help()
		IconType.BAR_CHART:
			_draw_bar_chart()
		IconType.SLIDERS:
			_draw_sliders()
		IconType.KEYBOARD:
			_draw_keyboard()
		IconType.HOPPER:
			_draw_hopper()
		IconType.DRILL_MACHINE:
			_draw_drill_machine()
		IconType.CONVEYOR:
			_draw_conveyor()
		IconType.REFINERY:
			_draw_refinery()
		IconType.PAUSE_BARS:
			_draw_pause_bars()
		IconType.DYNAMITE:
			_draw_dynamite()


func _u() -> float:
	return minf(size.x, size.y)


func _c() -> Vector2:
	return size * 0.5


func _draw_coin() -> void:
	var c: Vector2 = _c()
	var r: float = _u() * 0.44
	draw_circle(c + Vector2(1.0, 2.0), r + 1.8, Color(0.0, 0.0, 0.0, 0.72))
	draw_circle(c, r + 1.8, Color(0.118, 0.125, 0.141, 1.0))
	draw_circle(c, r, Color(0.706, 0.325, 0.035, 1.0))
	draw_circle(c, r * 0.82, primary_color)
	draw_arc(c, r * 0.62, 0.0, TAU, 28, Color(0.996, 0.941, 0.541, 0.92), maxf(1.2, r * 0.09), true)
	# Symbole € vectoriel net
	var dark: Color = Color(0.471, 0.208, 0.059, 1.0)
	var lw: float = maxf(1.6, r * 0.13)
	draw_arc(c + Vector2(r * 0.06, 0.0), r * 0.32, PI * 0.32, PI * 1.68, 16, dark, lw, true)
	draw_line(c + Vector2(-r * 0.36, -r * 0.10), c + Vector2(r * 0.16, -r * 0.10), dark, lw * 0.85, true)
	draw_line(c + Vector2(-r * 0.36, r * 0.10), c + Vector2(r * 0.12, r * 0.10), dark, lw * 0.85, true)


func _draw_robot() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var col_body: Color = Color(0.953, 0.957, 0.965, 1.0)
	var col_eye: Color = Color(0.220, 0.741, 0.973, 1.0)
	var col_leg: Color = Color(0.961, 0.620, 0.043, 1.0)
	var head: Rect2 = Rect2(ox + s * 0.22, oy + s * 0.16, s * 0.56, s * 0.44)
	draw_rect(head, Color(0.14, 0.16, 0.20, 1.0), true)
	draw_rect(head, col_body, false, maxf(1.6, s * 0.08))
	draw_circle(Vector2(ox + s * 0.40, oy + s * 0.38), s * 0.07, col_eye)
	draw_circle(Vector2(ox + s * 0.60, oy + s * 0.38), s * 0.07, col_eye)
	draw_line(Vector2(ox + s * 0.35, oy + s * 0.60), Vector2(ox + s * 0.35, oy + s * 0.86), col_leg, maxf(1.8, s * 0.09))
	draw_line(Vector2(ox + s * 0.65, oy + s * 0.60), Vector2(ox + s * 0.65, oy + s * 0.86), col_leg, maxf(1.8, s * 0.09))


func _draw_star() -> void:
	var c: Vector2 = _c()
	var r_out: float = _u() * 0.44
	var r_in: float = r_out * 0.44
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(10):
		var ang: float = -PI * 0.5 + float(i) * PI / 5.0
		var rad: float = r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, primary_color)


func _draw_warning() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.50, oy + s * 0.10),
		Vector2(ox + s * 0.92, oy + s * 0.86),
		Vector2(ox + s * 0.08, oy + s * 0.86),
	])
	draw_colored_polygon(pts, primary_color)
	var dark: Color = Color(0.094, 0.102, 0.122, 1.0)
	draw_rect(Rect2(ox + s * 0.45, oy + s * 0.36, s * 0.10, s * 0.27), dark)
	draw_rect(Rect2(ox + s * 0.45, oy + s * 0.70, s * 0.10, s * 0.09), dark)


func _draw_bolt() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.56, oy + s * 0.08),
		Vector2(ox + s * 0.18, oy + s * 0.56),
		Vector2(ox + s * 0.48, oy + s * 0.56),
		Vector2(ox + s * 0.42, oy + s * 0.92),
		Vector2(ox + s * 0.84, oy + s * 0.42),
		Vector2(ox + s * 0.54, oy + s * 0.42),
	])
	draw_colored_polygon(pts, primary_color)


func _draw_trend_up() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var lw: float = maxf(1.8, s * 0.12)
	var p0: Vector2 = Vector2(ox + s * 0.14, oy + s * 0.74)
	var p1: Vector2 = Vector2(ox + s * 0.42, oy + s * 0.46)
	var p2: Vector2 = Vector2(ox + s * 0.58, oy + s * 0.62)
	var p3: Vector2 = Vector2(ox + s * 0.86, oy + s * 0.26)
	draw_line(p0, p1, primary_color, lw, true)
	draw_line(p1, p2, primary_color, lw, true)
	draw_line(p2, p3, primary_color, lw, true)
	draw_line(Vector2(ox + s * 0.62, oy + s * 0.26), p3, primary_color, lw, true)
	draw_line(p3, Vector2(ox + s * 0.86, oy + s * 0.50), primary_color, lw, true)


func _draw_cobalt_crystal() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.50, oy + s * 0.08),
		Vector2(ox + s * 0.86, oy + s * 0.38),
		Vector2(ox + s * 0.70, oy + s * 0.88),
		Vector2(ox + s * 0.30, oy + s * 0.88),
		Vector2(ox + s * 0.14, oy + s * 0.38),
	])
	draw_colored_polygon(pts, primary_color)
	var hi: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.50, oy + s * 0.08),
		Vector2(ox + s * 0.86, oy + s * 0.38),
		Vector2(ox + s * 0.50, oy + s * 0.48),
	])
	draw_colored_polygon(hi, primary_color.lightened(0.42))
	var sh: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.50, oy + s * 0.48),
		Vector2(ox + s * 0.86, oy + s * 0.38),
		Vector2(ox + s * 0.70, oy + s * 0.88),
		Vector2(ox + s * 0.50, oy + s * 0.78),
	])
	draw_colored_polygon(sh, primary_color.darkened(0.28))


func _draw_logo_cobalt_o() -> void:
	var c: Vector2 = _c()
	var r: float = _u() * 0.45
	# Ombre marquée identique au logo MINE DE COBALT
	draw_circle(c + Vector2(0.0, 4.0), r + 1.5, Color(0.067, 0.075, 0.090, 0.92))
	# Anneau O épais gris foncé -> blanc cassé -> cœur ardoise
	draw_circle(c, r, Color(0.216, 0.255, 0.318, 1.0))          # #374151
	draw_circle(c, r * 0.85, Color(0.953, 0.957, 0.965, 1.0))  # #F3F4F6
	draw_circle(c, r * 0.48, Color(0.125, 0.133, 0.149, 1.0))  # #202226
	# Cristal bleu cobalt intégré dans le O
	var crystal: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -r * 0.74),
		c + Vector2(r * 0.38, -r * 0.22),
		c + Vector2(r * 0.20, r * 0.54),
		c + Vector2(-r * 0.20, r * 0.54),
		c + Vector2(-r * 0.38, -r * 0.22),
	])
	draw_colored_polygon(crystal, Color(0.220, 0.741, 0.973, 1.0)) # #38BDF8
	var hi: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -r * 0.74),
		c + Vector2(r * 0.38, -r * 0.22),
		c + Vector2(0.0, -r * 0.06),
	])
	draw_colored_polygon(hi, Color(0.729, 0.902, 0.992, 1.0)) # #BAE6FD
	var deep: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -r * 0.06),
		c + Vector2(r * 0.38, -r * 0.22),
		c + Vector2(r * 0.20, r * 0.54),
		c + Vector2(0.0, r * 0.36),
	])
	draw_colored_polygon(deep, Color(0.008, 0.518, 0.780, 1.0)) # #0284C7
	var outline: PackedVector2Array = crystal.duplicate()
	outline.append(crystal[0])
	draw_polyline(outline, Color(0.118, 0.161, 0.231, 1.0), 1.6, true)


func _draw_clock() -> void:
	var c: Vector2 = _c()
	var r: float = _u() * 0.39
	var lw: float = maxf(1.8, _u() * 0.10)
	draw_arc(c, r, 0.0, TAU, 24, primary_color, lw, true)
	draw_line(c, c + Vector2(0.0, -r * 0.54), primary_color, lw, true)
	draw_line(c, c + Vector2(r * 0.42, r * 0.26), primary_color, lw, true)


func _draw_shovel() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_line(Vector2(ox + s * 0.24, oy + s * 0.76), Vector2(ox + s * 0.64, oy + s * 0.36), Color(0.796, 0.835, 0.882, 1.0), maxf(2.4, s * 0.10), true)
	var blade: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.56, oy + s * 0.22),
		Vector2(ox + s * 0.80, oy + s * 0.46),
		Vector2(ox + s * 0.66, oy + s * 0.58),
		Vector2(ox + s * 0.44, oy + s * 0.36),
	])
	draw_colored_polygon(blade, Color(0.580, 0.639, 0.722, 1.0))
	draw_line(Vector2(ox + s * 0.18, oy + s * 0.70), Vector2(ox + s * 0.30, oy + s * 0.82), Color(0.961, 0.620, 0.043, 1.0), maxf(2.4, s * 0.10), true)


func _draw_pickaxe() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_line(Vector2(ox + s * 0.24, oy + s * 0.76), Vector2(ox + s * 0.68, oy + s * 0.32), Color(0.706, 0.482, 0.282, 1.0), maxf(2.4, s * 0.10), true)
	var head: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.34, oy + s * 0.20),
		Vector2(ox + s * 0.66, oy + s * 0.26),
		Vector2(ox + s * 0.80, oy + s * 0.62),
		Vector2(ox + s * 0.68, oy + s * 0.58),
		Vector2(ox + s * 0.56, oy + s * 0.36),
		Vector2(ox + s * 0.32, oy + s * 0.32),
	])
	draw_colored_polygon(head, Color(0.796, 0.835, 0.882, 1.0))


func _draw_jackhammer() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.26, oy + s * 0.16, s * 0.48, s * 0.12), Color(0.984, 0.749, 0.141, 1.0))
	draw_rect(Rect2(ox + s * 0.36, oy + s * 0.28, s * 0.28, s * 0.36), Color(0.961, 0.510, 0.125, 1.0))
	draw_rect(Rect2(ox + s * 0.43, oy + s * 0.64, s * 0.14, s * 0.12), Color(0.580, 0.639, 0.722, 1.0))
	var tip: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.44, oy + s * 0.76),
		Vector2(ox + s * 0.56, oy + s * 0.76),
		Vector2(ox + s * 0.50, oy + s * 0.92),
	])
	draw_colored_polygon(tip, Color(0.220, 0.741, 0.973, 1.0))


func _draw_drill_arm() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.14, oy + s * 0.34, s * 0.34, s * 0.32), Color(0.392, 0.455, 0.545, 1.0))
	var cone: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.48, oy + s * 0.30),
		Vector2(ox + s * 0.90, oy + s * 0.50),
		Vector2(ox + s * 0.48, oy + s * 0.70),
	])
	draw_colored_polygon(cone, Color(0.220, 0.741, 0.973, 1.0))
	draw_line(Vector2(ox + s * 0.58, oy + s * 0.36), Vector2(ox + s * 0.58, oy + s * 0.64), Color(0.118, 0.161, 0.231, 1.0), 1.8)
	draw_line(Vector2(ox + s * 0.72, oy + s * 0.42), Vector2(ox + s * 0.72, oy + s * 0.58), Color(0.118, 0.161, 0.231, 1.0), 1.8)


func _draw_gauntlet() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.28, oy + s * 0.38, s * 0.44, s * 0.44), Color(0.851, 0.467, 0.024, 1.0))
	for i: int in range(4):
		var fx: float = ox + s * (0.28 + float(i) * 0.115)
		draw_rect(Rect2(fx, oy + s * 0.18, s * 0.085, s * 0.22), Color(0.961, 0.620, 0.043, 1.0))
	draw_circle(Vector2(ox + s * 0.50, oy + s * 0.58), s * 0.08, Color(0.220, 0.741, 0.973, 1.0))
	draw_circle(Vector2(ox + s * 0.38, oy + s * 0.46), s * 0.045, Color(0.659, 0.333, 0.969, 1.0))
	draw_circle(Vector2(ox + s * 0.62, oy + s * 0.46), s * 0.045, Color(0.937, 0.267, 0.267, 1.0))


func _draw_wrench() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var lw: float = maxf(2.0, s * 0.12)
	draw_line(Vector2(ox + s * 0.20, oy + s * 0.80), Vector2(ox + s * 0.68, oy + s * 0.32), primary_color, lw, true)
	draw_arc(Vector2(ox + s * 0.72, oy + s * 0.28), s * 0.17, PI * 0.2, PI * 1.85, 16, primary_color, lw * 0.85, true)
	draw_line(Vector2(ox + s * 0.16, oy + s * 0.84), Vector2(ox + s * 0.34, oy + s * 0.66), Color(0.220, 0.741, 0.973, 1.0), lw, true)


func _draw_gear() -> void:
	var c: Vector2 = _c()
	var r: float = _u() * 0.30
	var lw: float = maxf(1.8, _u() * 0.10)
	draw_arc(c, r, 0.0, TAU, 20, primary_color, lw, true)
	for i: int in range(8):
		var a: float = float(i) * TAU / 8.0
		var dir: Vector2 = Vector2(cos(a), sin(a))
		draw_line(c + dir * (r * 1.05), c + dir * (r * 1.48), primary_color, lw, true)


func _draw_help() -> void:
	var c: Vector2 = _c()
	var r: float = _u() * 0.40
	var lw: float = maxf(1.8, _u() * 0.09)
	draw_arc(c, r, 0.0, TAU, 24, primary_color, lw, true)
	draw_arc(c + Vector2(0.0, -r * 0.18), r * 0.28, -PI * 0.95, PI * 0.35, 14, Color(0.953, 0.957, 0.965, 1.0), lw, true)
	draw_line(c + Vector2(0.0, r * 0.08), c + Vector2(0.0, r * 0.28), Color(0.953, 0.957, 0.965, 1.0), lw, true)
	draw_circle(c + Vector2(0.0, r * 0.50), maxf(1.5, lw * 0.65), Color(0.220, 0.741, 0.973, 1.0))


func _draw_bar_chart() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.16, oy + s * 0.50, s * 0.18, s * 0.36), Color(0.220, 0.741, 0.973, 1.0))
	draw_rect(Rect2(ox + s * 0.41, oy + s * 0.32, s * 0.18, s * 0.54), Color(0.961, 0.620, 0.043, 1.0))
	draw_rect(Rect2(ox + s * 0.66, oy + s * 0.16, s * 0.18, s * 0.70), Color(0.133, 0.773, 0.369, 1.0))


func _draw_sliders() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var lw: float = maxf(1.8, s * 0.09)
	draw_line(Vector2(ox + s * 0.14, oy + s * 0.32), Vector2(ox + s * 0.86, oy + s * 0.32), primary_color, lw, true)
	draw_circle(Vector2(ox + s * 0.62, oy + s * 0.32), s * 0.11, primary_color)
	draw_line(Vector2(ox + s * 0.14, oy + s * 0.68), Vector2(ox + s * 0.86, oy + s * 0.68), primary_color, lw, true)
	draw_circle(Vector2(ox + s * 0.38, oy + s * 0.68), s * 0.11, primary_color)


func _draw_keyboard() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.08, oy + s * 0.24, s * 0.84, s * 0.52), Color(0.10, 0.11, 0.14, 1.0), true)
	draw_rect(Rect2(ox + s * 0.08, oy + s * 0.24, s * 0.84, s * 0.52), primary_color, false, maxf(1.5, s * 0.08))
	for i: int in range(3):
		draw_rect(Rect2(ox + s * (0.20 + float(i) * 0.22), oy + s * 0.38, s * 0.14, s * 0.10), Color(0.95, 0.96, 0.97, 1.0))
	draw_rect(Rect2(ox + s * 0.30, oy + s * 0.56, s * 0.40, s * 0.10), Color(0.961, 0.620, 0.043, 1.0))


func _draw_hopper() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.12, oy + s * 0.20),
		Vector2(ox + s * 0.88, oy + s * 0.20),
		Vector2(ox + s * 0.62, oy + s * 0.58),
		Vector2(ox + s * 0.62, oy + s * 0.86),
		Vector2(ox + s * 0.38, oy + s * 0.86),
		Vector2(ox + s * 0.38, oy + s * 0.58),
		Vector2(ox + s * 0.12, oy + s * 0.20),
	])
	draw_polyline(pts, primary_color, maxf(1.8, s * 0.09), true)


func _draw_drill_machine() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.20, oy + s * 0.16, s * 0.60, s * 0.36), Color(0.961, 0.510, 0.125, 1.0))
	var bit: PackedVector2Array = PackedVector2Array([
		Vector2(ox + s * 0.32, oy + s * 0.52),
		Vector2(ox + s * 0.68, oy + s * 0.52),
		Vector2(ox + s * 0.50, oy + s * 0.90),
	])
	draw_colored_polygon(bit, Color(0.796, 0.835, 0.882, 1.0))


func _draw_conveyor() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	var lw: float = maxf(2.0, s * 0.10)
	draw_line(Vector2(ox + s * 0.16, oy + s * 0.50), Vector2(ox + s * 0.50, oy + s * 0.50), Color(0.220, 0.741, 0.973, 1.0), lw, true)
	draw_line(Vector2(ox + s * 0.50, oy + s * 0.50), Vector2(ox + s * 0.82, oy + s * 0.24), Color(0.220, 0.741, 0.973, 1.0), lw, true)
	draw_line(Vector2(ox + s * 0.50, oy + s * 0.50), Vector2(ox + s * 0.82, oy + s * 0.76), Color(0.220, 0.741, 0.973, 1.0), lw, true)
	draw_circle(Vector2(ox + s * 0.50, oy + s * 0.50), s * 0.12, Color(0.961, 0.620, 0.043, 1.0))


func _draw_refinery() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.16, oy + s * 0.42, s * 0.68, s * 0.42), Color(0.200, 0.255, 0.333, 1.0))
	draw_rect(Rect2(ox + s * 0.16, oy + s * 0.42, s * 0.68, s * 0.42), Color(0.220, 0.741, 0.973, 1.0), false, 1.6)
	draw_rect(Rect2(ox + s * 0.28, oy + s * 0.16, s * 0.14, s * 0.26), Color(0.580, 0.639, 0.722, 1.0))
	draw_rect(Rect2(ox + s * 0.58, oy + s * 0.22, s * 0.14, s * 0.20), Color(0.961, 0.510, 0.125, 1.0))


func _draw_pause_bars() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.18, oy + s * 0.12, s * 0.24, s * 0.76), primary_color)
	draw_rect(Rect2(ox + s * 0.58, oy + s * 0.12, s * 0.24, s * 0.76), primary_color)


func _draw_dynamite() -> void:
	var s: float = _u()
	var ox: float = (size.x - s) * 0.5
	var oy: float = (size.y - s) * 0.5
	draw_rect(Rect2(ox + s * 0.32, oy + s * 0.34, s * 0.36, s * 0.52), Color(0.937, 0.267, 0.267, 1.0))
	draw_rect(Rect2(ox + s * 0.30, oy + s * 0.54, s * 0.40, s * 0.10), Color(0.15, 0.16, 0.20, 1.0))
	draw_line(Vector2(ox + s * 0.50, oy + s * 0.34), Vector2(ox + s * 0.64, oy + s * 0.16), Color(0.984, 0.749, 0.141, 1.0), 2.0, true)
	draw_circle(Vector2(ox + s * 0.66, oy + s * 0.14), s * 0.08, Color(0.996, 0.941, 0.541, 1.0))
