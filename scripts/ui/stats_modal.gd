class_name StatsModal
extends CanvasLayer

## Modale affichant les statistiques complètes de la partie en cours :
## temps de jeu, profondeur record, économie, minerais extraits, équipement et activité.

signal closed

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/CenterContainer/MainPanel
@onready var eyebrow_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/Eyebrow
@onready var title_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/TitleLabel
@onready var close_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/CloseButton
@onready var summary_grid: GridContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/SummaryGrid
@onready var ores_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/OresPanel
@onready var ores_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/OresPanel/OresVBox/SectionTitle
@onready var ores_list: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/OresPanel/OresVBox/OresList
@onready var equip_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/EquipmentPanel
@onready var equip_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/EquipmentPanel/EquipVBox/SectionTitle
@onready var equip_list: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/EquipmentPanel/EquipVBox/EquipList

var _kpi_values: Dictionary = {} # key -> Label
var _ore_counts: Dictionary = {} # OreType -> Label
var _extra_ore_labels: Dictionary = {} # key -> Label
var _equip_values: Dictionary = {} # key -> Label


func _ready() -> void:
	visible = false
	_apply_styles()
	_build_summary_cards()
	_build_ores_rows()
	_build_equipment_rows()

	close_button.pressed.connect(close_modal)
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


func _apply_styles() -> void:
	var frame: StyleBoxFlat = UIStyle.make_box(
		UIPalette.SURFACE_PANEL,
		UIPalette.COPPER_PRIMARY,
		2,
		UIPalette.RADIUS_LG,
		18,
		0,
		0
	)
	main_panel.add_theme_stylebox_override("panel", frame)
	eyebrow_label.add_theme_color_override("font_color", UIPalette.COPPER_BRIGHT)
	title_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

	ores_panel.add_theme_stylebox_override("panel", UIStyle.make_box(UIPalette.SURFACE_INSET, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_MD, 0, 14, 12))
	equip_panel.add_theme_stylebox_override("panel", UIStyle.make_box(UIPalette.SURFACE_INSET, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_MD, 0, 14, 12))
	ores_title.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	equip_title.add_theme_color_override("font_color", UIPalette.AMBER_WARM)
	UIStyle.apply_button_variant(close_button, "secondary")


func _build_summary_cards() -> void:
	_add_kpi_card("play_time", "TEMPS D'EXPÉDITION", UIPalette.COPPER_BRIGHT)
	_add_kpi_card("max_depth", "PROFONDEUR RECORD", UIPalette.COBALT_ELECTRIC)
	_add_kpi_card("money_earned", "GAINS CUMULÉS", UIPalette.SUCCESS)
	_add_kpi_card("money_spent", "INVESTISSEMENTS", UIPalette.AMBER_WARM)


func _add_kpi_card(key: String, caption: String, accent: Color) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = UIStyle.make_box(UIPalette.SURFACE_ELEVATED, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_MD, 4, 12, 10)
	style.border_width_top = 3
	style.border_color = accent
	card.add_theme_stylebox_override("panel", style)
	summary_grid.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var cap_lbl: Label = Label.new()
	cap_lbl.text = caption
	cap_lbl.add_theme_font_size_override("font_size", 11)
	cap_lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	vbox.add_child(cap_lbl)

	var val_lbl: Label = Label.new()
	val_lbl.text = "—"
	val_lbl.add_theme_font_size_override("font_size", 20)
	val_lbl.add_theme_color_override("font_color", accent.lerp(UIPalette.TEXT_PRIMARY, 0.35))
	vbox.add_child(val_lbl)

	_kpi_values[key] = val_lbl


func _build_ores_rows() -> void:
	for ore_type: int in OreData.ALL_TYPES:
		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyle.make_box(UIPalette.SURFACE_ELEVATED, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_SM, 0, 10, 6)
		)
		ores_list.add_child(row_panel)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row_panel.add_child(hbox)

		var swatch: ColorRect = ColorRect.new()
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = OreData.get_color(ore_type)
		hbox.add_child(swatch)

		var name_lbl: Label = Label.new()
		name_lbl.text = OreData.get_ore_name(ore_type)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(name_lbl)

		var count_lbl: Label = Label.new()
		count_lbl.text = "0 extrait(s)"
		count_lbl.add_theme_font_size_override("font_size", 14)
		count_lbl.add_theme_color_override("font_color", UIPalette.AMBER_SOFT)
		hbox.add_child(count_lbl)

		_ore_counts[ore_type] = count_lbl

	var sep: HSeparator = HSeparator.new()
	ores_list.add_child(sep)

	_extra_ore_labels["total_ores"] = _add_stat_line(ores_list, "Total minerais extraits", UIPalette.COBALT_GLOW)
	_extra_ore_labels["chests"] = _add_stat_line(ores_list, "Coffres au trésor ouverts", UIPalette.AMBER_WARM)
	_extra_ore_labels["balance"] = _add_stat_line(ores_list, "Solde disponible", UIPalette.SUCCESS_SOFT)


