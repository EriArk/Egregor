# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Narrow phase for local training props. The caller still owns zone, actor,
## line of sight past OTHER world objects, Action.contact and any credit.
const Plan = preload("layout.gd")
const Catalog = preload("res://scripts/armory/catalog.gd")
var screens: Array[AABB] = []


static func at_line(feet: Vector3) -> bool:
	if not feet.is_finite() or absf(feet.y-3.) > .14 or feet.x < 21.55 or feet.x > 23.15:
		return false
	for lane: String in Plan.LANES:
		var line: Vector3 = Plan.POINTS["line_"+lane]
		if absf(feet.z-line.z) <= 1.13:
			return true
	return false


# Feet stay on the front of the Near mat, in the clear central strip.
# The animated palm can extend past the firing line during the stroke.
static func at_pivot(feet: Vector3) -> bool:
	var d: Vector3 = feet-Plan.POINTS.line_near
	return at_line(feet) and d.x >= -.55 and absf(d.z) <= .25


static func _muzzle(p: Vector3) -> bool:
	return p.x >= 21.2 and p.x <= 24.5 and p.y > 3. and p.y < 5.55 and p.z > 35.5 and p.z < 44.5


static func _blocked(p: Vector3) -> Dictionary:
	return {"clear":false,"allowed":false,"position":p}


static func on_face(id: String, p: Vector3) -> bool:
	if not Plan.TARGETS.has(id) or not p.is_finite():
		return false
	var d: Vector3 = p-Plan.POINTS[id]
	var r: float = Plan.TARGETS[id].radius
	return absf(d.x) < .001 and d.y*d.y+d.z*d.z <= r*r+.00001


# Entry into a closed cylinder along +X. A shot clipping the rim or the
# back is stopped, but only the painted face can produce a practice hit.
static func _disk(a: Vector3, delta: Vector3, id: String) -> float:
	var offset: Vector3 = a-Plan.POINTS[id]
	var radius: float = Plan.TARGETS[id].radius
	var first := 0.
	var last := 1.
	if absf(delta.x) < .000001:
		if offset.x < 0. or offset.x > Plan.THICKNESS:
			return INF
	else:
		var front := -offset.x/delta.x
		var rear := (Plan.THICKNESS-offset.x)/delta.x
		first = maxf(0.,minf(front,rear))
		last = minf(1.,maxf(front,rear))
		if first > last:
			return INF
	var yz := Vector2(offset.y,offset.z)
	var slope := Vector2(delta.y,delta.z)
	var v := slope.length_squared()
	var c := yz.length_squared()-radius*radius
	if v < .0000001:
		return first if c <= 0. else INF
	var b := slope.dot(yz)
	var disc := b*b-v*c
	if disc < 0.:
		return INF
	var half := sqrt(disc)
	first = maxf(first,(-b-half)/v)
	last = minf(last,(-b+half)/v)
	return first if first <= last else INF


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return _cast(a,b,false)


func _cast(a: Vector3, b: Vector3, blade: bool) -> Dictionary:
	if not a.is_finite() or not b.is_finite() or a.distance_squared_to(b) < .00000001:
		return {}
	var delta := b-a
	var t := INF
	var id := ""
	for key: String in Plan.TARGETS:
		var entry := _disk(a,delta,key)
		if entry < t:
			t = entry
			id = key
	var end := a+delta*minf(1.,t)
	var blocked := false
	if a.y >= 3. and end.y < 3.:
		end = a+delta*((3.-a.y)/delta.y)
		blocked = true
	# Shorten at each nearer stop. The result is independent of build order.
	for box in screens:
		if box.has_point(a):
			return _blocked(a)
		var pos: Variant = box.intersects_segment(a,end)
		if pos is Vector3:
			end = pos
			blocked = true
	if blocked:
		return _blocked(end)
	if id.is_empty():
		return {}
	# The pad is solid for sight, rounds and free flight, including a
	# returning chakram. Only a live sweep can report its training id.
	if (id == "pivot" and not blade) or delta.x <= 0. or not on_face(id,end):
		return _blocked(end)
	var spec: Dictionary = Plan.TARGETS[id]
	var center: Vector3 = Plan.POINTS[id]
	return {
		"kind":"dummy","id":id,"clear":true,"allowed":true,
		"position":end,"normal":Vector3.LEFT,"distance":a.distance_to(end),
		"height":0.,"angle":0.,"material":spec.material,"armor":spec.armor,
		"shield":spec.shield,"weak":center.distance_to(end) <= spec.radius*.31,
		"heavy":true,"fraction":t,
	}


