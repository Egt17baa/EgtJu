class_name Meter
extends Control
## How the game runs, in a small line of a lower corner: the one without buttons, away from the health. While it is
## there, it also writes it down: see Measures. It goes under the menus, and costs next to nothing.

const REFRESH_SECONDS: float = 0.5
const FONT_SIZE: int = 18
const SIDE: float = 26.0
const BOTTOM: float = 6.0

var session: GameSession
## Whether there are buttons on the screen.
var has_touch: bool = false
## "menu", "endless" or "story".
var tell_mode: Callable
var measures: Measures = Measures.new()

var _area: SafeArea = SafeArea.new()
var _label: Label = NeonTheme.label("", FONT_SIZE)
## When the last frame began, in microseconds. Negative if it does not count.
var _last_frame: int = -1
var _since_refresh: float = 0.0
var _since_line: float = 0.0
## What the graphics said of each frame since the last refresh, and of how many.
var _gpu_time: float = 0.0
var _gpu_frames: int = 0
## Where what is being measured happens: nothing is mixed with what comes next.
var _scene: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_area)
	_area.add_child(_label)
	Settings.changed.connect(_follow_settings)
	hide()
	set_process(false)
	_follow_settings()


func _notification(what: int) -> void:
	# The engine stops, or goes slowly on purpose.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and visible:
		set_process(false)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and visible:
		_begin()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _last_frame >= 0:
		add((now - _last_frame) / 1e6)
	_last_frame = now


## One more frame, in real seconds.
func add(seconds: float) -> void:
	measures.add(seconds)
	_gpu_time += _gpu()
	_gpu_frames += 1
	_since_refresh += seconds
	_since_line += seconds
	if _since_refresh < REFRESH_SECONDS:
		return
	var scene: Array = [_mode(), _place(), Settings.data.quality]
	if scene != _scene:
		_scene = scene
		measures.forget()
		_since_line = 0.0
	else:
		_show_values()
		if _since_line >= Measures.LINE_SECONDS:
			_write()
			_since_line = fmod(_since_line, Measures.LINE_SECONDS)
	_since_refresh = 0.0
	_gpu_time = 0.0
	_gpu_frames = 0


func text() -> String:
	return _label.text


## Two of these are not what they seem. The engine only tells the longest tick of the last second. And what the graphics
## tell goes from when they begin a frame until they end it, waiting included, with the next one already begun: in a phone
## it can be longer than a frame lasts, so it is no cost.
func _show_values() -> void:
	var fps: float = measures.fps(REFRESH_SECONDS)
	var line: String = Texts.of("meter.line", {"fps": roundi(fps), "low": roundi(measures.low(Measures.KEPT_SECONDS)),
			"ms": Measures.number(1000.0 / fps if fps > 0.0 else 0.0),
			"physics": Measures.number(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)})
	# Not every device tells it.
	var gpu: float = _gpu_time / _gpu_frames
	_label.text = line + Texts.of("meter.gpu", {"ms": Measures.number(gpu)}) if gpu > 0.0 else line


func _write() -> void:
	var fps: float = measures.fps(Measures.LINE_SECONDS)
	var mode: String = _mode()
	var error: Error = measures.write({
		"seconds": Time.get_ticks_usec() / 1e6,
		"mode": mode,
		"place": _place(),
		"wave": session.director.wave if session.is_endless and mode != "menu" else 0,
		"quality": Settings.data.quality,
		"fps_limit": Settings.wanted_frames(),
		"render_scale": get_tree().root.scaling_3d_scale,
		"fps": fps,
		"low": measures.low(Measures.LINE_SECONDS),
		"ms": 1000.0 / fps if fps > 0.0 else 0.0,
		"enemies": session.enemies.size(),
		"debris": Debris.active.size(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"version": ProjectSettings.get_setting("application/config/version"),
		"renderer": "%s %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()],
		"graphics": RenderingServer.get_video_adapter_name(),
	})
	if error != OK:
		push_warning("Could not write the measures: %s" % error_string(error))


func _mode() -> String:
	return "pause" if get_tree().paused else tell_mode.call()


## As in Place.create().
func _place() -> String:
	return (session.arena.get_script() as Script).resource_path.get_file().get_basename()


func _follow_settings() -> void:
	var data: SettingsData = Settings.data
	var is_right: bool = data.hands == SettingsData.Hands.LEFT or has_touch and data.swap_sides and not data.is_one_handed()
	_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if is_right else Control.PRESET_BOTTOM_LEFT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if is_right else Control.GROW_DIRECTION_END
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.offset_left = -SIDE if is_right else SIDE
	_label.offset_right = _label.offset_left
	_label.offset_top = -BOTTOM
	_label.offset_bottom = -BOTTOM
	if visible != data.meter:
		visible = data.meter
		_watch_gpu(visible)
		if visible:
			_begin()
		else:
			set_process(false)


func _begin() -> void:
	set_process(true)
	_last_frame = -1
	_scene = []
	_since_refresh = 0.0
	_label.text = ""


## Alone, as the next ones, for the tests.
func _watch_gpu(is_on: bool) -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), is_on)


func _gpu() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
