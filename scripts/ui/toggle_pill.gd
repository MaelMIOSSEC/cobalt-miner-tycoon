class_name TogglePill
extends BaseButton

## Interrupteur pilule moderne (style maquettes_ui.html : .toggle-pill) :
## - Fond vert émeraude (#22C55E) activé / gris ardoise (#373D47) désactivé
## - Pastille circulaire blanche animée par Tween.

const TRACK_ON: Color = Color(0.1333, 0.7725, 0.3686, 1.0)   # #22C55E
const TRACK_OFF: Color = Color(0.2157, 0.2392, 0.2784, 1.0)  # #373D47
const KNOB_COL: Color = Color(1.0, 1.0, 1.0, 1.0)

var _anim_t: float = 0.0
var _tween: Tween


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(44.0, 24.0)


func _ready() -> void:
	_anim_t = 1.0 if button_pressed else 0.0
	toggled.connect(_on_toggled)
	queue_redraw()


func set_pressed_no_signal_animated(pressed_state: bool) -> void:
	set_pressed_no_signal(pressed_state)
	_anim_t = 1.0 if pressed_state else 0.0
	queue_redraw()


func _on_toggled(pressed_state: bool) -> void:
	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(
		func(v: float) -> void:
			_anim_t = v
			queue_redraw(),
		_anim_t,
		1.0 if pressed_state else 0.0,
		0.14
	)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 8.0 or h < 8.0:
		return
	var r: float = h * 0.5
	var track_col: Color = TRACK_OFF.lerp(TRACK_ON, _anim_t)
	if is_hovered():
		track_col = track_col.lightened(0.08)

	# Pilule de fond (2 cercles + rectangle central)
	draw_circle(Vector2(r, r), r, track_col)
	draw_circle(Vector2(w - r, r), r, track_col)
	draw_rect(Rect2(r, 0.0, maxf(0.0, w - 2.0 * r), h), track_col)

	# Pastille blanche avec ombre légère
	var pad: float = 3.0
	var knob_r: float = maxf(4.0, r - pad)
	var knob_x: float = lerpf(r, w - r, _anim_t)
	var knob_center: Vector2 = Vector2(knob_x, r)
	draw_circle(knob_center + Vector2(0.0, 1.2), knob_r, Color(0.0, 0.0, 0.0, 0.30))
	draw_circle(knob_center, knob_r, KNOB_COL)
