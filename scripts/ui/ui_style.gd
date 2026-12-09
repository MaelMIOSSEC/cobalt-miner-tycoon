class_name UIStyle
extends RefCounted

## Utilitaires de construction de StyleBoxFlat et de micro-interactions
## pour garantir une charte visuelle industrielle & chaleureuse homogène.

const SHARED_THEME: Theme = preload("res://ui/cobalt_industrial_theme.tres")


static func make_box(
	bg_color: Color,
	border_color: Color = UIPalette.COPPER_BORDER_SOFT,
	border_width: int = UIPalette.BORDER_THIN,
	radius: int = UIPalette.RADIUS_MD,
	shadow_size: int = 6,
	pad_h: int = 12,
	pad_v: int = 10
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	if shadow_size > 0:
		box.shadow_color = UIPalette.SHADOW_SOFT
		box.shadow_size = shadow_size
		box.shadow_offset = Vector2(0.0, 3.0)
	return box


static func make_hud_panel(accent_edge: Color = UIPalette.COPPER_PRIMARY) -> StyleBoxFlat:
	var box: StyleBoxFlat = make_box(
		UIPalette.SURFACE_HUD,
		UIPalette.COPPER_BORDER_SOFT,
		1,
		UIPalette.RADIUS_MD,
		8,
		14,
		10
	)
	box.border_width_top = 2
	box.border_color = accent_edge
	box.shadow_color = UIPalette.SHADOW_DEEP
	return box


static func make_card_box(accent_left: Color = UIPalette.COPPER_BORDER, bg: Color = UIPalette.SURFACE_ELEVATED) -> StyleBoxFlat:
	var box: StyleBoxFlat = make_box(bg, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_MD, 4, 14, 10)
	box.border_width_left = 4
	box.border_color = accent_left
	return box


static func make_pill_box(bg_color: Color, border_color: Color, pad_h: int = 14, pad_v: int = 7) -> StyleBoxFlat:
	var box: StyleBoxFlat = make_box(bg_color, border_color, 1, UIPalette.RADIUS_LG, 8, pad_h, pad_v)
	box.shadow_color = UIPalette.SHADOW_DEEP
	return box


static func make_bar_bg(radius: int = 4) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UIPalette.SURFACE_INSET
	box.border_color = UIPalette.COPPER_BORDER_SOFT
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box


static func make_bar_fill(fill_color: Color, radius: int = 4) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill_color
	box.set_corner_radius_all(radius)
	box.border_width_top = 1
	box.border_color = fill_color.lightened(0.28)
	return box


static func apply_button_variant(btn: Button, variant: String) -> void:
	var normal_bg: Color
	var hover_bg: Color
	var pressed_bg: Color
	var border_col: Color
	var hover_border: Color
	var text_col: Color = UIPalette.TEXT_PRIMARY
	var border_w: int = 1
	var bottom_w: int = 3

	match variant:
		"primary":
			normal_bg = UIPalette.AMBER_FILL
			hover_bg = UIPalette.AMBER_FILL_HOVER
			pressed_bg = UIPalette.AMBER_FILL_PRESSED
			border_col = UIPalette.AMBER_WARM
			hover_border = UIPalette.AMBER_SOFT
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 2
			bottom_w = 4
		"cobalt":
			normal_bg = UIPalette.COBALT_FILL
			hover_bg = UIPalette.COBALT_FILL_HOVER
			pressed_bg = UIPalette.COBALT_FILL_PRESSED
			border_col = UIPalette.COBALT_ELECTRIC
			hover_border = UIPalette.COBALT_GLOW
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 1
			bottom_w = 3
		"success":
			normal_bg = UIPalette.SUCCESS_FILL
			hover_bg = UIPalette.SUCCESS_FILL_HOVER
			pressed_bg = UIPalette.SUCCESS_FILL_PRESSED
			border_col = UIPalette.SUCCESS
			hover_border = UIPalette.SUCCESS_SOFT
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 1
			bottom_w = 3
		"danger":
			normal_bg = UIPalette.URGENT_FILL
			hover_bg = UIPalette.URGENT_FILL_HOVER
			pressed_bg = UIPalette.URGENT_FILL_PRESSED
			border_col = UIPalette.URGENT
			hover_border = UIPalette.URGENT_SOFT
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 1
			bottom_w = 3
		"ghost_danger":
			normal_bg = Color(0.18, 0.14, 0.13, 0.90)
			hover_bg = UIPalette.URGENT_FILL
			pressed_bg = UIPalette.URGENT_FILL_PRESSED
			border_col = Color(0.55, 0.25, 0.18, 0.80)
			hover_border = UIPalette.URGENT
			text_col = UIPalette.URGENT_SOFT
			border_w = 1
			bottom_w = 2
		_:
			normal_bg = UIPalette.SURFACE_ELEVATED
			hover_bg = UIPalette.SURFACE_HOVER
			pressed_bg = UIPalette.SURFACE_INSET
			border_col = UIPalette.COPPER_BORDER
			hover_border = UIPalette.COPPER_BRIGHT
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 1
			bottom_w = 3

	var normal: StyleBoxFlat = _make_btn_box(normal_bg, border_col, border_w, bottom_w, 5)
	var hover: StyleBoxFlat = _make_btn_box(hover_bg, hover_border, border_w, bottom_w, 8)
	var pressed: StyleBoxFlat = _make_btn_box(pressed_bg, border_col, border_w, 1, 2)
	var disabled: StyleBoxFlat = _make_btn_box(
		Color(0.13, 0.125, 0.12, 0.65),
		Color(0.28, 0.25, 0.22, 0.45),
		1,
		1,
		0
	)
	var focus: StyleBoxFlat = _make_btn_box(hover_bg, UIPalette.COBALT_ELECTRIC, 2, bottom_w, 6)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", UIPalette.TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", UIPalette.TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", UIPalette.TEXT_MUTED)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	attach_button_fx(btn)


static func _make_btn_box(
	bg_color: Color,
	border_color: Color,
	border_w: int,
	bottom_w: int,
	shadow_size: int
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_w)
	box.border_width_bottom = bottom_w
	box.set_corner_radius_all(UIPalette.RADIUS_MD)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	if shadow_size > 0:
		box.shadow_color = UIPalette.SHADOW_SOFT
		box.shadow_size = shadow_size
		box.shadow_offset = Vector2(0.0, 2.0)
	return box


static func attach_button_fx(btn: Button) -> void:
	if btn.has_meta("_ui_fx_attached"):
		return
	btn.set_meta("_ui_fx_attached", true)
	btn.mouse_entered.connect(func() -> void:
		if btn.disabled:
			return
		var tw: Tween = btn.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.06, 1.04, 1.01, 1.0), 0.10)
	)
	btn.mouse_exited.connect(func() -> void:
		var tw: Tween = btn.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.14)
	)
	btn.button_down.connect(func() -> void:
		if btn.disabled:
			return
		btn.modulate = Color(0.92, 0.90, 0.88, 1.0)
	)
	btn.button_up.connect(func() -> void:
		btn.modulate = Color(1.03, 1.01, 1.0, 1.0)
	)


static func animate_modal_open(panel: Control, backdrop: Control = null) -> void:
	var ref_size: Vector2 = panel.size if panel.size.x > 1.0 and panel.size.y > 1.0 else panel.get_combined_minimum_size()
	panel.pivot_offset = ref_size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.96, 0.96)
	var tw: Tween = panel.create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18)
	if backdrop != null:
		backdrop.modulate.a = 0.0
		tw.tween_property(backdrop, "modulate:a", 1.0, 0.18)
