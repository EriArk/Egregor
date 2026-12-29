# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Broad, clipped parterres around the council lawn. The bare strip down
## the middle continues to the carriage toe. Only soft foliage, no edging
## or contacts on the apron. The same cut runs along the higher east walk.
const K = preload("yard.gd")
const Survey = K.Survey
const Brush = preload("../city_gardens/botany_mesh.gd")
const ROWS := 10
const COLS := 5
const Y := Vector3.UP
const TONES := [Color("81af55"), Color("bfbd54"), Color("51a578"), Color("a9c95b")]
var k: K
var pen: Brush


func _init(kit: K) -> void:
	k = kit
	pen = Brush.new(k)


func build() -> void:
	# Trace two unequal lobes flanking the slip, bending back under the
	# council. A low companion ribbon turns in towards the launch clock.
	_drift(Vector2(-36.57, 42.12), Vector2(-33.51, 46.67), Vector2(-35.43, 51.7), 1.71, 2)
	_drift(Vector2(-34.49, 49.13), Vector2(-32.74, 51.9), Vector2(-33.62, 55.67), .76, 3)
	_drift(Vector2(-34.77, 42.39), Vector2(-30.91, 41.68), Vector2(-25.87, 42.58), .77, 0)
	_drift(Vector2(-25.82, 41.61), Vector2(-21.78, 45.62), Vector2(-24.89, 51.56), 1.77, 0)
	_drift(Vector2(-23.93, 41.69), Vector2(-21.26, 42.04), Vector2(-19.64, 44.84), .87, 1)
	_drift(Vector2(-24.73, 49.87), Vector2(-26.98, 54.18), Vector2(-25.32, 58.42), 1.42, 2)
	_drift(Vector2(-28.51, 58.27), Vector2(-27.42, 55.82), Vector2(-26.07, 56.72), .77, 1)
	# The upright planting on the public side has a lower flowing skirt.
	_drift(Vector2(-6.23, 63.51), Vector2(-5.68, 66.93), Vector2(-8.63, 70.58), .86, 3)
	_drift(Vector2(-8.44, 70.62), Vector2(-6.29, 75.71), Vector2(-9.46, 80.9), 1.46, 2)
	_drift(Vector2(-9.33, 82.27), Vector2(-12.31, 85.77), Vector2(-8.16, 92.36), 1.68, 0)


func _drift(a: Vector2, control: Vector2, b: Vector2, width: float, shade: int) -> void:
	var spots := PackedVector3Array()
	var axes := PackedVector3Array()
	var phase := a.x + b.y
	var ceiling := Survey.LOW - .081 if a.x < -16. else .074
	for row in ROWS + 1:
		var t := float(row) / ROWS
		var p := a.lerp(control, t).lerp(control.lerp(b, t), t)
		var dir := (control - a).lerp(b - control, t).normalized()
		var side := Vector2(-dir.y, dir.x)
		axes.append(Survey.at(side, 0.))
		var half := width * (.22 + .78 * sin(PI * t)) * (.94 + .091 * sin(phase + 2.1 * row))
		for col in COLS:
			var across := .5 * col - 1.
			var q := p + side * half * across
			if not k.land.planted(q, .095):
				return
			var y := k.land.height(q)
			if not is_finite(y) or y <= Survey.SEA:
				return
			var mound := (.224 + .023 * sin(q.x * 2.)) * (1. - across * across) * sin(PI * t)
			var trim := ceiling + .012 * sin(phase + .76 * row + .91 * across)
			spots.append(Survey.at(q, minf(y - .034 + mound, trim)))
	var high: Color = TONES[shade]
	var start := k.sheet.vertices.size()
	for i in spots.size():
		var row := floori(float(i) / COLS)
		var col := i % COLS
		var across := .5 * col - 1.
		var mix := (.97 - .77 * absf(across + .19)) * (.84 + .14 * sin(row * 1.6 + phase))
		var ink := Color("246345").lerp(high, mix)
		pen.vertex(spots[i], Y + axes[row] * across * .47, ink)
		if row > 0 and col > 0:
			var j := start + i
			pen.tri(j - COLS - 1, j - COLS, j - 1)
			pen.tri(j - COLS, j, j - 1)
	k.use(K.CARVING)
	for row: int in [2, 3, 5, 6, 8]:
		var foot := spots[row * COLS + 2 + (row % 2)]
		for j in 3:
			var reach := Brush.direction(phase + row + j * Brush.GOLDEN) * .145 + Y * (.058 - j * .009)
			var dye := high.lightened(.23) if j else Color("fadb89")
			pen.blade(foot, reach, .037, .019, high.darkened(.27), dye)
	k.end_piece()
