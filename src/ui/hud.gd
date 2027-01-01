class_name Hud
extends Control
## What the player needs to know during the game. The numbers sit in the upper
## corners, away from the thumbs; what is urgent, around the crosshair. In the campaign,
## the voices and the health of the boss go on top, and the objective to the left.
## Main shows and hides it. Who plays with the left hand only has the pause in the left
## corner, and the health in the other one.

const MARGIN: float = 26.0
const BAR_SIZE: Vector2 = Vector2(300, 20)
const BOSS_BAR_SIZE: Vector2 = Vector2(500, 14)
## The parts of a bar lean, and leave this much between them.
const BAR_SLANT: float = 8.0
const BAR_GAP: float = 4.0
const BAR_PARTS: int = 10
## How fast the white that a blow leaves in the bar goes, in parts of the whole per second.
const GHOST_RATE: float = 0.6
## It is only a line at the foot of its lamps, this part of their height: whole and white, they would look full.
const GHOST_HEIGHT: float = 0.3
## The row under the bar: the sign of the health, its number and, at the other end, the wave.
const ROW_TOP: float = MARGIN + 22.0
const SIGN_SIZE: float = 13.0
const SIGN_WIDTH: float = 38.0
## How much the dark behind the health sticks out, and what is left between it and the voices.
const BACKING: float = 12.0
const BARKS_GAP: float = 2.0
const BACKING_COLOR: Color = Color(0.012, 0.02, 0.06)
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
## How much larger the arrow of one that has just come is.
const NEW_ARROW: float = 1.3
## Of the sign of the generator: its radius, and the bolt in it, for a radius of one.
const SIGN_REACH: float = 24.0
const BOLT: PackedVector2Array = [Vector2(0.2, -0.65), Vector2(-0.42, 0.1), Vector2(-0.04, 0.1), Vector2(-0.2, 0.65), Vector2(0.42, -0.1), Vector2(0.04, -0.1)]
const HURT_SECONDS: float = 1.2
const BANNER_SECONDS: float = 2.2
## Of a small one: see note().
const NOTE_SECONDS: float = 5.0
## With something to read.
const HINT_SECONDS: float = 3.0
const GAIN_SECONDS: float = 0.9
const FIRST_HINT: String = "hud.first_hint"
const FIRST_HINT_ONE_HAND: String = "hud.first_hint_one_hand"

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
## Of the endless mode: out of sight, a round sign tells where its generator is to who carries a lot.
var station: Station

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
## What it says, by its key, to say it again in another language.
var _status: Array = ["", {}]
var _score: Label
var _multiplier: Label
## What the banner and its hint are on.
var _notice: PanelContainer = PanelContainer.new()
var _banner: Label
var _hint: Label
var _gain: Label
var _overload: Label
var _banner_time: float = 0.0
## What waits to be told: see note().
var _note: String = ""
var _gain_time: float = 0.0
var _hurt_time: float = 0.0
## The health that is still seen in white: it was there before the blow.
var _ghost: float = 1.0
var _backing: StyleBoxFlat = _create_backing(0.0, 0.0)
## The bars are drawn in the hud itself, and these two on them. Apart, because each part is drawn again only when it
## changes, and the arrows always do.
var _crosshair: Control = _add_layer(_draw_crosshair)
var _arrows: Control = _add_layer(_draw_arrows)
## What is drawn now in the bars and in the crosshair.
var _seen_bars: Array = []
var _seen_load: Vector2 = Vector2.INF


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	# What is being said waits in a pause.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Control in [_crosshair, _arrows] as Array[Control]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_area = SafeArea.new()
	add_child(_area)
	_health = _add_label(40, HORIZONTAL_ALIGNMENT_LEFT, ROW_TOP)
	_wave = _add_label(20, HORIZONTAL_ALIGNMENT_RIGHT, ROW_TOP + 16.0)
	_score = _add_label(56, HORIZONTAL_ALIGNMENT_CENTER, 2.0)
	_multiplier = _add_label(34, HORIZONTAL_ALIGNMENT_CENTER, 70.0, NeonTheme.GOLD)
	_add_notice()
	_boss_name = _add_label(24, HORIZONTAL_ALIGNMENT_CENTER, MARGIN + BOSS_BAR_SIZE.y + 2.0,
			NeonTheme.speaker_color(&"guardian"))
	_boss_name.uppercase = true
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
	_overload = NeonTheme.title("hud.overload", 30, NeonTheme.ALERT)
	_gain = NeonTheme.title("", 32, NeonTheme.GOLD)
	for label: Label in [_overload, _gain] as Array[Label]:
		label.add_theme_stylebox_override(&"normal", _create_backing(18.0, 0.0))
		add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_place_around_center(_overload, LOAD_RADIUS + 14.0)
	_place_around_center(_gain, -LOAD_RADIUS - 58.0)

	pause_button = NeonButton.new("", NeonButton.QUIET)
	pause_button.set_sign(NeonButton.Sign.PAUSE)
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
		label.anchor_left = 1.0 if _is_mirrored else 0.0
		label.anchor_right = label.anchor_left
		label.offset_left = -MARGIN - BAR_SIZE.x if _is_mirrored else MARGIN
		label.offset_right = label.offset_left + BAR_SIZE.x
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _is_mirrored == (label == _health) else HORIZONTAL_ALIGNMENT_LEFT
	# Next to its sign.
	if _is_mirrored:
		_health.offset_right -= SIGN_WIDTH
	else:
		_health.offset_left += SIGN_WIDTH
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
	var line: float = _hint.get_theme_font(&"font").get_string_size(Texts.of(_hint.text), HORIZONTAL_ALIGNMENT_LEFT, -1,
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
	_banner.text = text
	_banner.visible = not text.is_empty()
	_hint.text = hint
	_hint.visible = not hint.is_empty()
	_banner_time = 0.0 if text.is_empty() and hint.is_empty() else seconds
	_place_notice()


## Something small, in one line, as soon as nothing else is being said.
func note(text: String) -> void:
	_note = text


## If a banner is on the screen: that one, or any.
func is_announcing(text: String = "") -> bool:
	return _banner_time > 0.0 and (text.is_empty() or _banner.text == text)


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
func set_status(text: String, values: Dictionary = {}) -> void:
	_status = [text, values]
	_wave.text = Texts.of(text, values)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		set_status(_status[0], _status[1])
		_place_notice()


## Radius of the ring of arrows, smaller when a touch button would be in the way.
func arrow_radius() -> float:
	if _touch == null or _touch.is_one_handed:
		return ENEMY_RADIUS
	var center: Vector2 = size / 2.0
	var room: float = minf(center.distance_to(_touch.launch_center) - _touch.launch_radius,
			center.distance_to(_touch.absorb_center) - _touch.absorb_radius)
	return clampf(room - ARROW_REACH, HURT_RADIUS + HURT_WIDTH, ENEMY_RADIUS)


## The round sign of the generator is seen.
func is_calling() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return station != null and station.is_hungry() and camera != null and not _is_seen(camera, station.generator.global_position + Generator.PIVOT)


## The controls that there are, as DialogueScript.hint() names them.
func controls() -> String:
	return Settings.data.controls(_touch != null)


func _process(delta: float) -> void:
	if not visible:
		return
	_banner_time = maxf(_banner_time - delta, 0.0)
	_gain_time = maxf(_gain_time - delta, 0.0)
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	if not _note.is_empty() and not is_announcing() and not barks.is_busy():
		announce("", _note, NOTE_SECONDS)
		_note = ""
	var health: float = session.health.current
	_health.text = str(ceili(health))
	_ghost = maxf(move_toward(_ghost, 0.0, GHOST_RATE * delta), health / HealthModel.MAX)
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
		_wave.text = Texts.of("hud.wave", {"wave": session.director.wave})
		_score.text = str(session.score.score)
		_multiplier.text = "×%d" % multiplier
	if _boss_name.visible and not is_instance_valid(_boss):
		show_boss(null)
	_overload.visible = vortex.model.load_ratio() > 1.0
	_fade(_notice, _banner_time)
	_fade(_gain, _gain_time)
	_refresh_layers()


func _refresh_layers() -> void:
	var bars: Array = [_health_ratio(), _ghost, _is_health_low, _is_mirrored, _area.get_rect(), _boss_top, _boss_color,
			_boss.health / _boss.max_health if _boss_name.visible else 0.0, _boss_name.visible,
			_score.get_minimum_size().x if _score.visible else 0.0, _multiplier.visible]
	if bars != _seen_bars:
		_seen_bars = bars
		queue_redraw()
	var model: VortexModel = vortex.model
	var charge: Vector2 = Vector2(model.load_ratio(), model.overload_progress())
	if charge != _seen_load:
		_seen_load = charge
		_crosshair.queue_redraw()
	_arrows.queue_redraw()


func _health_ratio() -> float:
	return session.health.current / HealthModel.MAX


func _add_layer(draws: Callable) -> Control:
	var layer: Control = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(draws)
	return layer


func _draw() -> void:
	# Waiting for a place that is being loaded, the engine draws before this is ready.
	if not is_node_ready():
		return
	_draw_health_bar()
	if _boss_name.visible and is_instance_valid(_boss):
		var at: Vector2 = Vector2((_area.size.x - BOSS_BAR_SIZE.x) / 2.0, _boss_top)
		_draw_backing(Rect2(at - Vector2(2, 2), BOSS_BAR_SIZE + Vector2(4, 32)))
		_draw_bar(Rect2(_area.position + at, BOSS_BAR_SIZE), _boss.health / _boss.max_health, _boss_color)


func _draw_arrows() -> void:
	if not is_node_ready():
		return
	_draw_enemies()
	if is_calling():
		_draw_generator()
	if _hurt_time > 0.0 and session.hurt_cause != GameSession.HurtCause.OVERLOAD:
		_draw_hurt()


## The places are bright: white numbers need something dark behind them.
func _draw_backing(rect: Rect2) -> void:
	draw_style_box(_backing, Rect2(_area.position + rect.position, rect.size))


func _draw_health_bar() -> void:
	var x: float = _area.size.x - MARGIN - BAR_SIZE.x if _is_mirrored else MARGIN
	_draw_backing(Rect2(x, MARGIN, BAR_SIZE.x, 70.0))
	if session.is_endless and _score.visible:
		var width: float = _score.get_minimum_size().x + 8.0
		_draw_backing(Rect2((_area.size.x - width) / 2.0, 12.0, width, 92.0 if _multiplier.visible else 54.0))
	var color: Color = NeonTheme.ALERT if _is_health_low else NeonTheme.CYAN
	_draw_bar(Rect2(_area.position + Vector2(x, MARGIN), BAR_SIZE), _health_ratio(), color, _ghost)
	var sign_x: float = x + BAR_SIZE.x - SIGN_SIZE - 4.0 if _is_mirrored else x + SIGN_SIZE + 4.0
	_draw_sign(_area.position + Vector2(sign_x, ROW_TOP + 27.0), color)


## A cross, or a warning when there is little left: the color alone does not tell it.
func _draw_sign(at: Vector2, color: Color) -> void:
	if _is_health_low:
		var triangle: PackedVector2Array = [at + Vector2(0, -1.05) * SIGN_SIZE, at + Vector2(1.1, 0.85) * SIGN_SIZE,
				at + Vector2(-1.1, 0.85) * SIGN_SIZE]
		draw_colored_polygon(triangle, color)
		draw_line(at + Vector2(0, -6), at + Vector2(0, 3), NeonTheme.INK, 3.5)
		draw_line(at + Vector2(0, 5.5), at + Vector2(0, 9), NeonTheme.INK, 3.5)
		return
	draw_rect(Rect2(at - Vector2(1.0, 0.34) * SIGN_SIZE, Vector2(2.0, 0.68) * SIGN_SIZE), color)
	draw_rect(Rect2(at - Vector2(0.34, 1.0) * SIGN_SIZE, Vector2(0.68, 2.0) * SIGN_SIZE), color)


## In ten parts, so that it can be read at a glance, each one a small lamp. What the last blow
## took away, up to ghost, keeps a white line for a moment.
func _draw_bar(bar: Rect2, ratio: float, color: Color, ghost: float = 0.0) -> void:
	var lit: float = clampf(ratio, 0.0, 1.0)
	if lit > 0.0:
		var middle: float = bar.get_center().y
		NeonDraw.halo(get_canvas_item(), [Vector2(bar.position.x + 6.0, middle),
				Vector2(bar.position.x + maxf(bar.size.x * lit - 6.0, 7.0), middle)], Color(color, 0.5), bar.size.y * 1.5)
	var points: PackedVector2Array = []
	var colors: PackedColorArray = []
	var width: float = bar.size.x / BAR_PARTS
	for i: int in BAR_PARTS:
		var from: float = bar.position.x + width * i
		_add_lamp(points, colors, bar, from, width - BAR_GAP, Color(NeonTheme.INK, 0.88), 2.0)
		_add_lamp(points, colors, bar, from, width - BAR_GAP, Color(color, 0.16))
		var white: float = clampf(ghost * BAR_PARTS - i, 0.0, 1.0)
		var full: float = clampf(lit * BAR_PARTS - i, 0.0, 1.0)
		if white > full:
			_add_lamp(points, colors, bar, from, (width - BAR_GAP) * white, Color(1.0, 1.0, 1.0, 0.75), 0.0, GHOST_HEIGHT)
		if full > 0.0:
			_add_lamp(points, colors, bar, from, (width - BAR_GAP) * full, color)
	var indices: PackedInt32Array = []
	for i: int in range(0, points.size(), 4):
		indices.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	# All of them in one go: apart, each one would be a draw call.
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


## Lighter at the top, like a lit glass. grown: how much it sticks out. height: of the whole lamp, from its foot.
func _add_lamp(points: PackedVector2Array, colors: PackedColorArray, bar: Rect2, x: float, width: float, color: Color,
		grown: float = 0.0, height: float = 1.0) -> void:
	var slant: float = BAR_SLANT * height
	var top: float = bar.end.y - bar.size.y * height - grown
	var bottom: float = bar.end.y + grown
	var light: Color = color.lerp(Color(1.0, 1.0, 1.0, color.a), 0.45) if grown <= 0.0 else color
	points.append_array([Vector2(x + slant - grown, top), Vector2(x + slant + width + grown, top),
			Vector2(x + width + grown, bottom), Vector2(x - grown, bottom)])
	colors.append_array([light, light, color, color])


## The ring fills up with the load. Overloaded, it turns red and shows the time left.
func _draw_crosshair() -> void:
	if not is_node_ready():
		return
	var center: Vector2 = size / 2.0
	_crosshair.draw_circle(center, 5.0, Color(NeonTheme.INK, 0.7))
	_crosshair.draw_circle(center, 3.0, Color.WHITE)
	var model: VortexModel = vortex.model
	_crosshair.draw_arc(center, LOAD_RADIUS, 0.0, TAU, 64, Color(NeonTheme.INK, 0.42), 9.0, true)
	_crosshair.draw_arc(center, LOAD_RADIUS, 0.0, TAU, 64, Color(NeonTheme.TEXT, 0.34), 2.5, true)
	for i: int in 4:
		var way: Vector2 = Vector2.from_angle(i * PI / 2.0)
		_crosshair.draw_line(center + way * (LOAD_RADIUS + 7.0), center + way * (LOAD_RADIUS + 14.0), Color(NeonTheme.TEXT, 0.75), 2.5, true)
	if model.load_ratio() > 1.0:
		_crosshair.draw_arc(center, LOAD_RADIUS, 0.0, TAU, 64, Color(NeonTheme.ALERT, 0.45), 9.0, true)
		_draw_ring_part(center, 1.0 - model.overload_progress(), NeonTheme.ALERT, NeonTheme.ALERT, 11.0)
	elif model.load_mass() > 0.0:
		_draw_ring_part(center, model.load_ratio(), NeonTheme.VIOLET, NeonTheme.MAGENTA, 7.0)


## Clockwise from the top, from one color to the other one of a whole turn, with a bright end.
func _draw_ring_part(center: Vector2, ratio: float, from: Color, to: Color, width: float) -> void:
	if ratio <= 0.0:
		return
	var reach: float = TAU * ratio
	var path: PackedVector2Array = NeonDraw.arc(center, LOAD_RADIUS, -PI / 2.0, -PI / 2.0 + reach, 3 + ceili(45.0 * ratio))
	var colors: PackedColorArray = []
	for i: int in path.size():
		colors.append(from.lerp(to, ratio * i / (path.size() - 1)))
	_crosshair.draw_arc(center, LOAD_RADIUS, -PI / 2.0, -PI / 2.0 + reach, 64, Color(colors[-1], 0.16), width * 3.0, true)
	_crosshair.draw_arc(center, LOAD_RADIUS, -PI / 2.0, -PI / 2.0 + reach, 64, Color(colors[-1], 0.2), width * 1.9, true)
	_crosshair.draw_polyline_colors(path, colors, width, true)
	_crosshair.draw_circle(path[-1], width * 0.75, colors[-1].lerp(Color.WHITE, 0.6), true, -1.0, true)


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
			# One that has just come from there is seen to be new.
			_draw_arrow(enemy.global_position, radius, 1.5 if is_charging else lerpf(1.0, NEW_ARROW, minf(enemy.grace, 1.0)),
					NeonTheme.DANGER if is_charging else NeonTheme.TEXT)
	if goal.is_finite() and not _is_seen(camera, goal):
		_draw_arrow(goal, radius, 1.5, NeonTheme.CYAN)


func _is_seen(camera: Camera3D, at: Vector3) -> bool:
	return not camera.is_position_behind(at) and Rect2(Vector2.ZERO, size).has_point(camera.unproject_position(at))


func _draw_arrow(at: Vector3, radius: float, scale_up: float, color: Color) -> void:
	var out: Vector2 = _radar_direction(at)
	var tip: Vector2 = size / 2.0 + out * radius
	var side: Vector2 = out.orthogonal()
	# A dart: its notch tells the way better than a triangle.
	var arrow: PackedVector2Array = [tip + out * 34.0 * scale_up, tip + (side * 18.0 - out * 10.0) * scale_up,
			tip + out * 2.0 * scale_up, tip - (side * 18.0 + out * 10.0) * scale_up]
	NeonDraw.halo(_arrows.get_canvas_item(), arrow, Color(color, 0.4), 13.0 * scale_up, true)
	NeonDraw.line(_arrows.get_canvas_item(), arrow, Color(NeonTheme.INK, 0.9), 6.0, true)
	_arrows.draw_colored_polygon(arrow, color)


## Round and amber, as the circle around it, so that nobody takes it for an enemy. Its rim is what it has.
func _draw_generator() -> void:
	var at: Vector2 = size / 2.0 + _radar_direction(station.generator.global_position) * (arrow_radius() + SIGN_REACH)
	var charge: float = station.grid.charge(station.place)
	_arrows.draw_circle(at, SIGN_REACH + 4.0, Color(NeonTheme.INK, 0.75), true, -1.0, true)
	_arrows.draw_arc(at, SIGN_REACH, 0.0, TAU, 40, Color(Generator.FEED_COLOR, 0.35), 4.0, true)
	if charge > 0.0:
		_arrows.draw_arc(at, SIGN_REACH, -PI / 2.0, -PI / 2.0 + TAU * charge, 40, Generator.FEED_COLOR, 4.0, true)
	var bolt: PackedVector2Array = []
	for point: Vector2 in BOLT:
		bolt.append(at + point * SIGN_REACH)
	_arrows.draw_colored_polygon(bolt, Generator.FEED_COLOR)


## A thick arc on the side the shot came from.
func _draw_hurt() -> void:
	var angle: float = _radar_direction(session.hurt_from).angle()
	var color: Color = Color(NeonTheme.DANGER, minf(_hurt_time / HURT_SECONDS * 1.5, 1.0))
	_arrows.draw_arc(size / 2.0, HURT_RADIUS, angle - 0.5, angle + 0.5, 24, Color(color, color.a * 0.3), HURT_WIDTH * 1.9, true)
	_arrows.draw_arc(size / 2.0, HURT_RADIUS, angle - 0.45, angle + 0.45, 24, color, HURT_WIDTH, true)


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
	var plate: NeonPlate = NeonTheme.panel(NeonTheme.CYAN, Color(NeonTheme.PANEL, 0.72))
	plate.content_margin_left = NOTICE_SIDE
	plate.content_margin_right = NOTICE_SIDE
	plate.content_margin_top = 3.0
	plate.content_margin_bottom = 3.0
	_notice.add_theme_stylebox_override(&"panel", plate)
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


## The dark behind a text. It has no edges: it only takes light away from the place there.
static func _create_backing(side: float, above: float) -> StyleBoxFlat:
	var backing: StyleBoxFlat = StyleBoxFlat.new()
	backing.bg_color = Color(BACKING_COLOR, 0.5)
	backing.set_corner_radius_all(14)
	backing.shadow_color = Color(BACKING_COLOR, 0.38)
	backing.shadow_size = 26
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
	_gain.text = "hud.double" if count == 2 else "hud.triple" if count == 3 else Texts.of("hud.many", {"count": count})
	_gain_time = GAIN_SECONDS


func _on_player_hurt(_amount: float) -> void:
	_hurt_time = HURT_SECONDS


func _on_wave_started(n: int) -> void:
	var hint: String = FIRST_HINT_ONE_HAND if Settings.data.is_one_handed() else FIRST_HINT
	announce(Texts.of("hud.wave", {"wave": n}), hint if n == 1 else "",
			HINT_SECONDS if n == 1 else BANNER_SECONDS)


func _on_restarted() -> void:
	_ghost = 0.0
	_gain_time = 0.0
	_hurt_time = 0.0
	_banner_time = 0.0
	goal = Vector3.INF
	barks.clear()
	objective.hide()
	show_boss(null)
	set_status("")
