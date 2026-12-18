class_name ShopUI
extends CanvasLayer

## Établi & Gestion de l'Enclos (Écran 3 — maquettes_ui.html) :
## - Navigation par 3 vrais onglets plein écran (aucun débordement, aucun scroll horizontal) :
##   1. OUTILS & ÉQUIPEMENT : 4 outils d'excavation (puces Fer/Titane/Cobalt) + Sac, Jetpack, Lampe
##   2. MACHINES & CÂBLES   : Robots IA, Foreuses verticales, Tapis roulants, Dynamite + Flux auto
##   3. TRÉMIE & NÉGOCE     : Inventaire détaillé du sac, jauge, services surface & vente directe.

signal shop_closed
signal transaction_feedback(message: String, is_warning: bool)
signal sale_completed(earned: int)

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/MainPanel
@onready var shell_vbox: VBoxContainer = $Root/MainPanel/ShellVBox

var _cobalt_stock_label: Label
var _money_label: Label
var _close_button: Button
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _active_tab: int = 0

var _active_tool_pill_label: Label
var _machines_count_pill_label: Label
var _bag_fill_pill_label: Label

var _tool_rows: Array[Dictionary] = []
var _equip_cards: Dictionary = {}
var _weapon_cards: Dictionary = {}
var _machine_cards: Dictionary = {}
var _automation_summary_label: Label

var _bag_weight_label: Label
var _bag_bar: ProgressBar
var _bag_fill_style: StyleBoxFlat
var _bag_value_big_label: Label
var _ore_rows: Dictionary = {}
var _sell_all_button: Button
var _shop_status_label: Label
var _shop_status_timer: float = 0.0


func _ready() -> void:
	visible = false
	_build_ui()

	GameState.money_changed.connect(func(_m: int) -> void: _refresh_if_open())
	GameState.backpack_changed.connect(func(_u: int, _c: int, _v: int) -> void: _refresh_if_open())
	GameState.dynamite_changed.connect(func(_d: int) -> void: _refresh_if_open())
	GameState.robots_changed.connect(func(_c: int, _m: int, _e: int) -> void: _refresh_if_open())
	GameState.automation_changed.connect(func(_dp: int, _ds: int, _md: int, _cp: int, _cs: int, _e: int) -> void: _refresh_if_open())
	GameState.equipment_changed.connect(_refresh_if_open)


func open_shop() -> void:
	visible = true
	if is_instance_valid(_shop_status_label):
		_shop_status_label.text = ""
	_shop_status_timer = 0.0
	refresh()
	UIStyle.animate_modal_open(main_panel, backdrop)


func close_shop() -> void:
	if not visible:
		return
	visible = false
	shop_closed.emit()


func _process(delta: float) -> void:
	if _shop_status_timer > 0.0:
		_shop_status_timer -= delta
		if _shop_status_timer <= 0.0 and is_instance_valid(_shop_status_label):
			_shop_status_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		close_shop()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_TAB:
				close_shop()
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_1:
				_select_tab(0)
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_2:
				_select_tab(1)
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_3:
				_select_tab(2)
				get_viewport().set_input_as_handled()


func _refresh_if_open() -> void:
	if visible:
		refresh()


func _emit_shop_feedback(message: String, is_warning: bool) -> void:
	if is_instance_valid(_shop_status_label):
		_shop_status_label.text = message
		_shop_status_label.add_theme_color_override(
			"font_color",
			UIPalette.URGENT_PINK if is_warning else UIPalette.SUCCESS_SOFT
		)
		_shop_status_timer = 3.2
	transaction_feedback.emit(message, is_warning)


# ==============================================================================
# CONSTRUCTION DE L'INTERFACE (3 PAGES PAR ONGLETS — 100 % RESPONSIF)
# ==============================================================================
func _build_ui() -> void:
	main_panel.add_theme_stylebox_override("panel", UIStyle.make_modal_shell_box())
	shell_vbox.add_child(UIStyle.make_hazard_stripe_bar(5.0))

	_build_header()
	_build_tabs_bar()
	_build_pages()
	_select_tab(0)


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
	icon_box.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.AMBER))
	hbox.add_child(icon_box)
	icon_box.add_child(UIStyle.make_icon(HudIcon.IconType.WRENCH, 18.0, UIPalette.AMBER))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	hbox.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "ÉTABLI & GESTION DE L'ENCLOS"
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Outils d'excavation, logistique automatisée et négoce de la trémie"
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	title_vb.add_child(sub_lbl)

	var cobalt_pill: PanelContainer = PanelContainer.new()
	cobalt_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cobalt_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.2196, 0.7412, 0.9725, 0.10), Color(0.2196, 0.7412, 0.9725, 0.35), 1, 9, 0, 10, 5)
	)
	hbox.add_child(cobalt_pill)
	var c_row: HBoxContainer = HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 6)
	cobalt_pill.add_child(c_row)
	c_row.add_child(UIStyle.make_icon(HudIcon.IconType.COBALT_CRYSTAL, 13.0, UIPalette.COBALT_ELECTRIC))
	_cobalt_stock_label = Label.new()
	_cobalt_stock_label.text = "Sac : 0 / 15 kg"
	_cobalt_stock_label.add_theme_font_size_override("font_size", 11)
	_cobalt_stock_label.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	c_row.add_child(_cobalt_stock_label)

	var wallet_pill: PanelContainer = PanelContainer.new()
	wallet_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.145, 0.157, 0.180, 1.0), UIPalette.SLATE_BORDER, 1, 9, 0, 12, 5)
	)
	hbox.add_child(wallet_pill)
	_money_label = Label.new()
	_money_label.text = "0 €"
	_money_label.add_theme_font_size_override("font_size", 13)
	_money_label.add_theme_color_override("font_color", UIPalette.GOLD)
	wallet_pill.add_child(_money_label)

	_close_button = Button.new()
	_close_button.text = "[ESC] Fermer"
	_close_button.custom_minimum_size = Vector2(92.0, 30.0)
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(_close_button, "secondary")
	_close_button.pressed.connect(close_shop)
	hbox.add_child(_close_button)


