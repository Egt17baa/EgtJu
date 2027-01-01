class_name GameSession
extends Node
## One player's game: creates the enemies, applies damage and score, and starts and
## ends it. Main calls restart() once everything is listening. The enemies, the shots
## and the marks on the floor are its children, and the last two are used again and
## again. Place it after the player, the vortex and the debris.

signal enemy_killed(position: Vector3, gained: int, last_of_wave: bool)
## hurt_cause and hurt_from say more about it.
signal player_hurt(amount: float)
signal wave_started(n: int)
signal game_over(score: int, best: int)
## Everything is back at the start. In the endless mode, the first
## wave_started comes next.
signal restarted
signal pause_changed(paused: bool)
## Of the endless mode: nobody is left, and its break begins.
signal wave_cleared(wave: int)
signal enemy_spawned(enemy: Enemy)
## Of the endless mode: that enemy comes down over that point of the floor. is_unseen: from
## where the player does not look. Right after the one before.
signal arrived(enemy: Enemy, over: Vector3, is_unseen: bool)
signal shot_fired(projectile: Projectile)
## An impact hurt everything around it.
signal blasted(position: Vector3, radius: float)
## The floor burst there.
signal struck(position: Vector3, radius: float)
## Several enemies fell almost at once: how many so far.
signal multi_killed(count: int, position: Vector3)
## Something of the story makes a noise, which comes from nowhere in particular.
signal sounded(kind: StringName, volume_db: float, pitch: float)
## A piece starts to slide along the floor, that way.
signal scraped(position: Vector3, way: Vector3)
## Something heavy lands there. power: from 0 to 1.
signal thudded(position: Vector3, power: float)
## The dust of the floor goes that way, in m/s. amount: from 0 to 1.
signal dusted(position: Vector3, way: Vector3, amount: float)
## The story has changed something in the place.
signal acted(id: StringName)
## The arena is another one.
signal place_changed
## Something falls from above, and the floor tells where.
signal drop_aimed(at: Vector3, radius: float, seconds: float, damage: float)

enum HurtCause { NONE, SHOT, OVERLOAD, STRIKE }

const KILL_POINTS: int = 100
## A larger one can only come from a broken file.
const MAX_RECORD: int = 1_000_000_000
const SHOT_DAMAGE: float = 10.0
const SCRAP_PER_ENEMY: int = 2
## And heavy pieces, this far around where it broke.
const BOSS_SCRAP: int = 8
const BOSS_LOOT: Array[Debris.Kind] = [Debris.Kind.CARGO, Debris.Kind.BARREL, Debris.Kind.CAR, Debris.Kind.BARREL]
const BOSS_LOOT_RING: float = 2.2
## Enemies come down from here, or from under the ceiling.
const SPAWN_HEIGHT: float = 14.0
const SPAWN_MIN_DISTANCE: float = 13.0
const SPAWN_MAX_DISTANCE: float = 26.0
## At least so far where there is no room for more.
const SPAWN_SMALL_ROOM: float = 6.5
const SPAWN_MARGIN: float = 3.0
const SPAWN_ATTEMPTS: int = 24
const SETTLE_TICKS: int = 3
const SPAWN_AHEAD: float = 9.0
## Kills no further apart than this count as one stroke.
const MULTI_KILL_SECONDS: float = 0.7
## Shots and red circles made in advance: more than there can be at once.
const SHOTS: int = 72
const ZONES: int = 12
## In front of the player, for the post of the guardian where the level does not say.
const POST_DISTANCE: float = 19.0
## During the fight with the guardian there is always this much to launch close by. When
## there is less, scrap falls from above.
const SUPPLY_MASS: float = 30.0
const SUPPLY_RADIUS: float = 11.0
const SUPPLY_SECONDS: float = 0.7
const SUPPLY_HEIGHT: float = 8.0
## How far whoever is caught between solid things is taken, and how high nothing may be in between.
const FREE_REACH: float = 8.0
const FREE_EYE: float = 1.6

@export var arena: Place
@export var player: Player
@export var vortex: Vortex
@export var spawner: DebrisSpawner

