class_name ShopUI
extends CanvasLayer

## Interface modale du comptoir d'avant-poste harmonisée à la charte industrielle :
## - Colonne gauche : inventaire détaillé du sac à dos, réserve drones et vente globale ($).
## - Colonne droite : atelier d'améliorations à coûts exponentiels avec codes couleur sémantiques.

signal shop_closed
signal transaction_feedback(message: String, is_warning: bool)
signal sale_completed(earned: int)

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/CenterContainer/MainPanel
@onready var eyebrow_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/Eyebrow
@onready var title_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/TitleLabel
@onready var money_pill: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/MoneyPill
@onready var money_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/MoneyPill/MoneyLabel
@onready var close_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/CloseButton

@onready var sell_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel
@onready var sell_section_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/SectionTitle
@onready var bag_weight_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/BagWeightLabel
@onready var bag_bar: ProgressBar = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/BagBar
@onready var ore_list_vbox: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/OreListVBox
@onready var drone_reserve_card: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/DroneReserveCard
@onready var drone_reserve_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/DroneReserveCard/DroneReserveLabel
@onready var sell_all_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/SellAllButton
@onready var service_hint: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/SellPanel/SellMargin/SellVBox/ServiceHint

@onready var upgrade_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/UpgradePanel
@onready var upgrade_section_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/UpgradePanel/UpgradeMargin/UpgradeVBox/SectionTitle
@onready var upgrades_vbox: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/UpgradePanel/UpgradeMargin/UpgradeVBox/Scroll/UpgradesVBox

var _ore_rows: Dictionary = {} # OreType -> { "panel": PanelContainer, "count": Label, "subtotal": Label }
var _upgrade_cards: Dictionary = {} # key -> { "title": Label, "desc": Label, "button": Button, "variant": String }
var _bag_fill_style: StyleBoxFlat
var _shop_status_label: Label
var _shop_status_timer: float = 0.0


func _ready() -> void:
	visible = false
	_apply_theme_styles()
	_build_ore_rows()
	_build_upgrade_cards()
	_build_shop_status_banner()

	close_button.pressed.connect(close_shop)
	sell_all_button.pressed.connect(_on_sell_all_pressed)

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


func _process(delta: float) -> void:
	if _shop_status_timer > 0.0:
		_shop_status_timer -= delta
		if _shop_status_timer <= 0.0 and is_instance_valid(_shop_status_label):
			_shop_status_label.text = ""


func _build_shop_status_banner() -> void:
	var main_vbox: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox
	_shop_status_label = Label.new()
	_shop_status_label.name = "ShopStatusLabel"
	_shop_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_status_label.add_theme_font_size_override("font_size", 14)
	_shop_status_label.text = ""
	main_vbox.add_child(_shop_status_label)


func _emit_shop_feedback(message: String, is_warning: bool) -> void:
	if is_instance_valid(_shop_status_label):
		_shop_status_label.text = message
		_shop_status_label.add_theme_color_override("font_color", UIPalette.URGENT_SOFT if is_warning else UIPalette.SUCCESS_SOFT)
		_shop_status_timer = 3.2
	transaction_feedback.emit(message, is_warning)


func close_shop() -> void:
	if not visible:
		return
	visible = false
	shop_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		close_shop()
		get_viewport().set_input_as_handled()


func _refresh_if_open() -> void:
	if visible:
		refresh()


