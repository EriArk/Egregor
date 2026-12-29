# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bison C6 interior, metres in the pressure hull's local frame. +Y up,
## -Z forward. This module owns neither lift cars nor the model selector.
const Hull := preload("envelope.gd")
const Frames := preload("frames.gd")
const Lining := preload("lining.gd")

const BERTH := -5.35
const LOWER := -1.70
const UPPER := -.02
const DEPTH := .12
const DOCK := Hull.HATCH
const LIFT := Vector2(.80, -2.48)
const DOCK_RADIUS := .730
const LIFT_RADIUS := .600
const DOCK_DISK := .721
const LIFT_DISK := .598
const PIT_DEPTH := .19
const FLANGE := .020
const SIDES := 48
const CAB_HALF := 1.62
const CAB_NOSE := -5.14
const CAB_AFT := -1.85

# Station pairs (half-width, Z). The bottom skin tucks into the keel.
# The sorter stands on the wider upper flange at the last two stations.
const SOLE := [
	Vector2(1.13, -4.48), Vector2(1.44, -4.23), Vector2(1.50, -3.94),
	Vector2(1.50, 4.31), Vector2(1.45, 4.67), Vector2(1.20, 4.81),
]
const KEEL := [
	Vector2(1.06, -4.28), Vector2(1.39, -4.10), Vector2(1.50, -3.90),
	Vector2(1.50, 4.02), Vector2(1.29, 4.45), Vector2(1.08, 4.57),
]
const CAB := [Vector2(CAB_HALF, CAB_NOSE), Vector2(CAB_HALF, CAB_AFT)]

# Attachment origins, NOT interaction targets. Yaw rotates local +Z into
# the aisle. The helm and its carriage preserve their own seating basis.
const HELM := Vector3(0., UPPER, -3.99)
const RAIL := Vector3(0., .08, -4.36)
const EYE := Vector3(0., 1.24, -4.01)
const LENS := Vector3(0., 1.235, -4.105)
const MOUNTS := {
	"helm": HELM, "rail": RAIL,
	"cargo": Vector3(-1.49, LOWER, -.71), "fittings": Vector3(-1.49, LOWER, 1.10),
	"fuel": Vector3(1.385, LOWER, -1.09), "splitter": Vector3(1.385, LOWER, -.02),
	"sorter": Vector3(.70, LOWER, 3.32), "stove": Vector3(-1.46, LOWER, 2.64),
}
const PASSENGERS := [
	Vector3(-1.18, LOWER, -4.02), Vector3(-1.18, LOWER, -3.44),
	Vector3(-1.18, LOWER, -2.86), Vector3(-1.18, LOWER, -2.28),
]
const BUNK := Rect2(-1.57, -3.91, .67, 1.83)
const GALLEY := Rect2(1.10, -4.38, .50, 1.05)
const SORTER := AABB(Vector3(-.187, LOWER, 1.99), Vector3(1.617, 2.18, 2.66))
const STOVE := AABB(Vector3(-1.46, LOWER, 2.23), Vector3(.34, 1.27, .82))
const READER := Vector3(-.035, -1.53, 4.08)
# The two empty door pockets have perpendicular travel.
const DOCK_SWEEP := AABB(Vector3(-.174, -1.81, -.334), Vector3(1.468, .09, 2.948))
const LIFT_SWEEP := AABB(Vector3(-.414, -.13, -3.084), Vector3(2.428, .09, 1.208))

# Feet at the datum, not pre-offset for a particular controller's snap.
const BOARD := Vector3(.02, LOWER, .205)
const FOYER := Vector3(-.15, LOWER, -2.48)
const LANDING := Vector3(-.15, UPPER, -2.48)
const FORWARD := [BOARD, Vector3(0., LOWER, -1.95), FOYER]
const AFT := [
	BOARD, Vector3(-.65, LOWER, .65), Vector3(-.70, LOWER, 1.14),
	Vector3(-.80, LOWER, 3.32), Vector3(-.80, LOWER, 4.08),
]
const PILOT := [
	LANDING, Vector3(-.34, UPPER, -2.79), Vector3(-.207, UPPER, -3.22),
	Vector3(-.53, UPPER, -3.255),
]


static func mount(id: String) -> Transform3D:
	var yaw := 0.
	if id in ["cargo", "fittings", "stove"]:
		yaw = PI * .5
	elif id in ["fuel", "splitter"]:
		yaw = -PI * .5
	return Transform3D(Basis(Vector3.UP, yaw), MOUNTS[id])