var health: HealthModel = HealthModel.new()
var score: ScoreModel = ScoreModel.new()
var director: WaveDirector = WaveDirector.new()
## Of the fight that is going on, or of the whole run in the endless mode; see take_difficulty().
var difficulty: Difficulty = Difficulty.new()
## Only live ones. The enemies hold on to this same array.
var enemies: Array[Enemy] = []
## Only the ones in the air.
var projectiles: Array[Projectile] = []
## The boss, also before its fight and after its fall. Null if it is not here.
var guardian: Guardian
var is_over: bool = false
## Nothing happens while the loading screen hides the game, nor
## behind the main menu.
var is_waiting: bool = false
## The pause that they asked for, with its menu.
var is_paused: bool = false
## Everything has stopped for an answer. There can be a pause on top of it.
var is_held: bool = false
## With its own waves, and a record. In the campaign, others ask for the enemies.
var is_endless: bool = true
## Of the endless mode: the player goes from one place to the next one. Nobody comes, and
## nothing hurts.
var is_crossing: bool = false
## Outside the combats of the campaign nothing hurts the player.
var is_harmless: bool = false
## Where the camera looks with one hand while there are no enemies, instead of where they
## walk. Vector3.INF for nowhere, as after a restart or in another place.
var point_of_interest: Vector3 = Vector3.INF
## How much the whole place trembles, all the time, from 0 to 1. Only for show.
var rumble: float = 0.0
## There is always something to launch close by, as with a boss. See _supply().
var is_supplied: bool = false
## Enemies of this wave of the campaign that have not appeared yet.
var reserves: int = 0
## The record in the level of this game.
var best: int:
	get:
		return _records[difficulty.level]
	set(value):
		_records[difficulty.level] = value
var is_new_record: bool = false
## About the last player_hurt.
var hurt_cause: HurtCause = HurtCause.NONE
## Where the shot was fired from, or the player's position if it was the vortex.
var hurt_from: Vector3 = Vector3.ZERO
## Of the endless mode.
var arrivals: Arrivals = Arrivals.new()
var record_path: String = "user://record.cfg"

## By level. The one that there was before the levels is that of MEDIUM.
var _records: Array[int] = [0, 0, 0, 0, 0]
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _place: StringName = Place.resolve(&"")
## What an impact does around it: how far, and which part of its damage.
var _blast_radius: float = 0.0
var _blast_ratio: float = 0.0
var _shots: Array[Projectile] = []
var _zones: Array[StrikeZone] = []
## Where the walkers and the guardian fit. Made when it is first needed in each place.
var _ground: WalkGrid
## From where, if it is not from where the player starts. See survey_from().
var _ground_from: Vector3 = Vector3.INF
var _guardian_ground: WalkGrid
var _boss_ground: WalkGrid
## Ticks until the physics knows the new place.
var _settling: int = SETTLE_TICKS
var _multi_kill: int = 0
var _multi_kill_time: float = 0.0
var _supply_time: float = 0.0


func _ready() -> void:
	_rng.seed = randi()
	load_record()
	vortex.target_provider = _targets
	vortex.launched.connect(_on_launched)
	vortex.overloaded.connect(_on_overloaded)
	player.collision_mask |= Enemy.LAYER_BULK
	player.wedged.connect(_free_player)
	for i: int in SHOTS:
		var shot: Projectile = Projectile.new()
		shot.vortex = vortex
		shot.stop()
		shot.reached_player.connect(_on_shot_arrived)
		shot.expired.connect(_on_shot_expired.bind(shot))
		_shots.append(shot)
		add_child(shot)
	for i: int in ZONES:
		var zone: StrikeZone = StrikeZone.new()
		zone.struck.connect(_on_zone_struck)
		_zones.append(zone)
		add_child(zone)


