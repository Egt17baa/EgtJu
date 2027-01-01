class_name AppExit
extends RefCounted
## Closes the game. Godot 4.8 never ends if quit() is called while low-priority tasks
## wait in the queue of WorkerThreadPool, and the shaders are compiled in them: that is
## what happens in the first minute of the first launch. So the queue goes first.

## On a phone nobody waits longer than this for a game to close, in milliseconds.
const PATIENCE: int = 2000
## On Windows, a graphics driver stuck in a shader must not keep the window open for ever.
const WINDOWS_PATIENCE: int = 15000
## What the audio thread needs to let go of what was playing, in seconds of real time.
## Without it, the engine complains about resources that are still in use.
const SOUND_SECONDS: float = 0.1

static var is_leaving: bool = false


static func quit(tree: SceneTree, code: int = 0) -> void:
	if is_leaving:
		return
	is_leaving = true
	settle(tree)
	# Nothing new to compile.
	tree.root.disable_3d = true
	if not await drain(tree, _patience()):
		# There is nothing left to lose.
		OS.kill(OS.get_process_id())
		return
	await tree.create_timer(SOUND_SECONDS, true, false, true).timeout
	tree.quit(code)


## Everyone saves now, whatever happens later, and the game stands still: a fight that went on would start sounds
## that the engine has no time to let go of.
static func settle(tree: SceneTree) -> void:
	tree.paused = true
	tree.root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


## Without a limit elsewhere: the tools render in software, where compiling is slow.
static func _patience() -> int:
	if OS.has_feature("android"):
		return PATIENCE
	return WINDOWS_PATIENCE if OS.has_feature("windows") else -1


## Waits until every task that is in the queue has at least started. False if it takes
## longer than patience; if that is negative, it waits for as long as needed.
static func drain(tree: SceneTree, patience: int = -1) -> bool:
	var start: int = Time.get_ticks_msec()
	# They start in order, so this one is the last.
	var last: int = WorkerThreadPool.add_task(func() -> void: pass, false, "Exit")
	while not WorkerThreadPool.is_task_completed(last):
		if patience >= 0 and Time.get_ticks_msec() - start > patience:
			return false
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(last)
	return true
