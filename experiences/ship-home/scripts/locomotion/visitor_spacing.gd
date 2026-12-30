# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local presentation per session. Only the child carrying the mesh and
## name moves. The peer root, walker, physics bodies and packets are read-only.
const Layout = preload("../practice_art/layout.gd")
const Site = Layout.Site
const Landing = preload("../arrival_art/landing.gd")
const Walls = preload("../nearshore_arch/walls.gd")
const PLAZA := Rect2(-45.,-23.,79.,44.) # Upper town, before the district roads and stairs.
const UP := Vector3.UP
const RADIUS := .25
const GAP := 2.*RADIUS + .02
const LIMIT := .54
const SILL_CLEARANCE := .42 # The same footprint used for EntryLock.inside.
const NEAR := 3.
const STREET := 8

class Guest:
	var anchor: Node3D
	var view: Node3D
	var base: Vector3
	var speed := Vector3.ZERO
	var elapsed := 0.
	var offset := Vector3.ZERO
	var wanted := Vector3.ZERO
	var alternate := Vector3.ZERO
	var rest := 0.
	var neighbours: Array[Vector3] = []

	func show_at(shift: Vector3) -> void:
		offset = shift
		view.position = anchor.global_basis.inverse()*offset


var guests := {}
var queries := 0
var _box := BoxShape3D.new()
var _volume := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	_volume.shape = _box
	_ray.hit_from_inside = true


func forget(id: String) -> void:
	var g: Guest = guests.get(id)
	if not g:
		return
	if is_instance_valid(g.view):
		g.view.position = Vector3.ZERO
	guests.erase(id)


func clear() -> void:
	queries = 0
	for id: String in guests.keys():
		forget(id)


# Region interpolates in idle, Crew in physics. Never query the space here.
func watch(id: String, anchor: Node3D, view: Node3D, snap: bool) -> void:
	var g: Guest = guests.get(id)
	var p := anchor.global_position
	if g and (snap or anchor != g.anchor or view != g.view or p.distance_squared_to(g.base) > .25 \
			or absf(p.y-g.base.y) > .08):
		forget(id)
		g = null
	if not g:
		g = Guest.new()
		g.anchor = anchor
		g.view = view
		g.base = p
		guests[id] = g
	elif not g.offset.is_zero_approx():
		# Keep the last checked world point between physics ticks. A turn
		# must not swing a displaced model through a neighbouring wall.
		var held := (g.offset-(p-g.base).slide(UP)).limit_length(LIMIT)
		view.position = anchor.global_basis.inverse()*held


static func on_plaza(p: Vector3) -> bool:
	# Also protect passengers with no campus projection yet.
	if not PLAZA.has_point(Vector2(p.x,p.z)) or absf(p.y-Site.LANDING.y) > .24:
		return false
	if p.x >= Layout.CENTER.x-Layout.RUN-LIMIT-RADIUS:
		return false
	var portal := p-Site.LANDING
	return portal.distance_squared_to(Landing.PRIMARY) > 4. and portal.distance_squared_to(Landing.SPARE) > 4.


# Even when a leaf is fully open, only the original path can cross its sill.
static func _sill(origin: Node3D, at: Vector3) -> Plane:
	var p := origin.to_local(at)
	for id: String in Site.BUILDINGS:
		if Site.at(id).distance_squared_to(p) > 36.:
			continue
		var frame := Site.frame(id)
		var local := frame.affine_inverse()*p
		var axis := Vector3.ZERO
		if absf(local.z-Walls.DEPTH) <= LIMIT+SILL_CLEARANCE and absf(local.x) < Walls.opening(0)+LIMIT:
			axis = Vector3.BACK
		elif absf(local.x-Walls.DEPTH) <= LIMIT+SILL_CLEARANCE and absf(local.z) < Walls.opening(1)+LIMIT:
			axis = Vector3.RIGHT
		if not axis.is_zero_approx():
			var normal := (origin.global_basis*frame.basis*axis).slide(UP).normalized()
			return Plane(normal,origin.to_global(frame*(axis*Walls.DEPTH)))
	return Plane()


