class_name SoundBank
extends RefCounted
## Every short sound, by its name: the ones of the demo and the ones that Synth makes,
## which are rendered in another thread during the first moments. They are kept for as
## long as the app runs, so that nothing is loaded in the middle of a fight.

const SAMPLES: Dictionary[StringName, AudioStreamWAV] = {
	&"door": preload("res://assets/godot_tps_demo/audio/door.wav"),
	&"robot_shot": preload("res://assets/godot_tps_demo/audio/robot_shot.wav"),
	&"robot_hit": preload("res://assets/godot_tps_demo/audio/robot_hit.wav"),
	&"robot_charge": preload("res://assets/godot_tps_demo/audio/robot_charge.wav"),
	&"robot_step": preload("res://assets/godot_tps_demo/audio/robot_step.wav"),
	&"robot_blast": preload("res://assets/godot_tps_demo/audio/robot_blast.wav"),
	&"step": preload("res://assets/godot_tps_demo/audio/step.wav"),
	&"land": preload("res://assets/godot_tps_demo/audio/land.wav"),
	&"shot_end": preload("res://assets/godot_tps_demo/audio/shot_end.wav"),
}

static var _made: Dictionary[StringName, AudioStreamWAV] = {}
static var _task: int = -1
static var _is_quitting: bool = false


## Null while it is still being made.
static func sound(kind: StringName) -> AudioStreamWAV:
	return SAMPLES.get(kind, _made.get(kind))


static func is_complete() -> bool:
	return _made.size() == Synth.SECONDS.size()


static func start() -> void:
	_is_quitting = false
	if _task == -1 and not is_complete():
		_task = WorkerThreadPool.add_task(_render_all, false, "Synth")


## Call it now and then: a task that nobody waits for is never freed.
static func check() -> void:
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		finish()


## The engine must not close with the thread at work.
static func finish() -> void:
	if _task != -1:
		_is_quitting = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## In the other thread. The bank belongs to the main one, which gets each sound as
## soon as it is ready.
static func _render_all() -> void:
	for kind: StringName in Synth.SECONDS:
		if _is_quitting:
			return
		_store.call_deferred(kind, Synth.render(kind))


static func _store(kind: StringName, wav: AudioStreamWAV) -> void:
	_made[kind] = wav
