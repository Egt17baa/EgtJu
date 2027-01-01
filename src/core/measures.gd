class_name Measures
extends RefCounted
## How the game runs on the device of the player, for them to look at and to copy. It is only ever in a file of theirs,
## with nothing about who they are, nor when it was: the seconds are those since the game was opened.

const COLUMNS: Array[String] = ["seconds", "mode", "place", "wave", "quality", "fps_limit", "render_scale", "fps", "low",
		"ms", "enemies", "debris", "draw_calls", "video_mb", "version", "renderer", "graphics"]
## The ones that are words. The others are numbers.
const WORDS: Array[String] = ["mode", "place", "version", "renderer", "graphics"]
## Decimals of the ones that have any.
const DECIMALS: Dictionary[String, int] = {"render_scale": 2, "fps": 1, "low": 1, "ms": 2}
## Nobody plays in them: they are in no summary.
const STILL_MODES: Array[String] = ["menu", "pause"]
## As in SettingsData.Quality.
const QUALITIES: Array[String] = ["settings.quality_low", "settings.quality_medium", "settings.quality_high"]
## What each line of the file tells.
const LINE_SECONDS: float = 5.0
## The frames that are kept, in seconds.
const KEPT_SECONDS: float = 10.0
## The part of the frames that are the worst.
const WORST: float = 0.01
const MOST_BYTES: int = 512 * 1024
## The heat is the difference between the first ones and the last ones of the same session.
const HEAT_SECONDS: float = 300.0

static var path: String = "user://medidas.csv"

## Seconds that each one took, from _first on.
var _frames: PackedFloat32Array = []
var _first: int = 0
var _total: float = 0.0
## The session has its header in the file.
var _has_begun: bool = false


## One more frame, in real seconds.
func add(seconds: float) -> void:
	_frames.append(seconds)
	_total += seconds
	while _total > KEPT_SECONDS and _first < _frames.size() - 1:
		_total -= _frames[_first]
		_first += 1
	if _first > 1024:
		_frames = _frames.slice(_first)
		_first = 0


## What comes has nothing to do with what there was: another place, or a pause.
func forget() -> void:
	_frames.clear()
	_first = 0
	_total = 0.0


## The mean of the last seconds, or 0 if there are no frames.
func fps(seconds: float) -> float:
	var frames: PackedFloat32Array = _last(seconds)
	return _rate(frames, 0)


## The mean of the 1 % that took the longest.
func low(seconds: float) -> float:
	var frames: PackedFloat32Array = _last(seconds)
	frames.sort()
	return _rate(frames, frames.size() - ceili(frames.size() * WORST))


## Adds a line, by COLUMNS. Each session begins with the names of the columns.
func write(values: Dictionary) -> Error:
	var is_new: bool = not FileAccess.file_exists(path)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE if is_new else FileAccess.READ_WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.seek_end()
	if is_new or not _has_begun:
		file.store_string(_header())
	_has_begun = true
	file.store_string(line(values))
	var bytes: int = file.get_length()
	file.close()
	return _drop_the_oldest() if bytes > MOST_BYTES else OK


static func line(values: Dictionary) -> String:
	var cells: PackedStringArray = []
	for column: String in COLUMNS:
		cells.append(str(values[column]).replace(",", " ") if column in WORDS else String.num(values[column], DECIMALS.get(column, 0)))
	return ",".join(cells) + "\n"


static func read() -> String:
	var copy: String = SafeFile.find(path)
	return FileAccess.get_file_as_string(copy) if FileAccess.file_exists(copy) else ""


static func erase() -> void:
	for copy: String in [path, path + ".tmp"] as Array[String]:
		if FileAccess.file_exists(copy):
			DirAccess.remove_absolute(copy)


## From the text of the file, only with the version of the last one, which "last_row" is. "places": an Array of {place,
## fps, low, minutes}, in the order in which they were seen. "settings": the same for each {quality, fps_limit}, with
## its render_scale.
## "first" and "last": the mean of the frames when the longest session began and when it ended, or 0 if it was too short.
static func summarize(text: String) -> Dictionary:
	var rows: Array[Dictionary] = []
	var longest: Array[Dictionary] = []
	var sessions: Array[Array] = _sessions(text)
	var last: Dictionary = {}
	for session: Array[Dictionary] in sessions:
		if not session.is_empty():
			last = session[-1]
	for session: Array[Dictionary] in sessions:
		if session.is_empty() or session[0]["version"] != last["version"]:
			continue
		rows.append_array(session)
		if _length(session) > _length(longest):
			longest = session
	var is_long: bool = _length(longest) >= HEAT_SECONDS * 2.0
	return {"last_row": last, "places": _by(rows, ["place"]), "settings": _by(rows, ["quality", "fps_limit"]),
			"first": _mean(longest, 0.0, HEAT_SECONDS) if is_long else 0.0,
			"last": _mean(longest, _length(longest) - HEAT_SECONDS, INF) if is_long else 0.0}


