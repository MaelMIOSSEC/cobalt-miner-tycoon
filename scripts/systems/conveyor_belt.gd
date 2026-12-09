class_name ConveyorBelt
extends StaticBody3D

## Module de tapis roulant autonome à poser à la main (Droit, Virage 90° D/G, Pente +/-).
## Convention : l'entrée est en (0, y_in, 0) orientée vers +Z local.

const CONVEYOR_MESH_BUILDER: Script = preload("res://scripts/systems/conveyor_mesh_builder.gd")

var conv_type: int = 0
var _cobalt_mat: StandardMaterial3D
var _pulse_time: float = 0.0


func setup(p_type: int) -> void:
	conv_type = p_type


func _ready() -> void:
	add_to_group("automation_piece")
	add_to_group("conveyor_belt")
	collision_layer = 6 # Couche 2 (structures) + Couche 4 (automation)
	collision_mask = 0

	var parts: Dictionary = CONVEYOR_MESH_BUILDER.call("build_conveyor", self, conv_type) as Dictionary
	_cobalt_mat = parts["cobalt_mat"] as StandardMaterial3D

	# Forme de collision adaptée au module (pour marcher dessus et viser au démontage)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	match conv_type:
		1: # CURVE_RIGHT
			shape.size = Vector3(1.65, 0.82, 1.65)
			col.position = Vector3(-0.60, 0.41, 0.65)
		2: # CURVE_LEFT
			shape.size = Vector3(1.65, 0.82, 1.65)
			col.position = Vector3(0.60, 0.41, 0.65)
		3, 4: # RAMP_UP / RAMP_DOWN
			shape.size = Vector3(0.92, 1.25, 2.05)
			col.position = Vector3(0.0, 0.62, 1.0)
		_: # STRAIGHT
			shape.size = Vector3(0.92, 0.82, 2.05)
			col.position = Vector3(0.0, 0.41, 1.0)
	col.shape = shape
	add_child(col)


func _process(delta: float) -> void:
	if _cobalt_mat != null:
		_pulse_time += delta
		_cobalt_mat.emission_energy_multiplier = 2.1 + sin(_pulse_time * 4.5) * 0.55


func get_inlet_local_pos() -> Vector3:
	return get_local_inlet_for_type(conv_type)


func get_outlet_local_pos() -> Vector3:
	return get_local_outlet_for_type(conv_type)


func get_inlet_pos() -> Vector3:
	return to_global(get_inlet_local_pos())


func get_outlet_pos() -> Vector3:
	return to_global(get_outlet_local_pos())


func get_inlet_forward() -> Vector3:
	return (global_transform.basis.z).normalized()


func get_outlet_forward() -> Vector3:
	var local_dir: Vector3 = get_local_outlet_dir_for_type(conv_type)
	return (global_transform.basis * local_dir).normalized()


func get_path_length() -> float:
	match conv_type:
		1, 2:
			return PI * 0.5 * 1.20
		3, 4:
			return sqrt(2.0 * 2.0 + 0.60 * 0.60)
		_:
			return 2.0


func sample_world_point(t: float) -> Vector3:
	var tc: float = clampf(t, 0.0, 1.0)
	var local_pt: Vector3
	match conv_type:
		1: # CURVE_RIGHT (+Z -> -X, center at (-1.2, 0, 0))
			var th: float = tc * PI * 0.5
			local_pt = Vector3(-1.20 + 1.20 * cos(th), 0.68, 1.20 * sin(th))
		2: # CURVE_LEFT (+Z -> +X, center at (+1.2, 0, 0))
			var th: float = lerpf(PI, PI * 0.5, tc)
			local_pt = Vector3(1.20 + 1.20 * cos(th), 0.68, 1.20 * sin(th))
		3: # RAMP_UP
			local_pt = Vector3(0.0, lerpf(0.68, 1.28, tc), tc * 2.0)
		4: # RAMP_DOWN
			local_pt = Vector3(0.0, lerpf(1.28, 0.68, tc), tc * 2.0)
		_: # STRAIGHT
			local_pt = Vector3(0.0, 0.68, tc * 2.0)
	return to_global(local_pt)


static func get_local_inlet_for_type(p_type: int) -> Vector3:
	if p_type == 4: # RAMP_DOWN
		return Vector3(0.0, 1.22, 0.0)
	return Vector3(0.0, 0.62, 0.0)


static func get_local_outlet_for_type(p_type: int) -> Vector3:
	match p_type:
		1: # CURVE_RIGHT
			return Vector3(-1.20, 0.62, 1.20)
		2: # CURVE_LEFT
			return Vector3(1.20, 0.62, 1.20)
		3: # RAMP_UP
			return Vector3(0.0, 1.22, 2.0)
		4: # RAMP_DOWN
			return Vector3(0.0, 0.62, 2.0)
		_:
			return Vector3(0.0, 0.62, 2.0)


static func get_local_outlet_dir_for_type(p_type: int) -> Vector3:
	match p_type:
		1:
			return Vector3(-1.0, 0.0, 0.0)
		2:
			return Vector3(1.0, 0.0, 0.0)
		_:
			return Vector3(0.0, 0.0, 1.0)
