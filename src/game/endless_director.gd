class_name EndlessDirector
extends Node
## What the endless mode has besides its waves: the upgrades, which a run begins without, and
## the way through the ship. In each place there is a door, always open: whoever stands in its
## light goes on in the next place of PLACES that is open and, after the last one, round again.
## It listens to the session, which knows nothing about it.

## Somebody has the menu in front, or has just answered.
signal changed

## What the player has to know of each phase of the way to another place.
enum Crossing { NONE, OPENING, CLOSING, DARK, ARRIVING }

const EVERY_EVENT: Array[StringName] = [&"low_gravity", &"blackout", &"rain", &"swarm"]
## The places, in order. There can be any number.
## id: as in Place.create(). name: as it is told, in Texts.
## gravity: which part of the usual one it has. light: which part of its lamps works.
## events: the special waves that suit it, at least two. kinds: who can come, by the names of
## GameSession.spawn_enemy(), besides the miniboss; empty for all of them.
## is_secret: it would spoil the story, so it is only open once they have been there in it.
const PLACES: Array[Dictionary] = [
	{"id": &"reactor", "name": "place.reactor", "gravity": 1.0, "light": 1.0, "events": EVERY_EVENT,
			"kinds": [], "is_secret": false},
	{"id": &"cargo_deck", "name": "place.cargo_deck", "gravity": 1.0, "light": 1.0, "events": EVERY_EVENT,
			"kinds": [], "is_secret": false},
	{"id": &"hangar", "name": "place.hangar", "gravity": 1.0, "light": 1.0, "events": EVERY_EVENT,
			"kinds": [], "is_secret": false},
	{"id": &"plaza", "name": "place.plaza", "gravity": 1.0, "light": 1.0, "events": EVERY_EVENT,
			"kinds": [], "is_secret": true},
	# Out in the open: it has no lamps that could go down, and always little weight.
	{"id": &"beach", "name": "place.beach", "gravity": Beach.GRAVITY, "light": 1.0, "events": [&"rain", &"swarm"],
			"kinds": [], "is_secret": true},
]
## What lies on the floor, in the order of Debris.Kind, on each visit to the same place. All
## of them weigh much the same.
const DEBRIS: Array[PackedFloat32Array] = [DebrisSpawner.WEIGHTS, [38.0, 45.0, 8.0, 9.0], [54.0, 10.0, 32.0, 4.0]]
## The way opens, it gets dark, it stays dark at least this long, and it is light again. In
## seconds of real time; all together, no more than three.
const OPENING_SECONDS: float = 0.9
const CLOSING_SECONDS: float = 0.35
const DARK_SECONDS: float = 0.7
const ARRIVING_SECONDS: float = 0.5
## Frames in the dark before the change, which takes long, and after it, so that all that the
## new place needs has been drawn once.
const FRAMES_BEFORE: int = 2
const FRAMES_AFTER: int = 8
## The place is still being loaded: it waits so long with the way open, and no longer.
const LOAD_PATIENCE: float = 6.0
const WAY_NAME: String = "endless.way"
## Of the light of the door: how wide it is, how long one has to stand in it, and how far from
## the player it appears, at least, so that nobody goes in by chance.
const DOOR_RADIUS: float = 1.8
const DOOR_SECONDS: float = 1.0
const DOOR_DISTANCE: float = 12.0
const DOOR_NAME: String = "endless.door"
const DOOR_ADVICE: String = "endless.door_note"
const DOOR_NOTE_SECONDS: float = 4.0

## After the last enemy, so that its end is seen. The break is longer.
const OFFER_SECONDS: float = 1.0
## How long the banner of one that they have not met stays.
const MEETING_SECONDS: float = 3.0
## Its name and how to beat it.
const MEETINGS: Dictionary[StringName, Array] = {
	&"hunter": ["endless.hunter", "endless.hunter_note"],
	&"escort": ["endless.escort", "endless.escort_note"],
	&"sniper": ["endless.sniper", "endless.sniper_note"],
}
## How long the banner of a special wave stays, and its name and one line of advice.
const EVENT_SECONDS: float = 3.0
const EVENTS: Dictionary[StringName, Array] = {
	&"low_gravity": ["endless.low_gravity", "endless.low_gravity_note"],
	&"blackout": ["endless.blackout", "endless.blackout_note"],
	&"rain": ["endless.rain", "endless.rain_note"],
	&"swarm": ["endless.swarm", "endless.swarm_note"],
}
const BOSS_NAME: String = "endless.boss"
const BOSS_ADVICE: String = "endless.boss_note"
## Once, when its last plate comes off.
const CORNERED_NAME: String = "endless.cornered"
const CORNERED_ADVICE: String = "endless.cornered_note"
## Instead of an upgrade, once they have them all.
const SPARE_HEALTH: float = 50.0

