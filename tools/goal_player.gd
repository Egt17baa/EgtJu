class_name GoalPlayer
extends HandPlayer
## Plays the stretches of Marks with one hand, as HandPlayer: it goes where the game says,
## leaves the red circles and, when it is told how, lets go of the glove.

const BODY: float = 0.5

var hud: Hud
var marks: Marks
## If not, it stays in the circle whatever comes.
var dodges: bool = true

## Where a person fits, which is more than where a robot does.
var _ground: WalkGrid
var _place: Place


func poll(delta: float) -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	_time += delta
	if hud.goal.is_finite():
		if _place != session.arena:
			_place = session.arena
			_ground = WalkGrid.new(_place.get_world_3d().direct_space_state, _place.player_start().origin, BODY)
		var way: PackedVector3Array = _ground.path(player.global_position, hud.goal)
		var next: Vector3 = way[0] if not way.is_empty() else hud.goal
		var yaw: float = Assist.angles_to(player.global_position, next).x
		intent.move = Vector2.UP.rotated(PI + angle_difference(player.look_yaw, yaw))
	intent.launch = is_told_to_launch()
	if dodges:
		_leave_circles(intent)
	return intent


## The gesture is bright on the panel.
func is_told_to_launch() -> bool:
	var hint: Array = marks.get("_hint")
	return marks.is_active() and not hint.is_empty() and hint[1] == NeonTheme.CYAN
