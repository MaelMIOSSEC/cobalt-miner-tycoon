class_name StatsModal
extends CanvasLayer

## Statistiques de l'Enclos (Écran 4 — maquettes_ui.html) :
## - Coque modale industrielle avec bande de chantier 5 px
## - Colonne gauche : Progression vers la Liberté (1 000 000 €), 4 KPI clés et barre d'exploitation
## - Colonne droite : Extraction par minerai, trésors, équipement complet et activité.

signal closed

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/MainPanel
@onready var shell_vbox: VBoxContainer = $Root/MainPanel/ShellVBox

var _header_time_pill: Label
var _freedom_pct_label: Label
var _freedom_amount_label: Label
var _freedom_bar: ProgressBar

var _kpi_values: Dictionary = {} # key -> { "val": Label, "sub": Label }
var _destr_rate_label: Label
var _seg_intact: ColorRect
var _seg_quarry: ColorRect
var _seg_deep: ColorRect
var _legend_intact: Label
var _legend_quarry: Label
var _legend_deep: Label

var _ore_counts: Dictionary = {} # OreType -> Label
var _extra_ore_labels: Dictionary = {}
var _equip_values: Dictionary = {}


func _ready() -> void:
	visible = false
	_build_ui()
	GameState.stats_changed.connect(_refresh_if_visible)
	GameState.equipment_changed.connect(_refresh_if_visible)


func open_modal() -> void:
	refresh()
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


func _refresh_if_visible() -> void:
	if visible:
		refresh()


func _build_ui() -> void:
	main_panel.add_theme_stylebox_override("panel", UIStyle.make_modal_shell_box())
	shell_vbox.add_child(UIStyle.make_hazard_stripe_bar(5.0))

	_build_header()
	_build_body()
	_build_footer()


func _build_header() -> void:
	var header: PanelContainer = PanelContainer.new()
	header.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(false))
	shell_vbox.add_child(header)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	header.add_child(hbox)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(34.0, 34.0)
	icon_box.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.COBALT_ELECTRIC))
	hbox.add_child(icon_box)
	icon_box.add_child(UIStyle.make_icon(HudIcon.IconType.BAR_CHART, 18.0, UIPalette.COBALT_ELECTRIC))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	hbox.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "STATISTIQUES DE L'ENCLOS"
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Suivi économique de votre détention, extraction souterraine et activité logistique"
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	title_vb.add_child(sub_lbl)

	var time_pill: PanelContainer = PanelContainer.new()
	time_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	time_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.2196, 0.7412, 0.9725, 0.10), Color(0.2196, 0.7412, 0.9725, 0.35), 1, 9, 0, 12, 6)
	)
	hbox.add_child(time_pill)
	_header_time_pill = Label.new()
	_header_time_pill.text = "Emplacement 1  •  00m 00s"
	_header_time_pill.add_theme_font_size_override("font_size", 11)
	_header_time_pill.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	time_pill.add_child(_header_time_pill)

	var close_btn: Button = Button.new()
	close_btn.text = "[ESC] Retour"
	close_btn.custom_minimum_size = Vector2(96.0, 32.0)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(close_btn, "secondary")
	close_btn.pressed.connect(close_modal)
	hbox.add_child(close_btn)


func _build_body() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	shell_vbox.add_child(margin)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	margin.add_child(cols)

	# COLONNE GAUCHE : Objectif Liberté + 4 KPI + Barre d'exploitation
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 12))
	cols.add_child(left_panel)
	_build_left_column(left_panel)

	# COLONNE DROITE : Minerais Extraits + Équipement & Activité
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 12))
	cols.add_child(right_panel)
	_build_right_column(right_panel)


