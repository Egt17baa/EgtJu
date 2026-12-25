class_name Hud
extends Control
## What the player needs to know during the game. The numbers sit in the upper
## corners, away from the thumbs; what is urgent, around the crosshair. In the campaign,
## the voices and the health of the boss go on top, and the objective to the left.
## Main shows and hides it. Who plays with the left hand only has the pause in the left
## corner, and the health in the other one.

const MARGIN: float = 26.0
const BAR_SIZE: Vector2 = Vector2(300, 14)
const BOSS_BAR_SIZE: Vector2 = Vector2(480, 12)
## How much the dark behind the health sticks out, and what is left between it and the voices.
const BACKING: float = 12.0
const BARKS_GAP: float = 2.0
const LOW_HEALTH: float = 30.0
## The banner takes the place of the score at the top edge, between the health and the
## pause, so that it never hides what lands or comes. What it leaves at each side of its text.
const NOTICE_TOP: float = 8.0
const NOTICE_SIDE: float = 24.0
## Where the bar of a boss goes, under the score.
const ENDLESS_BOSS_TOP: float = 132.0

const LOAD_RADIUS: float = 46.0
## The marks of where a hit came from, and of the enemies out of sight.
const HURT_RADIUS: float = 126.0
const HURT_WIDTH: float = 18.0
const ENEMY_RADIUS: float = 225.0
## From the ring of the arrows to the tip of the largest one.
const ARROW_REACH: float = 51.0
const HURT_SECONDS: float = 1.2
const BANNER_SECONDS: float = 2.2
## With something to read.
const HINT_SECONDS: float = 3.0
const GAIN_SECONDS: float = 0.9
const FIRST_HINT: String = "Absorbe chatarra y lánzala contra los drones"
const FIRST_HINT_ONE_HAND: String = "Acércate a la chatarra y lánzala contra los drones"

@export var session: GameSession
@export var player: Player
@export var vortex: Vortex

## Only for touch: with a mouse there is no pointer to press it with.
var pause_button: NeonButton
var barks: BarkBox = BarkBox.new()
var objective: ObjectivePanel = ObjectivePanel.new()
## Where the player has to go: while it is out of sight, an arrow points there. Vector3.INF
## for nowhere.
var goal: Vector3 = Vector3.INF

var _boss: Enemy
var _boss_color: Color = Color.WHITE
## Under the score, in the endless mode.
var _boss_top: float = MARGIN
var _boss_name: Label
var _area: SafeArea
var _touch: TouchInput
var _is_mirrored: bool = false
var _is_health_low: bool = false
var _health: Label
var _wave: Label
var _score: Label
var _multiplier: Label
## What the banner and its hint are on.
var _notice: PanelContainer = PanelContainer.new()
var _banner: Label
var _hint: Label
var _gain: Label
var _overload: Label
var _banner_time: float = 0.0
var _gain_time: float = 0.0
var _hurt_time: float = 0.0
var _backing: StyleBoxFlat = _create_backing(0.0, 0.0)


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	# What is being said waits in a pause.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area = SafeArea.new()
	add_child(_area)
	_health = _add_label(26, HORIZONTAL_ALIGNMENT_LEFT, MARGIN + BAR_SIZE.y + 6.0)
	_wave = _add_label(24, HORIZONTAL_ALIGNMENT_LEFT, MARGIN + BAR_SIZE.y + 42.0, NeonTheme.DIM_TEXT)
	_score = _add_label(56, HORIZONTAL_ALIGNMENT_CENTER, 6.0)
	_multiplier = _add_label(34, HORIZONTAL_ALIGNMENT_CENTER, 74.0, NeonTheme.GOLD)
	_add_notice()
	_boss_name = _add_label(24, HORIZONTAL_ALIGNMENT_CENTER, MARGIN + BOSS_BAR_SIZE.y + 2.0,
			NeonTheme.speaker_color(&"guardian"))
	_boss_name.hide()
	_area.add_child(objective)
	# As high as their text needs, and no more.
	objective.offset_top = 150.0
	objective.offset_bottom = objective.offset_top
	_area.add_child(barks)
	_area.resized.connect(_place_barks)
	_area.resized.connect(_place_notice)
	barks.offset_top = MARGIN
	barks.offset_bottom = MARGIN
	# These two follow the crosshair, in the middle of the canvas.
	_overload = NeonTheme.title("¡Sobrecarga! Lanza", 30, NeonTheme.ALERT)
	_gain = NeonTheme.title("", 32, NeonTheme.GOLD)
	for label: Label in [_overload, _gain] as Array[Label]:
		label.add_theme_stylebox_override(&"normal", _create_backing(18.0, 0.0))
		add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_place_around_center(_overload, LOAD_RADIUS + 14.0)
	_place_around_center(_gain, -LOAD_RADIUS - 58.0)

	pause_button = NeonButton.new("II", NeonButton.QUIET)
	pause_button.custom_minimum_size = Vector2.ONE * NeonTheme.TOUCH_SIZE
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.pressed.connect(session.toggle_pause)
	pause_button.hide()
	_area.add_child(pause_button)
	Settings.changed.connect(_arrange)
	_arrange()

	session.enemy_killed.connect(_on_enemy_killed)
	session.multi_killed.connect(_on_multi_killed)
	session.player_hurt.connect(_on_player_hurt)
	session.wave_started.connect(_on_wave_started)
	session.restarted.connect(_on_restarted)


