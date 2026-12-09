class_name SettingsModal
extends CanvasLayer

## Modale des paramètres (Audio, Affichage, Contrôles) connectée à GameSettings.

signal closed

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/CenterContainer/MainPanel
@onready var eyebrow_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/Eyebrow
@onready var title_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/TitleLabel
@onready var close_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/CloseButton

@onready var audio_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/AudioPanel
@onready var audio_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/AudioPanel/VBox/SectionTitle
@onready var volume_slider: HSlider = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/AudioPanel/VBox/VolumeRow/VolumeSlider
@onready var volume_value: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/AudioPanel/VBox/VolumeRow/VolumeValue
@onready var mute_check: CheckButton = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/AudioPanel/VBox/MuteRow/MuteCheck

@onready var display_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel
@onready var display_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/SectionTitle
@onready var display_mode_option: OptionButton = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/ModeRow/DisplayModeOption
@onready var graphics_quality_option: OptionButton = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/QualityRow/GraphicsQualityOption
@onready var quality_hint: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/QualityHint
@onready var fov_slider: HSlider = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/FovRow/FovSlider
@onready var fov_value: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/FovRow/FovValue
@onready var vsync_check: CheckButton = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/VsyncRow/VsyncCheck
@onready var fps_check: CheckButton = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/DisplayPanel/VBox/FpsRow/FpsCheck

@onready var controls_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/ControlsPanel
@onready var controls_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/ControlsPanel/VBox/SectionTitle
@onready var sens_slider: HSlider = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/ControlsPanel/VBox/SensRow/SensSlider
@onready var sens_value: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/ControlsPanel/VBox/SensRow/SensValue
@onready var invert_check: CheckButton = $Root/CenterContainer/MainPanel/Margin/MainVBox/Scroll/SectionsVBox/ControlsPanel/VBox/InvertRow/InvertCheck

@onready var reset_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Footer/ResetButton
@onready var done_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Footer/DoneButton

var _syncing: bool = false


func _ready() -> void:
	visible = false
	_apply_styles()

	display_mode_option.clear()
	display_mode_option.add_item("Fenêtré", GameSettings.DisplayMode.WINDOWED)
	display_mode_option.add_item("Plein écran", GameSettings.DisplayMode.FULLSCREEN)
	display_mode_option.add_item("Sans bordure", GameSettings.DisplayMode.BORDERLESS)

	graphics_quality_option.clear()
	graphics_quality_option.add_item("Faible (PC modeste)", GameSettings.GraphicsQuality.LOW)
	graphics_quality_option.add_item("Moyen (Recommandé)", GameSettings.GraphicsQuality.MEDIUM)
	graphics_quality_option.add_item("Élevé", GameSettings.GraphicsQuality.HIGH)

	close_button.pressed.connect(close_modal)
	done_button.pressed.connect(close_modal)
	reset_button.pressed.connect(_on_reset_pressed)

	volume_slider.value_changed.connect(_on_volume_changed)
	mute_check.toggled.connect(_on_mute_toggled)
	display_mode_option.item_selected.connect(_on_display_mode_selected)
	graphics_quality_option.item_selected.connect(_on_graphics_quality_selected)
	fov_slider.value_changed.connect(_on_fov_changed)
	vsync_check.toggled.connect(_on_vsync_toggled)
	fps_check.toggled.connect(_on_fps_toggled)
	sens_slider.value_changed.connect(_on_sens_changed)
	invert_check.toggled.connect(_on_invert_toggled)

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

	var sub_box: StyleBoxFlat = UIStyle.make_box(UIPalette.SURFACE_INSET, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_MD, 0, 14, 12)
	audio_panel.add_theme_stylebox_override("panel", sub_box)
	display_panel.add_theme_stylebox_override("panel", sub_box)
	controls_panel.add_theme_stylebox_override("panel", sub_box)

	audio_title.add_theme_color_override("font_color", UIPalette.AMBER_WARM)
	display_title.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	controls_title.add_theme_color_override("font_color", UIPalette.COPPER_BRIGHT)

	volume_value.add_theme_color_override("font_color", UIPalette.AMBER_SOFT)
	fov_value.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	sens_value.add_theme_color_override("font_color", UIPalette.AMBER_SOFT)
	quality_hint.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)

	UIStyle.apply_button_variant(close_button, "secondary")
	UIStyle.apply_button_variant(reset_button, "ghost_danger")
	UIStyle.apply_button_variant(done_button, "success")


func _sync_from_settings() -> void:
	_syncing = true
	volume_slider.value = round(GameSettings.master_volume * 100.0)
	volume_value.text = "%d %%" % int(round(GameSettings.master_volume * 100.0))
	mute_check.button_pressed = GameSettings.audio_muted
	display_mode_option.select(GameSettings.display_mode)
	graphics_quality_option.select(GameSettings.graphics_quality)
	quality_hint.text = GameSettings.get_graphics_summary()
	fov_slider.value = GameSettings.base_fov
	fov_value.text = "%d°" % int(round(GameSettings.base_fov))
	vsync_check.button_pressed = GameSettings.vsync_enabled
	fps_check.button_pressed = GameSettings.show_fps
	sens_slider.value = GameSettings.mouse_sensitivity_mult
	sens_value.text = "%.2fx" % GameSettings.mouse_sensitivity_mult
	invert_check.button_pressed = GameSettings.invert_y
	_syncing = false


func _on_volume_changed(val: float) -> void:
	volume_value.text = "%d %%" % int(round(val))
	if _syncing:
		return
	GameSettings.set_master_volume(val / 100.0)


func _on_mute_toggled(toggled: bool) -> void:
	if _syncing:
		return
	GameSettings.set_audio_muted(toggled)


func _on_display_mode_selected(index: int) -> void:
	if _syncing:
		return
	GameSettings.set_display_mode(display_mode_option.get_item_id(index))


func _on_graphics_quality_selected(index: int) -> void:
	if _syncing:
		return
	GameSettings.set_graphics_quality(graphics_quality_option.get_item_id(index))
	quality_hint.text = GameSettings.get_graphics_summary()


func _on_fov_changed(val: float) -> void:
	fov_value.text = "%d°" % int(round(val))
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


func _on_sens_changed(val: float) -> void:
	sens_value.text = "%.2fx" % val
	if _syncing:
		return
	GameSettings.set_mouse_sensitivity_mult(val)


func _on_invert_toggled(toggled: bool) -> void:
	if _syncing:
		return
	GameSettings.set_invert_y(toggled)


func _on_reset_pressed() -> void:
	GameSettings.reset_to_defaults()
	_sync_from_settings()
