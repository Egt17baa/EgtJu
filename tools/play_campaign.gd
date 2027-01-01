extends Node
## A bot plays the story as a player would, from the main menu: it presses the real keys in
## the menus and the conversations, reads and watches everything, and really fights. Nobody
## is hurt but by the game. With --hands it only has a finger, or the keys of one hand: see
## HandPlayer. tools/play_campaign.sh runs it in parts and explains the options.

const EXIT_FAILED: int = 1
const EXIT_STUCK: int = 3
const EXIT_MORE: int = 10
const FPS: float = 60.0
## Longest that each type of step can take, in seconds of play, before it counts as stuck.
const LIMITS: Dictionary[StringName, float] = {&"combat": 420.0, &"tutorial": 240.0}
const OTHER_LIMIT: float = 300.0
const TITLE_LIMIT: float = 45.0
## How long a person takes to press something, by what is on the screen.
const READ_SECONDS: float = 0.9
const PICK_SECONDS: float = 3.0
const CHOICE_SECONDS: float = 5.0
const CREDITS_SECONDS: float = 12.0
const OVER_SECONDS: float = 1.5
const KEY_SECONDS: float = 0.3
## Between two taps of who hurries the dialogues.
const HASTY_TICKS: int = 40
## It says so if it wants to move and stays this long in the same place.
const STILL_SECONDS: float = 6.0
const STILL_DISTANCE: float = 1.0
## On top of something, where a column can leave it, it can walk off: only after this long there it is stuck.
const PERCHED_SECONDS: float = 20.0

var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _menu: MainMenu
var _bot: PlayBot = PlayBot.new()
## In place of the other, with one hand.
var _hand: HandPlayer
## The same, for the stretches in which there is only somewhere to go. With both hands, it only
## tells the other bot what to do.
var _goals: GoalPlayer = GoalPlayer.new()
var _auto_launch: bool = false
var _difficulty: int = Difficulty.Level.MEDIUM
## Taps through the truce until the warning is over, although it wants to listen.
var _is_hasty: bool = false

var _ending: StringName = &"close"
## What it answers to each question of the story. The rest get the first option.
var _answers: PackedStringArray = []
var _is_careless: bool = false
## Of real time, for this part.
var _budget: float = 1e9
var _start_msec: int = 0

