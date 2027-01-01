extends TestCase
## The many small things of a single draw: a fixed number, and the oldest ones make room.

const COUNT: int = 16


func test_the_oldest_ones_make_room() -> void:
	var swarm: Swarm = _create()
	for i: int in COUNT * 3:
		swarm.tick(5.0)
		swarm.add(Vector3.RIGHT, Vector3.ONE, Vector3(i, 0, 0))
		check(swarm.multimesh.visible_instance_count <= COUNT, "never more than there are")
	var places: Array[float] = []
	for i: int in COUNT:
		places.append(swarm.item(i).origin.x)
	places.sort()
	check_eq(places[0], COUNT * 2.0, "only the last ones")
	check_eq(places[-1], COUNT * 3.0 - 1.0)
	@warning_ignore("integer_division")
	check_eq(swarm.count(), COUNT - COUNT / Swarm.RETIRED, "the next ones to go have already sunk")
	swarm.free()


## Nobody sees one vanish: it sinks first.
func test_they_sink_before_their_place_is_taken() -> void:
	var swarm: Swarm = _create()
	for i: int in COUNT:
		swarm.tick(1.0)
		swarm.add(Vector3.RIGHT, Vector3.ONE, Vector3.ZERO)
	check(swarm.item(1).basis.y.y <= swarm.clock + Swarm.SINK_SECONDS, "it has begun")
	check(swarm.item(5).basis.y.y >= Swarm.NEVER, "the rest stays for ever")
	swarm.clear()
	check_eq(swarm.count(), 0)
	check_eq(swarm.clock, 0.0, "a clock that is always exact")
	swarm.free()


func _create() -> Swarm:
	return Swarm.new(BoxMesh.new(), ShaderMaterial.new(), COUNT)