var session: GameSession
var hud: Hud
var upgrades: UpgradeModel = UpgradeModel.new()
var menu: UpgradeMenu = UpgradeMenu.new()
## With nobody to ask: the first one of the offer.
var answers_alone: bool = false
var events: WaveEvents = WaveEvents.new()
## Goes over the HUD and under the menus.
var curtain: ColorRect = ColorRect.new()
## Where one goes on to another place, and the name of that place over it.
var door: GoalMark = GoalMark.new()
## Of the story. Without it, only what is no secret is open.
var data: CampaignData
## PLACES, but for the tests.
var places: Array[Dictionary] = PLACES
## How many times the run has gone on to another place.
var stop: int = 0
## Each run begins somewhere else than the one before, and the first one not in the place that is
## behind the menu. Without it, all of them in the first place: only for the tests.
static var starts_anywhere: bool = true
## Which of the open places is the first one of this run.
var first: int = 0
var crossing: Crossing = Crossing.NONE

var _time: float = 0.0
var _frames: int = 0
var _is_next_ready: bool = false
var _sign: Label
var _door_sign: Label3D = Label3D.new()
## As soon as the ground of the place is known.
var _is_door_due: bool = false
## The kinds of this run that have been told, and those that wait to be.
var _met: Array[StringName] = []
var _waiting: Array[StringName] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Until the offer; 0 if there is none to come.
var _offer_in: float = 0.0


func _ready() -> void:
	_rng.seed = randi()
	menu.is_endless = true
	menu.chosen.connect(_on_chosen)
	events.session = session
	add_child(events)
	add_child(door)
	_hang_the_sign()
	_hang_curtain()
	session.wave_started.connect(_on_wave_started)
	session.wave_cleared.connect(_on_wave_cleared)
	session.enemy_spawned.connect(_on_enemy_spawned)
	session.restarted.connect(_on_restarted)
	session.place_changed.connect(_close_the_door)
	session.pause_changed.connect(func(paused: bool) -> void: menu.visible = session.is_held and not paused)


## Another run. If the place has to change, it happens in the dark.
func begin() -> void:
	leave()
	var open: int = open_places().size()
	if starts_anywhere and open > 1:
		first = (first + 1 + _rng.randi() % (open - 1)) % open
	var start: Dictionary = place_at(0)
	var is_away: bool = not session.is_at(start["id"])
	session.go_to(start["id"])
	session.restart()
	if is_away:
		session.is_crossing = true
		_enter(Crossing.DARK)
		_is_next_ready = true
		_time = DARK_SECONDS
		_sign.text = Texts.of(start["name"] as String).to_upper()
		curtain.color.a = 1.0
		curtain.show()


## Nothing of the run remains: what comes next is something else, maybe the story.
func leave() -> void:
	_stop_crossing()
	_close_the_door()
	stop = 0
	events.settle(1.0, 1.0)
	session.spawner.weights = DebrisSpawner.WEIGHTS


## The places of this run, in order.
func open_places() -> Array[Dictionary]:
	return places.filter(func(place: Dictionary) -> bool:
		return not place["is_secret"] or (data != null and place["id"] in data.visited))


func place_at(at_stop: int) -> Dictionary:
	var open: Array[Dictionary] = open_places()
	return open[(first + at_stop) % open.size()]


## If the player cannot see nor do anything for a moment.
func is_dark() -> bool:
	return crossing == Crossing.CLOSING or crossing == Crossing.DARK


func _process(delta: float) -> void:
	if crossing == Crossing.NONE:
		return
	# The frame in which the place was built took long, and is not to be seen.
	_time += minf(RealTime.of(delta), 0.05)
	_frames += 1
	match crossing:
		Crossing.OPENING:
			if _time >= OPENING_SECONDS and (Place.is_prepared(place_at(stop + 1)["id"]) or _time >= LOAD_PATIENCE):
				_enter(Crossing.CLOSING)
		Crossing.CLOSING:
			curtain.color.a = minf(_time / CLOSING_SECONDS, 1.0)
			if _time >= CLOSING_SECONDS:
				_enter(Crossing.DARK)
		Crossing.DARK:
			if not _is_next_ready:
				if _frames > FRAMES_BEFORE:
					_go_on()
			elif _time >= DARK_SECONDS and _frames > FRAMES_AFTER and session.is_place_ready():
				_enter(Crossing.ARRIVING)
		Crossing.ARRIVING:
			curtain.color.a = 1.0 - minf(_time / ARRIVING_SECONDS, 1.0)
			if _time >= ARRIVING_SECONDS:
				_stop_crossing()
	_sign.modulate.a = curtain.color.a


