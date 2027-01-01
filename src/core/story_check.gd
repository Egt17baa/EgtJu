class_name StoryCheck
extends RefCounted
## Says with words what is wrong in the data of a story, as it comes from its file. The tests
## ask it, so that a field with a wrong name never gets to somebody who is playing.

## The names that each place answers to: what a step can go to, tow or fight in, and what can
## happen there.
const NAMES: Dictionary[String, Dictionary] = {
	"dock": {"acts": ["light_out"]},
	"cargo_deck": {"acts": ["light_out"]},
	"reactor": {"acts": ["light_out"]},
	"outside": {"acts": ["speaker_on_seat", "bees_aboard"]},
	"hangar": {
		"points": ["hangar_start", "empty_pad", "board", "gate_02", "container_to", "engine_half", "engine_to", "hover_1", "hover_2", "ride_1", "ride_2", "line", "lane",
			"lever", "limit", "line_home", "gate_00", "still_star", "ship"],
		"loads": ["container", "engine"],
		"areas": ["hangar_south"],
		"acts": ["container_placed", "engine_half", "engine_on", "speaker_on_seat", "ship_ready", "engine_torn"],
	},
	"plaza": {
		"points": ["plaza_start", "blanket", "odile_door", "lito_door", "nela_door", "door_41", "flowers_1", "flowers_2",
			"flowers_3", "flowers_4", "flowers_5", "flowers_6", "hive", "lemon_tree", "guard_a", "guard_b", "guard_c",
			"airlock", "airlock_guard", "airlock_aside"],
		"things": ["bed", "socket", "message"],
		"acts": ["uncover", "open_41", "dawn", "bees_home"],
	},
	"beach": {
		"points": ["lock_out", "out_1", "out_2", "out_3", "in_1", "in_2", "in_3", "recorder", "stones", "field_start",
			"guard_1", "guard_2", "guard_3", "guard_4", "back_1", "back_2", "back_3", "back_4", "land_1", "land_2",
			"land_3", "land_4", "chairs", "chairs_side", "hole"],
		"areas": ["field", "ledge_1", "ledge_2"],
		"acts": ["lock_opens", "out_falls", "take_tag", "take_plate", "salute", "lock_air", "guards_fight", "guard_4_stays"],
	},
}
## What a shot does by itself, wherever it is.
const SHOT_ACTS: Array[String] = ["point"]

## The fields of each type of step and what each one is. The ones that end in ? may be missing.
const STEPS: Dictionary[String, Dictionary] = {
	"cutscene": {"shots": "shots"},
	"dialogue": {"lines": "lines"},
	"tutorial": {"goals": "list"},
	"combat": {"waves": "waves", "warning": "positive", "barks": "barks", "acts?": "acts", "boss?": "id", "area?": "area",
		"from?": "places", "stand?": "place"},
	"upgrade": {"lines": "lines"},
	"choice": {"prompt": "text", "options": "options"},
	"credits": {"title": "text", "lines": "lines"},
	"ask": {"shot": "id", "seconds": "number", "prompt": "text", "options": "options"},
	"truce": {"start": "place", "place": "place", "text": "text", "hint": "text", "barks": "barks"},
	# The ones that something disturbs, or that take something from the core.
	"marks": {"start": "place", "strikes": "number", "watchers": "watchers", "hint": "text", "marks": "marks"},
	# The rest of them: a walk.
	"walk": {"marks": "marks", "hint": "text", "text?": "text", "order?": "id", "start?": "place", "speed?": "positive",
		"watchers?": "watchers", "barks?": "barks", "acts?": "acts"},
	"tow": {"load": "load", "to": "place", "radius": "positive", "speed?": "positive", "text": "text", "hint": "text",
		"barks?": "barks", "acts?": "acts"},
	# Something heavy that floats: carried through the air ahead of them, or with them on it.
	"hover": {"load": "load", "via?": "places", "to": "place", "radius": "positive", "text": "text", "hint": "text",
		"barks?": "barks", "acts?": "acts"},
	"ride": {"load": "load", "via?": "places", "to": "place", "radius": "positive", "area?": "area", "text": "text", "hint": "text",
		"barks?": "barks", "acts?": "acts"},
	"tether": {"line": "place", "goal": "place", "limit": "place", "home": "place", "radius": "positive", "text": "text",
		"back_text": "text", "hint": "text", "back_hint": "text", "barks?": "barks", "acts?": "acts"},
	"swarm": {"flowers": "places", "home": "place", "radius": "positive", "speed?": "positive", "guards?": "guards",
		"text": "text", "home_text": "text", "hint": "text", "home_hint": "text", "barks?": "barks", "acts?": "acts"},
	"leap": {"jumps": "jumps", "text": "text", "hint": "text", "acts?": "acts"},
}
## Every step can have these: where it is, in which ending, and how Nexo is there (see CompanionRules.MANNERS).
const COMMON: Dictionary[String, String] = {"id": "id", "type": "id", "level?": "level", "ending?": "ending", "nexo?": "manner"}
const MARK: Dictionary[String, String] = {"text": "text", "place": "place", "look": "place", "radius": "positive",
	"seconds": "number", "pull": "number", "dims": "number", "barks": "barks", "ends?": "id", "touch?": "text",
	"desktop?": "text", "one_finger?": "text", "keys_left?": "text", "keys_right?": "text"}
