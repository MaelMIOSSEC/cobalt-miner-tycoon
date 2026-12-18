class_name ConfirmQuitModal
extends CanvasLayer

## Fenêtre modale de confirmation avant de quitter le jeu (Menu d'accueil & Menu Pause).
## Style industriel ardoise avec bande de chantier 5 px et raccourci [ESC] pour annuler.

signal confirmed
signal cancelled

var _backdrop: ColorRect
var _panel: PanelContainer
var _cancel_button: Button
var _confirm_button: Button


func _ready() -> void:
	layer = 50
	visible = false
	_build_ui()


func open_modal() -> void:
	visible = true
	UIStyle.animate_modal_open(_panel, _backdrop)
	_cancel_button.grab_focus()


func close_modal(emit_cancel: bool = false) -> void:
	if not visible:
		return
	visible = false
	if emit_cancel:
		cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close_modal(true)
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UIStyle.SHARED_THEME
	add_child(root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.0549, 0.0627, 0.0784, 0.84)
	root.add_child(_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(430.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UIStyle.make_modal_shell_box())
	center.add_child(_panel)

	var shell_vb: VBoxContainer = VBoxContainer.new()
	shell_vb.add_theme_constant_override("separation", 0)
	_panel.add_child(shell_vb)

	shell_vb.add_child(UIStyle.make_hazard_stripe_bar(5.0))

	# En-tête
	var header: PanelContainer = PanelContainer.new()
	header.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(false))
	shell_vb.add_child(header)

	var h_row: HBoxContainer = HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 12)
	header.add_child(h_row)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(34.0, 34.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.URGENT))
	h_row.add_child(icon_box)
	icon_box.add_child(UIStyle.make_icon(HudIcon.IconType.WARNING, 18.0, UIPalette.URGENT))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	h_row.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "QUITTER MINE DE COBALT ?"
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "CONFIRMATION DE FERMETURE"
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", UIPalette.URGENT_SOFT)
	title_vb.add_child(sub_lbl)

	# Corps du message
	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.add_theme_constant_override("margin_left", 20)
	body_margin.add_theme_constant_override("margin_right", 20)
	body_margin.add_theme_constant_override("margin_top", 18)
	body_margin.add_theme_constant_override("margin_bottom", 18)
	shell_vb.add_child(body_margin)

	var msg_lbl: Label = Label.new()
	msg_lbl.text = "Voulez-vous vraiment quitter le jeu ?\nToute progression de la session en cours sera interrompue."
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_lbl.add_theme_font_size_override("font_size", 13)
	msg_lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	body_margin.add_child(msg_lbl)

	# Pied de modale avec boutons Annuler / Quitter
	var footer: PanelContainer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(true))
	shell_vb.add_child(footer)

	var f_row: HBoxContainer = HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 10)
	footer.add_child(f_row)

	f_row.add_child(UIStyle.make_keycap_dark("ESC", 9))
	var esc_lbl: Label = Label.new()
	esc_lbl.text = "Annuler"
	esc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	esc_lbl.add_theme_font_size_override("font_size", 11)
	esc_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	f_row.add_child(esc_lbl)

	_cancel_button = Button.new()
	_cancel_button.text = "Rester en jeu"
	_cancel_button.custom_minimum_size = Vector2(118.0, 34.0)
	_cancel_button.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(_cancel_button, "secondary")
	_cancel_button.pressed.connect(func() -> void: close_modal(true))
	f_row.add_child(_cancel_button)

	_confirm_button = Button.new()
	_confirm_button.text = "Quitter le jeu"
	_confirm_button.custom_minimum_size = Vector2(124.0, 34.0)
	_confirm_button.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(_confirm_button, "danger")
	_confirm_button.pressed.connect(func() -> void:
		close_modal(false)
		confirmed.emit()
	)
	f_row.add_child(_confirm_button)
