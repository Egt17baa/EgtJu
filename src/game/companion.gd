class_name Companion
extends Node3D
## Nexo: the small robot that goes with the player. What it wants is in CompanionMind and what it remembers in
## CompanionMemory; here it looks, moves and does it, and CompanionBody is what is seen of it. Nothing touches it, no enemy
## sees it, and it changes one thing of the game: now and then it brings a light piece to who has none.
## It knows no mode: EndlessDirector and CampaignDirector tell it where the game is and how to be there, and what there is to
## do comes from what it finds: a generator, a door, a goal, somebody to fight.

signal mood_changed(mood: StringName)
## It is there for a new run.
signal greeted
## There is a danger out of sight there. Not of each one at which it points: see gap and again in its rules.
signal warned(at: Vector3, kind: StringName)
## It has let a piece fall by the player.
signal fetched
## The place whose generator it points at, DOOR or GOAL.
signal showed(what: StringName)
signal investigated
## From 1 to the levels of its rules.
signal bond_grew(level: int)

const Wish: Dictionary = CompanionMind.Wish
const DOOR: StringName = &"door"
const GOAL: StringName = &"goal"
## As the memory counts it, and as it is read.
const NAME: StringName = &"name"
const NAME_TEXT: String = "companion.name"
## Of what is solid for it: a bit more than its body.
const RADIUS: float = 0.148 * NexoModel.SIZE
## Of what it wants to do, how it feels meanwhile.
const MOODS: Dictionary[CompanionMind.Wish, StringName] = {
	CompanionMind.Wish.FOLLOW: &"calm", CompanionMind.Wish.WARN: &"alert", CompanionMind.Wish.FETCH: &"eager",
	CompanionMind.Wish.SHOW: &"proud", CompanionMind.Wish.INVESTIGATE: &"curious", CompanionMind.Wish.HIDE: &"scared",
	CompanionMind.Wish.REST: &"sleepy",
}
## Where it takes a piece from, over its middle, and where the piece hangs from it.
const GRAB_HEIGHT: float = 0.52 * NexoModel.SIZE
const GRAB_DISTANCE: float = 0.7
const HANG: float = 0.435 * NexoModel.SIZE
## The room that a piece needs to be let go, and how near its place that is.
const PIECE_ROOM: float = 0.5
const DROP_DISTANCE: float = 0.6
## The player has taken it if it is so soon.
const TAKEN_SECONDS: float = 4.0
## A look at the player.
const GLANCE_SECONDS: float = 1.1
const LOOK_AHEAD: float = 12.0
const HEAD_HEIGHT: float = 1.65
## Who shot from there, and who else could have been.
const SAME_SPOT: float = 0.6
const NEAR_SPOT: float = 7.0
## The last attacks, to know which one it was.
const ATTACKS: int = 24
## How far to a side an enemy has to be to go there, of 1.
const SURE_SIDE: float = 0.3
## A goal that moves this much is another one, and coming this much nearer is not to wander.
const SAME_GOAL: float = 1.0
## Nothing so near the goal is worth a look: it would be in the way.
const GOAL_ROOM: float = 3.0
## A mood is seen for this long at least, unless there is a danger, and the one of a danger goes on for this long after it.
const MOOD_SECONDS: float = 1.2
const ALERT_SECONDS: float = 1.5
const URGENT: Array[StringName] = [&"alert", &"scared"]
const CLOSE_EYE: float = 4.0
const OVER_HEAD: float = 2.1
## How much of their turns it makes with them, of 1: with none it would fall behind, over the crosshair.
const ALONG: float = 0.5
const TEXT_HEIGHT: float = 0.365 * NexoModel.SIZE

var session: GameSession
var hud: Hud
var station: Station
## The way out of the place.
var door: GoalMark
var rules: CompanionRules = CompanionRules.load_default()
var memory: CompanionMemory = CompanionMemory.new()
var mind: CompanionMind = CompanionMind.new(rules, memory)
var body: CompanionBody = NexoModel.new()
## Where the game is now; empty if nobody plays.
var place: StringName = &""
## One of CompanionRules.MANNERS, and if it may bring pieces: see behave().
var manner: StringName = CompanionRules.AWAY
var may_fetch: bool = false
var mood: StringName = &"calm"
## What it has been told to do, or null: see take_part().
var part: CompanionPart
## Until when it goes on as it is.
var _mood_until: float = 0.0

