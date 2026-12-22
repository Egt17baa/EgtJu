class_name Place
extends Node3D
## Where the game happens. The rest of the game knows a place only through this, so
## that the levels of the campaign can be swapped. The floor is at y = 0.

## Free space that random_point() leaves around the obstacles, unless told otherwise.
const OBSTACLE_CLEARANCE: float = 1.0

var environment: Environment


## The place for each level of the story. This is the only function that knows which
## ones exist: until they do, everything happens on the rooftop.
static func create(_level: StringName) -> Place:
	return Arena.new()


## Two levels with the same name here are the same place.
static func resolve(_level: StringName) -> StringName:
	return &"rooftop"


## Where the player appears, and where they look.
func player_start() -> Transform3D:
	return Transform3D.IDENTITY


## A point on the floor where something can stand, at least clearance metres away from
## the obstacles and margin metres from the edge.
func random_point(_rng: RandomNumberGenerator, _margin: float,
		_clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	return Vector3.ZERO


## If something at that point can be reached, or at least seen.
func is_inside(point: Vector3) -> bool:
	return point.y > -0.5


## The view of the camera for a shot of the story. Transform3D.IDENTITY if this place
## has none with that name: then the cutscene makes one up.
func shot(_id: StringName) -> Transform3D:
	return Transform3D.IDENTITY


func apply_quality(quality: SettingsData.Quality) -> void:
	var is_low: bool = quality == SettingsData.Quality.LOW
	environment.glow_enabled = not is_low
	environment.fog_enabled = not is_low
	environment.glow_intensity = 1.0 if quality == SettingsData.Quality.HIGH else 0.85
