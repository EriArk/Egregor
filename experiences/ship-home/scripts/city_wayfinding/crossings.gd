# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Destinations are curated, bearings are surveyed. Use the exact departure
## from the walking chart, including the first leg of a dogleg or incline.
const Plan = preload("../nearshore/plan.gd")
const Site = Plan.Site
const Words = preload("../school_map/words.gd")
const Paving = preload("../nearshore/paving.gd")
const UP := Vector3.UP
const TAIL := .55
const POINT := 1.74
const MAX_RADIUS := .59
# A service can have several branches. Keep only the decision that matters
# at this crossing. Nothing on the portal mats, in a doorway or on the tram.
const FORKS := {
	"promenade": ["academy", "quay"],
	"awnings": ["reception", "clinic"],
	"fountain": ["portal", "clinic"],
	"quay": ["clinic", "yard"],
	"ways": ["capsules"],
	"winch": ["capsules"],
	"plane": ["residence"],
	"residential": ["college", "portal"],
	"faculty": ["college"],
	"nave": ["portal"]
}


class Inlay:
	var fork: String
	var destination: String
	var symbol: String
	var pose: Transform3D
	var radius: float


static func survey(plan: Plan) -> Array[Inlay]:
	var joints: Dictionary[Vector3, float] = {}
	for lane: Dictionary in plan.lanes:
		if lane.paved:
			continue
		for p: Vector3 in [lane.a, lane.b]:
			if Paving._open(p):
				joints[p] = maxf(joints.get(p, 0.), Plan.curb(lane.width))
	var result: Array[Inlay] = []
	for fork: String in FORKS:
		var origin: int = plan.corners.get(fork, plan.stops.get(fork, -1))
		if origin < 0 or not plan.guide.has_point(origin):
			continue
		var used := PackedVector3Array()
		for target: String in FORKS[fork]:
			if not plan.stops.has(target) or not Words.SYMBOLS.has(target):
				continue
			var route := plan.guide.get_point_path(origin, plan.stops[target])
			if route.size() < 2:
				continue
			var heading := (route[1] - route[0]).slide(UP).normalized()
			if heading.is_zero_approx() or _duplicate(heading, used):
				continue
			var mark := _seat(plan, joints, route[0], heading)
			if not mark:
				continue
			mark.fork = fork
			mark.destination = target
			mark.symbol = Words.SYMBOLS[target]
			result.append(mark)
			used.append(heading)
	return result


static func _duplicate(heading: Vector3, used: PackedVector3Array) -> bool:
	for other: Vector3 in used:
		if other.dot(heading) > .98:
			return true
	return false


static func _seat(plan: Plan, joints: Dictionary[Vector3, float], at: Vector3, heading: Vector3) -> Inlay:
	for lane: Dictionary in plan.lanes:
		if lane.paved or (lane.a != at and lane.b != at):
			continue
		var end: Vector3 = lane.b if lane.a == at else lane.a
		var run := (end - at).slide(UP)
		if heading.dot(run.normalized()) < .9999:
			continue
		# ShorePower leaves a central distributor (r .411), inspection
		# ring and lamps on the two edges. The wharf is a flat platform
		# with no drum. Its two outgoing spans start at the same datum.
		var reach := 2.2 if at == Site.at("quay") else float(joints.get(at, 0.)) - .24
		var tail := TAIL
		# The lift occupies the residential distributor. Put both signs
		# on the outgoing paving beyond its bronze ring, retaining scale.
		if at == Site.District.JUNCTIONS.residential:
			tail = joints[at] + .24
			reach = tail + (1. + POINT) * MAX_RADIUS
		if not is_equal_approx(at.y, end.y):
			reach = minf(reach, Plan.sill(at) - .125)
		var next: float = joints.get(end, 0.)
		if Site.BUILDINGS.has(lane.room_b if lane.a == at else lane.room_a):
			next = 4.47
		# At Ways the next joint starts only three metres away.
		reach = minf(reach, run.length() - next - .135)
		var radius := minf(MAX_RADIUS, minf((reach - tail) / (1. + POINT), float(lane.width) * .5 - .39))
		if radius < .32:
			return null
		var p := Plan.tread(at, end, (tail + radius) / run.length())
		var tip := Plan.tread(at, end, (tail + (1. + POINT) * radius) / run.length())
		if not is_equal_approx(p.y, at.y) or not is_equal_approx(tip.y, at.y):
			return null
		var mark := Inlay.new()
		mark.pose = Transform3D(Basis(heading.cross(UP), UP, -heading), p)
		mark.radius = radius
		return mark
	return null
