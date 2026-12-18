class_name HUD
extends CanvasLayer

## HUD minimaliste & fondu (Écran 2) + Menu Pause Moon Sweepers (Écran 5) :
## - Haut-gauche : Objectif Liberté (barre fine) + pilule Profondeur/Strate + statut Automatisation
## - Haut-centre : Pilule revenu passif (+ X € / sec)
## - Haut-droite : Gros chiffres dorés flottants + Pièce € + barre Palier + FPS
## - Bas-gauche : Jauges verticales Sac & Jetpack + Hotbar 5 outils avec losanges d'alliage
## - Bas-centre : Pilules keycaps compacts [F] [L] [G] [E] [R] [B] [V]
## - Bas-droite : Pilules menus [TAB] Établi & [B] Réseau + pastille bleue machines actives
## - Pause (Écran 5) : Panneau gauche incliné à bande de chantier + Carte récapitulative à droite.

signal resume_requested
signal recall_requested
signal shop_requested
signal stats_requested
signal settings_requested
signal how_to_play_requested
signal main_menu_requested
signal quit_requested

const OUTLINE_DARK: Color = Color(0.1176, 0.1255, 0.1412, 0.98)
const SHADOW_BLACK: Color = Color(0.0, 0.0, 0.0, 0.78)

# --- Top-Left ---
@onready var objective_pill: PanelContainer = $Root/TopLeftHUD/ObjectivePill
@onready var star_circle: PanelContainer = $Root/TopLeftHUD/ObjectivePill/HBox/StarCircle
@onready var objective_label: Label = $Root/TopLeftHUD/ObjectivePill/HBox/ObjBody/ObjectiveLabel
@onready var objective_bar: ProgressBar = $Root/TopLeftHUD/ObjectivePill/HBox/ObjBody/ObjectiveBar
@onready var depth_pill: PanelContainer = $Root/TopLeftHUD/DepthPill
@onready var layer_dot: ColorRect = $Root/TopLeftHUD/DepthPill/DepthRow/DotFrame/LayerDot
@onready var depth_label: Label = $Root/TopLeftHUD/DepthPill/DepthRow/DepthLabel
@onready var depth_sep: Label = $Root/TopLeftHUD/DepthPill/DepthRow/Separator
@onready var layer_label: Label = $Root/TopLeftHUD/DepthPill/DepthRow/LayerLabel
@onready var auto_status_pill: PanelContainer = $Root/TopLeftHUD/AutoStatusPill
@onready var auto_status_label: Label = $Root/TopLeftHUD/AutoStatusPill/Row/AutoStatusLabel

# --- Top-Center ---
@onready var income_pill: PanelContainer = $Root/TopCenterHUD/IncomePill
@onready var income_label: Label = $Root/TopCenterHUD/IncomePill/HBox/IncomeLabel

# --- Top-Right ---
@onready var money_label: Label = $Root/TopRightHUD/MoneyRow/MoneyLabel
@onready var tier_label: Label = $Root/TopRightHUD/TierRow/TierLabel
@onready var tier_bar: ProgressBar = $Root/TopRightHUD/TierRow/TierBar
@onready var fps_pill: PanelContainer = $Root/TopRightHUD/TierRow/FPSPill
@onready var fps_label: Label = $Root/TopRightHUD/TierRow/FPSPill/FPSLabel

# --- Bottom-Left ---
@onready var bag_tag_pill: PanelContainer = $Root/BottomBar/BottomLeftHUD/GaugesGroup/BagGauge/BagTagPill
@onready var bag_label: Label = $Root/BottomBar/BottomLeftHUD/GaugesGroup/BagGauge/BagTagPill/BagLabel
@onready var bag_track: PanelContainer = $Root/BottomBar/BottomLeftHUD/GaugesGroup/BagGauge/BagTrack
@onready var bag_bar: ProgressBar = $Root/BottomBar/BottomLeftHUD/GaugesGroup/BagGauge/BagTrack/BagBar
@onready var bag_caption: Label = $Root/BottomBar/BottomLeftHUD/GaugesGroup/BagGauge/BagCaption
@onready var recharge_label: Label = $Root/BottomBar/BottomLeftHUD/GaugesGroup/JetpackGauge/RechargeLabel
@onready var fuel_track: PanelContainer = $Root/BottomBar/BottomLeftHUD/GaugesGroup/JetpackGauge/FuelTrack
@onready var fuel_bar: ProgressBar = $Root/BottomBar/BottomLeftHUD/GaugesGroup/JetpackGauge/FuelTrack/FuelBar
@onready var fuel_label: Label = $Root/BottomBar/BottomLeftHUD/GaugesGroup/JetpackGauge/FuelLabel
@onready var tool_label: Label = $Root/BottomBar/BottomLeftHUD/HotbarWrap/ToolLabel
@onready var hotbar_row: HBoxContainer = $Root/BottomBar/BottomLeftHUD/HotbarWrap/HotbarRow

# --- Bottom-Center & Bottom-Right ---
@onready var keycaps_row: HBoxContainer = $Root/BottomBar/KeycapsRow
@onready var workbench_pill: PanelContainer = $Root/BottomBar/BottomRightHUD/WorkbenchPill
@onready var workbench_pill_row: HBoxContainer = $Root/BottomBar/BottomRightHUD/WorkbenchPill/Row
@onready var workbench_pill_label: Label = $Root/BottomBar/BottomRightHUD/WorkbenchPill/Row/Label
@onready var network_pill: PanelContainer = $Root/BottomBar/BottomRightHUD/NetworkPill
@onready var network_pill_row: HBoxContainer = $Root/BottomBar/BottomRightHUD/NetworkPill/Row
@onready var network_pill_label: Label = $Root/BottomBar/BottomRightHUD/NetworkPill/Row/Label
@onready var notif_badge: PanelContainer = $Root/BottomBar/BottomRightHUD/NetworkPill/Row/NotifBadge
@onready var notif_count_label: Label = $Root/BottomBar/BottomRightHUD/NetworkPill/Row/NotifBadge/CountLabel

# --- Transient Overlays ---
@onready var feedback_panel: PanelContainer = $Root/FeedbackPanel
@onready var feedback_label: Label = $Root/FeedbackPanel/FeedbackLabel
@onready var prompt_panel: PanelContainer = $Root/PromptPanel
@onready var prompt_label: Label = $Root/PromptPanel/PromptLabel
@onready var recall_panel: PanelContainer = $Root/RecallPanel
@onready var recall_label: Label = $Root/RecallPanel/VBox/Label
@onready var recall_bar: ProgressBar = $Root/RecallPanel/VBox/RecallBar

# --- Pause Menu (Écran 5) ---
@onready var pause_overlay: Control = $Root/PauseOverlay
@onready var pause_backdrop: ColorRect = $Root/PauseOverlay/Backdrop
@onready var pause_sidebar: Control = $Root/PauseOverlay/PauseSidebar
@onready var pause_slate_bg: ColorRect = $Root/PauseOverlay/PauseSidebar/SlateBg
@onready var pause_hazard_overlay: ColorRect = $Root/PauseOverlay/PauseSidebar/HazardOverlay
@onready var pause_tag_pill: PanelContainer = $Root/PauseOverlay/PauseSidebar/SidebarContent/HeaderMargin/HeaderVBox/PauseTagPill
@onready var pause_tag_label: Label = $Root/PauseOverlay/PauseSidebar/SidebarContent/HeaderMargin/HeaderVBox/PauseTagPill/Row/Label
@onready var pause_title: Label = $Root/PauseOverlay/PauseSidebar/SidebarContent/HeaderMargin/HeaderVBox/Title
@onready var pause_session_sub: Label = $Root/PauseOverlay/PauseSidebar/SidebarContent/HeaderMargin/HeaderVBox/SessionSub
@onready var pause_nav_list: VBoxContainer = $Root/PauseOverlay/PauseSidebar/SidebarContent/PauseNavList
@onready var pause_hints_row: HBoxContainer = $Root/PauseOverlay/PauseSidebar/SidebarContent/FooterMargin/FooterRow/HintsRow
@onready var pause_version_label: Label = $Root/PauseOverlay/PauseSidebar/SidebarContent/FooterMargin/FooterRow/VersionLabel
@onready var pause_status_card: PanelContainer = $Root/PauseOverlay/PauseRightZone/CenterContainer/PauseStatusCard

