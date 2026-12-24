class_name Escort
extends Walker
## The robot that guards others: it walks slowly, behind them, and a dome stops what is
## launched at them, and at it, from its front. The dome turns slowly towards the player:
## from the side or from behind nothing protects anybody. A heavy piece breaks it for a
## while, and alone it has nobody to cover, so it has none. It hardly ever shoots.

## The dome broke: a heavy piece.
signal dome_broken(position: Vector3)

const ESCORT_MESH: Mesh = preload("res://assets/godot_tps_demo/enemies/escort.res")
const ESCORT_SHADOW: Mesh = preload("res://assets/godot_tps_demo/enemies/escort_shadow.res")
const COLOR: Color = Color(0.2, 0.85, 0.35)
const ESCORT_HEALTH: float = 90.0
const ESCORT_SPEED: float = 2.0
## Besides itself.
const MOST_COVERED: int = 2
const COVER_RADIUS: float = 6.5
## Half of the arc of the dome, over the floor, and how fast it turns, in radians per second.
const DOME_HALF: float = PI / 3.0
const DOME_TURN: float = 0.7
const BROKEN_SECONDS: float = 5.0
## Between two of its shots, in MEDIUM.
const ATTACK_SECONDS: float = 9.0
const CHOOSE_SECONDS: float = 0.25
## How far behind those that it covers it stands.
const BEHIND: float = 3.0
## How large the dome of each one is, around it.
const DOME_LARGE: float = 2.3
const DOME_SMALL: float = 1.6
const FLASH: float = 0.3

static var _dome_mesh: Mesh
static var _link_mesh: Mesh

var _covered: Array[Enemy] = []
var _front: Vector3 = Vector3.FORWARD
var _broken_time: float = 0.0
var _choose_time: float = 0.0
## Until its next shot.
var _attack_time: float = 0.0
var _domes: Array[MeshInstance3D] = []
var _links: Array[MeshInstance3D] = []


func _init() -> void:
	super()
	max_health = ESCORT_HEALTH
	health = ESCORT_HEALTH
	shot_weight = 1.0


func _ready() -> void:
	super()
	_wear(COLOR)
	_burst = 1
	_is_lob = false
	_attack_time = ATTACK_SECONDS * 0.6
	_front = _flat(player.global_position - global_position, Vector3.FORWARD)


func _mesh() -> Mesh:
	return ESCORT_MESH


func _shadow_mesh() -> Mesh:
	return ESCORT_SHADOW


## The one whose dome is between a hit from there and that enemy; null if none.
static func cover_of(flock: Array[Enemy], enemy: Enemy, from: Vector3) -> Escort:
	for other: Enemy in flock:
		var escort: Escort = other as Escort
		if escort != null and escort.stops(enemy, from):
			return escort
	return null


func stops(enemy: Enemy, from: Vector3) -> bool:
	if not is_up() or enemy not in _covered or is_queued_for_deletion():
		return false
	var way: Vector3 = _flat(from - enemy.global_position, Vector3.ZERO)
	return way != Vector3.ZERO and way.dot(_front) > cos(DOME_HALF)


func is_up() -> bool:
	return state != State.FALLING and _broken_time <= 0.0 and _covered.size() > 1


## Itself among them, while it has a dome.
func covered() -> Array[Enemy]:
	return _covered


## Where the dome looks, over the floor.
func front() -> Vector3:
	return _front


func stop_piece(is_heavy: bool, at: Vector3) -> void:
	if is_heavy:
		_broken_time = BROKEN_SECONDS
		_show_domes()
		dome_broken.emit(at)


func _act(delta: float) -> void:
	super(delta)
	_attack_time -= delta
	_broken_time -= delta
	var wanted: Vector3 = _flat(player.global_position - global_position, _front)
	var angle: float = _front.signed_angle_to(wanted, Vector3.UP)
	_front = _front.rotated(Vector3.UP, clampf(angle, -DOME_TURN * delta, DOME_TURN * delta))
	_choose_time -= delta
	if _choose_time <= 0.0:
		_choose_time = CHOOSE_SECONDS
		_choose_covered()
	_show_domes()


## The closest ones, and only while there is someone: never another escort.
func _choose_covered() -> void:
	var near: Array[Enemy] = []
	for other: Enemy in flock:
		if other != self and other is not Escort and other is not Guardian and not other.is_queued_for_deletion() \
				and other.global_position.distance_to(global_position) <= COVER_RADIUS:
			near.append(other)
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	near.resize(mini(near.size(), MOST_COVERED))
	_covered.clear()
	if not near.is_empty():
		_covered.append(self)
		_covered.append_array(near)


func _show_domes() -> void:
	var shown: int = _covered.size() if is_up() else 0
	while _domes.size() < shown:
		_domes.append(_add_part(_dome()))
		_links.append(_add_part(_link()))
	for i: int in _domes.size():
		var one: Enemy = _covered[i] if i < shown else null
		var is_there: bool = is_instance_valid(one) and not one.is_queued_for_deletion()
		_domes[i].visible = is_there
		_links[i].visible = is_there and one != self
		if not is_there:
			continue
		var size: float = DOME_LARGE if one is Walker else DOME_SMALL
		_domes[i].global_transform = Transform3D(Basis.looking_at(_front).scaled_local(Vector3.ONE * size),
				one.global_position)
		if one != self:
			var way: Vector3 = one.global_position - global_position
			if way.length() > 0.1:
				_links[i].global_transform = Transform3D(Basis.looking_at(way) * Basis.from_scale(
						Vector3(0.05, 0.05, way.length())), global_position)


