# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One C6 hoist. Identity transform under Decks.build(). All positions in metres
## in that room, including the quay. Moving meshes never enter the room batch.
const D := preload("decks.gd")
const F := preload("frames.gd")
const U := Vector3.UP
const EVA := 16
const GATE := .17
const BOTTOM := 1. - GATE
const RAIL_TOP := 1.345

var outer: bool
var upper: float
var lower: float
var radius: float
var disk: float
var axis: Vector2
var entry: Vector3
var accent: Color
var platform: AnimatableBody3D
var doors: Array[AnimatableBody3D] = []
var gates: Array[AnimatableBody3D] = []
var mechanisms: Array[RID] = []
var cables: Array[CollisionShape3D] = []
var gate_sweep := ConvexPolygonShape3D.new()
var pocket: AABB
var closed := 0.
var phase := 0. # 0 at upper landing, 1 at lower, reversible at every point.


func _init(exterior: bool) -> void:
	outer = exterior
	name = "QuayLift" if outer else "BridgeLift"
	upper = D.LOWER if outer else D.UPPER
	lower = D.BERTH if outer else D.LOWER
	radius = D.DOCK_RADIUS if outer else D.LIFT_RADIUS
	disk = D.DOCK_DISK if outer else D.LIFT_DISK
	axis = D.DOCK if outer else D.LIFT
	pocket = D.DOCK_SWEEP if outer else D.LIFT_SWEEP
	accent = F.HONEY if outer else F.ICE
	entry = center(upper).direction_to(landing(upper))
	_car()
	for side: float in [-1., 1.]:
		_leaf(side)
	_landing(upper)
	if outer:
		_sleeve()
	else:
		_landing(lower)
	# Union of all positions of the quarter-turn shutter, including the
	# curved return behind the fixed rail. Do not include the aft window.
	var points := PackedVector3Array()
	for i in 27:
		var n := entry.rotated(U, lerpf(-.77 * PI, .27 * PI, i / 26.))
		for y: float in [.015, 1.41]:
			points.append(n * (radius + .045) + U * y)
	gate_sweep.points = points
	pose(0.)


func center(y: float) -> Vector3:
	return Vector3(axis.x, y, axis.y)


func landing(y: float) -> Vector3:
	var p := D.BOARD if outer else D.FOYER
	return Vector3(p.x, y, p.z)


func _layers(body: StaticBody3D, shared: bool) -> void:
	if shared:
		body.collision_layer = 1 | EVA
		(body.get_node("Skin") as MeshInstance3D).layers |= 1 << 18


# Reuse the frame builder on a detached body. Keep the rail's actual
# triangles. Floors and pressure plates use analytical primitives instead.
func _moving(f: F, title: String, at: Vector3, shared: bool) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = title
	body.sync_to_physics = false
	body.collision_mask = 0
	body.position = at
	var shell := f.install(body, "Die")
	for part in shell.get_children():
		part.reparent(body, false)
	shell.free()
	_layers(body, shared)
	add_child(body)
	mechanisms.append(body.get_rid())
	return body


func _car() -> void:
	var f := F.new()
	var apron := .14 if outer else .152
	var down := -U * apron
	for i in D.SIDES:
		var p := entry.rotated(U, i * TAU / D.SIDES)
		var q := entry.rotated(U, (i + 1) * TAU / D.SIDES)
		var a := p * disk
		var b := q * disk
		var c := p * (disk - .071)
		var d := q * (disk - .071)
		f.triangle(Vector3.ZERO, c, d, U, F.RUBBER, F.TREAD)
		f.face(c, d, b, a, U, F.SLATE if i % 6 else accent, F.METAL)
		f.face(a, b, b + down, a + down, a + b, F.SILVER, F.METAL)
		f.triangle(down, a + down, b + down, -U, F.JADE)
		f.stripe(c, d, U, .012, accent if i % 4 else F.OXIDE, i % 4 != 0)
	var across := U.cross(entry)
	for i in range(-3, 4):
		var t := entry * (i * .083)
		for s: float in [-1., 1.]:
			f.stripe(t + across * (.045 * s), t + across * (.234 * s) - entry * .037,
				U, .023, F.MILK if i == 3 else F.SLATE)
	f.contact.clear()
	for s: float in [-1., 1.]:
		var grip := across * ((disk - .116) * s)
		for e: float in [-1., 1.]:
			var foot := grip + entry * (.178 * e)
			f.rail(foot, foot + U * .758, -across * s, .063, .046, F.SILVER)
			f.stripe(foot + U * .55, foot + U * .71, -across * s, .026, accent, true, .047)
		var bar := grip - across * (.023 * s) + U * .756
		f.rail(bar - entry * .212, bar + entry * .212, U, .056, .048, F.OXIDE)
	platform = _moving(f, "Platform", center(upper), outer)
	var pad := CylinderShape3D.new()
	pad.height = apron
	pad.radius = disk
	var floor_shape := CollisionShape3D.new()
	floor_shape.name = "Tread"
	floor_shape.shape = pad
	floor_shape.position = down * .5
	platform.add_child(floor_shape)