var _view: CompanionMind.View = CompanionMind.View.new()
var _is_new_run: bool = true
var _is_new_visit: bool = true
var _think_in: float = 0.0
var _thought_at: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
## Where the player looked in the tick before, and where they were.
var _yaw: float = 0.0
var _player_at: Vector3 = Vector3.ZERO
## How long it has been doing what it does, and behind something.
var _time: float = 0.0
var _lost: float = 0.0
var _glance_in: float = 0.0
var _cheer: float = 0.0
## Since the player was hurt.
var _hurt_ago: float = INF
## WARN
var _threat: Enemy
var _danger_at: Vector3 = Vector3.ZERO
var _threat_time: float = 0.0
## -1 for the left and 1 for the right: one right behind does not make it go from one to the other.
var _side: float = -1.0
## Until when it leaves each enemy alone, by its id.
var _known: Dictionary[int, float] = {}
## When it told of each one, and the last time of all.
var _told: Dictionary[int, float] = {}
var _told_at: float = -INF
var _clock: float = 0.0
## FETCH
var _piece: Debris
var _is_carrying: bool = false
var _fetch_in: float = 0.0
var _dropped: Debris
var _dropped_ago: float = INF
## SHOW
var _shown: StringName = &""
var _show_in: float = 0.0
var _times: Dictionary[StringName, int] = {}
## If they were already on their way to another place in the thought before: see _note_the_way().
var _was_crossing: bool = false
## Where they have to go, how near they have been and for how long they have not come any nearer.
var _goal_of_now: Vector3 = Vector3.INF
var _nearest: float = INF
var _astray: float = 0.0
## INVESTIGATE. The ones that are left on this visit, and how many it will look at.
var _sights: Array[Vector3] = []
var _sights_left: int = 0
var _sight: Vector3 = Vector3.INF
var _sight_time: float = 0.0
## HIDE
var _blast_at: Vector3 = Vector3.ZERO
var _blast_left: float = 0.0
var _attack_spots: PackedVector3Array = []
var _attack_kinds: Array[StringName] = []
var _next_attack: int = 0
var _say_in: float = 0.0
var _text: Label3D = Label3D.new()
var _text_time: float = 0.0
## From the player to where it wants to be, and from where it is on.
var _reach: ShapeCast3D = _create_probe()
var _step: ShapeCast3D = _create_probe()


func _ready() -> void:
	_attack_spots.resize(ATTACKS)
	_attack_kinds.resize(ATTACKS)
	add_child(body)
	add_child(_reach)
	_reach.top_level = true
	add_child(_step)
	_add_text()
	session.enemy_spawned.connect(_on_enemy_spawned)
	session.player_hurt.connect(func(_amount: float) -> void: _hurt_ago = 0.0)
	session.wave_cleared.connect(_on_wave_cleared)
	session.game_over.connect(func(_score: int, _best: int) -> void: _on_game_over())
	session.pause_changed.connect(func(is_paused: bool) -> void:
		if is_paused:
			memory.save_file())
	session.blasted.connect(_fear_blast.bind(0.0))
	session.struck.connect(_fear_blast.bind(0.0))
	session.player.teleported.connect(_jump_back)
	session.vortex.absorbed.connect(_on_absorbed)
	station.grid.started.connect(_on_generator_started)
	Settings.changed.connect(_follow_settings)
	_vanish()


func _exit_tree() -> void:
	leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		memory.save_file()


func begin_run() -> void:
	leave()
	_is_new_run = true


## The game is there, and everybody knows its floor.
func settle(id: StringName) -> void:
	leave()
	place = id
	_is_new_visit = true
	_follow_settings()


## How it has to be from now on. fetches: there is a fight in which a piece more or less is no harm.
func behave(new_manner: StringName, fetches: bool) -> void:
	manner = new_manner
	may_fetch = fetches
	_follow_settings()
	_think_again()


## From now on it does only this, and nothing of what it would want. null: what it wants again, from where it is.
func take_part(new_part: CompanionPart) -> void:
	if part == new_part:
		return
	part = new_part
	if is_here():
		_end(mind.wish)
		mind.wish = Wish.FOLLOW
	body.visible = part == null or not part.is_hidden
	body.point_at(Vector3.INF)
	_think_again()


## At once, without crossing what is in between.
func jump_to(at: Vector3) -> void:
	_lost = 0.0
	_velocity = Vector3.ZERO
	_goal = at
	global_position = at
	reset_physics_interpolation()


