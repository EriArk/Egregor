# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Deck-local forward kinematics. A frame depends only on the lever travel
## and current lighter height. Pause, reverse and remount need no history.
enum Joint {
	DECK, TOWER, JIB, DRUM, CROWN, SHEAVE, SLEEVE, ROD, FALL,
	HEAD, PORT, STARBOARD, WHEEL, POINTER, PINION, SLING, COUNT
}

const PIVOT := Vector3(4.65, 4.58, -4.35)
const LIGHTER := Vector3(2.8, 0, -8.25)
const SKID := Vector3(2.8, .16, -1.15)
const HELM := Vector3(1.35, 1, -2.8)
const DIAL := Vector3(1.485, 1.294, -2.455)
const GEAR := Vector3(1.452, .644, -2.8)
const KNEE := Vector3(.51, -1.03, 0)
const CLEVIS := Vector3(1.69, -.285, 0)
const BEARING := Vector3(0, 1.50, 0)
const SOCKET := Vector3(0, .35, 0)
const SPAN := 4.35
const PITCH_RADIUS := .185
const HEIGHT := 2.80
const SPREAD := .135

var frames: Array[Transform3D] = []
var palette := PackedVector4Array()
var elevation := 0.
var payout := 0.
var retracted := 0.


func _init() -> void:
	frames.resize(Joint.COUNT)
	palette.resize(Joint.COUNT * 3)
	frames[Joint.DECK] = Transform3D.IDENTITY


# Accelerate over the first 30% of the stroke, coast, then brake to zero.
static func _travel(p: float, start: float, finish: float) -> float:
	var t := clampf((p - start) / (finish - start), 0., 1.)
	if t < .3:
		return t * t / .42
	if t > .7:
		return 1. - (1. - t) * (1. - t) / .42
	return (t - .15) / .7


func solve(progress: float, heave: float) -> void:
	var hoist := _travel(progress, 0., .30)
	var swing := _travel(progress, .30, .66)
	var land := _travel(progress, .66, .90)
	var open := _travel(progress, .90, .928)
	retracted = _travel(progress, .928, 1.)

	# The two berths lie at different radii. Cross the long arc through
	# east, folding the jib over open water. Ease it back out just before
	# the end stop to keep even the forward corners behind the bollards.
	var a := Vector2(LIGHTER.x - PIVOT.x, LIGHTER.z - PIVOT.z)
	var b := Vector2(SKID.x - PIVOT.x, SKID.z - PIVOT.z)
	var bearing := lerpf(a.angle(), b.angle(), swing)
	var reach := lerpf(a.length(), 3., smoothstep(0., .65, swing))
	var trim := maxf(0., (bearing - 1.50) / (b.angle() - 1.50))
	reach += (b.length() - 3.) * trim * trim
	elevation = acos((reach - PITCH_RADIUS) / SPAN)
	var swivel := Basis(Vector3.UP, -bearing)
	var tower := Transform3D(swivel, PIVOT)
	var arm := tower * Transform3D(Basis(Vector3.BACK, elevation), Vector3.ZERO)
	var tip := arm * Vector3(SPAN, 0, 0)
	var fairlead := tip + swivel.x * PITCH_RADIUS
	frames[Joint.TOWER] = tower
	frames[Joint.JIB] = arm
	frames[Joint.CROWN] = Transform3D(swivel, tip)

	# The bridle is rigid and the thrust bearing under the fall lets the
	# pallet keep its fore-and-aft alignment. Open both dogs under the
	# mushroom first, then recover the unloaded head.
	var bottom := fairlead
	bottom.y = lerpf(lerpf(heave, HEIGHT, hoist), SKID.y, land)
	var catch := bottom + BEARING + Vector3.UP * (2.46 * retracted)
	frames[Joint.SLING] = Transform3D(Basis.IDENTITY, bottom)
	frames[Joint.HEAD] = Transform3D(Basis.IDENTITY, catch)
	frames[Joint.PORT] = frames[Joint.HEAD].translated(Vector3.FORWARD * open * SPREAD)
	frames[Joint.STARBOARD] = frames[Joint.HEAD].translated(Vector3.BACK * open * SPREAD)

	# Drum and sheave have equal pitch radii. The fixed upper run is
	# tangent to both. The extra arc at the sheave as the arm rises is
	# exactly the arc fed over the rotating takeoff point on the drum.
	payout = fairlead.y - catch.y - SOCKET.y
	var reel := swivel * Basis(Vector3.BACK, -payout / PITCH_RADIUS)
	frames[Joint.DRUM] = Transform3D(reel, PIVOT)
	frames[Joint.SHEAVE] = Transform3D(reel, tip)
	# Turn the eight wire facets with the sheave, above the free swivel.
	var fall := Basis(swivel.x, Vector3.UP * payout, swivel.z)
	frames[Joint.FALL] = Transform3D(fall, catch + SOCKET)

	# Two real cylinders share each cross-pin. Slide the chrome rods
	# inside the barrels without stretching their end bearings.
	var heel := tower * KNEE
	var knuckle := arm * CLEVIS
	var axis := (knuckle - heel).normalized()
	var along := Basis(axis, swivel.z.cross(axis), swivel.z)
	frames[Joint.SLEEVE] = Transform3D(along, heel)
	frames[Joint.ROD] = Transform3D(along, knuckle)

	var crank := TAU * (hoist + 1.5 * swing - land + .25 * retracted)
	var head := Basis(Vector3.UP, -PI * .5)
	var needle := lerpf(1.77, -1.77, hoist - land)
	frames[Joint.WHEEL] = Transform3D(head * Basis(Vector3.BACK, crank), HELM)
	frames[Joint.POINTER] = Transform3D(head * Basis(Vector3.BACK, needle), DIAL)
	frames[Joint.PINION] = Transform3D(head * Basis(Vector3.BACK, -2. * crank), GEAR)
	for j in Joint.COUNT:
		var m := frames[j]
		for i in 3:
			var axis_i := m.basis[i]
			palette[3 * j + i] = Vector4(axis_i.x, axis_i.y, axis_i.z, m.origin[i])
