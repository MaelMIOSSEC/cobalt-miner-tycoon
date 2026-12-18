class_name MainMenu
extends CanvasLayer

## Écran d'accueil style Moon Sweepers en écran scindé :
## - Arrière-plan 3D parfaitement net (aucun flou) montrant l'avant-poste, les sapins,
##   le halo cobalt et le mineur tenant sa pelle dans les 2/3 droits + badge "TON MINEUR"
## - Panneau latéral gauche (~33 %) gris ardoise mat (#1E2024) découpé en diagonale
##   avec bande de chantier noir/ambre (#F59E0B / #141414) sur toute sa hauteur
## - Navigation clavier (↑↓ + Entrée) et souris avec barre gauche 5 px et translation Tween.

signal play_requested
signal new_game_requested
signal stats_requested
signal settings_requested
signal how_to_play_requested
signal quit_requested

@onready var root_control: Control = $Root
@onready var standalone_fallback: ColorRect = $Root/StandaloneFallback
@onready var miner_badge: PanelContainer = $Root/MinerBadge
@onready var miner_dot: ColorRect = $Root/MinerBadge/HBox/CobaltDot
@onready var miner_badge_label: Label = $Root/MinerBadge/HBox/BadgeLabel

@onready var sidebar_container: Control = $Root/SidebarContainer
@onready var slate_bg: ColorRect = $Root/SidebarContainer/SlateBg
@onready var hazard_overlay: ColorRect = $Root/SidebarContainer/HazardOverlay
@onready var sector_tag: Label = $Root/SidebarContainer/SidebarContent/HeaderMargin/TitleVBox/SectorTag
@onready var title_label: Label = $Root/SidebarContainer/SidebarContent/HeaderMargin/TitleVBox/TitleLabel
@onready var nav_list: VBoxContainer = $Root/SidebarContainer/SidebarContent/NavList
@onready var nav_hint_label: Label = $Root/SidebarContainer/SidebarContent/FooterMargin/FooterRow/NavHintLabel
@onready var version_label: Label = $Root/SidebarContainer/SidebarContent/FooterMargin/FooterRow/VersionLabel

var _continue_item: MenuNavItem
var _new_game_item: MenuNavItem
var _stats_item: MenuNavItem
var _settings_item: MenuNavItem
var _how_to_play_item: MenuNavItem
var _quit_item: MenuNavItem
var _nav_items: Array[MenuNavItem] = []
var _pulse_time: float = 0.0
var _input_locked: bool = false


func _ready() -> void:
	_apply_styles()
	_build_nav_items()

	sidebar_container.resized.connect(_sync_shader_size)
	_sync_shader_size()

	# Si la scène menu est lancée seule sans MainWorld, affiche le fond neutre
	if get_parent() == get_tree().root:
		standalone_fallback.visible = true

	refresh_state()
	if visible:
		_release_mouse_cursor()


func _release_mouse_cursor() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ensure_cursor_visible_deferred.call_deferred()


func _ensure_cursor_visible_deferred() -> void:
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta * 2.6
	var g: float = 0.55 + 0.45 * sin(_pulse_time)
	miner_dot.color = UIPalette.COBALT_ELECTRIC.lerp(UIPalette.COBALT_GLOW, g)


func open_menu() -> void:
	refresh_state()
	visible = true
	_release_mouse_cursor()
	_sync_shader_size()
	root_control.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(root_control, "modulate:a", 1.0, 0.22)
	if not _nav_items.is_empty():
		_nav_items[0].grab_focus()
		_nav_items[0].set_highlighted(true, true)


func close_menu() -> void:
	visible = false


func refresh_state() -> void:
	if _continue_item == null:
		return
	var slot_summary: String = "Emplacement 1  •  Solde : $%d  •  Prof. %.1f m  •  %s" % [
		GameState.money,
		GameState.max_depth_reached,
		GameState.get_tool_name(),
	]
	_continue_item.set_subtitle(slot_summary)