func _build_tabs_bar() -> void:
	var tab_bar: PanelContainer = PanelContainer.new()
	var bar_style: StyleBoxFlat = StyleBoxFlat.new()
	bar_style.bg_color = Color(0.1255, 0.1373, 0.1569, 1.0)
	bar_style.border_color = UIPalette.SLATE_DIVIDER
	bar_style.border_width_bottom = 1
	bar_style.content_margin_left = 18
	bar_style.content_margin_right = 18
	bar_style.content_margin_top = 8
	bar_style.content_margin_bottom = 8
	tab_bar.add_theme_stylebox_override("panel", bar_style)
	shell_vbox.add_child(tab_bar)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	tab_bar.add_child(hbox)

	var defs: Array[Array] = [
		["1  OUTILS & ÉQUIPEMENT", "4 PALIERS"],
		["2  MACHINES & CÂBLES", "LOGISTIQUE"],
		["3  TRÉMIE & NÉGOCE", "VENTE"],
	]
	for i: int in range(defs.size()):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0.0, 32.0)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = "%s  •  %s" % [String(defs[i][0]), String(defs[i][1])]
		btn.add_theme_font_size_override("font_size", 11)
		var idx: int = i
		btn.pressed.connect(func() -> void: _select_tab(idx))
		hbox.add_child(btn)
		_tab_buttons.append(btn)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_shop_status_label = Label.new()
	_shop_status_label.text = ""
	_shop_status_label.add_theme_font_size_override("font_size", 11)
	_shop_status_label.add_theme_color_override("font_color", UIPalette.SUCCESS_SOFT)
	hbox.add_child(_shop_status_label)


func _select_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, maxi(0, _pages.size() - 1))
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var active: bool = (i == _active_tab)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.set_corner_radius_all(8)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		if active:
			box.bg_color = Color(0.9608, 0.5098, 0.1255, 0.18)
			box.border_color = UIPalette.HAZARD_ORANGE
			box.set_border_width_all(2)
			btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		else:
			box.bg_color = Color(0.1569, 0.1725, 0.2000, 1.0)
			box.border_color = Color(0.2157, 0.2353, 0.2706, 1.0)
			box.set_border_width_all(1)
			btn.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
		btn.add_theme_stylebox_override("normal", box)
		btn.add_theme_stylebox_override("hover", box)
		btn.add_theme_stylebox_override("pressed", box)
		btn.add_theme_stylebox_override("focus", box)

	for i: int in range(_pages.size()):
		_pages[i].visible = (i == _active_tab)


func _build_pages() -> void:
	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 18)
	body_margin.add_theme_constant_override("margin_right", 18)
	body_margin.add_theme_constant_override("margin_top", 12)
	body_margin.add_theme_constant_override("margin_bottom", 14)
	shell_vbox.add_child(body_margin)

	var stack: Control = Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_child(stack)

	# PAGE 0 : OUTILS & ÉQUIPEMENT (pleine largeur)
	var p_tools: PanelContainer = PanelContainer.new()
	p_tools.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_tools.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 12))
	stack.add_child(p_tools)
	_build_tools_page(p_tools)
	_pages.append(p_tools)

	# PAGE 1 : MACHINES & CÂBLES (pleine largeur)
	var p_machines: PanelContainer = PanelContainer.new()
	p_machines.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_machines.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 12))
	stack.add_child(p_machines)
	_build_machines_page(p_machines)
	_pages.append(p_machines)

	# PAGE 2 : TRÉMIE & NÉGOCE (pleine largeur)
	var p_hopper: PanelContainer = PanelContainer.new()
	p_hopper.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_hopper.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 12))
	stack.add_child(p_hopper)
	_build_hopper_page(p_hopper)
	_pages.append(p_hopper)


func _make_section_header(parent: VBoxContainer, icon_type: HudIcon.IconType, icon_col: Color, title_text: String, pill_text: String) -> Label:
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	parent.add_child(head)

	head.add_child(UIStyle.make_icon(icon_type, 15.0, icon_col))

	var t_lbl: Label = Label.new()
	t_lbl.text = title_text
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 12)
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

	parent.add_child(HSeparator.new())
	return p_lbl


# ==============================================================================
# PAGE 1 : OUTILS & ÉQUIPEMENT
# ==============================================================================
func _build_tools_page(parent: PanelContainer) -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	parent.add_child(vb)

	_active_tool_pill_label = _make_section_header(
		vb,
		HudIcon.IconType.WRENCH,
		UIPalette.AMBER,
		"OUTILS D'EXCAVATION & ÉQUIPEMENT MINEUR",
		"ACTIF : PELLE"
	)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var list_vb: VBoxContainer = VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 8)
	scroll.add_child(list_vb)

	var tool_defs: Array[Dictionary] = [
		{"tier": 1, "name": "1. Pelle d'Excavation", "meta": "Terre & herbe • Dureté 1", "icon": HudIcon.IconType.SHOVEL},
		{"tier": 2, "name": "2. Pioche de Mineur", "meta": "Roche calcaire • Dureté 2", "icon": HudIcon.IconType.PICKAXE},
		{"tier": 3, "name": "3. Marteau-Piqueur", "meta": "Granit profond • Dureté 3", "icon": HudIcon.IconType.JACKHAMMER},
		{"tier": 4, "name": "4. Foreuse Laser", "meta": "Basalte cobalt • Dureté 4", "icon": HudIcon.IconType.DRILL_ARM},
	]
	for td: Dictionary in tool_defs:
		_add_tool_row(list_vb, td)

	var eq_header: Label = Label.new()
	eq_header.text = "ÉQUIPEMENT DE TERRAIN"
	eq_header.add_theme_font_size_override("font_size", 11)
	eq_header.add_theme_color_override("font_color", UIPalette.AMBER)
	list_vb.add_child(eq_header)

	var eq_grid: HBoxContainer = HBoxContainer.new()
	eq_grid.add_theme_constant_override("separation", 10)
	list_vb.add_child(eq_grid)

	_add_equip_card(eq_grid, "backpack", UIPalette.AMBER, "primary", _on_buy_backpack)
	_add_equip_card(eq_grid, "jetpack", UIPalette.COBALT_ELECTRIC, "cobalt", _on_buy_jetpack)
	_add_equip_card(eq_grid, "lighting", UIPalette.GOLD, "primary", _on_buy_lighting)

	var weap_header: Label = Label.new()
	weap_header.text = "ARMEMENT CLANDESTIN (ILLÉGAL — RACHAT APRÈS CONFISCATION)"
	weap_header.add_theme_font_size_override("font_size", 11)
	weap_header.add_theme_color_override("font_color", UIPalette.URGENT_PINK)
	list_vb.add_child(weap_header)

	var weap_grid: HBoxContainer = HBoxContainer.new()
	weap_grid.add_theme_constant_override("separation", 10)
	list_vb.add_child(weap_grid)

	for wid: String in GameState.get_all_weapon_ids():
		var captured_id: String = wid
		var wd: WeaponData = GameState.get_weapon_data(wid)
		var accent: Color = wd.accent_color if wd != null else UIPalette.URGENT
		_add_weapon_card(weap_grid, wid, accent, func() -> void: _on_weapon_card_pressed(captured_id))


