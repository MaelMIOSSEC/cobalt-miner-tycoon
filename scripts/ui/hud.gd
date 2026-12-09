class_name HUD
extends CanvasLayer

## HUD minimaliste sans cadres opaques (style industriel épuré) :
## - Textes flottants à fort contour noir (outline_size = 2) et ombre portée marquée
## - Haut-gauche : profondeur + strate + outil compact
## - Haut-droite : argent en grand or/ambre (#F5A623) avec icône de pièce + FPS discret
## - Bas-gauche : jauges fines Jetpack (cyan) et Sac (or) sans panneau de fond
## - Bas-centre : badges Keycaps sombres arrondis [F] [L] [G] [E] [R]
## - Bas-droite : automatisation Drones + Réserve en texte flottant ombré

signal resume_requested
signal recall_requested
signal stats_requested
signal settings_requested
signal how_to_play_requested
signal main_menu_requested

const GOLD_AMBER: Color = Color(0.961, 0.651, 0.137, 1.0) # #F5A623
const OUTLINE_DARK: Color = Color(0.02, 0.02, 0.025, 0.96)
const SHADOW_BLACK: Color = Color(0.0, 0.0, 0.0, 0.88)

@onready var layer_dot: ColorRect = $Root/TopLeftHUD/DepthRow/DotFrame/LayerDot
@onready var depth_label: Label = $Root/TopLeftHUD/DepthRow/DepthLabel
@onready var depth_sep: Label = $Root/TopLeftHUD/DepthRow/Separator
@onready var layer_label: Label = $Root/TopLeftHUD/DepthRow/LayerLabel
@onready var tool_label: Label = $Root/TopLeftHUD/ToolLabel

@onready var money_label: Label = $Root/TopRightHUD/MoneyRow/MoneyLabel
@onready var fps_label: Label = $Root/TopRightHUD/FPSLabel

@onready var jetpack_tag: Label = $Root/BottomLeftHUD/JetpackBlock/HeaderRow/JetpackTag
@onready var recharge_label: Label = $Root/BottomLeftHUD/JetpackBlock/HeaderRow/RechargeLabel
@onready var fuel_label: Label = $Root/BottomLeftHUD/JetpackBlock/HeaderRow/FuelLabel
@onready var fuel_bar: ProgressBar = $Root/BottomLeftHUD/JetpackBlock/FuelBar

@onready var bag_tag: Label = $Root/BottomLeftHUD/BagBlock/HeaderRow/BagTag
@onready var bag_value_label: Label = $Root/BottomLeftHUD/BagBlock/HeaderRow/BagValueLabel
@onready var bag_label: Label = $Root/BottomLeftHUD/BagBlock/HeaderRow/BagLabel
@onready var bag_bar: ProgressBar = $Root/BottomLeftHUD/BagBlock/BagBar

@onready var keycap_torch: PanelContainer = $Root/KeycapsRow/TorchGroup/KeyBadge
@onready var keycap_lamp: PanelContainer = $Root/KeycapsRow/LampGroup/KeyBadge
@onready var keycap_dyn: PanelContainer = $Root/KeycapsRow/DynamiteGroup/KeyBadge
@onready var keycap_interact: PanelContainer = $Root/KeycapsRow/InteractGroup/KeyBadge
@onready var keycap_recall: PanelContainer = $Root/KeycapsRow/RecallGroup/KeyBadge

@onready var torch_label: Label = $Root/KeycapsRow/TorchGroup/TorchLabel
@onready var headlamp_label: Label = $Root/KeycapsRow/LampGroup/HeadlampLabel
@onready var dynamite_label: Label = $Root/KeycapsRow/DynamiteGroup/DynamiteLabel
@onready var interact_key_label: Label = $Root/KeycapsRow/InteractGroup/InteractLabel
@onready var recall_key_label: Label = $Root/KeycapsRow/RecallGroup/RecallKeyLabel

@onready var drone_label: Label = $Root/BottomRightHUD/DroneRow/DroneLabel
@onready var drone_reserve_label: Label = $Root/BottomRightHUD/DroneReserveLabel

@onready var feedback_panel: PanelContainer = $Root/FeedbackPanel
@onready var feedback_label: Label = $Root/FeedbackPanel/FeedbackLabel
@onready var prompt_panel: PanelContainer = $Root/PromptPanel
@onready var prompt_label: Label = $Root/PromptPanel/PromptLabel
@onready var recall_panel: PanelContainer = $Root/RecallPanel
@onready var recall_label: Label = $Root/RecallPanel/VBox/Label
@onready var recall_bar: ProgressBar = $Root/RecallPanel/VBox/RecallBar

