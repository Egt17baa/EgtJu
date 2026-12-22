class_name GameSession
extends Node
## One player's game: creates the drones, applies damage and score, and starts and
## ends it. Main calls restart() once everything is listening. The drones and the
## shots are its children. Place it after the player, the vortex and the debris.

signal enemy_killed(position: Vector3, gained: int, last_of_wave: bool)
## hurt_cause and hurt_from say more about it.
signal player_hurt(amount: float)
signal wave_started(n: int)
signal game_over(score: int, best: int)
## Everything is back at the start. The first wave_started comes next, or with begin().
signal restarted
signal pause_changed(paused: bool)
signal drone_spawned(drone: Drone)
signal shot_fired(projectile: Projectile)

enum HurtCause { NONE, SHOT, OVERLOAD }

const KILL_POINTS: int = 100
## A larger one can only come from a broken file.
const MAX_RECORD: int = 1_000_000_000
const SHOT_DAMAGE: float = 10.0
const SCRAP_PER_DRONE: int = 2
## Drones come down from here.
const SPAWN_HEIGHT: float = 14.0
const SPAWN_MIN_DISTANCE: float = 13.0
const SPAWN_MAX_DISTANCE: float = 26.0
const SPAWN_MARGIN: float = 3.0
const SPAWN_ATTEMPTS: int = 24

@export var arena: Arena
@export var player: Player
@export var vortex: Vortex
@export var spawner: DebrisSpawner

var health: HealthModel = HealthModel.new()
var score: ScoreModel = ScoreModel.new()
var director: WaveDirector = WaveDirector.new()
## Only live ones. The drones hold on to this same array.
var drones: Array[Drone] = []
var projectiles: Array[Projectile] = []
var is_over: bool = false
## Nothing happens while the loading screen hides the game, until begin().
var is_waiting: bool = false
var best: int = 0
var is_new_record: bool = false
## About the last player_hurt.
var hurt_cause: HurtCause = HurtCause.NONE
## Where the shot was fired from, or the player's position if it was the vortex.
var hurt_from: Vector3 = Vector3.ZERO
var record_path: String = "user://record.cfg"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	load_record()
	vortex.target_provider = _targets
	vortex.launched.connect(_on_launched)
	vortex.overloaded.connect(_on_overloaded)


func _physics_process(delta: float) -> void:
	if is_over or is_waiting:
		return
	health.tick(delta)
	# With nobody to hit, the combo waits: the break is as long as its window.
	if not drones.is_empty():
		score.tick(delta)
	var wave: int = director.wave
	if director.tick(delta, drones.size()) > 0:
		if director.wave != wave:
			wave_started.emit(director.wave)
		spawn_drone(_spawn_place())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_record()


## Works at any moment, also during a pause or after the end.
func restart() -> void:
	for node: Node in get_children():
		node.queue_free()
	drones.clear()
	projectiles.clear()
	vortex.release_all()
	# What was in the air belongs to the last game.
	for piece: Debris in Debris.active:
		piece.cancel_launch()
	health = HealthModel.new()
	score = ScoreModel.new()
	director = WaveDirector.new()
	is_over = false
	is_new_record = false
	hurt_cause = HurtCause.NONE
	player.intent = PlayerIntent.new()
	player.look_yaw = 0.0
	player.look_pitch = Player.START_PITCH
	player.teleport(Vector3.ZERO)
	Engine.time_scale = 1.0
	set_paused(false)
	restarted.emit()
	if not is_waiting:
		wave_started.emit(director.wave)


## Ends the wait: now the player can see the game.
func begin() -> void:
	is_waiting = false
	wave_started.emit(director.wave)


func toggle_pause() -> void:
	set_paused(not get_tree().paused)


## There is nothing to pause once the game is over.
func set_paused(paused: bool) -> void:
	if get_tree().paused == paused or (paused and is_over):
		return
	if paused:
		# The game may be closed, or restarted, from here.
		_save_record()
	get_tree().paused = paused
	pause_changed.emit(paused)


func spawn_drone(at: Vector3) -> Drone:
	var drone: Drone = Drone.new()
	drone.player = player
	drone.flock = drones
	drone.can_fire = not is_over
	drone.position = at
	drone.died.connect(_on_drone_died)
	drone.fired.connect(fire)
	add_child(drone)
	drones.append(drone)
	drone_spawned.emit(drone)
	return drone


func fire(from: Vector3, direction: Vector3) -> Projectile:
	var projectile: Projectile = Projectile.create(from, direction, vortex)
	projectile.reached_player.connect(_on_shot_arrived)
	projectile.tree_exiting.connect(_on_projectile_exiting.bind(projectile))
	projectiles.append(projectile)
	add_child(projectile)
	shot_fired.emit(projectile)
	return projectile


## Any file that is missing, broken or absurd counts as no record.
func load_record() -> void:
	best = 0
	var file: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(record_path) or file.load(record_path) != OK:
		return
	var saved: Variant = file.get_value("record", "score", 0)
	if saved is int and saved > 0 and saved <= MAX_RECORD:
		best = saved


func _save_record() -> void:
	if score.score <= best:
		return
	best = score.score
	is_new_record = true
	var file: ConfigFile = ConfigFile.new()
	file.set_value("record", "score", best)
	var error: Error = file.save(record_path)
	if error != OK:
		push_warning("Could not save the record: %s" % error_string(error))


func _hurt(amount: float, cause: HurtCause, from: Vector3) -> void:
	# The burst is the price of the overload: a shot just before does not avoid it.
	if is_over or not health.damage(amount, cause == HurtCause.OVERLOAD):
		return
	hurt_cause = cause
	hurt_from = from
	score.break_combo()
	player_hurt.emit(amount)
	if health.is_dead():
		_end()


func _end() -> void:
	is_over = true
	for drone: Drone in drones:
		drone.can_fire = false
	vortex.release_all()
	_save_record()
	game_over.emit(score.score, best)


func _spawn_place() -> Vector3:
	var place: Vector3 = Vector3.ZERO
	for attempt: int in SPAWN_ATTEMPTS:
		place = arena.random_point(_rng, SPAWN_MARGIN)
		var distance: float = place.distance_to(player.global_position)
		if distance >= SPAWN_MIN_DISTANCE and distance <= SPAWN_MAX_DISTANCE:
			break
	return place + Vector3.UP * SPAWN_HEIGHT


func _targets() -> Array[Node3D]:
	var targets: Array[Node3D] = []
	targets.assign(drones)
	return targets


func _on_launched(piece: Debris) -> void:
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


func _on_impacted(piece: Debris, target: Node3D, _position: Vector3) -> void:
	var drone: Drone = target as Drone
	if drone != null and not is_over:
		drone.hit(piece.damage, piece.global_position)


func _on_drone_died(drone: Drone, position: Vector3) -> void:
	var is_last: bool = director.is_last_enemy(drones.size())
	drones.erase(drone)
	for i: int in SCRAP_PER_DRONE:
		# Later: on a full roof it frees a piece, maybe the one now calling us.
		spawner.spawn_scrap.call_deferred(position)
	enemy_killed.emit(position, score.register_kill(KILL_POINTS), is_last)


func _on_shot_arrived(projectile: Projectile) -> void:
	if not is_over and projectile in projectiles and not vortex.try_shield():
		_hurt(SHOT_DAMAGE, HurtCause.SHOT, projectile.origin)


func _on_projectile_exiting(projectile: Projectile) -> void:
	projectiles.erase(projectile)


func _on_overloaded(position: Vector3) -> void:
	_hurt(VortexModel.OVERLOAD_DAMAGE, HurtCause.OVERLOAD, position)
