class_name SettingsModal
extends CanvasLayer

## Menu Paramètres Dédié & Complet (Écran 7 — maquettes_ui.html) :
## - Barre latérale de 4 vraies catégories qui changent la page active (Graphismes, Audio, Contrôles, Interface HUD)
## - Aucun scroll horizontal, aucun texte ni bouton coupé à aucune résolution
## - Connecté en temps réel à GameSettings.

signal closed

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/MainPanel
@onready var shell_vbox: VBoxContainer = $Root/MainPanel/ShellVBox

var _cat_buttons: Array[Dictionary] = []
var _pages: Array[Control] = []
var _active_cat: int = 0

var _display_seg_btns: Array[Button] = []
var _quality_seg_btns: Array[Button] = []
var _quality_hint: Label
var _vsync_toggle: TogglePill
var _fps_toggle: TogglePill

var _volume_slider: HSlider
var _volume_value: Label
var _mute_toggle: TogglePill
var _sens_slider: HSlider
var _sens_value: Label
var _fov_slider: HSlider
var _fov_value: Label
var _invert_toggle: TogglePill

var _syncing: bool = false


func _ready() -> void:
	visible = false
	_build_ui()
	_sync_from_settings()


func open_modal() -> void:
	_sync_from_settings()
	visible = true
	UIStyle.animate_modal_open(main_panel, backdrop)


func close_modal() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close_modal()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	main_panel.add_theme_stylebox_override("panel", UIStyle.make_modal_shell_box())
	shell_vbox.add_child(UIStyle.make_hazard_stripe_bar(5.0))

	_build_header()
	_build_body()
	_build_footer()
	_select_category(0)


func _build_header() -> void:
	var header: PanelContainer = PanelContainer.new()
	header.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(false))
	shell_vbox.add_child(header)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	header.add_child(hbox)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(34.0, 34.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.HAZARD_ORANGE))
	hbox.add_child(icon_box)
	icon_box.add_child(UIStyle.make_icon(HudIcon.IconType.GEAR, 18.0, UIPalette.HAZARD_ORANGE))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	hbox.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "PARAMÈTRES DU JEU"
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Affichage, performances Marching Cubes, mixage audio, contrôles et interface"
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	title_vb.add_child(sub_lbl)

	var render_pill: PanelContainer = PanelContainer.new()
	render_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	render_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.2196, 0.7412, 0.9725, 0.10), Color(0.2196, 0.7412, 0.9725, 0.35), 1, 9, 0, 10, 5)
	)
	hbox.add_child(render_pill)
	var r_lbl: Label = Label.new()
	r_lbl.text = "Cible : 60 FPS Stable"
	r_lbl.add_theme_font_size_override("font_size", 11)
	r_lbl.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	render_pill.add_child(r_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "[ESC] Retour"
	close_btn.custom_minimum_size = Vector2(92.0, 30.0)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(close_btn, "secondary")
	close_btn.pressed.connect(close_modal)
	hbox.add_child(close_btn)


func _build_body() -> void:
	var layout: HBoxContainer = HBoxContainer.new()
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 0)
	shell_vbox.add_child(layout)

	# BARRE LATÉRALE DES CATÉGORIES (#1A1C21)
	var sidebar_panel: PanelContainer = PanelContainer.new()
	sidebar_panel.custom_minimum_size = Vector2(205.0, 0.0)
	var sb_style: StyleBoxFlat = StyleBoxFlat.new()
	sb_style.bg_color = Color(0.1020, 0.1098, 0.1294, 1.0)
	sb_style.border_color = UIPalette.SLATE_DIVIDER
	sb_style.border_width_right = 1
	sb_style.content_margin_top = 14
	sb_style.content_margin_bottom = 14
	sidebar_panel.add_theme_stylebox_override("panel", sb_style)
	layout.add_child(sidebar_panel)

	var sb_vb: VBoxContainer = VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 4)
	sidebar_panel.add_child(sb_vb)

	_add_category_item(sb_vb, 0, "GRAPHISMES", "MOYEN")
	_add_category_item(sb_vb, 1, "AUDIO", "85 %")
	_add_category_item(sb_vb, 2, "CONTRÔLES", "1.00x")
	_add_category_item(sb_vb, 3, "INTERFACE HUD", "FPS ON")

	# ZONE DE PAGE PLEINE LARGEUR À DROITE
	var detail_margin: MarginContainer = MarginContainer.new()
	detail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_margin.add_theme_constant_override("margin_left", 18)
	detail_margin.add_theme_constant_override("margin_right", 18)
	detail_margin.add_theme_constant_override("margin_top", 14)
	detail_margin.add_theme_constant_override("margin_bottom", 14)
	layout.add_child(detail_margin)

	var page_stack: Control = Control.new()
	page_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_margin.add_child(page_stack)

	_pages.append(_build_graphics_page(page_stack))
	_pages.append(_build_audio_page(page_stack))
	_pages.append(_build_controls_page(page_stack))
	_pages.append(_build_hud_page(page_stack))