@onready var pause_overlay: Control = $Root/PauseOverlay
@onready var pause_backdrop: ColorRect = $Root/PauseOverlay/Backdrop
@onready var pause_panel: PanelContainer = $Root/PauseOverlay/CenterContainer/PausePanel
@onready var pause_eyebrow: Label = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/Eyebrow
@onready var pause_title: Label = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/Title
@onready var resume_button: Button = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/ResumeButton
@onready var stats_button: Button = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/StatsButton
@onready var settings_button: Button = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/SettingsButton
@onready var how_to_play_button: Button = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/HowToPlayButton
@onready var recall_button: Button = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/RecallButton
@onready var main_menu_button: Button = $Root/PauseOverlay/CenterContainer/PausePanel/Margin/VBox/MainMenuButton

var _feedback_timer: float = 0.0
var _fuel_fill_style: StyleBoxFlat
var _bag_fill_style: StyleBoxFlat
var _recall_fill_style: StyleBoxFlat
var _keycap_style: StyleBoxFlat
var _keycap_active_style: StyleBoxFlat
var _feedback_info_style: StyleBoxFlat
var _feedback_warn_style: StyleBoxFlat
var _keycap_build: PanelContainer
var _build_key_label: Label
var _drill_label: Label
var _conveyor_label: Label
var _build_panel: PanelContainer
var _build_slots_label: Label
var _build_hint_label: Label
var _build_mode_active: bool = false
var _build_selected_piece: int = -1


func _ready() -> void:
	feedback_panel.visible = false
	prompt_panel.visible = false
	recall_panel.visible = false
	pause_overlay.visible = false
	recharge_label.visible = false

	_apply_minimal_hud_styles()
	_setup_automation_ui()

	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	stats_button.pressed.connect(func() -> void: stats_requested.emit())
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	how_to_play_button.pressed.connect(func() -> void: how_to_play_requested.emit())
	recall_button.pressed.connect(func() -> void: recall_requested.emit())
	main_menu_button.pressed.connect(func() -> void: main_menu_requested.emit())

	GameState.money_changed.connect(_on_money_changed)
	GameState.backpack_changed.connect(_on_backpack_changed)
	GameState.fuel_changed.connect(_on_fuel_changed)
	GameState.torches_changed.connect(_on_torches_changed)
	GameState.headlamp_changed.connect(_on_headlamp_changed)
	GameState.dynamite_changed.connect(_on_dynamite_changed)
	GameState.robots_changed.connect(_on_robots_changed)
	GameState.automation_changed.connect(_on_automation_changed)
	GameState.equipment_changed.connect(_refresh_equipment)
	GameSettings.settings_changed.connect(_sync_settings)

	_sync_settings()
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


func _style_floating_label(lbl: Label, color: Color, outline: int = 2) -> void:
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", outline)
	lbl.add_theme_color_override("font_shadow_color", SHADOW_BLACK)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


func _make_slim_bar_track() -> StyleBoxFlat:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.07, 0.09, 0.72)
	bg.border_color = Color(0.02, 0.02, 0.025, 0.92)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	bg.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	bg.shadow_size = 3
	bg.shadow_offset = Vector2(0.0, 1.0)
	return bg


