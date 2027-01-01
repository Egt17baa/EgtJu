class_name GoalPlayer
extends HandPlayer
## Plays what is walked in the story with one hand, as HandPlayer: it goes where the game says,
## leaves the red circles and, when it is told how, lets go of the glove.

const BODY: float = 0.5
const SURVEY_SECONDS: float = 0.5
## Against a corner that is between two of the points that it looks at: seconds until it notices, and
## for how long it goes round it, to one side and to the other in turns.
const STILL_SECONDS: float = 0.4
const ROUND_SECONDS: float = 0.5

var hud: Hud
var marks: Marks
## If not, it stays in the circle whatever comes.
var dodges: bool = true

## Where a person fits, which is more than where a robot does.
var _ground: WalkGrid
var _place: Place
## Since it last looked at the ground around: in some places it changes from one step to the next.
var _surveyed: float = 0.0
var _still: float = 0.0
var _side: float = 1.0


func poll(delta: float) -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	_time += delta
	if hud.goal.is_finite():
		_surveyed += delta
		if _place != session.arena or (_surveyed > SURVEY_SECONDS and not _knows(player.global_position)):
			_place = session.arena
			_surveyed = 0.0
			_ground = WalkGrid.new(_place.get_world_3d().direct_space_state, player.global_position, BODY)
		var way: PackedVector3Array = _ground.path(player.global_position, hud.goal)
		var next: Vector3 = way[0] if not way.is_empty() else hud.goal
		var yaw: float = Assist.angles_to(player.global_position, next).x
		intent.move = Vector2.UP.rotated(PI + angle_difference(player.look_yaw, yaw) + _round(delta))
	intent.launch = is_told_to_launch()
	if dodges:
		_leave_circles(intent)
	return intent


## How much it turns away from its way.
func _round(delta: float) -> float:
	if player.is_carried:
		# They stand on what takes them.
		return 0.0
	var is_still: bool = Vector2(player.velocity.x, player.velocity.z).length() < 0.5
	if _still < STILL_SECONDS and not is_still:
		_still = 0.0
		return 0.0
	_still += delta
	if _still > STILL_SECONDS + ROUND_SECONDS:
		_still = 0.0
		_side = -_side
	return _side * PI / 2.0 if _still > STILL_SECONDS else 0.0


func _knows(at: Vector3) -> bool:
	return not _ground.is_empty() and _ground.nearest(at).distance_to(at * Vector3(1, 0, 1)) < 1.5


## The gesture is bright on the panel.
func is_told_to_launch() -> bool:
	if marks == null:
		return false
	var hint: Array = marks.get("_hint")
	return marks.is_active() and not hint.is_empty() and hint[1] == NeonTheme.CYAN
