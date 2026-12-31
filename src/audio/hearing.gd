class_name Hearing
extends RefCounted
## What reaches the ear, which is the camera, from somewhere: how far each kind of sound goes, and how dull it
## comes when there is a wall between them or no air. It is the filter that each voice of the engine already
## has for the distance, so it costs nothing.

## From how far each kind starts to fade, in metres; the rest, from ANY_REACH.
const REACH: Dictionary[StringName, float] = {
	&"explosion": 18.0, &"wreck": 18.0, &"roar": 20.0, &"robot_blast": 18.0, &"heavy_step": 18.0, &"ram": 18.0, &"gen_pulse": 20.0,
	&"gen_start": 18.0, &"thud": 11.0, &"shot_end": 10.0, &"clink": 9.0, &"whizz": 10.0, &"gen_feed": 8.0, &"gen_drop": 10.0,
	# Of the robot, which is always this far: their volume is what is heard.
	&"step_tile": 6.0, &"step_plate": 6.0, &"step_grate": 6.0, &"step_stone": 6.0, &"step_dust": 6.0, &"land": 6.0,
	&"servo_turn": 6.0, &"servo_stop": 6.0,
}
const ANY_REACH: float = 14.0
## How much is taken away, in dB, and from which pitch on, in Hz.
const WALL: Vector2 = Vector2(-15.0, 900.0)
const NO_AIR: Vector2 = Vector2(-19.0, 650.0)
const BEHIND: Vector2 = Vector2(-8.0, 2200.0)
## Whoever listens carries this with them: it comes through their own body.
const OWN_REACH: float = 2.5
## A wall this close to what sounds is what it leans on.
const LEANS: float = 1.0
## What is on the floor is heard over whatever is as low as this.
const LIFT: float = 0.6
## The engine takes no less.
const MOST_FILTER_DB: float = -80.0

static var _query: PhysicsRayQueryParameters3D = _create_query()


static func reach(kind: StringName) -> float:
	return REACH.get(kind, ANY_REACH)


## The setting of a voice that takes shelf_db away where it comes with gain_db. The engine does it twice, and in
## proportion to what the distance has already taken.
static func filter_for(shelf_db: float, gain_db: float) -> float:
	var lost: float = 1.0 - db_to_linear(gain_db)
	if shelf_db == 0.0:
		return 0.0
	return MOST_FILTER_DB if lost < 0.001 else maxf(shelf_db / (2.0 * lost), MOST_FILTER_DB)


## Null in a scene with nobody to listen.
static func ear(node: Node3D) -> Camera3D:
	return node.get_viewport().get_camera_3d() if node.is_inside_tree() else null


static func is_walled(node: Node3D, from: Vector3, at: Vector3, leans: float = LEANS) -> bool:
	_query.from = from
	_query.to = at + Vector3.UP * LIFT
	var hit: Dictionary = node.get_world_3d().direct_space_state.intersect_ray(_query)
	return not hit.is_empty() and (hit["position"] as Vector3).distance_to(_query.to) > leans


## Sets a voice as it is heard from there. part: how much of the way to it, for one that is already playing.
static func dull(voice: AudioStreamPlayer3D, from: Vector3, is_behind_wall: bool, has_air: bool, part: float = 1.0) -> void:
	var wanted: Vector2 = Vector2.ZERO
	if not has_air:
		wanted = NO_AIR
	if is_behind_wall:
		wanted = Vector2(wanted.x + WALL.x, minf(wanted.y, WALL.y) if wanted.y > 0.0 else WALL.y)
	if wanted.x < 0.0:
		# At full volume the engine takes nothing away.
		voice.max_db = minf(voice.max_db, AudioDirector.LEVEL_DB)
		voice.attenuation_filter_cutoff_hz = wanted.y
	shelve(voice, from, wanted.x, part)


static func shelve(voice: AudioStreamPlayer3D, from: Vector3, shelf_db: float, part: float = 1.0) -> void:
	var gain: float = minf(voice.volume_db + linear_to_db(voice.unit_size / maxf(from.distance_to(voice.global_position), 0.1)), voice.max_db)
	voice.attenuation_filter_db = lerpf(voice.attenuation_filter_db, filter_for(shelf_db, gain), part)


static func _create_query() -> PhysicsRayQueryParameters3D:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	query.collision_mask = Level.LAYER_WORLD
	return query