var _feedback_timer: float = 0.0
var _current_depth: float = 0.0
var _current_layer_name: String = "Surface"

var _fuel_fill_style: StyleBoxFlat
var _bag_fill_style: StyleBoxFlat
var _recall_fill_style: StyleBoxFlat
var _key_pill_style: StyleBoxFlat
var _key_pill_active_style: StyleBoxFlat
var _feedback_info_style: StyleBoxFlat
var _feedback_warn_style: StyleBoxFlat

var _hotbar_slots: Array[Dictionary] = []
var _key_pills: Dictionary = {} # key_id -> { "pill": PanelContainer, "label": Label }

var _build_panel: PanelContainer
var _build_slots_label: Label
var _build_hint_label: Label
var _build_mode_active: bool = false
var _build_selected_piece: int = -1

# Refuge / Safe Zone minimalist HUD indicator & floating 3D beacon label
var _refuge_wrap: CenterContainer
var _refuge_pill: PanelContainer
var _refuge_arrow_label: Label
var _refuge_text_label: Label
var _refuge_outside_style: StyleBoxFlat
var _refuge_safe_style: StyleBoxFlat
var _refuge_world_marker: Label
var _rest_buff_wrap: CenterContainer
var _rest_buff_pill: PanelContainer
var _rest_buff_label: Label
var _in_safe_zone: bool = false

# Pause sidebar & status card dynamic refs
var _pause_nav_items: Array[MenuNavItem] = []
var _pause_freedom_pct: Label
var _pause_freedom_amount: Label
var _pause_freedom_bar: ProgressBar
var _pause_kpi_earned: Label
var _pause_kpi_earned_sub: Label
var _pause_kpi_auto: Label
var _pause_kpi_auto_sub: Label
var _pause_kpi_bag: Label
var _pause_kpi_bag_sub: Label
var _pause_kpi_depth: Label
var _pause_kpi_depth_sub: Label
var _pause_session_time: Label

# Éléments flottants Combat, Vie & Cycle Jour/Nuit (Moon Sweepers — sans panneau opaque)
var _hp_label: Label
var _hp_bar: ProgressBar
var _hp_fill_style: StyleBoxFlat
var _time_dot: ColorRect
var _time_label: Label
var _combat_alert_label: Label
var _damage_flash_rect: ColorRect
var _current_alert_level: int = 0
var _current_alert_msg: String = ""
var _alert_pulse_time: float = 0.0


func _ready() -> void:
	feedback_panel.visible = false
	prompt_panel.visible = false
	recall_panel.visible = false
	pause_overlay.visible = false
	recharge_label.visible = false

	_apply_hud_styles()
	_build_hotbar_slots()
	_build_keycap_pills()
	_build_action_pill_keycaps()
	_setup_combat_and_cycle_hud()
	_setup_build_bar()
	_setup_refuge_indicator()
	_build_pause_menu()

	pause_sidebar.resized.connect(_sync_pause_shader_size)
	_sync_pause_shader_size()

	GameState.money_changed.connect(_on_money_changed)
	GameState.backpack_changed.connect(_on_backpack_changed)
	GameState.fuel_changed.connect(_on_fuel_changed)
	GameState.torches_changed.connect(_on_torches_changed)
	GameState.headlamp_changed.connect(_on_headlamp_changed)
	GameState.dynamite_changed.connect(_on_dynamite_changed)
	GameState.robots_changed.connect(_on_robots_changed)
	GameState.automation_changed.connect(_on_automation_changed)
	GameState.warmth_buff_changed.connect(_on_warmth_buff_changed)
	GameState.equipment_changed.connect(_refresh_equipment)
	GameSettings.settings_changed.connect(_sync_settings)
	EventBus.player_health_changed.connect(_on_player_health_changed)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.weapon_state_changed.connect(_on_weapon_state_changed)
	EventBus.time_of_day_updated.connect(_on_time_of_day_updated)
	EventBus.guard_alert_changed.connect(_on_guard_alert_changed)
	EventBus.combat_feedback.connect(_on_combat_feedback)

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
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


func _apply_hud_styles() -> void:
	# Haut-gauche : Objectif Liberté + Profondeur + Statut Auto
	objective_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(0.9608, 0.6196, 0.0431, 0.38), 11, 7, 11)
	)
	var circle_box: StyleBoxFlat = StyleBoxFlat.new()
	circle_box.bg_color = Color(0.9843, 0.7490, 0.1412, 0.14)
	circle_box.border_color = UIPalette.GOLD
	circle_box.set_border_width_all(2)
	circle_box.set_corner_radius_all(999)
	star_circle.add_theme_stylebox_override("panel", circle_box)
	objective_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

	var obj_bg: StyleBoxFlat = StyleBoxFlat.new()
	obj_bg.bg_color = Color(1.0, 1.0, 1.0, 0.16)
	obj_bg.set_corner_radius_all(999)
	objective_bar.add_theme_stylebox_override("background", obj_bg)
	objective_bar.add_theme_stylebox_override("fill", UIStyle.make_bar_fill(UIPalette.GOLD, 999))

	depth_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(0.9608, 0.5098, 0.1255, 0.42), 10, 5, 999)
	)
	depth_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	depth_sep.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	layer_label.add_theme_color_override("font_color", UIPalette.SUCCESS_SOFT)

	auto_status_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(0.2196, 0.7412, 0.9725, 0.42), 10, 5, 999)
	)
	auto_status_label.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)

	# Haut-centre : Pilule revenu/sec
	income_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(0.1333, 0.7725, 0.3686, 0.42), 14, 6, 999)
	)
	income_label.add_theme_color_override("font_color", UIPalette.SUCCESS)

	# Haut-droite : Gros chiffres dorés flottants (sans cadre opaque)
	money_label.add_theme_color_override("font_color", UIPalette.GOLD)
	money_label.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	money_label.add_theme_constant_override("outline_size", 5)
	money_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	money_label.add_theme_constant_override("shadow_offset_x", 0)
	money_label.add_theme_constant_override("shadow_offset_y", 3)

	_style_floating_label(tier_label, Color(1.0, 1.0, 1.0, 1.0), 3)
	var tier_bg: StyleBoxFlat = StyleBoxFlat.new()
	tier_bg.bg_color = Color(0.078, 0.086, 0.102, 0.78)
	tier_bg.border_color = Color(1.0, 1.0, 1.0, 0.22)
	tier_bg.set_border_width_all(1)
	tier_bg.set_corner_radius_all(999)
	tier_bar.add_theme_stylebox_override("background", tier_bg)
	tier_bar.add_theme_stylebox_override("fill", UIStyle.make_bar_fill(UIPalette.GOLD, 999))

	var fps_box: StyleBoxFlat = StyleBoxFlat.new()
	fps_box.bg_color = Color(0.078, 0.094, 0.110, 0.74)
	fps_box.set_corner_radius_all(5)
	fps_box.content_margin_left = 6
	fps_box.content_margin_right = 6
	fps_box.content_margin_top = 2
	fps_box.content_margin_bottom = 2
	fps_pill.add_theme_stylebox_override("panel", fps_box)
	fps_label.add_theme_color_override("font_color", Color(0.6549, 0.9529, 0.8157, 1.0))

	# Bas-gauche : Jauges verticales Sac & Jetpack
	var bag_tag_box: StyleBoxFlat = StyleBoxFlat.new()
	bag_tag_box.bg_color = UIPalette.AMBER
	bag_tag_box.set_corner_radius_all(5)
	bag_tag_box.content_margin_left = 6
	bag_tag_box.content_margin_right = 6
	bag_tag_box.content_margin_top = 2
	bag_tag_box.content_margin_bottom = 2
	bag_tag_pill.add_theme_stylebox_override("panel", bag_tag_box)
	bag_label.add_theme_color_override("font_color", UIPalette.TEXT_ON_ACCENT)
	bag_label.add_theme_constant_override("shadow_offset_y", 0)

	var bag_track_box: StyleBoxFlat = UIStyle.make_box(
		UIPalette.HUD_PILL_BG,
		Color(1.0, 1.0, 1.0, 0.22),
		1,
		9,
		6,
		3,
		3
	)
	bag_track.add_theme_stylebox_override("panel", bag_track_box)
	var empty_bar_bg: StyleBoxFlat = StyleBoxFlat.new()
	empty_bar_bg.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_bag_fill_style = UIStyle.make_bar_fill(UIPalette.AMBER, 5)
	bag_bar.add_theme_stylebox_override("background", empty_bar_bg)
	bag_bar.add_theme_stylebox_override("fill", _bag_fill_style)
	_style_floating_label(bag_caption, UIPalette.TEXT_PRIMARY, 2)

	var fuel_track_box: StyleBoxFlat = UIStyle.make_box(
		UIPalette.HUD_PILL_BG,
		Color(0.2196, 0.7412, 0.9725, 0.42),
		1,
		999,
		6,
		2,
		2
	)
	fuel_track.add_theme_stylebox_override("panel", fuel_track_box)
	_fuel_fill_style = UIStyle.make_bar_fill(UIPalette.COBALT_ELECTRIC, 999)
	fuel_bar.add_theme_stylebox_override("background", empty_bar_bg.duplicate() as StyleBoxFlat)
	fuel_bar.add_theme_stylebox_override("fill", _fuel_fill_style)
	_style_floating_label(fuel_label, UIPalette.COBALT_GLOW, 2)
	_style_floating_label(recharge_label, UIPalette.SUCCESS_SOFT, 2)
	_style_floating_label(tool_label, UIPalette.GOLD, 2)

	# Bas-centre : Pilules keycaps compacts
	_key_pill_style = UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(1.0, 1.0, 1.0, 0.14), 7, 3, 999)
	_key_pill_active_style = UIStyle.make_pill_box(Color(0.20, 0.15, 0.07, 0.92), UIPalette.GOLD, 7, 3, 999)

	# Bas-droite : Pilules d'action
	workbench_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(1.0, 1.0, 1.0, 0.20), 10, 5, 999)
	)
	network_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, Color(0.2196, 0.7412, 0.9725, 0.55), 10, 5, 999)
	)
	workbench_pill_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	network_pill_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))

	var notif_box: StyleBoxFlat = StyleBoxFlat.new()
	notif_box.bg_color = UIPalette.COBALT_DEEP
	notif_box.border_color = Color(0.878, 0.949, 0.996, 1.0)
	notif_box.set_border_width_all(1)
	notif_box.set_corner_radius_all(999)
	notif_badge.add_theme_stylebox_override("panel", notif_box)
	notif_count_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))

	# Toasts / Prompts / Rappel
	_recall_fill_style = UIStyle.make_bar_fill(UIPalette.URGENT, 999)
	recall_bar.add_theme_stylebox_override("background", UIStyle.make_bar_bg(999))
	recall_bar.add_theme_stylebox_override("fill", _recall_fill_style)
	recall_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.16, 0.08, 0.08, 0.92), UIPalette.URGENT, 14, 8, 12)
	)
	_style_floating_label(recall_label, UIPalette.URGENT_PINK, 2)

	prompt_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, UIPalette.GOLD, 16, 7, 999)
	)
	_style_floating_label(prompt_label, UIPalette.TEXT_PRIMARY, 2)

	_feedback_info_style = UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, UIPalette.COBALT_ELECTRIC, 16, 7, 999)
	_feedback_warn_style = UIStyle.make_pill_box(Color(0.20, 0.08, 0.08, 0.92), UIPalette.URGENT, 16, 7, 999)
	feedback_panel.add_theme_stylebox_override("panel", _feedback_info_style)
	_style_floating_label(feedback_label, UIPalette.COBALT_GLOW, 2)