func _physics_process(delta: float) -> void:
	player.show_health(health.current / HealthModel.MAX)
	_settling -= 1
	if _settling == 0:
		# Now, behind the title, and not when the first enemy comes. Nor from before, if somebody
		# asked too early.
		_ground = null
		ground()
	if is_over or is_waiting:
		return
	health.tick(delta)
	_multi_kill_time -= delta
	_supply(delta)
	if not is_endless:
		return
	_look_for_the_unseen()
	if _boss_ground == null and _settling < 0:
		# Now, and not in the middle of the fight.
		boss_ground()
	if is_crossing:
		return
	# With nobody to hit, the combo waits: the break is as long as its window.
	if not enemies.is_empty():
		score.tick(delta)
	var wave: int = director.wave
	var cleared: int = director.cleared
	if director.tick(delta, enemies.size(), _count_walkers(), _count_specials()) > 0:
		if director.wave != wave:
			wave_started.emit(director.wave)
		spawn_enemy(director.next_kind)
	if director.cleared != cleared:
		wave_cleared.emit(director.cleared)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_record()


## Something of the story happens in the place where the game is.
func begin_act(id: StringName) -> void:
	arena.begin_act(id)
	acted.emit(id)


## Goes to a level of the story. Does nothing if it is the place where the game is.
## Restart after it, or place the player.
func go_to(level: StringName) -> void:
	if Place.resolve(level) == _place:
		return
	_change_place(level)
	spawner.restock()
	place_changed.emit()


## The same in the middle of a run of the endless mode, which goes on there: the player is
## already at its start when the rest is placed.
func cross_to(level: StringName) -> void:
	_change_place(level)
	place_player()
	spawner.restock()
	place_changed.emit()


## If everybody knows the place where the game is, and nothing slow is still to come.
func is_place_ready() -> bool:
	return _settling < 0 and _boss_ground != null


func _change_place(level: StringName) -> void:
	_place = Place.resolve(level)
	point_of_interest = Vector3.INF
	clear_enemies()
	dismiss_guardian()
	vortex.release_all()
	var next: Place = Place.create(level)
	next.name = arena.name
	var world: Node = arena.get_parent()
	var index: int = arena.get_index()
	# Out at once: two places must not share the physics nor the light of a frame.
	world.remove_child(arena)
	arena.queue_free()
	world.add_child(next)
	world.move_child(next, index)
	arena = next
	_ground = null
	_ground_from = Vector3.INF
	is_supplied = false
	_guardian_ground = null
	_boss_ground = null
	_settling = SETTLE_TICKS
	spawner.arena = next


func is_at(level: StringName) -> bool:
	return Place.resolve(level) == _place


## Gives the player what the upgrades are worth. Without any, the usual.
func equip(upgrades: UpgradeModel) -> void:
	vortex.model.capacity = upgrades.value(&"capacity")
	vortex.model.overload_seconds = upgrades.value(&"overload_seconds")
	vortex.model.shield_hits = int(upgrades.value(&"shield_hits"))
	vortex.model.launch_count = int(upgrades.value(&"launch_count"))
	vortex.pull_radius = upgrades.value(&"pull_radius")
	player.base_speed = upgrades.value(&"move_speed")
	_blast_radius = upgrades.value(&"blast_radius")
	_blast_ratio = upgrades.value(&"blast_ratio")


## Takes away every enemy and every shot. A guardian that is not fighting is part of the
## place.
func clear_enemies() -> void:
	for enemy: Enemy in enemies:
		enemy.queue_free()
		if enemy == guardian:
			guardian = null
	enemies.clear()
	for shot: Projectile in projectiles:
		shot.stop()
	projectiles.clear()
	_stop_strikes()
	reserves = 0


func place_player() -> void:
	var start: Transform3D = arena.player_start()
	player.intent = PlayerIntent.new()
	player.look_yaw = start.basis.get_euler().y
	player.look_pitch = Player.START_PITCH
	player.teleport(start.origin)


## Works at any moment, also during a pause or after the end.
func restart() -> void:
	point_of_interest = Vector3.INF
	is_crossing = false
	arena.forget()
	rumble = 0.0
	if arena is Reactor:
		(arena as Reactor).dim = 0.0
	clear_enemies()
	dismiss_guardian()
	vortex.release_all()
	# What was in the air belongs to the last game.
	for piece: Debris in Debris.active:
		piece.cancel_launch()
	if is_endless:
		take_difficulty()
	health = HealthModel.new()
	score = ScoreModel.new()
	director = WaveDirector.new()
	director.has_events = is_endless
	if is_endless:
		# The story does not touch the dice for it.
		director.run_seed = _rng.randi()
	is_over = false
	is_new_record = false
	hurt_cause = HurtCause.NONE
	place_player()
	RealTime.set_scale(1.0)
	hold(false)
	set_paused(false)
	# Whoever stopped it.
	get_tree().paused = false
	restarted.emit()
	if is_endless and not is_waiting:
		wave_started.emit(director.wave)