static func build(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "C6"
	build_level(root, false)
	build_level(root, true)
	parent.add_child(root)
	return root


## If staging, build both levels under one detached parent before boarding.
## The bridge slab also forms the low forward ceiling of the workshop.
static func build_level(parent: Node3D, upper: bool) -> StaticBody3D:
	var f := Frames.new()
	_plate(f, upper)
	if upper:
		Lining.bridge(f, CAB_HALF, CAB_NOSE, CAB_AFT, UPPER)
	else:
		Lining.workshop(f, SOLE, LOWER, CAB_HALF, CAB_NOSE, CAB_AFT, UPPER - DEPTH)
	return f.install(parent, "Bridge" if upper else "Workshop")


## Conservative contact patch on the permanent tread. Reject the entire
## circumscribed opening, even when a car is present or a door is closed.
static func supports(feet: Vector3, margin := .27) -> bool:
	if not feet.is_finite() or not is_finite(margin) or margin < 0.:
		return false
	var upper := absf(feet.y - UPPER) <= .03
	if not upper and absf(feet.y - LOWER) > .03:
		return false
	var p := Vector2(feet.x, feet.z)
	if p.distance_to(LIFT) <= LIFT_RADIUS / cos(PI / SIDES) + margin:
		return false
	if not upper and p.distance_to(DOCK) <= DOCK_RADIUS / cos(PI / SIDES) + margin:
		return false
	var rows := CAB if upper else SOLE
	if p.y < rows[0].y + margin or p.y > rows[-1].y - margin:
		return false
	# Both flanks are convex. Use perpendicular distance on the bevels.
	p.x = absf(p.x)
	for i in range(1, rows.size()):
		var a: Vector2 = rows[i - 1]
		var b: Vector2 = rows[i]
		if a.direction_to(b).cross(p - a) < margin:
			return false
	return true


## Local point query after the physics step. Include later equipment on
## layers 1/2, and check the spring-arm pivot independently of the head.
static func safe_deck(room: Node3D, feet: Vector3) -> bool:
	if not supports(feet) or not room.is_inside_tree():
		return false
	var space := room.get_world_3d().direct_space_state
	var at := room.to_global(Vector3(feet.x, UPPER if feet.y > -1. else LOWER, feet.z))
	var up := room.global_basis.y
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + up * .05, at - up * .23, 3))
	if floor_hit.is_empty() or up.dot(floor_hit.normal) < .8 or at.distance_to(floor_hit.position) > .002:
		return false
	var test := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .25
	capsule.height = 1.30
	test.collision_mask = 3
	test.shape = capsule
	test.transform = Transform3D(room.global_basis, at + up * .669)
	if not space.intersect_shape(test, 1).is_empty():
		return false
	var camera := SphereShape3D.new()
	camera.radius = .14
	test.shape = camera
	test.transform = Transform3D(room.global_basis, at + up * 1.269)
	return space.intersect_shape(test, 1).is_empty()


static func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _band(f: Frames, a: Vector2, b: Vector2, y: float, n: Vector3, tone: Color) -> void:
	f.face(Vector3(-a.x, y, a.y), _at(a, y), _at(b, y), Vector3(-b.x, y, b.y),
		n, tone, Frames.TREAD if n.y > 0. else Frames.PAINT)


static func _plate(f: Frames, upper: bool) -> void:
	var y := UPPER if upper else LOWER
	var tone := Color("515e62") if upper else Color("475963")
	var width: float = CAB_HALF if upper else SOLE[2].x
	var wells := [LIFT] if upper else [LIFT, DOCK]
	for below: bool in [false, true]:
		var rows := CAB if upper else (KEEL if below else SOLE)
		var level := y - DEPTH if below else y
		var n := Vector3.DOWN if below else Vector3.UP
		var dye := Frames.SLATE if below else tone
		var run := 0 if upper else 2
		for i in rows.size() - 1:
			if i != run:
				_band(f, rows[i], rows[i + 1], level, n, dye)
		var last: Vector2 = rows[run]
		for axis: Vector2 in wells:
			var half := (LIFT_RADIUS if axis == LIFT else DOCK_RADIUS) + FLANGE
			var z0 := axis.y - half
			var z1 := axis.y + half
			_band(f, last, Vector2(width, z0), level, n, dye)
			for s: float in [-1., 1.]:
				var x := axis.x + half * s
				f.face(Vector3(x, level, z0), Vector3(s * width, level, z0),
					Vector3(s * width, level, z1), Vector3(x, level, z1), n,
					dye, Frames.PAINT if below else Frames.TREAD)
			last = Vector2(width, z1)
		_band(f, last, rows[run + 1], level, n, dye)
	_well(f, LIFT, y, LIFT_RADIUS, not upper)
	if not upper:
		_well(f, DOCK, y, DOCK_RADIUS, false)
	_edges(f, upper)
	_floor_marks(f, upper, y)


