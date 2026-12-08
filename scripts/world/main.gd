extends Node3D

const HERBE: Color = Color(0.20, 0.52, 0.22)
const ROCHE: Color = Color(0.40, 0.39, 0.36)

@onready var ground: MeshInstance3D = $World/Ground
@onready var camera: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $DirectionalLight3D
@onready var hud_margin: MarginContainer = $HUD/MarginContainer
@onready var stock_label: Label = $HUD/MarginContainer/VBoxContainer/StockLabel
@onready var extract_button: Button = $HUD/MarginContainer/VBoxContainer/ExtractButton
@onready var drill_button: Button = $HUD/MarginContainer/VBoxContainer/DrillButton

var ground_material: StandardMaterial3D


func _ready() -> void:
	_configurer_sol()
	_configurer_camera()
	_configurer_lumiere()
	hud_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_margin.add_theme_constant_override("margin_left", 24)
	hud_margin.add_theme_constant_override("margin_top", 24)
	hud_margin.add_theme_constant_override("margin_right", 24)
	hud_margin.add_theme_constant_override("margin_bottom", 24)

	extract_button.text = "Extraire Cobalt"
	drill_button.text = "Acheter Foreuse"
	extract_button.pressed.connect(_on_extract_pressed)
	drill_button.pressed.connect(_on_drill_pressed)
	GameManager.game_state_changed.connect(_refresh_hud)
	_refresh_hud()


func _configurer_sol() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane

	ground_material = StandardMaterial3D.new()
	ground_material.albedo_color = HERBE
	ground.material_override = ground_material


func _configurer_camera() -> void:
	camera.position = Vector3(0.0, 20.0, 20.0)
	camera.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	camera.current = true


func _configurer_lumiere() -> void:
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.shadow_enabled = true


func _on_extract_pressed() -> void:
	GameManager.extraire_par_clic()


func _on_drill_pressed() -> void:
	GameManager.acheter_foreuse()


func _refresh_hud() -> void:
	stock_label.text = "Cobalt : %d\nForeuses : %d\nProduction : %.1f / s" % [
		int(GameManager.cobalt),
		GameManager.nombre_foreuses,
		GameManager.get_production_par_seconde()
	]
	drill_button.disabled = GameManager.cobalt < float(GameManager.get_cout_foreuse())
	drill_button.text = "Acheter Foreuse (%d)" % GameManager.get_cout_foreuse()
	ground_material.albedo_color = HERBE.lerp(ROCHE, GameManager.taux_destruction)
