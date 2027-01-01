class_name CompanionStage
extends Node
## Nexo in the story: the moments that are its own. Each one is played over what its step or its shot already had: nothing
## waits for it, and without Nexo nothing is missed. How it is in the rest of each step is in the story itself, as `nexo`.
##
## A scene is a function that is called on each tick and changes _part, which is what Companion does meanwhile.

## How close the story has made it, from each of these steps on: see CompanionMind.trust.
const TRUST: Dictionary[StringName, float] = {&"dock_guard": 0.1, &"hangar_back": 0.5, &"plaza_out": 0.75, &"leap_home": 1.0}
## The steps without shots that begin with one of its moments.
const SCENES: Array[StringName] = [&"training", &"dock_guard", &"hangar_line", &"plaza_out", &"leap_out", &"leap_home", &"close_walk"]
## What flies to its light: it is never in the same place twice.
const SWING: Vector3 = Vector3(0.05, 0.07, 0.05)
## Over the shoulder of the player, in the shots in which they are seen: to the right, up and back.
const SHOULDER: Vector3 = Vector3(-0.72, 1.78, 0.05)
## Coming back to them: when it is with them again, and the longest that it can take.
const BACK_DISTANCE: float = 0.9
const BACK_SECONDS: float = 6.0

## Where it was all those years, on the floor of the dock, and how far from the middle of the crate it is caught.
const CRATE: Vector3 = Vector3(1.9, 0.0, -0.9)
const CRATE_ROOM: float = 1.5
const CAUGHT: Vector3 = Vector3(-0.3, 0.15, 0.5)
const LOOSENED: float = 0.35
## Its light, while it has no strength: how often it comes, and for how long.
const BLINK: Vector2 = Vector2(1.5, 0.4)
## The goals of the training in which the crate has already been moved, or should have.
const AFTER_CRATE: Array[StringName] = [&"shield", &"launch"]
## Of the line of the hangar: where it stops them, how long it doubts once they have crossed, and how much it goes with them.
const AT_LINE: Vector3 = Vector3(2.5, 1.45, 0.9)
## Before they go to it: from the line to their face, again and again.
const IN_FRONT: Vector3 = Vector3(0.95, 1.5, -1.9)
const TUG_SECONDS: Vector2 = Vector2(1.1, 3.6)
const DOUBT_SECONDS: float = 1.7
## The bed of house 41: over it, and on the pillow.
const OVER_BED: Vector3 = Vector3(14.0, 1.45, -34.5)
const PILLOW: Vector3 = Vector3(13.75, 0.95, -35.25)
const WAKES_SECONDS: float = 1.1
## The shot of house 41 in which nobody talks.
const SILENT_SHOT: int = 3
## Inside the airlock of the roof.
const IN_LOCK: Vector3 = Vector3(-60.4, 1.5, -1.6)
const AFRAID: Vector3 = Vector3(-1.0, 1.9, -1.0)
const SKY_SECONDS: float = 1.5
## It comes over where they land, and it takes this long to be with them.
const LIGHT_HEIGHT: float = 1.9
const CROSSING_SECONDS: float = 2.6
const GLAD_SECONDS: float = 1.5
## In a leap, ahead of them.
const AHEAD: Vector3 = Vector3(-1.5, 1.9, -1.6)
## On the floor where it lies.
const BY_GUARDIAN: Vector3 = Vector3(2.2, 2.3, 4.2)
## Between them and the core; by the cage; and before the dark, from where it is seen to turn round and leave.
const WITH_ECO: Vector3 = Vector3(0.9, 2.1, 2.8)
const BY_CAGE: Vector3 = Vector3(-1.5, 2.5, -1.0)
const IN_DARK: Vector3 = Vector3(1.5, 5.5, 18.0)
const TURNS_SECONDS: float = 2.3
## The circle in which they let go of the glove, and the one in which the sentinels say that they stay.
const GLOVE_MARK: int = 3
const STAYING_MARK: int = 3
## The one that says it, and where Nexo is in front of it.
const STAYING: Vector3 = Vector3(-6.4, 0.0, 6.0)
const BEFORE_IT: Vector3 = Vector3(1.35, 1.75, 0.35)
const BOW_DISTANCE: float = 9.0
const BOW_SECONDS: Vector2 = Vector2(0.9, 1.3)
const BOW: float = 0.5
const LEAVES_SECONDS: float = 2.6
## To their window, after the end: how near it they are when it comes, and how long it takes at most.
const COMES_DISTANCE: float = 22.0
const COMES_SECONDS: float = 5.0
const DECK_DOOR: Vector3 = Vector3(1.1, 1.7, -23.5)
## In the other seat of the cabin, and over who is in it.
const SEAT: Vector3 = Vector3(0.97, 0.98, -0.86)
const OVER_SPEAKER: Vector3 = Vector3(0.97, 1.47, -0.86)

