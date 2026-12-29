# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island-local XZ reservations. The client supplies the terrain, roads, lots
## and protected views. A rejected lot reserves nothing for the next pass.
const Shoreline = preload("../island_coast.gd")
const BUFFER := 2.02
var surface := Shoreline.new(true)
var terrain: Array
var closed: Array[Rect2] = []
var reserved: Array[Rect2] = []
var streets: Array[Dictionary] = []
var views: Array[Dictionary] = []
var apron: Rect2

func _init(land: Array, lanes: Array, exclusions: Array) -> void:
	terrain = land
	closed.assign(exclusions)
	for lane: Dictionary in lanes:
		var a := xz(lane.a)
		var b := xz(lane.b)
		var w: float = lane.width
		# Include the ends of the support beams and the mitre drums.
		var joint := BUFFER + maxf(1.42,w*.704) + .03
		streets.append({"a":a, "b":b, "edge":BUFFER+w*.5+.14, "joint":joint,
			"bounds":Rect2(a,Vector2.ZERO).expand(b).grow(joint)})

static func xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func point(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x, height, p.y)

static func footprint(center: Vector2, size: Vector2) -> Rect2:
	return Rect2(center - size*.5, size)

func floor_at(p: Vector2) -> float:
	return surface.shore_height(p, terrain[0], terrain[1], terrain[2])

func protect(a: Vector3, b: Vector3, width: float) -> void:
	views.append({"a": xz(a), "b": xz(b), "width": width})

func door(frame: Transform3D, direction: Vector3, width: float) -> void:
	var axis := xz(frame.basis * direction)
	var size := axis.abs()*3.65 + axis.orthogonal().abs()*width
	closed.append(footprint(xz(frame.origin) + axis*6.0, size))

static func _crosses(area: Rect2, a: Vector2, b: Vector2, margin: float) -> bool:
	# Squared shoulders beyond the actual path. Only diagonal runs need
	# a segment test. Never substitute their whole enclosing rectangle.
	var zone := area.grow(margin)
	if maxf(a.x,b.x) < zone.position.x or minf(a.x,b.x) > zone.end.x:
		return false
	if maxf(a.y,b.y) < zone.position.y or minf(a.y,b.y) > zone.end.y:
		return false
	if a.x == b.x or a.y == b.y:
		return true
	var normal := (b-a).orthogonal().normalized()
	return absf(normal.dot(area.get_center()-a)) <= normal.abs().dot(area.size)*.5+margin

func permits(area: Rect2, solid: bool, on_sill := false) -> bool:
	if solid and apron.intersects(area):
		return false
	# The only permitted attachment inside a house reservation is a flower
	# on its own existing window box. It has no ground footprint or hull.
	if not on_sill:
		for lot: Rect2 in closed:
			if lot.intersects(area):
				return false
	for previous: Rect2 in reserved:
		if previous.grow(.10).intersects(area):
			return false
	for view: Dictionary in views:
		if _crosses(area,view.a,view.b,view.width if solid else .82):
			return false
	for lane: Dictionary in streets:
		if not area.intersects(lane.bounds,true):
			continue
		var a: Vector2 = lane.a
		var b: Vector2 = lane.b
		if _crosses(area,a,b,lane.edge):
			return false
		var r2: float = lane.joint * lane.joint
		if a.distance_squared_to(a.clamp(area.position,area.end)) < r2:
			return false
		if b.distance_squared_to(b.clamp(area.position,area.end)) < r2:
			return false
	return true

# Sample edges as well as the centre. A stone bed sits level, with its
# bottom below the lowest sample. Soft clusters query each individual root.
func levels(area: Rect2) -> Vector2:
	var p := area.get_center()
	var low := floor_at(p)
	var high := low
	var steps := 4 if area.size.length() > 3. else 2
	for i in 4*steps:
		var offset := Vector2(1.,2.*(i%steps)/steps-1.).rotated(PI*.5*floorf(float(i)/steps))
		var y := floor_at(p + area.size*.5*offset)
		low = minf(low,y)
		high = maxf(high,y)
	return Vector2(low,high)