## They have been together for long enough, in any game.
func knows_them() -> bool:
	return memory.bond >= rules.of(&"bond")["known"]


## Glad to see them: with words if it knows them, and with its name if it does not.
func greet() -> void:
	_cheer = rules.of(&"bond")["cheer_seconds"]
	# However little it is since the last one: this one is not to be missed.
	_say_in = 0.0
	_say("companion.hello" if knows_them() else NAME_TEXT)


## Nothing of it is left there. It does not come back until somebody says how.
func leave() -> void:
	take_part(null)
	place = &""
	manner = CompanionRules.AWAY
	may_fetch = false
	_vanish()
	_times.clear()
	_sights.clear()
	memory.save_file()


func is_here() -> bool:
	return visible


## It stays at home, or comes, at once.
func _follow_settings() -> void:
	var is_wanted: bool = not place.is_empty() and manner != CompanionRules.AWAY and Settings.data.companion and rules.is_valid()
	if is_wanted and not is_here():
		_appear()
	elif not is_wanted and is_here():
		_vanish()
		memory.save_file()


func _appear() -> void:
	_view = CompanionMind.View.new()
	mind.wish = Wish.FOLLOW
	_think_in = 0.0
	_thought_at = _clock
	_glance_in = 0.0
	_fetch_in = rules.of(&"fetch")["every"] * 0.5
	_show_in = 0.0
	_hurt_ago = INF
	if _is_new_visit:
		_begin_visit()
	show()
	set_physics_process(true)
	body.process_mode = Node.PROCESS_MODE_INHERIT
	_change_mood(&"calm")
	_jump_back()
	if part != null:
		jump_to(part.at)
	if _is_new_run:
		_is_new_run = false
		# Whoever gives it a part says when.
		if memory.runs > 0 and part == null:
			if _has_told_its_name():
				_say("companion.hello")
			_cheer = rules.of(&"bond")["cheer_seconds"]
		memory.note_run()
		_grow("run")
		greeted.emit()


## It may stay at home and come back during it: it is still the same one.
func _begin_visit() -> void:
	_is_new_visit = false
	# They may still be coming in.
	_was_crossing = session.is_crossing
	_goal_of_now = Vector3.INF
	_astray = 0.0
	memory.note(&"visited", place)
	_sights = session.arena.sights()
	if not station.place.is_empty():
		_sights.append(station.generator.global_position + Generator.PIVOT)
	_sights_left = mind.sights_in(place)


func _vanish() -> void:
	_let_go()
	_threat = null
	_piece = null
	_dropped = null
	_known.clear()
	_told.clear()
	_told_at = -INF
	_shown = &""
	_blast_left = 0.0
	_cheer = 0.0
	_quiet_text()
	_attack_kinds.fill(&"")
	hide()
	set_physics_process(false)
	body.process_mode = Node.PROCESS_MODE_DISABLED


func _physics_process(delta: float) -> void:
	if not session.is_settled():
		return
	_count(delta)
	if part != null:
		_play_part(delta)
		return
	_think_in -= delta
	if _think_in <= 0.0:
		_think()
	_act(delta)
	_move(delta)
	_player_at = session.player.global_position
	_hold_piece()


func _count(delta: float) -> void:
	_clock += delta
	_time += delta
	_view.quiet += delta
	_hurt_ago += delta
	_dropped_ago += delta
	_fetch_in -= delta
	_show_in -= delta
	_blast_left -= delta
	_glance_in -= delta
	_cheer -= delta
	_say_in -= delta
	if _text.visible:
		_text_time -= delta if not _is_somebody_talking() else INF
		_text.modulate.a = clampf(_text_time * 4.0, 0.0, 1.0)
		if _text_time <= 0.0:
			if _text.text == NAME_TEXT and not _is_somebody_talking():
				memory.note(&"told", NAME)
			_quiet_text()


# ---- What it sees

func _think() -> void:
	_think_in = rules.of(&"think")["every"]
	# What happens may have made it think before its time.
	var every: float = _clock - _thought_at
	_thought_at = _clock
	_grow("minute", every / 60.0)
	_look_around(every)
	if not _view.is_still and not _has_told_its_name():
		# They have not met it in the dock: they come from before it was there, or from the other mode.
		_say(NAME_TEXT)
	var before: CompanionMind.Wish = mind.wish
	if mind.decide(_view) != before:
		_end(before)
		_begin(mind.wish)
	_feel(&"happy" if _cheer > 0.0 and mind.wish in [Wish.FOLLOW, Wish.REST] else MOODS[mind.wish])