func _apply_minimal_hud_styles() -> void:
	# Haut-gauche (flottant sans boîte)
	_style_floating_label(depth_label, Color(0.98, 0.98, 0.99, 1.0), 2)
	_style_floating_label(depth_sep, Color(0.75, 0.78, 0.82, 0.9), 2)
	_style_floating_label(layer_label, UIPalette.SUCCESS_SOFT, 2)
	_style_floating_label(tool_label, Color(0.84, 0.86, 0.90, 0.95), 2)

	# Haut-droite (argent grand or/ambre + FPS discret)
	_style_floating_label(money_label, GOLD_AMBER, 3)
	_style_floating_label(fps_label, Color(0.78, 0.81, 0.86, 0.85), 2)

	# Bas-gauche (jauges fines sans panneau de fond)
	_style_floating_label(jetpack_tag, UIPalette.COBALT_GLOW, 2)
	_style_floating_label(recharge_label, UIPalette.SUCCESS, 2)
	_style_floating_label(fuel_label, Color(0.95, 0.97, 1.0, 1.0), 2)

	_style_floating_label(bag_tag, GOLD_AMBER, 2)
	_style_floating_label(bag_value_label, Color(0.62, 0.95, 0.72, 1.0), 2)
	_style_floating_label(bag_label, Color(0.96, 0.96, 0.96, 1.0), 2)

	var slim_track: StyleBoxFlat = _make_slim_bar_track()
	_fuel_fill_style = UIStyle.make_bar_fill(UIPalette.COBALT_ELECTRIC, 3)
	fuel_bar.add_theme_stylebox_override("background", slim_track)
	fuel_bar.add_theme_stylebox_override("fill", _fuel_fill_style)

	_bag_fill_style = UIStyle.make_bar_fill(GOLD_AMBER, 3)
	bag_bar.add_theme_stylebox_override("background", slim_track.duplicate() as StyleBoxFlat)
	bag_bar.add_theme_stylebox_override("fill", _bag_fill_style)

	# Bas-centre (badges Keycaps sombres arrondis)
	_keycap_style = StyleBoxFlat.new()
	_keycap_style.bg_color = Color(0.10, 0.11, 0.13, 0.86)
	_keycap_style.border_color = Color(0.32, 0.35, 0.40, 0.92)
	_keycap_style.set_border_width_all(1)
	_keycap_style.border_width_bottom = 2
	_keycap_style.set_corner_radius_all(5)
	_keycap_style.content_margin_left = 7
	_keycap_style.content_margin_right = 7
	_keycap_style.content_margin_top = 2
	_keycap_style.content_margin_bottom = 2
	_keycap_style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	_keycap_style.shadow_size = 3
	_keycap_style.shadow_offset = Vector2(0.0, 1.0)

	_keycap_active_style = _keycap_style.duplicate() as StyleBoxFlat
	_keycap_active_style.bg_color = Color(0.24, 0.18, 0.08, 0.94)
	_keycap_active_style.border_color = GOLD_AMBER

	for badge: PanelContainer in [keycap_torch, keycap_lamp, keycap_dyn, keycap_interact, keycap_recall]:
		badge.add_theme_stylebox_override("panel", _keycap_style)
		var key_lbl: Label = badge.get_node("Key") as Label
		key_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))

	_style_floating_label(torch_label, Color(0.95, 0.93, 0.88, 1.0), 2)
	_style_floating_label(headlamp_label, Color(0.75, 0.78, 0.84, 0.9), 2)
	_style_floating_label(dynamite_label, Color(0.82, 0.84, 0.88, 0.95), 2)
	_style_floating_label(interact_key_label, Color(0.88, 0.90, 0.94, 0.95), 2)
	_style_floating_label(recall_key_label, Color(0.88, 0.90, 0.94, 0.95), 2)

	# Bas-droite (automatisation flottante sans cadre)
	_style_floating_label(drone_label, Color(0.92, 0.96, 1.0, 1.0), 2)
	_style_floating_label(drone_reserve_label, Color(0.78, 0.86, 0.82, 0.95), 2)

	# Toasts / Prompts / Rappel
	_recall_fill_style = UIStyle.make_bar_fill(UIPalette.URGENT, 4)
	recall_bar.add_theme_stylebox_override("background", _make_slim_bar_track())
	recall_bar.add_theme_stylebox_override("fill", _recall_fill_style)
	recall_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.14, 0.09, 0.08, 0.88), UIPalette.URGENT, 14, 8)
	)
	_style_floating_label(recall_label, UIPalette.URGENT_SOFT, 2)

	prompt_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.10, 0.11, 0.13, 0.86), GOLD_AMBER, 16, 7)
	)
	_style_floating_label(prompt_label, Color(1.0, 0.98, 0.94, 1.0), 2)

	_feedback_info_style = UIStyle.make_pill_box(Color(0.09, 0.11, 0.14, 0.86), UIPalette.COBALT_ELECTRIC, 16, 7)
	_feedback_warn_style = UIStyle.make_pill_box(Color(0.18, 0.09, 0.08, 0.90), UIPalette.URGENT, 16, 7)
	feedback_panel.add_theme_stylebox_override("panel", _feedback_info_style)
	_style_floating_label(feedback_label, UIPalette.COBALT_GLOW, 2)

	# Menu Pause (modale industrielle propre)
	var pause_box: StyleBoxFlat = UIStyle.make_box(
		Color(0.118, 0.125, 0.141, 0.96),
		GOLD_AMBER,
		2,
		UIPalette.RADIUS_MD,
		18,
		0,
		0
	)
	pause_panel.add_theme_stylebox_override("panel", pause_box)
	pause_eyebrow.add_theme_color_override("font_color", GOLD_AMBER)
	pause_title.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

	UIStyle.apply_button_variant(resume_button, "primary")
	UIStyle.apply_button_variant(stats_button, "secondary")
	UIStyle.apply_button_variant(settings_button, "secondary")
	UIStyle.apply_button_variant(how_to_play_button, "secondary")
	UIStyle.apply_button_variant(recall_button, "danger")
	UIStyle.apply_button_variant(main_menu_button, "secondary")


