class_name DayNightManager
extends Node

## Cycle Jour/Nuit léger (0.0 .. 1.0 représentant 00h00 .. 24h00).
## Pilote les transitions de luminosité dans LightingManager et notifie
## EventBus (day_night_changed, time_of_day_updated) pour les gardes, miradors et mobs.

const DAWN_START: float = 0.22
const DAWN_END: float = 0.28
const DUSK_START: float = 0.74
const DUSK_END: float = 0.80
const NIGHT_START: float = 0.78
const NIGHT_END: float = 0.25

@export var day_cycle_duration: float = 180.0 # 3 minutes par cycle complet

var time_of_day: float = 0.36 # Démarre vers 08h38 (plein jour)
var is_night: bool = false
var is_paused: bool = true

var _ui_emit_accum: float = 0.0


func _ready() -> void:
	is_night = _compute_is_night(time_of_day)
	EventBus.day_night_changed.emit(is_night)
	EventBus.time_of_day_updated.emit(get_hour_24(), is_night)


func _process(delta: float) -> void:
	if is_paused or day_cycle_duration <= 0.1:
		return

	time_of_day = fposmod(time_of_day + delta / day_cycle_duration, 1.0)
	var now_night: bool = _compute_is_night(time_of_day)
	if now_night != is_night:
		is_night = now_night
		EventBus.day_night_changed.emit(is_night)
		if is_night:
			EventBus.combat_feedback.emit("La nuit tombe : les gardes montent aux miradors et les créatures sortent !", true)
		else:
			EventBus.combat_feedback.emit("Le jour se lève : les gardes reprennent leurs patrouilles au sol.", false)

	_ui_emit_accum += delta
	if _ui_emit_accum >= 0.25:
		_ui_emit_accum = 0.0
		EventBus.time_of_day_updated.emit(get_hour_24(), is_night)


func set_paused(paused: bool) -> void:
	is_paused = paused


func reset_to_morning() -> void:
	time_of_day = 0.36
	var was_night: bool = is_night
	is_night = false
	if was_night:
		EventBus.day_night_changed.emit(false)
	EventBus.time_of_day_updated.emit(get_hour_24(), is_night)


func toggle_day_night_instant() -> void:
	if is_night:
		time_of_day = 0.38 # 09h07
		is_night = false
		EventBus.day_night_changed.emit(false)
		EventBus.time_of_day_updated.emit(get_hour_24(), false)
		EventBus.combat_feedback.emit("Cycle basculé sur JOUR (09:07) — Gardes en patrouille.", false)
	else:
		time_of_day = 0.86 # 20h38
		is_night = true
		EventBus.day_night_changed.emit(true)
		EventBus.time_of_day_updated.emit(get_hour_24(), true)
		EventBus.combat_feedback.emit("Cycle basculé sur NUIT (20:38) — Miradors & mobs nocturnes actifs !", true)


func get_hour_24() -> float:
	return time_of_day * 24.0


func get_night_factor() -> float:
	if time_of_day >= DUSK_END or time_of_day <= DAWN_START:
		return 1.0
	if time_of_day >= DAWN_END and time_of_day <= DUSK_START:
		return 0.0
	if time_of_day > DUSK_START and time_of_day < DUSK_END:
		return smoothstep(DUSK_START, DUSK_END, time_of_day)
	return 1.0 - smoothstep(DAWN_START, DAWN_END, time_of_day)


func get_sun_pitch_deg() -> float:
	var nf: float = get_night_factor()
	if nf >= 0.99:
		return -42.0
	var day_progress: float = clampf((time_of_day - DAWN_START) / maxf(0.01, DUSK_END - DAWN_START), 0.0, 1.0)
	var arc: float = sin(day_progress * PI)
	return lerpf(-16.0, -54.0, arc)


func _compute_is_night(t: float) -> bool:
	return t >= NIGHT_START or t < NIGHT_END
