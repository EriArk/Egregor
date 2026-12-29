# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Turn the cups and shoe rail once. Add two small knuckle groups to each
## original, empty SDK hand. Nothing is constructed per identity or per frame.
const Rig := preload("res://addons/avatar/chubriki/rig.gd")
const HANDS := preload("res://addons/avatar/chubriki/parts/hands_none.res")
const Y := Vector3.UP
const X := Vector3.RIGHT
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()
var folder := OS.get_environment("GATHERING_BAKE")


func _initialize() -> void:
	if folder.is_empty() or not folder.is_absolute_path():
		printerr("Set GATHERING_BAKE to a scratch folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	_cup()
	_rail()
	_fingers()
	quit()


func _save(mesh: ArrayMesh, label: String) -> void:
	var result := ResourceSaver.save(mesh, folder.path_join(label + ".res"), ResourceSaver.FLAG_COMPRESS)
	assert(result == OK, label)
	print("GATHERING ", label, " triangles ", mesh.surface_get_array_index_len(0) / 3)


func _finish(label: String) -> void:
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = verts
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_COLOR] = colors
	surface[Mesh.ARRAY_TEX_UV] = uv
	surface[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	_save(m, label)
	verts.clear()
	normals.clear()
	colors.clear()
	uv.clear()
	indices.clear()


# Profiles are in millimetres. Duplicate rings form creases. A tiny scallop
# below the rolled lip catches raking light as a cup leaves a diner's lap.
func _turn(centre: Vector3, profile: Array, count: int, shape := 1., flute := .0) -> void:
	for k in profile.size():
		var row: Array = profile[k]
		var before: Array = profile[maxi(0, k - 1)]
		var after: Array = profile[mini(k + 1, profile.size() - 1)]
		var slope := Vector2(after[0] - before[0], after[1] - before[1]).normalized()
		for i in range(count + 1):
			var u := float(i) / count
			var a := TAU * u
			var wave := flute * (1. - smoothstep(15., 36., absf(row[1]))) if row[2] == 0 else .0
			var r: float = row[0] + wave * sin(12. * a)
			var around := Vector3(sin(a), 0., cos(a))
			var point: Vector3 = around * r + Y * float(row[1])
			var n := around * slope.y - Y * slope.x
			n -= Vector3(cos(a), 0., -sin(a)) * 12. * wave * cos(12. * a) / maxf(1., r)
			point.z *= shape
			n.z /= shape
			var p := verts.size()
			verts.append((point + centre) * .001)
			normals.append(n.normalized())
			uv.append(Vector2(u, row[1]))
			colors.append(Color(float(row[2]) / 255., float(row[3]), 0.))
			if k and i and (row[0] != before[0] or row[1] != before[1]):
				var prev := p - count - 1
				indices.append_array(PackedInt32Array([prev - 1, p - 1, prev, prev, p - 1, p]))


func _cup() -> void:
	# Stoneware, honey slip, gold lustre, warm white interior, and tea.
	_turn(Vector3.ZERO, [
		[0,-47,0,.28],[29,-47,0,.48],[31,-52,0,.53],[35,-52,0,.7],
		[36,-50,0,.82],[36,-46,0,.86],[36,-46,2,.84],[36,-43,2,.89],
		[36,-43,0,.64],[41,-40,0,.79],[46,-32,0,.87],[49,-18,0,.96],
		[50,10,0,1.],[51,29,0,1.],[53,39,0,.93],[53,40,0,.88],
		[53,40,1,.95],[55,42,1,1.],[55,45,1,1.],[55,45,2,1.],
		[54,47,2,1.],[52,48,2,1.],[50,47,2,.96],[50,47,1,.99],
		[48,45,1,.98],[48,40,1,.91],[46,25,1,.71],[46,25,3,.8],
		[46,31,3,.83],[44,30,3,.92],[39,30,3,1.],[0,30,3,1.]
	], 48, 1., .82)
	_finish("cup")


func _rail() -> void:
	# A short foot rail sits under the instep, within the chair footprint.
	for side in [-1., 1.]:
		_turn(Vector3(side * 144., 0., 0.), [
			[0,0,4,.32],[26,0,4,.49],[28,5,4,.59],[27,12,4,.83],[20,17,4,.82],
			[20,17,2,.75],[21,21,2,.97],[19,25,2,.81],[19,25,4,.65],[14,118,4,.95],
			[16,201,4,.87],[25,224,4,.93],[26,232,4,.71],[20,243,4,.63],[23,267,4,.41]
		], 12)
	_turn(Vector3.ZERO, [
		[0,263,4,.36],[164,263,4,.49],[179,270,4,.79],[179,270,2,.75],[181,273,2,.97],
		[181,275,2,.86],[181,275,4,.67],[184,281,4,.95],[183,288,4,1.],
		[177,292,4,.96],[163,292,4,.72],[153,292,4,.79],[0,292,4,.65]
	], 36, .39)
	_finish("rail")


func _fingers() -> void:
	var surface := HANDS.surface_get_arrays(0)
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = surface[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
	assert(points.size() * 4 == ids.size())
	for i in points.size():
		var wrist := ids[4 * i]
		assert(wrist in [12, 15])
		var p := points[i] - Rig.rest(wrist)
		var amount := smoothstep(.034, .054, -p.y)
		if amount <= 0.:
			continue
		var group := Rig.JOINTS.size() + (0 if wrist == 12 else 2)
		# Index leads an open gesture. The outer three fingers follow it.
		ids[4*i + 1] = group + (0 if p.z > .025 else 1)
		weights[4*i] = 1. - amount
		weights[4*i + 1] = amount
	surface[Mesh.ARRAY_BONES] = ids
	surface[Mesh.ARRAY_WEIGHTS] = weights
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	_save(m, "knuckles")