func _build_hotbar_slots() -> void:
	var icons: Array[HudIcon.IconType] = [
		HudIcon.IconType.SHOVEL,
		HudIcon.IconType.PICKAXE,
		HudIcon.IconType.JACKHAMMER,
		HudIcon.IconType.DRILL_ARM,
		HudIcon.IconType.GAUNTLET,
	]
	for i: int in range(icons.size()):
		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(44.0, 44.0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hotbar_row.add_child(slot)

		var overlay: Control = Control.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(overlay)

		var num_lbl: Label = Label.new()
		num_lbl.text = str(i + 1)
		num_lbl.position = Vector2(4.0, 1.0)
		num_lbl.add_theme_font_size_override("font_size", 8)
		num_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(num_lbl)

		var icon: HudIcon = UIStyle.make_icon(icons[i], 22.0, UIPalette.GOLD)
		icon.set_anchors_preset(Control.PRESET_CENTER)
		icon.offset_left = -11.0
		icon.offset_top = -11.0
		icon.offset_right = 11.0
		icon.offset_bottom = 11.0
		overlay.add_child(icon)

		var dots_row: HBoxContainer = HBoxContainer.new()
		dots_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		dots_row.offset_left = -22.0
		dots_row.offset_top = -9.0
		dots_row.offset_right = -3.0
		dots_row.offset_bottom = -3.0
		dots_row.alignment = BoxContainer.ALIGNMENT_END
		dots_row.add_theme_constant_override("separation", 2)
		dots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(dots_row)

		var dots: Array[ColorRect] = []
		for _d: int in range(3):
			var dot: ColorRect = ColorRect.new()
			dot.custom_minimum_size = Vector2(4.0, 4.0)
			dot.color = Color(1.0, 1.0, 1.0, 0.18)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dots_row.add_child(dot)
			dots.append(dot)

		_hotbar_slots.append({
			"panel": slot,
			"num": num_lbl,
			"icon": icon,
			"dots_row": dots_row,
			"dots": dots,
		})


func _build_keycap_pills() -> void:
	_add_key_pill("torch", "F", "12/12")
	_add_key_pill("lamp", "L", "Lampe")
	_add_key_pill("dynamite", "G", "Dyn 0")
	_add_key_pill("holster", "H", "Arme")
	_add_key_pill("weapon_cycle", "C", "Changer")
	_add_key_pill("day_night", "N", "Jour/Nuit")
	_add_key_pill("recall", "R", "Rappel")
	_add_key_pill("view", "V", "Vue")


func _add_key_pill(key_id: String, key_text: String, caption: String) -> void:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _key_pill_style)
	keycaps_row.add_child(pill)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 4)
	pill.add_child(hbox)

	hbox.add_child(UIStyle.make_keycap_dark(key_text, 8))

	var lbl: Label = Label.new()
	lbl.text = caption
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)

	_key_pills[key_id] = {
		"pill": pill,
		"label": lbl,
	}


func _build_action_pill_keycaps() -> void:
	var tab_key: PanelContainer = UIStyle.make_keycap_dark("TAB", 9)
	workbench_pill_row.add_child(tab_key)
	workbench_pill_row.move_child(tab_key, 0)

	var build_key: PanelContainer = UIStyle.make_keycap_dark("B", 9)
	network_pill_row.add_child(build_key)
	network_pill_row.move_child(build_key, 0)


