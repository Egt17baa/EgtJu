class_name AudioGuard
extends RefCounted
## Godot 4.8 frees the old volumes of a sound at the end of the frame that follows the one in which they change, even if
## the audio thread is still reading them, and then it crashes. The lock is held for the whole mix, so having it once in
## between means that nobody reads what is about to be freed.
##
## A mix can take several milliseconds, and a phone makes 43 in a second: whoever waits for one loses a frame. So
## another thread waits for it, while this one goes on with the frame.

var _thread: Thread
var _asked: Semaphore = Semaphore.new()
var _done: Semaphore = Semaphore.new()
var _is_waiting: bool = false
var _is_leaving: bool = false


## A frame begins. draws: finish() will be called when it has been drawn. Otherwise it waits here.
func begin(draws: bool) -> void:
	finish()
	if not draws:
		_wait()
		return
	if _thread == null:
		_thread = Thread.new()
		_thread.start(_run)
	_is_waiting = true
	_asked.post()


## It has been drawn. There is nothing to wait for, unless one mix has lasted for the whole frame.
func finish() -> void:
	if _is_waiting:
		_done.wait()
		_is_waiting = false


func stop() -> void:
	finish()
	if _thread != null:
		_is_leaving = true
		_asked.post()
		_thread.wait_to_finish()
		_thread = null
		_is_leaving = false


func _run() -> void:
	while true:
		_asked.wait()
		if _is_leaving:
			return
		_wait()
		_done.post()


static func _wait() -> void:
	AudioServer.lock()
	AudioServer.unlock()