const WALK_MARK: Dictionary[String, String] = {"place": "place", "radius": "positive", "barks": "barks", "text?": "text",
	"look?": "place", "acts?": "acts", "drips?": "yes"}
## nexo, here and in what is said: only if it comes along.
const SHOT: Dictionary[String, String] = {"id": "id", "seconds": "positive", "speaker?": "speaker", "text?": "text",
	"ending?": "ending", "if?": "answer", "act?": "id", "point?": "id", "nexo?": "yes"}
const LINE: Dictionary[String, String] = {"speaker": "speaker", "text": "text", "if?": "answer", "ending?": "ending", "nexo?": "yes"}
const OPTION: Dictionary[String, String] = {"id": "id", "title": "text", "text": "text"}
const WATCHER: Dictionary[String, String] = {"place": "place", "aside?": "place", "if?": "answer"}
const JUMP: Dictionary[String, String] = {"from": "place", "to": "place", "seconds": "positive", "held?": "positive"}
const GUARDS: Dictionary[String, String] = {"after": "number", "places": "places"}
const WAVE: Dictionary[String, String] = {"walkers": "number", "drones": "number"}

var _found: PackedStringArray = []
var _speakers: Dictionary = {}
var _endings: Array[String] = []
## Of the step that is being looked at.
var _level: String = ""
var _moments: Array[String] = []
var _has_nexo: bool = false
## The options of each question that has already been asked.
var _asked: Dictionary[String, Array] = {}


## Nothing if it can be played.
static func problems(data: Dictionary) -> PackedStringArray:
	var check: StoryCheck = StoryCheck.new()
	check._check_all(data)
	return check._found


func _check_all(data: Dictionary) -> void:
	for field: String in ["speakers", "upgrades"] as Array[String]:
		if data.get(field) is not Dictionary:
			_found.append("the story lacks its '%s'" % field)
	if data.get("chapters") is not Array:
		_found.append("the story lacks its 'chapters'")
		return
	_speakers = data["speakers"] if data.get("speakers") is Dictionary else {}
	var steps: Array[Array] = []
	for number: int in (data["chapters"] as Array).size():
		var chapter: Variant = data["chapters"][number]
		var where: String = "chapter %d" % (number + 1)
		if chapter is not Dictionary or (chapter as Dictionary).get("steps") is not Array:
			_found.append("%s has no steps" % where)
			continue
		var fields: Dictionary = (chapter as Dictionary).duplicate()
		fields.erase("steps")
		_check_fields(fields, {"title": "text", "level": "level"}, where)
		for step: Variant in chapter["steps"] as Array:
			if step is not Dictionary or (step as Dictionary).get("type") is not String or (step as Dictionary).get("id") is not String:
				_found.append("%s has a step without id or type" % where)
				continue
			steps.append([step, str((chapter as Dictionary).get("level", ""))])
			if step["type"] == "choice" and (step as Dictionary).get("options") is Array:
				for option: Variant in step["options"] as Array:
					if option is Dictionary:
						_endings.append(str((option as Dictionary).get("id", "")))
	var seen: Dictionary[String, bool] = {}
	for about: Array in steps:
		var step: Dictionary = about[0]
		if seen.has(step["id"]):
			_found.append("%s is twice" % step["id"])
		seen[step["id"]] = true
		_level = str(step.get("level", about[1]))
		_check_step(step)