func _add_tool_row(parent: VBoxContainer, td: Dictionary) -> void:
	var tier_id: int = int(td["tier"])
	var row_panel: PanelContainer = PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_panel.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 12, 9))
	parent.add_child(row_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	row_panel.add_child(hbox)

	var tile: PanelContainer = PanelContainer.new()
	tile.custom_minimum_size = Vector2(38.0, 38.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", UIStyle.make_box(Color(0.165, 0.180, 0.212, 1.0), UIPalette.SLATE_BORDER, 1, 8, 0, 5, 5))
	hbox.add_child(tile)
	tile.add_child(UIStyle.make_icon(td["icon"] as HudIcon.IconType, 22.0, UIPalette.GOLD))

	var info_vb: VBoxContainer = VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_stretch_ratio = 1.05
	info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vb.add_theme_constant_override("separation", 2)
	hbox.add_child(info_vb)

	var name_lbl: Label = Label.new()
	name_lbl.text = String(td["name"])
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	info_vb.add_child(name_lbl)

	var meta_lbl: Label = Label.new()
	meta_lbl.text = String(td["meta"])
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_lbl.add_theme_font_size_override("font_size", 10)
	meta_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	info_vb.add_child(meta_lbl)

	var chips_row: HBoxContainer = HBoxContainer.new()
	chips_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_row.size_flags_stretch_ratio = 1.15
	chips_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chips_row.add_theme_constant_override("separation", 6)
	hbox.add_child(chips_row)

	var chip_names: Array[String] = ["Niv. 1 • Fer", "Niv. 2 • Titane", "Niv. 3 • Cobalt"]
	var chips: Array[Dictionary] = []
	for c_idx: int in range(3):
		var chip: PanelContainer = PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", UIStyle.make_box(Color(0.145, 0.157, 0.184, 1.0), UIPalette.SLATE_BORDER_SOFT, 1, 7, 0, 8, 5))
		chips_row.add_child(chip)

		var c_vb: VBoxContainer = VBoxContainer.new()
		c_vb.add_theme_constant_override("separation", 1)
		chip.add_child(c_vb)

		var c_top: Label = Label.new()
		c_top.text = chip_names[c_idx]
		c_top.add_theme_font_size_override("font_size", 9)
		c_top.add_theme_color_override("font_color", UIPalette.TEXT_LIGHT)
		c_vb.add_child(c_top)

		var c_sub: Label = Label.new()
		c_sub.text = "—"
		c_sub.add_theme_font_size_override("font_size", 10)
		c_sub.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
		c_vb.add_child(c_sub)

		chips.append({"panel": chip, "sub": c_sub})

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(124.0, 38.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 10)
	UIStyle.apply_button_variant(btn, "primary")
	btn.pressed.connect(func() -> void: _on_tool_row_pressed(tier_id))
	hbox.add_child(btn)

	_tool_rows.append({
		"tier": tier_id,
		"panel": row_panel,
		"tile": tile,
		"meta": meta_lbl,
		"chips": chips,
		"button": btn,
	})


func _add_equip_card(parent: HBoxContainer, key: String, accent: Color, btn_variant: String, callback: Callable) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIStyle.make_card_box(accent, UIPalette.SLATE_ROW))
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var title_lbl: Label = Label.new()
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 12)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	vb.add_child(title_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 10)
	desc_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	vb.add_child(desc_lbl)

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 30.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(btn, btn_variant)
	btn.pressed.connect(callback)
	vb.add_child(btn)

	_equip_cards[key] = {
		"title": title_lbl,
		"desc": desc_lbl,
		"button": btn,
	}


func _add_weapon_card(parent: HBoxContainer, weapon_id: String, accent: Color, callback: Callable) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIStyle.make_card_box(accent, UIPalette.SLATE_ROW))
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var title_lbl: Label = Label.new()
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 12)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	vb.add_child(title_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 10)
	desc_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	vb.add_child(desc_lbl)

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 30.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(btn, "danger")
	btn.pressed.connect(callback)
	vb.add_child(btn)

	_weapon_cards[weapon_id] = {
		"title": title_lbl,
		"desc": desc_lbl,
		"button": btn,
	}


