extends TestCase
## The banner of the endless mode: at the top edge, out of the way of the fight, and gone
## soon.

const RECORD_PATH: String = "user://test_notice_record.cfg"
const FADE: float = 1.0 / 3.0

var _main: Node
var _session: GameSession
var _hud: Hud


## Nothing of it comes down to where they land, whatever hides the edges and wherever the
## health and the pause are. With a boss, its bar can still be seen.
func test_it_keeps_to_the_top_edge() -> void:
	await _setup()
	var touch: TouchInput = TouchInput.new()
	_hud.use_touch(touch)
	var boss: Enemy = _session.spawn_enemy(&"miniboss", Vector3(0, 3, -12))
	boss.set_physics_process(false)
	var notice: Control = _hud.get("_notice")
	var area: SafeArea = _hud.get("_area")
	for hands: SettingsData.Hands in [SettingsData.Hands.BOTH, SettingsData.Hands.LEFT, SettingsData.Hands.RIGHT]:
		Settings.data.hands = hands
		_hud.call("_arrange")
		for screen: Rect2 in [Rect2(0, 0, 1280, 720), Rect2(90, 0, 1420, 720), Rect2(140, 0, 1000, 720)] as Array[Rect2]:
			_hud.size = Vector2(screen.end.x + screen.position.x, 720)
			area.apply(screen)
			for text: Array in _texts():
				_hud.announce(text[0], text[1])
				await tree.process_frame
				await tree.process_frame
				var box: Rect2 = notice.get_global_rect()
				var about: String = "%s, hands %d, %s: %s" % [text[0], hands, screen, box]
				check(box.end.y <= _boss_box().position.y - Hud.BACKING, "over the bar of the boss: %s, %s" % [about, _boss_box()])
				check(box.position.x >= screen.position.x and box.end.x <= screen.end.x, "on the screen: " + about)
				check(not box.intersects(_hud.pause_button.get_global_rect()), "beside the pause: " + about)
				check(not box.intersects(_health_box(area)), "beside the health: " + about)
				for title: String in ["_banner", "_hint"] as Array[String]:
					var label: Label = _hud.get(title)
					check(not label.visible or box.encloses(label.get_global_rect()), "%s inside: %s" % [title, about])
	touch.free()
	_teardown()


## The score gives it its place, and takes it back.
func test_the_score_steps_aside_meanwhile() -> void:
	await _setup()
	var score: Label = _hud.get("_score")
	_hud.announce("Oleada 4")
	_hud.call("_process", 0.01)
	check(not score.visible, "not both in the same place")
	_hud.call("_process", 3.0)
	check(score.visible and not (_hud.get("_notice") as Control).visible, "back again")
	_teardown()


## The score, the multiplier and the health of the boss can all be read at once.
func test_the_bar_of_the_boss_is_under_the_score() -> void:
	await _setup()
	var boss: Enemy = _session.spawn_enemy(&"miniboss", Vector3(0, 3, -12))
	boss.set_physics_process(false)
	for i: int in 30:
		_session.score.register_kill(100)
	_hud.announce("")
	await tree.process_frame
	await tree.process_frame
	for title: String in ["_score", "_multiplier"] as Array[String]:
		var label: Label = _hud.get(title)
		check(label.is_visible_in_tree(), "%s is there" % title)
		check(label.get_global_rect().end.y <= _boss_box().position.y, "%s: %s over %s" % [title, label.get_global_rect(), _boss_box()])
	_teardown()


## Long enough to read them, short enough to be gone when the fight begins.
func test_every_advice_can_be_read_and_goes_soon() -> void:
	await _setup()
	var hint: Label = _hud.get("_hint")
	check(hint.get_theme_font_size(&"font_size") >= 22, "not too small for a phone")
	for seconds: float in [EndlessDirector.EVENT_SECONDS, EndlessDirector.MEETING_SECONDS] as Array[float]:
		check(seconds - FADE >= 2.5 and seconds <= 3.1, "%.1f s" % seconds)
	for text: Array in _texts():
		check((text[1] as String).length() <= 50, "too long to read at a glance: %s" % text[1])
	_session.director.wave = 1
	_session.wave_started.emit(1)
	check(_hud.get("_banner_time") <= 3.1, "the first one too")
	_teardown()


func _texts() -> Array[Array]:
	var texts: Array[Array] = [["Oleada 1", Hud.FIRST_HINT], ["Oleada 1", Hud.FIRST_HINT_ONE_HAND], ["Oleada 24", ""],
			[EndlessDirector.BOSS_NAME, EndlessDirector.BOSS_ADVICE],
			[EndlessDirector.CORNERED_NAME, EndlessDirector.CORNERED_ADVICE]]
	for about: Array in EndlessDirector.MEETINGS.values() + EndlessDirector.EVENTS.values():
		texts.append(about)
	return texts


## Its bar, as it is drawn, and its name under it.
func _boss_box() -> Rect2:
	var title: Label = _hud.get("_boss_name")
	check(title.is_visible_in_tree() and not title.text.is_empty(), "there is a boss")
	var area: SafeArea = _hud.get("_area")
	var top: float = area.global_position.y + float(_hud.get("_boss_top"))
	return Rect2(title.global_position.x, top, title.size.x, title.get_global_rect().end.y - top)


func _health_box(area: SafeArea) -> Rect2:
	var wide: float = Hud.BAR_SIZE.x + 2.0 * Hud.BACKING
	var left: float = area.size.x - Hud.MARGIN - Hud.BAR_SIZE.x if Settings.data.hands == SettingsData.Hands.LEFT else Hud.MARGIN
	return Rect2(area.position.x + left - Hud.BACKING, 0.0, wide, 120.0)


func _setup() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_notice_campaign.cfg")
	(_main.get_node("World/GameSession") as GameSession).record_path = RECORD_PATH
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_session = _main.get_node("World/GameSession")
	_hud = _main.get_node("UI/Hud")
	_main.call("start_endless")
	_session.set_physics_process(false)
	_session.is_harmless = true
	await tree.physics_frame


func _teardown() -> void:
	_main.free()
	Settings.data.hands = SettingsData.Hands.BOTH
	DirAccess.remove_absolute(RECORD_PATH)