## A fight begins, or is tried again: from here to its end, it has the level of the settings.
func take_difficulty() -> void:
	difficulty = Difficulty.new(Settings.data.difficulty)


func toggle_pause() -> void:
	set_paused(not is_paused)


## There is nothing to pause once the game is over.
func set_paused(paused: bool) -> void:
	if is_paused == paused or (paused and is_over):
		return
	if paused:
		# The game may be closed, or restarted, from here.
		_save_record()
	is_paused = paused
	get_tree().paused = is_paused or is_held
	pause_changed.emit(paused)


## Stops everything, or lets it go on, without the menu of the pause.
func hold(is_on: bool) -> void:
	if is_held == is_on:
		return
	is_held = is_on
	get_tree().paused = is_paused or is_held


func spawn_drone(at: Vector3) -> Drone:
	return spawn_enemy(&"drone", at) as Drone


## kind: &"drone", &"gnat" (a drone of a swarm), &"walker", &"escort", &"hunter", &"sniper",
## &"miniboss" or &"guardian". The only function that knows what each one is. warning multiplies the time that they warn before each attack. Without a position,
## it chooses one.
func spawn_enemy(kind: StringName, at: Vector3 = Vector3.INF, warning: float = 1.0) -> Enemy:
	var enemy: Enemy
	# Before it is one of them.
	var is_sent: bool = at.is_finite() or kind == &"guardian"
	var place: Vector3 = at if is_sent else _boss_place() if kind == &"miniboss" \
			else _arrival_place(kind) if is_endless else _spawn_place()
	match kind:
		&"guardian":
			enemy = _call_guardian()
		&"walker":
			enemy = Walker.new()
		&"escort":
			enemy = Escort.new()
		&"hunter":
			enemy = Hunter.new()
		&"sniper":
			enemy = Sniper.new()
		&"miniboss":
			enemy = Miniboss.new()
			@warning_ignore("integer_division")
			(enemy as Miniboss).set_tier(director.wave / WaveDirector.BOSS_EVERY)
		&"gnat":
			enemy = Drone.new()
			(enemy as Drone).make_gnat()
		_:
			enemy = Drone.new()
	enemy.kind = kind
	enemy.warning = warning
	enemy.difficulty = difficulty
	enemy.can_fire = not is_over
	enemies.append(enemy)
	if enemy is Guardian:
		(enemy as Guardian).fight()
	else:
		_introduce(enemy, boss_ground() if enemy is Miniboss else ground())
		enemy.position = place
		if is_endless:
			enemy.return_grace = Arrivals.GRACE.x
			if not is_sent:
				enemy.grace = Arrivals.grace_of(Arrivals.angle_from(player, place))
		add_child(enemy)
	enemy_spawned.emit(enemy)
	if is_endless and not is_sent:
		arrived.emit(enemy, Vector3(place.x, arena.floor_height(place), place.z), enemy.grace > 0.0)
	return enemy


## A sentinel that neither attacks nor walks; see Walker.is_calm. at: a point of the floor.
## With is_enemy it is one of the enemies, and leaves with them: the crosshair helps to hit it.
## Otherwise nothing touches it, and whoever asked for it takes it away.
func create_calm(at: Vector3, is_enemy: bool) -> Walker:
	var walker: Walker = Walker.new()
	walker.is_calm = true
	walker.is_untouchable = not is_enemy
	_introduce(walker, ground() if is_enemy else null)
	walker.position = Vector3(at.x, Walker.CENTER, at.z)
	arena.clear_floor(at, Walker.PERSONAL_SPACE)
	if is_enemy:
		enemies.append(walker)
	add_child(walker)
	if is_enemy:
		enemy_spawned.emit(walker)
	return walker


