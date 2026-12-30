# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Connect the vehicle track to a walking pass. No course or visit is
## stored here. Anyone can use the boardwalk even without a field request.
const Span = preload("span.gd")
const LOOK := 4.7
var path := PackedVector3Array()
var metres := PackedFloat32Array()
var approach := 0.
var end := 0.

func _add(p: Vector3) -> void:
	if not p.is_finite():return
	var d := 0. if path.is_empty() else p.distance_to(path[-1])
	if not path.is_empty() and d<.2:return
	path.append(p)
	metres.append(d if metres.is_empty() else metres[-1]+d)

func build(coast, terrain: Array) -> Span:
	var height := func(p: Vector2) -> float: return coast.shore_height(p,terrain[0],terrain[1],terrain[2])
	var flat := func(p: Vector2) -> Vector3: return Vector3(p.x,height.call(p),p.y)
	var apron: Vector2 = coast.PAD_FROM_CENTER
	var plot: Vector2 = apron+Vector2(coast.SURVEY_FLAT.x,coast.SURVEY_FLAT.z)
	var first := plot+Vector2(-9.20,-5.1)
	var far := Vector2(-52.,-77.7)
	# The western pocket opens towards -X. The bluff, not an interpolation
	# from the landing pad to the refuge, determines the walkable line.
	var samples := PackedVector2Array()
	var outer: float = -terrain[0]*.84
	for i in 15:
		var z := first.y-3.5-4.*i
		var beach := Span.bank(height,Vector2(outer,z),Vector2(plot.x,z),.23)
		if not beach.is_finite():return null
		samples.append(beach+Vector2.LEFT*2.9)
	var guide := PackedVector2Array([first,first+Vector2(-4.1,-.7)])
	for i in samples.size():
		var p := samples[i]
		var a := samples[maxi(0,i-1)]
		var b := samples[mini(i+1,samples.size()-1)]
		guide.append(p*.38+(a+b)*.31)
	var last := guide[-1]
	guide.append(Vector2(last.x+1.73,far.y+2.26))
	guide.append(Vector2(last.x+5.35,far.y-.28))
	var n := ceili((far.x-guide[-1].x)/4.)
	var curve_start := guide[-1]
	for k in range(1,n+1):
		var t := float(k)/n
		guide.append(curve_start.lerp(far,t)+Vector2.UP*(sin(t*PI)*.88))
	var span := Span.new()
	if not span.form(guide,height,float(coast.SURVEY_FLAT.y)+.64):return null
	# Along the verge, clear of the buggy bay, meadow landing and flag.
	_add(flat.call(apron))
	for j in range(2,55,2):
		var road: Vector3 = coast.track_point(Vector2(0,-j))
		_add(flat.call(apron+Vector2(road.x+minf(1.55,j*.25),road.z)))
	_add(flat.call(plot+Vector2(1.0,.3)))
	_add(flat.call(plot+Vector2(-4.8,-3.)))
	for i in span.axis.size():
		_add(span.axis[i])
		if i==0:approach=metres[-1]
	end=metres[-1]
	return span

func join(land_path: PackedVector3Array):
	var trip = get_script().new()
	trip.path = path.duplicate()
	trip.metres = metres.duplicate()
	trip.approach = approach
	for pos in land_path: trip._add(pos)
	trip.end = trip.metres[-1]
	return trip

func closest(at: Vector3) -> float:
	var best:=INF
	var at_m:=.0
	for i in range(1,path.size()):
		var q:=Geometry3D.get_closest_point_to_segment(at,path[i-1],path[i])
		var d:=q.distance_squared_to(at)
		if d < best:
			best=d
			at_m=metres[i-1]+path[i-1].distance_to(q)
	return clampf(at_m,.0,end)

func point(at_m: float) -> Vector3:
	var i:=clampi(metres.bsearch(at_m),1,path.size()-1)
	return path[i-1].lerp(path[i],clampf(inverse_lerp(metres[i-1],metres[i],at_m),.0,1.))

# Guide in either direction or fall back to the field's own final target.
# A visitor already on the north beach can continue directly up the trail.
func toward(at: Vector3, goal: Vector3, reading: Dictionary = {}) -> Vector3:
	if path.size()<2 or not goal.is_finite() or at.distance_squared_to(goal)<49.:return goal
	var dest:=closest(goal)
	var start:=closest(at)
	if absf(dest-start)<LOOK:return goal
	var anchor:=point(start)
	var off:=at.distance_to(anchor)
	if off>at.distance_to(goal):return goal
	reading.distance = off + absf(dest-start) + point(dest).distance_to(goal)
	return anchor if off>6. else point(move_toward(start,dest,LOOK))