func _setup_build_bar() -> void:
	var root_ctrl: Control = $Root
	_build_panel = PanelContainer.new()
	_build_panel.name = "BuildBarPanel"
	_build_panel.visible = false
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_panel.offset_left = -380.0
	_build_panel.offset_right = 380.0
	_build_panel.offset_top = -146.0
	_build_panel.offset_bottom = -96.0
	_build_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.09, 0.11, 0.14, 0.94), UIPalette.COBALT_ELECTRIC, 16, 7, 12)
	)
	root_ctrl.add_child(_build_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	_build_panel.add_child(vbox)

	_build_slots_label = Label.new()
	_build_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_slots_label.add_theme_font_size_override("font_size", 12)
	_style_floating_label(_build_slots_label, UIPalette.COBALT_GLOW, 2)
	vbox.add_child(_build_slots_label)

	_build_hint_label = Label.new()
	_build_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_hint_label.add_theme_font_size_override("font_size", 10)
	_style_floating_label(_build_hint_label, UIPalette.TEXT_SECONDARY, 2)
	_build_hint_label.text = "[Clic G] Poser (Snap auto)  •  [T / Molette] Tourner 90°  •  [X / Clic D] Démonter  •  [B] Quitter"
	vbox.add_child(_build_hint_label)


func _setup_refuge_indicator() -> void:
	var root_ctrl: Control = $Root

	_refuge_outside_style = UIStyle.make_pill_box(
		UIPalette.HUD_PILL_BG,
		Color(0.9608, 0.6196, 0.0431, 0.44),
		12,
		4,
		999
	)
	_refuge_safe_style = UIStyle.make_pill_box(
		Color(0.062, 0.165, 0.106, 0.86),
		Color(0.1333, 0.7725, 0.3686, 0.72),
		13,
		4,
		999
	)

	_refuge_wrap = CenterContainer.new()
	_refuge_wrap.name = "RefugeIndicatorWrap"
	_refuge_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refuge_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_refuge_wrap.offset_left = -160.0
	_refuge_wrap.offset_right = 160.0
	_refuge_wrap.offset_top = 52.0
	_refuge_wrap.offset_bottom = 80.0
	root_ctrl.add_child(_refuge_wrap)

	_refuge_pill = PanelContainer.new()
	_refuge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refuge_pill.add_theme_stylebox_override("panel", _refuge_outside_style)
	_refuge_wrap.add_child(_refuge_pill)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	_refuge_pill.add_child(hbox)

	_refuge_arrow_label = Label.new()
	_refuge_arrow_label.text = "↑"
	_refuge_arrow_label.add_theme_font_size_override("font_size", 12)
	_refuge_arrow_label.add_theme_color_override("font_color", UIPalette.GOLD)
	_refuge_arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_refuge_arrow_label)

	_refuge_text_label = Label.new()
	_refuge_text_label.text = "REFUGE  •  -- m"
	_refuge_text_label.add_theme_font_size_override("font_size", 10)
	_refuge_text_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	_refuge_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_refuge_text_label)

	# Repère flottant ultra-discret (sans cadre opaque) au-dessus de la balise 3D de la cabane
	_refuge_world_marker = Label.new()
	_refuge_world_marker.name = "RefugeWorldMarker"
	_refuge_world_marker.text = "◆ REFUGE"
	_refuge_world_marker.visible = false
	_refuge_world_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refuge_world_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refuge_world_marker.add_theme_font_size_override("font_size", 11)
	_style_floating_label(_refuge_world_marker, UIPalette.GOLD, 2)
	root_ctrl.add_child(_refuge_world_marker)

	# Pilule discrète du bonus de chaleur / repos (s'affiche uniquement tant que le bonus est actif)
	_rest_buff_wrap = CenterContainer.new()
	_rest_buff_wrap.name = "RestBuffWrap"
	_rest_buff_wrap.visible = false
	_rest_buff_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest_buff_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rest_buff_wrap.offset_left = -180.0
	_rest_buff_wrap.offset_right = 180.0
	_rest_buff_wrap.offset_top = 82.0
	_rest_buff_wrap.offset_bottom = 106.0
	root_ctrl.add_child(_rest_buff_wrap)

	_rest_buff_pill = PanelContainer.new()
	_rest_buff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest_buff_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.18, 0.11, 0.05, 0.84), Color(0.9843, 0.7490, 0.1412, 0.58), 11, 3, 999)
	)
	_rest_buff_wrap.add_child(_rest_buff_pill)

	_rest_buff_label = Label.new()
	_rest_buff_label.text = "REPOSÉ  •  02:00  (+15 %)"
	_rest_buff_label.add_theme_font_size_override("font_size", 10)
	_rest_buff_label.add_theme_color_override("font_color", UIPalette.GOLD)
	_rest_buff_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest_buff_pill.add_child(_rest_buff_label)


# ==============================================================================
# MENU PAUSE (ÉCRAN 5 — STYLE MOON SWEEPERS)
# ==============================================================================
func _build_pause_menu() -> void:
	# Tag "PARTIE EN PAUSE"
	pause_tag_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(Color(0.9608, 0.5098, 0.1255, 0.16), UIPalette.HAZARD_ORANGE, 10, 4, 999)
	)
	pause_tag_label.add_theme_color_override("font_color", UIPalette.GOLD)

	# Titre massif PAUSE
	pause_title.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	pause_title.add_theme_color_override("font_outline_color", Color(0.2157, 0.2549, 0.3176, 1.0))
	pause_title.add_theme_constant_override("outline_size", 7)
	pause_title.add_theme_color_override("font_shadow_color", Color(0.0667, 0.0745, 0.0902, 0.95))
	pause_title.add_theme_constant_override("shadow_offset_x", 0)
	pause_title.add_theme_constant_override("shadow_offset_y", 4)
	pause_session_sub.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	pause_version_label.add_theme_color_override("font_color", UIPalette.TEXT_DIM)

	# Navigation sans cadre identique au Menu d'accueil
	_add_pause_nav("REPRENDRE LA PARTIE", "", 16, 40.0, false, func() -> void: resume_requested.emit())
	_add_pause_nav("ÉTABLI & MACHINES", "", 16, 38.0, false, func() -> void: shop_requested.emit())
	_add_pause_nav("STATISTIQUES", "", 16, 38.0, false, func() -> void: stats_requested.emit())
	_add_pause_nav("PARAMÈTRES", "", 16, 38.0, false, func() -> void: settings_requested.emit())
	_add_pause_nav("COMMENT JOUER", "", 16, 38.0, false, func() -> void: how_to_play_requested.emit())
	_add_pause_nav("RAPPEL D'URGENCE", "Vide le sac non vendu", 15, 42.0, false, func() -> void: recall_requested.emit())
	_add_pause_nav("MENU PRINCIPAL", "Retour à l'écran d'accueil", 15, 42.0, false, func() -> void: main_menu_requested.emit())
	_add_pause_nav("QUITTER LE JEU", "", 16, 38.0, true, func() -> void: quit_requested.emit())

	for i: int in range(_pause_nav_items.size()):
		var prev_i: MenuNavItem = _pause_nav_items[posmod(i - 1, _pause_nav_items.size())]
		var next_i: MenuNavItem = _pause_nav_items[posmod(i + 1, _pause_nav_items.size())]
		_pause_nav_items[i].focus_neighbor_top = _pause_nav_items[i].get_path_to(prev_i)
		_pause_nav_items[i].focus_neighbor_bottom = _pause_nav_items[i].get_path_to(next_i)

	# Pied du panneau gauche
	var g1: HBoxContainer = HBoxContainer.new()
	g1.add_theme_constant_override("separation", 4)
	pause_hints_row.add_child(g1)
	g1.add_child(UIStyle.make_keycap_light("↑", 9))
	g1.add_child(UIStyle.make_keycap_light("↓", 9))
	var l1: Label = Label.new()
	l1.text = "Choisir"
	l1.add_theme_font_size_override("font_size", 10)
	l1.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	g1.add_child(l1)

	var g2: HBoxContainer = HBoxContainer.new()
	g2.add_theme_constant_override("separation", 4)
	pause_hints_row.add_child(g2)
	g2.add_child(UIStyle.make_keycap_light("ESC", 9))
	var l2: Label = Label.new()
	l2.text = "Reprendre"
	l2.add_theme_font_size_override("font_size", 10)
	l2.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	g2.add_child(l2)

	# Carte récapitulative flottante à droite (Écran 5)
	pause_status_card.add_theme_stylebox_override("panel", UIStyle.make_modal_shell_box())
	var card_root: VBoxContainer = VBoxContainer.new()
	card_root.add_theme_constant_override("separation", 0)
	pause_status_card.add_child(card_root)
	card_root.add_child(UIStyle.make_hazard_stripe_bar(5.0))

	# Header carte
	var head_panel: PanelContainer = PanelContainer.new()
	head_panel.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(false))
	card_root.add_child(head_panel)
	var head_row: HBoxContainer = HBoxContainer.new()
	head_panel.add_child(head_row)
	var head_title: Label = Label.new()
	head_title.text = "ÉTAT DE LA SESSION — EMPLACEMENT 1"
	head_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_title.add_theme_font_size_override("font_size", 11)
	head_title.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	head_row.add_child(head_title)

	var save_dot_row: HBoxContainer = HBoxContainer.new()
	save_dot_row.add_theme_constant_override("separation", 5)
	head_row.add_child(save_dot_row)
	var green_dot: ColorRect = ColorRect.new()
	green_dot.custom_minimum_size = Vector2(7.0, 7.0)
	green_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	green_dot.color = UIPalette.SUCCESS
	save_dot_row.add_child(green_dot)
	var auto_lbl: Label = Label.new()
	auto_lbl.text = "Session active"
	auto_lbl.add_theme_font_size_override("font_size", 10)
	auto_lbl.add_theme_color_override("font_color", UIPalette.SUCCESS_SOFT)
	save_dot_row.add_child(auto_lbl)

	# Corps de la carte
	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.add_theme_constant_override("margin_left", 16)
	body_margin.add_theme_constant_override("margin_right", 16)
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 14)
	card_root.add_child(body_margin)

	var body_vb: VBoxContainer = VBoxContainer.new()
	body_vb.add_theme_constant_override("separation", 12)
	body_margin.add_child(body_vb)

	# Bloc Objectif Liberté
	var freedom_card: PanelContainer = PanelContainer.new()
	freedom_card.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.16, 0.145, 0.12, 0.96), Color(0.9608, 0.6196, 0.0431, 0.45), 1, 10, 0, 12, 10)
	)
	body_vb.add_child(freedom_card)
	var f_vb: VBoxContainer = VBoxContainer.new()
	f_vb.add_theme_constant_override("separation", 6)
	freedom_card.add_child(f_vb)
	var f_top: HBoxContainer = HBoxContainer.new()
	f_vb.add_child(f_top)
	var f_title: Label = Label.new()
	f_title.text = "OBJECTIF LIBERTÉ"
	f_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_title.add_theme_font_size_override("font_size", 10)
	f_title.add_theme_color_override("font_color", UIPalette.GOLD)
	f_top.add_child(f_title)
	_pause_freedom_pct = Label.new()
	_pause_freedom_pct.text = "0.00 %"
	_pause_freedom_pct.add_theme_font_size_override("font_size", 11)
	_pause_freedom_pct.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	f_top.add_child(_pause_freedom_pct)

	_pause_freedom_amount = Label.new()
	_pause_freedom_amount.text = "0 € / 1 000 000 €"
	_pause_freedom_amount.add_theme_font_size_override("font_size", 20)
	_pause_freedom_amount.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	f_vb.add_child(_pause_freedom_amount)

	_pause_freedom_bar = ProgressBar.new()
	_pause_freedom_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_pause_freedom_bar.max_value = 100.0
	_pause_freedom_bar.show_percentage = false
	_pause_freedom_bar.add_theme_stylebox_override("background", UIStyle.make_bar_bg(999))
	_pause_freedom_bar.add_theme_stylebox_override("fill", UIStyle.make_bar_fill(UIPalette.HAZARD_ORANGE, 999))
	f_vb.add_child(_pause_freedom_bar)

	# Grille 2x2 KPI
	var mini_grid: GridContainer = GridContainer.new()
	mini_grid.columns = 2
	mini_grid.add_theme_constant_override("h_separation", 8)
	mini_grid.add_theme_constant_override("v_separation", 8)
	body_vb.add_child(mini_grid)

	var k1: Dictionary = _make_pause_mini_box(mini_grid, "GAINS CUMULÉS", UIPalette.AMBER)
	_pause_kpi_earned = k1["val"] as Label
	_pause_kpi_earned_sub = k1["sub"] as Label

	var k2: Dictionary = _make_pause_mini_box(mini_grid, "AUTOMATISATION", UIPalette.SUCCESS_SOFT)
	_pause_kpi_auto = k2["val"] as Label
	_pause_kpi_auto_sub = k2["sub"] as Label

	var k3: Dictionary = _make_pause_mini_box(mini_grid, "SAC DE MINERAI", UIPalette.COBALT_ELECTRIC)
	_pause_kpi_bag = k3["val"] as Label
	_pause_kpi_bag_sub = k3["sub"] as Label

	var k4: Dictionary = _make_pause_mini_box(mini_grid, "PROFONDEUR MAX", UIPalette.URGENT_SOFT)
	_pause_kpi_depth = k4["val"] as Label
	_pause_kpi_depth_sub = k4["sub"] as Label

	# Barre basse action rapide
	var save_bar: PanelContainer = PanelContainer.new()
	save_bar.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.2196, 0.7412, 0.9725, 0.08), Color(0.2196, 0.7412, 0.9725, 0.30), 1, 9, 0, 12, 8)
	)
	body_vb.add_child(save_bar)
	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 10)
	save_bar.add_child(save_row)
	_pause_session_time = Label.new()
	_pause_session_time.text = "Temps de session : 00m 00s"
	_pause_session_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_session_time.add_theme_font_size_override("font_size", 11)
	_pause_session_time.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	save_row.add_child(_pause_session_time)

	var resume_cta: Button = Button.new()
	resume_cta.text = "REPRENDRE"
	resume_cta.add_theme_font_size_override("font_size", 10)
	UIStyle.apply_button_variant(resume_cta, "cobalt")
	resume_cta.pressed.connect(func() -> void: resume_requested.emit())
	save_row.add_child(resume_cta)