func _add_category_item(parent: VBoxContainer, idx: int, label_text: String, meta_text: String) -> void:
	var btn: Button = Button.new()
	btn.flat = true
	btn.custom_minimum_size = Vector2(0.0, 42.0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func() -> void: _select_category(idx))
	parent.add_child(btn)

	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.1725, 0.1882, 0.2196, 0.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(bg)

	var bar: ColorRect = ColorRect.new()
	bar.anchor_top = 0.0
	bar.anchor_bottom = 1.0
	bar.offset_right = 4.0
	bar.color = Color(UIPalette.HAZARD_ORANGE.r, UIPalette.HAZARD_ORANGE.g, UIPalette.HAZARD_ORANGE.b, 0.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(bar)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(m)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)

	var title_lbl: Label = Label.new()
	title_lbl.text = label_text
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title_lbl)

	var meta_lbl: Label = Label.new()
	meta_lbl.text = meta_text
	meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_lbl.add_theme_font_size_override("font_size", 10)
	meta_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(meta_lbl)

	_cat_buttons.append({
		"bg": bg,
		"bar": bar,
		"title": title_lbl,
		"meta": meta_lbl,
	})


func _select_category(idx: int) -> void:
	_active_cat = clampi(idx, 0, maxi(0, _pages.size() - 1))
	for i: int in range(_cat_buttons.size()):
		var c: Dictionary = _cat_buttons[i]
		var active: bool = (i == _active_cat)
		(c["bg"] as ColorRect).color.a = 1.0 if active else 0.0
		(c["bar"] as ColorRect).color.a = 1.0 if active else 0.0
		(c["title"] as Label).add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0) if active else UIPalette.TEXT_MUTED)
		(c["meta"] as Label).add_theme_color_override("font_color", UIPalette.GOLD if active else UIPalette.TEXT_DIM)

	for i: int in range(_pages.size()):
		_pages[i].visible = (i == _active_cat)


func _make_page_shell(parent: Control, icon_type: HudIcon.IconType, icon_col: Color, title_text: String, pill_text: String) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(16, 14))
	parent.add_child(panel)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 10)
	panel.add_child(outer_vb)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	outer_vb.add_child(head)
	head.add_child(UIStyle.make_icon(icon_type, 15.0, icon_col))
	var t_lbl: Label = Label.new()
	t_lbl.text = title_text
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	head.add_child(t_lbl)
	var pill: PanelContainer = PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UIStyle.make_section_pill_box(UIPalette.GOLD))
	head.add_child(pill)
	var p_lbl: Label = Label.new()
	p_lbl.text = pill_text
	p_lbl.add_theme_font_size_override("font_size", 10)
	p_lbl.add_theme_color_override("font_color", UIPalette.GOLD)
	pill.add_child(p_lbl)
	outer_vb.add_child(HSeparator.new())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vb.add_child(scroll)

	var body_vb: VBoxContainer = VBoxContainer.new()
	body_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vb.add_theme_constant_override("separation", 10)
	scroll.add_child(body_vb)

	return {"panel": panel, "body": body_vb}


func _make_setting_row(parent: VBoxContainer, title_text: String, desc_text: String) -> HBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 14, 11))
	parent.add_child(panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	panel.add_child(hbox)

	var text_vb: VBoxContainer = VBoxContainer.new()
	text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_vb.add_theme_constant_override("separation", 2)
	hbox.add_child(text_vb)

	var t_lbl: Label = Label.new()
	t_lbl.text = title_text
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	text_vb.add_child(t_lbl)

	var d_lbl: Label = Label.new()
	d_lbl.text = desc_text
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 10)
	d_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	text_vb.add_child(d_lbl)

	return hbox


