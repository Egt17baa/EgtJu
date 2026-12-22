class_name StorySounds
extends Node
## Follows the story, or the endless mode, and tells the music and the rest what each moment
## asks for. What it asks for is in Score.

const MOTIF_DB: float = -15.0
## Before the first note of the greeting: it answers the words.
const MOTIF_SECONDS: float = 0.55
const SILENT_LINE: String = "..."

var session: GameSession
var campaign: CampaignDirector
var audio: AudioDirector

## The step that is sounding.
var _step: StringName = &""
var _shot: StringName = &""
var _wave: int = 1
var _goal: StringName = &""
var _motif: StringName = &""
var _motif_time: float = 0.0


func _ready() -> void:
	session.restarted.connect(_refresh.bind(true))
	session.wave_started.connect(_on_wave_started)
	session.enemy_killed.connect(_on_enemy_killed)
	audio.enemies.phase_changed.connect(_on_phase_changed)
	if campaign == null:
		return
	campaign.changed.connect(_refresh)
	campaign.cutscene.shot_started.connect(_on_shot_started)
	campaign.title.covered.connect(func() -> void: audio.play_flat(&"title", -9.0))
	campaign.upgrade_menu.chosen.connect(func(_id: StringName) -> void: audio.play_flat(&"upgrade", -12.0))
	campaign.choice_menu.chosen.connect(func(_id: StringName) -> void: audio.play_flat(&"choice", -7.0))
	campaign.box.line_shown.connect(_on_line_shown)
	audio.speech.listen(campaign.box)
	audio.speech.listen(campaign.hud.barks, Speech.BARK_DB)


func _process(delta: float) -> void:
	if not _motif.is_empty():
		_motif_time -= delta / Engine.time_scale
		if _motif_time <= 0.0:
			audio.play_flat(_motif, MOTIF_DB)
			_motif = &""
	if campaign != null:
		_watch_goal()


## What sounds now. is_new: also if it is the same step again, as after losing.
func _refresh(is_new: bool = false) -> void:
	if campaign != null and campaign.is_active():
		if campaign.title.is_blocking():
			_leave()
			audio.music.change(&"title")
			return
		var step: StringName = campaign.model.current()["id"]
		if step != _step or is_new:
			_step = step
			_motif = &""
			_shot = &""
			_wave = 1
			audio.music.change(Score.STEPS.get(step, audio.music.mood))
	elif session.is_waiting or not session.is_endless:
		_leave()
		audio.music.change(&"menu")
	else:
		_leave()
		audio.music.change(Score.endless(session.director.wave))


func _leave() -> void:
	_step = &""
	_motif = &""


func _on_shot_started(index: int) -> void:
	var step: Dictionary = campaign.model.current()
	# The same ones that the director plays: some belong to only one of the endings.
	var shots: Array = (step["shots"] as Array).filter(func(shot: Dictionary) -> bool:
		return shot.get("ending", campaign.model.ending) == campaign.model.ending)
	var id: StringName = shots[index]["id"]
	var place: StringName = StringName("%s/%s" % [step["id"], id])
	if place == _shot:
		return
	_shot = place
	# The first shot starts before the director says that the step has changed.
	_refresh()
	_shot = place
	if Score.SHOTS.has(place):
		audio.music.change(Score.SHOTS[place])
	if Score.CORE.has(place):
		audio.core_life = Score.CORE[place]
	if Score.SHOT_SOUNDS.has(place):
		var about: Array = Score.SHOT_SOUNDS[place]
		audio.play_flat(about[0], about[1], about[2])


func _on_line_shown(speaker: StringName, text: String) -> void:
	# The first line comes before the director says that the step has changed.
	_refresh()
	if text == SILENT_LINE:
		audio.music.change(&"hush")
	_motif = Score.motif_for(speaker, text)
	_motif_time = MOTIF_SECONDS


func _on_wave_started(wave: int) -> void:
	audio.music.change(Score.endless(wave))
	if wave > 1:
		audio.play_flat(&"cleared", -16.0, 0.75)


## Its last_of_wave is all that a combat of the story tells about its waves.
func _on_enemy_killed(_at: Vector3, _gained: int, last_of_wave: bool) -> void:
	if not last_of_wave or _step.is_empty():
		return
	var step: Dictionary = campaign.model.current()
	if _wave < (step["waves"] as Array).size():
		_wave += 1
		audio.music.change(_later(_wave))
	else:
		audio.music.change(Score.CLEARED.get(_step, audio.music.mood))
		if not Score.CLEARED.get(_step, &"") == &"hush":
			audio.play_flat(&"cleared", -14.0)


func _on_phase_changed(phase: int) -> void:
	if not _step.is_empty():
		audio.music.change(_later(phase))


## From the second wave or phase on.
func _later(number: int) -> StringName:
	var moods: Array = Score.WAVES.get(_step, [])
	return moods[number - 2] if number - 2 < moods.size() else audio.music.mood


## The training does not say when a goal has been reached.
func _watch_goal() -> void:
	var goal: StringName = campaign.tutorial.goal()
	if goal.is_empty() and not _goal.is_empty() and campaign.tutorial.is_active():
		audio.play_flat(&"goal", -14.0)
	_goal = goal
