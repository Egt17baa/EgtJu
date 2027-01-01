class_name WalkGrid
extends RefCounted
## Where something of a certain width can walk in a place, and the way from one point to
## another. It asks the physics once, spreading from where the player is: what it knows
## is connected, so nobody can be sent, nor appear, where there is no way out.

const CELL: float = 1.0
## Cells on each side of the first one.
const REACH: int = 64
const MOST_CELLS: int = 9000
## Of what has to fit, over the floor.
const HEADROOM: float = 2.2
const STEP: float = 0.2
const SAMPLES: int = 16
## Of what can_stand() looks at: how many cells further than what is taken, and the fewest free ones.
const AROUND: float = 2.5
const LEAST_AROUND: int = 8
const NEIGHBORS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var clearance: float = 1.0
## The middle of every free cell, on the floor.
var free_places: PackedVector3Array = []
## The same of the floors that are higher and that nobody walks to: only whoever is already up there uses them, and they
## count for nothing else. See add_high().
var high_places: PackedVector3Array = []

## The free places without anything of block(); empty while there is nothing.
var _whole: PackedVector3Array = []
## Of the floor, by cell. Empty where all of it is flat.
var _heights: Dictionary[Vector2i, float] = {}
var _climb: float = 0.0
var _astar: AStarGrid2D = AStarGrid2D.new()
var _space: PhysicsDirectSpaceState3D
var _origin: Vector3 = Vector3.ZERO
var _sight: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


## start: any point that can be reached. The bodies must have been there for one tick.
## climb: how much the floor can rise from a cell to the next one.
func _init(space: PhysicsDirectSpaceState3D, start: Vector3, width: float, climb: float = 0.0) -> void:
	_climb = climb
	_space = space
	clearance = width
	_origin = Vector3(start.x, 0.0 if climb <= 0.0 else start.y, start.z)
	_sight.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var region: Rect2i = Rect2i(-REACH, -REACH, REACH * 2 + 1, REACH * 2 + 1)
	_astar.region = region
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	_astar.fill_solid_region(region)
	_spread(Vector2i.ZERO, _origin.y)


func is_empty() -> bool:
	return free_places.is_empty()


## Also what can be walked from there, if nothing joins it to the rest: for whoever is there from
## the start. Nobody goes from one side to the other on foot.
func add_from(at: Vector3) -> void:
	if not is_near(at, 2):
		_spread(_cell(at), at.y)


## What can be walked from there, up on something: at is on its floor. Nothing joins it to the rest.
func add_high(at: Vector3) -> void:
	_spread(_cell(at), at.y, true)


## If it is there, up on one of those.
func is_high(at: Vector3) -> bool:
	var cell: Vector2i = _cell(at)
	return not high_places.is_empty() and _heights.has(cell) and _is_free_cell(cell) and at.y > _heights[cell] - STEP


## From here on, only what is within an outline, in x and z.
func keep_within(outline: PackedVector2Array) -> void:
	if outline.is_empty():
		return
	var kept: PackedVector3Array = []
	for place: Vector3 in free_places:
		if Geometry2D.is_point_in_polygon(Vector2(place.x, place.z), outline):
			kept.append(place)
		else:
			_astar.set_point_solid(_cell(place), true)
	free_places = kept


## Something that was not there stands on that point now: nobody walks through it, nor to where
## it leaves no way. Until unblock().
func block(at: Vector3, radius: float) -> void:
	if _whole.is_empty():
		_whole = free_places
	for place: Vector3 in free_places:
		if Vector2(place.x - at.x, place.z - at.z).length() < radius + clearance:
			_astar.set_point_solid(_cell(place), true)
	_keep_the_largest()


## As it was before the first block().
func unblock() -> void:
	if _whole.is_empty():
		return
	free_places = _whole
	_whole = []
	for place: Vector3 in free_places:
		_astar.set_point_solid(_cell(place), false)