var campaign: CampaignDirector
var companion: Companion
var player: Player
var session: GameSession

var _part: CompanionPart = CompanionPart.new()
## Called on each tick; empty if it does what it wants.
var _scene: Callable = Callable()
## Since the scene began, and since something in it did.
var _time: float = 0.0
var _since: float = 0.0
var _has_happened: bool = false
## For how long they have been near enough to see what it does.
var _near_time: float = 0.0
## Where it was when the scene began.
var _from: Vector3 = Vector3.ZERO
## The shot that is on, as «step/shot», its place in the list, and if it is not ready yet.
var _shot: String = ""
var _index: int = 0
var _is_new_shot: bool = false
## The light that it looks at has begun to go out.
var _goes_out: bool = false
var _crate: Debris
## Each shot in which it is seen, by its step or by any of them.
var _shots: Dictionary[String, Callable] = {
	"dock_meet": _meet,
	"sentinel_down": _stay_by_the_light,
	"farewell_after/dock_door": _stay_by_the_light,
	"leave_dock/dock_door": _wait_at_their_shoulder,
	"leave_dock/dock_exit": _wait_at_their_shoulder,
	"house_41": _lie_down,
	"roof_lock/beach_airlock": _wait_at_their_shoulder,
	"roof_voice/beach_airlock": _wait_at_their_shoulder,
	"guardian_down": _stay_by_the_guardian,
	"ending_close/glove_in_cage": _stay_by_the_cage,
	"ending_close/reactor_dark": _see_it_go_out,
	"vega_back": _wait_at_their_shoulder,
	"vega_window": _wait_at_their_shoulder,
	"vega_waves": _wait_at_their_shoulder,
	"glove_glow": _take_the_seat,
	"ending_release/capsule_vega": _take_the_seat,
	"ending_release/capsule_waves": _take_the_seat,
	"ship_vega": _wait_at_their_shoulder,
}


func _ready() -> void:
	campaign.cutscene.shot_started.connect(_on_shot_started)
	campaign.stroll.stepped_on.connect(_on_stepped_on)
	campaign.marks.mark_started.connect(_on_mark_started)
	session.acted.connect(_on_acted)


func _physics_process(delta: float) -> void:
	if _is_new_shot:
		_enter_shot()
	if not _scene.is_valid() or not companion.is_here() or not session.is_settled():
		return
	_time += delta
	_since += delta
	_scene.call()


## If there is a Nexo for what is told now.
func is_coming() -> bool:
	return Settings.data.companion and companion.rules.is_valid()