func _physics_process(delta: float) -> void:
	_tell()
	_watch_the_door(delta)
	if _offer_in <= 0.0 or session.is_over:
		return
	_offer_in -= delta
	if _offer_in <= 0.0:
		_offer()


## The first one of each kind of a run.
func _on_enemy_spawned(enemy: Enemy) -> void:
	if enemy is Miniboss and session.is_endless:
		hud.show_boss(enemy, BOSS_NAME, Miniboss.COLOR.lightened(0.3))
		(enemy as Miniboss).cornered.connect(func() -> void:
			hud.announce(CORNERED_NAME, CORNERED_ADVICE, EVENT_SECONDS))
	var kind: StringName = &"escort" if enemy is Escort else &"hunter" if enemy is Hunter \
			else &"sniper" if enemy is Sniper else &""
	if session.is_endless and kind != &"" and kind not in _met:
		_met.append(kind)
		_waiting.append(kind)


## In place of the banner of the wave.
func _on_wave_started(_n: int) -> void:
	var event: StringName = session.director.event
	if session.is_endless and session.director.has_events and WaveDirector.is_boss_wave(session.director.wave):
		hud.announce(BOSS_NAME, BOSS_ADVICE, EVENT_SECONDS)
	elif session.is_endless and EVENTS.has(event):
		hud.announce(EVENTS[event][0], EVENTS[event][1], EVENT_SECONDS)


## After whatever banner is on the screen.
func _tell() -> void:
	if _waiting.is_empty() or session.is_over or hud.is_announcing():
		return
	var about: Array = MEETINGS[_waiting.pop_front()]
	hud.announce(about[0], about[1], MEETING_SECONDS)


func _on_wave_cleared(wave: int) -> void:
	session.health.heal(upgrades.value(&"repair"))
	if WaveDirector.gives_upgrade(wave):
		_offer_in = OFFER_SECONDS
	elif wave == 1 and door.visible:
		hud.announce(DOOR_NAME, DOOR_ADVICE, DOOR_NOTE_SECONDS)


func _offer() -> void:
	var offer: Array[StringName] = upgrades.offer(_rng)
	if offer.is_empty():
		session.health.heal(SPARE_HEALTH)
		hud.announce(Texts.of("endless.spare_health", {"health": Texts.number(SPARE_HEALTH)}), "endless.spare_health_note")
	elif answers_alone:
		_take(offer[0])
	else:
		session.hold(true)
		menu.present(offer, upgrades, [], "endless.wave_cleared", {"wave": session.director.wave})
		changed.emit()


func _on_chosen(id: StringName) -> void:
	_take(id)
	menu.close()
	session.hold(false)
	changed.emit()


## Far from the player, and by one of the ways in of the place.
func _open_the_door() -> void:
	_close_the_door()
	if open_places().size() < 2:
		return
	var from: Vector3 = session.player.global_position
	var far: Callable = func(at: Vector3) -> float: return Vector2(at.x - from.x, at.z - from.z).length()
	var is_far: Callable = func(at: Vector3) -> bool: return far.call(at) >= DOOR_DISTANCE
	var spots: Array[Vector3] = []
	for way: Vector3 in session.arena.doors():
		spots.append(session.ground().nearest(Vector3(way.x, 0.0, way.z)))
	spots = spots.filter(is_far)
	if spots.is_empty():
		# Without a way in, or all of them too near: anywhere else that can be walked to.
		for at: Vector3 in session.ground().free_places:
			if is_far.call(at):
				spots.append(at)
	if spots.is_empty():
		return
	# Out of the way of the fight, which is in the middle: one of the half that is nearest to the edges.
	var middle: Vector3 = Vector3.ZERO
	for at: Vector3 in session.ground().free_places:
		middle += at / session.ground().free_places.size()
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(middle) > b.distance_squared_to(middle))
	var spot: Vector3 = spots[_rng.randi() % ceili(spots.size() / 2.0)]
	door.present(spot, DOOR_RADIUS)
	door.position.y += session.arena.floor_height(spot)
	# Loaded while they fight, so that going in takes nothing.
	var next: Dictionary = place_at(stop + 1)
	_door_sign.text = next["name"]
	Place.prepare(next["id"], true)


