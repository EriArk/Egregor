# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Starboard field lift. Its boarding direction is the checked gate-to-spawn
## route. Aft vehicle doors and the local ship's pressure lift stay untouched.
const Kit := preload("hardware.gd")
const Leg := preload("leg.gd")
const HINGE := .51
const STEP := .145
const EYES := [Vector3(-.561, 0, -.35), Vector3(.561, 0, -.35),
		Vector3(-.561, 0, .35), Vector3(.561, 0, .35)]
var deck: Transform3D
var tongue: Transform3D
var run: float
var _pitch: float
var _aft: Leg
var _stowed: Vector3
var _out: Vector3
var _level: Basis
var _boom: MeshInstance3D
var _head: MeshInstance3D
var _car: MeshInstance3D
var _ramp: MeshInstance3D


func _init(kit: Kit, aft: Leg, gate: Vector3, normal: Vector3, toe: Vector3, industrial: bool) -> void:
	_aft = aft
	_out = (gate - aft.mount).slide(Vector3.UP)
	# The freighter has a flat belly. The saucer pockets the winch 28°
	# outboard so the inner drum clears the vent before the bearing turns.
	_stowed = Vector3.FORWARD if industrial else Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-28.))
	_level = Basis.looking_at((gate - toe).slide(Vector3.UP))
	var centre := gate + Vector3.UP * STEP
	# Solve a shared hinge tangent for the plate and the toe, even on a
	# cross slope. No shear, and collision shapes never inherit mesh scale.
	var across := normal.cross(toe - centre).normalized()
	deck = Transform3D(Basis(across, normal, across.cross(normal)), centre)
	var hinge := deck * (Vector3.BACK * HINGE)
	var along := (toe - hinge).normalized()
	run = toe.distance_to(hinge)
	tongue = Transform3D(Basis(across, along.cross(across), along), hinge)
	_pitch = atan2(-along.dot(normal), along.dot(deck.basis.z))
	_boom = kit.single(&"boom")
	_head = kit.single(&"head")
	_car = kit.single(&"car")
	_ramp = kit.single(&"ramp")
	kit.box("Platform", deck.translated_local(Vector3.DOWN * .07), Vector3(1.266, .14, 1.02))
	kit.box("Trail", tongue.translated_local(Vector3(0., -.029, run * .5)),
			Vector3(.98, .058, run))
	var cage := upright(deck)
	for i in 2:
		var rail := cage.translated_local(Vector3((2*i-1)*.566, .34, 0.))
		kit.guard("Rail%d" % i, rail, Vector3(.09, .67, .79))
	kit.guard("Guard", cage.translated_local(Vector3(0., .331, -.415)), Vector3(1.131, .656, .10))


# The four cable eyes move vertically from the deck, including on cross
# slopes. Tilting the rails inwards would trap a standing pilot at 22°.
static func upright(floor_pose: Transform3D) -> Transform3D:
	return Transform3D(Basis(floor_pose.basis.x, Vector3.UP, floor_pose.basis.z), floor_pose.origin)


func draw(kit: Kit, rise: float, deploy: float) -> void:
	var extend := smoothstep(.46, .72, deploy)
	var lower := smoothstep(.72, 1., deploy)
	var open := smoothstep(.86, 1., deploy)
	var start := _aft.socket.origin - Vector3.UP * .26
	# Keep the boom rigid on its bearing. Cutting across this arc would
	# put the Bison's inner boarding rail through the starboard cylinder.
	var reach := _stowed.slerp(_out.normalized(), extend) * _out.length()
	var boom_frame := Basis.looking_at(-reach).scaled_local(Vector3(1., 1., reach.length()))
	_boom.transform = Transform3D(boom_frame, start)
	_head.transform = Transform3D(_level, start + reach)
	var high := _head.position - Vector3.UP * lerpf(1.28, 1.55, smoothstep(.2, .46, deploy))
	var car := Transform3D(_level.slerp(deck.basis, lower),
			high.lerp(deck.origin + Vector3.UP * rise, lower))
	_car.transform = upright(car)
	var pitch := lerpf(-1.37, _pitch, open)
	var orientation := car.basis * Basis(Vector3.RIGHT, pitch)
	_ramp.transform = Transform3D(orientation.scaled_local(Vector3(1., 1., run)),
			car * (Vector3.BACK * HINGE))
	for i in EYES.size():
		var eye: Vector3 = EYES[i]
		var at := _car.transform * (eye + Vector3.UP * .703)
		var line := _head.transform * (eye - Vector3.UP * .052) - at
		var axis := line.normalized()
		var wire := Basis.looking_at(Vector3.FORWARD.slide(axis), axis)
		wire = wire.scaled_local(Vector3(1., line.length(), 1.))
		kit.pose(&"cable", i, Transform3D(wire, at), 0.)
