# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Cono extends MeshInstance3D
## Dibuja en el suelo lo que ve un vigilante, recortado por las paredes.

var malla := ArrayMesh.new()
var espera := 0.0
var verde := Recursos.brillo(Color(.42, .33, .1), 1.0, .16)
var rojo := Recursos.brillo(Color(.55, .06, .035), .8, .16)


func _init() -> void:
	mesh = malla
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func actualizar(dt: float, origen: Vector3, frente: Vector3, alcance: float, angulo: float, alerta: float) -> void:
	espera -= dt
	if espera > 0.0:
		return
	espera = 0.08
	var esp := get_world_3d().direct_space_state
	var v := PackedVector3Array()
	var o := Vector3(origen.x, 0.09, origen.z)
	var ojo := Vector3(origen.x, 1.4, origen.z)
	var previo := Vector3.ZERO
	var rayos := maxi(10, ceili(angulo * 2.0 / .12))      # con 180° hacen falta más para seguir las esquinas
	for i in rayos + 1:
		var d := frente.rotated(Vector3.UP, lerpf(-angulo, angulo, float(i) / rayos))
		var q := PhysicsRayQueryParameters3D.create(ojo, ojo + d * alcance, 1)
		var r := esp.intersect_ray(q)
		var f: Vector3 = r.position if r else ojo + d * alcance
		f.y = 0.09
		if i > 0:
			v.append_array([o, previo, f])
		previo = f
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	malla.clear_surfaces()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	malla.surface_set_material(0, rojo if alerta > 0.35 else verde)
	global_transform = Transform3D.IDENTITY
