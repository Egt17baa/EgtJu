extends Node3D
## Entry point of the game: puts the pieces together, feeds the player and starts.
## It keeps processing during a pause; everything under World stops.

const BOT_ARG: String = "--bot"
## Development aid: uses the touch controls on a computer.
const TOUCH_ARG: String = "--touch"
const SHOT_ARG: String = "--shot="
const SHOT_AFTER_ARG: String = "--shot-after="
const SHOT_DEFAULT_DELAY: float = 3.0

var _input_source: InputSource

@onready var _world: Node3D = $World
@onready var _player: Player = $World/Player
@onready var _vortex: Vortex = $World/Vortex
@onready var _session: GameSession = $World/GameSession
@onready var _ui: CanvasLayer = $UI
@onready var _hud: Hud = $UI/Hud
@onready var _pause_menu: PauseMenu = $UI/PauseMenu
@onready var _game_over: GameOver = $UI/GameOver


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_input_source = _create_input_source(args)
	_world.add_child(_input_source)
	_add_spectacle()
	Settings.changed.connect(_on_settings_changed)
	_input_source.sensitivity = Settings.data.sensitivity
	_session.game_over.connect(_on_game_over)
	_session.restarted.connect(_on_restarted)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_on_close_requested)
	_session.is_waiting = true
	_session.restart()
	_handle_shot_args(args)


func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		_player.intent = PlayerIntent.new() if _session.is_over or _session.is_waiting else _input_source.poll(delta)


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_session.set_paused(true)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_go_back()
		get_viewport().set_input_as_handled()


## The back button of Android, which never quits, Esc or Start: pauses, or leaves
## the menu that is open.
func _go_back() -> void:
	if get_tree().paused:
		_pause_menu.go_back()
	elif _session.is_over:
		_game_over.go_back()
	else:
		_session.set_paused(true)


## They only listen, but not all is for show: the slow motion of Vfx, through
## Engine.time_scale, slows the rules down too.
func _add_spectacle() -> void:
	var vfx: VfxDirector = VfxDirector.new()
	vfx.name = "Vfx"
	vfx.session = _session
	vfx.player = _player
	vfx.vortex = _vortex
	vfx.rig = $World/CameraRig
	vfx.arena = $World/Arena
	vfx.uncovered.connect(_on_uncovered)
	_world.add_child(vfx)
	var audio: AudioDirector = AudioDirector.new()
	audio.name = "Audio"
	audio.session = _session
	audio.player = _player
	audio.vortex = _vortex
	_world.add_child(audio)


func _on_close_requested() -> void:
	AppExit.quit(get_tree())


## What was pressed or moved over the loading screen is not for the game.
func _on_uncovered() -> void:
	_input_source.reset()
	_session.begin()


func _on_settings_changed() -> void:
	_input_source.sensitivity = Settings.data.sensitivity
	($World/DebrisSpawner as DebrisSpawner).max_count = Settings.debris_cap()


## The world goes on behind the final screen, so the pause does not free the mouse.
func _on_game_over(_score: int, _best: int) -> void:
	if _input_source is DesktopInput:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_restarted() -> void:
	# The click or key that restarted is not for the game.
	_input_source.reset()
	if _input_source is DesktopInput:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _create_input_source(args: PackedStringArray) -> InputSource:
	if args.has(BOT_ARG):
		var bot: BotInput = BotInput.new()
		bot.player = _player
		bot.vortex = _vortex
		return bot
	if OS.has_feature("mobile") or args.has(TOUCH_ARG):
		var touch: TouchInput = TouchInput.new()
		var controls: TouchControls = TouchControls.new()
		controls.input = touch
		_ui.add_child(controls)
		_ui.move_child(controls, 0)
		_hud.use_touch(touch)
		return touch
	return DesktopInput.new()


## Development aid for tools/shot.sh: saves a screenshot and quits.
func _handle_shot_args(args: PackedStringArray) -> void:
	var path: String = ""
	var delay: float = SHOT_DEFAULT_DELAY
	for arg: String in args:
		if arg.begins_with(SHOT_ARG):
			path = arg.trim_prefix(SHOT_ARG)
		elif arg.begins_with(SHOT_AFTER_ARG):
			delay = arg.trim_prefix(SHOT_AFTER_ARG).to_float()
	if path.is_empty():
		return
	# Real time: slow motion or a pause must not delay the screenshot.
	await get_tree().create_timer(delay, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Could not save the screenshot to %s: %s" % [path, error_string(error)])
	AppExit.quit(get_tree(), 0 if error == OK else 1)
