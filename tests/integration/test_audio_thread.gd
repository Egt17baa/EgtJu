extends TestCase
## Godot 4.8 frees the volumes that the audio thread may be reading: see Settings.

const MIX_MSEC: int = 200
## Of the real time, and a busy machine may leave this thread aside for a good while.
const LONG_MIX_MSEC: int = 1500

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


## With a screen, the wait is left for the end of the frame: by then the mix is nearly always over.
func test_a_frame_that_is_drawn_goes_on_during_a_mix() -> void:
	var guard: AudioGuard = AudioGuard.new()
	for i: int in 3:
		var has_started: Semaphore = Semaphore.new()
		var thread: Thread = Thread.new()
		_is_mixing = true
		thread.start(_mix.bind(has_started, LONG_MIX_MSEC))
		has_started.wait()
		var from: int = Time.get_ticks_msec()
		guard.begin(true)
		check(_is_mixing and Time.get_ticks_msec() - from < LONG_MIX_MSEC / 2, "it goes on: %d ms" % (Time.get_ticks_msec() - from))
		if i == 1:
			# Nothing was drawn after all: the next frame does not get ahead of the mix.
			guard.begin(true)
		else:
			guard.finish()
		check(not _is_mixing, "but it does not end before the mix")
		thread.wait_to_finish()
		# Or the one that it asked for last could meet the next mix, and the next frame would wait for it.
		guard.finish()
	guard.finish()
	guard.stop()
	guard.stop()
	check(true, "nor does it get stuck")


## Has the lock for as long as a very slow mix.
func _mix(has_started: Semaphore, msec: int = MIX_MSEC) -> void:
	AudioServer.lock()
	has_started.post()
	OS.delay_msec(msec)
	_is_mixing = false
	AudioServer.unlock()