func set_miner_badge_screen_pos(screen_pos: Vector2, is_visible_in_view: bool) -> void:
	miner_badge.visible = is_visible_in_view and visible
	if not is_visible_in_view:
		return
	var badge_size: Vector2 = miner_badge.size
	if badge_size.x < 10.0:
		badge_size = miner_badge.get_combined_minimum_size()
	miner_badge.position = Vector2(
		screen_pos.x - badge_size.x * 0.5,
		screen_pos.y + 8.0
	)


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if not locked and visible and not _nav_items.is_empty():
		var focused: Control = get_viewport().gui_get_focus_owner()
		if not (focused is MenuNavItem):
			_nav_items[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_locked:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode == KEY_DOWN or kev.keycode == KEY_S:
			_step_focus(1)
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_UP or kev.keycode == KEY_W:
			_step_focus(-1)
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
			var focused: Control = get_viewport().gui_get_focus_owner()
			if focused is MenuNavItem:
				(focused as MenuNavItem).pressed.emit()
				get_viewport().set_input_as_handled()


func _step_focus(dir: int) -> void:
	if _nav_items.is_empty():
		return
	var current_idx: int = -1
	var focused: Control = get_viewport().gui_get_focus_owner()
	for i: int in range(_nav_items.size()):
		if _nav_items[i] == focused:
			current_idx = i
			break
	var next_idx: int = 0 if current_idx < 0 else posmod(current_idx + dir, _nav_items.size())
	_nav_items[next_idx].grab_focus()


func _sync_shader_size() -> void:
	var sz: Vector2 = sidebar_container.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var mat_bg: ShaderMaterial = slate_bg.material as ShaderMaterial
	if mat_bg != null:
		mat_bg.set_shader_parameter("rect_size", sz)
	var mat_ov: ShaderMaterial = hazard_overlay.material as ShaderMaterial
	if mat_ov != null:
		mat_ov.set_shader_parameter("rect_size", sz)


func _apply_styles() -> void:
	# Titre MINE DE COBALT : blanc très gras, contour sombre épais et léger relief
	sector_tag.add_theme_color_override("font_color", Color(0.961, 0.620, 0.043, 0.92))
	title_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	title_label.add_theme_color_override("font_outline_color", Color(0.04, 0.045, 0.055, 1.0))
	title_label.add_theme_constant_override("outline_size", 6)
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 4)

	nav_hint_label.add_theme_color_override("font_color", Color(0.56, 0.59, 0.64, 0.90))
	version_label.add_theme_color_override("font_color", Color(0.56, 0.59, 0.64, 0.90))

	# Badge sombre flottant "TON MINEUR" sous le personnage
	var badge_box: StyleBoxFlat = StyleBoxFlat.new()
	badge_box.bg_color = Color(0.08, 0.09, 0.11, 0.86)
	badge_box.border_color = Color(0.24, 0.28, 0.34, 0.92)
	badge_box.set_border_width_all(1)
	badge_box.border_width_bottom = 2
	badge_box.set_corner_radius_all(4)
	badge_box.content_margin_left = 12
	badge_box.content_margin_right = 12
	badge_box.content_margin_top = 5
	badge_box.content_margin_bottom = 5
	badge_box.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	badge_box.shadow_size = 6
	badge_box.shadow_offset = Vector2(0.0, 2.0)
	miner_badge.add_theme_stylebox_override("panel", badge_box)
	miner_badge_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))


func _build_nav_items() -> void:
	_continue_item = _add_nav_item(
		"CONTINUER LA PARTIE",
		"Emplacement 1  •  Solde : $0  •  Prof. 0.0 m  •  Pelle",
		18,
		58.0,
		func() -> void: play_requested.emit()
	)
	_new_game_item = _add_nav_item(
		"NOUVELLE PARTIE",
		"",
		16,
		46.0,
		func() -> void: new_game_requested.emit()
	)
	_stats_item = _add_nav_item(
		"STATISTIQUES",
		"",
		16,
		46.0,
		func() -> void: stats_requested.emit()
	)
	_settings_item = _add_nav_item(
		"PARAMÈTRES",
		"",
		16,
		46.0,
		func() -> void: settings_requested.emit()
	)
	_how_to_play_item = _add_nav_item(
		"COMMENT JOUER",
		"",
		16,
		46.0,
		func() -> void: how_to_play_requested.emit()
	)
	_quit_item = _add_nav_item(
		"QUITTER LE JEU",
		"",
		16,
		46.0,
		_on_quit_pressed
	)

	# Chaînage propre du focus clavier ↑/↓
	for i: int in range(_nav_items.size()):
		var prev_item: MenuNavItem = _nav_items[posmod(i - 1, _nav_items.size())]
		var next_item: MenuNavItem = _nav_items[posmod(i + 1, _nav_items.size())]
		_nav_items[i].focus_neighbor_top = _nav_items[i].get_path_to(prev_item)
		_nav_items[i].focus_neighbor_bottom = _nav_items[i].get_path_to(next_item)


func _add_nav_item(
	title_text: String,
	subtitle_text: String,
	title_size: int,
	min_height: float,
	callback: Callable
) -> MenuNavItem:
	var item: MenuNavItem = MenuNavItem.new()
	nav_list.add_child(item)
	item.setup_item(title_text, subtitle_text, title_size, min_height)
	item.pressed.connect(callback)
	_nav_items.append(item)
	return item


func _on_quit_pressed() -> void:
	if quit_requested.get_connections().is_empty():
		get_tree().quit()
	else:
		quit_requested.emit()
