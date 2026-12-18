class_name SecurityAndMobManager
extends Node3D

## Orchestre les gardes de jour, l'occupation nocturne des miradors et le spawn/despawn
## des créatures nocturnes sur la plaine, en réaction au cycle Jour/Nuit (EventBus).

const GUARD_SCENE: PackedScene = preload("res://scenes/entities/guard.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/entities/watchtower.tscn")
const NIGHT_MOB_SCENE: PackedScene = preload("res://scenes/entities/night_mob.tscn")

const MAX_NIGHT_MOBS: int = 6
const MOB_SPAWN_INTERVAL: float = 4.5
const ALERT_POLL_INTERVAL: float = 0.15

var _terrain: TerrainManager
var _player: Node3D
var _is_night: bool = false
var _paused: bool = true

var _guards: Array[Guard] = []
var _watchtowers: Array[Watchtower] = []
var _night_mobs: Array[NightMob] = []

var _mob_spawn_timer: float = 0.0
var _alert_poll_timer: float = 0.0
var _last_alert_level: int = -1
var _last_alert_msg: String = ""


func setup(terrain_ref: TerrainManager, player_ref: Node3D, initial_is_night: bool = false) -> void:
	_terrain = terrain_ref
	_player = player_ref
	_is_night = initial_is_night

	_spawn_watchtowers()
	_spawn_guards()

	if not EventBus.day_night_changed.is_connected(_on_day_night_changed):
		EventBus.day_night_changed.connect(_on_day_night_changed)
	if not EventBus.player_arrested.is_connected(_on_player_arrested_or_died):
		EventBus.player_arrested.connect(_on_player_arrested_or_died)
	if not EventBus.player_died.is_connected(_on_player_arrested_or_died):
		EventBus.player_died.connect(_on_player_arrested_or_died)

	_apply_day_night_state(_is_night)


func set_paused(paused: bool) -> void:
	_paused = paused
	for g: Guard in _guards:
		if is_instance_valid(g):
			g.set_paused(paused)
	for wt: Watchtower in _watchtowers:
		if is_instance_valid(wt):
			wt.set_paused(paused)
	for m: NightMob in _night_mobs:
		if is_instance_valid(m):
			m.set_paused(paused)


func reset_all() -> void:
	_despawn_all_mobs()
	for g: Guard in _guards:
		if is_instance_valid(g):
			g.reset_alert()
	_is_night = false
	_apply_day_night_state(false)
	_emit_alert_if_changed(0, "")


func _process(delta: float) -> void:
	if _paused:
		return

	if _is_night:
		_cleanup_dead_mobs()
		_mob_spawn_timer -= delta
		if _mob_spawn_timer <= 0.0:
			_mob_spawn_timer = MOB_SPAWN_INTERVAL
			if _night_mobs.size() < MAX_NIGHT_MOBS:
				_spawn_one_night_mob()

	_alert_poll_timer -= delta
	if _alert_poll_timer <= 0.0:
		_alert_poll_timer = ALERT_POLL_INTERVAL
		_poll_alert_state()


func _on_day_night_changed(now_night: bool) -> void:
	_is_night = now_night
	_apply_day_night_state(now_night)


func _on_player_arrested_or_died(_actor: Node) -> void:
	for g: Guard in _guards:
		if is_instance_valid(g):
			g.reset_alert()
	_emit_alert_if_changed(0, "")


func _apply_day_night_state(night: bool) -> void:
	for g: Guard in _guards:
		if is_instance_valid(g):
			g.set_patrol_active(not night)
	for wt: Watchtower in _watchtowers:
		if is_instance_valid(wt):
			wt.set_night_active(night)

	if night:
		_spawn_initial_night_wave()
		_mob_spawn_timer = MOB_SPAWN_INTERVAL
	else:
		_despawn_all_mobs()
	_poll_alert_state()


func _spawn_watchtowers() -> void:
	# 4 miradors stratégiques dominant la plaine et le parvis (visibles dès la surface)
	var specs: Array[Dictionary] = [
		{"pos": Vector2(-22.0, -42.0), "aim": Vector2(0.0, -24.0), "arc": 50.0, "speed": 0.44, "phase": 0.0},
		{"pos": Vector2( 22.0, -42.0), "aim": Vector2(0.0, -24.0), "arc": 50.0, "speed": 0.40, "phase": 1.6},
		{"pos": Vector2(-26.0,  14.0), "aim": Vector2(0.0,  -4.0), "arc": 54.0, "speed": 0.38, "phase": 3.1},
		{"pos": Vector2( 26.0,  14.0), "aim": Vector2(0.0,  -4.0), "arc": 54.0, "speed": 0.46, "phase": 4.7},
	]
	for i: int in range(specs.size()):
		var sp: Dictionary = specs[i]
		var p2: Vector2 = sp["pos"] as Vector2
		var aim2: Vector2 = sp["aim"] as Vector2
		var ground_y: float = _terrain.get_surface_height(p2.x, p2.y) if _terrain != null else 0.0

		var tower: Watchtower = WATCHTOWER_SCENE.instantiate() as Watchtower
		tower.name = "Watchtower_%d" % (i + 1)
		add_child(tower)
		tower.global_position = Vector3(p2.x, ground_y - 0.15, p2.y)

		var aim_dir: Vector3 = Vector3(aim2.x - p2.x, 0.0, aim2.y - p2.y).normalized()
		var base_yaw: float = atan2(-aim_dir.x, -aim_dir.z)
		tower.setup(_player, base_yaw, float(sp["arc"]), float(sp["speed"]), float(sp["phase"]))
		tower.set_paused(_paused)
		_watchtowers.append(tower)