# The nominal R is measured to a chord. A polygon inscribed at R would
# scrape the .598 car. Match the circular cut to a square in the plate,
# without triangulating through the centre or overlapping a solid floor.
static func _well(f: Frames, axis: Vector2, y: float, r: float, pit: bool) -> void:
	var origin := _at(axis, y)
	var depth := Vector3.DOWN * DEPTH
	var inner := r / cos(PI / SIDES)
	var edge := Frames.HONEY if axis == DOCK else Frames.ICE
	for i in SIDES:
		var u := Vector2.from_angle(TAU * i / SIDES)
		var v := Vector2.from_angle(TAU * ((i + 1) % SIDES) / SIDES)
		var a := origin + _at(u * inner, 0.)
		var b := origin + _at(v * inner, 0.)
		var c := origin + _at(v * (r + .014), 0.)
		var d := origin + _at(u * (r + .014), 0.)
		var p := origin + _at(u * ((r + FLANGE) / maxf(absf(u.x), absf(u.y))), 0.)
		var q := origin + _at(v * ((r + FLANGE) / maxf(absf(v.x), absf(v.y))), 0.)
		var inward := -_at((u + v).normalized(), 0.)
		f.face(a, b, c, d, Vector3.UP, edge if i % 4 < 3 else Frames.RUBBER, Frames.PAINT)
		f.face(d, c, q, p, Vector3.UP, Frames.SLATE, Frames.METAL)
		f.face(a + depth, b + depth, q + depth, p + depth, Vector3.DOWN, Frames.SILVER, Frames.METAL)
		if pit:
			# Blind landing pan below the workshop. The parked car has a
			# .152 m deep apron. No second opening through the keel.
			var drop := Vector3.DOWN * PIT_DEPTH
			f.face(a, b, b + drop, a + drop, inward, Frames.SLATE, Frames.METAL)
			f.triangle(origin + drop, a + drop, b + drop, Vector3.UP, Frames.RUBBER, Frames.TREAD)
		else:
			# Two separated lips. A full-height cylinder would trap the
			# pressure leaves in the rim at the start of each opening.
			for pair: Vector2 in [Vector2(0., .012), Vector2(.114, DEPTH)]:
				var top := Vector3.DOWN * pair.x
				var base := Vector3.DOWN * pair.y
				f.face(a + top, b + top, b + base, a + base, inward, Frames.SILVER, Frames.METAL)
	if not pit:
		_pocket(f, origin, axis == LIFT)


# Dark rebates inside the sandwich. Leave the full sweep clear, including
# the outboard carrier hidden under the starboard wall of the cab.
static func _pocket(f: Frames, at: Vector3, upper: bool) -> void:
	var along := Vector3.RIGHT * 1.23 if upper else Vector3.BACK * 1.49
	var across := Vector3.BACK * .615 if upper else Vector3.RIGHT * .747
	var root := at + Vector3.DOWN * .012
	var drop := Vector3.DOWN * .102
	for s: float in [-1., 1.]:
		for pair in [[along, across], [across, along]]:
			var end: Vector3 = pair[0] * s
			var span: Vector3 = pair[1]
			var a := root + end - span
			var b := root + end + span
			f.face(a, b, b + drop, a + drop, -end, Frames.RUBBER, Frames.METAL)
	# Close the recess on the inside too. The player can see into the
	# slot from a moving car; the outside faces of the plate cull here.
	var inner := (LIFT_RADIUS if upper else DOCK_RADIUS) / cos(PI / SIDES)
	var half := Vector2(along.x + across.x, along.z + across.z)
	for i in SIDES:
		var u := Vector2.from_angle(TAU * i / SIDES)
		var v := Vector2.from_angle(TAU * ((i + 1) % SIDES) / SIDES)
		var a := root + _at(u * inner, 0.)
		var b := root + _at(v * inner, 0.)
		var m := u.abs() / half
		var n := v.abs() / half
		var p := root + _at(u / maxf(m.x, m.y), 0.)
		var q := root + _at(v / maxf(n.x, n.y), 0.)
		f.face(a, b, q, p, Vector3.DOWN, Frames.RUBBER)
		f.face(a + drop, b + drop, q + drop, p + drop, Vector3.UP, Frames.RUBBER)
		if (m.x > m.y) != (n.x > n.y):
			var corner := root + _at(half * u.sign(), 0.)
			f.triangle(p, corner, q, Vector3.DOWN, Frames.RUBBER)
			f.triangle(p + drop, corner + drop, q + drop, Vector3.UP, Frames.RUBBER)


