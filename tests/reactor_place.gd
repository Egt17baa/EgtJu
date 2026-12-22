class_name ReactorPlace
extends Reactor
## The reactor room as the place of the game, for the tests of the enemies: they have to
## find their way among real obstacles.


## Takes the game there. Call it with the game loaded.
static func enter(session: GameSession) -> void:
	var place: ReactorPlace = ReactorPlace.new()
	var world: Node = session.arena.get_parent()
	var index: int = session.arena.get_index()
	var old: Place = session.arena
	world.remove_child(old)
	old.free()
	world.add_child(place)
	world.move_child(place, index)
	session.arena = place
	session.spawner.arena = place
	session.set("_ground", null)
	session.set("_guardian_ground", null)
