extends Node3D
## Entry point of the game: puts the pieces together, shows the menu, starts what is
## asked for and feeds the player.
## It keeps processing during a pause; everything under World stops.

enum Mode { MENU, ENDLESS, CAMPAIGN }

const BOT_ARG: String = "--bot"
## With --bot: it goes on with the saved story, if there is one, instead of the endless mode.
const STORY_ARG: String = "--story"
## Development aid: the endless mode happens only there, by its id in EndlessDirector.PLACES.
const PLACE_ARG: String = "--place="
## Development aid: uses the touch controls on a computer.
const TOUCH_ARG: String = "--touch"
const SHOT_ARG: String = "--shot="
const SHOT_AFTER_ARG: String = "--shot-after="
const SHOT_DEFAULT_DELAY: float = 3.0
## Where the endless mode happens, and what is seen behind the menu.
const HOME_LEVEL: StringName = &"reactor"

## Set it before the scene enters the tree.
var campaign_path: String = CampaignData.PATH
var station_path: String = StationData.PATH
var companion_path: String = CompanionMemory.PATH
var uses_touch: bool = OS.has_feature("mobile") or OS.get_cmdline_user_args().has(TOUCH_ARG)
var bot_plays_story: bool = OS.get_cmdline_user_args().has(STORY_ARG)
var bot_place: StringName = _place_of(OS.get_cmdline_user_args())
var mode: Mode = Mode.MENU
var campaign: CampaignDirector = CampaignDirector.new()
var endless: EndlessDirector = EndlessDirector.new()
## Nexo, in both modes and with one memory.
var companion: Companion = Companion.new()
var menu: MainMenu = MainMenu.new()
var stage: MenuStage = MenuStage.new()
var meter: Meter = Meter.new()
var breaks: BreakKeeper = BreakKeeper.new()
var gravity: GravityKeeper = GravityKeeper.new()
var senses: PlaceSenses = PlaceSenses.new()
## The loading screen is gone.
var is_loaded: bool = false

var _input_source: InputSource
## The one of the input source, whichever it is.
var _assist: Assist = Assist.new()
var _touch_controls: TouchControls
var _is_playing: bool = false
## The settings that change what a finger or a key does, as they were applied.
var _controls: Array = []
var _language: String = Texts.language()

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
	_assist.player = _player
	_assist.vortex = _vortex
	_assist.session = _session
	if not _input_source is BotInput:
		_input_source.assist = _assist
	ControlsMenu.has_touch = _touch_controls != null
	_add_campaign()
	_add_endless()
	gravity.session = _session
	gravity.campaign = campaign
	gravity.endless = endless
	_world.add_child(gravity)
	senses.session = _session
	_world.add_child(senses)
	_add_companion()
	_add_meter()
	_add_breaks()
	_ui.add_child(menu)
	stage.name = "Stage"
	stage.player = _player
	stage.vortex = _vortex
	stage.spawner = $World/DebrisSpawner
	_world.add_child(stage)
	_add_spectacle()
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	Settings.slowed_down.connect(_hud.note.bind("screen.slowed"))
	_session.game_over.connect(_on_game_over)
	_session.restarted.connect(_refresh)
	_session.pause_changed.connect(_on_pause_changed)
	campaign.changed.connect(_refresh)
	endless.changed.connect(_refresh)
	campaign.finished.connect(go_to_menu)
	menu.continue_pressed.connect(continue_campaign)
	menu.new_pressed.connect(start_campaign)
	menu.endless_pressed.connect(start_endless)
	_pause_menu.retry_pressed.connect(retry)
	_pause_menu.menu_pressed.connect(go_to_menu)
	_pause_menu.skip_pressed.connect(_skip_tutorial)
	_game_over.retry_pressed.connect(retry)
	_game_over.easier_pressed.connect(_retry_easier)
	_game_over.menu_pressed.connect(go_to_menu)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_on_close_requested)
	_prepare_menu()
	# Seen as the loading screen fades, but it takes nothing yet.
	menu.show()
	for button: NeonButton in menu.buttons:
		button.disabled = true
	_handle_shot_args(args)
	# Not for a bot, a tool nor a test: they go as fast as they can, in their window.
	Settings.is_paced = not _input_source is BotInput and _shot_path(args).is_empty() and DisplayServer.get_name() != "headless"