# ==============================================================================
# PAGE 2 : MACHINES & CÂBLES (LOGISTIQUE)
# ==============================================================================
func _build_machines_page(parent: PanelContainer) -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	parent.add_child(vb)

	_machines_count_pill_label = _make_section_header(
		vb,
		HudIcon.IconType.GEAR,
		UIPalette.COBALT_ELECTRIC,
		"MACHINES, AUTOMATISATION & EXPLOSIFS",
		"0 ACTIVES"
	)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var content_vb: VBoxContainer = VBoxContainer.new()
	content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vb.add_theme_constant_override("separation", 12)
	scroll.add_child(content_vb)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	content_vb.add_child(grid)

	_add_machine_card(grid, "robot", HudIcon.IconType.DRONE, "Robot Mineur Autonome IA", _on_deploy_robot)
	_add_machine_card(grid, "vertical_drill", HudIcon.IconType.DRILL_MACHINE, "Foreuse Verticale Automatique", _on_buy_vertical_drill)
	_add_machine_card(grid, "conveyor_pack", HudIcon.IconType.CONVEYOR, "Tapis Roulants Modulaires (×5)", _on_buy_conveyor_pack)
	_add_machine_card(grid, "dynamite", HudIcon.IconType.DYNAMITE, "Pack Dynamite [G] (×3)", _on_buy_dynamite)

	var wide: PanelContainer = PanelContainer.new()
	wide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wide.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.118, 0.145, 0.180, 1.0), Color(0.2196, 0.7412, 0.9725, 0.45), 1, 10, 0, 14, 12)
	)
	content_vb.add_child(wide)
	var w_row: HBoxContainer = HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 12)
	wide.add_child(w_row)

	var w_tile: PanelContainer = PanelContainer.new()
	w_tile.custom_minimum_size = Vector2(38.0, 38.0)
	w_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w_tile.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.COBALT_ELECTRIC))
	w_row.add_child(w_tile)
	w_tile.add_child(UIStyle.make_icon(HudIcon.IconType.REFINERY, 20.0, UIPalette.COBALT_ELECTRIC))

	var w_vb: VBoxContainer = VBoxContainer.new()
	w_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_vb.add_theme_constant_override("separation", 3)
	w_row.add_child(w_vb)

	var w_title: Label = Label.new()
	w_title.text = "Flux Automatisé — Trémie & Mode Construction [B]"
	w_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w_title.add_theme_font_size_override("font_size", 13)
	w_title.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	w_vb.add_child(w_title)

	_automation_summary_label = Label.new()
	_automation_summary_label.text = "Ventes Robots : 0 €  •  Ventes Foreuses/Tapis : 0 €"
	_automation_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_automation_summary_label.add_theme_font_size_override("font_size", 11)
	_automation_summary_label.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	w_vb.add_child(_automation_summary_label)

	var w_tip: Label = Label.new()
	w_tip.text = "Astuce : Appuyez sur [B] en jeu pour poser vos foreuses [1] et tapis [2-6] avec snap magnétique vers la trémie."
	w_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w_tip.add_theme_font_size_override("font_size", 10)
	w_tip.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	w_vb.add_child(w_tip)