## On a phone: there is a button to pause, and others to keep clear of.
func use_touch(touch: TouchInput) -> void:
	_touch = touch
	pause_button.show()
	_arrange()


## Everything in its place for the hands that they play with.
func _arrange() -> void:
	var data: SettingsData = Settings.data
	_is_mirrored = data.hands == SettingsData.Hands.LEFT
	SafeArea.place_on_top(pause_button, _is_mirrored, MARGIN)
	for label: Label in [_health, _wave] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _is_mirrored else HORIZONTAL_ALIGNMENT_LEFT
	_place_barks()
	_place_notice()
	# Large buttons on the left would reach it.
	var is_right: bool = _touch != null and data.swap_sides and not data.is_one_handed()
	objective.anchor_left = 1.0 if is_right else 0.0
	objective.anchor_right = objective.anchor_left
	objective.offset_left = -MARGIN - ObjectivePanel.WIDTH if is_right else MARGIN
	objective.offset_right = objective.offset_left + ObjectivePanel.WIDTH


## From where to where there is room at the top, between the health and the pause.
func _top_room() -> Vector2:
	var health: float = MARGIN + BAR_SIZE.x + BACKING + BARKS_GAP
	var pause: float = MARGIN + (pause_button.size.x + BARKS_GAP if pause_button.visible else 0.0)
	return Vector2(pause if _is_mirrored else health, _area.size.x - (health if _is_mirrored else pause))


## In the middle, unless a notch leaves no room there.
func _place_barks() -> void:
	var room: Vector2 = _top_room()
	var width: float = minf(BarkBox.WIDTH, room.y - room.x)
	barks.custom_minimum_size.x = width
	barks.offset_left = clampf((_area.size.x - width) / 2.0, room.x, room.y - width)
	barks.offset_right = barks.offset_left + width


## The same for the banner, as wide as its text. A long one takes two lines if it has to.
func _place_notice() -> void:
	var room: Vector2 = _top_room()
	var most: float = room.y - room.x - 2.0 * NOTICE_SIDE
	var line: float = _hint.get_theme_font(&"font").get_string_size(_hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_hint.get_theme_font_size(&"font_size")).x + 2.0
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if line > most else TextServer.AUTOWRAP_OFF
	_hint.custom_minimum_size.x = minf(line, most)
	_notice.reset_size()
	var width: float = _notice.get_combined_minimum_size().x
	_notice.offset_left = clampf((_area.size.x - width) / 2.0, room.x, maxf(room.y - width, room.x))
	_notice.offset_right = _notice.offset_left + width
	_notice.offset_top = NOTICE_TOP
	_notice.offset_bottom = NOTICE_TOP