func _add_part(mesh: Mesh) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.top_level = true
	part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	part.visible = false
	add_child(part)
	return part


## Slowly, to somewhere behind those that it covers, or else away from the player.
func _walk(delta: float) -> void:
	_walk_time += delta
	var distance: float = global_position.distance_to(player.global_position)
	if can_fire and sees_player and distance < TOO_FAR and _attack_time <= 0.0 and _may_aim() \
			and _has_turn(_warned(WARNING_SECONDS)):
		_attack_time = ATTACK_SECONDS * difficulty.rest
		_enter(State.AIMING)
		return
	if _next >= _way.size() or _walk_time > WALK_SECONDS:
		_walk_time = 0.0
		_choose_way()
	if _next >= _way.size():
		_turn_towards(player.global_position, TURN_SPEED, delta)
		_play(&"Idle-cycle")
		_stand(delta)
		return
	var goal: Vector3 = _way[_next]
	var offset: Vector3 = Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	if offset.length() < 0.6:
		_next += 1
		return
	var towards: Vector3 = offset.normalized()
	var error: float = _turn_towards(global_position + towards, TURN_SPEED, delta)
	var speed: float = ESCORT_SPEED * clampf(1.4 - error, 0.0, 1.0)
	_slide(-global_basis.z * speed + _separation(SEPARATION * 0.7), delta)
	_play(&"Walk-cycle", maxf(speed, 0.6) / ANIMATED_SPEED)
	_step_time += delta * speed
	if _step_time > 1.0:
		_step_time = 0.0
		stepped.emit(global_position + Vector3.DOWN * CENTER, 0.12)


func _choose_way() -> void:
	_way.clear()
	_next = 0
	if ground == null:
		return
	var middle: Vector3 = Vector3.ZERO
	var count: int = 0
	for other: Enemy in flock:
		if other != self and other is not Escort:
			middle += other.global_position
			count += 1
	var goal: Vector3
	if count == 0:
		goal = global_position
		if global_position.distance_to(player.global_position) < MIN_DISTANCE:
			goal += _flat(global_position - player.global_position, Vector3.BACK) * BEHIND
	else:
		middle /= count
		goal = middle + _flat(middle - player.global_position, Vector3.FORWARD) * BEHIND
	goal = ground.nearest(Vector3(goal.x, 0.0, goal.z))
	if goal.distance_to(global_position) > 1.0:
		_way = ground.path(global_position, goal)


## Only one shot, and no other after it.
func _enter(next: State) -> void:
	_is_lob = false
	super(next)


static func _flat(way: Vector3, otherwise: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(way.x, 0.0, way.z)
	return flat.normalized() if flat.length() > 0.01 else otherwise


## A part of a ball, towards -Z: a faint skin, and bright ribs that tell its shape.
static func _dome() -> Mesh:
	if _dome_mesh != null:
		return _dome_mesh
	var mesh: ArrayMesh = ArrayMesh.new()
	var fill: SurfaceTool = SurfaceTool.new()
	var ribs: SurfaceTool = SurfaceTool.new()
	fill.begin(Mesh.PRIMITIVE_TRIANGLES)
	ribs.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ALONG: int = 12
	const UP: int = 6
	var low: float = deg_to_rad(-25.0)
	var high: float = deg_to_rad(65.0)
	var at: Callable = func(i: float, j: float) -> Vector3:
		var turn: float = lerpf(-DOME_HALF, DOME_HALF, i / ALONG)
		var tilt: float = lerpf(low, high, j / UP)
		return Vector3(sin(turn) * cos(tilt), sin(tilt), -cos(turn) * cos(tilt))
	var quad: Callable = func(tool: SurfaceTool, a: Vector2, b: Vector2) -> void:
		var corners: Array[Vector3] = [at.call(a.x, a.y), at.call(b.x, a.y), at.call(b.x, b.y), at.call(a.x, b.y)]
		for index: int in [0, 1, 2, 0, 2, 3] as Array[int]:
			tool.set_normal(corners[index])
			tool.add_vertex(corners[index])
	for i: int in ALONG:
		for j: int in UP:
			quad.call(fill, Vector2(i, j), Vector2(i + 1, j + 1))
	for i: int in ALONG:
		for edge: float in [0.0, float(UP)] as Array[float]:
			quad.call(ribs, Vector2(i, edge - 0.08), Vector2(i + 1, edge + 0.08))
	for j: int in UP:
		for edge: float in [0.0, ALONG / 2.0, float(ALONG)] as Array[float]:
			quad.call(ribs, Vector2(edge - 0.1, j), Vector2(edge + 0.1, j + 1))
	fill.set_material(Enemy.light_material(COLOR, 0.7, 0.12))
	ribs.set_material(Enemy.light_material(COLOR, 1.8, 0.85))
	fill.commit(mesh)
	ribs.commit(mesh)
	_dome_mesh = mesh
	return _dome_mesh


## A thread from it to each one that it covers, towards -Z and 1 long.
static func _link() -> Mesh:
	if _link_mesh == null:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3.ONE
		var tool: SurfaceTool = SurfaceTool.new()
		tool.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.5)))
		tool.set_material(Enemy.light_material(COLOR, 1.4, 0.6))
		_link_mesh = tool.commit()
	return _link_mesh
