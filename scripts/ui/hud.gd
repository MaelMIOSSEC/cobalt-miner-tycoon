class_name HUD
extends CanvasLayer

## Interface tête haute complète : profondeur/strate, outil, argent ($),
## sac à dos limité, jauge jetpack, torches, lampe frontale, prompts et pause.

signal resume_requested
signal recall_requested

@onready var depth_label: Label = $Root/TopLeftPanel/VBox/DepthLabel
@onready var layer_label: Label = $Root/TopLeftPanel/VBox/LayerLabel
@onready var tool_label: Label = $Root/TopLeftPanel/VBox/ToolLabel

@onready var money_label: Label = $Root/TopRightPanel/VBox/HeaderRow/MoneyLabel
@onready var fps_label: Label = $Root/TopRightPanel/VBox/HeaderRow/FPSLabel
@onready var bag_label: Label = $Root/TopRightPanel/VBox/BagLabel
@onready var bag_bar: ProgressBar = $Root/TopRightPanel/VBox/BagBar

@onready var fuel_label: Label = $Root/BottomLeftPanel/VBox/FuelLabel
@onready var fuel_bar: ProgressBar = $Root/BottomLeftPanel/VBox/FuelBar
@onready var recharge_label: Label = $Root/BottomLeftPanel/VBox/RechargeLabel
@onready var torch_label: Label = $Root/BottomLeftPanel/VBox/TorchLabel
@onready var headlamp_label: Label = $Root/BottomLeftPanel/VBox/HeadlampLabel

@onready var dynamite_label: Label = $Root/BottomRightPanel/VBox/DynamiteLabel
@onready var drone_label: Label = $Root/BottomRightPanel/VBox/DroneLabel
@onready var drone_reserve_label: Label = $Root/BottomRightPanel/VBox/DroneReserveLabel

@onready var feedback_label: Label = $Root/FeedbackLabel
@onready var prompt_label: Label = $Root/PromptLabel
@onready var recall_panel: PanelContainer = $Root/RecallPanel
@onready var recall_bar: ProgressBar = $Root/RecallPanel/VBox/RecallBar
@onready var pause_panel: PanelContainer = $Root/PausePanel
@onready var resume_button: Button = $Root/PausePanel/VBox/Buttons/ResumeButton
@onready var recall_button: Button = $Root/PausePanel/VBox/Buttons/RecallButton

var _feedback_timer: float = 0.0
var _fuel_fill_style: StyleBoxFlat
var _bag_fill_style: StyleBoxFlat
var _drill_label: Label
var _conveyor_label: Label
var _build_panel: PanelContainer
var _build_slots_label: Label
var _build_hint_label: Label
var _build_mode_active: bool = false
var _build_selected_piece: int = -1


func _ready() -> void:
	feedback_label.visible = false
	prompt_label.visible = false
	recall_panel.visible = false
	pause_panel.visible = false
	recharge_label.visible = false

	_setup_progress_styles()
	_setup_automation_ui()

	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	recall_button.pressed.connect(func() -> void: recall_requested.emit())

	GameState.money_changed.connect(_on_money_changed)
	GameState.backpack_changed.connect(_on_backpack_changed)
	GameState.fuel_changed.connect(_on_fuel_changed)
	GameState.torches_changed.connect(_on_torches_changed)
	GameState.headlamp_changed.connect(_on_headlamp_changed)
	GameState.dynamite_changed.connect(_on_dynamite_changed)
	GameState.robots_changed.connect(_on_robots_changed)
	GameState.automation_changed.connect(_on_automation_changed)
	GameState.equipment_changed.connect(_refresh_equipment)

	_on_money_changed(GameState.money)
	_on_backpack_changed(
		GameState.get_backpack_used_weight(),
		GameState.get_backpack_capacity(),
		GameState.get_backpack_total_value()
	)
	_on_fuel_changed(GameState.fuel, GameState.get_max_fuel())
	_on_torches_changed(GameState.torches, GameState.get_max_torches())
	_on_headlamp_changed(GameState.is_headlamp_unlocked(), GameState.headlamp_enabled, GameState.lighting_level)
	_on_dynamite_changed(GameState.dynamite_count)
	_on_robots_changed(GameState.robot_count, GameState.MAX_ROBOTS, GameState.robot_total_earnings)
	_on_automation_changed(
		GameState.drills_placed,
		GameState.drill_inventory,
		GameState.MAX_DRILLS,
		GameState.conveyors_placed,
		GameState.conveyor_inventory,
		GameState.automation_total_earnings
	)
	_refresh_equipment()


