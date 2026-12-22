extends Node
## A bot plays the story as a player would, from the main menu: it presses the real keys in
## the menus and the conversations, reads and watches everything, and really fights. Nobody
## is hurt but by the game. tools/play_campaign.sh runs it in parts and explains the options.

const EXIT_FAILED: int = 1
const EXIT_STUCK: int = 3
const EXIT_MORE: int = 10
const FPS: float = 60.0
## Longest that each type of step can take, in seconds of play, before it counts as stuck.
const LIMITS: Dictionary[StringName, float] = {&"combat": 420.0, &"tutorial": 240.0}
const OTHER_LIMIT: float = 300.0
const TITLE_LIMIT: float = 30.0
## How long a person takes to press something, by what is on the screen.
const READ_SECONDS: float = 0.9
const PICK_SECONDS: float = 3.0
const CHOICE_SECONDS: float = 5.0
const CREDITS_SECONDS: float = 12.0
const OVER_SECONDS: float = 1.5
const KEY_SECONDS: float = 0.3
## It says so if it wants to move and stays this long in the same place.
const STILL_SECONDS: float = 6.0
const STILL_DISTANCE: float = 1.0

var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _menu: MainMenu
var _bot: PlayBot = PlayBot.new()

var _ending: StringName = &"close"
var _is_careless: bool = false
## Of real time, for this part.
var _budget: float = 1e9
var _start_msec: int = 0

## Seconds of play, as the player would live them.
var _clock: float = 0.0
var _step: StringName = &""
var _step_clock: float = 0.0
var _calm: float = 0.0
var _keys: Array[Key] = []
var _damage: float = 0.0
var _hits: int = 0
var _deaths: int = 0
var _launched: int = 0
var _shielded: int = 0
var _killed: int = 0
var _was_over: bool = false
var _still_at: Vector3 = Vector3.INF
var _still_time: float = 0.0
var _left_menu: bool = false
var _is_done: bool = false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_start_msec = Time.get_ticks_msec()
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--ending":
				_ending = StringName(value)
			"--clumsy":
				_bot.is_clumsy = true
			"--careless":
				_is_careless = true
			"--budget":
				_budget = value.to_float()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_campaign = _main.get("campaign")
	_menu = _main.get("menu")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	get_tree().root.add_child(_main)
	while not _main.get("is_loaded"):
		await get_tree().process_frame
	_bot.player = _player
	_bot.vortex = _vortex
	_bot.session = _session
	(_main.get("_input_source") as Node).free()
	_main.set("_input_source", _bot)
	_main.get_node("World").add_child(_bot)
	_session.player_hurt.connect(func(amount: float) -> void:
		_damage += amount
		_hits += 1)
	_session.enemy_killed.connect(func(_at: Vector3, _gained: int, _last: bool) -> void: _killed += 1)
	_vortex.launched.connect(func(_piece: Debris) -> void: _launched += 1)
	_vortex.shielded.connect(func(_at: Vector3) -> void: _shielded += 1)
	while not _is_done:
		await get_tree().process_frame
		_clock += 1.0 / FPS
		_play()


func _play() -> void:
	_calm += 1.0 / FPS
	if _main.get("mode") == 0:
		_play_menu()
		return
	var step: Dictionary = _campaign.model.current()
	if step.is_empty():
		return
	if step["id"] != _step:
		_report_step()
		if _is_out_of_time():
			return
		_begin_step(step["id"])
	var type: StringName = step["type"]
	if _campaign.title.is_blocking():
		if _calm > TITLE_LIMIT:
			_fail_stuck("the title")
		return
	if _clock - _step_clock > LIMITS.get(type, OTHER_LIMIT):
		_fail_stuck(type)
		return
	if _session.is_over != _was_over:
		_was_over = _session.is_over
		_calm = 0.0
		if _was_over:
			_deaths += 1
			print("      died in %s at %s (%.0f s), %d enemies left" % [
					_step, _player.global_position.snappedf(0.1), _clock - _step_clock, _session.enemies.size()])
	if not _keys.is_empty():
		if _calm >= KEY_SECONDS:
			_press(_keys.pop_front())
		return
	if _session.is_over:
		if _calm >= OVER_SECONDS:
			_press(KEY_ENTER)
		return
	match type:
		&"dialogue":
			if _campaign.box.is_complete() and _campaign.box.rest_time() >= READ_SECONDS:
				_press(KEY_ENTER)
		&"upgrade":
			if _calm >= PICK_SECONDS:
				_pick(randi() % _campaign.upgrade_menu.buttons.size())
		&"choice":
			if _calm >= CHOICE_SECONDS:
				# The buttons to confirm go first in the list, and the good one is on the right.
				_pick(1 if _campaign.choice_menu.is_confirming() else _option())
		&"credits":
			if _calm >= CREDITS_SECONDS:
				_press(KEY_ENTER)
		&"combat", &"tutorial":
			# The first time in each combat it only stands there.
			_bot.is_idle = _is_careless and type == &"combat" and _deaths == 0
			_watch_player()


func _play_menu() -> void:
	if _left_menu:
		_finish()
		return
	if _calm < PICK_SECONDS:
		return
	if _clock > TITLE_LIMIT:
		_fail_stuck("the main menu")
		return
	if not (_menu.get("_continue") as NeonButton).visible:
		print("PART new game, for the ending %s" % _ending)
	else:
		print("PART goes on")
	# The first button that can be used is the one to press.
	_press(KEY_ENTER)
	_left_menu = _main.get("mode") != 0