func _add_machine_card(parent: GridContainer, key: String, icon_type: HudIcon.IconType, title_text: String, callback: Callable) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 14, 12))
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)

	var tile: PanelContainer = PanelContainer.new()
	tile.custom_minimum_size = Vector2(38.0, 38.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", UIStyle.make_box(Color(0.161, 0.176, 0.212, 1.0), UIPalette.SLATE_BORDER, 1, 8, 0, 5, 5))
	top.add_child(tile)
	tile.add_child(UIStyle.make_icon(icon_type, 22.0, UIPalette.GOLD))

	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	top.add_child(info)

	var t_lbl: Label = Label.new()
	t_lbl.text = title_text
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	info.add_child(t_lbl)

	var st_lbl: Label = Label.new()
	st_lbl.text = ""
	st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_lbl.add_theme_font_size_override("font_size", 10)
	st_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	info.add_child(st_lbl)

	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	vb.add_child(bottom)

	var qty_pill: PanelContainer = PanelContainer.new()
	qty_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	qty_pill.add_theme_stylebox_override("panel", UIStyle.make_section_pill_box(UIPalette.COBALT_ELECTRIC))
	bottom.add_child(qty_pill)
	var qty_lbl: Label = Label.new()
	qty_lbl.text = "0"
	qty_lbl.add_theme_font_size_override("font_size", 10)
	qty_lbl.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	qty_pill.add_child(qty_lbl)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(126.0, 32.0)
	btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(btn, "primary")
	btn.pressed.connect(callback)
	bottom.add_child(btn)

	_machine_cards[key] = {
		"stats": st_lbl,
		"qty": qty_lbl,
		"button": btn,
	}


# ==============================================================================
# PAGE 3 : TRÉMIE & NÉGOCE DES MINERAIS
# ==============================================================================
func _build_hopper_page(parent: PanelContainer) -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	parent.add_child(vb)

	_bag_fill_pill_label = _make_section_header(
		vb,
		HudIcon.IconType.HOPPER,
		UIPalette.HAZARD_ORANGE,
		"TRÉMIE BLINDÉE — INVENTAIRE & VENTE DES MINERAIS",
		"SAC : 0 / 15 KG"
	)

	var compare_row: HBoxContainer = HBoxContainer.new()
	compare_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	compare_row.add_theme_constant_override("separation", 14)
	vb.add_child(compare_row)

	# Colonne gauche : Contenu détaillé du sac
	var raw_card: PanelContainer = PanelContainer.new()
	raw_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raw_card.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER, 14, 12))
	compare_row.add_child(raw_card)

	var raw_vb: VBoxContainer = VBoxContainer.new()
	raw_vb.add_theme_constant_override("separation", 8)
	raw_card.add_child(raw_vb)

	_bag_weight_label = Label.new()
	_bag_weight_label.text = "Contenu du sac (0 / 15 kg)"
	_bag_weight_label.add_theme_font_size_override("font_size", 13)
	_bag_weight_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	raw_vb.add_child(_bag_weight_label)

	_bag_bar = ProgressBar.new()
	_bag_bar.custom_minimum_size = Vector2(0.0, 10.0)
	_bag_bar.max_value = 15.0
	_bag_bar.show_percentage = false
	_bag_fill_style = UIStyle.make_bar_fill(UIPalette.AMBER, 999)
	_bag_bar.add_theme_stylebox_override("background", UIStyle.make_bar_bg(999))
	_bag_bar.add_theme_stylebox_override("fill", _bag_fill_style)
	raw_vb.add_child(_bag_bar)

	for ore_type: int in OreData.ALL_TYPES:
		var ore_col: Color = OreData.get_color(ore_type)
		var row_box: PanelContainer = PanelContainer.new()
		row_box.add_theme_stylebox_override("panel", UIStyle.make_card_box(ore_col, Color(0.145, 0.157, 0.184, 1.0)))
		raw_vb.add_child(row_box)

		var o_row: HBoxContainer = HBoxContainer.new()
		o_row.add_theme_constant_override("separation", 8)
		row_box.add_child(o_row)

		var sw: ColorRect = ColorRect.new()
		sw.custom_minimum_size = Vector2(10.0, 10.0)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.color = ore_col
		o_row.add_child(sw)

		var n_lbl: Label = Label.new()
		n_lbl.text = "%s (%d € • p.%d)" % [OreData.get_ore_name(ore_type), OreData.get_value(ore_type), OreData.get_weight(ore_type)]
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.add_theme_font_size_override("font_size", 12)
		n_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		o_row.add_child(n_lbl)

		var c_lbl: Label = Label.new()
		c_lbl.text = "x0"
		c_lbl.add_theme_font_size_override("font_size", 12)
		c_lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
		o_row.add_child(c_lbl)

		var s_lbl: Label = Label.new()
		s_lbl.text = "0 €"
		s_lbl.custom_minimum_size = Vector2(64.0, 0.0)
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s_lbl.add_theme_font_size_override("font_size", 12)
		s_lbl.add_theme_color_override("font_color", UIPalette.GOLD)
		o_row.add_child(s_lbl)

		_ore_rows[ore_type] = {
			"row": row_box,
			"count": c_lbl,
			"sub": s_lbl,
		}

	# Colonne droite : Expédition Trémie & Services Surface
	var pure_card: PanelContainer = PanelContainer.new()
	pure_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pure_card.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.106, 0.141, 0.176, 1.0), UIPalette.COBALT_ELECTRIC, 1, 11, 0, 16, 14)
	)
	compare_row.add_child(pure_card)

	var pure_vb: VBoxContainer = VBoxContainer.new()
	pure_vb.add_theme_constant_override("separation", 10)
	pure_card.add_child(pure_vb)

	var badge_row: HBoxContainer = HBoxContainer.new()
	pure_vb.add_child(badge_row)
	var pure_badge: PanelContainer = PanelContainer.new()
	pure_badge.add_theme_stylebox_override("panel", UIStyle.make_box(UIPalette.COBALT_DEEP, UIPalette.COBALT_DEEP, 0, 6, 0, 8, 3))
	badge_row.add_child(pure_badge)
	var pb_lbl: Label = Label.new()
	pb_lbl.text = "SAS DE LIVRAISON ACTIF"
	pb_lbl.add_theme_font_size_override("font_size", 10)
	pb_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	pure_badge.add_child(pb_lbl)

	var b_sp: Control = Control.new()
	b_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge_row.add_child(b_sp)
	badge_row.add_child(UIStyle.make_icon(HudIcon.IconType.COBALT_CRYSTAL, 18.0, UIPalette.COBALT_ELECTRIC))

	var est_lbl: Label = Label.new()
	est_lbl.text = "VALEUR TOTALE DU SAC"
	est_lbl.add_theme_font_size_override("font_size", 10)
	est_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	pure_vb.add_child(est_lbl)

	_bag_value_big_label = Label.new()
	_bag_value_big_label.text = "0 €"
	_bag_value_big_label.add_theme_font_size_override("font_size", 32)
	_bag_value_big_label.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	pure_vb.add_child(_bag_value_big_label)

	for bullet: Array in [
		["• Envoi immédiat des minerais vers la trémie des geôliers", UIPalette.SUCCESS_SOFT],
		["• Recharge gratuite du carburant jetpack et des torches en surface", UIPalette.TEXT_SECONDARY],
		["• Les robots IA et tapis roulants créditent vos ventes automatiquement", UIPalette.TEXT_SECONDARY],
	]:
		var bl: Label = Label.new()
		bl.text = String(bullet[0])
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.add_theme_font_size_override("font_size", 11)
		bl.add_theme_color_override("font_color", bullet[1] as Color)
		pure_vb.add_child(bl)

	var sp_v: Control = Control.new()
	sp_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pure_vb.add_child(sp_v)

	_sell_all_button = Button.new()
	_sell_all_button.custom_minimum_size = Vector2(0.0, 42.0)
	_sell_all_button.add_theme_font_size_override("font_size", 13)
	_sell_all_button.text = "SAC VIDE"
	UIStyle.apply_button_variant(_sell_all_button, "cobalt")
	_sell_all_button.pressed.connect(_on_sell_all_pressed)
	pure_vb.add_child(_sell_all_button)


# ==============================================================================
# RAFRAÎCHISSEMENT DYNAMIQUE
# ==============================================================================
func refresh() -> void:
	_money_label.text = UIStyle.format_money(GameState.money)

	var used: int = GameState.get_backpack_used_weight()
	var cap: int = GameState.get_backpack_capacity()
	var bag_val: int = GameState.get_backpack_total_value()
	_cobalt_stock_label.text = "Sac : %d / %d kg" % [used, cap]
	_bag_fill_pill_label.text = "SAC : %d / %d KG" % [used, cap]
	_bag_weight_label.text = "Contenu du sac (%d / %d kg)" % [used, cap]
	_bag_bar.max_value = float(maxi(1, cap))
	_bag_bar.value = float(used)
	var ratio: float = float(used) / maxf(1.0, float(cap))
	if ratio >= 0.99:
		_bag_fill_style.bg_color = UIPalette.URGENT
	elif ratio >= 0.75:
		_bag_fill_style.bg_color = UIPalette.HAZARD_ORANGE
	else:
		_bag_fill_style.bg_color = UIPalette.GOLD

	_bag_value_big_label.text = UIStyle.format_money(bag_val)
	if bag_val > 0:
		_sell_all_button.disabled = false
		_sell_all_button.text = "TOUT VENDRE (+%s)" % UIStyle.format_money(bag_val)
	else:
		_sell_all_button.disabled = true
		_sell_all_button.text = "SAC VIDE"

	for ore_type: int in OreData.ALL_TYPES:
		var count: int = GameState.get_ore_count(ore_type)
		var sub: int = count * OreData.get_value(ore_type)
		var entry: Dictionary = _ore_rows[ore_type]
		(entry["count"] as Label).text = "x%d" % count
		(entry["sub"] as Label).text = UIStyle.format_money(sub)
		(entry["row"] as Control).modulate = Color(1.0, 1.0, 1.0, 1.0) if count > 0 else Color(0.75, 0.77, 0.80, 0.70)

	_refresh_tools_and_equipment()
	_refresh_machines()