## A step begins, and this is how Nexo is in it: as CompanionRules. Its shots come on their own.
func enter(step: Dictionary, manner: StringName) -> void:
	companion.mind.trust = _trust()
	var opening: StringName = _opening(step)
	if _scene.is_valid() and companion.is_here() and not opening.is_empty() and campaign.cutscene.is_showing(opening) \
			and _shot.get_slice("/", 1) == opening:
		# The same picture goes on, and so does what happens in it.
		_shot = _name_of(opening)
		return
	stop()
	if step.has("shots") or step.has("shot"):
		# Until one of them wants it.
		companion.behave(CompanionRules.AWAY, false)
		return
	var id: StringName = step["id"]
	var has_scene: bool = id in SCENES and manner != CompanionRules.AWAY
	if id == &"dock_guard":
		has_scene = has_scene and campaign.model.answers.get(&"farewell", &"") == &"go"
	if has_scene:
		# Before it comes: what it does then is not what it wants.
		companion.take_part(_part)
	companion.behave(manner, step["type"] == &"combat")
	if not has_scene:
		return
	match id:
		&"training":
			_bury()
		&"dock_guard":
			_begin(_come_back, _light())
		&"hangar_line":
			_begin(_stop_them_at_the_line, _line() + AT_LINE)
		&"plaza_out":
			_begin(_wake_up, PILLOW)
		&"leap_out":
			_begin(_be_afraid_of_the_sky, _beside(AFRAID))
		&"leap_home":
			_begin(_come_for_them, _place(&"land_3") + Vector3.UP * LIGHT_HEIGHT)
		&"close_walk":
			_begin(_come_later, DECK_DOOR)


## The shot with which a step begins. Empty without any.
func _opening(step: Dictionary) -> StringName:
	if step.has("shot"):
		return step["shot"]
	var shots: Array = campaign.model.shown(step.get("shots", []))
	return &"" if shots.is_empty() else shots[0]["id"]


func _name_of(shot: StringName) -> String:
	return "%s/%s" % [campaign.model.current()["id"], shot]


## Whatever it was doing for the story, it does no more.
func stop() -> void:
	_scene = Callable()
	_shot = ""
	_is_new_shot = false
	_crate = null
	companion.take_part(null)


func leave() -> void:
	stop()
	companion.mind.trust = 0.0


func _trust() -> float:
	var trust: float = 0.0
	for step: Dictionary in campaign.model.story.steps.slice(0, campaign.model.step + 1):
		trust = TRUST.get(step["id"], trust)
	return trust


## from: where it is at the start, at once. Vector3.INF: where it was.
func _begin(scene: Callable, from: Vector3 = Vector3.INF) -> void:
	_scene = scene
	_time = 0.0
	_near_time = 0.0
	_happen(false)
	_from = from if from.is_finite() else companion.global_position
	_part.at = _from
	_part.is_hidden = false
	_act(&"calm", player.vortex_center())
	companion.take_part(_part)
	if from.is_finite():
		companion.jump_to(from)
	if companion.is_here():
		_scene.call()


func _happen(has_happened: bool = true) -> void:
	_has_happened = has_happened
	_since = 0.0


## How it is now, wherever it goes.
func _act(mood: StringName, look: Vector3, point: Vector3 = Vector3.INF, is_hurried: bool = false) -> void:
	_part.mood = mood
	_part.look = look
	_part.point = point
	_part.is_hurried = is_hurried
	_part.carried = Vector3.ZERO


## Somewhere of their own space: to the right, up and back.
func _beside(spot: Vector3) -> Vector3:
	return player.global_position + Basis(Vector3.UP, player.look_yaw) * spot


func _face() -> Vector3:
	return player.global_position + Vector3.UP * Companion.HEAD_HEIGHT


func _place(id: StringName) -> Vector3:
	var at: Vector3 = (session.arena as Level).point(id)
	return at if at.is_finite() else player.global_position


# ---- The shots

func _on_shot_started(index: int) -> void:
	if campaign.model.current().get("nexo", CompanionRules.AWAY) == CompanionRules.AWAY:
		return
	var shot: String = _name_of(campaign.cutscene.shot_id(index))
	_index = index
	if shot != _shot:
		_shot = shot
		_is_new_shot = true
		_goes_out = false


