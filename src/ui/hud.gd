class_name Hud
extends Control
## What the player needs to know during the game. The numbers sit in the upper
## corners, away from the thumbs; what is urgent, around the crosshair.

const MARGIN: float = 26.0
const BAR_SIZE: Vector2 = Vector2(330, 24)
const LOW_HEALTH: float = 30.0

const LOAD_RADIUS: float = 46.0
## The marks of where a hit came from, and of the drones out of sight.
const HURT_RADIUS: float = 126.0
const HURT_WIDTH: float = 18.0
const DRONE_RADIUS: float = 225.0
## From the ring of the arrows to the tip of the largest one.
const ARROW_REACH: float = 51.0
const HURT_SECONDS: float = 1.2
const BANNER_SECONDS: float = 2.2
const GAIN_SECONDS: float = 0.9

@export var session: GameSession
@export var player: Player
@export var vortex: Vortex

## Only for touch: with a mouse there is no pointer to press it with.
var pause_button: NeonButton

var _area: SafeArea
var _touch: TouchInput
var _is_health_low: bool = false
var _health: Label
var _wave: Label
var _score: Label
var _multiplier: Label
var _banner: Label
var _hint: Label
var _gain: Label
var _overload: Label
var _banner_time: float = 0.0
var _gain_time: float = 0.0
var _hurt_time: float = 0.0


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area = SafeArea.new()
	add_child(_area)
	_health = _add_label(30, HORIZONTAL_ALIGNMENT_LEFT, MARGIN + BAR_SIZE.y + 2.0)
	_wave = _add_label(30, HORIZONTAL_ALIGNMENT_LEFT, MARGIN + BAR_SIZE.y + 42.0, NeonTheme.DIM_TEXT)
	_score = _add_label(60, HORIZONTAL_ALIGNMENT_CENTER, 6.0)
	_multiplier = _add_label(40, HORIZONTAL_ALIGNMENT_CENTER, 78.0, NeonTheme.GOLD)
	_banner = _add_label(50, HORIZONTAL_ALIGNMENT_CENTER, 120.0, NeonTheme.CYAN)
	_hint = _add_label(26, HORIZONTAL_ALIGNMENT_CENTER, 182.0)
	# These two follow the crosshair, in the middle of the canvas.
	_overload = NeonTheme.label("¡SOBRECARGA! LANZA", 32, NeonTheme.ALERT)
	_gain = NeonTheme.label("", 36, NeonTheme.GOLD)
	for label: Label in [_overload, _gain] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
		add_child(label)
	_place_around_center(_overload, LOAD_RADIUS + 14.0)
	_place_around_center(_gain, -LOAD_RADIUS - 58.0)

	pause_button = NeonButton.new("II")
	pause_button.custom_minimum_size = Vector2(84, 84)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.pressed.connect(session.toggle_pause)
	pause_button.hide()
	_area.add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,
			Control.PRESET_MODE_MINSIZE, roundi(MARGIN))

	session.enemy_killed.connect(_on_enemy_killed)
	session.player_hurt.connect(_on_player_hurt)
	session.wave_started.connect(_on_wave_started)
	session.restarted.connect(_on_restarted)
	session.pause_changed.connect(func(paused: bool) -> void: visible = not paused)
	session.game_over.connect(func(_points: int, _best: int) -> void: hide())


## On a phone: there is a button to pause, and others to keep clear of.
func use_touch(touch: TouchInput) -> void:
	_touch = touch
	pause_button.show()


## Radius of the ring of arrows, smaller when a touch button would be in the way.
func arrow_radius() -> float:
	if _touch == null:
		return DRONE_RADIUS
	var center: Vector2 = size / 2.0
	var room: float = minf(center.distance_to(_touch.launch_center) - TouchInput.LAUNCH_RADIUS,
			center.distance_to(_touch.absorb_center) - TouchInput.ABSORB_RADIUS)
	return clampf(room - ARROW_REACH, HURT_RADIUS + HURT_WIDTH, DRONE_RADIUS)