func _refresh_tools_and_equipment() -> void:
	var eq_lv: int = GameState.get_tool_level(GameState.equipped_tool_tier)
	_active_tool_pill_label.text = "ÉQUIPÉ : %s • %s (NIV. %d/3)" % [
		GameState.get_tool_name().to_upper(),
		ToolTierData.get_alloy_name(eq_lv).to_upper(),
		eq_lv,
	]

	for entry: Dictionary in _tool_rows:
		var tier_id: int = int(entry["tier"])
		var panel: PanelContainer = entry["panel"] as PanelContainer
		var tile: PanelContainer = entry["tile"] as PanelContainer
		var meta: Label = entry["meta"] as Label
		var chips: Array = entry["chips"] as Array
		var btn: Button = entry["button"] as Button

		var cur_lv: int = GameState.get_tool_level(tier_id)
		var is_equipped: bool = (tier_id == GameState.equipped_tool_tier and cur_lv >= 1)
		var can_unlock: bool = GameState.can_unlock_tool(tier_id)

		if is_equipped:
			panel.add_theme_stylebox_override(
				"panel",
				UIStyle.make_box(Color(0.160, 0.145, 0.115, 1.0), UIPalette.AMBER, 1, 9, 0, 12, 9)
			)
			tile.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.AMBER))
			meta.text = "Équipé • Niv. %d/3 (%s) • Rayon %.2f m" % [
				cur_lv,
				ToolTierData.get_alloy_name(cur_lv),
				GameState.get_dig_radius(),
			]
		elif cur_lv >= 1:
			panel.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER, 12, 9))
			tile.add_theme_stylebox_override("panel", UIStyle.make_box(Color(0.165, 0.180, 0.212, 1.0), UIPalette.SLATE_BORDER, 1, 8, 0, 5, 5))
			meta.text = "Débloqué (Niv. %d/3 • %s) — %s" % [
				cur_lv,
				ToolTierData.get_alloy_name(cur_lv),
				ToolTierData.get_tier_description(tier_id),
			]
		else:
			panel.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 12, 9))
			tile.add_theme_stylebox_override("panel", UIStyle.make_box(Color(0.140, 0.152, 0.178, 1.0), UIPalette.SLATE_BORDER_SOFT, 1, 8, 0, 5, 5))
			meta.text = ToolTierData.get_tier_description(tier_id)

		for c_idx: int in range(3):
			var target_lv: int = c_idx + 1
			var c_dict: Dictionary = chips[c_idx]
			var c_panel: PanelContainer = c_dict["panel"] as PanelContainer
			var c_sub: Label = c_dict["sub"] as Label
			var lv_cost: int = ToolTierData.get_level_cost(tier_id, target_lv)

			if cur_lv >= target_lv:
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyle.make_box(Color(0.1333, 0.7725, 0.3686, 0.12), Color(0.1333, 0.7725, 0.3686, 0.45), 1, 7, 0, 8, 5)
				)
				c_sub.text = "Équipé" if (is_equipped and cur_lv == target_lv) else "Acquis"
				c_sub.add_theme_color_override("font_color", UIPalette.SUCCESS_SOFT)
				c_panel.modulate.a = 1.0
			elif target_lv == cur_lv + 1 and can_unlock:
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyle.make_box(Color(0.9608, 0.6196, 0.0431, 0.14), UIPalette.AMBER, 1, 7, 0, 8, 5)
				)
				c_sub.text = UIStyle.format_money(lv_cost)
				c_sub.add_theme_color_override("font_color", UIPalette.GOLD)
				c_panel.modulate.a = 1.0
			else:
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyle.make_box(Color(0.145, 0.157, 0.184, 1.0), UIPalette.SLATE_BORDER_SOFT, 1, 7, 0, 8, 5)
				)
				c_sub.text = UIStyle.format_money(lv_cost)
				c_sub.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
				c_panel.modulate.a = 0.55

		if cur_lv >= ToolTierData.MAX_TOOL_LEVEL:
			UIStyle.apply_button_variant(btn, "max_badge")
			btn.text = "MAX (3/3) ✓"
			btn.disabled = true
		elif cur_lv == 0 and not can_unlock:
			var lock_cost: int = ToolTierData.get_level_cost(tier_id, 1)
			UIStyle.apply_button_variant(btn, "secondary")
			btn.text = "VERROUILLÉ\n%s" % UIStyle.format_money(lock_cost)
			btn.disabled = true
		else:
			var next_lv: int = cur_lv + 1
			var next_cost: int = GameState.get_tool_next_level_cost(tier_id)
			var action_txt: String = (
				"FORGER NIV. 1" if next_lv == 1
				else ("NIV. %d %s" % [next_lv, ToolTierData.get_alloy_name(next_lv).to_upper()])
			)
			UIStyle.apply_button_variant(btn, "primary")
			btn.text = "%s\n%s" % [action_txt, UIStyle.format_money(next_cost)]
			btn.disabled = GameState.money < next_cost

	var c_bag: Dictionary = _equip_cards["backpack"]
	if GameState.is_backpack_maxed():
		(c_bag["title"] as Label).text = "Sac à dos (MAX — %d kg)" % GameState.get_backpack_capacity()
		(c_bag["desc"] as Label).text = "Capacité maximale atteinte."
		_set_card_button(c_bag["button"] as Button, 0, true)
	else:
		var next_cap: int = GameState.get_backpack_capacity_for_level(GameState.backpack_level + 1)
		(c_bag["title"] as Label).text = "Sac à dos (Niv. %d / %d)" % [GameState.backpack_level, GameState.MAX_BACKPACK_LEVEL]
		(c_bag["desc"] as Label).text = "Capacité : %d → %d kg." % [GameState.get_backpack_capacity(), next_cap]
		_set_card_button(c_bag["button"] as Button, GameState.get_backpack_upgrade_cost(), false)

	var c_jet: Dictionary = _equip_cards["jetpack"]
	if GameState.is_jetpack_maxed():
		(c_jet["title"] as Label).text = "Jetpack (MAX — %d carb.)" % int(GameState.get_max_fuel())
		(c_jet["desc"] as Label).text = "Propulsion maximale atteinte."
		_set_card_button(c_jet["button"] as Button, 0, true)
	else:
		var next_f: int = int(GameState.get_max_fuel_for_level(GameState.jetpack_level + 1))
		(c_jet["title"] as Label).text = "Jetpack (Niv. %d / %d)" % [GameState.jetpack_level, GameState.MAX_JETPACK_LEVEL]
		(c_jet["desc"] as Label).text = "Carburant : %d → %d et poussée verticale accrue." % [int(GameState.get_max_fuel()), next_f]
		_set_card_button(c_jet["button"] as Button, GameState.get_jetpack_upgrade_cost(), false)

	var c_light: Dictionary = _equip_cards["lighting"]
	if GameState.is_lighting_maxed():
		(c_light["title"] as Label).text = "Lampe & Torches (MAX)"
		(c_light["desc"] as Label).text = "Portée : %.0f m • Torches max : %d." % [GameState.get_headlamp_range(), GameState.get_max_torches()]
		_set_card_button(c_light["button"] as Button, 0, true)
	elif not GameState.is_headlamp_unlocked():
		(c_light["title"] as Label).text = "Débloquer Lampe Frontale [L]"
		(c_light["desc"] as Label).text = "Faisceau casque 18 m + torches %d → %d." % [GameState.get_max_torches(), GameState.get_max_torches_for_level(1)]
		_set_card_button(c_light["button"] as Button, GameState.get_lighting_upgrade_cost(), false)
	else:
		var nl: int = GameState.lighting_level + 1
		(c_light["title"] as Label).text = "Lampe & Torches (Niv. %d / %d)" % [GameState.lighting_level, GameState.MAX_LIGHTING_LEVEL]
		(c_light["desc"] as Label).text = "Portée %.0f → %.0f m • %d torches max." % [GameState.get_headlamp_range(), GameState.get_headlamp_range_for_level(nl), GameState.get_max_torches_for_level(nl)]
		_set_card_button(c_light["button"] as Button, GameState.get_lighting_upgrade_cost(), false)

	var slot_keys: Dictionary = {"knife": "[7]", "sword": "[8]", "pistol": "[9]"}
	for wid: String in _weapon_cards.keys():
		var w_card: Dictionary = _weapon_cards[wid]
		var wd: WeaponData = GameState.get_weapon_data(wid)
		if wd == null:
			continue
		var w_type_txt: String = "Distance" if wd.weapon_type == WeaponData.WeaponType.RANGED else "Mêlée"
		var w_btn: Button = w_card["button"] as Button
		(w_card["title"] as Label).text = "%s %s" % [wd.display_name, String(slot_keys.get(wid, ""))]
		(w_card["desc"] as Label).text = "%s • %.0f dég. • Portée %.1f m" % [w_type_txt, wd.damage, wd.attack_range]
		if GameState.has_weapon(wid):
			UIStyle.apply_button_variant(w_btn, "max_badge")
			var active_w: WeaponData = GameState.get_active_weapon_data()
			w_btn.text = "EN MAIN ✓" if (active_w != null and active_w.weapon_id == wid) else "POSSÉDÉ ✓"
			w_btn.disabled = true
		else:
			UIStyle.apply_button_variant(w_btn, "danger")
			w_btn.text = "Racheter (%s)" % UIStyle.format_money(wd.cost)
			w_btn.disabled = GameState.money < wd.cost


