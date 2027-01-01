class_name HitMap
extends RefCounted
## Finds the metal under a hit. What a launch touches is a simple solid around an enemy, and
## not what is seen of it: this one looks among some points of its mesh, wherever its bones
## have taken them.

const POINTS: int = 180
## Of a point, how much being behind counts against being off the line.
const DEPTH: float = 0.45

static var _maps: Dictionary[Mesh, HitMap] = {}

## In the space of the mesh, before any bone moves it.
var places: PackedVector3Array = []
## The bone that moves each one the most; -1 if none does.
var bones: PackedInt32Array = []

var _used: PackedInt32Array = []
## Where each bone has taken what was at its rest.
var _moved: Dictionary[int, Transform3D] = {}


## The one of a mesh. A simple one will do: that of its shadow.
static func of(mesh: Mesh) -> HitMap:
	if not _maps.has(mesh):
		_maps[mesh] = HitMap.new(mesh)
	return _maps[mesh]


func _init(mesh: Mesh) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var is_rigged: bool = arrays[Mesh.ARRAY_BONES] != null
	@warning_ignore("integer_division")
	var step: int = maxi(points.size() / POINTS, 1)
	for i: int in range(0, points.size(), step):
		var bone: int = -1
		if is_rigged:
			var weights: PackedFloat32Array = (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).slice(i * 4, i * 4 + 4)
			var most: int = 0
			for slot: int in 4:
				if weights[slot] > weights[most]:
					most = slot
			bone = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array)[i * 4 + most]
		places.append(points[i])
		bones.append(bone)
		if bone not in _used:
			_used.append(bone)


## Which of the points is the first that something finds there, coming that way. model: what
## draws the mesh; skeleton: null if it has none.
func find(model: Node3D, skeleton: Skeleton3D, at: Vector3, way: Vector3) -> int:
	_follow(model, skeleton)
	var best: int = 0
	var least: float = INF
	for i: int in places.size():
		var offset: Vector3 = _moved[bones[i]] * places[i] - at
		var depth: float = offset.dot(way)
		var cost: float = (offset - way * depth).length() + depth * DEPTH
		if cost < least:
			least = cost
			best = i
	return best


## Where that point is now. Only after find(), on the same moment.
func position_of(point: int) -> Vector3:
	return _moved[bones[point]] * places[point]


func _follow(model: Node3D, skeleton: Skeleton3D) -> void:
	for bone: int in _used:
		_moved[bone] = model.global_transform if bone < 0 or skeleton == null else skeleton.global_transform \
				* skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
