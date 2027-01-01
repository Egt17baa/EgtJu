extends TestCase
## The main menu, what is alive behind it, and what the HUD tells at a glance.

const CAMPAIGN_PATH: String = "user://test_menu_look_story.cfg"
const RECORD_PATH: String = "user://test_menu_look_record.cfg"
const SAFE: Rect2 = Rect2(90, 20, 1100, 670)
## The contrast that a text needs.
const READABLE: float = 4.5

## Some tests need another one.
var _window: Vector2i = (Engine.get_main_loop() as SceneTree).root.size
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _settings: SettingsData


## The robot poses with the vortex open. Nothing of that gets into a game.
func test_what_poses_behind_the_menu_is_not_in_the_game() -> void:
	await _setup()
	var told: Array[Debris] = []
	_vortex.absorbed.connect(func(piece: Debris) -> void: told.append(piece))
	for start: String in ["start_endless", "start_campaign"] as Array[String]:
		var pieces: Array[Debris] = _pieces()
		check_eq(pieces.size(), MenuStage.PIECES.size(), "it holds some")
		check(_vortex.model.load_ratio() > 0.0 and _vortex.model.load_ratio() < 0.5, "calm, far from bursting")
		check_eq(_player.global_position, MenuStage.STAND)
		_main.call(start)
		check_eq(_vortex.model.load_mass(), 0.0, "%s: empty" % start)
		check_near(tree.root.scaling_3d_scale, Settings.PC_RENDER_SCALES[Settings.data.quality], 0.001, "as sharp as they asked for")
		check(pieces.all(func(piece: Debris) -> bool: return not piece.is_inside_tree()), "%s: and they are gone" % start)
		if start == "start_endless":
			check(_player.global_position.distance_to(_session.arena.player_start().origin) < 0.01, "where every game begins")
			check(is_equal_approx(_player.look_yaw, _session.arena.player_start().basis.get_euler().y), "looking there")
		_main.call("go_to_menu")
		await _frames(3)
	check(told.is_empty(), "nobody hears that they were taken")
	_teardown()


## The camera goes around the robot, from its face to the light on its back. Nothing large gets in the way, and it
## never turns to the heart of the reactor, which costs as much to draw as everything else.
func test_the_robot_is_seen_well_behind_the_menu() -> void:
	await _setup()
	for piece: Debris in Debris.active:
		if piece.state == Debris.State.ORBITING:
			check_eq(piece.kind, Debris.Kind.SCRAP, "a small one")
		else:
			var apart: Vector3 = piece.global_position - MenuStage.STAND
			check(Vector2(apart.x, apart.z).length() > CampaignDirector.MENU_DISTANCE + 1.0, "a loose one, in front of the camera")
	var cutscene: Cutscene = (_main.get("campaign") as CampaignDirector).cutscene
	var ahead: Vector3 = Basis(Vector3.UP, MenuStage.YAW) * Vector3.FORWARD
	for reduced: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = reduced
		var sides: Array[float] = []
		for part: int in 13:
			cutscene.set("_time", Cutscene.TURN_SECONDS * part / 12.0)
			cutscene.call("_show_hold")
			var view: Transform3D = cutscene.camera.global_transform
			sides.append((view.origin - _player.global_position).normalized().dot(ahead))
			check((-view.basis.z).dot(view.origin.direction_to(Reactor.CORE_POSITION)) < 0.6, "away from the heart, at %d" % part)
		check(sides[0] > 0.7, "it begins with its face")
		check((sides.min() < -0.5) != reduced, "up to its back, or still: %.2f" % sides.min())
	_teardown()


## With every button that it can have, on a phone with a notch.
func test_the_menu_fits() -> void:
	await _setup()
	tree.root.size = Vector2i(1280, 720)
	var menu: MainMenu = _main.get("menu")
	menu.area.apply(SAFE)
	for progress: String in ["", "Capítulo 3 · Un nombre de los más largos"] as Array[String]:
		menu.describe(progress, true, 1234567)
		await _frames(3)
		var tops: Array[float] = []
		for node: Node in menu.panel.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if not control.is_visible_in_tree() or not (control is Label or control is NeonButton or control is TitleLogo):
				continue
			check(SAFE.grow(0.5).encloses(control.get_global_rect()), "'%s': %s" % [control.get("text"), control.get_global_rect()])
			if control is NeonButton:
				check(control.size.y >= NeonTheme.TOUCH_SIZE and control.size.x >= NeonTheme.TOUCH_SIZE, "for any finger")
				tops.append(control.global_position.y)
			elif control is Label:
				check(control.get_theme_font_size(&"font_size") >= 23, "to be read on a phone")
		var primary: Array[NeonButton] = menu.buttons.filter(func(button: NeonButton) -> bool:
			return button.is_visible_in_tree() and button.theme_type_variation == NeonButton.PRIMARY)
		check_eq(primary.size(), 1, "one main button")
		check_eq(primary[0].global_position.y, tops.min(), "and it is the first one")
	_teardown()


