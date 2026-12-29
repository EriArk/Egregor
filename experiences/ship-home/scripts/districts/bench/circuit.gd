# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single centreline shared by filling, moving beads and the plug at each
## valve seat. Only a continuous run of seated elbows can carry pressure.
const SOURCE := Vector2(115, 191)
const DIALS := [Vector2(267, 343), Vector2(427, 183), Vector2(587, 343)]
const SEATS := [0, 2, 0]
const RADIUS := 82.
const BEND := 29.
const INLET := Vector2(685, 245)
const RATE := 1420.
const TURN := .20
var stops := PackedFloat32Array()
var tip := 0.
var _length := PackedFloat32Array()
var _line := PackedVector2Array()
var _lit := PackedVector2Array()


func _add(p: Vector2) -> void:
	_length.append(0. if _line.is_empty() else _length[-1]+p.distance_to(_line[-1]))
	_line.append(p)


func _init() -> void:
	_add(SOURCE+Vector2(1., 1.).normalized()*66.)
	for i in DIALS.size():
		var at: Vector2 = DIALS[i]
		var side := 1. if i==1 else -1.
		_add(at+Vector2(-1., side).normalized()*RADIUS)
		stops.append(_length[-1])
		for j in 17:
			var a := lerpf(-PI*.25, PI*.25, j/16.)
			_add(at+BEND*Vector2(sin(a), (sqrt(2.)-cos(a))*side))
		_add(at+Vector2(1., side).normalized()*RADIUS)
	_add(INLET)
	stops.append(_length[-1])
	tip = stops[0]
	_fill()


func at_distance(d: float) -> Vector2:
	var k := clampi(_length.bsearch(d), 1, _line.size()-1)
	return _line[k-1].lerp(_line[k], inverse_lerp(_length[k-1], _length[k], d))


func _fill() -> void:
	_lit = _line.slice(0, _length.bsearch(tip))
	_lit.append(at_distance(tip))


func feed(positions: PackedInt32Array, ages: Array[float], dt: float) -> float:
	# A seat opening halfway through this frame can pass at most half a
	# frame of water. Intersect those limits for simultaneous rapid turns.
	var reach := tip+dt*RATE
	for i in 3:
		if positions[i]!=SEATS[i]:
			reach = minf(reach, stops[i])
			break
		if ages[i]<TURN:
			reach = minf(reach, stops[i]+RATE*maxf(0., dt-(TURN-ages[i])))
	var next := minf(stops[3], reach)
	if next != tip:
		tip = next
		_fill()
	# Only elapsed time after the front reaches the model drives it.
	return maxf(0., reach-stops[3])/RATE


func paint(c: Control, phase: float) -> void:
	c.draw_polyline(_lit, Color("097880"), 17., true)
	c.draw_polyline(_lit, Color("16debf"), 14., true)
	c.draw_polyline(_lit, Color("8affda"), 8., true)
	for i in 10:
		var d := fposmod(phase*121., 72.)+72.*i
		if d+7. >= tip or d<7.:
			continue
		var p := at_distance(d)
		var tangent := (at_distance(d+4.)-at_distance(d-4.)).normalized()
		var side := tangent.orthogonal()
		c.draw_polyline(PackedVector2Array([p-4.*tangent-5.*side, p+2.*tangent, p-4.*tangent+5.*side]),
			Color("096867"), 3., true)
		c.draw_circle(p+6.*tangent, 2.3, Color("ffffda"), true, -1., true)