func _refresh_machines() -> void:
	var active_total: int = GameState.robot_count + GameState.drills_placed
	_machines_count_pill_label.text = "%d ACTIVES" % active_total
	_automation_summary_label.text = "Ventes Robots : %s  •  Ventes Foreuses/Tapis : %s" % [
		UIStyle.format_money(GameState.robot_total_earnings),
		UIStyle.format_money(GameState.automation_total_earnings),
	]

	var r_card: Dictionary = _machine_cards["robot"]
	(r_card["stats"] as Label).text = "Mine en autonomie (%d items max), se téléporte et vend automatiquement." % RobotConfig.STORAGE_CAPACITY
	(r_card["qty"] as Label).text = "× %d / %d actifs" % [GameState.robot_count, GameState.MAX_ROBOTS]
	var r_btn: Button = r_card["button"] as Button
	if GameState.is_robots_maxed():
		UIStyle.apply_button_variant(r_btn, "max_badge")
		r_btn.text = "MAX (%d/%d)" % [GameState.robot_count, GameState.MAX_ROBOTS]
		r_btn.disabled = false
	else:
		var r_cost: int = GameState.get_next_robot_cost()
		UIStyle.apply_button_variant(r_btn, "primary")
		r_btn.text = "Déployer (%s)" % UIStyle.format_money(r_cost)
		r_btn.disabled = GameState.money < r_cost

	var d_card: Dictionary = _machine_cards["vertical_drill"]
	var owned_drills: int = GameState.get_total_drills_owned()
	(d_card["stats"] as Label).text = "Extrait les minerais en profondeur vers vos tapis. Posées : %d | Stock : %d." % [GameState.drills_placed, GameState.drill_inventory]
	(d_card["qty"] as Label).text = "× %d / %d" % [owned_drills, GameState.MAX_DRILLS]
	var d_btn: Button = d_card["button"] as Button
	if GameState.is_drills_maxed():
		UIStyle.apply_button_variant(d_btn, "max_badge")
		d_btn.text = "MAX (%d/%d)" % [owned_drills, GameState.MAX_DRILLS]
		d_btn.disabled = false
	else:
		var d_cost: int = GameState.get_next_drill_cost()
		UIStyle.apply_button_variant(d_btn, "primary")
		d_btn.text = "Acheter (%s)" % UIStyle.format_money(d_cost)
		d_btn.disabled = GameState.money < d_cost

	var c_card: Dictionary = _machine_cards["conveyor_pack"]
	var pack_size: int = int(GameState.AUTOMATION_CONFIG.call("get_val", "CONVEYOR_PACK_SIZE"))
	var pack_cost: int = int(GameState.AUTOMATION_CONFIG.call("get_val", "CONVEYOR_PACK_COST"))
	(c_card["stats"] as Label).text = "Droit, Virages 90° et Pentes à poser avec [B]. Posés : %d | Stock : %d." % [GameState.conveyors_placed, GameState.conveyor_inventory]
	(c_card["qty"] as Label).text = "Stock %d" % GameState.conveyor_inventory
	var c_btn: Button = c_card["button"] as Button
	if GameState.is_conveyors_maxed():
		UIStyle.apply_button_variant(c_btn, "max_badge")
		c_btn.text = "MAX"
		c_btn.disabled = true
	else:
		UIStyle.apply_button_variant(c_btn, "cobalt")
		c_btn.text = "+%d (%s)" % [pack_size, UIStyle.format_money(pack_cost)]
		c_btn.disabled = GameState.money < pack_cost

	var dyn_card: Dictionary = _machine_cards["dynamite"]
	var dyn_maxed: bool = GameState.dynamite_count >= GameState.MAX_DYNAMITE
	(dyn_card["stats"] as Label).text = "Explose après 2 s en creusant un large cratère sphérique. Lancez avec [G]."
	(dyn_card["qty"] as Label).text = "Stock %d / %d" % [GameState.dynamite_count, GameState.MAX_DYNAMITE]
	var dyn_btn: Button = dyn_card["button"] as Button
	if dyn_maxed:
		UIStyle.apply_button_variant(dyn_btn, "max_badge")
		dyn_btn.text = "MAX"
		dyn_btn.disabled = true
	else:
		UIStyle.apply_button_variant(dyn_btn, "danger")
		dyn_btn.text = "+%d (%s)" % [GameState.DYNAMITE_PACK_SIZE, UIStyle.format_money(GameState.DYNAMITE_PACK_COST)]
		dyn_btn.disabled = GameState.money < GameState.DYNAMITE_PACK_COST