## The same, to be read by whoever gets it.
static func tell(summary: Dictionary) -> String:
	var places: Array[Dictionary] = summary["places"]
	if places.is_empty():
		return Texts.of("meter.nothing")
	var last: Dictionary = summary["last_row"]
	var lines: PackedStringArray = [Texts.of("meter.summary", {"version": last["version"]}),
			"%s, %s" % [last["graphics"], last["renderer"]]]
	for one: Dictionary in summary["settings"] as Array[Dictionary]:
		var limit: int = one["fps_limit"]
		lines.append(Texts.of("meter.summary_settings", {"quality": Texts.of(QUALITIES[clampi(one["quality"], 0, 2)]),
				"limit": Texts.of("meter.limit", {"limit": limit}) if limit > 0 else Texts.of("meter.no_limit"),
				"scale": roundi(one["render_scale"] * 100.0), "fps": number(one["fps"]), "low": number(one["low"]),
				"minutes": number(one["minutes"])}))
	for one: Dictionary in places:
		var key: String = "place.%s" % one["place"]
		var title: String = Texts.of(key)
		lines.append(Texts.of("meter.summary_place", {"place": one["place"] if title == key else title, "fps": number(one["fps"]),
				"low": number(one["low"]), "minutes": number(one["minutes"])}))
	var first: float = summary["first"]
	var end: float = summary["last"]
	if first <= 0.0:
		lines.append(Texts.of("meter.no_heat"))
	else:
		lines.append(Texts.of("meter.heat", {"first": number(first), "last": number(end),
				"change": "%+d" % roundi((end / first - 1.0) * 100.0)}))
	return "\n".join(lines)


static func number(value: float) -> String:
	return Texts.number(snappedf(value, 0.1))


## The mean of the rows that share those cells, with how long they last.
static func _by(rows: Array[Dictionary], cells: Array[String]) -> Array[Dictionary]:
	var sums: Dictionary[Array, Dictionary] = {}
	for row: Dictionary in rows:
		var key: Array = cells.map(func(cell: String) -> Variant: return row[cell])
		var sum: Dictionary = sums.get_or_add(key, {"fps": 0.0, "low": 0.0, "render_scale": 0.0, "lines": 0})
		for i: int in cells.size():
			sum[cells[i]] = key[i]
		for cell: String in ["fps", "low", "render_scale"] as Array[String]:
			sum[cell] += row[cell]
		sum["lines"] += 1
	var all: Array[Dictionary] = []
	for sum: Dictionary in sums.values():
		for cell: String in ["fps", "low", "render_scale"] as Array[String]:
			sum[cell] /= sum["lines"]
		sum["minutes"] = sum["lines"] * LINE_SECONDS / 60.0
		all.append(sum)
	return all


static func _header() -> String:
	return ",".join(COLUMNS) + "\n"


## The rows of each session in which somebody was playing. Whatever is not a whole line is left out.
static func _sessions(text: String) -> Array[Array]:
	var sessions: Array[Array] = []
	var session: Array[Dictionary] = []
	for written: String in text.split("\n", false):
		if written == _header().strip_edges():
			session = []
			sessions.append(session)
			continue
		var row: Dictionary = _row(written)
		if not row.is_empty() and row["mode"] not in STILL_MODES:
			if sessions.is_empty():
				sessions.append(session)
			session.append(row)
	return sessions


static func _row(written: String) -> Dictionary:
	var cells: PackedStringArray = written.split(",")
	if cells.size() != COLUMNS.size():
		return {}
	var row: Dictionary = {}
	for i: int in cells.size():
		if COLUMNS[i] in WORDS:
			row[COLUMNS[i]] = cells[i]
		elif cells[i].is_valid_float():
			row[COLUMNS[i]] = cells[i].to_float()
		else:
			return {}
	return row


static func _length(session: Array[Dictionary]) -> float:
	return session[-1]["seconds"] - session[0]["seconds"] if not session.is_empty() else 0.0


## Of the frames, between two moments since the session began.
static func _mean(session: Array[Dictionary], from: float, to: float) -> float:
	var sum: float = 0.0
	var count: int = 0
	for row: Dictionary in session:
		var at: float = row["seconds"] - session[0]["seconds"]
		if at >= from and at <= to:
			sum += row["fps"]
			count += 1
	return sum / count if count > 0 else 0.0


static func _drop_the_oldest() -> Error:
	var text: String = read()
	@warning_ignore("integer_division")
	return SafeFile.save(path, _header() + text.substr(text.find("\n", text.length() / 2) + 1))


## A copy of the ones of the last seconds.
func _last(seconds: float) -> PackedFloat32Array:
	var from: int = _first
	if seconds < _total:
		from = _frames.size()
		var sum: float = 0.0
		while from > _first and sum < seconds:
			from -= 1
			sum += _frames[from]
	return _frames.slice(from)


static func _rate(frames: PackedFloat32Array, from: int) -> float:
	var sum: float = 0.0
	for i: int in range(from, frames.size()):
		sum += frames[i]
	return (frames.size() - from) / sum if sum > 0.0 else 0.0
