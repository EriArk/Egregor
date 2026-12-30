# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The public graph ends at the west entrance to each practice bay and
## in front of the cargo ramp. These walks work in either direction.
const Site = preload("site.gd")
const Layout = preload("../practice_art/layout.gd")
const P = Layout.POINTS
const Slip = preload("../slipway_art/works.gd")
const Hull = preload("../wayfarer_hull.gd")
const TOP: Vector3 = P.landing-Vector3.RIGHT*Layout.LAND_HALF

static func bay(p: Vector3) -> String:
	for id: String in Layout.BOUNDS:
		var bounds: AABB = Layout.BOUNDS[id]
		if bounds.grow(.32).has_point(p) and p.x >= Site.stop(id).x-.35:
			return id
	var gate := Site.WALK_IN
	if absf(p.x-gate.x) < absf(Slip.WALK_IN.x-gate.x)+1.6 \
			and p.z > Site.LAST_FLOOR.z-1. and p.z < gate.z-.3:
		return "deck"
	return ""

# Follow the walking surface back to the street. No inferred passage between
# floors, transfer onto a ship, or straight chord through the suit's U-bend.
static func outward(id: String, at: Vector3) -> PackedVector3Array:
	var road := PackedVector3Array([at])
	var end := Site.stop(id)
	if id == "court":
		if not _court(road,at):
			return PackedVector3Array()
	elif absf(at.y-end.y) > .8:
		return PackedVector3Array()
	elif id == "range":
		# The booth screens extend back from the firing line. Change lanes
		# in the cross aisle between their posts and the instructor's bench.
		var aisle := lerpf(P.range.x,P.line_mid.x,1./3.)
		if at.x > aisle:
			road.append(Vector3(aisle,end.y,at.z))
			road.append(Vector3(aisle,end.y,end.z))
	elif id == "deck" and at.z < end.z-.3:
		_apron(road,at)
	road.append(end)
	return road

# Start partway along a local walk, including a reversed walk out of a bay.
# A landing seen from the level below is never part of the same segment.
static func truncate(road: PackedVector3Array, at: Vector3) -> PackedVector3Array:
	for i in range(1,road.size()):
		var near := Geometry3D.get_closest_point_to_segment(at,road[i-1],road[i])
		if absf(at.y-near.y) < .28 and at.distance_squared_to(near) < .25:
			var branch := road.slice(0,i)
			branch.append(at)
			return branch
	return PackedVector3Array()

static func _court(road: PackedVector3Array, at: Vector3) -> bool:
	var foot: Vector3 = P.ramp_foot
	var landing: Vector3 = P.landing
	if maxf(absf(at.x-landing.x),absf(at.z-landing.z)) <= Layout.LAND_HALF:
		if absf(at.y-landing.y) > .42:
			return false
		road.append(TOP)
		road.append(foot)
	elif absf(at.z-foot.z) <= 1.2 and at.x > foot.x and at.x < TOP.x:
		if absf(Geometry3D.get_closest_point_to_segment(at,foot,TOP).y-at.y) > .32:
			return false
		road.append(foot)
	elif at.y > P.court.y+.8 or (at.x > Layout.CENTER.x and absf(at.z-Layout.CENTER.z) <= Layout.HALF_WIDTH):
		var distance := Layout.boot_distance(at)
		if Layout.boot_frame(distance,at.z).origin.distance_to(at) > .32:
			return false
		# Follow the same chord ends as Court._bend, including the first
		# few panels where a walker is still close to the ground plane.
		var panel := ceili((distance-Layout.RUN)*Layout.PANELS/Layout.ARC)-1
		for i in range(mini(panel,Layout.PANELS),-1,-1):
			road.append(Layout.boot_frame(Layout.RUN+Layout.ARC*i/Layout.PANELS,at.z).origin)
		road.append(P.boots)
	elif absf(at.y-P.court.y) > .8:
		return false
	return true

static func _apron(road: PackedVector3Array, at: Vector3) -> void:
	# The reading spot is on the port shoulder. Walk around the deployed
	# cargo ramp, then approach the passenger car from the open apron.
	var sill := Site.LAST_FLOOR+Hull.BAY_SILL
	var plate := Slip.WALK_IN
	if at.z < sill.z+.85:
		if at.z < sill.z-1.5:
			road.append(Vector3(at.x,plate.y,minf(at.z+1.4,sill.z-1.5)))
			road.append(Vector3(sill.x-Hull.RAIL.x-.11,plate.y,sill.z-1.5))
		road.append(Vector3(sill.x-Hull.RAIL.x-.66,plate.y,sill.z+.85))
	if at.z < plate.z:
		road.append(plate)
	road.append(Vector3(plate.x,plate.y,Site.WALK_IN.z))