func _check_step(step: Dictionary) -> void:
	var id: String = step["id"]
	var type: String = step["type"]
	if type == "marks" and not step.has("strikes"):
		type = "walk"
	if type not in STEPS or (type == "walk" and step["type"] == "walk"):
		_found.append("%s: there is no type '%s'" % [id, step["type"]])
		return
	_moments = _moments_of(type, step)
	_has_nexo = str(step.get("nexo", CompanionRules.AWAY)) != CompanionRules.AWAY
	var fields: Dictionary[String, String] = COMMON.duplicate()
	for field: String in STEPS[type]:
		fields[field] = STEPS[type][field]
	if type == "walk" and str(step.get("order", "")) == "any":
		fields.erase("text?")
		fields["text"] = "text"
	_check_fields(step, fields, id)
	match type:
		"walk":
			_check_walk(step, id)
		"swarm":
			var guards: Variant = step.get("guards")
			if guards is Dictionary and _is_number((guards as Dictionary).get("after")) and step.get("flowers") is Array \
					and (guards["after"] < 1 or guards["after"] > (step["flowers"] as Array).size()):
				_found.append("%s: the guards come after a group that there is not" % id)
		"leap":
			_check_held(step.get("jumps"), id)
		"combat":
			_check_waiting(step, id)
		"ask":
			_asked[id] = _ids_of(step.get("options"))
		"truce":
			_asked[id] = CampaignModel.TRUCE_OPTIONS.map(func(option: StringName) -> String: return String(option))


## When the words and the acts of a step can come.
static func _moments_of(type: String, step: Dictionary) -> Array[String]:
	var moments: Array[String] = ["start"]
	match type:
		"combat":
			if step.get("waves") is Array:
				for wave: int in range(2, (step["waves"] as Array).size() + 1):
					moments.append("wave_%d" % wave)
			if step.has("boss"):
				moments.append_array(["phase_2", "phase_3"] as Array[String])
			moments.append("cleared")
		"truce":
			moments.append_array(["hit", "listen", "fire"] as Array[String])
		"tow", "hover", "ride":
			moments.append_array(["hook", "half", "done"] as Array[String])
		"tether":
			moments.append_array(["line", "limit", "done"] as Array[String])
		"swarm":
			if step.get("flowers") is Array:
				for group: int in (step["flowers"] as Array).size():
					moments.append("group_%d" % (group + 1))
			moments.append("done")
		"leap":
			if step.get("jumps") is Array:
				for jump: int in (step["jumps"] as Array).size():
					moments.append("jump_%d" % (jump + 1))
			moments.append("done")
	return moments


func _check_walk(step: Dictionary, id: String) -> void:
	var is_any: bool = str(step.get("order", "")) == "any"
	if step.has("order") and not is_any:
		_found.append("%s: 'order' cannot be '%s'" % [id, step["order"]])
	if step.has("text") and not is_any:
		_found.append("%s: 'text' is only for order any" % id)
	if is_any or step.get("marks") is not Array:
		return
	for i: int in (step["marks"] as Array).size():
		if step["marks"][i] is Dictionary and not (step["marks"][i] as Dictionary).has("text"):
			_found.append("%s: mark %d lacks 'text'" % [id, i + 1])


func _check_held(jumps: Variant, id: String) -> void:
	if jumps is not Array:
		return
	for i: int in (jumps as Array).size() - 1:
		if jumps[i] is Dictionary and (jumps[i] as Dictionary).has("held"):
			_found.append("%s: only the last jump can be held" % id)