func _build_equipment_rows() -> void:
	_equip_values["tool"] = _add_stat_line(equip_list, "Outil principal", UIPalette.AMBER_WARM)
	_equip_values["dig_level"] = _add_stat_line(equip_list, "Puissance de forage", UIPalette.TEXT_PRIMARY)
	_equip_values["backpack"] = _add_stat_line(equip_list, "Capacité du sac", UIPalette.TEXT_PRIMARY)
	_equip_values["jetpack"] = _add_stat_line(equip_list, "Jetpack", UIPalette.COBALT_GLOW)
	_equip_values["lighting"] = _add_stat_line(equip_list, "Lampe & Torches", UIPalette.AMBER_SOFT)
	_equip_values["drones"] = _add_stat_line(equip_list, "Robots mineurs IA", UIPalette.COBALT_ELECTRIC)
	_equip_values["drills"] = _add_stat_line(equip_list, "Foreuses verticales", UIPalette.AMBER_WARM)
	_equip_values["conveyors"] = _add_stat_line(equip_list, "Tapis roulants", UIPalette.COBALT_GLOW)

	var sep: HSeparator = HSeparator.new()
	equip_list.add_child(sep)

	_equip_values["upgrades"] = _add_stat_line(equip_list, "Améliorations achetées", UIPalette.SUCCESS_SOFT)
	_equip_values["torches"] = _add_stat_line(equip_list, "Torches posées", UIPalette.TEXT_SECONDARY)
	_equip_values["dynamite"] = _add_stat_line(equip_list, "Dynamites lancées", UIPalette.URGENT_SOFT)
	_equip_values["recalls"] = _add_stat_line(equip_list, "Rappels d'urgence", UIPalette.URGENT_SOFT)


func _add_stat_line(parent: VBoxContainer, label_text: String, val_color: Color) -> Label:
	var hbox: HBoxContainer = HBoxContainer.new()
	parent.add_child(hbox)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	hbox.add_child(lbl)

	var val: Label = Label.new()
	val.text = "—"
	val.add_theme_font_size_override("font_size", 14)
	val.add_theme_color_override("font_color", val_color)
	hbox.add_child(val)
	return val


func refresh() -> void:
	(_kpi_values["play_time"] as Label).text = GameState.format_play_time()
	(_kpi_values["max_depth"] as Label).text = "%.1f m" % GameState.max_depth_reached
	(_kpi_values["money_earned"] as Label).text = "$%d" % GameState.total_money_earned
	(_kpi_values["money_spent"] as Label).text = "$%d" % GameState.total_money_spent

	for ore_type: int in OreData.ALL_TYPES:
		var count: int = GameState.get_ore_mined_count(ore_type)
		(_ore_counts[ore_type] as Label).text = "%d" % count

	(_extra_ore_labels["total_ores"] as Label).text = "%d" % GameState.get_total_ores_mined_count()
	(_extra_ore_labels["chests"] as Label).text = "%d" % GameState.total_chests_opened
	(_extra_ore_labels["balance"] as Label).text = "$%d" % GameState.money

	(_equip_values["tool"] as Label).text = "%s (Palier %d / %d)" % [GameState.get_tool_name(), GameState.tool_tier, ToolTierData.MAX_TIER]
	(_equip_values["dig_level"] as Label).text = "Niv. %d / %d (%.2f m)" % [GameState.dig_power_level, GameState.MAX_DIG_POWER_LEVEL, GameState.get_dig_radius()]
	(_equip_values["backpack"] as Label).text = "%d poids (Niv. %d)" % [GameState.get_backpack_capacity(), GameState.backpack_level]
	(_equip_values["jetpack"] as Label).text = "Niv. %d (%d carb.)" % [GameState.jetpack_level, int(GameState.get_max_fuel())]
	var light_txt: String = "Niv. %d (%d torches)" % [GameState.lighting_level, GameState.get_max_torches()] if GameState.is_headlamp_unlocked() else "Torches seules (%d)" % GameState.get_max_torches()
	(_equip_values["lighting"] as Label).text = light_txt
	(_equip_values["drones"] as Label).text = "%d / %d actifs ($%d)" % [GameState.robot_count, GameState.MAX_ROBOTS, GameState.robot_total_earnings]
	(_equip_values["drills"] as Label).text = "%d / %d posées (Stock : %d)" % [GameState.drills_placed, GameState.MAX_DRILLS, GameState.drill_inventory]
	(_equip_values["conveyors"] as Label).text = "%d posés (Stock : %d)" % [GameState.conveyors_placed, GameState.conveyor_inventory]
	(_equip_values["upgrades"] as Label).text = "%d" % GameState.total_upgrades_bought
	(_equip_values["torches"] as Label).text = "%d" % GameState.total_torches_placed
	(_equip_values["dynamite"] as Label).text = "%d" % GameState.total_dynamites_thrown
	(_equip_values["recalls"] as Label).text = "%d" % GameState.total_recalls