func _make_pause_mini_box(parent: GridContainer, label_text: String, val_color: Color) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 11, 8))
	parent.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var cap: Label = Label.new()
	cap.text = label_text
	cap.add_theme_font_size_override("font_size", 9)
	cap.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	vb.add_child(cap)

	var val: Label = Label.new()
	val.text = "—"
	val.add_theme_font_size_override("font_size", 16)
	val.add_theme_color_override("font_color", val_color)
	vb.add_child(val)

	var sub: Label = Label.new()
	sub.text = ""
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	vb.add_child(sub)

	return {"val": val, "sub": sub}


func _add_pause_nav(
	title_text: String,
	subtitle_text: String,
	title_size: int,
	min_height: float,
	danger: bool,
	callback: Callable
) -> void:
	var item: MenuNavItem = MenuNavItem.new()
	pause_nav_list.add_child(item)
	item.setup_item(title_text, subtitle_text, title_size, min_height, danger)
	item.pressed.connect(callback)
	_pause_nav_items.append(item)


func _sync_pause_shader_size() -> void:
	var sz: Vector2 = pause_sidebar.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var mat_bg: ShaderMaterial = pause_slate_bg.material as ShaderMaterial
	if mat_bg != null:
		mat_bg.set_shader_parameter("rect_size", sz)
	var mat_ov: ShaderMaterial = pause_hazard_overlay.material as ShaderMaterial
	if mat_ov != null:
		mat_ov.set_shader_parameter("rect_size", sz)


func _refresh_pause_summary() -> void:
	pause_session_sub.text = "Enclos #04  •  Prof. %.1f m  •  %s" % [_current_depth, _current_layer_name]
	var pct: float = clampf(float(GameState.money) / float(UIPalette.FREEDOM_GOAL) * 100.0, 0.0, 100.0)
	_pause_freedom_pct.text = "%.2f %%" % pct
	_pause_freedom_amount.text = "%s / 1 000 000 €" % UIStyle.format_money(GameState.money)
	_pause_freedom_bar.value = maxf(pct, 2.0 if GameState.money > 0 else 0.0)

	_pause_kpi_earned.text = UIStyle.format_money(GameState.total_money_earned)
	_pause_kpi_earned_sub.text = "Investi : %s" % UIStyle.format_money(GameState.total_money_spent)

	var est_rate: int = _estimate_passive_income_per_sec()
	var active_units: int = GameState.robot_count + GameState.drills_placed
	_pause_kpi_auto.text = "+ %s / s" % UIStyle.format_money(est_rate)
	_pause_kpi_auto_sub.text = "%d robot(s) • %d foreuse(s)" % [GameState.robot_count, GameState.drills_placed]

	var used: int = GameState.get_backpack_used_weight()
	var cap: int = GameState.get_backpack_capacity()
	var bag_val: int = GameState.get_backpack_total_value()
	_pause_kpi_bag.text = "%d / %d kg" % [used, cap]
	_pause_kpi_bag_sub.text = "Valeur : %s" % UIStyle.format_money(bag_val)

	_pause_kpi_depth.text = "%.1f m" % GameState.max_depth_reached
	_pause_kpi_depth_sub.text = "Strate : %s • %d unités" % [_current_layer_name, active_units]
	_pause_session_time.text = "Temps d'expédition : %s" % GameState.format_play_time()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not pause_overlay.visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode == KEY_DOWN or kev.keycode == KEY_S:
			_step_pause_focus(1)
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_UP or kev.keycode == KEY_W:
			_step_pause_focus(-1)
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
			var focused: Control = get_viewport().gui_get_focus_owner()
			if focused is MenuNavItem:
				(focused as MenuNavItem).pressed.emit()
				get_viewport().set_input_as_handled()


func _step_pause_focus(dir: int) -> void:
	if _pause_nav_items.is_empty():
		return
	var current_idx: int = -1
	var focused: Control = get_viewport().gui_get_focus_owner()
	for i: int in range(_pause_nav_items.size()):
		if _pause_nav_items[i] == focused:
			current_idx = i
			break
	var next_idx: int = 0 if current_idx < 0 else posmod(current_idx + dir, _pause_nav_items.size())
	_pause_nav_items[next_idx].grab_focus()