## Shows the guardian out of its fight; see Guardian.stage(). It comes if it is not here.
func stage_guardian(pose: StringName) -> void:
	_call_guardian().stage(pose)


## Where they can walk in this place, from where the player starts. The physics must have seen it.
func ground() -> WalkGrid:
	if _ground == null or _ground.is_empty():
		_ground = _survey(_ground_from if _ground_from.is_finite() else arena.player_start().origin, Walker.CLEARANCE)
		for at: Vector3 in arena.high_places():
			_ground.add_high(at)
	return _ground


## Of the free places where they fit now, the nearest one that is seen from where they are caught, or else the nearest.
func _free_player() -> void:
	if arena == null or not is_settled() or ground().is_empty():
		return
	var from: Vector3 = player.global_position
	var near: Array[Vector3] = []
	for place: Vector3 in ground().free_places + ground().high_places:
		if place.distance_to(from) < FREE_REACH:
			near.append(place)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	near = near.filter(player.fits)
	for place: Vector3 in near:
		if ground().sees(from + Vector3.UP * FREE_EYE, place + Vector3.UP * FREE_EYE):
			player.come_out(place)
			return
	player.come_out(near[0] if not near.is_empty() else ground().nearest(from))


## What can be walked is another part of the place, from that point on: Vector3.INF for where the
## player starts. It is looked at when it is needed, once the physics knows about it.
func survey_from(at: Vector3) -> void:
	_ground_from = at
	_ground = null
	_settling = SETTLE_TICKS


## The physics knows this place, and with it where one can walk.
func is_settled() -> bool:
	return _settling <= 0


## The same for the miniboss, which needs more room.
func boss_ground() -> WalkGrid:
	if _boss_ground == null or _boss_ground.is_empty():
		_boss_ground = _survey(arena.player_start().origin, Miniboss.BOSS_CLEARANCE)
	return _boss_ground


func _boss_place() -> Vector3:
	if boss_ground().is_empty():
		return _spawn_place()
	var place: Vector3 = boss_ground().sample(_rng, player.global_position, SPAWN_MIN_DISTANCE, SPAWN_MAX_DISTANCE)
	if not place.is_finite():
		place = boss_ground().farthest(player.global_position)
	return Place.below_ceiling(arena, place, SPAWN_HEIGHT)


## weight: how large it is seen.
func fire(from: Vector3, direction: Vector3, weight: float = 1.0, damage: float = SHOT_DAMAGE,
		speed: float = Projectile.SPEED) -> Projectile:
	var free: int = _shots.find_custom(func(one: Projectile) -> bool: return not one.is_flying())
	# With all of them in the air, the oldest one starts again.
	var shot: Projectile = _shots[free] if free >= 0 else projectiles.pop_front()
	shot.weight = weight
	shot.damage = damage
	shot.speed = speed
	shot.launch(from, direction)
	projectiles.append(shot)
	shot_fired.emit(shot)
	return shot


func _on_enemy_fired(from: Vector3, direction: Vector3, enemy: Enemy) -> void:
	fire(from, direction, enemy.shot_weight, enemy.shot_damage, enemy.shot_speed)


func _on_rammed(from: Vector3, amount: float) -> void:
	_hurt(amount, HurtCause.STRIKE, from)


## The floor turns red there, and bursts.
func aim_strike(at: Vector3, radius: float, seconds: float, damage: float) -> StrikeZone:
	at.y = arena.floor_height(at)
	var free: int = _zones.find_custom(func(one: StrikeZone) -> bool: return not one.is_active())
	var zone: StrikeZone = _zones[maxi(free, 0)]
	zone.aim(at, radius, seconds, damage)
	return zone


## If something is about to burst that close to a point.
func is_strike_near(at: Vector3, reach: float) -> bool:
	return _zones.any(func(zone: StrikeZone) -> bool:
		return zone.is_active() and Vector2(at.x - zone.position.x, at.z - zone.position.z).length() < zone.radius + reach)


## Any file that is missing, broken or absurd counts as no record.
func load_record() -> void:
	var file: ConfigFile = SafeFile.read_config(record_path)
	for level: int in _records.size():
		var saved: Variant = file.get_value("record", _record_key(level), 0)
		_records[level] = saved if saved is int and saved > 0 and saved <= MAX_RECORD else 0