func _look_around(every: float) -> void:
	# First: coming back leaves what it was doing, and then there is something else to see.
	_look_for_the_way_back(every)
	_view.is_still = session.is_crossing or manner == CompanionRules.STILL
	_look_at_the_goal(every)
	_note_the_way()
	var is_pressed: bool = _hurt_ago < rules.of(&"fetch")["calm"] or not session.projectiles.is_empty()
	var is_seen: bool = false
	for enemy: Enemy in session.enemies:
		is_pressed = is_pressed or enemy.is_charging()
		is_seen = is_seen or enemy.sees_player
	if is_pressed or is_seen:
		_view.quiet = 0.0
	_look_for_threats(every)
	_view.is_blast_near = _blast_left > 0.0
	if mind.wish != Wish.FETCH:
		_piece = _find_piece() if may_fetch and not is_pressed and _fetch_in <= 0.0 \
				and session.vortex.model.load_ratio() <= rules.of(&"fetch")["little"] else null
	_view.can_fetch = may_fetch and _is_there(_piece)
	if mind.wish != Wish.SHOW:
		_shown = _choose_what_to_show()
	_view.can_show = not _shown.is_empty()
	if mind.wish != Wish.INVESTIGATE:
		_sight = _choose_sight()
	_view.has_sight = _sight.is_finite()


## The most dangerous of those that are out of the screen.
func _look_for_threats(every: float) -> void:
	var before: Enemy = _threat if is_instance_valid(_threat) else null
	var worst: Enemy = null
	var most: float = 0.0
	for enemy: Enemy in session.enemies:
		var is_aiming: bool = enemy.is_charging()
		if not is_aiming and _known.get(enemy.get_instance_id(), 0.0) > _clock:
			continue
		var danger: float = mind.danger(enemy.kind, enemy.warns_in(), is_aiming)
		if danger > 0.0 and enemy == before:
			# It does not go from one to another for little.
			danger += rules.of(&"warn")["better"]
		if danger > most and not _is_in_view(enemy.global_position):
			most = danger
			worst = enemy
	_threat_time = _threat_time + every if worst == before else 0.0
	if worst != null and worst == before and not worst.is_charging() and _threat_time > rules.of(&"warn")["hold"]:
		# They know, and nothing comes of it.
		_known[worst.get_instance_id()] = _clock + rules.of(&"warn")["rest"]
		worst = null
		most = 0.0
	if before != null and worst != before and mind.wish == Wish.WARN and before.health > 0.0 and _is_in_view(before.global_position):
		_grow("warned")
	_threat = worst
	_view.threat = minf(most, 1.0)
	if worst != null and mind.wish == Wish.WARN:
		_warn()


