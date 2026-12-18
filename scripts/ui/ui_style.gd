class_name UIStyle
extends RefCounted

## Utilitaires de construction StyleBoxFlat, composants réutilisables et micro-interactions
## alignés sur la maquette maquettes_ui.html (Style Moon Sweepers / Industriel Ardoise).

const SHARED_THEME: Theme = preload("res://ui/cobalt_industrial_theme.tres")
const HAZARD_BAR_SHADER: Shader = preload("res://shaders/hazard_stripe_bar.gdshader")


static func format_money(amount: int) -> String:
	var negative: bool = amount < 0
	var digits: String = str(absi(amount))
	var out: String = ""
	var n: int = digits.length()
	for i: int in range(n):
		if i > 0 and (n - i) % 3 == 0:
			out += " "
		out += digits[i]
	return ("-%s €" % out) if negative else ("%s €" % out)


static func make_hazard_stripe_bar(bar_height: float = 5.0) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.name = "TopHazardStripe"
	rect.custom_minimum_size = Vector2(0.0, bar_height)
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = HAZARD_BAR_SHADER
	mat.set_shader_parameter("rect_size", Vector2(960.0, bar_height))
	rect.material = mat
	rect.resized.connect(func() -> void:
		mat.set_shader_parameter("rect_size", Vector2(maxf(1.0, rect.size.x), maxf(1.0, rect.size.y)))
	)
	return rect


static func make_icon(icon_type: HudIcon.IconType, px: float, color: Color = UIPalette.GOLD) -> HudIcon:
	var icon: HudIcon = HudIcon.new()
	icon.custom_minimum_size = Vector2(px, px)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.icon_type = icon_type
	icon.primary_color = color
	return icon


static func make_keycap_light(key_text: String, font_sz: int = 10) -> PanelContainer:
	var badge: PanelContainer = PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UIPalette.TEXT_PRIMARY
	box.border_color = UIPalette.TEXT_MUTED
	box.border_width_bottom = 2
	box.set_corner_radius_all(4)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", box)

	var lbl: Label = Label.new()
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", Color(0.094, 0.102, 0.122, 1.0))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(lbl)
	return badge


static func make_keycap_dark(key_text: String, font_sz: int = 10) -> PanelContainer:
	var badge: PanelContainer = PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	box.border_color = Color(1.0, 1.0, 1.0, 0.28)
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", box)

	var lbl: Label = Label.new()
	lbl.name = "Key"
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(lbl)
	return badge


static func make_box(
	bg_color: Color,
	border_color: Color = UIPalette.SLATE_BORDER_SOFT,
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
		box.shadow_offset = Vector2(0.0, 4.0)
	return box


static func make_modal_shell_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.1176, 0.1255, 0.1412, 0.96) # rgba(30,32,36,0.96)
	box.border_color = UIPalette.SLATE_BORDER          # #3A3F47
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	box.shadow_size = 22
	box.shadow_offset = Vector2(0.0, 10.0)
	return box


static func make_modal_header_box(is_footer: bool = false) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UIPalette.SLATE_DARK # #191B1E
	box.border_color = UIPalette.SLATE_DIVIDER # #2F333B
	if is_footer:
		box.border_width_top = 1
		box.corner_radius_bottom_left = 12
		box.corner_radius_bottom_right = 12
		box.content_margin_left = 20
		box.content_margin_right = 20
		box.content_margin_top = 10
		box.content_margin_bottom = 10
	else:
		box.border_width_bottom = 1
		box.content_margin_left = 20
		box.content_margin_right = 20
		box.content_margin_top = 12
		box.content_margin_bottom = 12
	return box


static func make_section_card_box(pad_h: int = 14, pad_v: int = 12) -> StyleBoxFlat:
	return make_box(UIPalette.SLATE_SECTION, UIPalette.SLATE_BORDER_SOFT, 1, 12, 0, pad_h, pad_v)


static func make_row_card_box(border_col: Color = Color(0.1882, 0.2078, 0.2431, 1.0), pad_h: int = 12, pad_v: int = 9) -> StyleBoxFlat:
	return make_box(UIPalette.SLATE_ROW, border_col, 1, 9, 0, pad_h, pad_v)