func _build_graphics_page(parent: Control) -> Control:
	var shell: Dictionary = _make_page_shell(parent, HudIcon.IconType.SLIDERS, UIPalette.AMBER, "AFFICHAGE & PERFORMANCES", "60 FPS STABLE")
	var vb: VBoxContainer = shell["body"] as VBoxContainer

	var mode_row: HBoxContainer = _make_setting_row(vb, "Mode d'affichage", "Basculer entre fenêtré, plein écran exclusif ou sans bordure")
	var mode_seg: PanelContainer = PanelContainer.new()
	mode_seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mode_seg.add_theme_stylebox_override("panel", UIStyle.make_segmented_container_box())
	mode_row.add_child(mode_seg)
	var mode_hb: HBoxContainer = HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 4)
	mode_seg.add_child(mode_hb)
	for md: Array in [
		["Fenêtré", GameSettings.DisplayMode.WINDOWED],
		["Plein écran", GameSettings.DisplayMode.FULLSCREEN],
		["Sans bordure", GameSettings.DisplayMode.BORDERLESS],
	]:
		var b: Button = Button.new()
		b.text = String(md[0])
		b.add_theme_font_size_override("font_size", 11)
		var mode_id: int = int(md[1])
		b.pressed.connect(func() -> void: _on_display_mode_selected(mode_id))
		mode_hb.add_child(b)
		_display_seg_btns.append(b)

	var qual_row: HBoxContainer = _make_setting_row(vb, "Préréglage graphique", "Ajuste la qualité des ombres, le MSAA et la portée de rendu")
	var qual_seg: PanelContainer = PanelContainer.new()
	qual_seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	qual_seg.add_theme_stylebox_override("panel", UIStyle.make_segmented_container_box())
	qual_row.add_child(qual_seg)
	var qual_hb: HBoxContainer = HBoxContainer.new()
	qual_hb.add_theme_constant_override("separation", 4)
	qual_seg.add_child(qual_hb)
	for qd: Array in [
		["Faible", GameSettings.GraphicsQuality.LOW],
		["Moyen", GameSettings.GraphicsQuality.MEDIUM],
		["Élevé", GameSettings.GraphicsQuality.HIGH],
	]:
		var b: Button = Button.new()
		b.text = String(qd[0])
		b.add_theme_font_size_override("font_size", 11)
		var q_id: int = int(qd[1])
		b.pressed.connect(func() -> void: _on_graphics_quality_selected(q_id))
		qual_hb.add_child(b)
		_quality_seg_btns.append(b)

	var hint_card: PanelContainer = PanelContainer.new()
	hint_card.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.2196, 0.7412, 0.9725, 0.08), Color(0.2196, 0.7412, 0.9725, 0.30), 1, 9, 0, 12, 8)
	)
	vb.add_child(hint_card)
	_quality_hint = Label.new()
	_quality_hint.text = ""
	_quality_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quality_hint.add_theme_font_size_override("font_size", 11)
	_quality_hint.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	hint_card.add_child(_quality_hint)

	var vsync_row: HBoxContainer = _make_setting_row(vb, "Synchronisation verticale (V-Sync)", "Verrouille la cadence d'affichage pour éviter les déchirements d'image")
	_vsync_toggle = TogglePill.new()
	_vsync_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vsync_toggle.toggled.connect(_on_vsync_toggled)
	vsync_row.add_child(_vsync_toggle)

	return shell["panel"] as Control


func _build_audio_page(parent: Control) -> Control:
	var shell: Dictionary = _make_page_shell(parent, HudIcon.IconType.SLIDERS, UIPalette.HAZARD_ORANGE, "MIXAGE AUDIO", "SORTIE PRINCIPALE")
	var vb: VBoxContainer = shell["body"] as VBoxContainer

	var vol_row: HBoxContainer = _make_setting_row(vb, "Volume Général", "Niveau principal de toutes les pistes sonores du jeu")
	var vol_pair: Dictionary = _make_slider_widget(vol_row, 0.0, 100.0, 1.0, false)
	_volume_slider = vol_pair["slider"] as HSlider
	_volume_value = vol_pair["value"] as Label
	_volume_slider.value_changed.connect(_on_volume_changed)

	var mute_row: HBoxContainer = _make_setting_row(vb, "Couper le son (Muet)", "Désactive instantanément l'ensemble de la sortie audio")
	_mute_toggle = TogglePill.new()
	_mute_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mute_toggle.toggled.connect(_on_mute_toggled)
	mute_row.add_child(_mute_toggle)

	return shell["panel"] as Control


