class_name Place
extends Node3D
## Where the game happens. The rest of the game knows a place only through this, so
## that the levels of the campaign can be swapped. The floor is at y = 0, but for the places
## that say otherwise with climb and floor_height().

## Free space that random_point() leaves around the obstacles, unless told otherwise.
const OBSTACLE_CLEARANCE: float = 1.0
## Free space under what is overhead, for what appears in the air.
const CEILING_GAP: float = 2.0
const CLEAR_ATTEMPTS: int = 20
## Of what appears in the air: what is overhead beside it stops it too.
const FALLING_RADIUS: float = 1.1
## The shots of the story that do not happen in the level of their chapter. The ones that
## depend on how it ended have the ending behind.
const SHOT_LEVELS: Dictionary[StringName, StringName] = {
	&"reactor_glimpse": &"reactor",
	&"vega_window": &"cargo_deck",
	&"vega_waves": &"cargo_deck",
	&"vega_back/close": &"cargo_deck",
	&"vega_back/release": &"outside",
	&"station_lights": &"outside",
	&"ship_approaches": &"outside",
	&"capsule_leaves": &"outside",
	&"station_falls": &"outside",
	&"black_hole_close": &"outside",
	&"glove_glow": &"outside",
	&"capsule_vega": &"outside",
	&"capsule_waves": &"outside",
	&"rescue_ship": &"outside",
	&"ship_vega": &"outside",
}

## The other level is the reactor room.
const LEVELS: Array[StringName] = [&"dock", &"cargo_deck", &"outside", &"hangar", &"yard", &"plaza", &"beach"]

## Places that are not levels of the game, by their name: those of the tests.
static var guests: Dictionary[StringName, GDScript] = {}

var environment: Environment
## How much the way up can grow from one metre to the next, for whoever walks: 0 where the
## floor is flat.
var climb: float = 0.0
## From 0 to 1, how far its lamps have gone down, in the endless mode.
var blackout: float = 0.0:
	set(value):
		if value != blackout:
			blackout = value
			_shine()


## The place for each level of the story. This is the only function that knows which
## ones exist. What is not known is the reactor room.
static func create(level: StringName) -> Place:
	if guests.has(level):
		return guests[level].new()
	match resolve(level):
		&"dock":
			return Dock.new()
		&"cargo_deck":
			return CargoDeck.new()
		&"outside":
			return Outside.new()
		&"hangar":
			return Hangar.new()
		&"yard":
			return Yard.new()
		&"plaza":
			return Plaza.new()
		&"beach":
			return Beach.new()
	return Reactor.new()


## Starts to load a level before it is needed, in the background. keeps_others: also what
## had been asked for before.
static func prepare(level: StringName, keeps_others: bool = false) -> void:
	Level.load_ahead(resolve(level), keeps_others)


## If that has ended, or nobody has asked for it.
static func is_prepared(level: StringName) -> bool:
	return Level.is_loaded_ahead(resolve(level))


## Two levels with the same name here are the same place.
static func resolve(level: StringName) -> StringName:
	return level if level in LEVELS or guests.has(level) else &"reactor"


## Where a shot of the story is filmed. level: the one of its chapter.
static func level_of_shot(id: StringName, ending: StringName, level: StringName) -> StringName:
	return SHOT_LEVELS.get(id, SHOT_LEVELS.get(StringName("%s/%s" % [id, ending]), level))


## Where the player appears, and where they look.
func player_start() -> Transform3D:
	return Transform3D.IDENTITY


## Points of the floor by its doors, where whoever comes walking can come from.
func doors() -> Array[Vector3]:
	return []


## Where one stands up on something that nobody can walk to: a point of each, on its floor. See WalkGrid.add_high().
func high_places() -> Array[Vector3]:
	return []


## Where the generator of the endless mode suits it, on the floor. Empty: anywhere that is good for it.
func generator_spots() -> Array[Vector3]:
	return []


## Things of the place that are worth a look, at the height of who looks.
func sights() -> Array[Vector3]:
	return []


## Something so bright that whoever is in front of it is not seen. Vector3.INF if there is none.
func glare() -> Vector3:
	return Vector3.INF


## The height of the floor there.
func floor_height(_at: Vector3) -> float:
	return 0.0


## A point on the floor where something can stand, at least clearance metres away from
## the obstacles and margin metres from the edge.
func random_point(_rng: RandomNumberGenerator, _margin: float,
		_clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	return Vector3.ZERO


## If something at that point can be reached, or at least seen.
func is_inside(point: Vector3) -> bool:
	return point.y > -0.5


## Where something can appear over a point of the floor: at that height, or lower if there
## is something overhead.
static func below_ceiling(node: Node3D, at: Vector3, height: float) -> Vector3:
	var free: float = height
	for i: int in 17:
		# In the middle and around it.
		var from: Vector3 = at + Vector3.UP + (Vector3.ZERO if i == 0 else Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * FALLING_RADIUS)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
				from + Vector3.UP * (height + CEILING_GAP - 1.0), Level.LAYER_WORLD | Level.LAYER_BARRIER | Level.LAYER_CAMERA)
		var hit: Dictionary = node.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			free = minf(free, maxf((hit["position"] as Vector3).y - at.y - CEILING_GAP, CEILING_GAP))
	return at + Vector3.UP * free


## Prepares what a shot of the story shows, before shot() and stand() are asked about it.
func begin_shot(_id: StringName, _ending: StringName) -> void:
	pass


## Everything as it was before the scene.
func end_shots() -> void:
	pass


## Something happens during a shot, as its `act` says. Whatever it leaves lasts until forget(),
## or until the game goes to another place.
func begin_act(_act: StringName) -> void:
	pass


## A game starts here, or goes back: nothing of what the story did remains.
func forget() -> void:
	pass


## The story is played here, with all that only it uses, or the endless mode is, without it.
func set_story(_is_on: bool) -> void:
	pass


## Leaves the place as those acts of the story left it, without seeing them happen.
func restore_acts(_ids: Array[StringName]) -> void:
	pass


## The loose pieces that lie there go somewhere else.
func clear_floor(at: Vector3, radius: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = randi()
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE:
			continue
		var reach: float = radius + Debris.footprint_radius(piece.kind)
		for attempt: int in CLEAR_ATTEMPTS:
			if Vector2(piece.global_position.x - at.x, piece.global_position.z - at.z).length() >= reach:
				break
			piece.global_position = random_point(rng, 1.0) + Vector3.UP * piece.size.y


## The view of the camera for a shot of the story. Transform3D.IDENTITY if this place
## has none with that name: then the cutscene makes one up.
func shot(_id: StringName) -> Transform3D:
	return Transform3D.IDENTITY


## Where the player is during a shot of the story. Transform3D.IDENTITY if it does not matter.
func stand(_id: StringName) -> Transform3D:
	return Transform3D.IDENTITY


func apply_quality(_quality: SettingsData.Quality) -> void:
	pass


## How it is found this time in the endless mode, where nothing tells the hour. luck: from 0 to 1.
func vary(_luck: float) -> void:
	pass


## How much of the energy of the station reaches it, from 0 to 1. Without any it is as always: power only adds light.
func set_power(_amount: float) -> void:
	pass


## Its lights, as what has gone down of them asks for.
func _shine() -> void:
	pass
