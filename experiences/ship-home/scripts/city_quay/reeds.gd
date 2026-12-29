# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rushes take root in the shallows. Locate each tussock on its own
## sounding, including the ones around a bend, never on the level cap.
const K = preload("yard.gd")
const Survey = K.Survey
const Brush = preload("../city_gardens/botany_mesh.gd")
const Y := Vector3.UP
const SEDGE := Color("285948")
const REED := Color("9bb947")
const TAWNY := Color("b9713c")
var k: K
var pen: Brush


func _init(kit: K) -> void:
	k = kit
	pen = Brush.new(k)


func build(pockets: Array[PackedVector3Array]) -> void:
	for pocket: PackedVector3Array in pockets:
		var limit := _ceiling(pocket)
		for p: Vector3 in pocket:
			if not k.land.planted(Survey.xz(p), .54):
				continue
			var phase := p.z * 5.8
			_tuft(p, .71 + .129 * sin(phase), phase, limit)
		k.end_piece()
	for east: bool in [true, false]:
		var marks := [85.87, 89.67, 96.35, 97.73, 102.4, 107.23] if east else [63.87, 70.19, 71.52, 80.2, 88.62, 96.57, 103.38]
		for z: float in marks:
			_pool(z, east)


func _pool(z: float, east: bool) -> void:
	var roots := PackedVector3Array()
	for i in 4:
		var row := z + (i - 1.5) * .367
		var x := k.land.water(row, east)
		if not is_finite(x):
			continue
		var phase := z + i * Brush.GOLDEN
		var p := Vector2(x + sin(phase) * .097, row)
		if not k.land.planted(p, .54):
			continue
		var y := k.land.height(p)
		if not is_finite(y) or absf(y - Survey.SEA) > .32:
			continue
		roots.append(Survey.at(p, y))
	if roots.is_empty():
		return
	var limit := _ceiling(roots)
	for i in roots.size():
		var h := (1.1 if east else .87) * (.88 + .22 * cos(i * 3.6 + z))
		_tuft(roots[i], h, z + i * Brush.GOLDEN, limit)
	k.end_piece()


# One flight envelope per clump. A single root close to the channel
# keeps the entire stand and its seed heads below datum.
static func _ceiling(roots: PackedVector3Array) -> float:
	var area := Rect2(Survey.xz(roots[0]), Vector2.ZERO)
	for p: Vector3 in roots:
		area = area.expand(Survey.xz(p))
	return .411 if Survey.raised(area.grow(.54)) else Survey.LOW


func _tuft(p: Vector3, height: float, phase: float, limit: float) -> void:
	var h := minf(height, limit - p.y)
	var foot := p - Y * .052
	var sway := Vector3(.08 * cos(p.z), 0., .127)
	var tint := REED.lerp(Color("d5b754"), .39 + .35 * sin(phase))
	k.use(K.FRAME)
	for j in 4:
		var out := Brush.direction(phase + j * Brush.GOLDEN)
		var high := h * (.54 + .126 * j)
		var reach := (out * (.37 - j * .066) + sway) + Y * high
		pen.blade(foot, reach, .047 + .006 * j, .092, SEDGE, tint)
	k.use(K.CARVING)
	var head := foot + Y * h + sway * .91
	var joint := head.lerp(foot, .21)
	pen.stem(PackedVector3Array([foot, joint]), PackedFloat32Array([.022, .014]),
			REED, 3, phase, false)
	k.rod(joint, head, .044, TAWNY, K.LEAF, .029, 4)
