# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One continuous survey, in shore metres. A ribbon and its handrails use
## the same mitres as the visible deck. Foot traffic never hits plank edges.
const HALF := 1.30
const TOP := 1.04
const UP := Vector3.UP
var axis := PackedVector3Array()
var left := PackedVector3Array()
var right := PackedVector3Array()

static func _at(xz: Vector2, y: float) -> Vector3:
	return Vector3(xz.x,y,xz.y)

static func _edge(guide: PackedVector2Array, i: int) -> Vector2:
	var before := guide[maxi(0,i-1)].direction_to(guide[i])
	var after := guide[i].direction_to(guide[mini(i+1,guide.size()-1)])
	var along := (before+after).normalized()
	var miter := HALF / maxf(.8,along.dot(before if i>0 else after))
	return Vector2(along.y,-along.x) * miter

# Locate a bank from open water inwards, then fair the unsupported side of
# the deck between adjacent soundings. Neither side moves the ground mesh.
static func bank(floor_at: Callable, from: Vector2, inland: Vector2, waterline: float) -> Vector2:
	var n := ceili(from.distance_to(inland)/2.)
	var step := (inland-from) / n
	var inner := from
	for i in n+1:
		var level: float = floor_at.call(inner)
		if is_finite(level) and level >= waterline:
			var outer := inner-step
			for j in 4:
				var p := (inner+outer)*.5
				var y: float = floor_at.call(p)
				if is_finite(y) and y >= waterline: inner=p
				else: outer=p
			return inner
		inner += step
	return Vector2.INF

func form(guide: PackedVector2Array, floor_at: Callable, plane: float) -> bool:
	if guide.size() < 4: return false
	axis.clear()
	left.clear()
	right.clear()
	# Recess both thresholds below dry turf. Camber is confined to their
	# final span. Approach ramps never inherit the cliff's lateral slope.
	for i in guide.size():
		var edge := _edge(guide,i)
		var a := guide[i]+edge
		var b := guide[i]-edge
		var ha := plane
		var hb := plane
		if i==0 or i==guide.size()-1:
			ha = float(floor_at.call(a))-.035
			hb = float(floor_at.call(b))-.035
			if not is_finite(ha) or not is_finite(hb): return false
		elif i==1 or i==guide.size()-2:
			var end := guide[0] if i==1 else guide[-1]
			var landing: float = floor_at.call(end)
			ha = lerpf(landing,plane,.58)
			hb = ha
		var p := _at(a,ha)
		var q := _at(b,hb)
		if i > 0:
			if absf(p.y-left[-1].y) > p.distance_to(left[-1])*.41 or absf(q.y-right[-1].y) > q.distance_to(right[-1])*.41:return false
		left.append(p)
		right.append(q)
		axis.append((p+q)*.5)
	return true

static func quad(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	out.append(a)
	out.append(b)
	out.append(c)
	out.append(a)
	out.append(c)
	out.append(d)

func mount(parent: Node3D, layer: int, sea: float, occupy: Callable) -> void:
	var sheet := PackedVector3Array()
	var lift := UP*TOP
	for i in range(1,axis.size()):
		var a := left[i-1]
		var b := right[i-1]
		var c := right[i]
		var d := left[i]
		quad(sheet,a,d,c,b)
		var edge := a.direction_to(b)*.087
		var next := d.direction_to(c)*.087
		quad(sheet,a+edge,a+edge+lift,d+next+lift,d+next)
		quad(sheet,b-edge,c-next,c-next+lift,b-edge+lift)
		var limits := AABB(a,Vector3.ZERO).expand(b).expand(c).expand(d)
		limits = limits.expand(limits.end+lift).expand(Vector3(a.x,sea,a.z))
		if occupy.is_valid(): occupy.call(limits.get_center(),limits.size)
	var body := StaticBody3D.new()
	body.name = "FieldWalk"
	body.collision_layer = layer
	body.collision_mask = 0
	var plates := ConcavePolygonShape3D.new()
	plates.backface_collision = true
	plates.set_faces(sheet)
	var solid := CollisionShape3D.new()
	solid.shape = plates
	body.add_child(solid)
	parent.add_child(body)
	preload("design.gd").build(parent,left,right,sea)