## The game is over and the main menu is back.
func _finish() -> void:
	_report_step()
	var saved: CampaignData = CampaignData.new()
	saved.load_file()
	var problems: PackedStringArray = []
	if not _menu.visible:
		problems.append("the menu is not there")
	if saved.ending != _ending:
		problems.append("the saved ending is '%s'" % saved.ending)
	if not saved.is_endless_unlocked:
		problems.append("the endless mode is locked")
	if saved.has_progress() or (_menu.get("_continue") as NeonButton).visible:
		problems.append("there is still something to continue")
	if not is_equal_approx(Engine.time_scale, 1.0) or get_tree().paused:
		problems.append("the time is not back")
	for problem: String in problems:
		print("FAILED: ", problem)
	if problems.is_empty():
		print("FINISHED with the ending %s, and back in the menu" % _ending)
	_leave(0 if problems.is_empty() else EXIT_FAILED)


func _begin_step(id: StringName) -> void:
	_step = id
	_step_clock = _clock
	_calm = 0.0
	_damage = 0.0
	_hits = 0
	_deaths = 0
	_launched = 0
	_shielded = 0
	_killed = 0
	_was_over = false
	_still_at = Vector3.INF
	_keys.clear()


func _report_step() -> void:
	if _step.is_empty():
		return
	var line: String = "STEP %-15s %6.1f s" % [_step, _clock - _step_clock]
	if _launched > 0 or _hits > 0 or _killed > 0:
		line += "   damage %3d in %2d hits, deaths %d, killed %2d, launched %3d, shielded %2d, health %3d" % [
				roundi(_damage), _hits, _deaths, _killed, _launched, _shielded, roundi(_session.health.current)]
	print(line)
	_step = &""


## Closes the game, as a player would, once it is at a checkpoint.
func _is_out_of_time() -> bool:
	if Time.get_ticks_msec() - _start_msec < _budget * 1000.0 or not _campaign.model.is_at_checkpoint():
		return false
	print("PART ends before %s" % _campaign.model.current()["id"])
	_leave(EXIT_MORE)
	return true


func _option() -> int:
	return _campaign.choice_menu.buttons.slice(2).find_custom(func(card: NeonButton) -> bool:
		return card.get_meta(&"option") == _ending)


## From the first one, which has the focus.
func _pick(index: int) -> void:
	_calm = 0.0
	for i: int in index:
		_keys.append(KEY_RIGHT)
	_keys.append(KEY_ENTER)


func _press(key: Key) -> void:
	_calm = 0.0
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _watch_player() -> void:
	var at: Vector3 = _player.global_position
	if not _session.arena.is_inside(at):
		_fail_stuck("out of the room")
		return
	if at.distance_to(_still_at) > STILL_DISTANCE or _player.intent.move == Vector2.ZERO:
		_still_at = at
		_still_time = 0.0
		return
	_still_time += 1.0 / FPS
	if _still_time > STILL_SECONDS:
		_still_time = 0.0
		print("      no way out for the bot in %s at %s, wants to go %s" % [
				_step, at.snappedf(0.1), _player.intent.move.snappedf(0.1)])


func _fail_stuck(what: String) -> void:
	print("STUCK in %s (%s) after %.0f s" % [_step, what, _clock - _step_clock])
	print("      player %s, health %d, load %.0f, control %s, over %s, paused %s, focus %s" % [
			_player.global_position, _session.health.current, _vortex.model.load_mass(),
			_campaign.has_control(), _session.is_over, get_tree().paused, get_viewport().gui_get_focus_owner()])
	print("      goal '%s', reserves %d, loose pieces %d" % [_campaign.tutorial.goal(), _session.reserves,
			Debris.active.filter(func(piece: Debris) -> bool: return piece.state == Debris.State.LOOSE).size()])
	for enemy: Enemy in _session.enemies:
		print("      %s at %s, health %.0f of %.0f" % [(enemy.get_script() as Script).get_global_name(),
				enemy.global_position, enemy.health, enemy.max_health])
	_leave(EXIT_STUCK)


func _leave(code: int) -> void:
	_is_done = true
	print("PART took %.0f s of play in %.0f s" % [_clock, (Time.get_ticks_msec() - _start_msec) / 1000.0])
	AppExit.quit(get_tree(), code)


## The bot of the game, with the weaknesses that are asked for.
class PlayBot extends BotInput:
	const LATE_TICKS: int = 18
	const TURN: float = 0.6
	const SHAKE: float = 0.006

	## Decides a third of a second late, turns slowly and its aim shakes: closer to a person.
	var is_clumsy: bool = false
	## Only stands there.
	var is_idle: bool = false

	var _late: Array[PlayerIntent] = []

	func poll(delta: float) -> PlayerIntent:
		if is_idle:
			return PlayerIntent.new()
		var now: PlayerIntent = super(delta)
		if not is_clumsy:
			return now
		now.look = now.look * TURN \
				+ Vector2(sin(_time * 2.3) + sin(_time * 5.1), sin(_time * 3.7)) * SHAKE
		_late.append(now)
		if _late.size() <= LATE_TICKS:
			return PlayerIntent.new()
		var old: PlayerIntent = _late.pop_front()
		# Turning follows what is seen: only the decisions come late.
		old.look = now.look
		return old
