extends Node
## The settings, for everyone (autoload "Settings"): loads them, saves them and
## applies what belongs to the engine. Whoever changes data calls apply(); the rest
## listen to changed.

signal changed

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
## Dragging a slider changes them many times: they are saved once it settles.
const SAVE_SECONDS: float = 0.5
## By quality, from low to high.
const RENDER_SCALES: Array[float] = [0.7, 0.85, 1.0]
## How near the wear of what moves is seen, in metres: see wear.gdshaderinc.
const WEAR_DEPTHS: Array[float] = [0.0, 7.0, 14.0]
const SHADOW_SIZES: Array[int] = [1024, 2048, 4096]
## Not in medium, the one for phones: along with the effects that read the screen, it
## is the worst case for their GPUs. FXAA smooths the edges there.
const MULTISAMPLING: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X]
const SCREEN_SPACE_AA: Array[Viewport.ScreenSpaceAA] = [Viewport.SCREEN_SPACE_AA_DISABLED,
		Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_DISABLED]
## What follows is what a computer does in another way. Its renderer draws in more passes than the one of a phone, and
## many have no graphics of their own: medium and low leave out what is not seen while playing. High is as it always was.
const PC_RENDER_SCALES: Array[float] = [0.65, 0.72, 1.0]
## The edge of a shadow is read once, as on a phone, or four times. With SOFT_VERY_LOW it is all grain.
const PC_SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW]
## Of what is seen edgeways, like the floor.
const PC_ANISOTROPY: Array[Viewport.AnisotropicFiltering] = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_2X,
		Viewport.ANISOTROPY_4X]
const FULL_MODES: Array[Window.Mode] = [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
## Loudest that everything together can be.
const CEILING_DB: float = -0.5

var data: SettingsData = SettingsData.new()
var path: String = PATH
## Of the size in which the game is drawn, before it is made as large as the screen: less where there is little to
## see but the picture stays there for long, as behind the menu.
var view_share: float = 1.0:
	set(value):
		view_share = value
		_scale_view()

## What follows is only for a computer, but for the limit of frames, which is also for a phone.
var is_pc: bool = not OS.has_feature("mobile")
## Someone is playing, and not a bot nor a tool, which must go as fast as they can. Main says it.
var is_paced: bool = false:
	set(value):
		if value != is_paced:
			is_paced = value
			_pace()
			_fill_screen()
## Almost nothing moves: a menu, or the pause.
var is_still: bool = false:
	set(value):
		if value != is_still:
			is_still = value
			_pace()

var _unsaved_time: float = -1.0
var _in_background: bool = false
var _resolution: AutoResolution = AutoResolution.new()
## Only on a phone.
var phone: PhoneScreen = PhoneScreen.new()
## When the last frame began, in microseconds. Negative if it does not count.
var _last_frame: int = -1
## The frames a second that the automatic resolution wants.
var _goal: float = FramePace.DEFAULT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	load_file()
	# Many sounds at once add up to more than the output can take. One is enough, whoever put it there.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		limiter.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(0, limiter)
	get_tree().process_frame.connect(_let_audio_finish)
	if is_pc:
		# The engine has a shortcut of its own, which nobody would remember the next time: see _input().
		get_tree().root.fullscreen_shortcut_enabled = false
	_apply_engine()


func _process(delta: float) -> void:
	_unsaved_time -= RealTime.of(delta)
	if _unsaved_time <= 0.0:
		save_file()


func _follow_phone() -> void:
	if phone.add(RealTime.of(get_process_delta_time())):
		Engine.max_fps = phone.limit


## F11, or Alt and Enter.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if is_pc and is_paced and key != null and key.pressed and not key.echo \
			and (key.keycode == KEY_F11 or key.is_action(&"ui_toggle_fullscreen", true)):
		get_viewport().set_input_as_handled()
		data.full_screen = not data.full_screen
		apply()


func _notification(what: int) -> void:
	# Android may close the app without another word.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE] \
			and is_processing():
		save_file()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_in_background = true
		_apply_volume()
		_pace()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_in_background = false
		_apply_volume()
		if what == NOTIFICATION_APPLICATION_RESUMED:
			phone.wake()
		_pace()


## Makes the current values effective, and saves them soon.
func apply() -> void:
	_apply_engine()
	changed.emit()
	_unsaved_time = SAVE_SECONDS
	set_process(true)


## A missing or broken file counts as empty.
func load_file() -> void:
	var file: ConfigFile = SafeFile.read_config(path)
	var saved: Dictionary = {}
	if file.has_section(SECTION):
		for key: String in file.get_section_keys(SECTION):
			saved[key] = file.get_value(SECTION, key)
	data = SettingsData.from_dict(saved)


func save_file() -> void:
	set_process(false)
	var file: ConfigFile = ConfigFile.new()
	var values: Dictionary = data.to_dict()
	for key: String in values:
		file.set_value(SECTION, key, values[key])
	var error: Error = SafeFile.save(path, file.encode_to_text())
	if error != OK:
		push_warning("Could not save the settings: %s" % error_string(error))


## Godot 4.8 frees the old volumes of a sound two frames after they change, even if the
## audio thread is still reading them, and then it crashes. The lock is held for the whole
## mix, so having it once per frame means that nobody reads what is about to be freed.
func _let_audio_finish() -> void:
	AudioServer.lock()
	AudioServer.unlock()


func _apply_engine() -> void:
	Texts.speak(data.language)
	var root: Window = get_tree().root
	var largest: float = (PC_RENDER_SCALES if is_pc else RENDER_SCALES)[data.quality]
	if _resolution.most != largest or not data.auto_resolution:
		_resolution.start(largest)
	_scale_view()
	_pace()
	_fill_screen()
	root.msaa_3d = MULTISAMPLING[data.quality]
	root.screen_space_aa = SCREEN_SPACE_AA[data.quality]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[data.quality], true)
	_show_wear(WEAR_DEPTHS[data.quality])
	if is_pc:
		root.anisotropic_filtering_level = PC_ANISOTROPY[data.quality]
		_smooth(PC_SHADOW_FILTERS[data.quality], data.quality == SettingsData.Quality.HIGH)
	_apply_volume()


