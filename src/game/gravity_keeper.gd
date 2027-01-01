class_name GravityKeeper
extends Node
## The zones of gravity that are open now, and what is heard of them. Whoever wants some asks for them all at once, and
## they are gone with the place, with a retry and with the menu.

## Far from the player they are not heard.
const HEARD: float = 26.0
## In the endless mode, how far from their edge the generator and the doors have to be.
const FROM_GENERATOR: float = 4.5
const FROM_DOOR: float = 2.5

var session: GameSession
var campaign: CampaignDirector
var endless: EndlessDirector
var zones: Array[GravityZone] = []
var loads: Array[HangingLoad] = []
## Of the place, in the endless mode, if it has one.
var tide: Tide

## For whom the ones that are open are: a place, and a step of the story or the endless mode. Empty: for nobody.
var _key: String = ""


func _ready() -> void:
	name = "Gravity"
	add_child(GravityView.new())
	# Before them.
	process_physics_priority = -20
	session.place_changed.connect(_forget)
	session.restarted.connect(_forget)


func _exit_tree() -> void:
	close()
	_drop_all()


func _physics_process(_delta: float) -> void:
	if session.arena is Level:
		(session.arena as Level).be_alarmed(not session.enemies.is_empty())
	var step: StringName = &""
	if campaign != null and campaign.is_active():
		step = campaign.model.current().get("id", &"")
	elif endless == null or not session.is_endless or session.is_waiting:
		if not _key.is_empty():
			_forget()
		return
	elif not endless.is_furnished():
		return
	var key: String = "%d/%s" % [session.arena.get_instance_id(), step]
	if key == _key:
		return
	_key = key
	var wanted: Array[Dictionary] = _wanted(step)
	if not _is_same(wanted):
		open(wanted)
	var hangs: Array[Transform3D] = []
	if session.arena is Level:
		hangs = (session.arena as Level).hanging(step)
	_hang(hangs, step.is_empty())
	var about: Dictionary = (session.arena as Level).tide() if step.is_empty() and session.arena is Level else {}
	if not about.is_empty() and not is_instance_valid(tide):
		tide = Tide.new(about)
		tide.session = session
		tide.endless = endless
		add_child(tide)


## For the endless mode, only the ones that leave free what is played around.
func _wanted(step: StringName) -> Array[Dictionary]:
	if not session.arena is Level:
		return []
	var all: Array[Dictionary] = (session.arena as Level).gravity(step)
	if not step.is_empty():
		return all
	return all.filter(func(place: Dictionary) -> bool:
		return _is_clear(place["at"], place.get("radius", 2.2) as float))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The cargo that hangs. The one that already does goes on as it is.
func _hang(places: Array[Transform3D], is_endless: bool) -> void:
	if is_endless:
		places = places.filter(func(place: Transform3D) -> bool: return _is_clear(place.origin, HangingLoad.RADIUS))
	if places.size() == loads.size() and range(loads.size()).all(func(i: int) -> bool: return loads[i].transform.is_equal_approx(places[i])):
		return
	_drop_all()
	for place: Transform3D in places:
		var one: HangingLoad = HangingLoad.new((session.arena as Level).hanging_view())
		one.session = session
		one.transform = Transform3D(place.basis, Vector3(place.origin.x, session.arena.floor_height(place.origin), place.origin.z))
		add_child(one)
		loads.append(one)


func _drop_all() -> void:
	if is_instance_valid(tide):
		remove_child(tide)
		tide.queue_free()
	tide = null
	for one: HangingLoad in loads:
		if is_instance_valid(one):
			remove_child(one)
			one.queue_free()
	loads.clear()


## Of the generator and of both doors of the endless mode.
func _is_clear(at: Vector3, wide: float) -> bool:
	if not endless.station.place.is_empty() and _flat(at, endless.station.generator.global_position) < wide + FROM_GENERATOR:
		return false
	# Back in a place that runs, the second one is open before there is any gravity.
	return [endless.door, endless.side_door].all(func(mark: GoalMark) -> bool:
		return not mark.visible or _flat(at, mark.position) >= wide + FROM_DOOR)


## Some go on from one step to the next: their time does, too.
func _is_same(wanted: Array[Dictionary]) -> bool:
	return wanted.size() == zones.size() and range(zones.size()).all(func(i: int) -> bool:
		return is_instance_valid(zones[i]) and zones[i].get_meta(&"place", {}) == wanted[i])


func _forget() -> void:
	_key = ""
	close()
	_drop_all()


## Each one, as places tell them. kind: of GravityField.Kind. at: on the floor. radius, height. on, off: of its beat, in
## seconds; without off, it never stops. from: where in its beat it starts.
func open(places: Array[Dictionary]) -> void:
	close()
	for place: Dictionary in places:
		add(place)


func add(place: Dictionary) -> GravityZone:
	var beat: GravityBeat = GravityBeat.new(place.get("on", 1.0), place.get("off", 0.0), 1.2, place.get("from", 0.0))
	var zone: GravityZone = GravityZone.new(place["kind"], place.get("radius", 2.2), place.get("height", 6.0), beat)
	zone.session = session
	var at: Vector3 = place["at"]
	zone.position = Vector3(at.x, session.arena.floor_height(at), at.z)
	zone.set_meta(&"place", place)
	zone.told.connect(_on_told)
	zone.turned.connect(_on_turned)
	zone.felt.connect(_on_felt)
	add_child(zone)
	zones.append(zone)
	return zone


func close() -> void:
	for zone: GravityZone in zones:
		if is_instance_valid(zone):
			remove_child(zone)
			zone.queue_free()
	zones.clear()


func _on_told(zone: GravityZone, will_be_on: bool) -> void:
	_sound(&"creak", zone, -17.0, 1.7 if will_be_on else 1.1)


func _on_turned(zone: GravityZone, is_on: bool) -> void:
	if is_on:
		_sound(&"weight" if zone.kind == GravityField.Kind.HEAVY else &"let_go", zone, -13.0, 0.8 if zone.kind == GravityField.Kind.HEAVY else 1.25)
	else:
		_sound(&"set_down", zone, -15.0, 1.3)


func _on_felt(zone: GravityZone, _at: Vector3) -> void:
	if zone.kind == GravityField.Kind.LIFT:
		_sound(&"let_go", zone, -15.0, 1.5)


func _sound(kind: StringName, zone: GravityZone, volume: float, pitch: float) -> void:
	var far: float = zone.flat_distance(session.player.global_position)
	if far < HEARD:
		session.sounded.emit(kind, volume - 14.0 * far / HEARD, pitch)
