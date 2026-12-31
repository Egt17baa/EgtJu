extends TestCase
## What the meter measures and writes, and its summary.

const PATH: String = "user://test_measures.csv"

var _old_path: String = Measures.path


func test_the_frames() -> void:
	var measures: Measures = Measures.new()
	check_eq([measures.fps(1.0), measures.low(10.0)], [0.0, 0.0], "none yet")
	for i: int in 990:
		measures.add(0.01)
	check_near(measures.fps(10.0), 100.0, 0.1)
	check_near(measures.low(10.0), 100.0, 0.1)
	# Ten of a thousand: they are the worst 1 %.
	for i: int in 10:
		measures.add(0.05)
	check_near(measures.low(10.0), 20.0, 0.5)
	check_near(measures.fps(0.5), 20.0, 0.5, "only the last ones")
	for i: int in 3000:
		measures.add(0.01)
	check_near(measures.low(10.0), 100.0, 0.1, "the old ones are gone")
	measures.add(3.0)
	check_near(measures.low(0.5), 1.0 / 3.0, 0.01, "one that takes long is one")
	measures.forget()
	check_eq(measures.fps(10.0), 0.0)
	measures.add(0.02)
	check_near(measures.fps(10.0), 50.0, 0.1, "and it goes on")


func test_the_file() -> void:
	_begin()
	var measures: Measures = Measures.new()
	check_eq(measures.write(_values({})), OK)
	check_eq(measures.write(_values({"seconds": 10.0})), OK)
	var header: String = "seconds,mode,place,wave,quality,fps_limit,render_scale,fps,low,ms,enemies,debris,draw_calls,video_mb"
	check_eq(Measures.read(), "%s\n%s\n%s\n" % [header, "5,endless,reactor,3,1,63,0.85,58.3,41.0,17.15,7,60,812,240",
			"10,endless,reactor,3,1,63,0.85,58.3,41.0,17.15,7,60,812,240"])
	check_eq(Measures.new().write(_values({})), OK)
	check_eq(Measures.read().count(header), 2, "each session has its own")
	Measures.erase()
	check_eq(Measures.read(), "", "erased")
	check_eq(measures.write(_values({})), OK)
	check(Measures.read().begins_with(header), "and it begins again")
	_end()


func test_it_never_grows_too_much() -> void:
	_begin()
	var measures: Measures = Measures.new()
	measures.write(_values({}))
	var one: String = Measures.line(_values({}))
	SafeFile.store(PATH, Measures.read() + one.repeat(Measures.MOST_BYTES / one.length()))
	measures.write(_values({"seconds": 99999.0}))
	var text: String = Measures.read()
	check(text.length() < Measures.MOST_BYTES * 0.52 and text.length() > Measures.MOST_BYTES * 0.48, "%d" % text.length())
	check(text.begins_with("seconds,mode"), "it still says what each one is")
	check(text.contains("\n99999,"), "the last one stays")
	for line: String in text.split("\n", false):
		if line.split(",").size() != Measures.COLUMNS.size():
			check(false, "a broken one: %s" % line)
	_end()


func test_the_summary() -> void:
	var text: String = ""
	var measured: Array[Array] = []
	# A short one before, with another place, and what is not play.
	measured.append([0.0, "story", "dock", 30.0, 20.0])
	measured.append([5.0, "menu", "reactor", 5.0, 5.0])
	text += _file(measured)
	measured.clear()
	for i: int in 180:
		measured.append([100.0 + i * 5.0, "endless", "reactor" if i < 60 else "plaza", 60.0 if i < 60 else 50.0 if i < 120 else 45.0, 40.0])
		measured.append([100.0 + i * 5.0, "pause", "plaza", 1.0, 1.0])
	text += _file(measured) + "half,a,li"
	var summary: Dictionary = Measures.summarize(text)
	var places: Array[Dictionary] = summary["places"]
	check_eq(places.map(func(one: Dictionary) -> String: return one["place"]), ["dock", "reactor", "plaza"])
	check_near(places[1]["fps"], 60.0)
	check_near(places[1]["low"], 40.0)
	check_near(places[1]["minutes"], 5.0)
	check_near(places[2]["fps"], 47.5)
	check_near(places[2]["minutes"], 10.0)
	check_near(summary["first"], 60.0, 0.2, "the first 5 minutes")
	check_near(summary["last"], 45.0, 0.2, "and the last ones")
	check_eq(Measures.tell(summary), "\n".join(["Vórtice, medidor", "Muelle: 30 fps, 1 % peor 20, 0,1 min",
			"Sala del reactor: 60 fps, 1 % peor 40, 5 min", "Plaza: 47,5 fps, 1 % peor 40, 10 min",
			"Calor: %s fps los 5 primeros minutos y %s los 5 últimos (%d %%)" % [Measures.number(summary["first"]),
			Measures.number(summary["last"]), roundi((summary["last"] / summary["first"] - 1.0) * 100.0)]]))


func test_with_little_or_nothing() -> void:
	check_eq(Measures.tell(Measures.summarize("")), Texts.of("meter.nothing"))
	check_eq(Measures.tell(Measures.summarize("rubbish\n,,,\n\n1,2")), Texts.of("meter.nothing"))
	var told: String = Measures.tell(Measures.summarize(_file([[0.0, "endless", "beach", 60.0, 50.0], [595.0, "endless", "beach", 30.0, 20.0]])))
	check(told.contains(Texts.of("meter.no_heat")), told)


func _begin() -> void:
	Measures.path = PATH
	Measures.erase()


func _end() -> void:
	Measures.erase()
	Measures.path = _old_path


func _values(others: Dictionary) -> Dictionary:
	var values: Dictionary = {"seconds": 5.0, "mode": "endless", "place": "reactor", "wave": 3, "quality": 1, "fps_limit": 63,
			"render_scale": 0.85, "fps": 58.3, "low": 41.0, "ms": 17.15, "enemies": 7, "debris": 60, "draw_calls": 812.0, "video_mb": 240.4}
	values.merge(others, true)
	return values


## rows: seconds, mode, place, fps and low.
func _file(rows: Array) -> String:
	var text: String = ",".join(Measures.COLUMNS) + "\n"
	for row: Array in rows:
		text += Measures.line(_values({"seconds": row[0], "mode": row[1], "place": row[2], "fps": row[3], "low": row[4]}))
	return text