static func _edges(f: Frames, upper: bool) -> void:
	var top := CAB if upper else SOLE
	var bottom := CAB if upper else KEEL
	var y := UPPER if upper else LOWER
	for i: int in [0, -1]:
		var a := _at(top[i], y)
		var b := _at(bottom[i], y - DEPTH)
		f.face(a, Vector3(-a.x, a.y, a.z), Vector3(-b.x, b.y, b.z),
			b, Vector3.FORWARD if i == 0 else Vector3.BACK, Frames.SLATE)
	for s: float in [-1., 1.]:
		if upper and s > 0.:
			var z := LIFT_RADIUS + FLANGE
			var edge := [CAB_NOSE, LIFT.y - z, LIFT.y + z, CAB_AFT]
			var drop := Vector3.DOWN * DEPTH
			for i in 3:
				var a := Vector3(CAB_HALF, y, edge[i])
				var b := Vector3(CAB_HALF, y, edge[i + 1])
				if i == 1:
					var out := Vector3.RIGHT * (2.045 - CAB_HALF)
					f.face(a, b, b + out, a + out, Vector3.UP, Frames.SLATE)
					f.face(a + drop, b + drop, b + out + drop, a + out + drop, Vector3.DOWN, Frames.SLATE)
					f.face(a, a + out, a + out + drop, a + drop, Vector3.FORWARD, Frames.SLATE)
					f.face(b, b + out, b + out + drop, b + drop, Vector3.BACK, Frames.SLATE)
					a += out
					b += out
				f.face(a, b, b + drop, a + drop, Vector3.RIGHT, Frames.SLATE)
		else:
			var side := Vector3(s, 1., 1.)
			for i in top.size() - 1:
				f.face(_at(top[i], y) * side, _at(top[i + 1], y) * side,
					_at(bottom[i + 1], y - DEPTH) * side, _at(bottom[i], y - DEPTH) * side,
					Vector3.RIGHT * s, Frames.SLATE)


# Inlaid hatch combs, rubber expansion joints and flush fasteners. Split
# the aisle at the quay lift; no guide paint crosses a moving plate.
static func _floor_marks(f: Frames, upper: bool, y: float) -> void:
	var zones := [
		Rect2(-1.56, -5.07, 3.12, 1.91), Rect2(-1.56, -3.16, 1.67, 1.26),
	] if upper else [
		Rect2(-1.30, -4.23, 2.60, 1.07), Rect2(-1.44, -3.16, 1.56, 1.35),
		Rect2(-1.44, -1.81, 2.88, 2.09), Rect2(-1.44, .28, 1.16, 1.77),
		Rect2(-1.44, 2.05, 2.88, 2.24),
	]
	for zone: Rect2 in zones:
		var count := ceili(zone.size.y / .65)
		var span := zone.size.y / count
		var left := zone.position.x + .025
		var right := zone.end.x - .025
		for i in count:
			var z := zone.position.y + span * i
			var a := Vector3(left, y, z)
			var b := Vector3(right, y, z)
			f.stripe(a, b, Vector3.UP, .014, Frames.RUBBER)
			f.stripe(a + Vector3.BACK * .013, b + Vector3.BACK * .013, Vector3.UP, .005, Frames.SILVER)
			for x: float in [left + .044, right - .044]:
				var head := Vector3(x, y, z + .052)
				f.stripe(head, head + Vector3.BACK * .024, Vector3.UP, .023, Frames.RUBBER)
			var mid := Vector3((left + right) * .5, y, z + span * .50)
			for j in 5:
				var offset := Vector3.BACK * ((j - 2) * .052)
				for s: float in [-1., 1.]:
					f.stripe(mid + offset + Vector3.RIGHT * (.024 * s),
						mid + offset + Vector3(.155 * s, 0., .036), Vector3.UP, .015, Frames.SLATE.darkened(.20))
		for x: float in [left, right]:
			f.stripe(Vector3(x, y, zone.position.y), Vector3(x, y, zone.end.y),
				Vector3.UP, .018, Frames.RUBBER)
	for s: float in [-1., 1.]:
		var z0 := -4.92 if upper else -4.15
		var z1 := -1.96 if upper else 4.32
		var x := (-.375 if upper else -.734) + s * (.354 if upper else .416)
		f.stripe(Vector3(x, y, z0), Vector3(x, y, z1), Vector3.UP, .019,
			Frames.OXIDE if upper else Frames.HONEY, false, .0025)
