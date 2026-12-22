extends TestCase
## Godot 4.8 frees the volumes that the audio thread may be reading: see Settings.

const MIX_MSEC: int = 200

var _is_mixing: bool = false


func test_no_frame_goes_by_during_a_mix() -> void:
	var has_started: Semaphore = Semaphore.new()
	var thread: Thread = Thread.new()
	_is_mixing = true
	thread.start(_mix.bind(has_started))
	has_started.wait()
	# Two frames are what it takes to free them.
	await tree.process_frame
	await tree.process_frame
	check(not _is_mixing, "the frame waits for the audio thread")
	thread.wait_to_finish()


## Has the lock for as long as a very slow mix.
func _mix(has_started: Semaphore) -> void:
	AudioServer.lock()
	has_started.post()
	OS.delay_msec(MIX_MSEC)
	_is_mixing = false
	AudioServer.unlock()
