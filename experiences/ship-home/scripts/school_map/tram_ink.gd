# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Frozen survey of the service. No carriage scenes, clocks or fare actions.
const Survey = preload("../city_transit/threshold.gd")
const Line = preload("../city_transit/line.gd")
const W = preload("words.gd")
const P = preload("../world_paper.gd")
const Plan = preload("../nearshore/plan.gd")
const VIOLET := Color("64418b")
const LIGHT := Color("fff5e7")
var stops := Survey.stops()
var runs: Array[PackedVector2Array] = []
var lengths: Array[PackedFloat32Array] = []
var arrows: Array[PackedVector2Array] = []
var lifts := PackedVector2Array()


func prepare(plan: Plan) -> void:
	if not runs.is_empty():
		return
	# Exactly the same rounded polygons as Transit.route(). Keep each
	# departure in service order, including the tail-first return to 01.
	var service := Line.new(stops)
	for i in stops.size():
		var path := PackedVector2Array()
		var distance := PackedFloat32Array()
		for v: Vector3 in service.spans[i].track:
			var point := plan.project(v)
			var d := 0. if path.is_empty() else distance[-1] + path[-1].distance_to(point)
			path.append(point)
			distance.append(d)
		runs.append(path)
		lengths.append(distance)
		lifts.append(plan.project(stops[i].point))
		lifts.append(path[0])


# Always point along the timetable, even on the two reversing approaches.
# Slide the chevron within its interval to clear callouts and the walker.
func reserve(occupied: Array[Rect2]) -> void:
	if arrows.is_empty():
		return
	var first := arrows.front() as PackedVector2Array
	var other := -1
	var gap := 42.*42.
	for i in range(1,arrows.size()):
		var separation := first[1].distance_squared_to(arrows[i][1])
		if separation>gap:
			gap = separation
			other = i
	if other>=0:
		arrows[1] = arrows[other]
	arrows.resize(2 if other>=0 else 1)
	for points in arrows:
		var bounds := Rect2(points[0],Vector2.ZERO).expand(points[1]).expand(points[2])
		occupied.append(bounds.grow(3.))

func arrange(frame: Transform2D, field: Rect2, occupied: Array[Rect2]) -> void:
	arrows.clear()
	var clear := field.grow(-9.)
	var scale := frame.x.length()
	var used: Array[Rect2] = occupied.duplicate()
	for i in runs.size():
		var track := runs[i]
		var distances := lengths[i]
		var count := maxi(1,roundi(distances[-1]*scale / 79.))
		var step := distances[-1] / count
		for j in count:
			for shift: float in [0.,-.21,.21,-.37,.37]:
				var s := (j + .5 + shift) * step
				var k := clampi(distances.bsearch(s), 1, track.size()-1)
				var a := frame * track[k-1]
				var b := frame * track[k]
				var u := (s-distances[k-1]) / maxf(.00001,distances[k]-distances[k-1])
				var p := a.lerp(b,u)
				if not clear.has_point(p) or obscured(p,used):
					continue
				var dir := a.direction_to(b)
				var wing := dir.orthogonal()*4.3
				arrows.append(PackedVector2Array([p-dir*4.3+wing,p+dir*2.8,p-dir*4.3-wing]))
				used.append(Rect2(p,Vector2.ZERO).grow(13.))
				break


static func obscured(p: Vector2, used: Array[Rect2]) -> bool:
	for box: Rect2 in used:
		if box.grow(8.5).has_point(p):
			return true
	return false


func draw(c: Control, frame: Transform2D, whole: bool) -> void:
	var width := (2.75 if whole else 3.7) / frame.x.length()
	c.draw_set_transform_matrix(frame)
	for path: PackedVector2Array in runs:
		c.draw_polyline(path,LIGHT,width*1.82,true)
	for path: PackedVector2Array in runs:
		c.draw_polyline(path,VIOLET,width,true)
	c.draw_multiline(lifts,VIOLET,width,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	for arrow: PackedVector2Array in arrows:
		c.draw_polyline(arrow,LIGHT,5.,true)
		c.draw_polyline(arrow,VIOLET,2.7,true)


static func station(c: Control, p: Vector2, r: float, number: int, chosen: bool, hot: bool) -> void:
	c.draw_circle(p,r,LIGHT,true,-1.,true)
	c.draw_circle(p,r-1.35,VIOLET,true,-1.,true)
	if r >= 10.:
		W.Card.caption(c,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.),str(number),P.SUN if chosen else LIGHT,16)
	else:
		c.draw_circle(p,r*.43,P.SUN if chosen else LIGHT,true,-1.,true)
	if hot:
		c.draw_arc(p,r-.95,0,TAU,24,P.HONEY,2.1,true)


# A miniature of the double-ended coach and one sampled direction mark.
# The same six translations are already on the actual call stations.
static func legend(c: Control, box: Rect2) -> void:
	P.pill(c,box,Color(P.CREAM,.96),Color(VIOLET,.48),1)
	var p := Vector2(box.position.x+20., box.get_center().y)
	var body := Rect2(p-Vector2(11.,9.),Vector2(22.,17.))
	c.draw_style_box(P.frame(VIOLET,Color.TRANSPARENT,0,0,6,0),body)
	for s: float in [-1.,1.]:
		c.draw_rect(Rect2(p+Vector2(4.1*s-3.,-5.5),Vector2(6.,6.)),LIGHT)
		c.draw_circle(p+Vector2(6.*s,4.6),1.5,P.SUN,true,-1.,true)
	c.draw_line(p+Vector2(-7,10.6),p+Vector2(7,10.6),VIOLET,1.5,true)
	var tip := Vector2(box.end.x-17.,p.y)
	c.draw_line(tip-Vector2(18,0),tip+Vector2(5,0),VIOLET,3.4,true)
	c.draw_polyline(PackedVector2Array([tip-Vector2(3,5),tip+Vector2(4,0),tip-Vector2(3,-5)]),VIOLET,2.6,true)
	station(c,tip-Vector2(19,0),6.,0,false,false)
	W.Card.caption(c,box.grow_individual(-34.,0.,-44.,0.),W.L.t("City tram","city-transit"),VIOLET,17)
