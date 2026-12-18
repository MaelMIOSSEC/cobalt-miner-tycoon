class_name HealthComponent
extends Node

## Composant de vie réutilisable (joueur et mobs).
## Gère les PV courants/max, la fenêtre d'invulnérabilité optionnelle,
## les dégâts, les soins et la mort via signaux strictement typés.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, attacker: Node)
signal died(killer: Node)

@export var max_health: float = 100.0
@export var invulnerability_duration: float = 0.0

var current_health: float = 100.0
var is_dead: bool = false

var _invuln_timer: float = 0.0


func _ready() -> void:
	max_health = maxf(1.0, max_health)
	current_health = clampf(current_health, 0.0, max_health)
	if current_health <= 0.0 and not is_dead:
		current_health = max_health


func _process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)


func initialize(new_max: float = -1.0) -> void:
	if new_max > 0.0:
		max_health = new_max
	current_health = max_health
	is_dead = false
	_invuln_timer = 0.0
	health_changed.emit(current_health, max_health)


func apply_damage(amount: float, attacker: Node = null) -> float:
	if is_dead or amount <= 0.0 or _invuln_timer > 0.0:
		return 0.0
	var prev: float = current_health
	current_health = maxf(0.0, current_health - amount)
	var dealt: float = prev - current_health
	if dealt <= 0.0:
		return 0.0
	if invulnerability_duration > 0.0:
		_invuln_timer = invulnerability_duration
	damaged.emit(dealt, attacker)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		is_dead = true
		died.emit(attacker)
	return dealt


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	var prev: float = current_health
	current_health = minf(max_health, current_health + amount)
	if not is_equal_approx(prev, current_health):
		health_changed.emit(current_health, max_health)


func reset_full() -> void:
	is_dead = false
	_invuln_timer = 0.0
	current_health = max_health
	health_changed.emit(current_health, max_health)


func get_health_ratio() -> float:
	return clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