## Over the darkest and the brightest place that can be behind the glass.
func test_what_is_written_on_the_glass_can_be_read() -> void:
	var theme: Theme = NeonTheme.get_theme()
	for kind: StringName in [&"Button", &"PrimaryButton", &"QuietButton"] as Array[StringName]:
		var plate: NeonPlate = theme.get_stylebox(&"normal", kind) as NeonPlate
		var ink: Color = theme.get_color(&"font_color", kind)
		for glass: Color in [plate.top, plate.bottom] as Array[Color]:
			for behind: Color in [Color.BLACK, Color(0.75, 0.75, 0.75)] as Array[Color]:
				var ground: Color = behind.blend(glass)
				# The note of a button is weaker than its name.
				check(_contrast(ground.blend(Color(ink, 0.8)), ground) >= READABLE, "%s over %s: %.1f" % [kind, behind, _contrast(ground.blend(Color(ink, 0.8)), ground)])
	for id: StringName in UpgradeModel.IDS:
		check(UpgradeIcon.COLORS.has(id), "%s has its family" % id)
		var glass: Color = UpgradeMenu.glass_of(UpgradeIcon.COLORS[id])
		for ink: Color in [UpgradeMenu.ink_of(UpgradeIcon.COLORS[id]), NeonTheme.TEXT, NeonTheme.DIM_TEXT] as Array[Color]:
			check(_contrast(ink, glass) >= READABLE, "%s: %.1f" % [id, _contrast(ink, glass)])


## The health at the side of the pause is on the other one for the left hand, and never on the wave.
func test_the_health_and_the_wave_share_a_row() -> void:
	await _setup()
	_main.call("start_endless")
	_session.set_physics_process(false)
	_session.director.wave = 88
	for hands: SettingsData.Hands in [SettingsData.Hands.BOTH, SettingsData.Hands.LEFT]:
		Settings.data.hands = hands
		_hud.call("_arrange")
		await _frames(2)
		var health: Rect2 = _written(_hud.get("_health"))
		var wave: Rect2 = _written(_hud.get("_wave"))
		check(not health.intersects(wave), "hands %d: %s and %s" % [hands, health, wave])
		check_eq(health.get_center().x < wave.get_center().x, hands == SettingsData.Hands.BOTH, "the health at the edge of the screen")
	_teardown()


## What a blow took away stays for a moment, and goes.
func test_the_bar_remembers_the_last_blow() -> void:
	await _setup()
	_main.call("start_endless")
	_session.set_physics_process(false)
	await _frames(2)
	_session.health.current = 60.0
	await _frames(1)
	check(_hud.get("_ghost") > 0.9, "still seen")
	await _frames(50)
	check_near(_hud.get("_ghost"), 0.6, 0.001, "gone in less than a second: it could be taken for health")
	_session.health.current = 80.0
	await _frames(1)
	check_near(_hud.get("_ghost"), 0.8, 0.001, "and it never stays behind")
	_teardown()


## No launcher cuts the circle of 264 in the middle of a layer of 432.
func test_the_icon_is_inside_what_every_launcher_shows() -> void:
	var layer: Image = Image.new()
	check_eq(layer.load_svg_from_string(FileAccess.get_file_as_string("res://packaging/android/icon_monochrome.svg")), OK)
	check_eq(layer.get_size(), Vector2i(432, 432))
	var painted: int = 0
	# Further down there is only the wrist, which goes on to the edge.
	for y: int in 300:
		for x: int in 432:
			if layer.get_pixel(x, y).a > 0.5:
				painted += 1
				if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(216, 216)) > 132.0:
					check(false, "out at %d, %d" % [x, y])
					return
	check(painted > 5000, "there is something")


## Where its text is, and not its whole label.
func _written(label: Label) -> Rect2:
	var rect: Rect2 = label.get_global_rect()
	var text: String = Texts.of(label.text)
	var width: float = label.get_theme_font(&"font").get_string_size(text.to_upper() if label.uppercase else text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size(&"font_size")).x
	var x: float = rect.end.x - width if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else rect.position.x
	return Rect2(x, rect.position.y, width, rect.size.y)


func _pieces() -> Array[Debris]:
	var pieces: Array[Debris] = []
	pieces.assign(Debris.active.filter(func(piece: Debris) -> bool: return piece.state == Debris.State.ORBITING))
	return pieces


func _contrast(a: Color, b: Color) -> float:
	var light: Vector2 = Vector2(a.srgb_to_linear().get_luminance(), b.srgb_to_linear().get_luminance())
	return (maxf(light.x, light.y) + 0.05) / (minf(light.x, light.y) + 0.05)


func _setup() -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", CAMPAIGN_PATH)
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame


func _teardown() -> void:
	tree.paused = false
	_main.free()
	tree.root.size = _window
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for path: String in [CAMPAIGN_PATH, RECORD_PATH] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame
