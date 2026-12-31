class_name StorySounds
extends Node
## Follows the story, or the endless mode, and tells the music and the rest what each moment
## asks for. What the story asks for is in Score; the endless mode, in Tension.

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
## Of the endless mode.
var _tension: Tension = Tension.new()
var _now: Tension.Moment = Tension.Moment.new()


func _ready() -> void:
	session.restarted.connect(_refresh.bind(true))
	session.wave_started.connect(_on_wave_started)
	session.enemy_killed.connect(_on_enemy_killed)
	audio.enemies.phase_changed.connect(_on_phase_changed)
	if campaign == null:
		return
	campaign.changed.connect(_refresh)
	campaign.changed.connect(_muffle)
	session.acted.connect(_on_acted)
	(campaign.errands[&"leap"] as Leap).floated.connect(_on_floated)
	campaign.stroll.stepped_on.connect(_on_stepped_on)
	campaign.cutscene.shot_started.connect(_on_shot_started)
	campaign.title.covered.connect(func() -> void: audio.play_flat(&"title", -9.0))
	campaign.upgrade_menu.chosen.connect(func(_id: StringName) -> void: audio.play_flat(&"upgrade", -12.0))
	campaign.choice_menu.chosen.connect(_on_chosen)
	campaign.box.line_shown.connect(_on_line_shown)
	audio.speech.listen(campaign.box)
	audio.speech.listen(campaign.hud.barks, Speech.BARK_DB)
	audio.speech.listen(campaign.upgrade_menu)


func _process(delta: float) -> void:
	if not _motif.is_empty():
		_motif_time -= RealTime.of(delta)
		if _motif_time <= 0.0:
			audio.play_flat(_motif, MOTIF_DB)
			_motif = &""
	if campaign != null:
		_watch_goal()
	if _is_endless() and not session.is_over:
		_follow_the_run(RealTime.of(delta))
	elif _is_endless() and audio.music.mood == Tension.STILL:
		# They fell in the middle of a silence: it ends with them.
		audio.music.change(Tension.CALM)


## What sounds now. is_new: also if it is the same step again, as after losing.
func _refresh(is_new: bool = false) -> void:
	if _is_endless():
		_leave()
		_tension.reset()
		_follow_the_run(0.0)
	elif campaign != null and campaign.is_active():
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
	else:
		_leave()
		audio.music.change(&"menu")


func _is_endless() -> bool:
	return session.is_endless and not session.is_waiting and (campaign == null or not campaign.is_active())


## Tension decides, and the music comes on its beat.
func _follow_the_run(real: float) -> void:
	var waves: WaveDirector = session.director
	if session.is_crossing and waves.cleared != waves.wave and not _tension.mood.is_empty():
		# They are coming along: that nobody is there now means nothing.
		return
	_now.wave = waves.wave
	_now.alive = session.enemies.size()
	_now.health = session.health.current / HealthModel.MAX
	_now.event = waves.event
	_now.is_boss = WaveDirector.is_boss_wave(waves.wave)
	_now.is_break = waves.cleared == waves.wave
	_now.break_left = waves.break_left()
	# The break stands still while they cross, and the silence before it would last as long.
	_now.is_boss_next = WaveDirector.is_boss_wave(waves.wave + 1) and not session.is_crossing
	audio.music.change(_tension.advance(real, _now))


## While its loudspeaker is covered, ECO is heard through it.
func _muffle() -> void:
	audio.speech.muffled.assign([&"eco"] if campaign.is_muffled() else [])


func _on_acted(id: StringName) -> void:
	_muffle()
	if Score.ACT_SOUNDS.has(id):
		var about: Array = Score.ACT_SOUNDS[id]
		audio.play_flat(about[0], about[1], about[2])


func _on_stepped_on(step: StringName, index: int) -> void:
	var about: Array = Score.MARK_SOUNDS.get(StringName("%s/%d" % [step, index]), [])
	if not about.is_empty():
		audio.play_flat(about[0], about[1], about[2])


## With nothing to hold them, there is no music either.
func _on_floated(is_on: bool) -> void:
	audio.music.change(&"hush" if is_on else Score.STEPS.get(_step, &"silence"))


func _leave() -> void:
	_step = &""
	_motif = &""


func _on_shot_started(index: int) -> void:
	var step: Dictionary = campaign.model.current()
	var id: StringName = campaign.cutscene.shot_id(index)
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


## Only the last decision sounds: what is asked before has its silence.
func _on_chosen(_id: StringName) -> void:
	if campaign.choice_menu.is_final:
		audio.play_flat(&"choice", -7.0)


func _on_line_shown(speaker: StringName, text: String) -> void:
	# The first line comes before the director says that the step has changed.
	_refresh()
	if text == SILENT_LINE:
		audio.music.change(&"hush")
	_motif = Score.motif_for(speaker, text)
	_motif_time = MOTIF_SECONDS


func _on_wave_started(wave: int) -> void:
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