func record_of(level: int) -> int:
	return _records[level]


## Without any level, the one that earlier versions read and wrote.
static func _record_key(level: int) -> String:
	return "score" if level == Difficulty.Level.MEDIUM else "score_%d" % level


func _save_record() -> void:
	if not is_endless or score.score <= best:
		return
	best = score.score
	is_new_record = true
	var file: ConfigFile = ConfigFile.new()
	for level: int in _records.size():
		if _records[level] > 0:
			file.set_value("record", _record_key(level), _records[level])
	var error: Error = SafeFile.save(record_path, file.encode_to_text())
	if error != OK:
		push_warning("Could not save the record: %s" % error_string(error))


func _hurt(amount: float, cause: HurtCause, from: Vector3) -> void:
	# The overload is nobody else's doing.
	if cause != HurtCause.OVERLOAD:
		amount *= difficulty.damage
	# The burst is the price of the overload: a shot just before does not avoid it.
	if is_over or is_harmless or is_crossing or not health.damage(amount, cause == HurtCause.OVERLOAD):
		return
	hurt_cause = cause
	hurt_from = from
	if cause != HurtCause.OVERLOAD:
		player.shove(from)
	score.break_combo()
	player_hurt.emit(amount)
	if health.is_dead():
		_end()


## Hurts, but leaves the player at least that much health, even where nothing else hurts.
func graze(amount: float, least: float, from: Vector3) -> void:
	if is_over:
		return
	var taken: float = maxf(minf(amount, health.current - least), 0.0)
	health.damage(taken)
	hurt_cause = HurtCause.STRIKE
	hurt_from = from
	player_hurt.emit(taken)


func _end() -> void:
	is_over = true
	for enemy: Enemy in enemies:
		enemy.can_fire = false
	_stop_strikes()
	vortex.release_all()
	_save_record()
	game_over.emit(score.score, best)


## In the air, over somewhere that they can reach. Of a few, the one that the player sees
## best: they should be seen to arrive.
func _spawn_place() -> Vector3:
	var best: Vector3 = Vector3.INF
	var highest: float = -INF
	for attempt: int in SPAWN_ATTEMPTS:
		var place: Vector3 = ground().sample(_rng, player.global_position, SPAWN_MIN_DISTANCE, SPAWN_MAX_DISTANCE)
		if not place.is_finite():
			place = ground().sample(_rng, player.global_position, SPAWN_SMALL_ROOM, SPAWN_MIN_DISTANCE)
		if not place.is_finite():
			place = arena.random_point(_rng, SPAWN_MARGIN) if ground().is_empty() else ground().farthest(player.global_position)
		var merit: float = player.aim_direction().dot(player.global_position.direction_to(place)) * SPAWN_AHEAD
		for other: Enemy in enemies:
			merit -= maxf(SPAWN_AHEAD - other.global_position.distance_to(place), 0.0)
		merit += _rng.randf() * SPAWN_AHEAD
		if merit > highest:
			highest = merit
			best = place
		if attempt >= 5 and best.is_finite():
			break
	return Place.below_ceiling(arena, best, SPAWN_HEIGHT)


## In the air as well, from whichever side has its turn.
func _arrival_place(kind: StringName) -> Vector3:
	var place: Vector3 = arrivals.choose(_rng, ground(), player.global_position, enemies, kind)
	return Place.below_ceiling(arena, place, arrivals.height(_rng, kind)) if place.is_finite() else _spawn_place()


## Once the player has it in sight, whoever came from out of it has little left to wait.
func _look_for_the_unseen() -> void:
	for enemy: Enemy in enemies:
		if enemy.grace > Arrivals.SEEN_GRACE and enemy.sees_player \
				and Arrivals.angle_from(player, enemy.global_position) <= Arrivals.SEEN_ANGLE:
			enemy.grace = Arrivals.SEEN_GRACE


func _survey(from: Vector3, clearance: float) -> WalkGrid:
	return WalkGrid.new(arena.get_world_3d().direct_space_state, from, clearance, arena.climb)


