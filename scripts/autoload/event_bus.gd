extends Node

## Bus d'événements global découplé (Autoload: EventBus).
## Relie le combat, la vie, les armes, le cycle jour/nuit, les gardes,
## les miradors, les mobs nocturnes et le HUD sans couplage direct des .tscn.

signal player_health_changed(current: float, maximum: float)
signal player_damaged(amount: float, source: Node)
signal player_died(killer: Node)
signal player_arrested(guard: Node)
signal weapon_state_changed(weapon_data: WeaponData, is_drawn: bool)
signal day_night_changed(is_night: bool)
signal time_of_day_updated(hour_24: float, is_night: bool)
signal guard_alert_changed(level: int, message: String)
signal mob_killed(mob: Node, killer: Node)
signal combat_feedback(message: String, is_warning: bool)