func _exit_tree() -> void:
	Settings.is_paced = false
	Settings.is_still = false
	Settings.view_share = 1.0


func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		_assist.keeps_glove_closed = campaign.tutorial.keeps_glove_closed()
		_player.intent = _input_source.poll(delta) if _is_playing else PlayerIntent.new()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _input(event: InputEvent) -> void:
	if LastInput.note(event):
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.grab_focus(LastInput.hides_focus())
	if event.is_action_pressed(&"pause"):
		_go_back()
		get_viewport().set_input_as_handled()


func start_campaign() -> void:
	_start(Mode.CAMPAIGN)
	endless.leave()
	campaign.start_new()


func continue_campaign() -> void:
	_start(Mode.CAMPAIGN)
	endless.leave()
	campaign.resume()


func start_endless() -> void:
	_start(Mode.ENDLESS)
	campaign.leave()
	_session.is_endless = true
	_session.is_harmless = false
	_session.equip(UpgradeModel.new())
	endless.begin()


## Another go, after losing or from the pause.
func retry() -> void:
	if mode == Mode.CAMPAIGN:
		campaign.retry()
	else:
		endless.begin()


func _retry_easier() -> void:
	Settings.data.difficulty -= 1
	Settings.apply()
	retry()


func go_to_menu() -> void:
	_prepare_menu()
	menu.open()


## Everything calm behind the menu, whatever was going on.
func _prepare_menu() -> void:
	mode = Mode.MENU
	campaign.leave()
	endless.leave()
	_session.is_waiting = true
	_session.is_endless = true
	_session.equip(UpgradeModel.new())
	_session.go_to(HOME_LEVEL)
	_session.restart()
	stage.enter()
	campaign.show_backdrop()
	_describe()


func _start(next: Mode) -> void:
	mode = next
	_session.is_waiting = false
	stage.leave()
	menu.close()


## The back button of Android, which never quits, Esc or Start: pauses, or leaves
## the menu that is open.
func _go_back() -> void:
	if mode == Mode.MENU:
		menu.go_back()
	elif _session.is_paused:
		_pause_menu.go_back()
	elif _session.is_over:
		_game_over.go_back()
	elif campaign.is_in_credits():
		campaign.credits.go_back()
	elif campaign.choice_menu.is_confirming():
		campaign.choice_menu.go_back()
	else:
		_pause()


## There is nothing to stop in the menu nor in the credits.
func _pause() -> void:
	if mode == Mode.MENU or campaign.is_in_credits() or _session.is_paused:
		return
	_describe()
	if mode != Mode.MENU:
		_prepare_way_back()
	_session.set_paused(true)


## What the menu of now says about the game.
func _describe() -> void:
	match mode:
		Mode.MENU:
			menu.describe(campaign.progress_text(), campaign.data.is_endless_unlocked,
					_session.record_of(Settings.data.difficulty))
		Mode.ENDLESS:
			_pause_menu.describe("pause.title", true, false, endless.upgrades)
		Mode.CAMPAIGN:
			_pause_menu.describe(campaign.place_text(), campaign.can_retry(), campaign.tutorial.is_active(),
					campaign.upgrades)


func _on_game_over(_score: int, _best: int) -> void:
	_prepare_way_back()
	if mode == Mode.CAMPAIGN and campaign.is_stuck():
		_game_over.offer_easier()
	_refresh()


## From here they may go to the menu, or begin another run of the endless mode, which happens in
## another place: it is loaded while they decide.
func _prepare_way_back() -> void:
	if not _session.is_at(HOME_LEVEL):
		Place.prepare(HOME_LEVEL, true)