func _close_the_door() -> void:
	_is_door_due = false
	if door.visible:
		door.stop()
		hud.goal = Vector3.INF


## It fills up while the player stands in it, and empties itself if they leave.
func _watch_the_door(delta: float) -> void:
	if _is_door_due and session.is_endless and session.is_place_ready():
		_open_the_door()
	if not door.visible or session.is_over or crossing != Crossing.NONE:
		return
	hud.goal = door.position + Vector3.UP * 1.5
	var is_in: bool = door.covers(session.player.global_position) and _offer_in <= 0.0
	var before: float = door.progress
	var now: float = move_toward(before, 1.0 if is_in else 0.0, delta / DOOR_SECONDS)
	if now != before:
		door.progress = now
	if now >= 1.0:
		_open_the_way()


func _hang_the_sign() -> void:
	_door_sign.font = NeonTheme.get_theme().default_font
	_door_sign.font_size = 96
	_door_sign.outline_size = 36
	_door_sign.outline_modulate = Color(0.0, 0.12, 0.2, 0.95)
	_door_sign.modulate = Color.WHITE
	_door_sign.pixel_size = 0.009
	_door_sign.uppercase = true
	_door_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_door_sign.position = Vector3.UP * 3.4
	door.add_child(_door_sign)


## To the next place.
func _open_the_way() -> void:
	var next: Dictionary = place_at(stop + 1)
	Place.prepare(next["id"], true)
	session.is_crossing = true
	hud.announce(WAY_NAME, Texts.of("endless.next_zone", {"zone": Texts.of(next["name"] as String)}), OPENING_SECONDS + CLOSING_SECONDS)
	session.sounded.emit(&"door", -6.0, 0.8)
	_is_next_ready = false
	_sign.text = Texts.of(next["name"] as String).to_upper()
	_enter(Crossing.OPENING)


## In the dark: everything is that of the next place.
func _go_on() -> void:
	_close_the_door()
	stop += 1
	# Whoever is left waits for them there.
	var left: Array[StringName] = []
	for enemy: Enemy in session.enemies:
		if is_instance_valid(enemy) and enemy.health > 0.0:
			left.append(enemy.kind)
	session.director.bring_back(left)
	session.spawner.weights = DEBRIS[_visit() % DEBRIS.size()]
	session.cross_to(place_at(stop)["id"])
	_settle()
	_is_next_ready = true
	_time = 0.0
	_frames = 0


## Which time it is that the run is in this place, from 0.
func _visit() -> int:
	@warning_ignore("integer_division")
	return stop / open_places().size()


## Tells everybody how the place of now is.
func _settle() -> void:
	var place: Dictionary = place_at(stop)
	events.settle(place["gravity"], place["light"])
	session.arena.vary(_rng.randf())
	session.arrivals.forget()
	session.arrivals.open_doors(session.arena.doors(), session.director.run_seed, _visit())
	session.director.allowed.assign(place["kinds"])
	session.director.suited = _suited(place)
	_close_the_door()
	_is_door_due = true


## Of the special waves of a place, those that it has on this visit: not the ones of the last
## visit while there are others.
func _suited(place: Dictionary) -> Array[StringName]:
	var all: Array[StringName] = []
	all.assign(place["events"])
	@warning_ignore("integer_division")
	var half: int = all.size() / 2
	if half < 2 or open_places().size() < 2:
		return all
	return all.slice(half) if _visit() % 2 == 1 else all.slice(0, half) if stop > 0 else all


func _enter(next: Crossing) -> void:
	crossing = next
	_time = 0.0
	_frames = 0
	curtain.visible = next != Crossing.NONE and next != Crossing.OPENING
	changed.emit()


func _stop_crossing() -> void:
	session.is_crossing = false
	curtain.color.a = 0.0
	if crossing != Crossing.NONE:
		_enter(Crossing.NONE)


func _hang_curtain() -> void:
	curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.theme = NeonTheme.get_theme()
	curtain.hide()
	_sign = NeonTheme.title("", 64)
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sign.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.add_child(_sign)


func _take(id: StringName) -> void:
	upgrades.take(id)
	session.equip(upgrades)
	if id == &"repair":
		session.health.heal(upgrades.value(&"repair"))


## Another run, or no run at all.
func _on_restarted() -> void:
	_stop_crossing()
	_offer_in = 0.0
	_met.clear()
	_waiting.clear()
	menu.close()
	upgrades = UpgradeModel.new()
	if session.is_endless:
		session.equip(upgrades)
		_settle()
