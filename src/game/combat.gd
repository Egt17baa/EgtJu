class_name Combat
extends Node
## A combat of the campaign: its waves, or its boss, and what is said meanwhile. A wave
## starts when the previous one is dead. Losing is not its business.

signal ended

## Of the help against the guardian: not needed, waiting, in sight, understood, over.
enum Hint { NONE, WAITING, SHOWN, DONE, OVER }

const SPAWN_INTERVAL: float = 0.8
const FIRST_SECONDS: float = 1.2
const BREAK_SECONDS: float = 1.8
## After the last enemy: least time, and most if someone is still talking.
const LEAST_REST: float = 2.0
const MOST_REST: float = 9.0
## Silence before what is said once it is over, where it has to be heard alone.
const HUSHES: Dictionary[StringName, float] = {&"cargo_2": 1.0}
## Where whoever has been cut off goes on in the same instant, whoever is talking.
const AT_ONCE: Array[StringName] = [&"cargo_mute"]
## How to hurt the guardian in its first phase, for who has not found out: after so many
## hits on its armor, or so long, without a single one on its cannons. In the panel where
## the training says what to do.
const HINT_HITS: int = 3
const HINT_SECONDS: float = 20.0
const HINT_TEXT: String = "guardian.hint"
const HINT_HOW: String = "guardian.how"
## With one hand the view goes to them by itself.
const HINT_TEXT_ONE_HAND: String = "guardian.hint_one_hand"
const HINT_HOW_ONE_HAND: String = "guardian.how_one_hand"
## It stays so long once it has been understood.
const HINT_REST: float = 1.4
const KINDS: Dictionary[StringName, StringName] = {&"walkers": &"walker", &"drones": &"drone"}
## Part of its health under which the boss changes, if it does not say so itself.
const PHASES: Dictionary[StringName, float] = {&"phase_2": 2.0 / 3.0, &"phase_3": 1.0 / 3.0}

var session: GameSession
var hud: Hud
var story: DialogueScript
## Makes an enemy appear, from its kind, its place and what multiplies the time that it
## warns before each attack.
var spawn: Callable
## Of an Array of barks, the ones for the answers of this game.
var shown: Callable = func(items: Array) -> Array: return items

var _step: Dictionary = {}
var _waves: Array[Array] = []
## From 1.
var _wave: int = 0
var _queue: Array[StringName] = []
var _wait: float = 0.0
var _boss: Enemy
var _said: Array[StringName] = []
var _is_cleared: bool = false
## Where the first ones are already standing.
var _posts: Array[Vector3] = []
## The physics has to know the walls before anybody comes.
var _is_settling: bool = false
## What is left to say once it is over, and the silence before it.
var _last_words: Array = []
var _hush: float = 0.0
## A single robot in the whole combat is there to be learned from.
var _is_lesson: bool = false
var _hint: Hint = Hint.NONE
var _hint_time: float = 0.0
var _armor_hits: int = 0


func _ready() -> void:
	spawn = session.spawn_enemy
	session.enemy_killed.connect(_on_enemy_killed)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if session.is_over:
		return
	if _is_settling:
		if not session.is_settled():
			return
		_is_settling = false
		for post: Vector3 in _posts:
			if post.is_finite():
				session.ground().add_from(post)
		_keep_off_the_line()
		_stand_up()
	_wait -= delta
	if _is_cleared:
		if not _last_words.is_empty():
			_say_last_words(delta)
		elif _wait <= LEAST_REST - MOST_REST or (_wait <= 0.0 and not hud.barks.is_busy()):
			stop()
			ended.emit()
		return
	_watch_boss()
	_watch_hint(delta)
	if not _queue.is_empty():
		if _wait <= 0.0:
			_spawn()
	elif session.enemies.is_empty():
		if _wave == _waves.size():
			_clear()
		else:
			_start_wave()