# ==============================================================================
# SYNCHRONISATION & ÉVÉNEMENTS DE JEU
# ==============================================================================
func _sync_settings() -> void:
	fps_pill.visible = GameSettings.show_fps


func _process(delta: float) -> void:
	if fps_pill.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			feedback_panel.visible = false
	if is_instance_valid(_combat_alert_label) and _combat_alert_label.visible and _current_alert_level > 0:
		_alert_pulse_time += delta * 6.5
		_combat_alert_label.modulate.a = 0.72 + 0.28 * absf(sin(_alert_pulse_time))
	elif is_instance_valid(_combat_alert_label):
		_combat_alert_label.modulate.a = 1.0


func _estimate_passive_income_per_sec() -> int:
	return GameState.robot_count * 12 + GameState.drills_placed * 18


func _refresh_automation_badges() -> void:
	var est_rate: int = _estimate_passive_income_per_sec()
	income_label.text = "+ %s / sec" % UIStyle.format_money(est_rate)
	auto_status_label.text = "AUTO : %d/%d ROBOTS  •  %d/%d FOREUSES" % [
		GameState.robot_count,
		GameState.MAX_ROBOTS,
		GameState.drills_placed,
		GameState.MAX_DRILLS,
	]
	var total_active: int = GameState.robot_count + GameState.drills_placed + GameState.drill_inventory
	notif_count_label.text = str(total_active)
	notif_badge.visible = total_active > 0


func update_depth(player_y: float, surface_y: float, layer_id: int) -> void:
	_current_depth = maxf(0.0, surface_y - player_y)
	_current_layer_name = StrataData.get_layer_display_name(layer_id)
	depth_label.text = "%.1f m" % _current_depth
	layer_label.text = _current_layer_name
	var col: Color
	match layer_id:
		StrataData.LayerId.GRASS:
			col = UIPalette.SUCCESS_SOFT
		StrataData.LayerId.DIRT:
			col = Color(0.94, 0.72, 0.44, 1.0)
		StrataData.LayerId.LIMESTONE:
			col = Color(0.92, 0.92, 0.90, 1.0)
		StrataData.LayerId.DEEP_GRANITE:
			col = Color(0.76, 0.82, 0.94, 1.0)
		StrataData.LayerId.COBALT_BASALT:
			col = UIPalette.COBALT_GLOW
		_:
			col = UIPalette.URGENT_SOFT
	layer_dot.color = col
	layer_label.add_theme_color_override("font_color", col)


func set_recharging(active: bool) -> void:
	recharge_label.visible = active
	if active:
		_fuel_fill_style.bg_color = UIPalette.SUCCESS
	else:
		_update_fuel_bar_color(GameState.fuel, GameState.get_max_fuel())


func set_in_safe_zone(inside: bool) -> void:
	_in_safe_zone = inside
	if _refuge_pill == null:
		return
	if inside:
		_refuge_pill.add_theme_stylebox_override("panel", _refuge_safe_style)
		_refuge_arrow_label.text = "●"
		_refuge_arrow_label.add_theme_color_override("font_color", UIPalette.SUCCESS)
		_refuge_text_label.text = "ZONE SÉCURISÉE  •  REFUGE"
		_refuge_text_label.add_theme_color_override("font_color", UIPalette.SUCCESS_SOFT)
		if _refuge_world_marker != null:
			_refuge_world_marker.visible = false
	else:
		_refuge_pill.add_theme_stylebox_override("panel", _refuge_outside_style)
		_refuge_arrow_label.add_theme_color_override("font_color", UIPalette.GOLD)
		_refuge_text_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)


func _on_warmth_buff_changed(remaining: float, _max_sec: float) -> void:
	if _rest_buff_wrap == null or _rest_buff_label == null:
		return
	var active: bool = remaining > 0.5
	_rest_buff_wrap.visible = active
	if active:
		var total_s: int = int(ceil(remaining))
		var mins: int = floori(float(total_s) / 60.0)
		var secs: int = total_s % 60
		_rest_buff_label.text = "CHALEUR DU POÊLE  •  %02d:%02d  (+15 %% vitesse/minage)" % [mins, secs]


func update_refuge_indicator(player_pos: Vector3, camera: Camera3D, beacon_world: Vector3) -> void:
	if _refuge_pill == null or camera == null:
		return
	if _in_safe_zone:
		if _refuge_world_marker != null:
			_refuge_world_marker.visible = false
		return

	var to_beacon: Vector3 = beacon_world - player_pos
	var dist_m: float = to_beacon.length()
	var dir_xz: Vector2 = Vector2(to_beacon.x, to_beacon.z)
	var cam_fwd_3d: Vector3 = -camera.global_transform.basis.z
	var cam_right_3d: Vector3 = camera.global_transform.basis.x
	var fwd_xz: Vector2 = Vector2(cam_fwd_3d.x, cam_fwd_3d.z)
	var right_xz: Vector2 = Vector2(cam_right_3d.x, cam_right_3d.z)

	var arrow: String = "↑"
	if dir_xz.length_squared() > 0.01 and fwd_xz.length_squared() > 0.0001:
		dir_xz = dir_xz.normalized()
		fwd_xz = fwd_xz.normalized()
		right_xz = right_xz.normalized()
		var rel_angle: float = atan2(right_xz.dot(dir_xz), fwd_xz.dot(dir_xz))
		# 8 secteurs de 45° (0 = devant, +PI/2 = droite, PI = derrière, -PI/2 = gauche)
		var sector: int = posmod(int(round(rel_angle / (PI * 0.25))), 8)
		var arrows: Array[String] = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
		arrow = arrows[sector]

	_refuge_arrow_label.text = arrow
	_refuge_text_label.text = "REFUGE  •  %d m" % int(round(dist_m))

	# Repère flottant discret au-dessus de la cabane lorsqu'elle est dans le champ de vision à moyenne/longue portée
	if _refuge_world_marker != null:
		var show_world: bool = (
			not pause_overlay.visible
			and dist_m > 16.0
			and not camera.is_position_behind(beacon_world)
		)
		if show_world:
			var screen_pos: Vector2 = camera.unproject_position(beacon_world)
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			var in_bounds: bool = (
				screen_pos.x > 48.0 and screen_pos.x < vp_size.x - 48.0
				and screen_pos.y > 76.0 and screen_pos.y < vp_size.y - 120.0
			)
			if in_bounds:
				_refuge_world_marker.visible = true
				_refuge_world_marker.text = "◆ %d m" % int(round(dist_m))
				var sz: Vector2 = _refuge_world_marker.get_combined_minimum_size()
				_refuge_world_marker.position = Vector2(screen_pos.x - sz.x * 0.5, screen_pos.y - sz.y - 6.0)
				_refuge_world_marker.modulate.a = clampf((dist_m - 16.0) / 14.0, 0.0, 0.88)
			else:
				_refuge_world_marker.visible = false
		else:
			_refuge_world_marker.visible = false


func set_recall_progress(ratio: float) -> void:
	var active: bool = ratio > 0.01
	recall_panel.visible = active
	recall_bar.value = ratio * 100.0
	_set_key_pill_active("recall", active, UIPalette.URGENT_PINK)


func show_feedback(message: String, is_warning: bool = false, duration: float = 2.4) -> void:
	feedback_label.text = message
	if is_warning:
		feedback_panel.add_theme_stylebox_override("panel", _feedback_warn_style)
		feedback_label.add_theme_color_override("font_color", UIPalette.URGENT_PINK)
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
	_set_key_pill_active("interact", has_prompt, UIPalette.GOLD)


func set_pause_visible(show_pause: bool) -> void:
	if pause_overlay.visible == show_pause:
		return
	pause_overlay.visible = show_pause
	if show_pause:
		_sync_pause_shader_size()
		_refresh_pause_summary()
		UIStyle.animate_modal_open(pause_status_card, pause_backdrop)
		if not _pause_nav_items.is_empty():
			_pause_nav_items[0].grab_focus()
			_pause_nav_items[0].set_highlighted(true, true)