func _build_controls_page(parent: Control) -> Control:
	var shell: Dictionary = _make_page_shell(parent, HudIcon.IconType.KEYBOARD, UIPalette.COBALT_ELECTRIC, "CONTRÔLES & CAMÉRA", "CLAVIER / SOURIS")
	var vb: VBoxContainer = shell["body"] as VBoxContainer

	var sens_row: HBoxContainer = _make_setting_row(vb, "Sensibilité Souris", "Vitesse de rotation de la vue en 1re et 3e personne")
	var sens_pair: Dictionary = _make_slider_widget(sens_row, 0.4, 2.5, 0.05, true)
	_sens_slider = sens_pair["slider"] as HSlider
	_sens_value = sens_pair["value"] as Label
	_sens_slider.value_changed.connect(_on_sens_changed)

	var fov_row: HBoxContainer = _make_setting_row(vb, "Champ de vision (FOV)", "Angle d'ouverture visuelle de la caméra dans la carrière")
	var fov_pair: Dictionary = _make_slider_widget(fov_row, 65.0, 100.0, 1.0, true)
	_fov_slider = fov_pair["slider"] as HSlider
	_fov_value = fov_pair["value"] as Label
	_fov_slider.value_changed.connect(_on_fov_changed)

	var inv_row: HBoxContainer = _make_setting_row(vb, "Inverser l'axe vertical (Y)", "Inverse le mouvement vertical de la souris")
	_invert_toggle = TogglePill.new()
	_invert_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_invert_toggle.toggled.connect(_on_invert_toggled)
	inv_row.add_child(_invert_toggle)

	return shell["panel"] as Control


func _build_hud_page(parent: Control) -> Control:
	var shell: Dictionary = _make_page_shell(parent, HudIcon.IconType.STAR, UIPalette.GOLD, "INTERFACE & HUD EN JEU", "STYLE FONDU")
	var vb: VBoxContainer = shell["body"] as VBoxContainer

	var fps_row: HBoxContainer = _make_setting_row(vb, "Compteur FPS sur le HUD", "Afficher les images par seconde dans le coin supérieur droit")
	_fps_toggle = TogglePill.new()
	_fps_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fps_toggle.toggled.connect(_on_fps_toggled)
	fps_row.add_child(_fps_toggle)

	var info_card: PanelContainer = PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", UIStyle.make_card_box(UIPalette.COBALT_ELECTRIC, UIPalette.SLATE_ROW))
	vb.add_child(info_card)
	var i_vb: VBoxContainer = VBoxContainer.new()
	i_vb.add_theme_constant_override("separation", 4)
	info_card.add_child(i_vb)
	var i_title: Label = Label.new()
	i_title.text = "HUD Minimaliste & Raccourcis Rapides"
	i_title.add_theme_font_size_override("font_size", 12)
	i_title.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	i_vb.add_child(i_title)
	var i_desc: Label = Label.new()
	i_desc.text = "Les compteurs flottent directement sur la scène 3D sans panneaux opaques. Utilisez [TAB] pour ouvrir l'Établi, [B] pour le mode Construction, [V] pour basculer la vue 1P/3P et [ESC] pour la Pause."
	i_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	i_desc.add_theme_font_size_override("font_size", 11)
	i_desc.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	i_vb.add_child(i_desc)

	return shell["panel"] as Control


func _make_slider_widget(parent: HBoxContainer, min_v: float, max_v: float, step_v: float, is_cyan: bool) -> Dictionary:
	var wrap: HBoxContainer = HBoxContainer.new()
	wrap.custom_minimum_size = Vector2(220.0, 0.0)
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_theme_constant_override("separation", 10)
	parent.add_child(wrap)

	var slider: HSlider = HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	UIStyle.style_slider(slider, is_cyan)
	wrap.add_child(slider)

	var val_lbl: Label = Label.new()
	val_lbl.custom_minimum_size = Vector2(48.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 12)
	val_lbl.add_theme_color_override("font_color", UIPalette.COBALT_GLOW if is_cyan else UIPalette.TEXT_LIGHT)
	wrap.add_child(val_lbl)

	return {"slider": slider, "value": val_lbl}


func _build_footer() -> void:
	var footer: PanelContainer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(true))
	shell_vbox.add_child(footer)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	footer.add_child(hbox)

	hbox.add_child(UIStyle.make_keycap_dark("ESC", 9))
	var hint: Label = Label.new()
	hint.text = "Fermer"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	hbox.add_child(hint)

	var reset_btn: Button = Button.new()
	reset_btn.text = "Valeurs par défaut"
	reset_btn.custom_minimum_size = Vector2(144.0, 32.0)
	reset_btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(reset_btn, "secondary")
	reset_btn.pressed.connect(_on_reset_pressed)
	hbox.add_child(reset_btn)

	var done_btn: Button = Button.new()
	done_btn.text = "Appliquer & Sauvegarder"
	done_btn.custom_minimum_size = Vector2(174.0, 32.0)
	done_btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(done_btn, "primary")
	done_btn.pressed.connect(close_modal)
	hbox.add_child(done_btn)