func _leaf(s: float) -> void:
	var f := F.new()
	var along := (Vector3.BACK if outer else Vector3.RIGHT) * s
	var half := radius + .004
	var across := U.cross(along)
	var a := along * half * .5
	var b := across * half
	# Rectangular sliding slabs completely bridge the circular cut. Both
	# faces carry alignment marks, visible from the car and the deck.
	for side: float in [-1., 1.]:
		var n := U * side
		var h := n * .038
		f.face(h - a - b, h + a - b, h + a + b, h - a + b, n, F.SLATE, F.METAL)
		f.face(a * side - b - h, a * side + b - h, a * side + b + h, a * side - b + h,
			along * side, F.RUBBER)
		f.face(b * side - a - h, b * side + a - h, b * side + a + h, b * side - a + h,
			across * side, F.JADE)
		var seam := h - a + along * .031
		f.stripe(seam - b, seam + b, n, .049, F.OXIDE)
		for i in range(-2, 3):
			var p := h - a * .56 + across * (.158 * i)
			f.stripe(p, p + along * .134 + across * .064, n, .034, accent, i == 0)
	var leaf := _moving(f, "SealA" if s < 0. else "SealB", center(upper - .065), outer)
	var slab := BoxShape3D.new()
	slab.size = (a.abs() + b.abs()) * 2. + U * .076
	(leaf.get_node("Boundary") as CollisionShape3D).shape = slab
	doors.append(leaf)


# The moving quadrant nests OUTSIDE the other three. The 12 mm fixed
# section leaves the bridge's aft glazing bead and the lift bore clear.
func _landing(y: float) -> void:
	for moving: bool in [false, true]:
		var f := F.new()
		var r := radius + (.034 if moving else .012)
		var count := 12 if moving else 36
		for i in count + 1:
			var angle := (i + (-6 if moving else 6)) * TAU / 48.
			var p := entry.rotated(U, angle) * r
			if i % 6 == 0:
				f.rail(p, p + U * 1.38, -p, .041, .008, F.SILVER)
			if i == count:
				break
			var q := p.rotated(U, TAU / 48.)
			var n := (p + q).normalized()
			for h: float in [.10, .52, .93, RAIL_TOP]:
				var a := p + U * h
				var b := q + U * h
				var paint := F.OXIDE if moving else F.JADE
				f.rail(a, b, -n, .112 if h < .2 else .058, .008, paint, F.PAINT)
				if h == .93:
					f.stripe(a, b, n, .026, accent if moving else F.SILVER, moving)
					f.stripe(a, b, -n, .017, accent, true, .0095)
		if not moving and not outer and y == lower:
			var guide := -entry * r
			f.rail(guide, guide + U * 1.56, -entry, .108, .025, F.SILVER)
			for j in 17:
				var tooth := guide + U * (.047 + j * .09) - entry * .025
				f.rail(tooth - Vector3.BACK * .034, tooth + Vector3.BACK * .034,
					-entry, .022, .006, F.RUBBER)
		var label := "Upper" if y == upper else "Lower"
		if moving:
			gates.append(_moving(f, label + "Gate", center(y), false))
		else:
			var body := f.install(self, label + "Rail")
			body.position = center(y)
			mechanisms.append(body.get_rid())


# Thin fixed liner between the pocket floor and the top of Bison's
# exterior collar. No section of the liner occupies a leaf pocket.
func _sleeve() -> void:
	var f := F.new()
	var top := center(upper - D.DEPTH)
	var low := center(-2.39)
	for i in D.SIDES:
		var a := Vector3.RIGHT.rotated(U, i * TAU / D.SIDES)
		var b := a.rotated(U, TAU / D.SIDES)
		var p := a * .738
		var q := b * .738
		f.face(top + p, top + q, low + q, low + p, -p - q, F.SLATE, F.METAL)
		f.face(low + p, low + q, low + b * .779, low + a * .779, -U, F.SILVER)
		f.face(top + a * .779, top + b * .779, low + b * .779, low + a * .779, p + q, F.JADE)
		if i % 4 == 0:
			f.stripe(top + p - U * .08, low + p + U * .08, -a, .028, accent, true, .003)
	_layers(f.install(self, "Sleeve"), true)
	# Two lines pay out from below the seal. Shared cross-section and
	# height; do not scale a collision shape or stretch through the doors.
	var line := CylinderShape3D.new()
	line.radius = .016
	var wire := CylinderMesh.new()
	wire.height = 1.
	wire.top_radius = line.radius
	wire.bottom_radius = line.radius
	wire.radial_segments = 10
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = F.OXIDE
	bronze.metallic = .55
	wire.material = bronze
	for s: float in [-1., 1.]:
		var cable := CollisionShape3D.new()
		cable.position = U.cross(entry) * (s * .69)
		cable.shape = line
		var skin := MeshInstance3D.new()
		skin.layers = F.CABIN_LAYER | (1 << 18)
		skin.mesh = wire
		cable.add_child(skin)
		platform.add_child(cable)
		cables.append(cable)


func depth(t: float) -> float:
	if outer:
		return (upper - lower) * smoothstep(GATE, BOTTOM, t)
	# The short shaft needs a slow final 70 mm for the moving pressure seal.
	return 1.61 * smoothstep(GATE, .585, t) + .07 * smoothstep(.585, BOTTOM, t)


func closure(t: float) -> float:
	return smoothstep(1.62, 2.47, depth(t)) if outer else smoothstep(1.61, 1.67, depth(t))


func pose(t: float) -> void:
	phase = t
	gates[0].rotation.y = -.5 * PI * (1. - smoothstep(0., GATE, t))
	if not outer:
		gates[1].rotation.y = -.5 * PI * smoothstep(BOTTOM, 1., t)
	platform.position = center(upper - depth(t))
	for cable in cables:
		var span := depth(t) - D.DEPTH
		var skin := cable.get_child(0) as MeshInstance3D
		skin.visible = span > .001
		cable.disabled = not skin.visible
		cable.position.y = maxf(.001, span) * .5
		skin.scale.y = maxf(.001, span)
		(cable.shape as CylinderShape3D).height = skin.scale.y
	closed = closure(t)
	var slide := Vector3.BACK if outer else Vector3.RIGHT
	for i in 2:
		var travel := (radius + .004) * .5 + (radius + .01) * (1. - closed)
		doors[i].position = center(upper - .065) + slide * ((2 * i - 1) * travel)