func _build_left_column(parent: PanelContainer) -> void:
	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 8)
	parent.add_child(outer_vb)

	# En-tête section
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	outer_vb.add_child(head)
	head.add_child(UIStyle.make_icon(HudIcon.IconType.STAR, 14.0, UIPalette.GOLD))
	var t_lbl: Label = Label.new()
	t_lbl.text = "PROGRESSION & INDICATEURS CLÉS"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 12)
	t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	head.add_child(t_lbl)
	outer_vb.add_child(HSeparator.new())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vb.add_child(scroll)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	scroll.add_child(vb)

	# Carte Progression vers la Liberté
	var f_card: PanelContainer = PanelContainer.new()
	f_card.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.165, 0.145, 0.115, 1.0), Color(0.9608, 0.6196, 0.0431, 0.48), 1, 11, 0, 14, 12)
	)
	vb.add_child(f_card)
	var f_vb: VBoxContainer = VBoxContainer.new()
	f_vb.add_theme_constant_override("separation", 7)
	f_card.add_child(f_vb)

	var f_top: HBoxContainer = HBoxContainer.new()
	f_vb.add_child(f_top)
	var f_title: Label = Label.new()
	f_title.text = "PROGRESSION VERS LA LIBERTÉ"
	f_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_title.add_theme_font_size_override("font_size", 11)
	f_title.add_theme_color_override("font_color", UIPalette.GOLD)
	f_top.add_child(f_title)
	_freedom_pct_label = Label.new()
	_freedom_pct_label.text = "0.00 %"
	_freedom_pct_label.add_theme_font_size_override("font_size", 13)
	_freedom_pct_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	f_top.add_child(_freedom_pct_label)

	_freedom_amount_label = Label.new()
	_freedom_amount_label.text = "0 € / 1 000 000 €"
	_freedom_amount_label.add_theme_font_size_override("font_size", 24)
	_freedom_amount_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	f_vb.add_child(_freedom_amount_label)

	_freedom_bar = ProgressBar.new()
	_freedom_bar.custom_minimum_size = Vector2(0.0, 10.0)
	_freedom_bar.max_value = 100.0
	_freedom_bar.show_percentage = false
	_freedom_bar.add_theme_stylebox_override("background", UIStyle.make_bar_bg(999))
	_freedom_bar.add_theme_stylebox_override("fill", UIStyle.make_bar_fill(UIPalette.HAZARD_ORANGE, 999))
	f_vb.add_child(_freedom_bar)

	var miles: HBoxContainer = HBoxContainer.new()
	f_vb.add_child(miles)
	for m_txt: String in ["0 € (Début)", "250 k€ (Palier 3)", "500 k€ (Palier 4)", "1 M€ (Liberté)"]:
		var m_lbl: Label = Label.new()
		m_lbl.text = m_txt
		m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_lbl.add_theme_font_size_override("font_size", 9)
		m_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
		miles.add_child(m_lbl)

	# Grille 2x2 KPI
	var kpi_grid: GridContainer = GridContainer.new()
	kpi_grid.columns = 2
	kpi_grid.add_theme_constant_override("h_separation", 10)
	kpi_grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(kpi_grid)

	_add_kpi_card(kpi_grid, "total_ores", "TOTAL EXTRAIT", UIPalette.COBALT_ELECTRIC)
	_add_kpi_card(kpi_grid, "money_earned", "GAINS CUMULÉS", UIPalette.GOLD)
	_add_kpi_card(kpi_grid, "auto_income", "REVENU AUTOMATISÉ", UIPalette.SUCCESS_SOFT)
	_add_kpi_card(kpi_grid, "max_depth", "PROFONDEUR MAXIMALE", UIPalette.TEXT_PRIMARY)

	# Carte Exploitation / Destruction de la Plaine
	var d_card: PanelContainer = PanelContainer.new()
	d_card.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(UIPalette.SLATE_ROW, Color(0.9373, 0.2667, 0.2667, 0.36), 1, 11, 0, 12, 10)
	)
	vb.add_child(d_card)
	var d_vb: VBoxContainer = VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 8)
	d_card.add_child(d_vb)

	var d_head: HBoxContainer = HBoxContainer.new()
	d_vb.add_child(d_head)
	var d_title: Label = Label.new()
	d_title.text = "EXPLOITATION DE LA PLAINE"
	d_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_title.add_theme_font_size_override("font_size", 11)
	d_title.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	d_head.add_child(d_title)

	_destr_rate_label = Label.new()
	_destr_rate_label.text = "0 % Exploitée"
	_destr_rate_label.add_theme_font_size_override("font_size", 12)
	_destr_rate_label.add_theme_color_override("font_color", UIPalette.URGENT_SOFT)
	d_head.add_child(_destr_rate_label)

	var stack_panel: PanelContainer = PanelContainer.new()
	stack_panel.add_theme_stylebox_override("panel", UIStyle.make_box(UIPalette.BG_DEEP, UIPalette.SLATE_BORDER_SOFT, 1, 999, 0, 2, 2))
	d_vb.add_child(stack_panel)

	var stack_row: HBoxContainer = HBoxContainer.new()
	stack_row.custom_minimum_size = Vector2(0.0, 10.0)
	stack_row.add_theme_constant_override("separation", 2)
	stack_panel.add_child(stack_row)

	_seg_intact = ColorRect.new()
	_seg_intact.color = UIPalette.SUCCESS_SOFT
	_seg_intact.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seg_intact.size_flags_stretch_ratio = 0.85
	stack_row.add_child(_seg_intact)

	_seg_quarry = ColorRect.new()
	_seg_quarry.color = UIPalette.AMBER
	_seg_quarry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seg_quarry.size_flags_stretch_ratio = 0.10
	stack_row.add_child(_seg_quarry)

	_seg_deep = ColorRect.new()
	_seg_deep.color = UIPalette.URGENT
	_seg_deep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seg_deep.size_flags_stretch_ratio = 0.05
	stack_row.add_child(_seg_deep)

	var leg_row: HBoxContainer = HBoxContainer.new()
	leg_row.add_theme_constant_override("separation", 8)
	d_vb.add_child(leg_row)
	_legend_intact = _make_legend_item(leg_row, UIPalette.SUCCESS_SOFT, "Intacte : 100 %")
	_legend_quarry = _make_legend_item(leg_row, UIPalette.AMBER, "Carrière : 0 %")
	_legend_deep = _make_legend_item(leg_row, UIPalette.URGENT, "Profond : 0 %")