func _setup_progress_styles() -> void:
	_fuel_fill_style = StyleBoxFlat.new()
	_fuel_fill_style.bg_color = Color(0.18, 0.78, 0.96)
	_fuel_fill_style.set_corner_radius_all(4)
	fuel_bar.add_theme_stylebox_override("fill", _fuel_fill_style)

	_bag_fill_style = StyleBoxFlat.new()
	_bag_fill_style.bg_color = Color(0.95, 0.78, 0.25)
	_bag_fill_style.set_corner_radius_all(4)
	bag_bar.add_theme_stylebox_override("fill", _bag_fill_style)


func _process(delta: float) -> void:
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			feedback_label.visible = false


func update_depth(player_y: float, surface_y: float, layer_id: int) -> void:
	var depth: float = maxf(0.0, surface_y - player_y)
	depth_label.text = "Profondeur : %.1f m" % depth
	layer_label.text = "Couche : %s" % StrataData.get_layer_display_name(layer_id)
	match layer_id:
		StrataData.LayerId.GRASS:
			layer_label.modulate = Color(0.58, 0.95, 0.55)
		StrataData.LayerId.DIRT:
			layer_label.modulate = Color(0.92, 0.75, 0.55)
		StrataData.LayerId.LIMESTONE:
			layer_label.modulate = Color(0.85, 0.85, 0.82)
		StrataData.LayerId.DEEP_GRANITE:
			layer_label.modulate = Color(0.72, 0.76, 0.88)
		StrataData.LayerId.COBALT_BASALT:
			layer_label.modulate = Color(0.45, 0.76, 1.0)
		_:
			layer_label.modulate = Color(0.95, 0.45, 0.45)


func set_recharging(active: bool) -> void:
	recharge_label.visible = active
	if active:
		_fuel_fill_style.bg_color = Color(0.28, 0.95, 0.65)
	else:
		_update_fuel_bar_color(GameState.fuel, GameState.get_max_fuel())


func set_recall_progress(ratio: float) -> void:
	recall_panel.visible = ratio > 0.01
	recall_bar.value = ratio * 100.0


func show_feedback(message: String, is_warning: bool = false, duration: float = 2.2) -> void:
	feedback_label.text = message
	feedback_label.modulate = Color(1.0, 0.55, 0.25) if is_warning else Color(0.72, 0.96, 1.0)
	feedback_label.visible = true
	_feedback_timer = duration


func set_interact_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_label.visible = not text.is_empty()


func set_pause_visible(show_pause: bool) -> void:
	pause_panel.visible = show_pause


func _on_money_changed(new_money: int) -> void:
	money_label.text = "$%d" % new_money


func _on_backpack_changed(used_weight: int, capacity: int, total_value: int) -> void:
	bag_bar.max_value = float(capacity)
	bag_bar.value = float(used_weight)
	bag_label.text = "Sac : %d / %d  ($%d)" % [used_weight, capacity, total_value]
	var ratio: float = float(used_weight) / maxf(1.0, float(capacity))
	if ratio >= 0.99:
		_bag_fill_style.bg_color = Color(0.96, 0.30, 0.22)
		bag_label.modulate = Color(1.0, 0.55, 0.42)
	elif ratio >= 0.75:
		_bag_fill_style.bg_color = Color(0.98, 0.68, 0.22)
		bag_label.modulate = Color(1.0, 0.92, 0.65)
	else:
		_bag_fill_style.bg_color = Color(0.95, 0.80, 0.28)
		bag_label.modulate = Color(1.0, 1.0, 1.0)


func _on_fuel_changed(current: float, maximum: float) -> void:
	fuel_bar.max_value = maximum
	fuel_bar.value = current
	fuel_label.text = "Carburant Jetpack : %d / %d" % [int(round(current)), int(round(maximum))]
	if not recharge_label.visible:
		_update_fuel_bar_color(current, maximum)


func _update_fuel_bar_color(current: float, maximum: float) -> void:
	var ratio: float = current / maxf(1.0, maximum)
	if ratio < 0.22:
		_fuel_fill_style.bg_color = Color(0.98, 0.36, 0.22)
	elif ratio < 0.50:
		_fuel_fill_style.bg_color = Color(0.98, 0.74, 0.24)
	else:
		_fuel_fill_style.bg_color = Color(0.18, 0.78, 0.96)


func _on_torches_changed(current: int, maximum: int) -> void:
	torch_label.text = "Torches [F / Clic D] : %d / %d" % [current, maximum]
	torch_label.modulate = Color(1.0, 0.52, 0.35) if current == 0 else Color(1.0, 0.88, 0.65)


func _on_headlamp_changed(unlocked: bool, enabled: bool, level: int) -> void:
	if not unlocked:
		headlamp_label.text = "Lampe [L] : Verrouillée (Boutique)"
		headlamp_label.modulate = Color(0.68, 0.70, 0.75)
	elif enabled:
		headlamp_label.text = "Lampe [L] : ALLUMÉE (Niv. %d)" % level
		headlamp_label.modulate = Color(0.65, 0.96, 1.0)
	else:
		headlamp_label.text = "Lampe [L] : Éteinte (Niv. %d)" % level
		headlamp_label.modulate = Color(0.82, 0.86, 0.92)


