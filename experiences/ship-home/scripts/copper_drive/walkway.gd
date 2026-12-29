# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## Level approach court, inclined side walks, landings and observation bridge.
## The spans are exported with the stonework. The upper span overlaps the
## lower one in plan, so a horizontal hull alone would accept falls.

var _spans := PackedFloat32Array()


func build(deck: ArrayMesh, layer: int) -> void:
	name = "Gallery"
	collision_layer = layer
	collision_mask = 0
	_spans = deck.get_meta("floors")
	var shell := PackedVector3Array()
	for i in range(0,_spans.size(),6):
		var x0 := _spans[i]
		var x1 := _spans[i+1]
		var a := Vector3(x0,_spans[i+4],_spans[i+2])
		var d := Vector3(x0,_spans[i+5],_spans[i+3])
		var width := Vector3.RIGHT * (x1-x0)
		_face(shell,a,a+width,d+width,d)
		if a.y > 0.:
			var under := Vector3.DOWN * .44
			_face(shell,a+under,d+under,d+width+under,a+width+under)
			for edge in [a,d]:
				_face(shell,edge,edge+width,edge+width+under,edge+under)
	var stops: PackedFloat32Array = deck.get_meta("stops")
	for i in range(0,stops.size(),7):
		var a := Vector3(stops[i],stops[i+1],stops[i+2])
		var b := Vector3(stops[i+3],stops[i+4],stops[i+5])
		var rise := Vector3.UP * stops[i+6]
		_face(shell,a,b,b+rise,a+rise)
	var liner := ConcavePolygonShape3D.new()
	liner.backface_collision = true
	liner.set_faces(shell)
	_place(liner,Vector3.ZERO)
	var blocks: PackedFloat32Array = deck.get_meta("blocks")
	for i in range(0,blocks.size(),6):
		var block := BoxShape3D.new()
		block.size = Vector3(blocks[i+3],blocks[i+4],blocks[i+5])
		_place(block,Vector3(blocks[i],blocks[i+1],blocks[i+2]))


func _place(shape: Shape3D, where: Vector3) -> void:
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.position = where
	add_child(solid)


func _face(shell: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	shell.append_array(PackedVector3Array([a,b,c,c,d,a]))


func contains(at: Vector3) -> bool:
	if not at.is_finite():
		return false
	for i in range(0,_spans.size(),6):
		if at.x < _spans[i]-.04 or at.x > _spans[i+1]+.04:
			continue
		var z0 := _spans[i+2]
		var z1 := _spans[i+3]
		if at.z < z0-.04 or at.z > z1+.04:
			continue
		var y := lerpf(_spans[i+4],_spans[i+5],inverse_lerp(z0,z1,at.z))
		if y-.42 <= at.y and at.y <= y+4.18:
			return true
	return false