func _make_legend_item(parent: HBoxContainer, col: Color, txt: String) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 5)
	parent.add_child(row)
	var dot: ColorRect = ColorRect.new()
	dot.custom_minimum_size = Vector2(8.0, 8.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = col
	row.add_child(dot)
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	row.add_child(lbl)
	return lbl


func _add_kpi_card(parent: GridContainer, key: String, caption: String, val_color: Color) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 12, 10))
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	var cap: Label = Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 9)
	cap.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	vb.add_child(cap)

	var val: Label = Label.new()
	val.text = "—"
	val.add_theme_font_size_override("font_size", 20)
	val.add_theme_color_override("font_color", val_color)
	vb.add_child(val)

	var sub: Label = Label.new()
	sub.text = ""
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	vb.add_child(sub)

	_kpi_values[key] = {"val": val, "sub": sub}


func _build_right_column(parent: PanelContainer) -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	parent.add_child(vb)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(UIStyle.make_icon(HudIcon.IconType.COBALT_CRYSTAL, 14.0, UIPalette.COBALT_ELECTRIC))
	var t_lbl: Label = Label.new()
	t_lbl.text = "EXTRACTION, ÉQUIPEMENT & ACTIVITÉ"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 12)
	t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	head.add_child(t_lbl)
	vb.add_child(HSeparator.new())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var content_vb: VBoxContainer = VBoxContainer.new()
	content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vb.add_theme_constant_override("separation", 6)
	scroll.add_child(content_vb)

	var ore_sec: Label = Label.new()
	ore_sec.text = "MINERAIS EXTRAITS"
	ore_sec.add_theme_font_size_override("font_size", 10)
	ore_sec.add_theme_color_override("font_color", UIPalette.AMBER)
	content_vb.add_child(ore_sec)

	var ores_grid: GridContainer = GridContainer.new()
	ores_grid.columns = 2
	ores_grid.add_theme_constant_override("h_separation", 8)
	ores_grid.add_theme_constant_override("v_separation", 6)
	content_vb.add_child(ores_grid)

	for ore_type: int in OreData.ALL_TYPES:
		var row_p: PanelContainer = PanelContainer.new()
		row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_p.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 10, 6))
		ores_grid.add_child(row_p)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		row_p.add_child(hbox)

		var sw: ColorRect = ColorRect.new()
		sw.custom_minimum_size = Vector2(10.0, 10.0)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.color = OreData.get_color(ore_type)
		hbox.add_child(sw)

		var n_lbl: Label = Label.new()
		n_lbl.text = OreData.get_ore_name(ore_type)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.add_theme_font_size_override("font_size", 11)
		n_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		hbox.add_child(n_lbl)

		var c_lbl: Label = Label.new()
		c_lbl.text = "0"
		c_lbl.add_theme_font_size_override("font_size", 12)
		c_lbl.add_theme_color_override("font_color", UIPalette.GOLD)
		hbox.add_child(c_lbl)
		_ore_counts[ore_type] = c_lbl

	var eq_sec: Label = Label.new()
	eq_sec.text = "ÉQUIPEMENT & ACTIVITÉ DE CHANTIER"
	eq_sec.add_theme_font_size_override("font_size", 10)
	eq_sec.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	content_vb.add_child(eq_sec)

	_equip_values["tool"] = _add_stat_row(content_vb, "Outil principal", UIPalette.GOLD)
	_equip_values["dig_level"] = _add_stat_row(content_vb, "Puissance de forage", UIPalette.TEXT_PRIMARY)
	_equip_values["backpack"] = _add_stat_row(content_vb, "Capacité du sac", UIPalette.TEXT_PRIMARY)
	_equip_values["jetpack"] = _add_stat_row(content_vb, "Jetpack", UIPalette.COBALT_GLOW)
	_equip_values["lighting"] = _add_stat_row(content_vb, "Lampe & Torches", UIPalette.AMBER_SOFT)
	_equip_values["drones"] = _add_stat_row(content_vb, "Robots mineurs IA", UIPalette.COBALT_ELECTRIC)
	_equip_values["drills"] = _add_stat_row(content_vb, "Foreuses verticales", UIPalette.AMBER)
	_equip_values["conveyors"] = _add_stat_row(content_vb, "Tapis roulants", UIPalette.COBALT_GLOW)
	_extra_ore_labels["chests"] = _add_stat_row(content_vb, "Coffres au trésor ouverts", UIPalette.GOLD)
	_extra_ore_labels["balance"] = _add_stat_row(content_vb, "Solde disponible", UIPalette.SUCCESS_SOFT)
	_equip_values["upgrades"] = _add_stat_row(content_vb, "Améliorations achetées", UIPalette.SUCCESS_SOFT)
	_equip_values["torches"] = _add_stat_row(content_vb, "Torches posées", UIPalette.TEXT_SECONDARY)
	_equip_values["dynamite"] = _add_stat_row(content_vb, "Dynamites lancées", UIPalette.URGENT_SOFT)
	_equip_values["recalls"] = _add_stat_row(content_vb, "Rappels d'urgence", UIPalette.URGENT_SOFT)


