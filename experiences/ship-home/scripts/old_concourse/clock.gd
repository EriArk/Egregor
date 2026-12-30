# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Station regulator, in metres. Origin at the spindle, +Z towards the reader.
## The owner supplies motion. Nothing advances on a frame or a wall clock.

const Forming := preload("../nearshore_arch/forming.gd")

var _hour: MeshInstance3D
var _minute: MeshInstance3D
var _first: MeshInstance3D
var _second: MeshInstance3D


func _init() -> void:
	name = "Regulator"
	var press := Press.new()
	add_child(press.casework())
	_hour = press.blade(true)
	_minute = press.blade(false)
	_first = press.sweep(false)
	_second = press.sweep(true)
	for hand: MeshInstance3D in [_hour, _minute, _first, _second]:
		add_child(hand)
	press.k.root.free()


## All four angles in radians, clockwise from twelve as seen from +Z.
func set_angles(hour: float, minute: float, first: float, second: float) -> void:
	_hour.rotation.z = -hour
	_minute.rotation.z = -minute
	_first.rotation.z = -first
	_second.rotation.z = -second


## Independent fitting, centred on its own backplate. No transport state.
static func pier_sign() -> MeshInstance3D:
	var press := Press.new()
	var marker := press.enamel_sign()
	press.k.root.free()
	return marker


class Press extends Forming:
	const DARK := Color("112331")
	const PAPER := Color("ffeaba")
	const VERDIGRIS := Color("105552")
	const ZERO := Vector3.ZERO
	const FRONT := Basis.IDENTITY

	func _init() -> void:
		k = K.new("regulator", Transform3D.IDENTITY, 0, [JADE, K.GOLD, PAPER, GLOW, .23])

	func _part(label: String) -> MeshInstance3D:
		var part := MeshInstance3D.new()
		part.name = label
		part.mesh = k.sheet.mesh()
		part.material_override = K.Finish.shared()
		k.sheet = K.Sheet.new()
		return part

	func casework() -> MeshInstance3D:
		# A stepped sea-green casting with a polished rolled lip and a shadow
		# gap inside the bezel. The enamel face sits behind the moving hands.
		turn(ZERO, FRONT, [
			[.745, -.196, DARK, K.ENAMEL], [.808, -.159, K.CU, K.METAL],
			[.823, -.134, VERDIGRIS, K.ENAMEL], [.827, -.055, K.CU, K.METAL],
			[.868, -.038, K.GLINT, K.METAL], [.871, -.018, VERDIGRIS, K.ENAMEL],
			[.854, .026, JADE, K.ENAMEL], [.831, .066, DARK, K.ENAMEL],
			[.793, .077, K.GOLD, K.METAL], [.782, .092, K.GLINT, K.METAL],
			[.759, .096, K.CU, K.METAL], [.736, .073, DARK, K.ENAMEL],
			[.726, .035, PAPER, K.TILE]], 23)
		k.hoop(Z * .037, Z, .715, .007, .003, K.BEAM, K.ENAMEL, 96)
		k.hoop(Z * .037, Z, .552, .006, .003, K.CU, K.METAL, 80)
		for i in 60:
			var spin := Basis(Z, -TAU * i / 60.)
			var major := i % 5 == 0
			var length := .123 if major else .044
			var width := .039 if major else .012
			k.box(spin.y * (.693 - length * .5) + Z * .04,
					Vector3(width, length, .006), DARK, K.ENAMEL, spin)
			if i % 15 == 0:
				k.box(spin.y * .518 + Z * .04, Vector3(.044, .044, .006),
						FEED, K.ENAMEL, spin * Basis(Z, PI * .25))
			if major:
				var screw := (spin * Basis(Z, PI / 12.)).y * .811
				k.rod(screw + Z * .062, screw + Z * .082, .015, K.GOLD)
		for s: float in K.SIDES:
			var neck := Vector3(.205 * s, .817, -.068)
			turn(neck, DECK, [
				[.074, -.05, DARK, K.ENAMEL], [.074, .032, K.CU, K.METAL],
				[.055, .047, K.GOLD, K.METAL], [.055, .089, DARK, K.ENAMEL],
				[.037, .113, K.CU, K.METAL]], 3)
		k.drum(Vector3(0., -.876, -.052), .046, .117, K.CU)
		k.hoop(Vector3(0., -.973, -.052), Z, .072, .019, .038, K.GOLD, K.METAL, 24)
		turn(ZERO, FRONT, [
			[.073, .044, DARK, K.ENAMEL], [.073, .129, K.GOLD, K.METAL],
			[.059, .147, K.GLINT, K.METAL], [.036, .155, FEED, K.ENAMEL]], 8)
		return _part("Escapement")

	func blade(short: bool) -> MeshInstance3D:
		var reach := .394 if short else .567
		var width := .086 if short else .061
		var at := Z * (.057 if short else .077)
		plate(at + Y * (reach * .5), Vector3(width, reach, .016), .012, DARK)
		k.box(at + Y * (reach * .61) + Z * .009, Vector3(.016, reach * .54, .004),
				K.GOLD, K.METAL)
		return _part("Hour" if short else "Minute")

	func sweep(late: bool) -> MeshInstance3D:
		# Identical open sights let the two second hands be read as a pair.
		var dye := Color("00768b") if late else Color("ce3120")
		var at := Z * (.116 if late else .097)
		k.box(at + Y * .192, Vector3(.023, .748, .009), dye, K.ENAMEL)
		k.hoop(at + Y * .601, Z, .049, .019, .011, dye, K.ENAMEL, 24)
		k.box(at + Y * .668, Vector3(.018, .052, .009), dye, K.ENAMEL)
		turn(at - Y * .178, FRONT, [
			[.039, -.006, dye, K.ENAMEL], [.039, .006, dye, K.ENAMEL],
			[.02, .006, K.GOLD, K.METAL]], 4)
		return _part("LateSweep" if late else "EarlySweep")

	func enamel_sign() -> MeshInstance3D:
		# The rolled shoulders, mounting lugs and tube numerals echo Reed 03.
		plate(ZERO, Vector3(1.11, .697, .138), .202, VERDIGRIS)
		plate(Z * .074, Vector3(1.019, .637, .05), .174, K.GOLD, K.METAL)
		plate(Z * .101, Vector3(.96, .579, .03), .146, DARK)
		for s: float in K.SIDES:
			var lug := X * .547 * s
			plate(lug, Vector3(.123, .23, .111), .048, JADE)
			k.rod(lug + Z * .054, lug + Z * .078, .028, K.GOLD)
		form(X * -.169, FRONT, [
			[.137, .211, .132, .115, AMBER, K.ENAMEL],
			[.137, .211, .132, .144, SOFT, K.LIT],
			[.081, .155, .079, .144, K.GOLD, K.METAL],
			[.081, .155, .079, .115, K.CU, K.METAL]], 8, RIM)
		var stroke := PackedVector3Array()
		for i in 45:
			var upper := i <= 22
			var t := float(i if upper else i - 22) / 22.
			var a := lerpf(PI * .866, -PI * .5, t) if upper else lerpf(PI * .5, -PI * .866, t)
			stroke.append(Vector3(.146 + .111 * cos(a), (.092 if upper else -.092) + .092 * sin(a), .138))
		pipe(stroke, .028, SOFT, K.LIT, 10)
		k.rod(Vector3(.095, .0, .138), Vector3(.152, .0, .138), .028, SOFT, K.LIT)
		return _part("Reed03")