func _supported(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	_ray.from = feet + UP*.06
	_ray.to = feet - UP*.06
	queries += 1
	var hit := space.intersect_ray(_ray)
	if hit.is_empty() or hit.normal.y < .95 or absf(hit.position.y-feet.y) > .035:
		return false
	var body := hit.collider as StaticBody3D
	if not body or body is AnimatableBody3D or not (body.collision_layer & STREET) \
			or not body.constant_linear_velocity.is_zero_approx() or not body.constant_angular_velocity.is_zero_approx():
		return false
	var node: Node = body
	while node:
		if node.has_meta(&"wayfarer_lift") or node.has_meta(&"item") or node.is_in_group(&"egregore_person"):
			return false
		node = node.get_parent()
	return true


func _free(space: PhysicsDirectSpaceState3D, at: Vector3, old: Vector3, goal: Vector3) -> bool:
	# A single oriented envelope contains the entire horizontal sweep, even
	# at a turn. Include the starting volume (cast_motion ignores overlaps).
	var dir := goal.normalized()
	var side := UP.cross(dir)
	var x := side.dot(old)
	var low := minf(0.,dir.dot(old))
	var high := maxf(goal.length(),dir.dot(old))
	_box.size = Vector3(2.*RADIUS+absf(x),1.26,high-low+2.*RADIUS)
	var middle := at + UP*.67 + side*x*.5 + dir*(low+high)*.5
	_volume.transform = Transform3D(Basis(side,UP,dir),middle)
	queries += 1
	if not space.intersect_shape(_volume,1).is_empty():
		return false
	var end := at+goal
	var toe := end+dir*.16
	return _supported(space,end) and _supported(space,toe+side*.16) and _supported(space,toe-side*.16) \
			and _supported(space,at+goal*.5)


# Closest approach over a short piece of relative travel. Use the actual
# direction of travel, not the avatar's yaw (strafing and sudden turns).
static func _tangent(g: Guest, points: Array[Vector3], speeds: Array[Vector3]) -> Vector3:
	var closest := GAP*GAP
	var goal := Vector3.ZERO
	g.alternate = Vector3.ZERO
	for i in points.size():
		var gap := g.base-points[i]
		if absf(gap.y) > .12 or gap.length_squared() > 1.6*1.6:
			continue
		gap.y = 0.
		var travel := ((g.speed-speeds[i])*.15).slide(UP).limit_length(1.)
		var near := gap
		if travel.length_squared() > .0004:
			near += travel*clampf(-gap.dot(travel)/travel.length_squared(),0.,1.)
		if near.length_squared() >= closest:
			continue
		closest = near.length_squared()
		var dir := near.normalized()
		if travel.length_squared() > .0004:
			dir = travel.cross(UP).normalized()
			var lateral := gap.dot(dir)
			if lateral < -.025 or (absf(lateral) <= .025 and g.offset.dot(dir) < 0.):
				dir = -dir
		elif not g.offset.is_zero_approx() and near.dot(g.offset.normalized()) >= -.02:
			dir = g.offset.normalized()
		elif near.length_squared() < .0025:
			dir = Vector3.BACK if points.size() >= 3 else Vector3.RIGHT
		var along := near.dot(dir)
		goal = dir*minf(LIMIT,sqrt(maxf(0.,GAP*GAP-closest+along*along))-along)
		g.alternate = -goal
		# At rest against a wall, slide alongside it rather than swapping
		# places through the walker. While passing, keep the line of travel.
		if travel.length_squared() <= .0004 and along > .025:
			g.alternate = near.cross(UP).normalized()*sqrt(GAP*GAP-closest)
		elif along > .025:
			g.alternate = Vector3.ZERO
	return goal


static func _room(at: Vector3, goal: Vector3, points: Array[Vector3]) -> bool:
	for p in points:
		var gap := at-p
		if absf(gap.y) <= .12 and (gap+goal).length_squared() < .5*.5:
			return false
	return true


func _move(space: PhysicsDirectSpaceState3D, origin: Node3D, g: Guest, points: Array[Vector3],
		speeds: Array[Vector3], dt: float) -> void:
	var wish := _tangent(g,points,speeds)
	if wish.is_zero_approx() and g.offset.is_zero_approx():
		g.rest = 0.
		return
	g.rest -= dt
	if g.rest > 0. and wish.is_equal_approx(g.wanted) and speeds[0].is_zero_approx() and g.neighbours == points:
		return
	g.rest = 0.
	g.wanted = wish
	var at := g.base
	var sill := _sill(origin,at)
	var normal := sill.normal
	if not normal.is_zero_approx():
		wish = wish.slide(normal)
		g.alternate = g.alternate.slide(normal)
		if wish.is_zero_approx() and not g.wanted.is_zero_approx() and g.speed.is_zero_approx() and speeds[0].is_zero_approx():
			wish = normal.cross(UP)*GAP
			g.alternate = -wish
		# Shrink only the normal component as the raw path approaches.
		# At the sill itself the displayed feet can only slide sideways.
		var room := maxf(0.,absf(sill.distance_to(at))-SILL_CLEARANCE)
		var depth := g.offset.dot(normal)
		if absf(depth) > room:
			g.show_at(g.offset.slide(normal)+normal*clampf(depth,-room,room))
	if not _supported(space,at):
		g.show_at(Vector3.ZERO)
		return
	var target := Vector3.ZERO
	for candidate: Vector3 in [wish,g.alternate]:
		if not candidate.is_zero_approx() and _room(at,candidate,points) and _free(space,at,g.offset,candidate):
			target = candidate
			break
	# Returning is a sweep too. Never drag a stale offset past a new wall.
	if target.is_zero_approx() and not g.offset.is_zero_approx() and not _free(space,at,g.offset,g.offset):
		g.show_at(Vector3.ZERO)
		return
	var next := g.offset.move_toward(target,(2.6 if target.is_zero_approx() else 4.2)*minf(dt,.05))
	if not next.is_zero_approx() and next != target and not _supported(space,at+next):
		g.show_at(Vector3.ZERO)
		return
	g.show_at(next)
	if next == target and g.speed.is_zero_approx() and speeds[0].is_zero_approx():
		g.rest = .1
		g.neighbours.assign(points)


func step(walker: CharacterBody3D, origin: Node3D, dt: float) -> void:
	queries = 0
	var here := walker.global_position
	var points: Array[Vector3] = [here]
	var speeds: Array[Vector3] = [walker.velocity.slide(UP)]
	var space := walker.get_world_3d().direct_space_state
	_volume.collision_mask = walker.collision_mask
	_volume.exclude = [walker.get_rid()]
	_ray.collision_mask = _volume.collision_mask
	_ray.exclude = _volume.exclude
	# Give the walker first choice, then reserve actual displayed places in
	# stable peer order, irrespective of network dictionary insertion order.
	var ids := guests.keys()
	ids.sort()
	for id: String in ids:
		var g: Guest = guests[id]
		if not is_instance_valid(g.view) or not g.view.is_inside_tree() or not g.view.is_visible_in_tree():
			forget(id)
			continue
		var at := g.anchor.global_position
		if at.distance_squared_to(here) > NEAR*NEAR or not on_plaza(origin.to_local(at)):
			forget(id)
			continue
		var delta := at-g.base
		# Idle updates can straddle two physics ticks. Do not alternate
		# between a head-on pass and a stationary overlap on those ticks.
		g.elapsed += dt
		if not delta.is_zero_approx():
			g.rest = 0.
			g.speed = (delta.slide(UP)/maxf(g.elapsed,.001)).limit_length(9.)
			g.elapsed = 0.
		elif g.elapsed >= .05:
			g.speed = Vector3.ZERO
			g.elapsed = 0.
		g.base = at
		_move(space,origin,g,points,speeds,dt)
		points.append(at+g.offset)
		speeds.append(g.speed)