func _set_card_button(btn: Button, cost: int, is_maxed: bool) -> void:
	if is_maxed:
		UIStyle.apply_button_variant(btn, "max_badge")
		btn.text = "MAX ✓"
		btn.disabled = true
	else:
		UIStyle.apply_button_variant(btn, "primary")
		btn.text = "Acheter (%s)" % UIStyle.format_money(cost)
		btn.disabled = GameState.money < cost


# ==============================================================================
# ACTIONS BOUTIQUE
# ==============================================================================
func _on_tool_row_pressed(tier_id: int) -> void:
	var res: Dictionary = GameState.upgrade_tool(tier_id)
	var ok: bool = bool(res["ok"])
	_emit_shop_feedback(String(res["message"]), not ok)
	refresh()


func _on_weapon_card_pressed(weapon_id: String) -> void:
	var res: Dictionary = GameState.buy_weapon(weapon_id)
	var ok: bool = bool(res["ok"])
	_emit_shop_feedback(String(res["message"]), not ok)
	refresh()


func _on_sell_all_pressed() -> void:
	var earned: int = GameState.sell_all_backpack()
	if earned > 0:
		sale_completed.emit(earned)
		_emit_shop_feedback("Livraison expédiée par la trémie : +%s !" % UIStyle.format_money(earned), false)
		refresh()


func _on_buy_tool_tier() -> void:
	if GameState.buy_next_tool_tier():
		_emit_shop_feedback("Nouvel outil forgé : %s !" % GameState.get_tool_name(), false)
		refresh()


func _on_buy_dig_power() -> void:
	if GameState.buy_dig_power_upgrade():
		_emit_shop_feedback("Alliage & puissance améliorés (Niv. %d) !" % GameState.dig_power_level, false)
		refresh()


func _on_buy_backpack() -> void:
	if GameState.buy_backpack_upgrade():
		_emit_shop_feedback("Sac à dos agrandi (%d kg) !" % GameState.get_backpack_capacity(), false)
		refresh()


func _on_buy_jetpack() -> void:
	if GameState.buy_jetpack_upgrade():
		_emit_shop_feedback("Jetpack amélioré (Niv. %d) !" % GameState.jetpack_level, false)
		refresh()


func _on_buy_lighting() -> void:
	var was_locked: bool = not GameState.is_headlamp_unlocked()
	if GameState.buy_lighting_upgrade():
		if was_locked:
			_emit_shop_feedback("Lampe frontale débloquée ! Activez-la avec [L].", false)
		else:
			_emit_shop_feedback("Éclairage amélioré (Niv. %d) !" % GameState.lighting_level, false)
		refresh()


func _on_buy_dynamite() -> void:
	if GameState.buy_dynamite_pack():
		_emit_shop_feedback("+%d Dynamites achetées (Stock : %d) ! Lancez avec [G]." % [
			GameState.DYNAMITE_PACK_SIZE,
			GameState.dynamite_count,
		], false)
		refresh()


func _on_deploy_robot() -> void:
	var result: Dictionary = GameState.deploy_mining_robot()
	var ok: bool = bool(result["ok"])
	_emit_shop_feedback(String(result["message"]), not ok)
	refresh()


func _on_buy_vertical_drill() -> void:
	var result: Dictionary = GameState.buy_vertical_drill()
	var ok: bool = bool(result["ok"])
	_emit_shop_feedback(String(result["message"]), not ok)
	refresh()


func _on_buy_conveyor_pack() -> void:
	var result: Dictionary = GameState.buy_conveyor_pack()
	var ok: bool = bool(result["ok"])
	_emit_shop_feedback(String(result["message"]), not ok)
	refresh()
