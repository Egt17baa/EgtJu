class_name CampaignModel
extends RefCounted
## Where the player is in the story. It says what comes next; others make it happen.

## Besides the start of each chapter, where a closed or lost game goes on from. Outside
## the combats nothing may hurt the player, so dying always repeats a combat. A question is
## one because it waits for as long as they want, right after a combat, and so is a truce. After
## the credits there is one more: what is left to see.
const CHECKPOINT_TYPES: Array[StringName] = [&"combat", &"upgrade", &"choice", &"marks", &"ask", &"truce",
		&"tow", &"hover", &"ride", &"tether", &"swarm", &"leap"]
## Of the steps that ask something and remember the answer. A truce has no menu: what the
## player does in it is the answer.
const QUESTION_TYPES: Array[StringName] = [&"ask", &"truce"]
const TRUCE_OPTIONS: Array[StringName] = [&"listen", &"fire"]

var story: DialogueScript
var chapter: int = 1
## Index in the script, counting all the chapters.
var step: int = 0
var is_finished: bool = false
## The option taken in the final choice; empty until then.
var ending: StringName = &""
## What the player has answered in this game: the option of each question, by its step.
var answers: Dictionary[StringName, StringName] = {}


func _init(told: DialogueScript = DialogueScript.load_default()) -> void:
	story = told


## The step to play now, as it is in the script; {} once finished. Do not modify it.
func current() -> Dictionary:
	return {} if is_finished else story.steps[step]


## The step that would come after this one; {} if there is none.
func next() -> Dictionary:
	var index: int = story.steps.size() if is_finished else _next_step()
	return story.steps[index] if index < story.steps.size() else {}


## Goes on to the next step. At a choice it does nothing: use choose(). Nor at a question:
## use answer().
func advance() -> void:
	if is_finished or current()["type"] == &"choice" or current()["type"] in QUESTION_TYPES:
		return
	_go_on()


## Takes an option of the current choice and goes on. Ignores anything else.
func choose(option: StringName) -> void:
	if is_finished or current()["type"] != &"choice":
		return
	for offered: Dictionary in current()["options"] as Array:
		if offered["id"] == option:
			ending = option
			_go_on()
			return


## Answers the current question and goes on. Ignores anything else.
func answer(option: StringName) -> void:
	if is_finished or option not in _options_of(current()):
		return
	answers[current()["id"]] = option
	_go_on()


## The options of every question, by its step.
func questions() -> Dictionary[StringName, Array]:
	var asked: Dictionary[StringName, Array] = {}
	for told: Dictionary in story.steps:
		if told["type"] in QUESTION_TYPES:
			asked[told["id"]] = _options_of(told)
	return asked


## Of some shots, lines or whatever, the ones for this ending and these answers. Without an
## answer, none of the ones that depend on it.
func shown(items: Array) -> Array:
	return items.filter(func(item: Dictionary) -> bool:
		if item.get("ending", ending) != ending:
			return false
		var condition: String = item.get("if", "")
		return condition.is_empty() \
				or answers.get(StringName(condition.get_slice("/", 0)), &"") == StringName(condition.get_slice("/", 1)))


func is_at_checkpoint() -> bool:
	return not is_finished and _is_checkpoint(step)


## The latest checkpoint, for restore(). In the credits, what comes after them; {} if there
## is nothing, or once finished.
func checkpoint() -> Dictionary:
	if is_finished:
		return {}
	if current()["type"] == &"credits":
		var after: int = _next_step()
		return {"step": story.steps[after]["id"]} if after < story.steps.size() else {}
	var index: int = step
	while not _is_checkpoint(index) or story.steps[index].get("ending", ending) != ending:
		index -= 1
	return {"step": story.steps[index]["id"]}


## How many upgrades have been offered before this step.
func upgrades_before() -> int:
	return story.steps.slice(0, step).filter(
			func(past: Dictionary) -> bool: return past["type"] == &"upgrade").size()


## The steps of this chapter that led here, the latest one first.
func before() -> Array[Dictionary]:
	var past: Array[Dictionary] = []
	for told: Dictionary in story.steps.slice(0, step):
		if told["chapter"] == chapter and told.get("ending", ending) == ending:
			past.push_front(told)
	return past


## Everything that the steps before this one have changed in its place, in order: whoever goes
## on from here finds it as it was. An `act` that only points at something leaves nothing.
func acts_before() -> Array[StringName]:
	var acts: Array[StringName] = []
	var past: Array[Dictionary] = before()
	past.reverse()
	for told: Dictionary in past:
		var sources: Array = [told.get("shots", []), told.get("acts", [])]
		for mark: Dictionary in told.get("marks", []) as Array:
			sources.append(mark.get("acts", []))
		for source: Array in sources:
			for item: Dictionary in shown(source):
				if item.get("act", &"point") != &"point":
					acts.append(item["act"])
	return acts


## The options of every choice.
func endings() -> Array[StringName]:
	var ids: Array[StringName] = []
	for told: Dictionary in story.steps:
		if told["type"] == &"choice":
			for option: Dictionary in told["options"] as Array:
				ids.append(option["id"])
	return ids


## Goes to a checkpoint. If it is not valid, goes to the start and returns false. After the
## choice it needs the ending that was reached; before it, that is of another game. Of the
## replies, it takes the ones to the questions before that step.
func restore(data: Dictionary, reached: StringName = &"", replies: Dictionary[StringName, StringName] = {}) -> bool:
	chapter = 1
	step = 0
	is_finished = false
	ending = &""
	answers = {}
	var id: Variant = data.get("step")
	if data.size() != 1 or not (id is String or id is StringName):
		return false
	var has_chosen: bool = false
	for i: int in story.steps.size():
		if story.steps[i]["type"] == &"choice":
			has_chosen = true
		elif has_chosen and (reached not in endings() or story.steps[i].get("ending", reached) != reached):
			continue
		if story.steps[i]["id"] == id and _is_checkpoint(i):
			if story.steps[i]["type"] != &"choice" and has_chosen:
				ending = reached
			step = i
			chapter = story.steps[i]["chapter"]
			for past: Dictionary in story.steps.slice(0, i):
				if replies.get(past["id"], &"") in _options_of(past):
					answers[past["id"]] = replies[past["id"]]
			return true
	return false


## Of a question; none if it is another type of step.
static func _options_of(told: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	if told["type"] == &"truce":
		return TRUCE_OPTIONS
	if told["type"] == &"ask":
		for option: Dictionary in told["options"] as Array:
			ids.append(option["id"])
	return ids


func _go_on() -> void:
	step = _next_step()
	is_finished = step >= story.steps.size()
	if not is_finished:
		chapter = story.steps[step]["chapter"]


## Without the steps that belong to the other ending.
func _next_step() -> int:
	var next: int = step + 1
	while next < story.steps.size() and story.steps[next].get("ending", ending) != ending:
		next += 1
	return next


func _is_checkpoint(index: int) -> bool:
	return index == 0 or story.steps[index]["type"] in CHECKPOINT_TYPES \
			or story.steps[index]["chapter"] != story.steps[index - 1]["chapter"] \
			or story.steps[index - 1]["type"] == &"credits"