func _skip_tutorial() -> void:
	_session.set_paused(false)
	campaign.tutorial.skip()


func _on_pause_changed(paused: bool) -> void:
	campaign.ui.visible = not paused
	_refresh()


## The only place that decides who has the control and what goes with it: the HUD, the
## touch buttons and the mouse.
func _refresh() -> void:
	var can_play: bool = mode != Mode.MENU and not _session.is_over \
			and (not (_session.is_held or endless.is_dark()) if mode == Mode.ENDLESS else campaign.has_control())
	SettingsMenu.is_level_fixed = mode == Mode.ENDLESS and not _session.is_over
	Settings.is_still = is_loaded and (mode == Mode.MENU or get_tree().paused)
	var is_shown: bool = can_play and not get_tree().paused
	_hud.visible = is_shown
	if _touch_controls != null:
		_touch_controls.visible = is_shown
	if _input_source is DesktopInput:
		(_input_source as DesktopInput).captures_mouse = can_play
	# What was held or pressed until now is not for what comes.
	_input_source.reset()
	if can_play != _is_playing:
		_is_playing = can_play
		if not can_play:
			_player.stand_firm()
		_player.intent = PlayerIntent.new()


func _add_campaign() -> void:
	campaign.name = "Campaign"
	campaign.session = _session
	campaign.player = _player
	campaign.vortex = _vortex
	campaign.rig = $World/CameraRig
	campaign.hud = _hud
	campaign.companion = companion
	campaign.tutorial.is_touch = _touch_controls != null
	LastInput.kind = LastInput.Kind.TOUCH if _touch_controls != null else LastInput.Kind.KEYBOARD
	campaign.data.path = campaign_path
	campaign.data.load_file()
	_world.add_child(campaign)
	_ui.add_child(campaign.ui)
	_ui.move_child(campaign.ui, _hud.get_index() + 1)


func _add_endless() -> void:
	endless.name = "Endless"
	endless.session = _session
	endless.hud = _hud
	endless.companion = companion
	endless.menu.story = campaign.model.story
	endless.data = campaign.data
	endless.answers_alone = _input_source is BotInput
	if not bot_place.is_empty():
		endless.places = EndlessDirector.PLACES.filter(func(one: Dictionary) -> bool: return one["id"] == bot_place)
	endless.station.memory.path = station_path
	endless.station.memory.load_file()
	_assist.station = endless.station
	_hud.station = endless.station
	if _input_source is BotInput:
		(_input_source as BotInput).station = endless.station
	_ui.add_child(endless.menu)
	_ui.move_child(endless.menu, campaign.ui.get_index() + 1)
	_ui.add_child(endless.curtain)
	_ui.move_child(endless.curtain, endless.menu.get_index())
	_world.add_child(endless)


func _add_companion() -> void:
	companion.name = "Companion"
	companion.session = _session
	companion.hud = _hud
	companion.station = endless.station
	companion.door = endless.door
	companion.memory.path = companion_path
	companion.memory.load_file()
	_world.add_child(companion)


## Over the game, and under all that has to be read or pressed.
func _add_meter() -> void:
	meter.name = "Meter"
	meter.session = _session
	meter.has_touch = _touch_controls != null
	meter.tell_mode = func() -> String: return {Mode.MENU: "menu", Mode.ENDLESS: "endless", Mode.CAMPAIGN: "story"}[mode]
	_ui.add_child(meter)
	_ui.move_child(meter, _hud.get_index() + 1)


func _add_breaks() -> void:
	breaks.session = _session
	breaks.campaign = campaign
	breaks.endless = endless
	breaks.hud = _hud
	breaks.is_in_game = func() -> bool: return mode != Mode.MENU
	add_child(breaks)


