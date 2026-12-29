# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original metre-scale silhouettes. Every instance shares a windrow of
## fines, a folded piece of local litter and two smaller grains.
# Root, edge, fines (alpha = looseness), flight time in seconds.
const STOCK := {
	"orchard": ["42532a", "e2f589", "ebcd8e", .32, .94],
	"autumn": ["6c1f12", "ff8a1d", "ffe0a2", .51, .98],
	"reed": ["8e5c30", "fff2bb", "c0b993", .21, 1.04],
	"fen": ["284337", "a6d994", "92afa1", .17, .78],
	"steppe": ["975529", "ffe299", "ffd28b", .53, .83],
	"ember": ["221a30", "ff8b48", "d78b68", .43, 1.09],
	"prism": ["465586", "c1f7ff", "b5d4fa", .26, .66],
}

var _points := PackedVector3Array()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()


func _sheets() -> void:
	# A film on the ground and a soft roll rising out of it. Both run
	# along the current. Nothing pivots to follow a moving camera.
	for sheet in 2:
		for i in 5:
			for j in 2:
				var p := Vector2(i * .25, j)
				_points.append(Vector3(p.x, sheet, p.y))
				_uv.append(p)
				if i and j:
					var k := _points.size() - 1
					_indices.append_array(PackedInt32Array([k-3, k-2, k-1, k-1, k-2, k]))


func _flake(kind: int, spine: Vector3, contour: Array, tones: Array) -> void:
	var start := _points.size()
	_points.append(spine)
	_uv.append(Vector2(.69, kind))
	for i in contour.size():
		_points.append(contour[i] * .001)
		_uv.append(Vector2(tones[i], kind))
		_indices.append_array(PackedInt32Array([start, start+1+i, start+1+(i+1)%contour.size()]))


func make(biome: String) -> ArrayMesh:
	_sheets()
	# Outlines in millimetres, folded about the raised spine. The first
	# fragment is the local species. UV.y identifies each separate flight.
	match biome:
		"orchard": # A winged seed with a heavy, dark nut.
			_flake(2, Vector3(-.016,.024,.004), [
				Vector3(-99,0,-7), Vector3(-66,1,-27), Vector3(-24,7,-18),
				Vector3(53,16,-48), Vector3(119,36,-11), Vector3(74,4,31),
				Vector3(-70,-2,28)], [.14,.0,.2,.72,1.,.81,.07])
		"autumn": # Curled, lobed blade.
			_flake(2, Vector3(-.009,.031,.0), [
				Vector3(-121,0,0), Vector3(-64,0,-14), Vector3(-35,14,-76),
				Vector3(29,-6,-46), Vector3(98,17,-76), Vector3(73,8,-22),
				Vector3(139,35,6), Vector3(51,-9,43), Vector3(28,18,76),
				Vector3(-57,24,48)], [.02,.21,.87,.27,.94,.37,1.,.43,.83,.29])
		"reed": # Open straw-coloured seed head.
			_flake(2, Vector3(-.014,.017,.0), [
				Vector3(-136,-10,-4), Vector3(-27,0,-23), Vector3(78,32,-44),
				Vector3(28,2,-11), Vector3(129,10,7), Vector3(41,4,15),
				Vector3(86,28,40), Vector3(-45,-8,19)], [.0,.44,.91,.74,1.,.81,1.,.24])
		"fen": # Waterlogged cup.
			_flake(2, Vector3(-.006,-.014,.0), [
				Vector3(-82,12,2), Vector3(-46,39,-61), Vector3(51,7,-58),
				Vector3(99,27,7), Vector3(36,15,52), Vector3(-35,29,57)], [.03,.45,.87,1.,.31,.12])
		"steppe": # Split blades.
			_flake(2, Vector3(.001,.017,.0), [
				Vector3(-147,-9,12), Vector3(-41,7,-18), Vector3(97,15,-42),
				Vector3(36,6,-3), Vector3(158,24,17), Vector3(-19,-3,23)], [.05,.35,.91,.44,1.,.23])
		"ember": # Charred scale with a narrow copper edge.
			_flake(2, Vector3(.008,.022,-.005), [
				Vector3(-71,5,-28), Vector3(14,2,-43), Vector3(63,17,-19),
				Vector3(48,-6,33), Vector3(-39,4,42), Vector3(-78,18,6)], [.02,.08,.24,.95,.06,.0])
		"prism": # Cleaved mineral.
			_flake(2, Vector3(-.015,.038,.014), [
				Vector3(-91,0,0), Vector3(-62,2,-41), Vector3(44,0,-30),
				Vector3(99,15,7), Vector3(64,0,36), Vector3(-32,0,38)], [.07,.51,.12,1.,.93,.3])
	_flake(3, Vector3(.004,.026,.0), [
			Vector3(-46,7,8), Vector3(17,0,-25), Vector3(45,16,5), Vector3(19,0,34)], [.02,.25,.43,.13])
	_flake(4, Vector3(.001,.019,.014), [
			Vector3(-38,-2,9), Vector3(24,1,-29), Vector3(49,0,21)], [.33,.91,.61])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