static func make_icon_tile_box(accent: Color = UIPalette.AMBER) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
	box.border_color = Color(accent.r, accent.g, accent.b, 0.52)
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


static func make_hud_panel(accent_edge: Color = UIPalette.AMBER) -> StyleBoxFlat:
	var box: StyleBoxFlat = make_box(
		UIPalette.HUD_PILL_BG,
		Color(accent_edge.r, accent_edge.g, accent_edge.b, 0.40),
		1,
		12,
		10,
		12,
		8
	)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	return box


static func make_card_box(accent_left: Color = UIPalette.SLATE_BORDER, bg: Color = UIPalette.SLATE_ROW) -> StyleBoxFlat:
	var box: StyleBoxFlat = make_box(bg, UIPalette.SLATE_BORDER_SOFT, 1, 9, 0, 12, 8)
	box.border_width_left = 4
	box.border_color = accent_left
	return box


static func make_pill_box(bg_color: Color, border_color: Color, pad_h: int = 12, pad_v: int = 6, radius: int = 999) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


static func make_section_pill_box(accent: Color = UIPalette.GOLD) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(accent.r, accent.g, accent.b, 0.12)
	box.border_color = Color(accent.r, accent.g, accent.b, 0.32)
	box.set_border_width_all(1)
	box.set_corner_radius_all(999)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


static func make_segmented_container_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UIPalette.BG_DEEP
	box.border_color = UIPalette.SLATE_BORDER_SOFT
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 3
	box.content_margin_right = 3
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


static func style_segmented_button(btn: Button, active: bool) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 11
	normal.content_margin_right = 11
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	if active:
		normal.bg_color = UIPalette.HAZARD_ORANGE
	else:
		normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	if active:
		hover.bg_color = UIPalette.AMBER
	else:
		hover.bg_color = Color(1.0, 1.0, 1.0, 0.07)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", hover)
	var text_col: Color = UIPalette.TEXT_ON_ACCENT if active else UIPalette.TEXT_MUTED
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", UIPalette.TEXT_ON_ACCENT if active else UIPalette.TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", UIPalette.TEXT_ON_ACCENT if active else UIPalette.TEXT_PRIMARY)
	btn.add_theme_constant_override("outline_size", 0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_slider(slider: HSlider, is_cyan: bool = false) -> void:
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(0.1882, 0.2078, 0.2471, 1.0) # #30353F
	track.set_corner_radius_all(4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3

	var fill_col: Color = UIPalette.COBALT_ELECTRIC if is_cyan else UIPalette.HAZARD_ORANGE
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(4)

	var fill_hi: StyleBoxFlat = StyleBoxFlat.new()
	fill_hi.bg_color = UIPalette.COBALT_GLOW if is_cyan else UIPalette.GOLD
	fill_hi.set_corner_radius_all(4)

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)


static func make_bar_bg(radius: int = 999) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.0784, 0.0863, 0.1020, 0.92) # #14161A
	box.border_color = Color(0.2078, 0.2275, 0.2667, 0.90) # #353A44
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box


static func make_bar_fill(fill_color: Color, radius: int = 999) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill_color
	box.set_corner_radius_all(radius)
	return box