func _process(delta: float) -> void:
	if not visible:
		return
	_banner_time = maxf(_banner_time - delta, 0.0)
	_gain_time = maxf(_gain_time - delta, 0.0)
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	var health: float = session.health.current
	_health.text = "VIDA %d" % ceili(health)
	var is_low: bool = health <= LOW_HEALTH
	if is_low != _is_health_low:
		# Only then: it makes the label shape its text again.
		_is_health_low = is_low
		_health.add_theme_color_override(&"font_color", NeonTheme.ALERT if is_low else NeonTheme.TEXT)
	_wave.text = "OLEADA %d" % session.director.wave
	_score.text = str(session.score.score)
	var multiplier: int = session.score.multiplier()
	_multiplier.text = "×%d" % multiplier
	_multiplier.visible = multiplier > 1
	_overload.visible = vortex.model.load_ratio() > 1.0
	_fade(_banner, _banner_time)
	_fade(_hint, _banner_time)
	_fade(_gain, _gain_time)
	queue_redraw()


func _draw() -> void:
	_draw_health_bar()
	_draw_crosshair()
	_draw_drones()
	if _hurt_time > 0.0 and session.hurt_cause == GameSession.HurtCause.SHOT:
		_draw_hurt()


func _draw_health_bar() -> void:
	var bar: Rect2 = Rect2(_area.position + Vector2.ONE * MARGIN, BAR_SIZE)
	var ratio: float = session.health.current / HealthModel.MAX
	var color: Color = NeonTheme.ALERT if _is_health_low else NeonTheme.CYAN
	draw_rect(bar.grow(4.0), Color(NeonTheme.INK, 0.75))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), color)
	# What the last hit took away stays white for a moment.
	if _hurt_time > 0.0:
		draw_rect(bar.grow(4.0), Color(1, 1, 1, _hurt_time / HURT_SECONDS), false, 4.0)
	else:
		draw_rect(bar.grow(4.0), Color(color, 0.6), false, 2.0)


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


## An arrow for each drone out of sight, as on a radar: up is ahead, down is behind.
func _draw_drones() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var radius: float = arrow_radius()
	var view: Rect2 = Rect2(Vector2.ZERO, size)
	for drone: Drone in session.drones:
		var at: Vector3 = drone.global_position
		if not camera.is_position_behind(at) and view.has_point(camera.unproject_position(at)):
			continue
		var out: Vector2 = _radar_direction(at)
		var tip: Vector2 = size / 2.0 + out * radius
		var side: Vector2 = out.orthogonal()
		var scale_up: float = 1.5 if drone.is_charging() else 1.0
		var arrow: PackedVector2Array = [tip + out * 34.0 * scale_up,
				tip + (side * 17.0 - out * 8.0) * scale_up, tip - (side * 17.0 + out * 8.0) * scale_up]
		# About to shoot.
		draw_colored_polygon(arrow, NeonTheme.DANGER if drone.is_charging() else NeonTheme.TEXT)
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
	var label: Label = NeonTheme.label("", font_size, color)
	label.horizontal_alignment = alignment
	_area.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = MARGIN
	label.offset_right = -MARGIN
	label.offset_top = y
	return label


func _place_around_center(label: Label, y: float) -> void:
	label.offset_top = y
	label.offset_bottom = y


func _fade(label: Label, time_left: float) -> void:
	label.visible = time_left > 0.0
	label.modulate.a = minf(time_left * 3.0, 1.0)


func _on_enemy_killed(_position: Vector3, gained: int, _last_of_wave: bool) -> void:
	_gain.text = "+%d" % gained
	_gain_time = GAIN_SECONDS


func _on_player_hurt(_amount: float) -> void:
	_hurt_time = HURT_SECONDS


func _on_wave_started(n: int) -> void:
	_banner.text = "OLEADA %d" % n
	_hint.text = "Absorbe chatarra y lánzala contra los drones" if n == 1 else ""
	_banner_time = BANNER_SECONDS * (1.6 if n == 1 else 1.0)


func _on_restarted() -> void:
	_gain_time = 0.0
	_hurt_time = 0.0
	show()