## Once its place is there, and they are in it.
func _enter_shot() -> void:
	_is_new_shot = false
	var scene: Callable = _scene_of(_shot)
	_scene = Callable()
	companion.take_part(null)
	if not scene.is_valid():
		companion.behave(CompanionRules.AWAY, false)
		return
	if companion.place.is_empty():
		companion.settle(Place.resolve(Place.level_of_shot(_shot.get_slice("/", 1), campaign.model.ending, campaign.cutscene.level)))
	companion.take_part(_part)
	companion.behave(CompanionRules.STILL, false)
	_begin(scene)
	# A new picture shows it where it is going.
	companion.jump_to(_part.at)
	if _goes_out:
		_happen()


func _scene_of(shot: String) -> Callable:
	return _shots.get(shot, _shots.get(shot.get_slice("/", 1), Callable()))


func _wait_at_their_shoulder() -> void:
	_part.at = _beside(SHOULDER) + _swing()
	_act(&"calm", _beside(Vector3(0.0, 1.6, -8.0)))


func _swing() -> Vector3:
	return Vector3(sin(_time * 0.9), sin(_time * 1.7), cos(_time * 1.1)) * SWING


# ---- 1. Need: the dock

## Under a crate, in front of them. It is new there: the other pieces make room.
func _bury() -> void:
	if not companion.is_here():
		companion.take_part(null)
		return
	session.arena.clear_floor(CRATE, CRATE_ROOM)
	_crate = session.spawner.drop_at(Debris.Kind.CRATE, CRATE)
	_crate.rotation.y = 0.35
	_begin(_be_caught, CRATE + CAUGHT)


func _be_caught() -> void:
	_part.at = CRATE + CAUGHT
	_act(&"calm" if fposmod(_time, BLINK.x) < BLINK.y else &"sleepy", _face())
	if _is_loose():
		_begin(_come_out)


## The glove has the crate, or something has moved it, or whoever plays has learned to without it.
func _is_loose() -> bool:
	if not is_instance_valid(_crate) or _crate.is_queued_for_deletion() or _crate.state != Debris.State.LOOSE:
		return true
	return Vector2(_crate.position.x - CRATE.x, _crate.position.z - CRATE.z).length() > LOOSENED \
			or campaign.tutorial.goal() in AFTER_CRATE


## A friend goes to them. A stranger hides behind the bed, and looks out.
func _come_out() -> void:
	if companion.knows_them():
		_come_back()
		_part.mood = &"happy"
		return
	var is_safe: bool = _time > 1.4
	_part.at = Dock.BEHIND_BED + Vector3.UP * (0.45 * smoothstep(3.0, 4.5, _time))
	_act(&"curious" if _time > 4.0 else &"scared", _face(), Vector3.INF, not is_safe)


## From behind the bed to in front of their eyes: see Dock for where they are.
func _meet() -> void:
	var eyes: Vector3 = _beside(Vector3(-0.15, 1.5, -1.15))
	if companion.knows_them():
		var around: float = _time * 5.0
		_part.at = eyes + Basis(Vector3.UP, player.look_yaw) * Vector3(0.45 * sin(around), 0.3 * cos(around), 0.0) * (1.0 - smoothstep(3.0, 4.0, _time))
		_act(&"happy", _face())
	else:
		_part.at = Dock.BEHIND_BED.lerp(Dock.BEHIND_BED + Vector3.UP * 0.5, smoothstep(0.5, 1.6, _time)).lerp(eyes, smoothstep(2.0, 3.6, _time))
		_act(&"scared" if _time < 1.2 else &"curious" if _time < 3.4 else &"calm", _face())
	if not _has_happened and _time > 3.3:
		_happen()
		companion.greet()


# ---- 2. Its habit: a light that goes out

func _light() -> Vector3:
	return _place(&"last_light") + Vector3(0.55, 0.42, 0.2)


func _stay_by_the_light() -> void:
	_part.at = _light() + _swing() * 0.5
	# The light takes this long to begin to fail.
	_act(&"sleepy" if _has_happened and _since > Dock.LIGHT_CHANGES.front() else &"curious", _place(&"last_light"))