## Who already stands there is one of the first wave.
func _check_waiting(step: Dictionary, id: String) -> void:
	if step.has("stand") and not step.has("from"):
		_found.append("%s: 'stand' is only for where somebody waits" % id)
	var waves: Variant = step.get("waves")
	if step.get("from") is not Array or waves is not Array or (waves as Array).is_empty() or waves[0] is not Dictionary:
		return
	var first: int = int(waves[0].get("walkers", 0)) + int(waves[0].get("drones", 0))
	if (step["from"] as Array).size() > first:
		_found.append("%s: %d enemies wait and the first wave has %d" % [id, (step["from"] as Array).size(), first])


func _check_fields(value: Dictionary, fields: Dictionary, where: String) -> void:
	for field: String in fields:
		if not field.ends_with("?") and not value.has(field):
			_found.append("%s lacks '%s'" % [where, field])
	_check_nexo(value, where)
	for field: Variant in value:
		var kind: String = fields.get(field, fields.get("%s?" % field, ""))
		if kind.is_empty():
			_found.append("%s has an unknown field '%s'" % [where, field])
		else:
			_check_value(value[field], kind, str(field), where)


## What is only for when it comes along is never seen nor said in a step that wants it away.
func _check_nexo(item: Dictionary, where: String) -> void:
	if item.get("nexo") is bool and item["nexo"] and not _has_nexo:
		_found.append("%s: something is for Nexo, which is away" % where)


func _check_value(value: Variant, kind: String, field: String, where: String) -> void:
	match kind:
		"text", "id":
			_check_text(value, kind == "id", field, where)
		"number", "positive":
			if not _is_number(value):
				_found.append("%s: '%s' is not a number" % [where, field])
			elif kind == "positive" and value <= 0.0:
				_found.append("%s: '%s' has to be more than 0" % [where, field])
		"place":
			_check_place(value, field, where)
		"yes":
			if value is not bool:
				_found.append("%s: '%s' is neither true nor false" % [where, field])
		"level":
			if value is not String or not NAMES.has(value as String):
				_found.append("%s: there is no level '%s'" % [where, value])
		"manner":
			if value is not String or StringName(value as String) not in CompanionRules.MANNERS:
				_found.append("%s: '%s' cannot be '%s'" % [where, field, value])
		"ending":
			if value is not String or value not in _endings:
				_found.append("%s: there is no ending '%s'" % [where, value])
		"speaker":
			if value is not String or not _speakers.has(value):
				_found.append("%s: there is no speaker '%s'" % [where, value])
		"answer":
			_check_answer(value, where)
		"load":
			_check_name(value, "loads", "load", where)
		"area":
			_check_name(value, "areas", "area", where)
		"guards":
			if value is Dictionary:
				_check_fields(value, GUARDS, "%s: guards" % where)
			else:
				_found.append("%s: 'guards' is not a group of fields" % where)
		_:
			_check_list(value, kind, field, where)


func _check_text(value: Variant, is_id: bool, field: String, where: String) -> void:
	if value is not String:
		_found.append("%s: '%s' is not a text" % [where, field])
	elif (value as String).strip_edges().is_empty():
		_found.append("%s: '%s' is empty" % [where, field])
	elif is_id and not (value as String).is_valid_ascii_identifier():
		_found.append("%s: '%s' cannot be '%s'" % [where, field, value])