func _on_dynamite_changed(count: int) -> void:
	dynamite_label.text = "Dynamite [G] : %d" % count
	dynamite_label.modulate = Color(0.68, 0.70, 0.74) if count == 0 else Color(1.0, 0.62, 0.40)


func _on_robots_changed(active_count: int, max_count: int, total_earnings: int) -> void:
	drone_label.text = "Robots IA : %d / %d" % [active_count, max_count]
	drone_label.modulate = Color(1.0, 0.85, 0.42) if active_count >= max_count else Color(0.55, 0.88, 1.0)
	drone_reserve_label.text = "Ventes Robots : $%d" % total_earnings


func set_build_mode_status(active: bool, selected_piece: int) -> void:
	_build_mode_active = active
	_build_selected_piece = selected_piece
	if is_instance_valid(_build_panel):
		_build_panel.visible = active
	_refresh_build_bar()


func _setup_automation_ui() -> void:
	var br_vbox: VBoxContainer = $Root/BottomRightPanel/VBox
	_drill_label = Label.new()
	_drill_label.name = "DrillLabel"
	_drill_label.add_theme_font_size_override("font_size", 13)
	_drill_label.modulate = Color(1.0, 0.86, 0.42)
	br_vbox.add_child(_drill_label)

	_conveyor_label = Label.new()
	_conveyor_label.name = "ConveyorLabel"
	_conveyor_label.add_theme_font_size_override("font_size", 13)
	_conveyor_label.modulate = Color(0.62, 0.90, 1.0)
	br_vbox.add_child(_conveyor_label)

	# Barre compacte de Construction en bas au centre (affichée uniquement en mode [B])
	var root_ctrl: Control = $Root
	_build_panel = PanelContainer.new()
	_build_panel.name = "BuildBarPanel"
	_build_panel.visible = false
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_panel.offset_left = -390.0
	_build_panel.offset_right = 390.0
	_build_panel.offset_top = -132.0
	_build_panel.offset_bottom = -78.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.11, 0.17, 0.92)
	style.border_color = Color(0.24, 0.72, 1.0, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	_build_panel.add_theme_stylebox_override("panel", style)
	root_ctrl.add_child(_build_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	_build_panel.add_child(vbox)

	_build_slots_label = Label.new()
	_build_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_slots_label.add_theme_font_size_override("font_size", 13)
	_build_slots_label.modulate = Color(0.75, 0.96, 1.0)
	vbox.add_child(_build_slots_label)

	_build_hint_label = Label.new()
	_build_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_hint_label.add_theme_font_size_override("font_size", 11)
	_build_hint_label.modulate = Color(0.84, 0.89, 0.94)
	_build_hint_label.text = "[Clic G] Poser (Snap auto) | [T / Molette] Tourner 90° | [X / Clic D] Démonter | [B] Quitter"
	vbox.add_child(_build_hint_label)


func _on_automation_changed(
	drills_placed: int,
	drills_stock: int,
	max_drills: int,
	conveyors_placed: int,
	conveyors_stock: int,
	total_earnings: int
) -> void:
	if is_instance_valid(_drill_label):
		_drill_label.text = "Foreuses [B] : %d / %d (Stock : %d)" % [drills_placed, max_drills, drills_stock]
		_drill_label.modulate = Color(1.0, 0.62, 0.32) if drills_placed >= max_drills else Color(1.0, 0.88, 0.42)
	if is_instance_valid(_conveyor_label):
		_conveyor_label.text = "Tapis : %d posés (Stock : %d) | $%d" % [conveyors_placed, conveyors_stock, total_earnings]
	_refresh_build_bar()


func _refresh_build_bar() -> void:
	if not _build_mode_active or not is_instance_valid(_build_slots_label):
		return
	var names: Array[String] = [
		"1:Foreuse(%d)" % GameState.drill_inventory,
		"2:Droit(%d)" % GameState.conveyor_inventory,
		"3:Virage D",
		"4:Virage G",
		"5:Pente +",
		"6:Pente -",
	]
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(names.size()):
		if i == _build_selected_piece:
			parts.append(">> [%s] <<" % names[i])
		else:
			parts.append("[%s]" % names[i])
	_build_slots_label.text = "  ".join(parts)


func _refresh_equipment() -> void:
	tool_label.text = "Outil : %s (Palier %d | Niv. %d)" % [
		GameState.get_tool_name(),
		GameState.tool_tier,
		GameState.dig_power_level,
	]
	_on_fuel_changed(GameState.fuel, GameState.get_max_fuel())
	_on_torches_changed(GameState.torches, GameState.get_max_torches())