func refresh() -> void:
	money_label.text = "Solde : $%d" % GameState.money

	# Sac à dos & Vente (+ résumé ventes automatiques des Robots IA)
	var used: int = GameState.get_backpack_used_weight()
	var cap: int = GameState.get_backpack_capacity()
	var bag_val: int = GameState.get_backpack_total_value()
	bag_weight_label.text = "Sac à dos : %d / %d poids" % [used, cap]
	bag_bar.max_value = float(cap)
	bag_bar.value = float(used)
	var ratio: float = float(used) / maxf(1.0, float(cap))
	if ratio >= 0.99:
		_bag_fill_style.bg_color = UIPalette.URGENT
		_bag_fill_style.border_color = UIPalette.URGENT_SOFT
	elif ratio >= 0.75:
		_bag_fill_style.bg_color = UIPalette.WARNING
		_bag_fill_style.border_color = UIPalette.AMBER_SOFT
	else:
		_bag_fill_style.bg_color = UIPalette.COPPER_BRIGHT
		_bag_fill_style.border_color = UIPalette.AMBER_WARM

	drone_reserve_label.text = "Robots IA : %d / %d ($%d)  |  Foreuses : %d / %d ($%d)" % [
		GameState.robot_count,
		GameState.MAX_ROBOTS,
		GameState.robot_total_earnings,
		GameState.drills_placed,
		GameState.MAX_DRILLS,
		GameState.automation_total_earnings,
	]

	for ore_type: int in OreData.ALL_TYPES:
		var count: int = GameState.get_ore_count(ore_type)
		var sub: int = count * OreData.get_value(ore_type)
		var row: Dictionary = _ore_rows[ore_type]
		var count_lbl: Label = row["count"] as Label
		var sub_lbl: Label = row["subtotal"] as Label
		var row_panel: PanelContainer = row["panel"] as PanelContainer
		count_lbl.text = "x%d" % count
		sub_lbl.text = "$%d" % sub
		row_panel.modulate = Color(1.0, 1.0, 1.0, 1.0) if count > 0 else Color(0.75, 0.73, 0.70, 0.75)

	if bag_val > 0:
		sell_all_button.disabled = false
		sell_all_button.text = "TOUT VENDRE (+$%d)" % bag_val
	else:
		sell_all_button.disabled = true
		sell_all_button.text = "Sac vide"

	_refresh_upgrade_cards()


func _apply_theme_styles() -> void:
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

	money_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.SURFACE_INSET, UIPalette.AMBER_WARM, 16, 7)
	)
	money_label.add_theme_color_override("font_color", UIPalette.AMBER_WARM)

	var inset_panel: StyleBoxFlat = UIStyle.make_box(
		UIPalette.SURFACE_INSET,
		UIPalette.COPPER_BORDER_SOFT,
		1,
		UIPalette.RADIUS_MD,
		0,
		0,
		0
	)
	sell_panel.add_theme_stylebox_override("panel", inset_panel)
	upgrade_panel.add_theme_stylebox_override("panel", inset_panel)

	sell_section_title.add_theme_color_override("font_color", UIPalette.SUCCESS_SOFT)
	upgrade_section_title.add_theme_color_override("font_color", UIPalette.AMBER_WARM)
	bag_weight_label.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)

	_bag_fill_style = UIStyle.make_bar_fill(UIPalette.COPPER_BRIGHT, 4)
	bag_bar.add_theme_stylebox_override("background", UIStyle.make_bar_bg(4))
	bag_bar.add_theme_stylebox_override("fill", _bag_fill_style)

	drone_reserve_card.add_theme_stylebox_override(
		"panel",
		UIStyle.make_card_box(UIPalette.COBALT_ELECTRIC, UIPalette.SURFACE_ELEVATED)
	)
	drone_reserve_label.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	service_hint.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)

	UIStyle.apply_button_variant(close_button, "secondary")
	UIStyle.apply_button_variant(sell_all_button, "success")


func _build_ore_rows() -> void:
	for ore_type: int in OreData.ALL_TYPES:
		var ore_col: Color = OreData.get_color(ore_type)
		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyle.make_card_box(ore_col, UIPalette.SURFACE_ELEVATED)
		)
		ore_list_vbox.add_child(row_panel)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row_panel.add_child(hbox)

		var swatch: ColorRect = ColorRect.new()
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.color = ore_col
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(swatch)

		var name_lbl: Label = Label.new()
		name_lbl.text = "%s ($%d • p.%d)" % [
			OreData.get_ore_name(ore_type),
			OreData.get_value(ore_type),
			OreData.get_weight(ore_type),
		]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		hbox.add_child(name_lbl)

		var count_lbl: Label = Label.new()
		count_lbl.text = "x0"
		count_lbl.custom_minimum_size = Vector2(42, 0)
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.add_theme_font_size_override("font_size", 14)
		count_lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
		hbox.add_child(count_lbl)

		var sub_lbl: Label = Label.new()
		sub_lbl.text = "$0"
		sub_lbl.custom_minimum_size = Vector2(68, 0)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub_lbl.add_theme_color_override("font_color", UIPalette.AMBER_WARM)
		sub_lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(sub_lbl)

		_ore_rows[ore_type] = {
			"panel": row_panel,
			"count": count_lbl,
			"subtotal": sub_lbl,
		}