func _sync_settings() -> void:
	fps_label.visible = GameSettings.show_fps


func _process(delta: float) -> void:
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			feedback_panel.visible = false


func update_depth(player_y: float, surface_y: float, layer_id: int) -> void:
	var depth: float = maxf(0.0, surface_y - player_y)
	depth_label.text = "%.1f m" % depth
	layer_label.text = StrataData.get_layer_display_name(layer_id)
	var col: Color
	match layer_id:
		StrataData.LayerId.GRASS:
			col = Color(0.38, 0.92, 0.52, 1.0)
		StrataData.LayerId.DIRT:
			col = Color(0.94, 0.72, 0.44, 1.0)
		StrataData.LayerId.LIMESTONE:
			col = Color(0.92, 0.92, 0.90, 1.0)
		StrataData.LayerId.DEEP_GRANITE:
			col = Color(0.76, 0.82, 0.94, 1.0)
		StrataData.LayerId.COBALT_BASALT:
			col = UIPalette.COBALT_GLOW
		_:
			col = UIPalette.URGENT
	layer_dot.color = col
	layer_label.add_theme_color_override("font_color", col)


func set_recharging(active: bool) -> void:
	recharge_label.visible = active
	if active:
		_fuel_fill_style.bg_color = UIPalette.SUCCESS
		_fuel_fill_style.border_color = UIPalette.SUCCESS_SOFT
	else:
		_update_fuel_bar_color(GameState.fuel, GameState.get_max_fuel())


func set_recall_progress(ratio: float) -> void:
	var active: bool = ratio > 0.01
	recall_panel.visible = active
	recall_bar.value = ratio * 100.0
	keycap_recall.add_theme_stylebox_override("panel", _keycap_active_style if active else _keycap_style)
	recall_key_label.add_theme_color_override("font_color", UIPalette.URGENT_SOFT if active else Color(0.88, 0.90, 0.94, 0.95))


func show_feedback(message: String, is_warning: bool = false, duration: float = 2.4) -> void:
	feedback_label.text = message
	if is_warning:
		feedback_panel.add_theme_stylebox_override("panel", _feedback_warn_style)
		feedback_label.add_theme_color_override("font_color", UIPalette.URGENT_SOFT)
	else:
		feedback_panel.add_theme_stylebox_override("panel", _feedback_info_style)
		feedback_label.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	feedback_panel.visible = true
	feedback_panel.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(feedback_panel, "modulate:a", 1.0, 0.14)
	_feedback_timer = duration


func set_interact_prompt(text: String) -> void:
	var has_prompt: bool = not text.is_empty()
	prompt_label.text = text
	prompt_panel.visible = has_prompt
	keycap_interact.add_theme_stylebox_override("panel", _keycap_active_style if has_prompt else _keycap_style)
	interact_key_label.add_theme_color_override("font_color", GOLD_AMBER if has_prompt else Color(0.88, 0.90, 0.94, 0.95))


func set_pause_visible(show_pause: bool) -> void:
	if pause_overlay.visible == show_pause:
		return
	pause_overlay.visible = show_pause
	if show_pause:
		UIStyle.animate_modal_open(pause_panel, pause_backdrop)


func _on_money_changed(new_money: int) -> void:
	money_label.text = "$%d" % new_money


