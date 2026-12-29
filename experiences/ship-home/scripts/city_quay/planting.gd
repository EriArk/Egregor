# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Silver-leaved salt shrubs, low at the entry, taller in the lee of the
## wall. Leave the gaps between beds open to the water and the marker posts.
const K = preload("yard.gd")
const Survey = K.Survey
const Brush = preload("../city_gardens/botany_mesh.gd")
const Y := Vector3.UP
const FLOWERS := [Color("ffdf99"), Color("faa388"), Color("fff1da"), Color("f5bd63")]
const TIPS := [Color("89b967"), Color("8dc899"), Color("b3c85c"), Color("67ac84")]
# Easting, northing, spread. The first four frame the foot of the civic ramp.
const BEDS := [
	Vector3(-18.91, 41.89, .77), Vector3(-17.8, 42.05, .56),
	Vector3(-9.84, 41.94, .73), Vector3(-8.63, 41.78, .61),
	Vector3(-6.17, 60.67, .83), Vector3(-5.41, 61.42, .56),
	Vector3(-6.25, 64.54, .91), Vector3(-6.55, 65.9, 1.13),
	Vector3(-7.81, 66.79, .81), Vector3(-8.14, 69.73, 1.19),
	Vector3(-9.35, 70.93, .81), Vector3(-7.1, 74.62, 1.08),
	Vector3(-8.47, 75.35, .91), Vector3(-9.59, 75.8, .71),
	Vector3(-10.38, 80.62, 1.31), Vector3(-9.72, 82.35, 1.08),
	Vector3(-11.9, 85.13, 1.49), Vector3(-11.13, 87.14, 1.23),
	Vector3(-8.47, 91.7, 1.43), Vector3(-9.64, 93.31, .92),
	Vector3(-12.1, 99.57, 1.36), Vector3(-11.74, 101.32, 1.12)
]
var k: K
var pen: Brush


func _init(kit: K) -> void:
	k = kit
	pen = Brush.new(k)


func build() -> void:
	for i in BEDS.size():
		var bed: Vector3 = BEDS[i]
		var p := Vector2(bed.x, bed.y)
		if not k.land.planted(p, bed.z) or not Survey.raised(Rect2(p, Vector2.ZERO).grow(bed.z)):
			continue
		var y := k.land.height(p)
		if not is_finite(y) or y < Survey.SEA + .32:
			continue
		_bush(Survey.at(p, y - .038), bed.z, i)
		k.end_piece()


func _bush(root: Vector3, r: float, index: int) -> void:
	var phase := index * Brush.GOLDEN
	var out := Brush.direction(phase)
	var ink: Color = TIPS[index % 4]
	var deep := Color("185744").lerp(ink, .11)
	var bright: Color = FLOWERS[(index + 2) % 4]
	var height := .54 + .16 * sin(phase * 1.62)
	var heart := root + out * (.136 * r) + Y * (.45 * r * height)
	var tips := pen.spray(heart, out, Vector3(.66, height, .614) * r, deep, ink, phase, 6, -.094)
	pen.spray(root - out * (.42 * r) + Y * (.132 * r), -out,
			Vector3(.411, .338, .478) * r, deep, ink.lerp(Brush.TIPS, .28), phase + 1., 5, .09)
	# Salt grass in the skirt. The flower faces follow actual canopy tips.
	for i in 5:
		var dir := Brush.direction(phase - i * Brush.GOLDEN)
		var rise := .19 + .17 * sin(phase + i * 4.3)
		pen.blade(root, (dir * .947 + Y * rise) * r, .099 * r, .23 * r, deep, Brush.TIPS)
	for j in 4:
		var tip := tips[(index + 5 * j) % tips.size()]
		var axis := (tip - heart).slide(Y).normalized()
		var normal := (axis + Y * 1.17).normalized()
		var size := minf(.135, r * (.148 - .013 * j))
		pen.bloom(tip, normal, size, bright, K.STRAW, phase + j, 4)
		k.use(K.CARVING)
		pen.blade(tip, (axis + Y * .29) * size, size * .36, size * .31, deep, ink)
