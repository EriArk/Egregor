# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The paths have individual piles, but the sealed town terraces need
## a continuous toe. Survey the actual triangles under the lip. This is
## cladding, all below grade, inside the edge of the existing walk surface.
const Site = preload("../nearshore/site.gd")
const District = Site.District
const Coast = preload("../island_coast.gd")
const K = preload("../nearshore_arch/joinery.gd")
const INK := Color("374548")
const LIME := Color("af9e83")
const BRONZE := Color("c58b4f")
const TIDE := Color("367477")
const COURSE := 2.65
const Y := Vector3.UP
var panels := 0
var exposed := 0
var deepest := 0.

static func plots() -> Array[Rect2]:
	var parts := District.college_slabs(District.LOTS)
	for lot: String in District.LOTS:
		if lot not in ["college","promenade"]:
			parts.append(District.LOTS[lot][0])
	return parts

static func corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x,r.position.y),
			r.end, Vector2(r.position.x,r.end.y)])

static func level(r: Rect2) -> float:
	for entry: Array in District.LOTS.values():
		var deed: Rect2 = entry[0]
		if deed.encloses(r):
			return entry[1]
	return -INF

func mount(parent: Node3D, coast: Coast) -> MeshInstance3D:
	panels = 0
	exposed = 0
	deepest = 0.
	var k := K.new("course",Transform3D.IDENTITY,0,["246764","db9756","ebddbb","fff3ba",.39])
	var beds := plots()
	for r in beds:
		var turn := corners(r)
		var height := level(r)
		for side in 4:
			_course(k, coast, beds, height, turn[side], turn[(side+1)%4])
	var wall := MeshInstance3D.new()
	wall.name = "RetainingCourse"
	wall.mesh = k.sheet.mesh()
	wall.material_override = K.Finish.shared()
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wall)
	k.root.free()
	return wall

static func _depth(coast: Coast, h: float, pos: Vector2) -> float:
	var y := coast.shore_height(pos, Site.RADIUS, Site.ANGLE, "ridge")
	return maxf(.0, h - y) if is_finite(y) else .0

func _course(k: K, coast: Coast, beds: Array[Rect2], h: float, a: Vector2, b: Vector2) -> void:
	var count := ceili(a.distance_to(b) / COURSE)
	var step := (b-a) / count
	var run := step.normalized()
	var away := run.orthogonal()
	var inset := away * .026
	var prev := _depth(coast,h,a)
	for i in count:
		var begin := a+step*i
		var end := a+step*(i+1)
		var middle := (begin+end)*.5
		var d := prev
		prev = _depth(coast,h,end)
		# Adjacent slabs have no exposed seam. Test the ends as well,
		# so that a half-staggered join never loses its open part.
		var internal := false
		for other in beds:
			if other.has_point(begin+inset+run*.001) and other.has_point(end+inset-run*.001):
				internal = true
				break
		if internal:
			continue
		var depth := maxf(maxf(d,prev),_depth(coast,h,middle))
		if depth < .117:
			continue
		panels += 1
		deepest = maxf(deepest,depth)
		if depth > .46:
			exposed += 1
		# A recessed retaining face behind the cast lip, ending in the
		# local soil, plus a thin course of ceramic drainage tiles. The
		# vertical joint is part of the same surface, never a hole.
		var foot := maxf(.63, depth + .32)
		var u := Vector3(run.x,0.,run.y)
		var out := Vector3(away.x,0.,away.y)
		var v := Vector3(begin.x,h,begin.y)
		var w := Vector3(end.x,h,end.y)
		var left := v-out*.019-u*.024
		var right := w-out*.019+u*.024
		if depth > .32:
			var tint := LIME.lerp(INK,.28 + (i%4)*.047)
			k.face(left-Y*.308,right-Y*.308,right-Y*foot,left-Y*foot,tint,K.STONE)
		var outer := out*.014
		var lip := v+outer
		var toe := w+outer
		k.face(lip-Y*.103,v-Y*.074,w-Y*.074,toe-Y*.103,BRONZE,K.METAL)
		var tile := TIDE.lerp(LIME,float((i*3)%7)*.046)
		var joint := toe-u*.038
		k.face(lip-Y*.103,joint-Y*.103,joint-Y*.227,lip-Y*.227,tile,K.TILE)
		k.face(joint-Y*.103,toe-Y*.103,toe-Y*.227,joint-Y*.227,INK,K.METAL)
