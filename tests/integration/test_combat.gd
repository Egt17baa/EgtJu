extends TestCase
## The rules of a combat of the campaign, whatever its enemies are. What it asks for is
## seen through `spawn`; the only function here that knows how to kill is _kill_all().

const STEP: Dictionary = {
	"waves": [{"walkers": 2, "drones": 1}, {"drones": 2}],
	"warning": 1.5,
	"barks": [
		{"at": &"start", "speaker": &"eco", "text": "start"},
		{"at": &"wave_2", "speaker": &"eco", "text": "wave_2"},
		{"at": &"cleared", "speaker": &"eco", "text": "cleared"},
	],
}

var _main: Node
var _session: GameSession
var _combat: Combat
## Everything that was asked for: [kind, warning].
var _asked: Array[Array] = []
var _ends: int = 0


func test_every_wave_with_its_enemies_and_its_warning() -> void:
	await _setup()
	_combat.play(STEP)
	check(not _session.is_harmless, "now they hurt")
	await _ticks(400)
	check_eq(_asked, [[&"walker", 1.5], [&"drone", 1.5], [&"walker", 1.5]], "the first, taking turns")
	check_eq(_ends, 0)
	_kill_all()
	await _ticks(60)
	check_eq(_asked.size(), 3, "a break before the next")
	check(not _session.is_harmless, "it is not over between waves")
	await _ticks(300)
	check_eq(_asked.slice(3), [[&"drone", 1.5], [&"drone", 1.5]], "the second")
	_kill_all()
	await _ticks(2)
	check_eq(_ends, 0, "a rest after the last")
	await _ticks(400)
	check_eq(_ends, 1, "over, once")
	check_eq(_asked.size(), 5, "and no more")
	_teardown()


func test_a_wave_waits_for_the_last_of_the_one_before() -> void:
	await _setup()
	_combat.play(STEP)
	# Killed as they come, before the rest of the wave appears.
	await _until(func() -> bool: return _asked.size() == 1, 200)
	_kill_all()
	await _ticks(10)
	check_eq(_ends, 0)
	await _until(func() -> bool: return _asked.size() == 3, 200)
	await _ticks(400)
	check_eq(_asked.size(), 3, "not while someone is left")
	_teardown()


func test_nothing_hurts_once_it_is_cleared() -> void:
	await _setup()
	_combat.play(STEP)
	await _kill_until(func() -> bool: return _session.is_harmless)
	check_eq(_asked.size(), 5, "after them all")
	check_eq(_ends, 0, "still in the combat")
	var before: float = _session.health.current
	_session.vortex.overloaded.emit(Vector3.ZERO)
	check_eq(_session.health.current, before)
	_teardown()


func test_dying_in_the_instant_of_the_last_blow_is_winning() -> void:
	await _setup()
	_combat.play({"waves": [{"walkers": 1, "drones": 0}, {"walkers": 1, "drones": 1}], "warning": 1.0, "barks": []})
	await _until(func() -> bool: return _asked.size() == 1, 200)
	_kill_all()
	check(not _session.is_harmless, "that was only the first wave")
	await _until(func() -> bool: return _asked.size() == 3, 600)
	_session.health.current = 1.0
	_kill_all()
	_session.vortex.overloaded.emit(Vector3.ZERO)
	check(not _session.is_over, "won")
	await _until(func() -> bool: return _ends == 1, 600)
	check_eq(_ends, 1)
	_teardown()


func test_only_a_robot_that_comes_alone_is_a_lesson() -> void:
	await _setup()
	_combat.play({"waves": [{"walkers": 1, "drones": 0}], "warning": 2.5, "barks": []})
	await _until(func() -> bool: return _asked.size() == 1, 200)
	check((_session.enemies[0] as Walker).is_lesson, "alone")
	_combat.stop()
	_combat.play(STEP)
	await _until(func() -> bool: return _asked.size() == 2, 200)
	check(not (_session.enemies[0] as Walker).is_lesson, "with others")
	_teardown()


func test_each_moment_has_its_words() -> void:
	await _setup()
	_combat.play(STEP)
	var heard: Array[String] = []
	var text: Label = _combat.hud.barks.get("_text")
	for i: int in 3000:
		if _ends > 0:
			break
		if _combat.hud.barks.visible and (heard.is_empty() or heard.back() != text.text):
			heard.append(text.text)
		if i % 100 == 0:
			_kill_all()
		await tree.physics_frame
	check_eq(heard, ["start", "wave_2", "cleared"] as Array[String])
	_teardown()


## What is said once it is over never cuts, nor waits behind, what was being said.
func test_the_last_words_wait_for_silence() -> void:
	for id: StringName in [&"other", &"cargo_2"] as Array[StringName]:
		await _setup()
		_ends = 0
		var barks: BarkBox = _combat.hud.barks
		var step: Dictionary = STEP.duplicate()
		step["id"] = id
		_combat.play(step)
		await _kill_until(func() -> bool:
			barks.interrupt(&"eco", "Una frase que todavía se está diciendo, y que dura un buen rato más.")
			return _session.is_harmless)
		var heard: Array[String] = []
		barks.line_shown.connect(func(_speaker: StringName, text: String) -> void: heard.append(text))
		await _until(func() -> bool: return not barks.is_busy() or not heard.is_empty(), 600)
		await _ticks(40)
		check_eq(heard.has("cleared"), id != &"cargo_2", "%s: a second of silence before it" % id)
		await _ticks(40)
		check(heard.has("cleared"), "%s: then it is said" % id)
		check_eq(_ends, 0, "%s: whole" % id)
		await _until(func() -> bool: return _ends > 0, 600)
		check_eq(_ends, 1, "%s: over" % id)
		_teardown()