func _on_backpack_changed(used_weight: int, capacity: int, total_value: int) -> void:
	bag_bar.max_value = float(capacity)
	bag_bar.value = float(used_weight)
	bag_label.text = "%d / %d" % [used_weight, capacity]
	bag_value_label.text = "($%d)" % total_value if total_value > 0 else ""
	var ratio: float = float(used_weight) / maxf(1.0, float(capacity))
	if ratio >= 0.99:
		_bag_fill_style.bg_color = UIPalette.URGENT
		_bag_fill_style.border_color = UIPalette.URGENT_SOFT
		bag_label.add_theme_color_override("font_color", UIPalette.URGENT_SOFT)
	elif ratio >= 0.75:
		_bag_fill_style.bg_color = UIPalette.WARNING
		_bag_fill_style.border_color = UIPalette.AMBER_SOFT
		bag_label.add_theme_color_override("font_color", GOLD_AMBER)
	else:
		_bag_fill_style.bg_color = GOLD_AMBER
		_bag_fill_style.border_color = UIPalette.AMBER_SOFT
		bag_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))


func _on_fuel_changed(current: float, maximum: float) -> void:
	fuel_bar.max_value = maximum
	fuel_bar.value = current
	fuel_label.text = "%d / %d" % [int(round(current)), int(round(maximum))]
	if not recharge_label.visible:
		_update_fuel_bar_color(current, maximum)


func _update_fuel_bar_color(current: float, maximum: float) -> void:
	var ratio: float = current / maxf(1.0, maximum)
	if ratio < 0.22:
		_fuel_fill_style.bg_color = UIPalette.URGENT
		_fuel_fill_style.border_color = UIPalette.URGENT_SOFT
	elif ratio < 0.50:
		_fuel_fill_style.bg_color = UIPalette.WARNING
		_fuel_fill_style.border_color = UIPalette.AMBER_SOFT
	else:
		_fuel_fill_style.bg_color = UIPalette.COBALT_ELECTRIC
		_fuel_fill_style.border_color = UIPalette.COBALT_GLOW


func _on_torches_changed(current: int, maximum: int) -> void:
	torch_label.text = "Torche %d/%d" % [current, maximum]
	var col: Color = UIPalette.URGENT_SOFT if current == 0 else Color(0.96, 0.93, 0.88, 1.0)
	torch_label.add_theme_color_override("font_color", col)


func _on_headlamp_changed(unlocked: bool, enabled: bool, _level: int) -> void:
	if not unlocked:
		headlamp_label.text = "Lampe"
		headlamp_label.add_theme_color_override("font_color", Color(0.60, 0.63, 0.68, 0.72))
		keycap_lamp.add_theme_stylebox_override("panel", _keycap_style)
	elif enabled:
		headlamp_label.text = "Lampe ON"
		headlamp_label.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
		keycap_lamp.add_theme_stylebox_override("panel", _keycap_active_style)
	else:
		headlamp_label.text = "Lampe"
		headlamp_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95, 0.96))
		keycap_lamp.add_theme_stylebox_override("panel", _keycap_style)


func _on_dynamite_changed(count: int) -> void:
	dynamite_label.text = "Dynamite %d" % count
	var col: Color = Color(0.70, 0.72, 0.76, 0.82) if count == 0 else UIPalette.URGENT_SOFT
	dynamite_label.add_theme_color_override("font_color", col)


func _on_robots_changed(active_count: int, max_count: int, total_earnings: int) -> void:
	drone_label.text = "Robots IA : %d / %d" % [active_count, max_count]
	var label_col: Color = GOLD_AMBER if active_count >= max_count else Color(0.92, 0.96, 1.0, 1.0)
	drone_label.add_theme_color_override("font_color", label_col)
	drone_reserve_label.text = "Ventes Robots : $%d" % total_earnings
	var earn_col: Color = UIPalette.SUCCESS_SOFT if total_earnings > 0 else Color(0.80, 0.84, 0.88, 0.90)
	drone_reserve_label.add_theme_color_override("font_color", earn_col)


func set_build_mode_status(active: bool, selected_piece: int) -> void:
	_build_mode_active = active
	_build_selected_piece = selected_piece
	if is_instance_valid(_build_panel):
		_build_panel.visible = active
	if is_instance_valid(_keycap_build):
		_keycap_build.add_theme_stylebox_override("panel", _keycap_active_style if active else _keycap_style)
	if is_instance_valid(_build_key_label):
		_build_key_label.add_theme_color_override("font_color", GOLD_AMBER if active else Color(0.88, 0.90, 0.94, 0.95))
	_refresh_build_bar()