func _add_stat_row(parent: VBoxContainer, label_text: String, val_color: Color) -> Label:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_DIVIDER, 10, 5))
	parent.add_child(panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	panel.add_child(hbox)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	hbox.add_child(lbl)

	var val: Label = Label.new()
	val.text = "—"
	val.add_theme_font_size_override("font_size", 11)
	val.add_theme_color_override("font_color", val_color)
	hbox.add_child(val)
	return val


func _build_footer() -> void:
	var footer: PanelContainer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(true))
	shell_vbox.add_child(footer)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	footer.add_child(hbox)

	hbox.add_child(UIStyle.make_keycap_dark("ESC", 9))
	var hint: Label = Label.new()
	hint.text = "Revenir"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	hbox.add_child(hint)

	var ok_btn: Button = Button.new()
	ok_btn.text = "Fermer le rapport"
	ok_btn.custom_minimum_size = Vector2(146.0, 32.0)
	ok_btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(ok_btn, "primary")
	ok_btn.pressed.connect(close_modal)
	hbox.add_child(ok_btn)


func refresh() -> void:
	_header_time_pill.text = "Emplacement 1  •  Temps : %s" % GameState.format_play_time()

	var pct: float = clampf(float(GameState.money) / float(UIPalette.FREEDOM_GOAL) * 100.0, 0.0, 100.0)
	_freedom_pct_label.text = "%.2f %%" % pct
	_freedom_amount_label.text = "%s / 1 000 000 €" % UIStyle.format_money(GameState.money)
	_freedom_bar.value = maxf(pct, 2.0 if GameState.money > 0 else 0.0)

	var total_ores: int = GameState.get_total_ores_mined_count()
	(_kpi_values["total_ores"]["val"] as Label).text = "%d unités" % total_ores
	(_kpi_values["total_ores"]["sub"] as Label).text = "%d Cobalt • %d coffres" % [
		GameState.get_ore_mined_count(OreData.OreType.COBALT),
		GameState.total_chests_opened,
	]

	(_kpi_values["money_earned"]["val"] as Label).text = UIStyle.format_money(GameState.total_money_earned)
	(_kpi_values["money_earned"]["sub"] as Label).text = "Investi : %s" % UIStyle.format_money(GameState.total_money_spent)

	var est_rate: int = GameState.robot_count * 12 + GameState.drills_placed * 18
	(_kpi_values["auto_income"]["val"] as Label).text = "+ %s / s" % UIStyle.format_money(est_rate)
	(_kpi_values["auto_income"]["sub"] as Label).text = "%d machines actives • %d tapis" % [
		GameState.robot_count + GameState.drills_placed,
		GameState.conveyors_placed,
	]

	(_kpi_values["max_depth"]["val"] as Label).text = "%.1f m" % GameState.max_depth_reached
	(_kpi_values["max_depth"]["sub"] as Label).text = "Outil : %s (Palier %d)" % [GameState.get_tool_name(), GameState.tool_tier]

	# Barre empilée d'exploitation (calculée selon l'avancement souterrain & extraction)
	var quarry_pct: int = clampi(int(round(float(total_ores) * 0.45 + GameState.max_depth_reached * 0.55)), 0, 65)
	var deep_pct: int = clampi(int(round(float(GameState.drills_placed) * 5.0 + float(GameState.total_dynamites_thrown) * 1.5)), 0, 35)
	var exploited: int = mini(100, quarry_pct + deep_pct)
	var intact_pct: int = maxi(0, 100 - exploited)
	_destr_rate_label.text = "%d %% Exploitée" % exploited
	_seg_intact.size_flags_stretch_ratio = maxf(0.01, float(intact_pct))
	_seg_quarry.size_flags_stretch_ratio = maxf(0.01, float(quarry_pct))
	_seg_deep.size_flags_stretch_ratio = maxf(0.01, float(deep_pct))
	_seg_quarry.visible = quarry_pct > 0
	_seg_deep.visible = deep_pct > 0
	_legend_intact.text = "Plaine intacte : %d %%" % intact_pct
	_legend_quarry.text = "Carrière : %d %%" % quarry_pct
	_legend_deep.text = "Impact profond : %d %%" % deep_pct

	for ore_type: int in OreData.ALL_TYPES:
		(_ore_counts[ore_type] as Label).text = "%d" % GameState.get_ore_mined_count(ore_type)

	(_extra_ore_labels["chests"] as Label).text = "%d" % GameState.total_chests_opened
	(_extra_ore_labels["balance"] as Label).text = UIStyle.format_money(GameState.money)

	var eq_lv: int = GameState.get_tool_level(GameState.equipped_tool_tier)
	(_equip_values["tool"] as Label).text = "%s (Niv. %d / %d • %s)" % [
		GameState.get_tool_name(),
		eq_lv,
		ToolTierData.MAX_TOOL_LEVEL,
		ToolTierData.get_alloy_name(eq_lv),
	]
	(_equip_values["dig_level"] as Label).text = "Rayon %.2f m (Palier %d / %d)" % [
		GameState.get_dig_radius(),
		GameState.equipped_tool_tier,
		ToolTierData.MAX_TIER,
	]
	(_equip_values["backpack"] as Label).text = "%d kg (Niv. %d)" % [GameState.get_backpack_capacity(), GameState.backpack_level]
	(_equip_values["jetpack"] as Label).text = "Niv. %d (%d carb.)" % [GameState.jetpack_level, int(GameState.get_max_fuel())]
	var light_txt: String = "Niv. %d (%d torches)" % [GameState.lighting_level, GameState.get_max_torches()] if GameState.is_headlamp_unlocked() else "Torches seules (%d)" % GameState.get_max_torches()
	(_equip_values["lighting"] as Label).text = light_txt
	(_equip_values["drones"] as Label).text = "%d / %d (%s)" % [GameState.robot_count, GameState.MAX_ROBOTS, UIStyle.format_money(GameState.robot_total_earnings)]
	(_equip_values["drills"] as Label).text = "%d / %d (Stock : %d)" % [GameState.drills_placed, GameState.MAX_DRILLS, GameState.drill_inventory]
	(_equip_values["conveyors"] as Label).text = "%d posés (Stock : %d)" % [GameState.conveyors_placed, GameState.conveyor_inventory]
	(_equip_values["upgrades"] as Label).text = "%d" % GameState.total_upgrades_bought
	(_equip_values["torches"] as Label).text = "%d" % GameState.total_torches_placed
	(_equip_values["dynamite"] as Label).text = "%d" % GameState.total_dynamites_thrown
	(_equip_values["recalls"] as Label).text = "%d" % GameState.total_recalls