func play(step: Dictionary) -> void:
	_step = step
	_waves.clear()
	_said.clear()
	_wave = 0
	_boss = null
	_is_cleared = false
	_hint = Hint.NONE
	for wave: Dictionary in step["waves"] as Array:
		_waves.append(_mixed(wave))
	_is_lesson = _waves.size() == 1 and _waves[0].size() == 1
	if step.has("boss"):
		_waves.append([step["boss"]])
	session.is_harmless = false
	session.take_difficulty()
	session.health.enter_combat()
	if step.has("boss"):
		# As when it is tried again.
		session.health.heal(HealthModel.MAX)
	set_physics_process(true)
	_gather()
	_start_wave()
	if _posts.is_empty():
		_say(&"start")


## Leaves nobody behind.
func stop() -> void:
	set_physics_process(false)
	_disperse()
	session.is_harmless = true
	session.clear_enemies()
	hud.set_status("")
	hud.show_boss(null)
	_end_hint()


## Some of them happen in a part of the place, by its name. Nobody leaves it, unless there is a line
## in it that nobody crosses: then the line does it.
func _gather() -> void:
	_posts.clear()
	_is_settling = false
	var level: Level = session.arena as Level
	if level == null:
		return
	if _step.has("area"):
		session.is_supplied = true
		_is_settling = true
		if not level.point(&"line").is_finite():
			level.gather_in(_step["area"])
			session.survey_from(player_in(level.area(_step["area"])))
	for post: Variant in _step.get("from", []) as Array:
		_posts.append(Vector3(post[0], 0.0, post[1]) if post is Array else level.point(post))
	_is_settling = _is_settling or not _posts.is_empty()


## Nobody appears nor walks beyond it.
func _keep_off_the_line() -> void:
	var level: Level = session.arena as Level
	if _step.has("area") and level.point(&"line").is_finite():
		session.ground().keep_within(level.area(_step["area"]))


func _disperse() -> void:
	if not _step.has("area") or not session.is_supplied:
		return
	session.is_supplied = false
	var level: Level = session.arena as Level
	if level != null:
		level.gather_in(&"")
	session.survey_from(Vector3.INF)


## Where the player is, who has to be within it.
func player_in(outline: PackedVector2Array) -> Vector3:
	var player: Player = session.player
	var at: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	if not outline.is_empty() and not Geometry2D.is_point_in_polygon(at, outline):
		var middle: Vector2 = Vector2.ZERO
		for corner: Vector2 in outline:
			middle += corner / outline.size()
		var curve: Curve2D = Curve2D.new()
		for corner: Vector2 in outline:
			curve.add_point(corner)
		curve.add_point(outline[0])
		at = curve.get_closest_point(at)
		player.teleport(Vector3(at.x, 0.0, at.y) + Vector3(middle.x - at.x, 0.0, middle.y - at.y).normalized() * 1.5)
	return player.global_position


## The first ones have been there all the time.
func _stand_up() -> void:
	if _posts.is_empty():
		return
	_say(&"start")
	while not _posts.is_empty() and not _queue.is_empty():
		var at: Vector3 = _posts.pop_front()
		var kind: StringName = _queue[0]
		_spawn(at + Vector3.UP * Walker.CENTER if at.is_finite() and kind == &"walker" else Vector3.INF)
	_posts.clear()


## Those of each kind take turns to appear.
func _mixed(wave: Dictionary) -> Array:
	var left: Dictionary = wave.duplicate()
	var kinds: Array[StringName] = []
	while left.values().max() > 0:
		for kind: String in left:
			if left[kind] > 0:
				left[kind] -= 1
				kinds.append(KINDS[StringName(kind)])
	return kinds


func _start_wave() -> void:
	_wave += 1
	_queue.assign(_waves[_wave - 1])
	session.reserves = _queue.size()
	_wait = FIRST_SECONDS if _wave == 1 else BREAK_SECONDS
	if _waves.size() > 1:
		hud.set_status("hud.wave_of", {"wave": _wave, "waves": _waves.size()})
		if _wave > 1:
			_say(StringName("wave_%d" % _wave))