func _sync_from_settings() -> void:
	_syncing = true
	_volume_slider.value = round(GameSettings.master_volume * 100.0)
	_volume_value.text = "%d %%" % int(round(GameSettings.master_volume * 100.0))
	_mute_toggle.set_pressed_no_signal_animated(GameSettings.audio_muted)

	for i: int in range(_display_seg_btns.size()):
		UIStyle.style_segmented_button(_display_seg_btns[i], i == GameSettings.display_mode)
	for i: int in range(_quality_seg_btns.size()):
		UIStyle.style_segmented_button(_quality_seg_btns[i], i == GameSettings.graphics_quality)

	_quality_hint.text = GameSettings.get_graphics_summary()
	_fov_slider.value = GameSettings.base_fov
	_fov_value.text = "%d°" % int(round(GameSettings.base_fov))
	_vsync_toggle.set_pressed_no_signal_animated(GameSettings.vsync_enabled)
	_fps_toggle.set_pressed_no_signal_animated(GameSettings.show_fps)
	_sens_slider.value = GameSettings.mouse_sensitivity_mult
	_sens_value.text = "%.2fx" % GameSettings.mouse_sensitivity_mult
	_invert_toggle.set_pressed_no_signal_animated(GameSettings.invert_y)
	_sync_sidebar_metas()
	_syncing = false


func _sync_sidebar_metas() -> void:
	if _cat_buttons.size() < 4:
		return
	var q_names: Array[String] = ["FAIBLE", "MOYEN", "ÉLEVÉ"]
	(_cat_buttons[0]["meta"] as Label).text = q_names[clampi(GameSettings.graphics_quality, 0, 2)]
	(_cat_buttons[1]["meta"] as Label).text = "MUET" if GameSettings.audio_muted else ("%d %%" % int(round(GameSettings.master_volume * 100.0)))
	(_cat_buttons[2]["meta"] as Label).text = "%.2fx" % GameSettings.mouse_sensitivity_mult
	(_cat_buttons[3]["meta"] as Label).text = "FPS ON" if GameSettings.show_fps else "FPS OFF"


func _on_volume_changed(val: float) -> void:
	_volume_value.text = "%d %%" % int(round(val))
	if _syncing:
		return
	GameSettings.set_master_volume(val / 100.0)
	_sync_sidebar_metas()


func _on_mute_toggled(toggled: bool) -> void:
	if _syncing:
		return
	GameSettings.set_audio_muted(toggled)
	_sync_sidebar_metas()


func _on_display_mode_selected(mode_id: int) -> void:
	if _syncing:
		return
	GameSettings.set_display_mode(mode_id)
	for i: int in range(_display_seg_btns.size()):
		UIStyle.style_segmented_button(_display_seg_btns[i], i == GameSettings.display_mode)


func _on_graphics_quality_selected(quality_id: int) -> void:
	if _syncing:
		return
	GameSettings.set_graphics_quality(quality_id)
	_quality_hint.text = GameSettings.get_graphics_summary()
	for i: int in range(_quality_seg_btns.size()):
		UIStyle.style_segmented_button(_quality_seg_btns[i], i == GameSettings.graphics_quality)
	_sync_sidebar_metas()


func _on_fov_changed(val: float) -> void:
	_fov_value.text = "%d°" % int(round(val))
	if _syncing:
		return
	GameSettings.set_base_fov(val)


func _on_vsync_toggled(toggled: bool) -> void:
	if _syncing:
		return
	GameSettings.set_vsync_enabled(toggled)


func _on_fps_toggled(toggled: bool) -> void:
	if _syncing:
		return
	GameSettings.set_show_fps(toggled)
	_sync_sidebar_metas()


func _on_sens_changed(val: float) -> void:
	_sens_value.text = "%.2fx" % val
	if _syncing:
		return
	GameSettings.set_mouse_sensitivity_mult(val)
	_sync_sidebar_metas()


func _on_invert_toggled(toggled: bool) -> void:
	if _syncing:
		return
	GameSettings.set_invert_y(toggled)


func _on_reset_pressed() -> void:
	GameSettings.reset_to_defaults()
	_sync_from_settings()