## Seconds of play, as the player would live them.
var _clock: float = 0.0
var _step: StringName = &""
var _chapter: int = 0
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
var _perched_time: float = 0.0
var _left_menu: bool = false
var _is_done: bool = false
var _lines_heard: int = 0
## The last line that began, with its box, and when its voice ends.
var _saying: Dictionary = {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_start_msec = Time.get_ticks_msec()
	var is_clumsy: bool = false
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--ending":
				_ending = StringName(value)
			"--answers":
				_answers = value.split(",")
			"--clumsy":
				_bot.is_clumsy = true
				is_clumsy = true
			"--hands":
				_hand = HandPlayer.new()
				_hand.is_left = value.ends_with("left")
				_hand.is_touch = not value.begins_with("keys")
			"--auto-launch":
				_auto_launch = true
			"--hasty":
				_is_hasty = true
			"--careless":
				_is_careless = true
			"--plain":
				(load("res://tests/places/test_level.gd") as GDScript).call("enter")
			"--difficulty":
				_difficulty = value.to_int()
			"--language":
				Settings.data.language = value
			"--no-nexo":
				Settings.data.companion = false
			"--budget":
				_budget = value.to_float()
	Settings.data.auto_launch = _auto_launch
	# A saved story does not ask, and another game was played at another level before.
	Settings.data.difficulty = _difficulty
	Settings.apply()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_campaign = _main.get("campaign")
	_menu = _main.get("menu")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	get_tree().root.add_child(_main)
	while not _main.get("is_loaded"):
		await get_tree().process_frame
	_bot.campaign = _campaign
	_bot.player = _player
	_bot.vortex = _vortex
	_bot.session = _session
	_goals.player = _player
	_goals.vortex = _vortex
	_goals.session = _session
	_goals.hud = _main.get_node("UI/Hud")
	_goals.marks = _campaign.marks
	add_child(_goals)
	if _hand != null:
		_bot.free()
		_goals.is_left = _hand.is_left
		_goals.is_touch = _hand.is_touch
		_goals.is_clumsy = is_clumsy
		_hand.player = _player
		_hand.vortex = _vortex
		_hand.session = _session
		_hand.is_clumsy = is_clumsy
		_hand.never_launches = _auto_launch
		add_child(_hand)
		get_tree().physics_frame.connect(_play_hand)
	else:
		_bot.goals = _goals
		(_main.get("_input_source") as Node).free()
		_main.set("_input_source", _bot)
		_main.get_node("World").add_child(_bot)
	_session.player_hurt.connect(func(amount: float) -> void:
		_damage += amount
		_hits += 1)
	_session.enemy_killed.connect(func(_at: Vector3, _gained: int, _last: bool) -> void: _killed += 1)
	_vortex.launched.connect(func(_piece: Debris) -> void: _launched += 1)
	_vortex.shielded.connect(func(_at: Vector3) -> void: _shielded += 1)
	for box: Control in [_campaign.box, _campaign.hud.barks, _campaign.upgrade_menu] as Array[Control]:
		box.connect(&"line_shown", _on_line_shown.bind(box))
	while not _is_done:
		await get_tree().process_frame
		_clock += 1.0 / FPS
		_play()


func _play() -> void:
	_calm += 1.0 / FPS
	_listen()
	if _main.get("mode") == 0:
		_play_menu()
		return
	_left_menu = true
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
			_accept()
		return
	match type:
		&"dialogue":
			if _campaign.box.is_over(READ_SECONDS):
				_accept()
		&"upgrade":
			if _calm >= PICK_SECONDS:
				_pick(_campaign.upgrade_menu.buttons, randi() % _campaign.upgrade_menu.buttons.size())
		&"choice":
			if _calm >= CHOICE_SECONDS:
				# The buttons to confirm go first in the list, and the good one is on the right.
				var cards: Array[NeonButton] = _campaign.choice_menu.buttons
				if _campaign.choice_menu.is_confirming():
					_pick(cards.slice(0, 2), 1)
				else:
					_pick(cards.slice(2), _option())
		&"ask":
			if _campaign.choice_menu.visible and _calm >= PICK_SECONDS + (step["seconds"] as float):
				_pick(_campaign.choice_menu.buttons.slice(2), maxi(_answer(), 0))
		&"truce":
			# To listen is to do nothing at all.
			_set_idle(_answer() != 1)
			if _hand != null:
				_hand.never_launches = false
				_hand.post = Vector3(step["start"][0], 0.0, step["start"][1])
				_hand.steady_ticks = HASTY_TICKS if _is_hasty and _is_unwarned() else 0
			_watch_player()
		&"credits":
			if _calm >= CREDITS_SECONDS:
				_accept()
		&"combat", &"tutorial":
			# The first time in each combat it only stands there.
			_set_idle(_is_careless and type == &"combat" and _deaths == 0)
			if _hand != null:
				_hand.never_launches = _auto_launch
				_hand.post = Vector3.INF
			_watch_player()
		&"marks", &"tow", &"hover", &"ride", &"tether", &"swarm", &"leap":
			_set_idle(false)
			_watch_player()


## What nobody has recorded or translated, and what is left half said.
func _on_line_shown(speaker: StringName, text: String, box: Control) -> void:
	var seconds: float = VoiceBank.seconds(speaker, text)
	if seconds <= 0.0:
		print("      NO VOICE %s, %s: %s" % [_step, speaker, Texts.of(text)])
	elif VoiceBank.load_line(speaker, text) == null:
		print("      NO FILE %s, %s: %s" % [_step, speaker, Texts.of(text)])
	if Texts.language() != Texts.LANGUAGES[0] and not TranslationServer.get_translation_object(Texts.language()).get_message(text):
		print("      NO TEXT %s, %s: %s" % [_step, speaker, text])
	_lines_heard += 1
	_saying = {"box": box, "speaker": speaker, "text": text, "until": _clock + seconds}


func _listen() -> void:
	if not _saying.is_empty() and not (_saying["box"] as Control).call(&"is_showing", _saying["text"]):
		if _clock < _saying["until"] - 0.1:
			print("      CUT %s, %s, %.1f s before its end: %s" % [_step, _saying["speaker"], _saying["until"] - _clock, Texts.of(_saying["text"])])
		_saying = {}


## Until it has said what a second blow means, and a second more.
func _is_unwarned() -> bool:
	return (_campaign.truce.get("_time") as float) < (_campaign.truce.get("_counts_from") as float)


func _set_idle(is_idle: bool) -> void:
	if _hand != null:
		_hand.is_idle = is_idle
	else:
		_bot.is_idle = is_idle


## Which option of the current question it was told to take; -1 if none.
func _answer() -> int:
	return _campaign.model.questions()[_step].find_custom(func(option: StringName) -> bool: return String(option) in _answers)


func _play_menu() -> void:
	if _left_menu:
		_finish()
		return
	if _calm < PICK_SECONDS:
		return
	if _clock > TITLE_LIMIT:
		_fail_stuck("the main menu")
		return
	if not _keys.is_empty():
		_press(_keys.pop_front())
		return
	var notice: NoticeMenu = _menu.get("_notice")
	if notice.visible:
		_pick(notice.buttons, notice.buttons.find(notice.normal_button), KEY_DOWN)
		return
	var question: HandsMenu = _menu.get("_hands")
	if question.visible:
		var answer: int = 0 if _hand == null else 1 if _hand.is_left else 2
		# With keys, there is one more on the way down.
		_pick(question.buttons, answer if _hand == null or _hand.is_touch else answer + 1, KEY_DOWN)
		return
	var level: DifficultyMenu = _menu.get("_difficulty")
	if level.visible:
		# The one of the settings has the focus.
		_accept()
		return
	if not (_menu.get("_continue") as NeonButton).visible:
		print("PART new game, for the ending %s" % _ending)
	else:
		print("PART goes on")
	# The first button that can be used is the one to press.
	_accept()


## The game is over and the main menu is back.
func _finish() -> void:
	_report_step()
	var saved: CampaignData = CampaignData.new()
	saved.load_file()
	var problems: PackedStringArray = []
	if not _menu.visible:
		problems.append("the menu is not there")
	for question: StringName in _campaign.model.questions():
		for option: StringName in _campaign.model.questions()[question]:
			if String(option) in _answers and _campaign.model.answers.get(question, &"") != option:
				problems.append("%s was answered with '%s'" % [question, _campaign.model.answers.get(question, &"")])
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
	_chapter = _campaign.model.chapter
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
	_perched_time = 0.0
	_keys.clear()


func _report_step() -> void:
	if _step.is_empty():
		return
	var line: String = "STEP %d %-15s %6.1f s" % [_chapter, _step, _clock - _step_clock]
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


## With a finger, right there. With keys, from the first one, which has the focus.
func _pick(buttons: Array[NeonButton], index: int, next: Key = KEY_RIGHT) -> void:
	_calm = 0.0
	if _hand != null and _hand.is_touch:
		_tap(buttons[index].get_global_rect().get_center())
		return
	if _hand != null:
		next = HandPlayer.KEYS[_hand.is_left][3 if next == KEY_DOWN else 1]
	for i: int in index:
		_keys.append(next)
	_keys.append(KEY_ENTER if _hand == null else _hand.accept_key())


## What has the focus, or going on with what is being said.
func _accept() -> void:
	if _hand == null:
		_press(KEY_ENTER)
	elif not _hand.is_touch:
		_press(_hand.accept_key())
	else:
		var button: Control = get_viewport().gui_get_focus_owner()
		var is_there: bool = button != null and button.is_visible_in_tree()
		_tap(button.get_global_rect().get_center() if is_there else get_viewport().get_visible_rect().get_center())


func _tap(at: Vector2) -> void:
	_calm = 0.0
	_hand.touch_at(at, true)
	_hand.touch_at(at, false)


## Before the game takes what the controls say.
func _play_hand() -> void:
	if _is_done:
		return
	var can_play: bool = _campaign.has_control() and not _session.is_over and not get_tree().paused
	var has_goal: bool = _campaign.marks.is_active() or _campaign.errand() != null
	# First, the one that lets go of what it was holding.
	(_hand if has_goal else _goals).play(1.0 / FPS, false)
	(_goals if has_goal else _hand).play(1.0 / FPS, can_play)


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
	if _player.is_carried:
		return
	var lost: String = _lost_at(at, 1.0 / FPS)
	if not lost.is_empty():
		_fail_stuck(lost)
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


## Why nobody can go on from there, or nothing. Call it once in each tick.
func _lost_at(at: Vector3, delta: float) -> String:
	var level: Level = _session.arena as Level
	var is_inside: bool = _session.arena.is_inside(at)
	if not is_inside and (level == null or at.y < -0.1 or not level.bounds.has_point(at)):
		return "out of the room"
	if is_inside or _is_in_a_nook(at):
		_perched_time = 0.0
		return ""
	_perched_time += delta
	return "on top of something" if _perched_time > PERCHED_SECONDS else ""


## Between two obstacles, too close for a robot but not for the player; or among the chairs of the
## rock, where nothing else is left.
func _is_in_a_nook(at: Vector3) -> bool:
	var level: Level = _session.arena as Level
	var ground: Vector2 = Vector2(at.x, at.z)
	return level != null and level.edge_distance(ground) > 0.0 \
			and (level.obstacle_distance(ground) > 0.0 or level is Beach and ground.distance_to(Beach.RING) < Beach.RING_RADIUS)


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
	var goals: GoalPlayer
	var campaign: CampaignDirector

	var _late: Array[PlayerIntent] = []

	func poll(delta: float) -> PlayerIntent:
		if is_idle:
			return PlayerIntent.new()
		var now: PlayerIntent = goals.poll(delta) if goals.marks.is_active() or campaign.errand() != null else super(delta)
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