static func apply_button_variant(btn: Button, variant: String) -> void:
	var normal_bg: Color
	var hover_bg: Color
	var pressed_bg: Color
	var border_col: Color
	var hover_border: Color
	var text_col: Color = UIPalette.TEXT_PRIMARY
	var border_w: int = 1
	var bottom_w: int = 1

	match variant:
		"primary":
			normal_bg = UIPalette.AMBER
			hover_bg = UIPalette.GOLD
			pressed_bg = UIPalette.AMBER_FILL_PRESSED
			border_col = UIPalette.AMBER
			hover_border = UIPalette.GOLD_LIGHT
			text_col = UIPalette.TEXT_ON_ACCENT
			border_w = 0
			bottom_w = 0
		"cobalt":
			normal_bg = UIPalette.COBALT_ELECTRIC
			hover_bg = UIPalette.COBALT_GLOW
			pressed_bg = UIPalette.COBALT_DEEP
			border_col = UIPalette.COBALT_ELECTRIC
			hover_border = UIPalette.COBALT_GLOW
			text_col = UIPalette.TEXT_ON_ACCENT
			border_w = 0
			bottom_w = 0
		"success":
			normal_bg = UIPalette.SUCCESS_FILL
			hover_bg = UIPalette.SUCCESS
			pressed_bg = UIPalette.SUCCESS_FILL_PRESSED
			border_col = UIPalette.SUCCESS
			hover_border = UIPalette.SUCCESS_SOFT
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 1
			bottom_w = 1
		"max_badge":
			normal_bg = Color(0.1333, 0.7725, 0.3686, 0.18)
			hover_bg = Color(0.1333, 0.7725, 0.3686, 0.24)
			pressed_bg = Color(0.1333, 0.7725, 0.3686, 0.18)
			border_col = Color(0.1333, 0.7725, 0.3686, 0.45)
			hover_border = UIPalette.SUCCESS_SOFT
			text_col = UIPalette.SUCCESS_SOFT
			border_w = 1
			bottom_w = 1
		"danger":
			normal_bg = UIPalette.URGENT_FILL
			hover_bg = UIPalette.URGENT
			pressed_bg = UIPalette.URGENT_FILL_PRESSED
			border_col = UIPalette.URGENT
			hover_border = UIPalette.URGENT_SOFT
			text_col = UIPalette.TEXT_PRIMARY
			border_w = 1
			bottom_w = 1
		"ghost_danger":
			normal_bg = Color(0.165, 0.176, 0.204, 1.0)
			hover_bg = Color(0.45, 0.14, 0.14, 0.92)
			pressed_bg = UIPalette.URGENT_FILL_PRESSED
			border_col = Color(0.40, 0.24, 0.24, 0.85)
			hover_border = UIPalette.URGENT
			text_col = UIPalette.URGENT_PINK
			border_w = 1
			bottom_w = 1
		_:
			normal_bg = Color(0.1647, 0.1765, 0.2039, 1.0)  # #2A2D34
			hover_bg = UIPalette.SLATE_HOVER                 # #383B42
			pressed_bg = UIPalette.SLATE_ROW
			border_col = Color(0.2510, 0.2745, 0.3216, 1.0)  # #404652
			hover_border = UIPalette.SLATE_BORDER
			text_col = UIPalette.TEXT_LIGHT
			border_w = 1
			bottom_w = 1

	var normal: StyleBoxFlat = _make_btn_box(normal_bg, border_col, border_w, bottom_w, 0)
	var hover: StyleBoxFlat = _make_btn_box(hover_bg, hover_border, border_w, bottom_w, 4)
	var pressed: StyleBoxFlat = _make_btn_box(pressed_bg, border_col, border_w, bottom_w, 0)
	var disabled: StyleBoxFlat = _make_btn_box(
		Color(0.1647, 0.1804, 0.2078, 0.88),
		Color(0.2392, 0.2627, 0.3059, 0.72),
		1,
		1,
		0
	)
	var focus: StyleBoxFlat = _make_btn_box(hover_bg, UIPalette.COBALT_ELECTRIC, 2, 2, 4)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", UIPalette.TEXT_MUTED)
	btn.add_theme_constant_override("outline_size", 0)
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
	box.set_corner_radius_all(8)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 8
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
		tw.tween_property(btn, "modulate", Color(1.05, 1.04, 1.02, 1.0), 0.09)
	)
	btn.mouse_exited.connect(func() -> void:
		var tw: Tween = btn.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.12)
	)
	btn.button_down.connect(func() -> void:
		if btn.disabled:
			return
		btn.modulate = Color(0.92, 0.92, 0.92, 1.0)
	)
	btn.button_up.connect(func() -> void:
		btn.modulate = Color(1.03, 1.02, 1.0, 1.0)
	)


static func animate_modal_open(panel: Control, backdrop: Control = null) -> void:
	var ref_size: Vector2 = panel.size if panel.size.x > 1.0 and panel.size.y > 1.0 else panel.get_combined_minimum_size()
	panel.pivot_offset = ref_size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.97, 0.97)
	var tw: Tween = panel.create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.16)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.16)
	if backdrop != null:
		backdrop.modulate.a = 0.0
		tw.tween_property(backdrop, "modulate:a", 1.0, 0.16)