func _set_key_pill_active(key_id: String, active: bool, active_text_col: Color) -> void:
	if not _key_pills.has(key_id):
		return
	var entry: Dictionary = _key_pills[key_id]
	var pill: PanelContainer = entry["pill"] as PanelContainer
	var lbl: Label = entry["label"] as Label
	pill.add_theme_stylebox_override("panel", _key_pill_active_style if active else _key_pill_style)
	lbl.add_theme_color_override("font_color", active_text_col if active else UIPalette.TEXT_PRIMARY)


func _on_money_changed(new_money: int) -> void:
	var fmt: String = UIStyle.format_money(new_money)
	money_label.text = fmt
	objective_label.text = "Objectif Liberté : %s / 1 000 000 €" % fmt
	var pct: float = clampf(float(new_money) / float(UIPalette.FREEDOM_GOAL) * 100.0, 0.0, 100.0)
	objective_bar.value = maxf(pct, 2.0 if new_money > 0 else 0.0)
	if pause_overlay.visible:
		_refresh_pause_summary()


func _on_backpack_changed(used_weight: int, capacity: int, total_value: int) -> void:
	bag_bar.max_value = float(maxi(1, capacity))
	bag_bar.value = float(used_weight)
	bag_label.text = "%d / %d KG" % [used_weight, capacity]
	bag_caption.text = "%s" % UIStyle.format_money(total_value) if total_value > 0 else "SAC"
	var ratio: float = float(used_weight) / maxf(1.0, float(capacity))
	var tag_style: StyleBoxFlat = (bag_tag_pill.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	if ratio >= 0.99:
		_bag_fill_style.bg_color = UIPalette.URGENT
		tag_style.bg_color = UIPalette.URGENT
		bag_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	elif ratio >= 0.75:
		_bag_fill_style.bg_color = UIPalette.HAZARD_ORANGE
		tag_style.bg_color = UIPalette.HAZARD_ORANGE
		bag_label.add_theme_color_override("font_color", UIPalette.TEXT_ON_ACCENT)
	else:
		_bag_fill_style.bg_color = UIPalette.GOLD
		tag_style.bg_color = UIPalette.AMBER
		bag_label.add_theme_color_override("font_color", UIPalette.TEXT_ON_ACCENT)
	bag_tag_pill.add_theme_stylebox_override("panel", tag_style)


func _on_fuel_changed(current: float, maximum: float) -> void:
	fuel_bar.max_value = maxf(1.0, maximum)
	fuel_bar.value = current
	var pct: int = int(round(current / maxf(1.0, maximum) * 100.0))
	fuel_label.text = "JET %d%%" % pct
	if not recharge_label.visible:
		_update_fuel_bar_color(current, maximum)


func _update_fuel_bar_color(current: float, maximum: float) -> void:
	var ratio: float = current / maxf(1.0, maximum)
	if ratio < 0.22:
		_fuel_fill_style.bg_color = UIPalette.URGENT
	elif ratio < 0.50:
		_fuel_fill_style.bg_color = UIPalette.AMBER
	else:
		_fuel_fill_style.bg_color = UIPalette.COBALT_ELECTRIC


func _on_torches_changed(current: int, maximum: int) -> void:
	if _key_pills.has("torch"):
		var lbl: Label = _key_pills["torch"]["label"] as Label
		lbl.text = "%d/%d" % [current, maximum]
		lbl.add_theme_color_override("font_color", UIPalette.URGENT_PINK if current == 0 else UIPalette.TEXT_PRIMARY)


func _on_headlamp_changed(unlocked: bool, enabled: bool, _level: int) -> void:
	if not _key_pills.has("lamp"):
		return
	var lbl: Label = _key_pills["lamp"]["label"] as Label
	if not unlocked:
		lbl.text = "Lampe"
		_set_key_pill_active("lamp", false, UIPalette.TEXT_MUTED)
		lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	elif enabled:
		lbl.text = "Lampe ON"
		_set_key_pill_active("lamp", true, UIPalette.COBALT_GLOW)
	else:
		lbl.text = "Lampe"
		_set_key_pill_active("lamp", false, UIPalette.TEXT_PRIMARY)


func _on_dynamite_changed(count: int) -> void:
	if _key_pills.has("dynamite"):
		var lbl: Label = _key_pills["dynamite"]["label"] as Label
		lbl.text = "Dyn %d" % count
		lbl.add_theme_color_override("font_color", UIPalette.URGENT_PINK if count > 0 else UIPalette.TEXT_MUTED)


func _on_robots_changed(_active_count: int, _max_count: int, _total_earnings: int) -> void:
	_refresh_automation_badges()


func _on_automation_changed(
	_drills_placed: int,
	_drills_stock: int,
	_max_drills: int,
	_conveyors_placed: int,
	_conveyors_stock: int,
	_total_earnings: int
) -> void:
	_refresh_automation_badges()
	_refresh_build_bar()


func set_build_mode_status(active: bool, selected_piece: int) -> void:
	_build_mode_active = active
	_build_selected_piece = selected_piece
	if is_instance_valid(_build_panel):
		_build_panel.visible = active
	var border_col: Color = UIPalette.GOLD if active else Color(0.2196, 0.7412, 0.9725, 0.55)
	network_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_pill_box(UIPalette.HUD_PILL_BG, border_col, 10, 5, 999)
	)
	network_pill_label.add_theme_color_override("font_color", UIPalette.GOLD if active else Color(1.0, 1.0, 1.0, 1.0))
	_refresh_build_bar()


func _refresh_build_bar() -> void:
	if not _build_mode_active or not is_instance_valid(_build_slots_label):
		return
	var parts: PackedStringArray = PackedStringArray()
	if GameState.drill_inventory > 0:
		var d_txt: String = "1:Foreuse(%d)" % GameState.drill_inventory
		parts.append((">> [%s] <<" % d_txt) if _build_selected_piece == 0 else ("[%s]" % d_txt))
	if GameState.conveyor_inventory > 0:
		var conv_names: Array[String] = [
			"2:Droit(%d)" % GameState.conveyor_inventory,
			"3:Virage D",
			"4:Virage G",
			"5:Pente +",
			"6:Pente -",
		]
		for i: int in range(conv_names.size()):
			var piece_id: int = i + 1
			parts.append((">> [%s] <<" % conv_names[i]) if _build_selected_piece == piece_id else ("[%s]" % conv_names[i]))
	_build_slots_label.text = "  ".join(parts)


func _refresh_equipment() -> void:
	var active_weapon: WeaponData = GameState.get_active_weapon_data()
	var eq_lv: int = maxi(1, GameState.get_tool_level(GameState.equipped_tool_tier))
	var alloy_name: String = ToolTierData.get_alloy_name(eq_lv).to_upper()
	if active_weapon != null:
		tool_label.text = "%s  •  ARME ILLÉGALE ([H] RENGAINER)" % active_weapon.display_name.to_upper()
		_style_floating_label(tool_label, UIPalette.URGENT_PINK, 2)
		_set_key_pill_active("holster", true, UIPalette.URGENT_PINK)
	else:
		tool_label.text = "%s  •  ALLIAGE %s (NIV. %d/3)" % [
			GameState.get_tool_name().to_upper(),
			alloy_name,
			eq_lv,
		]
		_style_floating_label(tool_label, UIPalette.GOLD, 2)
		_set_key_pill_active("holster", false, UIPalette.TEXT_PRIMARY)
	tier_label.text = "PALIER %d" % GameState.equipped_tool_tier
	tier_bar.value = float(eq_lv) / float(ToolTierData.MAX_TOOL_LEVEL) * 100.0
	_refresh_combat_alert_label()

	# Met à jour la hotbar 5 cases :
	# - Les cases non débloquées sont totalement vides (ni icône ni pastilles d'alliage)
	# - Chaque outil débloqué affiche ses propres pastilles d'alliage (1..3)
	var active_idx: int = clampi(GameState.equipped_tool_tier - 1, 0, _hotbar_slots.size() - 1)
	for i: int in range(_hotbar_slots.size()):
		var entry: Dictionary = _hotbar_slots[i]
		var slot: PanelContainer = entry["panel"] as PanelContainer
		var num_lbl: Label = entry["num"] as Label
		var icon: HudIcon = entry["icon"] as HudIcon
		var dots_row: HBoxContainer = entry["dots_row"] as HBoxContainer
		var dots: Array = entry["dots"] as Array
		var slot_lv: int = GameState.get_tool_level(i + 1)
		var is_unlocked: bool = slot_lv >= 1
		var is_active: bool = is_unlocked and (i == active_idx)

		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		if is_active:
			box.bg_color = Color(0.149, 0.133, 0.094, 0.92)
			box.border_color = UIPalette.GOLD
			box.set_border_width_all(2)
			box.shadow_color = Color(0.9843, 0.7490, 0.1412, 0.28)
			box.shadow_size = 6
		elif is_unlocked:
			box.bg_color = UIPalette.HUD_PILL_BG
			box.border_color = Color(1.0, 1.0, 1.0, 0.20)
			box.set_border_width_all(1)
		else:
			box.bg_color = Color(0.082, 0.090, 0.110, 0.62)
			box.border_color = Color(1.0, 1.0, 1.0, 0.09)
			box.set_border_width_all(1)
		slot.add_theme_stylebox_override("panel", box)
		num_lbl.add_theme_color_override(
			"font_color",
			UIPalette.GOLD if is_active else (UIPalette.TEXT_MUTED if is_unlocked else Color(0.45, 0.48, 0.54, 0.55))
		)

		icon.visible = is_unlocked
		dots_row.visible = is_unlocked
		if is_unlocked:
			icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
			var dot_colors: Array[Color] = [
				UIPalette.TEXT_SECONDARY,
				UIPalette.AMBER,
				UIPalette.COBALT_ELECTRIC,
			]
			for d: int in range(dots.size()):
				var dot: ColorRect = dots[d] as ColorRect
				dot.color = dot_colors[d] if d < slot_lv else Color(1.0, 1.0, 1.0, 0.16)

	_on_fuel_changed(GameState.fuel, GameState.get_max_fuel())
	_on_torches_changed(GameState.torches, GameState.get_max_torches())