## If something that wide can stand on a free cell without cutting any way: what is left free
## around it is all joined, there is some of it, and goes up or down no more than that.
func can_stand(at: Vector3, radius: float, slope: float) -> bool:
	var taken: float = (radius + clearance) / CELL
	var around: Dictionary[Vector2i, bool] = {}
	var reach: int = ceili(taken + AROUND)
	for x: int in range(-reach, reach + 1):
		for y: int in range(-reach, reach + 1):
			var away: float = Vector2(x, y).length()
			var cell: Vector2i = _cell(at) + Vector2i(x, y)
			if away > taken + AROUND or not _is_free_cell(cell):
				continue
			if absf(_heights.get(cell, at.y) - at.y) > slope:
				return false
			if away >= taken:
				around[cell] = true
	if around.size() < LEAST_AROUND:
		return false
	var group: Array[Vector2i] = [around.keys()[0]]
	around.erase(group[0])
	var next: int = 0
	while next < group.size():
		for way: Vector2i in NEIGHBORS:
			if around.erase(group[next] + way):
				group.append(group[next] + way)
		next += 1
	return around.is_empty()


func is_free(at: Vector3) -> bool:
	return _is_free_cell(_cell(at))


## If there is a free cell there or a few cells away.
func is_near(at: Vector3, cells: int = 1) -> bool:
	if not at.is_finite():
		return false
	var cell: Vector2i = _cell(at)
	for x: int in range(-cells, cells + 1):
		for y: int in range(-cells, cells + 1):
			if _is_free_cell(cell + Vector2i(x, y)):
				return true
	return false


func nearest(at: Vector3) -> Vector3:
	if is_free(at) or is_empty():
		return Vector3(at.x, height_at(at), at.z)
	var best: Vector3 = free_places[0]
	for place: Vector3 in free_places:
		if place.distance_squared_to(at) < best.distance_squared_to(at):
			best = place
	return best


## The height of the floor at a point, or at the nearest free cell.
func height_at(at: Vector3) -> float:
	if _heights.is_empty():
		return 0.0
	var cell: Vector2i = _cell(at)
	if _heights.has(cell):
		return _heights[cell]
	# On a flat floor only what is high is written down.
	return nearest(at).y if _climb > 0.0 else 0.0


## The corners of the way, without the start. Empty if there is none.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var way: PackedVector3Array = []
	if is_empty():
		return way
	var cells: Array[Vector2i] = _astar.get_id_path(_cell(nearest(from)), _cell(nearest(to)))
	var last: Vector2i = cells[0] if not cells.is_empty() else Vector2i.ZERO
	for i: int in range(1, cells.size()):
		# Only where it can no longer go straight.
		if i == cells.size() - 1 or not _is_straight(last, cells[i + 1]):
			way.append(_place(cells[i]))
			last = cells[i]
	return way


## The free place that is the furthest from a point.
func farthest(from: Vector3) -> Vector3:
	var best: Vector3 = free_places[0]
	for place: Vector3 in free_places:
		if from.distance_squared_to(place) > from.distance_squared_to(best):
			best = place
	return best


## A free place between those distances of a point, on the floor. With an eye height, one
## from which the point can be seen, if there is any. Vector3.INF if there is no luck. walker: who would walk there: from up
## on something, only to somewhere else of it.
func sample(rng: RandomNumberGenerator, around: Vector3, least: float, most: float, eye: float = 0.0, walker: Vector3 = Vector3.INF) -> Vector3:
	var best: Vector3 = Vector3.INF
	var places: PackedVector3Array = free_places
	if walker.is_finite() and is_high(walker):
		places = high_places
	for attempt: int in SAMPLES * 4:
		if is_empty():
			break
		var place: Vector3 = places[rng.randi() % places.size()]
		var distance: float = Vector2(place.x - around.x, place.z - around.z).length()
		if distance < least or distance > most:
			continue
		best = place
		if eye <= 0.0 or sees(place + Vector3.UP * eye, around):
			return place
	return best


## If nothing solid is in between.
func sees(from: Vector3, to: Vector3) -> bool:
	_sight.from = from
	_sight.to = to
	return _space.intersect_ray(_sight).is_empty()


## Of the free cells that are joined, only the ones of the largest group are left.
func _keep_the_largest() -> void:
	var largest: Dictionary[Vector2i, bool] = {}
	var seen: Dictionary[Vector2i, bool] = {}
	for place: Vector3 in free_places:
		var first: Vector2i = _cell(place)
		if seen.has(first) or not _is_free_cell(first):
			continue
		var group: Array[Vector2i] = [first]
		seen[first] = true
		var next: int = 0
		while next < group.size():
			for way: Vector2i in NEIGHBORS:
				var other: Vector2i = group[next] + way
				if not seen.has(other) and _is_free_cell(other):
					seen[other] = true
					group.append(other)
			next += 1
		if group.size() > largest.size():
			largest.clear()
			for cell: Vector2i in group:
				largest[cell] = true
	var kept: PackedVector3Array = []
	for place: Vector3 in free_places:
		var is_kept: bool = largest.has(_cell(place))
		_astar.set_point_solid(_cell(place), not is_kept)
		if is_kept:
			kept.append(place)
	free_places = kept


