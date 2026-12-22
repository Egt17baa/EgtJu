@abstract
class_name Effect
extends Node3D
## A short effect that is played again and again and never freed: when it ends it
## only hides. Its look depends only on its age, so slow motion and pauses work.

var seconds: float = 1.0
var age: float = 0.0


func _ready() -> void:
	stop()


func _process(delta: float) -> void:
	age += delta
	if age >= seconds:
		stop()
	else:
		_show_age(age / seconds)


func is_playing() -> bool:
	return visible


func stop() -> void:
	hide()
	set_process(false)


## Call it at the end of the play() of each effect.
func _start() -> void:
	age = 0.0
	show()
	set_process(true)
	_show_age(0.0)


## From 0 to 1.
@abstract func _show_age(progress: float) -> void


## A mesh as large as this can be seen, wherever its shader moves the vertices.
static func _with_bounds(instance: MeshInstance3D, radius: float) -> MeshInstance3D:
	instance.custom_aabb = AABB(Vector3.ONE * -radius, Vector3.ONE * radius * 2.0)
	return instance