## They only listen, but not all is for show: the slow motion of Vfx, through
## Engine.time_scale, slows the rules down too.
func _add_spectacle() -> void:
	var vfx: VfxDirector = VfxDirector.new()
	vfx.name = "Vfx"
	vfx.session = _session
	vfx.player = _player
	vfx.vortex = _vortex
	vfx.rig = $World/CameraRig
	vfx.cutscene = campaign.cutscene
	vfx.uncovered.connect(_on_uncovered)
	_world.add_child(vfx)
	var audio: AudioDirector = AudioDirector.new()
	audio.name = "Audio"
	audio.session = _session
	audio.player = _player
	audio.vortex = _vortex
	audio.campaign = campaign
	audio.wreckage = vfx.wreckage
	_world.add_child(audio)
	vfx.haptics.listen_to(endless.station)
	var seen: StationVfx = StationVfx.new()
	seen.name = "StationVfx"
	seen.station = endless.station
	seen.session = _session
	seen.vfx = vfx
	_world.add_child(seen)
	var heard: StationSounds = StationSounds.new()
	heard.name = "StationSounds"
	heard.station = endless.station
	heard.session = _session
	heard.audio = audio
	_world.add_child(heard)
	var friend: CompanionSounds = CompanionSounds.new()
	friend.name = "CompanionSounds"
	friend.companion = companion
	friend.session = _session
	friend.audio = audio
	_world.add_child(friend)


func _on_close_requested() -> void:
	AppExit.quit(get_tree())


## What was pressed or moved over the loading screen is not for the game.
func _on_uncovered() -> void:
	is_loaded = true
	_refresh()
	SoundBank.finish()
	_input_source.reset()
	if mode == Mode.MENU:
		menu.open()
	if _input_source is BotInput:
		if bot_plays_story and campaign.data.has_progress():
			continue_campaign()
		else:
			start_endless()


func _on_settings_changed() -> void:
	var data: SettingsData = Settings.data
	DesktopInput.map_keys(data.hands)
	_input_source.configure(data)
	if data.language != _language:
		_language = data.language
		_describe()
	menu.show_record(_session.record_of(data.difficulty))
	var controls: Array = [data.hands, data.auto_launch, data.button_scale, data.swap_sides]
	if controls != _controls:
		_controls = controls
		# A finger or a key may no longer be what it was when it went down.
		_input_source.reset()


func _create_input_source(args: PackedStringArray) -> InputSource:
	if args.has(BOT_ARG):
		var bot: BotInput = BotInput.new()
		bot.player = _player
		bot.vortex = _vortex
		bot.session = _session
		return bot
	if uses_touch:
		var touch: TouchInput = TouchInput.new()
		_touch_controls = TouchControls.new()
		_touch_controls.input = touch
		_ui.add_child(_touch_controls)
		_ui.move_child(_touch_controls, 0)
		_hud.use_touch(touch)
		return touch
	return DesktopInput.new()


## Development aid for tools/shot.sh: saves a screenshot and quits.
func _handle_shot_args(args: PackedStringArray) -> void:
	var path: String = _shot_path(args)
	var delay: float = SHOT_DEFAULT_DELAY
	for arg: String in args:
		if arg.begins_with(SHOT_AFTER_ARG):
			delay = arg.trim_prefix(SHOT_AFTER_ARG).to_float()
	if path.is_empty():
		return
	# Real time: slow motion or a pause must not delay the screenshot.
	await get_tree().create_timer(delay, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Could not save the screenshot to %s: %s" % [path, error_string(error)])
	# For tools/smoke_test.sh.
	print("Screenshot of %s" % (_session.arena.get_script() as Script).get_global_name())
	AppExit.quit(get_tree(), 0 if error == OK else 1)


func _place_of(args: PackedStringArray) -> StringName:
	for arg: String in args:
		if arg.begins_with(PLACE_ARG):
			return arg.trim_prefix(PLACE_ARG)
	return &""


func _shot_path(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with(SHOT_ARG):
			return arg.trim_prefix(SHOT_ARG)
	return ""