## height: of the floor at the first one. is_high_up: they are high places.
func _spread(first: Vector2i, height: float, is_high_up: bool = false) -> void:
	var body: CylinderShape3D = CylinderShape3D.new()
	body.radius = clearance
	body.height = HEADROOM
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = _sight.collision_mask
	var floor_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	floor_query.collision_mask = Level.LAYER_WORLD
	var seen: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = []
	# The first one may be too close to something.
	for ring: int in 8:
		for x: int in range(-ring, ring + 1):
			for y: int in range(-ring, ring + 1):
				var cell: Vector2i = first + Vector2i(x, y)
				if queue.is_empty() and maxi(absi(x), absi(y)) == ring and _fits(cell, height, query, floor_query):
					queue.append(cell)
					seen[cell] = true
	var next: int = 0
	while next < queue.size() and queue.size() < MOST_CELLS:
		var cell: Vector2i = queue[next]
		next += 1
		for way: Vector2i in NEIGHBORS:
			var other: Vector2i = cell + way
			if seen.has(other) or not _astar.region.has_point(other):
				continue
			seen[other] = true
			if _fits(other, _heights.get(cell, _origin.y), query, floor_query):
				queue.append(other)
	for cell: Vector2i in queue:
		_astar.set_point_solid(cell, false)
		if is_high_up:
			high_places.append(_place(cell))
		else:
			free_places.append(_place(cell))


## from: the height of the floor that it is reached from.
func _fits(cell: Vector2i, from: float, query: PhysicsShapeQueryParameters3D, floor_query: PhysicsRayQueryParameters3D) -> bool:
	if _climb > 0.0:
		return _fits_uneven(cell, from, query, floor_query)
	var at: Vector3 = _origin + Vector3(cell.x, 0.0, cell.y) * CELL
	at.y = from
	query.transform.origin = at + Vector3.UP * (STEP + HEADROOM / 2.0)
	if not _space.intersect_shape(query, 1).is_empty():
		return false
	floor_query.from = at + Vector3.UP * STEP
	floor_query.to = at + Vector3.DOWN * STEP
	if _space.intersect_ray(floor_query).is_empty():
		return false
	if from != _origin.y:
		_heights[cell] = from
	return true


## On a floor that goes up and down: what is higher than that is a step, and not a slope.
func _fits_uneven(cell: Vector2i, from: float, query: PhysicsShapeQueryParameters3D, floor_query: PhysicsRayQueryParameters3D) -> bool:
	var at: Vector3 = _origin + Vector3(cell.x, 0.0, cell.y) * CELL
	floor_query.from = Vector3(at.x, from + _climb + STEP, at.z)
	floor_query.to = Vector3(at.x, from - _climb - STEP, at.z)
	var hit: Dictionary = _space.intersect_ray(floor_query)
	if hit.is_empty() or absf((hit["position"] as Vector3).y - from) > _climb:
		return false
	# The slope itself must not count as an obstacle for its width.
	var lift: float = STEP + _climb * clearance
	query.transform.origin = (hit["position"] as Vector3) + Vector3.UP * (lift + HEADROOM / 2.0)
	if not _space.intersect_shape(query, 1).is_empty():
		return false
	_heights[cell] = (hit["position"] as Vector3).y
	return true


## If all the cells that the line between two crosses are free.
func _is_straight(from: Vector2i, to: Vector2i) -> bool:
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y)) * 2
	for i: int in range(1, steps):
		var at: Vector2 = Vector2(from).lerp(Vector2(to), float(i) / steps)
		if not _is_free_cell(Vector2i(at.floor())) or not _is_free_cell(Vector2i(at.ceil())):
			return false
	return true


func _is_free_cell(cell: Vector2i) -> bool:
	return _astar.region.has_point(cell) and not _astar.is_point_solid(cell)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi((at.x - _origin.x) / CELL), roundi((at.z - _origin.z) / CELL))


func _place(cell: Vector2i) -> Vector3:
	var at: Vector3 = _origin + Vector3(cell.x, 0.0, cell.y) * CELL
	at.y = _heights.get(cell, at.y)
	return at