## What every enemy needs to know.
func _introduce(enemy: Enemy, floor_plan: WalkGrid) -> void:
	enemy.player = player
	enemy.vortex = vortex
	enemy.flock = enemies
	enemy.ground = floor_plan
	enemy.rng = _rng
	enemy.died.connect(_on_enemy_died)
	enemy.fired.connect(_on_enemy_fired.bind(enemy))
	enemy.strike_aimed.connect(aim_strike)
	if enemy is Hunter:
		(enemy as Hunter).rammed.connect(_on_rammed)
	elif enemy is Sniper:
		(enemy as Sniper).glare = arena.glare()


func _call_guardian() -> Guardian:
	if guardian != null and not guardian.is_queued_for_deletion():
		if _guardian_ground.is_empty():
			# It came before the physics knew the place.
			_survey_guardian()
		return guardian
	guardian = Guardian.new()
	_introduce(guardian, null)
	guardian.staggered.connect(func(_at: Vector3) -> void: _stop_strikes())
	guardian.phase_changed.connect(_on_phase_changed)
	guardian.scene_post = Vector3(_post().x, 0.0, _post().z)
	guardian.scene_eye = arena.shot(&"guardian_down").origin
	_survey_guardian()
	add_child(guardian)
	guardian.stage(&"standing")
	return guardian


func _survey_guardian() -> void:
	_guardian_ground = _survey(_post(), Guardian.CLEARANCE)
	guardian.ground = _guardian_ground
	guardian.post = _guardian_ground.nearest(guardian.scene_post)


## The floor calms down: nothing bursts any more.
func _stop_strikes() -> void:
	for zone: StrikeZone in _zones:
		zone.stop()


## It is no longer part of the place.
func dismiss_guardian() -> void:
	if guardian != null:
		guardian.queue_free()
		guardian = null


## Where the camera of the story expects it once it has fallen; if the place says nothing,
## in front of where the player starts.
func _post() -> Vector3:
	var view: Transform3D = arena.shot(&"guardian_down")
	var ahead: Vector3 = -view.basis.z
	if view != Transform3D.IDENTITY and ahead.y < -0.05:
		return view.origin + ahead * ((1.0 - view.origin.y) / ahead.y)
	var start: Transform3D = arena.player_start()
	return start.origin - start.basis.z * POST_DISTANCE


## The guardian can take a while: there must be something to launch at it.
func _supply(delta: float) -> void:
	var is_boss_here: bool = (guardian != null and guardian in enemies) \
			or enemies.any(func(enemy: Enemy) -> bool: return enemy is Miniboss)
	if not (is_boss_here or is_supplied) or not is_settled():
		return
	_supply_time -= delta
	if _supply_time > 0.0:
		return
	_supply_time = SUPPLY_SECONDS
	var mass: float = 0.0
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LAUNCHED \
				and piece.global_position.distance_to(player.global_position) < SUPPLY_RADIUS:
			mass += piece.mass_value
	if mass < SUPPLY_MASS:
		_drop_scrap()


func _drop_scrap() -> void:
	var place: Vector3 = ground().sample(_rng, player.global_position, 3.0, SUPPLY_RADIUS * 0.7)
	if place.is_finite():
		spawner.spawn_scrap(Place.below_ceiling(arena, place, SUPPLY_HEIGHT))


func _count_walkers() -> int:
	var count: int = 0
	for enemy: Enemy in enemies:
		if enemy is Walker:
			count += 1
	return count


func _count_specials() -> Dictionary:
	var count: Dictionary = {}
	for enemy: Enemy in enemies:
		var kind: StringName = &"escort" if enemy is Escort else &"hunter" if enemy is Hunter \
				else &"sniper" if enemy is Sniper else &""
		if kind != &"":
			count[kind] = count.get(kind, 0) + 1
	return count


func _targets() -> Array[Node3D]:
	var targets: Array[Node3D] = []
	var is_helped: bool = Settings.data.is_one_handed()
	for enemy: Enemy in enemies:
		if not is_helped or hanging_over(enemy) == null:
			targets.append(enemy.aim_node())
	for one: HangingLoad in HangingLoad.active:
		if one.session == self and enemies.any(one.is_ready_for):
			targets.append(one.aim_node())
	return targets