func _scale_view() -> void:
	get_tree().root.scaling_3d_scale = _resolution.scale * view_share


## How many frames a second, and if somebody has to look at how long they take.
func _pace() -> void:
	if not is_inside_tree():
		return
	if not is_pc:
		_pace_phone()
		return
	var measures: bool = is_paced and data.auto_resolution and not _in_background and not is_still
	if measures != get_tree().process_frame.is_connected(_measure_frame):
		if measures:
			get_tree().process_frame.connect(_measure_frame)
		else:
			get_tree().process_frame.disconnect(_measure_frame)
	_last_frame = -1
	_resolution.forget()
	if not is_paced:
		Engine.max_fps = 0
		return
	var refresh: float = DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	var wanted: int = data.frame_limit
	if _in_background:
		wanted = FramePace.AWAY
	elif is_still:
		wanted = FramePace.STILL
	Engine.max_fps = FramePace.limit(wanted, refresh)
	_goal = FramePace.goal(data.frame_limit, refresh)


## No more than 60 where almost nothing moves. The resolution stays as it is.
func _pace_phone() -> void:
	if is_paced != get_tree().process_frame.is_connected(_follow_phone):
		if is_paced:
			get_tree().process_frame.connect(_follow_phone)
		else:
			get_tree().process_frame.disconnect(_follow_phone)
	if not is_paced:
		Engine.max_fps = 0
		return
	var wanted: int = data.frame_limit if data.frame_limit in FramePace.PHONE_LIMITS else FramePace.DEFAULT
	phone.want(mini(wanted, FramePace.DEFAULT) if is_still else wanted)
	Engine.max_fps = phone.limit


## Without borders, at the size of the screen. A window that the player made larger or smaller stays as it is.
func _fill_screen() -> void:
	if not is_pc or not is_paced or not is_inside_tree():
		return
	var mode: Window.Mode = _mode()
	if mode != Window.MODE_MINIMIZED and (mode in FULL_MODES) != data.full_screen:
		_set_mode(Window.MODE_FULLSCREEN if data.full_screen else Window.MODE_WINDOWED)


func _mode() -> Window.Mode:
	return get_window().mode


## Alone, as the one before, so that the tests can see it: without a screen there is no window.
func _set_mode(mode: Window.Mode) -> void:
	get_window().mode = mode


func _measure_frame() -> void:
	var now: int = Time.get_ticks_usec()
	if _last_frame >= 0 and _resolution.add((now - _last_frame) / 1e6, 1.0 / _goal):
		_scale_view()
	_last_frame = now


## Alone, as the next one, so that the tests can see it: without a screen the engine keeps none of it.
func _smooth(shadows: RenderingServer.ShadowQuality, glow: bool) -> void:
	RenderingServer.directional_soft_shadow_filter_set_quality(shadows)
	RenderingServer.environment_glow_set_use_bicubic_upscale(glow)


func _show_wear(depth: float) -> void:
	RenderingServer.global_shader_parameter_set(&"wear_near", depth)


## Silent in the background, even where the game does not pause.
func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(data.volume, 0.0001)))
	AudioServer.set_bus_mute(0, data.volume <= 0.0 or _in_background)