func _build_upgrade_cards() -> void:
	_add_upgrade_card("tool_tier", UIPalette.AMBER_WARM, "primary", _on_buy_tool_tier)
	_add_upgrade_card("dig_power", UIPalette.COPPER_BRIGHT, "cobalt", _on_buy_dig_power)
	_add_upgrade_card("backpack", UIPalette.COPPER_PRIMARY, "cobalt", _on_buy_backpack)
	_add_upgrade_card("jetpack", UIPalette.COBALT_ELECTRIC, "cobalt", _on_buy_jetpack)
	_add_upgrade_card("lighting", UIPalette.AMBER_SOFT, "cobalt", _on_buy_lighting)
	_add_upgrade_card("dynamite", UIPalette.URGENT, "danger", _on_buy_dynamite)
	_add_upgrade_card("robot", UIPalette.COBALT_GLOW, "cobalt", _on_deploy_robot)
	_add_upgrade_card("vertical_drill", UIPalette.AMBER_WARM, "primary", _on_buy_vertical_drill)
	_add_upgrade_card("conveyor_pack", UIPalette.COBALT_ELECTRIC, "cobalt", _on_buy_conveyor_pack)


func _add_upgrade_card(key: String, accent: Color, btn_variant: String, callback: Callable) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.make_card_box(accent, UIPalette.SURFACE_ELEVATED))
	upgrades_vbox.add_child(card)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 3)
	hbox.add_child(info_vbox)

	var title_lbl: Label = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", accent.lerp(UIPalette.TEXT_PRIMARY, 0.45))
	info_vbox.add_child(title_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vbox.add_child(desc_lbl)

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(148, 44)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button_variant(btn, btn_variant)
	btn.pressed.connect(callback)
	hbox.add_child(btn)

	_upgrade_cards[key] = {
		"title": title_lbl,
		"desc": desc_lbl,
		"button": btn,
		"variant": btn_variant,
	}


func _refresh_upgrade_cards() -> void:
	# 1. Palier d'outil
	var c_tier: Dictionary = _upgrade_cards["tool_tier"]
	if GameState.is_tool_tier_maxed():
		(c_tier["title"] as Label).text = "Outil : %s (Palier MAX)" % GameState.get_tool_name()
		(c_tier["desc"] as Label).text = ToolTierData.get_tier_description(GameState.tool_tier)
		_set_card_button(c_tier["button"] as Button, 0, true)
	else:
		var next_tier: int = GameState.tool_tier + 1
		var next_name: String = ToolTierData.get_tier_name(next_tier)
		(c_tier["title"] as Label).text = "Évolution Outil : %s -> %s" % [GameState.get_tool_name(), next_name]
		(c_tier["desc"] as Label).text = ToolTierData.get_tier_description(next_tier)
		_set_card_button(c_tier["button"] as Button, GameState.get_next_tool_tier_cost(), false)

	# 2. Puissance / Rayon de minage
	var c_pow: Dictionary = _upgrade_cards["dig_power"]
	(c_pow["title"] as Label).text = "Vitesse & Rayon de minage (Niv. %d / %d)" % [GameState.dig_power_level, GameState.MAX_DIG_POWER_LEVEL]
	(c_pow["desc"] as Label).text = "Rayon actuel : %.2f m — Augmente le volume creusé et la cadence." % GameState.get_dig_radius()
	_set_card_button(c_pow["button"] as Button, GameState.get_dig_power_cost(), GameState.is_dig_power_maxed())

	# 3. Sac à dos
	var c_bag: Dictionary = _upgrade_cards["backpack"]
	if GameState.is_backpack_maxed():
		(c_bag["title"] as Label).text = "Sac à dos (Niv. MAX — %d poids)" % GameState.get_backpack_capacity()
		(c_bag["desc"] as Label).text = "Capacité maximale atteinte."
		_set_card_button(c_bag["button"] as Button, 0, true)
	else:
		var next_cap: int = GameState.get_backpack_capacity_for_level(GameState.backpack_level + 1)
		(c_bag["title"] as Label).text = "Sac à dos (Niv. %d / %d)" % [GameState.backpack_level, GameState.MAX_BACKPACK_LEVEL]
		(c_bag["desc"] as Label).text = "Capacité de transport : %d -> %d poids." % [GameState.get_backpack_capacity(), next_cap]
		_set_card_button(c_bag["button"] as Button, GameState.get_backpack_upgrade_cost(), false)

	# 4. Jetpack
	var c_jet: Dictionary = _upgrade_cards["jetpack"]
	if GameState.is_jetpack_maxed():
		(c_jet["title"] as Label).text = "Jetpack (Niv. MAX — %d carburant)" % int(GameState.get_max_fuel())
		(c_jet["desc"] as Label).text = "Propulsion maximale atteinte."
		_set_card_button(c_jet["button"] as Button, 0, true)
	else:
		var next_fuel: int = int(GameState.get_max_fuel_for_level(GameState.jetpack_level + 1))
		(c_jet["title"] as Label).text = "Jetpack (Niv. %d / %d)" % [GameState.jetpack_level, GameState.MAX_JETPACK_LEVEL]
		(c_jet["desc"] as Label).text = "Carburant : %d -> %d et poussée verticale accrue." % [int(GameState.get_max_fuel()), next_fuel]
		_set_card_button(c_jet["button"] as Button, GameState.get_jetpack_upgrade_cost(), false)

	# 5. Éclairage & Lampe frontale
	var c_light: Dictionary = _upgrade_cards["lighting"]
	if GameState.is_lighting_maxed():
		(c_light["title"] as Label).text = "Éclairage & Lampe (Niv. MAX)"
		(c_light["desc"] as Label).text = "Portée lampe : %.0f m | Torches max : %d." % [GameState.get_headlamp_range(), GameState.get_max_torches()]
		_set_card_button(c_light["button"] as Button, 0, true)
	elif not GameState.is_headlamp_unlocked():
		(c_light["title"] as Label).text = "Débloquer Lampe frontale [L]"
		(c_light["desc"] as Label).text = "Faisceau directionnel sur casque (18 m) + capacité torches (%d -> %d)." % [
			GameState.get_max_torches(),
			GameState.get_max_torches_for_level(1),
		]
		_set_card_button(c_light["button"] as Button, GameState.get_lighting_upgrade_cost(), false)
	else:
		var next_l: int = GameState.lighting_level + 1
		(c_light["title"] as Label).text = "Lampe frontale & Torches (Niv. %d / %d)" % [GameState.lighting_level, GameState.MAX_LIGHTING_LEVEL]
		(c_light["desc"] as Label).text = "Portée : %.0f m -> %.0f m, intensité accrue et %d torches max." % [
			GameState.get_headlamp_range(),
			GameState.get_headlamp_range_for_level(next_l),
			GameState.get_max_torches_for_level(next_l),
		]
		_set_card_button(c_light["button"] as Button, GameState.get_lighting_upgrade_cost(), false)

	# 6. Dynamite (consommable)
	var c_dyn: Dictionary = _upgrade_cards["dynamite"]
	var dyn_maxed: bool = GameState.dynamite_count >= GameState.MAX_DYNAMITE
	(c_dyn["title"] as Label).text = "Dynamite [G] — Pack x%d (Stock : %d / %d)" % [
		GameState.DYNAMITE_PACK_SIZE,
		GameState.dynamite_count,
		GameState.MAX_DYNAMITE,
	]
	(c_dyn["desc"] as Label).text = "Explose après 2 s en creusant un large cratère sphérique et libère les minerais."
	_set_card_button(c_dyn["button"] as Button, GameState.DYNAMITE_PACK_COST, dyn_maxed)

	# 7. Robots mineurs autonomes IA (plafond strict 4 / 4)
	var c_robot: Dictionary = _upgrade_cards["robot"]
	var robot_btn: Button = c_robot["button"] as Button
	if GameState.is_robots_maxed():
		(c_robot["title"] as Label).text = "Robots mineurs IA (%d / %d — LIMITE MAX)" % [
			GameState.robot_count,
			GameState.MAX_ROBOTS,
		]
		(c_robot["desc"] as Label).text = "Plafond de %d robots actifs atteint. Chaque robot stocke %d items puis se téléporte vendre automatiquement." % [
			GameState.MAX_ROBOTS,
			RobotConfig.STORAGE_CAPACITY,
		]
		robot_btn.text = "MAX (%d/%d)" % [GameState.robot_count, GameState.MAX_ROBOTS]
		# Reste cliquable afin d'afficher un refus explicite si le joueur tente un 5e robot
		robot_btn.disabled = false
	else:
		var robot_cost: int = GameState.get_next_robot_cost()
		(c_robot["title"] as Label).text = "Robot mineur IA (%d / %d)" % [
			GameState.robot_count,
			GameState.MAX_ROBOTS,
		]
		(c_robot["desc"] as Label).text = "Mine en autonomie (%d items max), se téléporte au comptoir et vend automatiquement ses minerais." % RobotConfig.STORAGE_CAPACITY
		robot_btn.text = "Déployer ($%d)" % robot_cost
		robot_btn.disabled = GameState.money < robot_cost

	# 8. Foreuses verticales à poser (plafond strict 3 / 3)
	var c_drill: Dictionary = _upgrade_cards["vertical_drill"]
	var drill_btn: Button = c_drill["button"] as Button
	var owned_drills: int = GameState.get_total_drills_owned()
	if GameState.is_drills_maxed():
		(c_drill["title"] as Label).text = "Foreuse verticale (%d / %d — LIMITE MAX)" % [
			owned_drills,
			GameState.MAX_DRILLS,
		]
		(c_drill["desc"] as Label).text = "Posées : %d | Stock : %d. Plafond strict de %d foreuses atteint. Appuyez sur [B] puis [1] pour poser." % [
			GameState.drills_placed,
			GameState.drill_inventory,
			GameState.MAX_DRILLS,
		]
		drill_btn.text = "MAX (%d/%d)" % [owned_drills, GameState.MAX_DRILLS]
		drill_btn.disabled = false
	else:
		var drill_cost: int = GameState.get_next_drill_cost()
		(c_drill["title"] as Label).text = "Foreuse verticale à poser (%d / %d)" % [
			owned_drills,
			GameState.MAX_DRILLS,
		]
		(c_drill["desc"] as Label).text = "Extrait automatiquement des minerais en profondeur et les envoie sur vos tapis roulants. Posées : %d | Stock : %d." % [
			GameState.drills_placed,
			GameState.drill_inventory,
		]
		drill_btn.text = "Acheter ($%d)" % drill_cost
		drill_btn.disabled = GameState.money < drill_cost

	# 9. Pack de tapis roulants modulaires (pose manuelle avec snap)
	var c_conv: Dictionary = _upgrade_cards["conveyor_pack"]
	var conv_btn: Button = c_conv["button"] as Button
	var pack_size: int = int(GameState.AUTOMATION_CONFIG.call("get_val", "CONVEYOR_PACK_SIZE"))
	var pack_cost: int = int(GameState.AUTOMATION_CONFIG.call("get_val", "CONVEYOR_PACK_COST"))
	(c_conv["title"] as Label).text = "Tapis roulants modulaires — Pack x%d (Stock : %d | Posés : %d)" % [
		pack_size,
		GameState.conveyor_inventory,
		GameState.conveyors_placed,
	]
	(c_conv["desc"] as Label).text = "À poser à la main [B] : Droit [2], Virages 90° [3/4], Pentes [5/6]. Reliez vos foreuses à la trémie du comptoir."
	if GameState.is_conveyors_maxed():
		conv_btn.text = "MAX"
		conv_btn.disabled = true
	else:
		conv_btn.text = "Acheter x%d ($%d)" % [pack_size, pack_cost]
		conv_btn.disabled = GameState.money < pack_cost


func _set_card_button(btn: Button, cost: int, is_maxed: bool) -> void:
	if is_maxed:
		btn.text = "MAX ✓"
		btn.disabled = true
	else:
		btn.text = "Acheter ($%d)" % cost
		btn.disabled = GameState.money < cost


func _on_sell_all_pressed() -> void:
	var earned: int = GameState.sell_all_backpack()
	if earned > 0:
		sale_completed.emit(earned)
		_emit_shop_feedback("Livraison expédiée par la trémie : +$%d !" % earned, false)
		refresh()


func _on_buy_tool_tier() -> void:
	if GameState.buy_next_tool_tier():
		_emit_shop_feedback("Nouvel outil débloqué : %s !" % GameState.get_tool_name(), false)
		refresh()


func _on_buy_dig_power() -> void:
	if GameState.buy_dig_power_upgrade():
		_emit_shop_feedback("Minage amélioré (Niv. %d) !" % GameState.dig_power_level, false)
		refresh()


func _on_buy_backpack() -> void:
	if GameState.buy_backpack_upgrade():
		_emit_shop_feedback("Sac à dos agrandi (%d poids) !" % GameState.get_backpack_capacity(), false)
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
