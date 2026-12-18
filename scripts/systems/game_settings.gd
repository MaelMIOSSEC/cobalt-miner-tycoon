extends Node

## Gestionnaire global des paramètres utilisateur (Autoload: GameSettings).
## Sauvegarde et applique les préférences audio, affichage, qualité graphique
## (Faible / Moyen / Élevé) et contrôles dans user://settings.cfg.

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"

enum DisplayMode {
	WINDOWED = 0,
	FULLSCREEN = 1,
	BORDERLESS = 2,
}

enum GraphicsQuality {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
}

var master_volume: float = 0.85 # 0.0 .. 1.0
var audio_muted: bool = false
var display_mode: int = DisplayMode.WINDOWED
var graphics_quality: int = GraphicsQuality.MEDIUM
var vsync_enabled: bool = true
var show_fps: bool = true
var base_fov: float = 78.0 # 65 .. 100
var mouse_sensitivity_mult: float = 1.0 # 0.4 .. 2.5
var invert_y: bool = false


func _ready() -> void:
	load_settings()
	apply_all()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	save_settings()
	settings_changed.emit()


func set_audio_muted(muted: bool) -> void:
	audio_muted = muted
	_apply_audio()
	save_settings()
	settings_changed.emit()


func set_display_mode(mode: int) -> void:
	display_mode = clampi(mode, DisplayMode.WINDOWED, DisplayMode.BORDERLESS)
	_apply_display()
	save_settings()
	settings_changed.emit()


func set_graphics_quality(quality: int) -> void:
	graphics_quality = clampi(quality, GraphicsQuality.LOW, GraphicsQuality.HIGH)
	_apply_graphics()
	save_settings()
	settings_changed.emit()


func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	_apply_display()
	save_settings()
	settings_changed.emit()


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	save_settings()
	settings_changed.emit()


func set_base_fov(fov_deg: float) -> void:
	base_fov = clampf(fov_deg, 65.0, 100.0)
	save_settings()
	settings_changed.emit()


func set_mouse_sensitivity_mult(mult: float) -> void:
	mouse_sensitivity_mult = clampf(mult, 0.4, 2.5)
	save_settings()
	settings_changed.emit()


func set_invert_y(inverted: bool) -> void:
	invert_y = inverted
	save_settings()
	settings_changed.emit()


func get_camera_far() -> float:
	match graphics_quality:
		GraphicsQuality.LOW:
			return 190.0
		GraphicsQuality.HIGH:
			return 340.0
		_:
			return 260.0


func get_graphics_summary() -> String:
	match graphics_quality:
		GraphicsQuality.LOW:
			return "Ombres 1024 (Très bas)  •  MSAA : Désactivé  •  SSAO : Non  •  Portée : 190 m"
		GraphicsQuality.HIGH:
			return "Ombres 4096 (Soft Medium)  •  MSAA : 2x  •  SSAO : Activé  •  Portée : 340 m"
		_:
			return "Ombres 2048 (Soft Low)  •  MSAA : 2x  •  SSAO : Non  •  Portée : 260 m"


func reset_to_defaults() -> void:
	master_volume = 0.85
	audio_muted = false
	display_mode = DisplayMode.WINDOWED
	graphics_quality = GraphicsQuality.MEDIUM
	vsync_enabled = true
	show_fps = true
	base_fov = 78.0
	mouse_sensitivity_mult = 1.0
	invert_y = false
	apply_all()
	save_settings()
	settings_changed.emit()


func apply_all() -> void:
	_apply_audio()
	_apply_display()
	_apply_graphics()


func _apply_audio() -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx < 0:
		return
	AudioServer.set_bus_mute(bus_idx, audio_muted or master_volume <= 0.001)
	var db: float = linear_to_db(maxf(0.0001, master_volume))
	AudioServer.set_bus_volume_db(bus_idx, db)


func _apply_display() -> void:
	if OS.has_feature("web"):
		return
	match display_mode:
		DisplayMode.FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayMode.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

	var vsync_mode: DisplayServer.VSyncMode = (
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	DisplayServer.window_set_vsync_mode(vsync_mode)


func _apply_graphics() -> void:
	var vp: Viewport = get_viewport()
	match graphics_quality:
		GraphicsQuality.LOW:
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			if vp != null:
				vp.positional_shadow_atlas_size = 1024
				vp.msaa_3d = Viewport.MSAA_DISABLED
		GraphicsQuality.HIGH:
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			if vp != null:
				vp.positional_shadow_atlas_size = 4096
				vp.msaa_3d = Viewport.MSAA_2X
		_:
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			if vp != null:
				vp.positional_shadow_atlas_size = 2048
				vp.msaa_3d = Viewport.MSAA_2X


func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "muted", audio_muted)
	cfg.set_value("display", "mode", display_mode)
	cfg.set_value("display", "vsync", vsync_enabled)
	cfg.set_value("display", "show_fps", show_fps)
	cfg.set_value("display", "base_fov", base_fov)
	cfg.set_value("graphics", "quality", graphics_quality)
	cfg.set_value("controls", "mouse_sensitivity_mult", mouse_sensitivity_mult)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	audio_muted = bool(cfg.get_value("audio", "muted", audio_muted))
	display_mode = clampi(int(cfg.get_value("display", "mode", display_mode)), DisplayMode.WINDOWED, DisplayMode.BORDERLESS)
	vsync_enabled = bool(cfg.get_value("display", "vsync", vsync_enabled))
	show_fps = bool(cfg.get_value("display", "show_fps", show_fps))
	base_fov = clampf(float(cfg.get_value("display", "base_fov", base_fov)), 65.0, 100.0)
	graphics_quality = clampi(int(cfg.get_value("graphics", "quality", graphics_quality)), GraphicsQuality.LOW, GraphicsQuality.HIGH)
	mouse_sensitivity_mult = clampf(float(cfg.get_value("controls", "mouse_sensitivity_mult", mouse_sensitivity_mult)), 0.4, 2.5)
	invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
