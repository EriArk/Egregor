# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Indexed triangles in room coordinates. Keep the same winding and seam
## vertices for the rendered faces, motor and the spring-arm sphere.
var points := PackedVector3Array()
var tags := PackedVector2Array()
var wash := PackedVector2Array()
var indices := PackedInt32Array()
var solid := PackedVector3Array()


func vertex(p: Vector3, tag: Vector2, paint := Vector2(1., 0.)) -> int:
	points.append(p)
	tags.append(tag)
	wash.append(paint)
	return points.size() - 1


func triangle(a: int, b: int, c: int, contact: bool) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)
	if contact:
		solid.append(points[a])
		solid.append(points[b])
		solid.append(points[c])


func quad(a: int, b: int, c: int, d: int, contact: bool) -> void:
	triangle(a, b, c, contact)
	triangle(c, d, a, contact)


func join(ring: int, next: int, size: int, contact: bool) -> void:
	for j in size:
		var k := (j + 1) % size
		quad(ring + j, next + j, next + k, ring + k, contact)


func mount(parent: Node3D, title: String, material: ShaderMaterial) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV] = tags
	arrays[Mesh.ARRAY_TEX_UV2] = wash
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


func enclose(parent: Node3D, layer: int) -> void:
	var shell := StaticBody3D.new()
	shell.name = "Bedrock"
	shell.collision_layer = layer
	shell.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	var volume := CollisionShape3D.new()
	volume.shape = shape
	shell.add_child(volume)
	parent.add_child(shell)