func _check_list(value: Variant, kind: String, field: String, where: String) -> void:
	if value is not Array:
		_found.append("%s: '%s' is not a list" % [where, field])
		return
	if (value as Array).is_empty() and kind not in ["barks", "acts", "watchers", "waves"]:
		_found.append("%s: '%s' is empty" % [where, field])
	for i: int in (value as Array).size():
		var item: Variant = value[i]
		if kind == "places":
			_check_place(item, field, where)
			continue
		if item is not Dictionary:
			_found.append("%s: something in '%s' is not a group of fields" % [where, field])
			continue
		match kind:
			"barks":
				_check_moment(item, "a bark", "speaker", where)
			"acts":
				_check_moment(item, "an act", "act", where)
			"marks":
				var moments: Array[String] = _moments
				_moments = ["go", "stay", "done"]
				_check_fields(item, MARK if item.has("seconds") else WALK_MARK, "%s: mark %d" % [where, i + 1])
				_moments = moments
			"jumps":
				_check_fields(item, JUMP, "%s: jump %d" % [where, i + 1])
			"shots":
				_check_fields(item, SHOT, "%s: shot %d" % [where, i + 1])
				_check_shot(item, where)
			"lines":
				_check_fields(item, LINE, "%s: line %d" % [where, i + 1])
			"options":
				_check_fields(item, OPTION, "%s: option %d" % [where, i + 1])
			"watchers":
				_check_fields(item, WATCHER, "%s: watcher %d" % [where, i + 1])
			"waves":
				_check_fields(item, WAVE, "%s: wave %d" % [where, i + 1])


## Something that is said or done at a moment of its step.
func _check_moment(item: Dictionary, what: String, field: String, where: String) -> void:
	for needed: String in ["at", field] as Array[String]:
		if item.get(needed) is not String:
			_found.append("%s: %s lacks '%s'" % [where, what, needed])
	if item.has("at") and item["at"] not in _moments:
		_found.append("%s: %s at '%s', which never happens" % [where, what, item["at"]])
	var known: Array[String] = ["at", field, "if", "ending", "nexo"]
	if field == "speaker":
		known.append("text")
		_check_text(item.get("text"), false, "text", where)
		if item.has("speaker") and not _speakers.has(item["speaker"]):
			_found.append("%s: a bark of an unknown speaker '%s'" % [where, item["speaker"]])
	elif item.has("act"):
		_check_name(item["act"], "acts", "act", where)
	if item.has("if"):
		_check_answer(item["if"], where.get_slice(":", 0))
	if item.has("nexo"):
		_check_nexo(item, where)
		_check_value(item["nexo"], "yes", "nexo", where)
	for other: Variant in item:
		if other not in known:
			_found.append("%s: %s has an unknown field '%s'" % [where, what, other])


## A shot may happen in another place than its step, so any of them will do.
func _check_shot(shot: Dictionary, where: String) -> void:
	if shot.has("speaker") != shot.has("text"):
		_found.append("%s: a subtitle needs who says it" % where)
	if shot.has("act") and shot["act"] not in SHOT_ACTS and not _is_known(shot["act"], "acts"):
		_found.append("%s: there is no act '%s'" % [where, shot["act"]])
	if shot.has("point") and not _is_known(shot["point"], "things") and not _is_known(shot["point"], "points"):
		_found.append("%s: there is nothing called '%s' to point at" % [where, shot["point"]])


func _is_known(value: Variant, list: String) -> bool:
	return NAMES.values().any(func(names: Dictionary) -> bool: return value in (names.get(list, []) as Array))


func _check_place(value: Variant, field: String, where: String) -> void:
	if value is String:
		_check_name(value, "points", "point", where)
	elif value is not Array or (value as Array).size() != 2 or not (value as Array).all(_is_number):
		_found.append("%s: '%s' is not a name nor x and z" % [where, field])


func _check_name(value: Variant, list: String, what: String, where: String) -> void:
	if value not in (NAMES.get(_level, {}) as Dictionary).get(list, []):
		_found.append("%s: there is no %s '%s' in %s" % [where, what, value, _level])


## «question/option», of one that has been asked before.
func _check_answer(value: Variant, where: String) -> void:
	var condition: String = str(value)
	if condition.count("/") != 1 or condition.get_slice("/", 1) not in _asked.get(condition.get_slice("/", 0), []):
		_found.append("%s: nobody answers '%s' before" % [where, condition])


static func _ids_of(options: Variant) -> Array:
	return (options as Array).map(func(option: Variant) -> String:
		return str((option as Dictionary).get("id", "")) if option is Dictionary else "") if options is Array else []


static func _is_number(value: Variant) -> bool:
	return value is float or value is int