## at: already on the floor there, instead of coming from above.
func _spawn(at: Vector3 = Vector3.INF) -> void:
	var kind: StringName = _queue.pop_front()
	_wait = SPAWN_INTERVAL
	session.reserves = _queue.size()
	var enemy: Enemy = spawn.call(kind, at, _step["warning"])
	if at.is_finite() and enemy is Walker:
		(enemy as Walker).stand_up()
	if _is_lesson and enemy is Walker:
		(enemy as Walker).is_lesson = true
	if kind == _step.get("boss"):
		_boss = enemy
		hud.show_boss(enemy, story.speaker_name(kind))
		if enemy is Guardian:
			_hint = Hint.WAITING
			_hint_time = 0.0
			_armor_hits = 0
			# It is the same one when the fight is tried again.
			if not enemy.deflected.is_connected(_on_deflected):
				enemy.deflected.connect(_on_deflected)
				enemy.weak_hit.connect(_on_weak_hit)


func _watch_boss() -> void:
	if not is_instance_valid(_boss):
		return
	if _boss is Guardian:
		for phase: int in range(2, (_boss as Guardian).phase + 1):
			_say(StringName("phase_%d" % phase))
		return
	for phase: StringName in PHASES:
		if _boss.health <= _boss.max_health * PHASES[phase]:
			_say(phase)


func _watch_hint(delta: float) -> void:
	if _hint == Hint.NONE or _hint == Hint.OVER:
		return
	_hint_time += delta
	if not is_instance_valid(_boss) or (_boss as Guardian).phase > 1:
		_end_hint()
	elif _hint == Hint.WAITING and (_armor_hits >= HINT_HITS or _hint_time >= HINT_SECONDS) \
			and not hud.barks.is_busy():
		_hint = Hint.SHOWN
		if Settings.data.is_one_handed():
			hud.objective.present(HINT_TEXT_ONE_HAND, HINT_HOW_ONE_HAND)
		else:
			hud.objective.present(HINT_TEXT, HINT_HOW)
	elif _hint == Hint.DONE and _hint_time >= HINT_REST:
		_end_hint()


func _end_hint() -> void:
	if _hint == Hint.SHOWN or _hint == Hint.DONE:
		hud.objective.hide()
	_hint = Hint.OVER


func _on_deflected(_enemy: Enemy, _at: Vector3) -> void:
	_armor_hits += 1


## In its first phase, only its cannons are weak.
func _on_weak_hit(_enemy: Enemy, _at: Vector3) -> void:
	if _hint == Hint.WAITING:
		_hint = Hint.OVER
	elif _hint == Hint.SHOWN:
		_hint = Hint.DONE
		_hint_time = 0.0
		hud.objective.complete()


## Whatever comes in the same instant as the last blow is late: the player has won.
func _on_enemy_killed(_at: Vector3, _gained: int, last_of_wave: bool) -> void:
	if is_physics_processing() and last_of_wave and _wave == _waves.size():
		session.is_harmless = true


func _clear() -> void:
	_is_cleared = true
	_wait = LEAST_REST
	# What was already in the air must not spoil it.
	session.is_harmless = true
	hud.set_status("")
	_do(&"cleared")
	_hush = HUSHES.get(_step.get("id", &""), 0.0)
	_last_words = _barks_of(&"cleared")
	if not _last_words.is_empty():
		hud.barks.drop_chatter()
	if _step.get("id", &"") in AT_ONCE:
		hud.barks.clear()
	_say_last_words(0.0)


## After whatever was being said. The rest counts from the last one.
func _say_last_words(delta: float) -> void:
	if hud.barks.is_busy():
		return
	_hush -= delta
	if _hush > 0.0 or _last_words.is_empty():
		return
	var bark: Dictionary = _last_words.pop_front()
	hud.barks.say(bark["speaker"], bark["text"])
	_wait = LEAST_REST


func _barks_of(moment: StringName) -> Array:
	return (shown.call(_step["barks"]) as Array).filter(func(bark: Dictionary) -> bool: return bark["at"] == moment)


## What changes in the place at that moment.
func _do(moment: StringName) -> void:
	for act: Dictionary in shown.call(_step.get("acts", [])) as Array:
		if act["at"] == moment:
			session.begin_act(act["act"])


## Each moment, only once.
func _say(moment: StringName) -> void:
	if moment in _said:
		return
	_said.append(moment)
	_do(moment)
	var barks: Array = _barks_of(moment)
	if not barks.is_empty():
		hud.barks.drop_chatter()
	for bark: Dictionary in barks:
		hud.barks.say(bark["speaker"], bark["text"])