## The banner of a wave, or of whatever comes.
func announce(text: String, hint: String = "", seconds: float = BANNER_SECONDS) -> void:
	_banner.text = text.to_upper()
	_hint.text = hint
	_hint.visible = not hint.is_empty()
	_banner_time = 0.0 if text.is_empty() else seconds
	_place_notice()


## If a banner is on the screen.
func is_announcing() -> bool:
	return _banner_time > 0.0


## With the health of the boss on top. null when there is none.
func show_boss(boss: Enemy, title: String = "", color: Color = NeonTheme.speaker_color(&"guardian")) -> void:
	_boss = boss
	_boss_color = color
	_boss_top = ENDLESS_BOSS_TOP if session.is_endless else MARGIN
	_boss_name.add_theme_color_override(&"font_color", color)
	_boss_name.offset_top = _boss_top + BOSS_BAR_SIZE.y + 2.0
	_boss_name.text = title
	_boss_name.visible = boss != null
	barks.offset_top = MARGIN + (64.0 if boss != null else 0.0)
	barks.offset_bottom = barks.offset_top


## Under the health, in the campaign.
func set_status(text: String) -> void:
	_wave.text = text


## Radius of the ring of arrows, smaller when a touch button would be in the way.
func arrow_radius() -> float:
	if _touch == null or _touch.is_one_handed:
		return ENEMY_RADIUS
	var center: Vector2 = size / 2.0
	var room: float = minf(center.distance_to(_touch.launch_center) - _touch.launch_radius,
			center.distance_to(_touch.absorb_center) - _touch.absorb_radius)
	return clampf(room - ARROW_REACH, HURT_RADIUS + HURT_WIDTH, ENEMY_RADIUS)


## The controls that there are, as DialogueScript.hint() names them.
func controls() -> String:
	return Settings.data.controls(_touch != null)


func _process(delta: float) -> void:
	if not visible:
		return
	_banner_time = maxf(_banner_time - delta, 0.0)
	_gain_time = maxf(_gain_time - delta, 0.0)
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	var health: float = session.health.current
	_health.text = str(ceili(health))
	var is_low: bool = health <= LOW_HEALTH
	if is_low != _is_health_low:
		# Only then: it makes the label shape its text again.
		_is_health_low = is_low
		_health.add_theme_color_override(&"font_color", NeonTheme.ALERT if is_low else NeonTheme.TEXT)
	# The banner is in their place.
	_score.visible = session.is_endless and not is_announcing()
	var multiplier: int = session.score.multiplier()
	_multiplier.visible = _score.visible and multiplier > 1
	if session.is_endless:
		_wave.text = "OLEADA %d" % session.director.wave
		_score.text = str(session.score.score)
		_multiplier.text = "×%d" % multiplier
	if _boss_name.visible and not is_instance_valid(_boss):
		show_boss(null)
	_overload.visible = vortex.model.load_ratio() > 1.0
	_fade(_notice, _banner_time)
	_fade(_gain, _gain_time)
	queue_redraw()


func _draw() -> void:
	# Waiting for a place that is being loaded, the engine draws before this is ready.
	if not is_node_ready():
		return
	_draw_health_bar()
	if _boss_name.visible and is_instance_valid(_boss):
		var at: Vector2 = Vector2((_area.size.x - BOSS_BAR_SIZE.x) / 2.0, _boss_top)
		_draw_backing(Rect2(at - Vector2(12, 12), BOSS_BAR_SIZE + Vector2(24, 48)))
		_draw_bar(Rect2(_area.position + at, BOSS_BAR_SIZE), _boss.health / _boss.max_health,
				_boss_color)
	_draw_crosshair()
	_draw_enemies()
	if _hurt_time > 0.0 and session.hurt_cause != GameSession.HurtCause.OVERLOAD:
		_draw_hurt()


