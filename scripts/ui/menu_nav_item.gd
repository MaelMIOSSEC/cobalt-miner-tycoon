class_name MenuNavItem
extends Button

## Bouton de navigation industriel pleine largeur (style Moon Sweepers) :
## - Aucun contour, aucun coin arrondi, fond transparent au repos
## - Au survol ou focus : fond plat gris anthracite (#32363E), barre verticale
##   orange/ambre de 5 px sur le bord gauche et translation douce du texte vers la droite.
## - Supporte un sous-titre discret sous le libellé principal (ex. CONTINUER LA PARTIE).

const HOVER_BG: Color = Color(0.196, 0.212, 0.243, 1.0) # #32363E
const ACCENT_AMBER: Color = Color(0.961, 0.620, 0.043, 1.0) # #F59E0B
const TEXT_IDLE: Color = Color(0.91, 0.92, 0.94, 0.94)
const TEXT_ACTIVE: Color = Color(1.0, 1.0, 1.0, 1.0)
const SUB_IDLE: Color = Color(0.62, 0.65, 0.70, 0.92)
const SUB_ACTIVE: Color = Color(0.84, 0.87, 0.91, 1.0)

const BASE_PAD_LEFT: int = 34
const ACTIVE_PAD_LEFT: int = 44

var _bg_rect: ColorRect
var _accent_bar: ColorRect
var _margin: MarginContainer
var _title_label: Label
var _subtitle_label: Label
var _is_highlighted: bool = false
var _slide_tween: Tween


func _ready() -> void:
	flat = true
	text = ""
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	# Neutralise tous les StyleBox par défaut du Theme pour un look plat sans contour
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty)
	add_theme_stylebox_override("hover", empty)
	add_theme_stylebox_override("pressed", empty)
	add_theme_stylebox_override("focus", empty)
	add_theme_stylebox_override("disabled", empty)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(HOVER_BG.r, HOVER_BG.g, HOVER_BG.b, 0.0)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	_accent_bar = ColorRect.new()
	_accent_bar.anchor_top = 0.0
	_accent_bar.anchor_bottom = 1.0
	_accent_bar.offset_left = 0.0
	_accent_bar.offset_right = 5.0
	_accent_bar.color = Color(ACCENT_AMBER.r, ACCENT_AMBER.g, ACCENT_AMBER.b, 0.0)
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_accent_bar)

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", BASE_PAD_LEFT)
	_margin.add_theme_constant_override("margin_right", 28)
	_margin.add_theme_constant_override("margin_top", 8)
	_margin.add_theme_constant_override("margin_bottom", 8)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 17)
	_title_label.add_theme_color_override("font_color", TEXT_IDLE)
	_title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_title_label.add_theme_constant_override("shadow_offset_x", 1)
	_title_label.add_theme_constant_override("shadow_offset_y", 1)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.visible = false
	_subtitle_label.add_theme_font_size_override("font_size", 11)
	_subtitle_label.add_theme_color_override("font_color", SUB_IDLE)
	_subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_subtitle_label)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)


func setup_item(title_text: String, subtitle_text: String = "", title_size: int = 17, min_height: float = 46.0) -> void:
	custom_minimum_size = Vector2(0.0, min_height)
	_title_label.text = title_text
	_title_label.add_theme_font_size_override("font_size", title_size)
	set_subtitle(subtitle_text)


func set_subtitle(subtitle_text: String) -> void:
	if _subtitle_label == null:
		return
	_subtitle_label.text = subtitle_text
	_subtitle_label.visible = not subtitle_text.is_empty()


func set_highlighted(active: bool, immediate: bool = false) -> void:
	if _is_highlighted == active and not immediate:
		return
	_is_highlighted = active

	var target_pad: int = ACTIVE_PAD_LEFT if active else BASE_PAD_LEFT
	var target_bg_a: float = 1.0 if active else 0.0
	var target_bar_a: float = 1.0 if active else 0.0
	var target_title_col: Color = TEXT_ACTIVE if active else TEXT_IDLE
	var target_sub_col: Color = SUB_ACTIVE if active else SUB_IDLE

	if _slide_tween != null and _slide_tween.is_running():
		_slide_tween.kill()

	if immediate:
		_margin.add_theme_constant_override("margin_left", target_pad)
		_bg_rect.color.a = target_bg_a
		_accent_bar.color.a = target_bar_a
		_title_label.add_theme_color_override("font_color", target_title_col)
		_subtitle_label.add_theme_color_override("font_color", target_sub_col)
		return

	_title_label.add_theme_color_override("font_color", target_title_col)
	_subtitle_label.add_theme_color_override("font_color", target_sub_col)

	var current_pad: int = _margin.get_theme_constant("margin_left")
	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(_bg_rect, "color:a", target_bg_a, 0.12)
	_slide_tween.tween_property(_accent_bar, "color:a", target_bar_a, 0.12)
	_slide_tween.tween_method(
		func(v: float) -> void: _margin.add_theme_constant_override("margin_left", int(round(v))),
		float(current_pad),
		float(target_pad),
		0.14
	)


func _on_mouse_entered() -> void:
	grab_focus()
	set_highlighted(true)


func _on_mouse_exited() -> void:
	if not has_focus():
		set_highlighted(false)


func _on_focus_entered() -> void:
	set_highlighted(true)


func _on_focus_exited() -> void:
	set_highlighted(false)
