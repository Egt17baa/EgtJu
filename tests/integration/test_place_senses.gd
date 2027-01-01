extends TestCase
## What a place is told about the fight, once each time.


class Deaf extends Level:
	var felt: Array[Array] = []

	func feel(what: Feeling, at: Vector3, strength: float) -> void:
		felt.append([what, at, strength])


func test_the_place_feels_the_fight() -> void:
	var session: GameSession = GameSession.new()
	var place: Deaf = Deaf.new()
	var player: Player = Player.new()
	session.arena = place
	session.player = player
	var senses: PlaceSenses = PlaceSenses.new()
	senses.session = session
	tree.root.add_child(senses)
	session.wave_started.emit(2)
	session.blasted.emit(Vector3(3.0, 0.0, 1.0), 12.0)
	session.struck.emit(Vector3(1.0, 0.0, 1.0), 3.0)
	session.thudded.emit(Vector3.ONE, 0.2)
	session.thudded.emit(Vector3.ONE, 1.0)
	session.health.damage(HealthModel.MAX / 4.0)
	tree.root.add_child(player)
	session.player_hurt.emit(5.0)
	session.wave_cleared.emit(2)
	var kinds: Array = place.felt.map(func(one: Array) -> Level.Feeling: return one[0])
	check_eq(kinds, [Level.Feeling.WAVE, Level.Feeling.BLOW, Level.Feeling.BLOW, Level.Feeling.BLOW, Level.Feeling.HURT, Level.Feeling.CALM] as Array,
			"in order, and a small knock is nothing")
	check_eq(place.felt[1], [Level.Feeling.BLOW, Vector3(3.0, 0.0, 1.0), 1.0] as Array, "where, and never more than 1")
	check_near(place.felt[2][2] as float, 0.5, 0.001, "a smaller one")
	check_near(place.felt[4][2] as float, 0.25, 0.001, "what is missing of their health")
	senses.free()
	player.free()
	place.free()
	session.free()
