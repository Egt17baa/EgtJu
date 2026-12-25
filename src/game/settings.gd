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

var _unsaved_time: float = -1.0
var _in_background: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	load_file()
	# Many sounds at once add up to more than the output can take.
	var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING_DB
	AudioServer.add_bus_effect(0, limiter)
	get_tree().process_frame.connect(_let_audio_finish)
	_apply_engine()


func _process(delta: float) -> void:
	_unsaved_time -= RealTime.of(delta)
	if _unsaved_time <= 0.0:
		save_file()


func _notification(what: int) -> void:
	# Android may close the app without another word.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE] \
			and is_processing():
		save_file()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_in_background = true
		_apply_volume()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_in_background = false
		_apply_volume()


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
	var root: Window = get_tree().root
	_scale_view()
	root.msaa_3d = MULTISAMPLING[data.quality]
	root.screen_space_aa = SCREEN_SPACE_AA[data.quality]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[data.quality], true)
	_show_wear(WEAR_DEPTHS[data.quality])
	_apply_volume()


func _scale_view() -> void:
	get_tree().root.scaling_3d_scale = RENDER_SCALES[data.quality] * view_share


## Alone, so that the tests can see it: without a screen the engine keeps none of it.
func _show_wear(depth: float) -> void:
	RenderingServer.global_shader_parameter_set(&"wear_near", depth)


## Silent in the background, even where the game does not pause.
func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(data.volume, 0.0001)))
	AudioServer.set_bus_mute(0, data.volume <= 0.0 or _in_background)
