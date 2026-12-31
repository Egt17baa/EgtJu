class_name StationWeight
extends MultiMeshInstance3D
## What weighs on the enemies while the hangar works: dim arrows that sink around each one. All of them are one draw.

const COLOR: Color = Color(0.5, 0.55, 1.0)
const MOST: int = 20
const ARROWS: int = 14
const RATE: float = 1.8
## Around the body, over its own size, and the least of it.
const GROWN: float = 1.2
const LEAST: float = 0.6

var _strength: float = 0.0
var _time: float = 0.0
## Half the size of each kind of enemy, the first time that it is seen.
var _sizes: Dictionary[StringName, Vector3] = {}


func _init() -> void:
	var made: MultiMesh = MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.mesh = VfxKit.sparks(ARROWS)
	made.instance_count = MOST
	made.visible_instance_count = 0
	multimesh = made
	material_override = VfxKit.material("station_weight")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -120.0, Vector3.ONE * 240.0)
	set_instance_shader_parameter(&"color", COLOR)
	hide()


## Call it on every frame, with everybody who is there.
func press(is_on: bool, enemies: Array[Enemy], delta: float) -> void:
	_strength = move_toward(_strength, 1.0 if is_on else 0.0, RATE * delta)
	visible = _strength > 0.0
	if not visible:
		return
	_time += delta
	var count: int = 0
	for enemy: Enemy in enemies:
		if count == MOST:
			break
		if not is_instance_valid(enemy) or enemy.health <= 0.0:
			continue
		var half: Vector3 = _size_of(enemy)
		multimesh.set_instance_transform(count, Transform3D(Basis.from_scale(half), enemy.get_global_transform_interpolated().origin))
		count += 1
	multimesh.visible_instance_count = count
	set_instance_shader_parameter(&"strength", _strength)
	set_instance_shader_parameter(&"clock", _time)


func stop() -> void:
	_strength = 0.0
	hide()


func _size_of(enemy: Enemy) -> Vector3:
	if not _sizes.has(enemy.kind):
		var half: Vector3 = Vector3.ONE * LEAST
		for part: Node in enemy.find_children("*", "CollisionShape3D", true, false):
			var box: AABB = (part as CollisionShape3D).shape.get_debug_mesh().get_aabb()
			var wide: float = maxf(box.size.x, box.size.z) / 2.0 * GROWN
			half = half.max(Vector3(wide, box.size.y / 2.0, wide))
		_sizes[enemy.kind] = half
	return _sizes[enemy.kind]
