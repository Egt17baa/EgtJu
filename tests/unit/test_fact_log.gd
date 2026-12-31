extends TestCase
## What has happened, for whoever wants to talk about it later.


func test_what_is_noted_can_be_counted_and_found() -> void:
	var facts: FactLog = FactLog.new()
	var heard: Array[Dictionary] = []
	facts.noted.connect(func(fact: Dictionary) -> void: heard.append(fact))
	facts.note(&"powered", &"reactor", &"player", 120.0)
	facts.advance(1.5)
	facts.note(&"powered", &"plaza")
	facts.note(&"fall")
	check_eq(facts.count(&"powered"), 2, "anywhere")
	check_eq(facts.count(&"powered", &"reactor"), 1)
	check_eq(facts.count(&"powered", &"beach"), 0)
	check_eq(facts.count(&"nothing"), 0)
	check_eq(facts.latest(&"powered"), {"id": &"powered", "place": &"plaza", "who": &"", "time": 1.5, "amount": 0.0})
	check_eq(facts.latest(&"powered", &"reactor"),
			{"id": &"powered", "place": &"reactor", "who": &"player", "time": 0.0, "amount": 120.0})
	check_eq(facts.latest(&"powered", &"beach"), {})
	check_eq(heard.size(), 3)
	check_eq(heard[1], facts.latest(&"powered"))
	check(heard[0].is_read_only() and facts.latest(&"fall").is_read_only(), "nobody can change what happened")


func test_the_oldest_go_first() -> void:
	var facts: FactLog = FactLog.new()
	facts.note(&"first")
	for i: int in FactLog.MOST - 1:
		facts.note(&"kill", &"reactor", &"", i)
	check_eq(facts.count(&"first"), 1, "all fit")
	facts.note(&"kill", &"plaza")
	check_eq(facts.count(&"first"), 0)
	check_eq(facts.latest(&"first"), {})
	check_eq(facts.count(&"kill"), FactLog.MOST)
	facts.note(&"kill", &"plaza")
	check_eq(facts.count(&"kill"), FactLog.MOST)
	check_eq(facts.count(&"kill", &"reactor"), FactLog.MOST - 2)


func test_clearing_starts_again() -> void:
	var facts: FactLog = FactLog.new()
	facts.advance(10.0)
	facts.note(&"kill")
	facts.clear()
	check_eq(facts.count(&"kill"), 0)
	facts.note(&"kill")
	check_eq(facts.latest(&"kill")["time"], 0.0, "also the time")


func test_nonsense_does_not_spoil_it() -> void:
	var facts: FactLog = FactLog.new()
	facts.advance(2.0)
	for delta: float in [NAN, INF, -INF, -1.0, 0.0] as Array[float]:
		facts.advance(delta)
	facts.note(&"")
	check_eq(facts.count(&""), 0, "without a name it is nothing")
	for amount: float in [NAN, INF, -INF] as Array[float]:
		facts.note(&"odd", &"nowhere", &"", amount)
		check_eq(facts.latest(&"odd"), {"id": &"odd", "place": &"nowhere", "who": &"", "time": 2.0, "amount": 0.0})
	facts.advance(1.0e308)
	facts.advance(1.0e308)
	facts.note(&"late")
	check(is_finite(facts.latest(&"late")["time"] as float), "the time stays a number")


## A listener that notes something else, as one that counts in threes would.
func test_noting_while_hearing_keeps_the_order() -> void:
	var facts: FactLog = FactLog.new()
	var answer: Callable = func(fact: Dictionary) -> void:
		if fact["id"] == &"kill":
			facts.note(&"answer")
	facts.noted.connect(answer)
	for i: int in FactLog.MOST:
		facts.note(&"kill")
	@warning_ignore("integer_division")
	check_eq([facts.count(&"kill"), facts.count(&"answer")], [FactLog.MOST / 2, FactLog.MOST / 2])
	# It holds the log that holds it.
	facts.noted.disconnect(answer)