func _stay_by_the_guardian() -> void:
	if session.guardian == null:
		return
	var it: Vector3 = session.guardian.global_position * Vector3(1.0, 0.0, 1.0)
	_part.at = it + BY_GUARDIAN + _swing() * 0.5
	if not _has_happened and campaign.cutscene.is_last_shot(_index):
		_happen()
	_act(&"sleepy" if _has_happened and _since > 2.0 else &"curious", it + Vector3.UP * 1.5)


func _on_acted(act: StringName) -> void:
	if act == &"light_out":
		_goes_out = true
		if _scene == _stay_by_the_light and not _is_new_shot:
			_happen()


# ---- 3. Trust: the line of the hangar

func _line() -> Vector3:
	return _place(&"line")


func _on_stepped_on(step: StringName, _mark: int) -> void:
	if step == &"hangar_lane" and companion.is_here():
		_begin(_stop_them_at_the_line)


## It has heard the sentinels: nobody crosses. They do, and it goes after them.
func _stop_them_at_the_line() -> void:
	var line: Vector3 = _line()
	var is_over: bool = player.global_position.z < line.z
	if not _has_happened:
		# From their face to the floor that it guards.
		_part.at = line + AT_LINE + _swing()
		_act(&"alert", line + Vector3(0.0, 0.0, 0.2) if fposmod(_time, 2.4) > 1.5 else _face())
		if campaign.model.current()["id"] == &"hangar_line":
			if is_over:
				_happen()
		elif fposmod(_time, TUG_SECONDS.y) > TUG_SECONDS.x:
			_part.at = _beside(IN_FRONT) + _swing()
			_act(&"alert", _face(), line)
		return
	if _since < DOUBT_SECONDS:
		# One step, and back.
		_part.at = line + AT_LINE + Vector3(0.0, 0.0, -1.8 * sin(_since / DOUBT_SECONDS * PI * 2.0))
		_act(&"scared", _face())
		return
	_part.at = _beside(Vector3(-1.1, 1.75, -0.6))
	_act(&"scared" if is_over else &"calm", _place(&"lever") + Vector3.UP * 1.5, Vector3.INF, true)
	_part.carried = player.velocity


# ---- 4. Rest: house 41

func _lie_down() -> void:
	if _index < SILENT_SHOT:
		_part.at = OVER_BED + Vector3(1.0, 0.3, 2.6)
		_part.is_hidden = true
		_time = 0.0
		return
	_part.is_hidden = false
	_part.at = (OVER_BED + Vector3(1.0, 0.3, 2.6)).lerp(OVER_BED, smoothstep(0.0, 0.8, _time)).lerp(PILLOW, smoothstep(1.3, 2.4, _time))
	_act(&"curious" if _time < 2.2 else &"sleepy", PILLOW if _time < 1.3 else PILLOW + Vector3(0.6, -0.1, 1.5))


func _wake_up() -> void:
	_part.at = PILLOW
	_act(&"sleepy" if _time < WAKES_SECONDS * 0.6 else &"scared", _face())
	if _time > WAKES_SECONDS:
		_begin(_come_back)


# ---- 5. Its choice: the roof

## Nothing of that is for somebody so small. It looks at it, and goes back in.
func _be_afraid_of_the_sky() -> void:
	if _time < SKY_SECONDS:
		_part.at = _beside(AFRAID)
		_act(&"curious" if _time < 0.7 else &"scared", _place(&"hole"))
	else:
		_part.at = IN_LOCK + _swing()
		_act(&"scared", _face(), Vector3.INF, _time < SKY_SECONDS + 1.0)