## What hangs over an enemy, in sight and ready to be dropped on it, or null.
func hanging_over(enemy: Enemy) -> HangingLoad:
	for one: HangingLoad in HangingLoad.active:
		if one.session == self and one.is_offered_to(enemy) and vortex.is_in_sight(CameraRig.aim_origin(player), one.aim_node()):
			return one
	return null


func _on_launched(piece: Debris) -> void:
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


func _on_impacted(piece: Debris, target: Node3D, position: Vector3) -> void:
	var hanging: HangingLoad = HangingLoad.of(target)
	if hanging != null and not is_over:
		hanging.drop()
	var enemy: Enemy = Enemy.of(target)
	if enemy == null or is_over:
		return
	# Before the hit: afterwards it may be gone.
	var is_real: bool = enemy in enemies
	var held: Escort = Escort.cover_of(enemies, enemy, piece.global_position)
	enemy.is_heavy_blow = Escort.breaks(piece)
	enemy.hit(piece.damage, piece.global_position, position)
	enemy.is_heavy_blow = false
	if enemy is Guardian and is_real:
		# It crushes whatever is thrown at it: otherwise it would bounce back to the
		# glove of who stands next to it, again and again.
		piece.queue_free()
	# What a whole dome stops does not burst behind it.
	if _blast_radius > 0.0 and is_real and (held == null or not held.is_up()):
		_blast(enemy, position, _blast_radius, piece.damage * _blast_ratio)


## Hurts those around a hit. The one of a hit never causes another; the end of a walker may,
## if it takes the next one with it.
func _blast(hit: Enemy, at: Vector3, radius: float, damage: float) -> void:
	for other: Enemy in enemies.duplicate() as Array[Enemy]:
		if other != hit and other in enemies and other.global_position.distance_to(at) <= radius:
			other.hit(damage, at)
	blasted.emit(at, radius)


func _on_enemy_died(enemy: Enemy, position: Vector3) -> void:
	var is_last: bool = director.is_last_enemy(enemies.size()) if is_endless \
			else reserves == 0 and enemies.size() == 1
	enemies.erase(enemy)
	if enemy is Miniboss:
		for i: int in BOSS_LOOT.size():
			var around: Vector3 = Vector3(BOSS_LOOT_RING, 0.0, 0.0).rotated(Vector3.UP, TAU * i / BOSS_LOOT.size())
			spawner.drop_at.call_deferred(BOSS_LOOT[i], position + around)
	for i: int in BOSS_SCRAP if enemy is Miniboss else SCRAP_PER_ENEMY:
		# Later: in a full place it frees a piece, maybe the one now calling us.
		spawner.spawn_scrap.call_deferred(position)
	enemy_killed.emit(position, score.register_kill(KILL_POINTS), is_last)
	_multi_kill = _multi_kill + 1 if _multi_kill_time > 0.0 else 1
	_multi_kill_time = MULTI_KILL_SECONDS
	if _multi_kill > 1:
		multi_killed.emit(_multi_kill, position)
	if enemy is Walker and not is_over:
		# After everybody knows of this one.
		_blast.call_deferred(enemy, position, Walker.BLAST_RADIUS, Walker.BLAST_DAMAGE)


## It sheds some of its scrap, right when it is needed.
func _on_phase_changed(_phase: int) -> void:
	_stop_strikes()
	for i: int in 4:
		_drop_scrap()


func _on_shot_arrived(shot: Projectile) -> void:
	if shot not in projectiles:
		return
	projectiles.erase(shot)
	if not is_over and not vortex.try_shield():
		_hurt(shot.damage, HurtCause.SHOT, shot.origin)


func _on_shot_expired(_position: Vector3, shot: Projectile) -> void:
	projectiles.erase(shot)


func _on_zone_struck(zone: StrikeZone) -> void:
	struck.emit(zone.position, zone.radius)
	if zone.covers(player.global_position):
		_hurt(zone.damage, HurtCause.STRIKE, zone.position)


func _on_overloaded(position: Vector3) -> void:
	_hurt(VortexModel.OVERLOAD_DAMAGE, HurtCause.OVERLOAD, position)
