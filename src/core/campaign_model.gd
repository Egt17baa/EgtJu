class_name CampaignModel
extends RefCounted
## Where the player is in the story. It says what comes next; others make it happen.

## Besides the start of each chapter, where a closed or lost game goes on from. Outside
## the combats nothing may hurt the player, so dying always repeats a combat.
const CHECKPOINT_TYPES: Array[StringName] = [&"combat", &"upgrade", &"choice"]

var story: DialogueScript
var chapter: int = 1
## Index in the script, counting all the chapters.
var step: int = 0
var is_finished: bool = false
## The option taken in the final choice; empty until then.
var ending: StringName = &""


func _init(told: DialogueScript = DialogueScript.load_default()) -> void:
	story = told


## The step to play now, as it is in the script; {} once finished. Do not modify it.
func current() -> Dictionary:
	return {} if is_finished else story.steps[step]


## Goes on to the next step. At a choice it does nothing: use choose().
func advance() -> void:
	if is_finished or current()["type"] == &"choice":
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


func is_at_checkpoint() -> bool:
	return not is_finished and _is_checkpoint(step)


## The latest checkpoint, for restore(); {} once finished.
func checkpoint() -> Dictionary:
	if is_finished:
		return {}
	var index: int = step
	while not _is_checkpoint(index):
		index -= 1
	return {"step": story.steps[index]["id"]}


## How many upgrades have been offered before this step.
func upgrades_before() -> int:
	return story.steps.slice(0, step).filter(
			func(past: Dictionary) -> bool: return past["type"] == &"upgrade").size()


## The options of every choice.
func endings() -> Array[StringName]:
	var ids: Array[StringName] = []
	for told: Dictionary in story.steps:
		for option: Dictionary in told.get("options", []) as Array:
			ids.append(option["id"])
	return ids


## Goes to a checkpoint. If it is not valid, goes to the start and returns false.
func restore(data: Dictionary) -> bool:
	chapter = 1
	step = 0
	is_finished = false
	ending = &""
	var id: Variant = data.get("step")
	if data.size() != 1 or not (id is String or id is StringName):
		return false
	for i: int in story.steps.size():
		if story.steps[i]["id"] == id and _is_checkpoint(i):
			step = i
			chapter = story.steps[i]["chapter"]
			return true
	return false


## Skips the steps that belong to the other ending.
func _go_on() -> void:
	step += 1
	while step < story.steps.size() and story.steps[step].get("ending", ending) != ending:
		step += 1
	is_finished = step >= story.steps.size()
	if not is_finished:
		chapter = story.steps[step]["chapter"]


func _is_checkpoint(index: int) -> bool:
	return index == 0 or story.steps[index]["type"] in CHECKPOINT_TYPES \
			or story.steps[index]["chapter"] != story.steps[index - 1]["chapter"]