func _setup_automation_ui() -> void:
	# Ajout des compteurs Foreuses (max 3) et Tapis dans le HUD minimaliste bas-droite
	var br_vbox: VBoxContainer = $Root/BottomRightHUD
	_drill_label = Label.new()
	_drill_label.name = "DrillLabel"
	_drill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_drill_label.add_theme_font_size_override("font_size", 13)
	_style_floating_label(_drill_label, GOLD_AMBER, 2)
	br_vbox.add_child(_drill_label)

	_conveyor_label = Label.new()
	_conveyor_label.name = "ConveyorLabel"
	_conveyor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_conveyor_label.add_theme_font_size_override("font_size", 12)
	_style_floating_label(_conveyor_label, UIPalette.COBALT_GLOW, 2)
	br_vbox.add_child(_conveyor_label)

	# Ajout des badges Keycaps [B] Construire et [V] Vue dans la barre KeycapsRow existante
	var keycaps_row: HBoxContainer = $Root/KeycapsRow
	var build_pair: Dictionary = _create_keycap_group(keycaps_row, "B", "Construire")
	_keycap_build = build_pair["badge"] as PanelContainer
	_build_key_label = build_pair["label"] as Label
	_create_keycap_group(keycaps_row, "V", "Vue 3P")

	# Barre compacte de Construction harmonisée à la charte industrielle (affichée uniquement en mode [B])
	var root_ctrl: Control = $Root
	_build_panel = PanelContainer.new()
	_build_panel.name = "BuildBarPanel"
	_build_panel.visible = false
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_panel.offset_left = -400.0
	_build_panel.offset_right = 400.0
	_build_panel.offset_top = -148.0
	_build_panel.offset_bottom = -94.0
	_build_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.09, 0.11, 0.14, 0.92), UIPalette.COBALT_ELECTRIC, 16, 8)
	)
	root_ctrl.add_child(_build_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	_build_panel.add_child(vbox)

	_build_slots_label = Label.new()
	_build_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_slots_label.add_theme_font_size_override("font_size", 13)
	_style_floating_label(_build_slots_label, UIPalette.COBALT_GLOW, 2)
	vbox.add_child(_build_slots_label)

	_build_hint_label = Label.new()
	_build_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_hint_label.add_theme_font_size_override("font_size", 11)
	_style_floating_label(_build_hint_label, Color(0.86, 0.90, 0.94, 0.95), 2)
	_build_hint_label.text = "[Clic G] Poser (Snap auto)  •  [T / Molette] Tourner 90°  •  [X / Clic D] Démonter  •  [B] Quitter"
	vbox.add_child(_build_hint_label)


func _create_keycap_group(parent: HBoxContainer, key_text: String, caption: String) -> Dictionary:
	var group: HBoxContainer = HBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override("separation", 6)
	parent.add_child(group)

	var badge: PanelContainer = PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", _keycap_style)
	group.add_child(badge)

	var k_lbl: Label = Label.new()
	k_lbl.text = key_text
	k_lbl.add_theme_font_size_override("font_size", 12)
	k_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))
	badge.add_child(k_lbl)

	var cap_lbl: Label = Label.new()
	cap_lbl.text = caption
	cap_lbl.add_theme_font_size_override("font_size", 12)
	_style_floating_label(cap_lbl, Color(0.88, 0.90, 0.94, 0.95), 2)
	group.add_child(cap_lbl)

	return {
		"badge": badge,
		"label": cap_lbl,
	}


func _on_automation_changed(
	drills_placed: int,
	drills_stock: int,
	max_drills: int,
	conveyors_placed: int,
	conveyors_stock: int,
	total_earnings: int
) -> void:
	if is_instance_valid(_drill_label):
		_drill_label.text = "Foreuses : %d / %d (Stock %d)" % [drills_placed, max_drills, drills_stock]
		var col: Color = UIPalette.URGENT_SOFT if drills_placed >= max_drills else GOLD_AMBER
		_drill_label.add_theme_color_override("font_color", col)
	if is_instance_valid(_conveyor_label):
		_conveyor_label.text = "Tapis : %d posés (Stock %d) • $%d" % [conveyors_placed, conveyors_stock, total_earnings]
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
	tool_label.text = "%s • Palier %d • Niv. %d" % [
		GameState.get_tool_name(),
		GameState.tool_tier,
		GameState.dig_power_level,
	]
	_on_fuel_changed(GameState.fuel, GameState.get_max_fuel())
	_on_torches_changed(GameState.torches, GameState.get_max_torches())
