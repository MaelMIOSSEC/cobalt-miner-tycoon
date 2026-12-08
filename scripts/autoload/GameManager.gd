extends Node

signal game_state_changed

const DRILL_BASE_COST: float = 10.0
const DRILL_COST_MULTIPLIER: float = 1.5
const DRILL_PRODUCTION_PER_SECOND: float = 1.0
const DESTRUCTION_COBALT_TARGET: float = 10000.0

var cobalt: float = 0.0
var cobalt_par_clic: float = 1.0
var nombre_foreuses: int = 0
var taux_destruction: float = 0.0

var _total_extrait: float = 0.0


func _process(delta: float) -> void:
	var production: float = get_production_par_seconde()
	if production > 0.0:
		_ajouter_cobalt(production * delta)


func extraire_par_clic() -> void:
	_ajouter_cobalt(cobalt_par_clic)


func acheter_foreuse() -> bool:
	var cout: int = get_cout_foreuse()
	if cobalt < float(cout):
		return false

	cobalt -= float(cout)
	nombre_foreuses += 1
	game_state_changed.emit()
	return true


func get_cout_foreuse() -> int:
	return int(ceil(DRILL_BASE_COST * pow(DRILL_COST_MULTIPLIER, nombre_foreuses)))


func get_production_par_seconde() -> float:
	return float(nombre_foreuses) * DRILL_PRODUCTION_PER_SECOND


func _ajouter_cobalt(montant: float) -> void:
	if montant <= 0.0:
		return

	cobalt += montant
	_total_extrait += montant
	taux_destruction = clampf(_total_extrait / DESTRUCTION_COBALT_TARGET, 0.0, 1.0)
	game_state_changed.emit()