## It keeps to what has been answered.
func test_only_the_words_of_this_game() -> void:
	await _setup()
	_combat.shown = func(items: Array) -> Array: return items.filter(func(bark: Dictionary) -> bool: return bark["at"] != &"start")
	_combat.play(STEP)
	check(not _combat.hud.barks.is_busy(), "nothing at the start")
	_teardown()


func test_it_stops_when_the_player_dies() -> void:
	await _setup()
	_combat.play(STEP)
	await _until(func() -> bool: return _asked.size() == 1, 200)
	_session.health.damage(1000.0)
	_session.set("is_over", true)
	await _ticks(300)
	check_eq(_asked.size(), 1, "nobody else comes")
	_kill_all()
	await _ticks(500)
	check_eq(_ends, 0, "and it is not won")
	check_eq(_asked.size(), 1, "nor does it go on")
	_teardown()


func test_the_boss_comes_alone_and_is_called_by_its_name() -> void:
	await _setup()
	_combat.play({"waves": [], "boss": &"guardian", "warning": 1.25, "barks": []})
	await _ticks(200)
	check_eq(_asked, [[&"guardian", 1.25]])
	# No hit takes more than one of its phases.
	await _kill_until(func() -> bool: return _ends == 1)
	await _ticks(100)
	check_eq(_ends, 1)
	_teardown()


## Help for who only hits the armor, or does not know what to do.
func test_the_guardian_explains_itself_only_if_needed() -> void:
	await _setup()
	var boss: Guardian = await _boss_fight()
	var panel: ObjectivePanel = _combat.hud.objective
	for i: int in 2:
		boss.deflected.emit(boss, Vector3.ZERO)
	await _ticks(3)
	check(not panel.visible, "two may be bad luck")
	_combat.hud.barks.say(&"eco", "Un momento.")
	boss.deflected.emit(boss, Vector3.ZERO)
	await _ticks(3)
	check(not panel.visible, "not over what is being said")
	_combat.hud.barks.clear()
	await _ticks(3)
	check(panel.visible, "three are not")
	check_eq((panel.get("_text") as Label).text, Combat.HINT_TEXT)
	boss.weak_hit.emit(boss, Vector3.ZERO)
	await _ticks(3)
	check(panel.visible, "well done")
	await _ticks(roundi(Combat.HINT_REST * 60.0) + 3)
	check(not panel.visible, "and it goes")
	for i: int in 5:
		boss.deflected.emit(boss, Vector3.ZERO)
	await _ticks(1300)
	check(not panel.visible, "only once in a fight")
	# As after a death.
	boss = await _boss_fight()
	await _ticks(roundi(Combat.HINT_SECONDS * 60.0) - 30)
	check(not panel.visible, "there is time to find out")
	await _ticks(60)
	check(panel.visible, "again, because of the time")
	boss.hit(9999.0, Vector3.ZERO)
	await _ticks(3)
	check(not panel.visible, "the next phase is another thing")
	boss = await _boss_fight()
	boss.weak_hit.emit(boss, Vector3.ZERO)
	for i: int in 5:
		boss.deflected.emit(boss, Vector3.ZERO)
	await _ticks(1300)
	check(not panel.visible, "who has already found out does not need it")
	_combat.stop()
	_teardown()


func _boss_fight() -> Guardian:
	_combat.stop()
	_asked.clear()
	_combat.play({"waves": [], "boss": &"guardian", "warning": 1.25, "barks": []})
	await _until(func() -> bool: return _asked.size() == 1, 200)
	return _session.guardian


## The only place that depends on what an enemy is.
func _kill_all() -> void:
	for enemy: Node3D in _session.enemies.duplicate() as Array[Node3D]:
		enemy.call("hit", 10000.0, Vector3.ZERO)


func _kill_until(condition: Callable) -> void:
	for i: int in 3000:
		if condition.call():
			return
		_kill_all()
		await tree.physics_frame
	check(false, "it never happened")


func _setup() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_combat_%d.cfg" % OS.get_process_id())
	_session = _main.get_node("World/GameSession")
	_session.record_path = "user://test_combat_record_%d.cfg" % OS.get_process_id()
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_combat = (_main.get("campaign") as CampaignDirector).combat
	# Alone, without the story that goes on after it.
	for connection: Dictionary in _combat.ended.get_connections():
		_combat.ended.disconnect(connection["callable"])
	_combat.ended.connect(func() -> void: _ends += 1)
	(_main.get("menu") as MainMenu).close()
	(_combat.hud as Hud).show()
	_session.is_endless = false
	_session.is_waiting = false
	# Nobody shoots: this is not about how they fight.
	(_main.get_node("World/Player") as Player).set_physics_process(false)
	var real: Callable = _combat.spawn
	_combat.spawn = func(kind: StringName, at: Vector3, warning: float) -> Node3D:
		_asked.append([kind, warning])
		var enemy: Node3D = real.call(kind, at, warning)
		enemy.set("can_fire", false)
		return enemy


func _teardown() -> void:
	_main.free()


func _until(condition: Callable, max_ticks: int) -> void:
	for i: int in max_ticks:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