func _spawn_guards() -> void:
	var routes: Array[Array] = [
		# Route 1 : Parvis & secteur Nord (proche du spawn pour repérage immédiat de jour)
		[
			Vector3(-12.0, 0.0, -33.0),
			Vector3( 12.0, 0.0, -33.0),
			Vector3( 16.0, 0.0, -19.0),
			Vector3(-16.0, 0.0, -19.0),
		],
		# Route 2 : Plaine Ouest
		[
			Vector3(-30.0, 0.0, -24.0),
			Vector3(-10.0, 0.0,  -8.0),
			Vector3(-28.0, 0.0,  14.0),
			Vector3(-36.0, 0.0,  -4.0),
		],
		# Route 3 : Plaine Est
		[
			Vector3( 30.0, 0.0, -24.0),
			Vector3( 10.0, 0.0,  -8.0),
			Vector3( 28.0, 0.0,  14.0),
			Vector3( 36.0, 0.0,  -4.0),
		],
	]

	for i: int in range(routes.size()):
		var raw_pts: Array = routes[i]
		var wps: Array[Vector3] = []
		for pt: Vector3 in raw_pts:
			var y: float = _terrain.get_surface_height(pt.x, pt.z) + 0.12 if _terrain != null else 0.12
			wps.append(Vector3(pt.x, y, pt.z))

		var guard: Guard = GUARD_SCENE.instantiate() as Guard
		guard.name = "Guard_%d" % (i + 1)
		add_child(guard)
		guard.setup(wps, _player, _terrain)
		guard.set_paused(_paused)
		_guards.append(guard)


func _spawn_initial_night_wave() -> void:
	_cleanup_dead_mobs()
	while _night_mobs.size() < 4:
		if not _spawn_one_night_mob():
			break


func _spawn_one_night_mob() -> bool:
	if not is_instance_valid(_player) or _terrain == null:
		return false
	var lim: float = GameConfig.PLAYABLE_HALF_EXTENT - 6.0
	var spawn_pos: Vector3 = Vector3.ZERO
	var found: bool = false

	for _attempt: int in range(14):
		var ang: float = randf() * TAU
		var dist: float = randf_range(14.0, 34.0)
		var sx: float = clampf(_player.global_position.x + cos(ang) * dist, -lim, lim)
		var sz: float = clampf(_player.global_position.z + sin(ang) * dist, -lim, lim)
		var d_chute: float = Vector2(sx - GameConfig.CHUTE_FORECOURT_CENTER.x, sz - GameConfig.CHUTE_FORECOURT_CENTER.z).length()
		var d_player: float = Vector2(sx - _player.global_position.x, sz - _player.global_position.z).length()
		if d_chute > GameConfig.CHUTE_PROTECTED_RADIUS + 4.0 and d_player >= 12.0:
			var sy: float = _terrain.get_surface_height(sx, sz) + 0.25
			spawn_pos = Vector3(sx, sy, sz)
			found = true
			break

	if not found:
		var fx: float = randf_range(-20.0, 20.0)
		var fz: float = randf_range(-10.0, 24.0)
		spawn_pos = Vector3(fx, _terrain.get_surface_height(fx, fz) + 0.25, fz)

	var mob: NightMob = NIGHT_MOB_SCENE.instantiate() as NightMob
	add_child(mob)
	mob.global_position = spawn_pos
	mob.setup(_player, _terrain)
	mob.set_paused(_paused)
	_night_mobs.append(mob)
	return true


func _cleanup_dead_mobs() -> void:
	var idx: int = _night_mobs.size() - 1
	while idx >= 0:
		if not is_instance_valid(_night_mobs[idx]):
			_night_mobs.remove_at(idx)
		idx -= 1


func _despawn_all_mobs() -> void:
	for mob: NightMob in _night_mobs:
		if is_instance_valid(mob):
			mob.queue_free()
	_night_mobs.clear()


func _poll_alert_state() -> void:
	var alert_level: int = 0
	var alert_msg: String = ""

	for wt: Watchtower in _watchtowers:
		if is_instance_valid(wt) and wt.is_alerted():
			alert_level = 2
			alert_msg = "MIRADOR VERROUILLÉ — Rengainez [H] ou mettez-vous à couvert !"
			break

	if alert_level == 0:
		for g: Guard in _guards:
			if is_instance_valid(g) and g.is_chasing():
				alert_level = 1
				alert_msg = "GARDE EN POURSUITE — Rengainez [H] et échappez-vous !"
				break

	_emit_alert_if_changed(alert_level, alert_msg)


func _emit_alert_if_changed(level: int, msg: String) -> void:
	if level == _last_alert_level and msg == _last_alert_msg:
		return
	_last_alert_level = level
	_last_alert_msg = msg
	EventBus.guard_alert_changed.emit(level, msg)