## The places are bright: white numbers need something dark behind them.
func _draw_backing(rect: Rect2) -> void:
	draw_style_box(_backing, Rect2(_area.position + rect.position, rect.size))


func _draw_health_bar() -> void:
	var x: float = _area.size.x - MARGIN - BAR_SIZE.x if _is_mirrored else MARGIN
	_draw_backing(Rect2(x - BACKING, MARGIN - BACKING, BAR_SIZE.x + 2.0 * BACKING, 72.0 if _wave.text.is_empty() else 102.0))
	if session.is_endless and _score.visible:
		var width: float = _score.get_minimum_size().x + 48.0
		_draw_backing(Rect2((_area.size.x - width) / 2.0, 8.0, width, 110.0 if _multiplier.visible else 72.0))
	var bar: Rect2 = Rect2(_area.position + Vector2(x, MARGIN), BAR_SIZE)
	var ratio: float = session.health.current / HealthModel.MAX
	var color: Color = NeonTheme.ALERT if _is_health_low else NeonTheme.CYAN
	_draw_bar(bar, ratio, color)
	# What the last hit took away stays white for a moment.
	if _hurt_time > 0.0:
		draw_rect(bar.grow(4.0), Color(1, 1, 1, _hurt_time / HURT_SECONDS), false, 3.0)


## In ten parts, so that it can be read at a glance.
func _draw_bar(bar: Rect2, ratio: float, color: Color) -> void:
	draw_rect(bar.grow(4.0), Color(NeonTheme.INK, 0.72))
	draw_rect(bar, Color(color, 0.16))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), bar.size.y)), color)
	for i: int in range(1, 10):
		var x: float = bar.position.x + bar.size.x * i / 10.0
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), Color(NeonTheme.INK, 0.8), 2.0)


## The ring fills up with the load. Overloaded, it turns red and shows the time left.
func _draw_crosshair() -> void:
	var center: Vector2 = size / 2.0
	draw_circle(center, 5.0, Color(NeonTheme.INK, 0.7))
	draw_circle(center, 3.0, Color.WHITE)
	var model: VortexModel = vortex.model
	draw_arc(center, LOAD_RADIUS, 0.0, TAU, 64, Color(NeonTheme.INK, 0.5), 11.0, true)
	draw_arc(center, LOAD_RADIUS, 0.0, TAU, 64, Color(NeonTheme.TEXT, 0.18), 6.0, true)
	if model.load_ratio() > 1.0:
		draw_arc(center, LOAD_RADIUS, 0.0, TAU, 64, Color(NeonTheme.ALERT, 0.45), 9.0, true)
		_draw_ring_part(center, 1.0 - model.overload_progress(), NeonTheme.ALERT, 11.0)
	elif model.load_mass() > 0.0:
		_draw_ring_part(center, model.load_ratio(), NeonTheme.VIOLET, 7.0)


## Clockwise from the top.
func _draw_ring_part(center: Vector2, ratio: float, color: Color, width: float) -> void:
	if ratio > 0.0:
		draw_arc(center, LOAD_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * ratio, 64, color, width, true)


## An arrow for each enemy out of sight, and for the goal, as on a radar: up is ahead, down is behind.
func _draw_enemies() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var radius: float = arrow_radius()
	for enemy: Enemy in session.enemies:
		if not _is_seen(camera, enemy.global_position):
			# About to shoot.
			var is_charging: bool = enemy.is_charging()
			_draw_arrow(enemy.global_position, radius, 1.5 if is_charging else 1.0,
					NeonTheme.DANGER if is_charging else NeonTheme.TEXT)
	if goal.is_finite() and not _is_seen(camera, goal):
		_draw_arrow(goal, radius, 1.5, NeonTheme.CYAN)


func _is_seen(camera: Camera3D, at: Vector3) -> bool:
	return not camera.is_position_behind(at) and Rect2(Vector2.ZERO, size).has_point(camera.unproject_position(at))