# The retained release frame is unscattered. Flight carries the same offset
# as its launch; applying it to this frame avoids double spread or retargeting.
static func release_frame(event: Dictionary, frame: Transform3D) -> Transform3D:
	var offset: Vector2 = event.get("offset",Vector2.ZERO)
	var aim := Basis(Vector3.UP,-deg_to_rad(offset.x))*Basis(Vector3.RIGHT,deg_to_rad(offset.y))
	return Transform3D(frame.basis*aim,frame.origin)


func trace(event: Dictionary, frame: Transform3D) -> Dictionary:
	if event.get("token",0) <= 0 or event.get("zone","") != "range" or not frame.is_finite():
		return {}
	var kind: String = event.get("kind","")
	if kind == "sweep":
		return _sweep(event,frame)
	if kind not in ["shot","flight"]:
		return {}
	if not _muzzle(frame.origin):
		return _blocked(frame.origin)
	var pose := release_frame(event,frame)
	if pose.basis.z.x >= 0.:
		return _blocked(pose.origin)
	var hit: Dictionary
	if kind == "shot":
		hit = ray(pose.origin,pose.origin-pose.basis.z*event.reach)
	else:
		hit = ray(pose*event.from,pose*event.to)
		if hit.get("clear",false):
			# Flight permits use axial metres, including the returning leg.
			hit.distance = lerpf(event.start,event.end,hit.fraction)
	if hit.get("clear",false):
		if hit.id == "dummy":
			return _blocked(hit.position)
		hit.swing = event.swing
		hit.instance = event.id
	return hit


func _sweep(event: Dictionary, frame: Transform3D) -> Dictionary:
	var p := frame.origin
	var id := "dummy"
	if Plan.BOUNDS.range.has_point(p):
		id = "pivot"
	elif not Plan.BOUNDS.ring.has_point(p):
		return {}
	var center: Vector3 = Plan.POINTS[id]
	if p.x >= center.x:
		return {}
	# Re-sample the armory's own active curve, not the chord of two tips.
	# A thrust can start AND finish retracted during a single long tick.
	var move := Catalog.move(event.sku,"primary",event.step)
	if move.is_empty():
		return {}
	if event.effect != move.effect:
		var command: String = event.effect
		if event.effect == move.alt: command = "alt"
		elif event.effect == "breaker": command = "heavy"
		elif event.effect == "fall": command = "plunge"
		move = Catalog.move(event.sku,command,event.step)
	if move.is_empty() or move.mode != "sweep" or move.effect != event.effect:
		return {}
	if id == "pivot" and not (event.get("mode") == "sweep" and event.start >= 0. and event.end <= 1.
			and event.start < event.end and Catalog.curve(move,event.start).is_equal_approx(event.from)
			and Catalog.curve(move,event.end).is_equal_approx(event.to)):
		return {}
	var count := maxi(1,ceili((event.end-event.start)*maxf(16.,move.arc*.4)))
	for i in count+1:
		var phase := lerpf(event.start,event.end,float(i)/count)
		var tip := Catalog.curve(move,phase)
		if i == 0: tip = event.from
		elif i == count: tip = event.to
		var end := frame*tip
		if end.x < center.x:
			continue
		var f := (center.x-p.x)/(end.x-p.x)
		if not on_face(id,p.lerp(end,f)):
			continue
		var hit := _cast(p,end,true)
		if not hit.get("clear",false) or hit.id != id:
			return hit
		var local := tip*f
		hit.angle = rad_to_deg(atan2(local.x,-local.z))
		hit.height = local.y
		hit.swing = event.swing
		hit.instance = event.id
		return hit
	return {}