## They took long. It is crossing all that on its own, and it goes back with them.
func _come_for_them() -> void:
	_part.at = _beside(AHEAD)
	if not _has_happened:
		var way: float = smoothstep(0.0, CROSSING_SECONDS, _time)
		_part.at = _from.lerp(_part.at, way) + Vector3.UP * 0.6 * sin(way * PI * 3.0)
		_act(&"eager", _face(), Vector3.INF, true)
		if way == 1.0:
			_happen()
		return
	if player.is_carried and _since > GLAD_SECONDS:
		var home: Vector3 = _place(&"land_4") + Vector3.UP * 1.0
		_act(&"alert", home, home)
	else:
		_act(&"happy" if _since < GLAD_SECONDS else &"calm", _face() if _since < GLAD_SECONDS else _beside(Vector3(0.0, 1.6, -8.0)))
	_part.carried = player.velocity


# ---- 6. The last light, and what stays behind

func _on_mark_started(step: StringName, mark: int) -> void:
	if not companion.is_here():
		return
	if step == &"close_shift" and mark == GLOVE_MARK:
		_begin(_stay_with_eco)
	elif step == &"release_run":
		if mark == STAYING_MARK:
			_begin(_say_goodbye)
		elif mark > STAYING_MARK and _scene == _say_goodbye:
			_happen()


## Until the last light. The one that it has now is the color of the one that goes.
func _stay_with_eco() -> void:
	_part.at = WITH_ECO + _swing()
	_act(&"proud", Reactor.CORE_POSITION)


func _stay_by_the_cage() -> void:
	_part.at = BY_CAGE + _swing()
	_act(&"proud", Reactor.CORE_POSITION)


func _see_it_go_out() -> void:
	_part.at = IN_DARK + _swing()
	var leaves: bool = _time > TURNS_SECONDS
	_act(&"calm" if leaves else &"sleepy", IN_DARK + Vector3(-0.6, -0.4, 6.0) if leaves else Reactor.CORE_POSITION)


## The ones that stay. It would stay with them too.
func _say_goodbye() -> void:
	# Once they are near enough to see it.
	if _near_time > 0.0 or player.global_position.distance_to(STAYING) < BOW_DISTANCE:
		_near_time += get_physics_process_delta_time()
	var bow: float = sin(PI * clampf((_near_time - BOW_SECONDS.x) / BOW_SECONDS.y, 0.0, 1.0))
	_part.at = STAYING + BEFORE_IT + Vector3.DOWN * BOW * bow
	var it: Vector3 = STAYING + Vector3.UP * 2.0
	_act(&"sleepy" if bow > 0.2 else &"curious", it)
	if not _has_happened:
		return
	# From one to the other, and then it knows.
	_act(&"scared", _face() if fposmod(_since, 1.3) < 0.65 else it)
	if _since > LEAVES_SECONDS:
		_begin(_come_back)


## It was there until the end, and it has found the way.
func _come_later() -> void:
	if not _has_happened:
		_part.at = DECK_DOOR
		_part.is_hidden = true
		var goal: Vector3 = campaign.hud.goal
		if _time > COMES_SECONDS or (goal.is_finite() and player.global_position.distance_to(goal) < COMES_DISTANCE):
			_happen()
			_part.is_hidden = false
		return
	_part.at = _beside(Vector3(-0.85, 1.75, -0.35))
	_part.carried = player.velocity
	_act(&"calm", _beside(Vector3(0.0, 1.6, -8.0)))


func _take_the_seat() -> void:
	_part.at = OVER_SPEAKER if campaign.model.answers.get(&"seat", &"") == &"together" else SEAT
	_act(&"calm", player.glove_position() if _shot.ends_with("glove_glow") else _beside(Vector3(0.0, 1.5, -6.0)))


# ---- And back with them

func _come_back() -> void:
	_part.at = _beside(companion.mind.follow_spot())
	_act(&"eager", _face(), Vector3.INF, _time > 1.0)
	_part.carried = player.velocity
	if companion.global_position.distance_to(_part.at) < BACK_DISTANCE or _time > BACK_SECONDS:
		_scene = Callable()
		companion.take_part(null)