## If the player sees it, as the arrows of the Hud understand it.
func _is_in_view(at: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return Arrivals.angle_from(session.player, at) <= Arrivals.SEEN_ANGLE
	return not camera.is_position_behind(at) and get_viewport().get_visible_rect().has_point(camera.unproject_position(at))


## A light one that lies near the player, out of the reach of their hand, with nothing in between.
func _find_piece() -> Debris:
	var fetch: Dictionary = rules.of(&"fetch")
	var from: Vector3 = session.player.vortex_center()
	var best: Debris = null
	var nearest: float = mind.fetch_reach()
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE or piece.mass_value > fetch["heaviest"] or piece.is_queued_for_deletion():
			continue
		var distance: float = piece.global_position.distance_to(from)
		if distance >= fetch["least"] and distance < nearest and session.arena.is_inside(piece.global_position) \
				and _free_part(from, piece.global_position + Vector3.UP * GRAB_HEIGHT) >= 1.0:
			best = piece
			nearest = distance
	return best


## piece: a Debris, null or one that is no more.
static func _is_there(piece: Variant) -> bool:
	return is_instance_valid(piece) and (piece as Debris).is_inside_tree() and not (piece as Debris).is_queued_for_deletion()


func _choose_what_to_show() -> StringName:
	if _show_in > 0.0:
		return &""
	if _can_show_again(station.place) and not station.is_on and not station.is_feeding() \
			and not station.generator.covers(session.player.global_position) \
			and mind.is_worth_showing(station.place, session.vortex.model.load_ratio()):
		return station.place
	if session.enemies.is_empty() and session.director.break_left() > 0.0 and door.visible and _can_show_again(DOOR) \
			and not mind.do_they_know(DOOR):
		return DOOR
	if not door.visible and _astray >= rules.of(&"show")["astray"] and session.enemies.is_empty() and _can_show_again(GOAL):
		return GOAL
	return &""


## In the endless mode it is the door.
func _look_at_the_goal(every: float) -> void:
	var at: Vector3 = hud.goal
	if not at.is_finite() or not _goal_of_now.is_finite() or at.distance_to(_goal_of_now) > SAME_GOAL:
		_nearest = INF
		_times.erase(GOAL)
	_goal_of_now = at
	var distance: float = at.distance_to(session.player.global_position) if at.is_finite() else 0.0
	if distance < _nearest - SAME_GOAL:
		_nearest = distance
		_astray = 0.0
	else:
		_astray += every


func _can_show_again(what: StringName) -> bool:
	return not what.is_empty() and _times.get(what, 0) < rules.of(&"show")["most"]


## The nearest one to the player, of those that they could walk to.
func _choose_sight() -> Vector3:
	var best: Vector3 = Vector3.INF
	if _sights_left <= 0 or _view.quiet < rules.of(&"investigate")["calm"]:
		return best
	var nearest: float = rules.of(&"investigate")["reach"]
	var from: Vector3 = session.player.vortex_center()
	for sight: Vector3 in _sights:
		var distance: float = sight.distance_to(from)
		if distance < nearest and sight.distance_to(_goal_of_now) > GOAL_ROOM and _free_part(from, sight + (from - sight).limit_length(_away())) >= 1.0:
			best = sight
			nearest = distance
	return best


## Too far, or too long behind something: it comes back at once.
func _look_for_the_way_back(every: float) -> void:
	var from: Vector3 = session.player.vortex_center()
	var is_behind: bool = _is_beside() and _free_part(from, global_position) < 1.0
	_lost = _lost + every if is_behind else 0.0
	if _lost > rules.of(&"move")["lost"] or from.distance_to(global_position) > rules.of(&"move")["far"]:
		_jump_back()


# ---- What it does

func _begin(wish: CompanionMind.Wish) -> void:
	_time = 0.0
	match wish:
		Wish.WARN:
			_warn()
		Wish.SHOW:
			_times[_shown] = _times.get(_shown, 0) + 1
			if _times[_shown] == 1:
				_say("companion.here" if _shown == station.place else "companion.way")
			showed.emit(_shown)
		Wish.INVESTIGATE:
			_sights.erase(_sight)
			_sights_left -= 1
			_sight_time = 0.0


func _end(wish: CompanionMind.Wish) -> void:
	match wish:
		Wish.FETCH:
			_finish_fetching()
		Wish.SHOW:
			_finish_showing()
		Wish.INVESTIGATE:
			_sight = Vector3.INF


## Something is over: what comes next is decided now.
func _think_again() -> void:
	_think_in = 0.0


func _act(delta: float) -> void:
	var player: Player = session.player
	var look: Vector3 = player.vortex_center() + player.aim_direction() * LOOK_AHEAD
	var point: Vector3 = Vector3.INF
	_note_the_view()
	match mind.wish:
		Wish.FOLLOW:
			# After a danger it stays a moment on that side, and looks there: there may be more.
			_goal = _beside(mind.follow_spot() if mood != &"alert" else mind.warn_spot(Vector3(_side, 0.0, 0.0)))
			if mood == &"alert":
				look = _danger_at
			elif _glance_in < 0.0:
				_glance_in = mind.glance_seconds()
			elif _glance_in > mind.glance_seconds() - GLANCE_SECONDS or _cheer > 0.0:
				look = player.global_position + Vector3.UP * HEAD_HEIGHT
		Wish.REST:
			_goal = _beside(mind.rest_spot())
		Wish.WARN:
			if is_instance_valid(_threat):
				look = _threat.global_position
				_danger_at = look
				point = look
			var way: Vector3 = _way_to(look)
			if absf(way.x) > SURE_SIDE:
				_side = signf(way.x)
			_goal = _beside(mind.warn_spot(Vector3(_side, 0.0, way.z)))
		Wish.HIDE:
			look = _blast_at
			_goal = _beside(mind.hide_spot(_way_to(_blast_at)))
			if _blast_left <= 0.0:
				_think_again()
		Wish.SHOW:
			look = _shown_at()
			point = look
			_goal = _beside(mind.show_spot(_way_to(look)))
			if _time >= rules.of(&"show")["seconds"]:
				_finish_showing()
				_think_again()
		Wish.INVESTIGATE:
			look = _sight
			_investigate(delta)
		Wish.FETCH:
			look = _fetch()
	body.look_at_point(look)
	body.point_at(point)


func _warn() -> void:
	if not is_instance_valid(_threat) or _clock - _told_at < rules.of(&"warn")["gap"] \
			or _clock - _told.get(_threat.get_instance_id(), -INF) < rules.of(&"warn")["again"]:
		return
	_told_at = _clock
	_told[_threat.get_instance_id()] = _clock
	if mind.fear(_threat.kind) > 0.0:
		_say("companion.careful")
	warned.emit(_threat.global_position, _threat.kind)


func _shown_at() -> Vector3:
	match _shown:
		DOOR:
			return door.global_position + Vector3.UP * 1.5
		GOAL:
			return _goal_of_now if _goal_of_now.is_finite() else session.player.vortex_center()
	return station.generator.global_position + Generator.PIVOT


func _finish_showing() -> void:
	if not _shown.is_empty():
		_show_in = rules.of(&"show")["every"]
	_shown = &""


func _away() -> float:
	return rules.of(&"investigate")["away"]


## On the side of the player, not to be behind it.
func _investigate(delta: float) -> void:
	var out: Vector3 = session.player.vortex_center() - _sight
	_goal = _sight + out.limit_length(_away())
	var is_near: bool = global_position.distance_to(_goal) < _away()
	_sight_time += delta if is_near else 0.0
	var is_done: bool = _sight_time >= rules.of(&"investigate")["seconds"]
	if is_done:
		investigated.emit()
	if is_done or _time > rules.of(&"investigate")["patience"]:
		_sight = Vector3.INF
		_goal = global_position
		_think_again()


## Returns what it looks at.
func _fetch() -> Vector3:
	var fetch: Dictionary = rules.of(&"fetch")
	if not _is_there(_piece) or (not _is_carrying and _piece.state != Debris.State.LOOSE) or _time > fetch["patience"]:
		# Somebody else took it, or it is taking too long.
		_finish_fetching()
		_think_again()
		return session.player.vortex_center()
	if _is_carrying:
		_goal = _beside(mind.drop_spot())
		if global_position.distance_to(_goal) < DROP_DISTANCE:
			_dropped = _piece
			_dropped_ago = 0.0
			_finish_fetching()
			fetched.emit()
			_think_again()
		return session.player.vortex_center()
	_goal = _piece.global_position + Vector3.UP * GRAB_HEIGHT
	if global_position.distance_to(_goal) < GRAB_DISTANCE:
		_is_carrying = true
		# Nobody else can take it now.
		_piece.capture(Vector3.ZERO)
		body.carry(_piece)
	return _piece.global_position


func _finish_fetching() -> void:
	_let_go()
	_piece = null
	_fetch_in = rules.of(&"fetch")["every"]


## Where there is room for it.
func _let_go() -> void:
	if not _is_carrying:
		return
	_is_carrying = false
	body.carry(null)
	if not _is_there(_piece):
		return
	var to: Vector3 = _piece.global_position
	var from: Vector3 = session.player.vortex_center()
	if from.distance_to(to) < Vortex.CAPTURE_RADIUS + 1.0:
		var room: SphereShape3D = SphereShape3D.new()
		room.radius = PIECE_ROOM
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		query.shape = room
		query.collision_mask = _reach.collision_mask
		query.transform.origin = from
		query.motion = to - from
		to = from + query.motion * get_world_3d().direct_space_state.cast_motion(query)[0]
	_piece.release(Transform3D(_piece.global_basis.orthonormalized(), to), Vector3.ZERO)


func _hold_piece() -> void:
	if _is_carrying and _is_there(_piece):
		_piece.move_in_orbit(Transform3D(_piece.global_basis, global_position + Vector3.DOWN * HANG), 0.0)


func _play_part(delta: float) -> void:
	body.visible = not part.is_hidden
	if not part.is_hidden:
		_change_mood(part.mood)
	body.look_at_point(part.look)
	body.point_at(part.point)
	_goal = part.at
	_yaw = session.player.look_yaw
	_player_at = session.player.global_position
	_steer(part.is_hurried, part.carried, delta)
	global_position += _velocity * delta


# ---- How it moves

## What it does now is next to the player, and goes with them.
func _is_beside() -> bool:
	return not (mind.wish == Wish.INVESTIGATE or (mind.wish == Wish.FETCH and not _is_carrying))


## spot: in the space of the player. As far that way as there is room.
func _beside(spot: Vector3) -> Vector3:
	var player: Player = session.player
	# Over their head: with a wall at its side it stays there, and not in front of their back.
	var from: Vector3 = player.global_position + Vector3.UP * OVER_HEAD
	var turn: Basis = Basis(Vector3.UP, player.look_yaw)
	if hud.goal.is_finite():
		spot = mind.clear_of_goal(spot, (hud.goal - player.global_position) * turn)
	spot = mind.clear_of_the_way(mind.in_view(spot), (global_position - player.global_position) * turn)
	var to: Vector3 = player.global_position + turn * spot
	return from.lerp(to, _free_part(from, to))


## As the camera of the game is now, also while a scene has its own.
func _note_the_view() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var player: Player = session.player
	var size: Vector2 = get_viewport().get_visible_rect().size
	var up: float = tan(deg_to_rad(CameraRig.vertical_fov(size, Settings.data.view_degrees)) / 2.0)
	mind.see(minf(CameraRig.aim_origin(player).distance_to(camera.global_position), CameraRig.farthest(player.look_pitch)),
			player.look_pitch, Vector2(up * size.x / maxf(size.y, 1.0), up))


## To a point, over the floor and in the space of the player.
func _way_to(at: Vector3) -> Vector3:
	var way: Vector3 = (at - session.player.global_position) * Basis(Vector3.UP, session.player.look_yaw)
	way.y = 0.0
	return way.normalized()


## How much of that way it could fly, from 0 to 1.
func _free_part(from: Vector3, to: Vector3) -> float:
	_reach.global_position = from
	_reach.target_position = to - from
	_reach.force_shapecast_update()
	return _reach.get_closest_collision_safe_fraction()


## A critically damped spring that goes along with the player.
func _move(delta: float) -> void:
	# With a wall behind, the camera comes closer all at once.
	var is_hurried: bool = mind.wish == Wish.WARN or mind.wish == Wish.HIDE or (_is_beside() and mind.eye < CLOSE_EYE)
	var turned: float = angle_difference(_yaw, session.player.look_yaw) / delta
	_yaw = session.player.look_yaw
	var carried: Vector3 = Vector3.ZERO
	if _is_beside():
		# Whoever is carried may stand still on what moves.
		carried = (session.player.global_position - _player_at) / delta if session.player.is_carried else session.player.velocity
		carried += (Vector3.UP * turned).cross(_goal - session.player.global_position) * ALONG
	_steer(is_hurried, carried, delta)
	_advance(_velocity * delta, true)


func _steer(is_hurried: bool, carried: Vector3, delta: float) -> void:
	var move: Dictionary = rules.of(&"move")
	var stiffness: float = move["hurry"] if is_hurried else move["calm"]
	# Twice that is what the damper holds at that speed.
	var pull: Vector3 = ((_goal - global_position) * stiffness).limit_length(move["fastest"] * 2.0)
	_velocity += ((pull - (_velocity - carried) * 2.0) * stiffness).limit_length(move["sharpest"]) * delta


## Along what is in its way, and never through it.
func _advance(motion: Vector3, slides: bool) -> void:
	_step.target_position = motion
	_step.force_shapecast_update()
	var free: float = _step.get_closest_collision_safe_fraction()
	global_position += motion * free
	if free >= 1.0 or not slides or not _step.is_colliding():
		return
	var normal: Vector3 = _step.get_collision_normal(0)
	_velocity = _velocity.slide(normal)
	_advance((motion * (1.0 - free)).slide(normal), false)


## Next to the player at once.
func _jump_back() -> void:
	_player_at = session.player.global_position
	if not is_here() or part != null:
		return
	if mind.wish != Wish.FOLLOW:
		_end(mind.wish)
		mind.wish = Wish.FOLLOW
	_yaw = session.player.look_yaw
	_note_the_view()
	global_position = session.player.global_position
	jump_to(_beside(mind.follow_spot()))


static func _create_probe() -> ShapeCast3D:
	var probe: ShapeCast3D = ShapeCast3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = RADIUS
	probe.shape = ball
	probe.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	probe.max_results = 1
	probe.enabled = false
	return probe


# ---- What happens

func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.charging_started.connect(func(_who: Enemy, _seconds: float) -> void: _think_again())
	enemy.fired.connect(func(from: Vector3, _way: Vector3) -> void: _note_attack(from, enemy.kind))
	enemy.strike_aimed.connect(func(at: Vector3, radius: float, seconds: float, _damage: float) -> void:
		_note_attack(at, enemy.kind)
		_fear_blast(at, radius, seconds))


func _note_attack(at: Vector3, kind: StringName) -> void:
	_attack_spots[_next_attack] = at
	_attack_kinds[_next_attack] = kind
	_next_attack = (_next_attack + 1) % ATTACKS


## in_seconds: when it will burst.
func _fear_blast(at: Vector3, radius: float, in_seconds: float) -> void:
	if not is_here() or global_position.distance_to(at) > radius + mind.blast_reach():
		return
	_blast_at = at
	_blast_left = in_seconds + rules.of(&"hide")["seconds"]
	_think_again()


func _on_wave_cleared(_wave: int) -> void:
	if not is_here():
		return
	_grow("wave")
	if mind.cheers():
		_cheer = rules.of(&"bond")["cheer_seconds"]
	memory.save_file()


func _on_absorbed(piece: Debris) -> void:
	if piece == _dropped and _dropped_ago < TAKEN_SECONDS:
		_dropped = null
		_grow("fetched")


func _on_generator_started(id: StringName) -> void:
	if is_here():
		_note_done(id)
		if _times.has(id):
			_grow("started")
		_times.erase(id)


## If they have just gone in by a door of this place.
func _note_the_way() -> void:
	if session.is_crossing and not _was_crossing:
		_note_done(DOOR)
	_was_crossing = session.is_crossing


func _note_done(what: StringName) -> void:
	memory.note(&"heeded" if _times.has(what) else &"alone", what)


func _on_game_over() -> void:
	if is_here():
		memory.note(&"down", _culprit())
	leave()


## Who ended the run.
func _culprit() -> StringName:
	if session.hurt_cause == GameSession.HurtCause.OVERLOAD:
		return &"overload"
	for i: int in ATTACKS:
		var last: int = posmod(_next_attack - 1 - i, ATTACKS)
		if not _attack_kinds[last].is_empty() and _attack_spots[last].distance_to(session.hurt_from) < SAME_SPOT:
			return _attack_kinds[last]
	if session.director.event == &"rain" and session.hurt_cause == GameSession.HurtCause.STRIKE:
		return &"rain"
	var nearest: Enemy = null
	for enemy: Enemy in session.enemies:
		if enemy.global_position.distance_to(session.hurt_from) < (NEAR_SPOT if nearest == null
				else nearest.global_position.distance_to(session.hurt_from)):
			nearest = enemy
	return nearest.kind if nearest != null else &""


func _grow(by: String, times: float = 1.0) -> void:
	var before: int = mind.level()
	memory.grow(rules.of(&"bond")[by] * times)
	if mind.level() > before:
		bond_grew.emit(mind.level())


## What it would show now, if it has shown the one before for long enough.
func _feel(next: StringName) -> void:
	if next == mood:
		if mood == &"alert":
			_mood_until = _clock + ALERT_SECONDS
	elif next in URGENT or _clock >= _mood_until:
		_change_mood(next)


func _change_mood(next: StringName) -> void:
	if next != mood:
		mood = next
		_mood_until = _clock + (ALERT_SECONDS if mood == &"alert" else MOOD_SECONDS)
		body.show_mood(mood)
		mood_changed.emit(mood)


# ---- What it says

## Seldom: most of the time its light and its gestures are enough.
func _say(key: String) -> void:
	if _say_in > 0.0 or _is_somebody_talking():
		return
	_say_in = rules.of(&"text")["every"]
	_text_time = rules.of(&"text")["seconds"]
	_text.text = key
	_text.modulate.a = 1.0
	_text.show()


func _has_told_its_name() -> bool:
	return memory.count(&"told", NAME) > 0


func _is_somebody_talking() -> bool:
	return hud.barks.is_busy()


func _quiet_text() -> void:
	_text_time = 0.0
	_text.hide()


func _add_text() -> void:
	_text.font = NeonTheme.get_theme().default_font
	_text.font_size = 48
	_text.outline_size = 18
	_text.outline_modulate = Color(0.0, 0.12, 0.2, 0.95)
	_text.pixel_size = 0.005
	_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_text.position = Vector3.UP * TEXT_HEIGHT
	add_child(_text)