# ==============================================================================
# HUD FLOTTANT COMBAT, VIE & CYCLE JOUR/NUIT (MINIMALISTE MOON SWEEPERS)
# ==============================================================================

func _setup_combat_and_cycle_hud() -> void:
	var root_ctrl: Control = $Root

	# Flash rouge très discret lors d'un dégât reçu
	_damage_flash_rect = ColorRect.new()
	_damage_flash_rect.name = "DamageFlash"
	_damage_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash_rect.color = Color(0.92, 0.12, 0.10, 0.0)
	root_ctrl.add_child(_damage_flash_rect)
	root_ctrl.move_child(_damage_flash_rect, 0)

	# Compteur & barre de PV flottants au-dessus de la hotbar (sans panneau opaque)
	var hotbar_wrap: VBoxContainer = $Root/BottomBar/BottomLeftHUD/HotbarWrap
	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.name = "HealthFloatingRow"
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	hotbar_wrap.add_child(hp_row)
	hotbar_wrap.move_child(hp_row, 0)

	_hp_label = Label.new()
	_hp_label.text = "100 / 100 PV"
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label.add_theme_font_size_override("font_size", 11)
	_style_floating_label(_hp_label, UIPalette.SUCCESS_SOFT, 2)
	hp_row.add_child(_hp_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(132.0, 7.0)
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	var hp_bg: StyleBoxFlat = StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.08, 0.09, 0.11, 0.65)
	hp_bg.set_corner_radius_all(999)
	_hp_fill_style = UIStyle.make_bar_fill(UIPalette.SUCCESS, 999)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", _hp_fill_style)
	hp_row.add_child(_hp_bar)

	# Indicateur compact Jour / Nuit intégré à la pilule de profondeur
	var depth_row: HBoxContainer = $Root/TopLeftHUD/DepthPill/DepthRow
	var sep_t: Label = Label.new()
	sep_t.text = "•"
	sep_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep_t.add_theme_font_size_override("font_size", 11)
	sep_t.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	depth_row.add_child(sep_t)

	_time_dot = ColorRect.new()
	_time_dot.custom_minimum_size = Vector2(8.0, 8.0)
	_time_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_time_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_dot.color = UIPalette.GOLD
	depth_row.add_child(_time_dot)

	_time_label = Label.new()
	_time_label.text = "JOUR 08:38"
	_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_label.add_theme_font_size_override("font_size", 11)
	_time_label.add_theme_color_override("font_color", UIPalette.GOLD)
	depth_row.add_child(_time_label)

	# Indicateur flottant discret d'arme illégale / alerte garde ou mirador (sans fond opaque)
	_combat_alert_label = Label.new()
	_combat_alert_label.name = "CombatAlertFloatingLabel"
	_combat_alert_label.visible = false
	_combat_alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_alert_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combat_alert_label.offset_left = -300.0
	_combat_alert_label.offset_right = 300.0
	_combat_alert_label.offset_top = 112.0
	_combat_alert_label.offset_bottom = 138.0
	_combat_alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combat_alert_label.add_theme_font_size_override("font_size", 13)
	_style_floating_label(_combat_alert_label, UIPalette.AMBER, 2)
	root_ctrl.add_child(_combat_alert_label)


func _on_player_health_changed(current: float, maximum: float) -> void:
	if not is_instance_valid(_hp_label) or not is_instance_valid(_hp_bar):
		return
	var cur_i: int = int(ceil(current))
	var max_i: int = int(round(maximum))
	_hp_label.text = "%d / %d PV" % [cur_i, max_i]
	_hp_bar.max_value = maxf(1.0, maximum)
	_hp_bar.value = current

	var ratio: float = current / maxf(1.0, maximum)
	if ratio <= 0.30:
		_hp_fill_style.bg_color = UIPalette.URGENT
		_style_floating_label(_hp_label, UIPalette.URGENT_PINK, 2)
	elif ratio <= 0.60:
		_hp_fill_style.bg_color = UIPalette.AMBER
		_style_floating_label(_hp_label, UIPalette.GOLD, 2)
	else:
		_hp_fill_style.bg_color = UIPalette.SUCCESS
		_style_floating_label(_hp_label, UIPalette.SUCCESS_SOFT, 2)


func _on_player_damaged(_amount: float, _source: Node) -> void:
	if not is_instance_valid(_damage_flash_rect):
		return
	_damage_flash_rect.color.a = 0.28
	var tw: Tween = create_tween()
	tw.tween_property(_damage_flash_rect, "color:a", 0.0, 0.32)


func _on_weapon_state_changed(_weapon_data: WeaponData, _is_drawn: bool) -> void:
	_refresh_equipment()


func _on_time_of_day_updated(hour_24: float, is_night: bool) -> void:
	if not is_instance_valid(_time_label) or not is_instance_valid(_time_dot):
		return
	var h: int = int(floor(hour_24)) % 24
	var m: int = int(floor((hour_24 - floor(hour_24)) * 60.0)) % 60
	var phase: String = "NUIT" if is_night else "JOUR"
	_time_label.text = "%s %02d:%02d" % [phase, h, m]
	var col: Color = UIPalette.COBALT_GLOW if is_night else UIPalette.GOLD
	_time_label.add_theme_color_override("font_color", col)
	_time_dot.color = col
	_set_key_pill_active("day_night", is_night, UIPalette.COBALT_GLOW)


func _on_guard_alert_changed(level: int, message: String) -> void:
	_current_alert_level = level
	_current_alert_msg = message
	_refresh_combat_alert_label()


func _on_combat_feedback(message: String, is_warning: bool) -> void:
	if not visible:
		return
	show_feedback(message, is_warning, 2.8)


func _refresh_combat_alert_label() -> void:
	if not is_instance_valid(_combat_alert_label):
		return
	if _current_alert_level >= 2:
		_combat_alert_label.text = "▲ %s" % _current_alert_msg
		_style_floating_label(_combat_alert_label, UIPalette.URGENT_PINK, 2)
		_combat_alert_label.visible = true
	elif _current_alert_level == 1:
		_combat_alert_label.text = "▲ %s" % _current_alert_msg
		_style_floating_label(_combat_alert_label, UIPalette.HAZARD_ORANGE, 2)
		_combat_alert_label.visible = true
	elif GameState.has_illegal_weapon_visible():
		var w: WeaponData = GameState.get_active_weapon_data()
		var w_name: String = w.display_name.to_upper() if w != null else "ARME"
		_combat_alert_label.text = "⚠ ARME ILLÉGALE VISIBLE : %s  •  [H] Rengainer" % w_name
		_style_floating_label(_combat_alert_label, UIPalette.AMBER, 2)
		_combat_alert_label.visible = true
	else:
		_combat_alert_label.visible = false