func _draw_arrow(at: Vector3, radius: float, scale_up: float, color: Color) -> void:
	var out: Vector2 = _radar_direction(at)
	var tip: Vector2 = size / 2.0 + out * radius
	var side: Vector2 = out.orthogonal()
	var arrow: PackedVector2Array = [tip + out * 34.0 * scale_up,
			tip + (side * 17.0 - out * 8.0) * scale_up, tip - (side * 17.0 + out * 8.0) * scale_up]
	draw_colored_polygon(arrow, color)
	arrow.append(arrow[0])
	draw_polyline(arrow, NeonTheme.INK, 4.0, true)


## A thick arc on the side the shot came from.
func _draw_hurt() -> void:
	var angle: float = _radar_direction(session.hurt_from).angle()
	var color: Color = Color(NeonTheme.DANGER, minf(_hurt_time / HURT_SECONDS * 1.5, 1.0))
	draw_arc(size / 2.0, HURT_RADIUS, angle - 0.45, angle + 0.45, 24, color, HURT_WIDTH, true)


func _radar_direction(at: Vector3) -> Vector2:
	var offset: Vector3 = (at - player.global_position) * Basis(Vector3.UP, player.look_yaw)
	var flat: Vector2 = Vector2(offset.x, offset.z)
	return flat.normalized() if flat.length() > 0.01 else Vector2.UP


func _add_label(font_size: int, alignment: HorizontalAlignment, y: float,
		color: Color = NeonTheme.TEXT) -> Label:
	var label: Label = NeonTheme.title("", font_size, color)
	label.horizontal_alignment = alignment
	_area.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = MARGIN
	label.offset_right = -MARGIN
	label.offset_top = y
	return label


func _add_notice() -> void:
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_stylebox_override(&"panel", _create_backing(NOTICE_SIDE, 3.0))
	_notice.hide()
	_area.add_child(_notice)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", -6)
	_notice.add_child(column)
	_banner = NeonTheme.title("", 28, NeonTheme.CYAN)
	_hint = NeonTheme.label("", 23)
	_hint.add_theme_font_override(&"font", NeonTheme.button_font())
	for label: Label in [_banner, _hint] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)


## The dark behind a text, with its corners cut like everything else.
static func _create_backing(side: float, above: float) -> StyleBoxFlat:
	var backing: StyleBoxFlat = NeonTheme.panel(NeonTheme.CYAN, Color(NeonTheme.INK, 0.62))
	backing.set_border_width_all(0)
	backing.content_margin_left = side
	backing.content_margin_right = side
	backing.content_margin_top = above
	backing.content_margin_bottom = above
	return backing


func _place_around_center(label: Label, y: float) -> void:
	label.offset_top = y
	label.offset_bottom = y


func _fade(notice: Control, time_left: float) -> void:
	notice.visible = time_left > 0.0
	notice.modulate.a = minf(time_left * 3.0, 1.0)


func _on_enemy_killed(_position: Vector3, gained: int, _last_of_wave: bool) -> void:
	if session.is_endless:
		_gain.text = "+%d" % gained
		_gain_time = GAIN_SECONDS


func _on_multi_killed(count: int, _position: Vector3) -> void:
	_gain.text = "¡DOBLE!" if count == 2 else "¡TRIPLE!" if count == 3 else "¡%d DE GOLPE!" % count
	_gain_time = GAIN_SECONDS


func _on_player_hurt(_amount: float) -> void:
	_hurt_time = HURT_SECONDS


func _on_wave_started(n: int) -> void:
	var hint: String = FIRST_HINT_ONE_HAND if Settings.data.is_one_handed() else FIRST_HINT
	announce("Oleada %d" % n, hint if n == 1 else "",
			HINT_SECONDS if n == 1 else BANNER_SECONDS)


func _on_restarted() -> void:
	_gain_time = 0.0
	_hurt_time = 0.0
	_banner_time = 0.0
	goal = Vector3.INF
	barks.clear()
	objective.hide()
	show_boss(null)
	set_status("")
