# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island metres. The route datum is the underside of the pallet, including
## on the empty leg. Both the field map and the movers use this same curve.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const GATES := [21.,47.,73.]
const PRESS := Vector3(-78,0,68)
const DECK := 1.06
const LOAD := 89.
const BAY := 101.
const DOOR := 96.
const IDS := ["freight/01","freight/02","freight/03","freight/04"]
const ENAMEL := [Color("e19527"),Color("138a94"),Color("bf5032"),Color("284964")]
const LIGHT := [Color("ffdc7e"),Color("64ffe4"),Color("ff9875"),Color("b2e5ff")]

static func pad(i: int) -> Vector3:
	return Vector3(GATES[i],DECK,LOAD)

static func receive(i: int) -> Vector3:
	return PRESS + X*(-1.8 if i == 0 else 1.8) + Y*DECK

static func panel(i: int) -> Vector3:
	if i == 3:
		return PRESS + Vector3(0,1.4,-2.85)
	return Vector3(GATES[i]-3.15,1.4,85.6)

static func stops() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for i in IDS.size():
		var p := panel(i)
		list.append({"id":IDS[i], "number":i+1, "point":Vector3(p.x,0,p.z-1.2),
			"lever":p,"gate":Vector3(GATES[i],0,DOOR) if i<3 else PRESS})
	return list

# Round only the upper elbows. In particular, never cut diagonally across
# the Wayfarer departure strip or begin descending over a neighbouring roof.
class Path:
	var points := PackedVector3Array()
	var distances := PackedFloat32Array()
	var heading := PackedFloat32Array()
	var length := 0.

	func _add(p: Vector3) -> void:
		if not points.is_empty():
			length += points[-1].distance_to(p)
		points.append(p)
		distances.append(length)

	func _init(corners: Array, reverse: bool) -> void:
		_add(corners.front())
		for j in range(1,corners.size()-1):
			var a: Vector3 = corners[j-1]
			var b: Vector3 = corners[j]
			var c: Vector3 = corners[j+1]
			var cut := minf(12.,.42*minf(a.distance_to(b),b.distance_to(c)))
			var entry := b.move_toward(a,cut)
			var exit := b.move_toward(c,cut)
			for m in 13:
				var t := m/12.
				_add(entry.lerp(b,t).lerp(b.lerp(exit,t),t))
		_add(corners.back())
		# The two-ended tug backs away from the pad. Its coupling never
		# spins round at either handover, even on the vertical straights.
		var yaw := PI if reverse else 0.
		for j in points.size():
			var d := points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]
			if reverse:
				d = -d
			if absf(d.x)+absf(d.z) > .0001:
				yaw = atan2(-d.x,-d.z)
			heading.append(yaw)

	func sample(t: float, reduced: bool) -> Transform3D:
		# Trapezoidal speed profile. Integrating the ramps gives a small
		# vertical lift at first contact and no dwell at intermediate bends.
		const RAMP := .16
		var f := clampf(t,0.,1.)
		var r := minf(f,1.-f)
		var u := (r*r/(2.*RAMP) if r<RAMP else r-RAMP*.5)/(1.-RAMP)
		var arc := (u if f<.5 else 1.-u)*length
		var b := clampi(distances.bsearch(arc),1,points.size()-1)
		var a := b-1
		var mix := clampf((arc-distances[a])/(distances[b]-distances[a]),0.,1.)
		var at := points[a].lerp(points[b],mix)
		var yaw := lerp_angle(heading[a],heading[b],mix)
		var axes := Basis(Vector3.UP,yaw)
		if not reduced:
			var bank := angle_difference(heading[maxi(0,a-1)],heading[mini(b+1,heading.size()-1)])
			axes *= Basis(Vector3.BACK,clampf(bank*.10,-.068,.068))
		return Transform3D(axes,at)

var out: Path
var back: Path

func _init(i: int) -> void:
	var a := pad(i)
	var b := receive(i)
	var z := 33. if i == 0 else 39.
	var h := 36. if i == 0 else 43.
	var high := 52. if i == 0 else 56.
	out = Path.new([a,Vector3(a.x,h,a.z),Vector3(a.x,h,z),
		Vector3(-56,high,z),Vector3(b.x,high,z),Vector3(b.x,high,b.z),b],false)
	z = 27. if i == 0 else 31.
	high = 59. if i == 0 else 64.
	back = Path.new([b,Vector3(b.x,high,b.z),Vector3(b.x,high,z),
		Vector3(a.x,high,z),Vector3(a.x,high,a.z),a],true)

func circuit() -> PackedVector3Array:
	var route := out.points.duplicate()
	route.append_array(back.points.slice(1))
	return route
