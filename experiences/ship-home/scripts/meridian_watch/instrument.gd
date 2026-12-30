# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Sun Orrery. Deck datum at the centre of the plinth, reader on +Z.
## All fittings are in metres. The caller owns both the clock and the crossing.
const Clock := preload("../old_concourse/clock.gd")
const Forming := preload("../nearshore_arch/forming.gd")
const SPINDLE := Vector3(0., 1.62, .074)
const SHAFT := Vector3(-.698, .512, .158)
const WHEEL := .224
const PINION := .140
const PARTNER := SHAFT + Vector3.UP * (WHEEL + PINION)
const METER := Vector3(.234, .298, .282)
const TRAVEL := 1.15
const PORT := Vector3(.69, .858, .158)

var _clock := Clock.new()
var _crank: MeshInstance3D
var _pinion: MeshInstance3D
var _needle: MeshInstance3D
var _light := StandardMaterial3D.new()


func _init(walk_layer: int = 8) -> void:
	name = "MeridianWatch"
	var shop := Foundry.new(walk_layer)
	shop.mount(self)
	_clock.position = SPINDLE
	add_child(_clock)
	for piece in _clock.get_children():
		if piece is MeshInstance3D:
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crank = shop.gear(self, SHAFT, WHEEL, 16, true)
	_pinion = shop.gear(self, PARTNER, PINION, 10, false)
	_needle = shop.pointer(self)
	# A single isolated glass circuit. No change to the shared enamel or room light.
	_light.albedo_color = Color("103941")
	_light.metallic = .24
	_light.roughness = .23
	_light.emission_enabled = true
	_light.emission = Color("70ffe2")
	shop.glazing(self, _light)
	var face := Marker3D.new()
	face.name = "Face"
	face.position = Vector3(0., SPINDLE.y, .6)
	# Room for the camera's swept sphere in front of the base.
	face.scale = Vector3.ONE * 2.5
	add_child(face)
	display(0., 0., 0., 0., 0., 0.)


func display(hour: float, minute: float, first: float, second: float,
		drive: float, signal_level: float) -> void:
	_clock.set_angles(hour, minute, first, second)
	var turn := (1. - clampf(drive, 0., 1.)) * PI * .5
	_crank.rotation.z = turn
	# One half-tooth of initial clearance where the two pitch circles touch.
	_pinion.rotation.z = PI / 10. - turn * WHEEL / PINION
	var strength := clampf(signal_level, 0., 1.)
	_needle.rotation.z = lerpf(TRAVEL, -TRAVEL, strength)
	_light.emission_energy_multiplier = 1.18 * strength


class Foundry extends Forming:
	const BLUE := Color("173852")
	const COPAL := Color("a9633c")
	const SUN := Color("ffdb83")
	const FRONT := Basis.IDENTITY
	const AXLE := Vector3(.968, 1.62, -.11)

	func _init(layer: int) -> void:
		k = K.new("meridian", Transform3D.IDENTITY, layer, [TEAL, SUN, IVORY, MINT, .24])
		k.root.name = "Cradle"

	func mount(host: Node3D) -> void:
		_foot()
		_yoke()
		_bearings()
		_scale()
		k.solid(Y * .91, Vector3(2.04, 1.82, .76))
		host.add_child(k.root)
		_part(k.root, "Casting", Vector3.ZERO, K.Finish.shared())

	func _part(host: Node3D, label: String, p: Vector3, coat: Material) -> MeshInstance3D:
		var part := MeshInstance3D.new()
		part.name = label
		part.mesh = k.sheet.mesh()
		part.position = p
		part.material_override = coat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(part)
		k.sheet = K.Sheet.new()
		return part

	func _foot() -> void:
		# Rolled bronze shoe and a narrower shoulder carrying both trunnions.
		form(Vector3.ZERO, DECK, [
			[1.038, .394, .118, 0., GASKET, K.ENAMEL],
			[1.038, .394, .118, .069, K.CU, K.METAL],
			[1.013, .369, .098, .092, SUN, K.METAL],
			[1.013, .369, .098, .117, BLUE, K.ENAMEL],
			[.978, .337, .082, .175, TEAL, K.ENAMEL],
			[.978, .337, .082, .207, K.GOLD, K.METAL],
			[.957, .316, .073, .226, JADE, K.ENAMEL]], 2)
		for s: float in K.SIDES:
			var seat := Vector3(.861 * s, 0., -.095)
			form(seat, DECK, [
				[.173, .206, .053, .168, K.CU, K.METAL],
				[.173, .206, .053, .254, K.GOLD, K.METAL],
				[.125, .14, .047, .319, JADE, K.ENAMEL],
				[.075, .09, .034, 1.41, K.CU, K.METAL, Vector2(.107 * s, 0.)],
				[.096, .106, .04, 1.524, SUN, K.METAL, Vector2(.107 * s, 0.)]], 2)
			k.beam(seat + Vector3(0., .313, .134), Vector3(s * .968, 1.408, -.004),
					.039, .023, K.GOLD, K.METAL)
			k.beam(seat + Y * .26 - Z * .08, Vector3(.32 * s, 1.17, -.211),
					.112, .108, COPAL, K.WOOD)

	# Concentric brass and light pipes share the circular saddle.
	func _bow(a: float, b: float, steps: int, z: float) -> PackedVector3Array:
		var points := PackedVector3Array()
		for i in steps + 1:
			var t := lerpf(a, b, float(i) / steps)
			points.append(Vector3(AXLE.x * sin(t), AXLE.y + AXLE.x * cos(t), z))
		return points

	func _yoke() -> void:
		pipe(_bow(-PI * .5, PI * .5, 32, AXLE.z), .065, K.CU, K.METAL, 8)
		k.hoop(SPINDLE - Z * .217, Z, .75, .054, .052, K.CU, K.METAL, 36)
		for s: float in K.SIDES:
			var axle := Vector3(s * AXLE.x, AXLE.y, AXLE.z)
			k.rod(axle - X * s * .216, axle, .082, K.GOLD)
			turn(axle, FRONT, [
				[.091, -.106, K.CU, K.METAL], [.13, -.071, BLUE, K.ENAMEL],
				[.13, .136, K.GOLD, K.METAL], [.103, .164, SUN, K.METAL],
				[.072, .164, JADE, K.ENAMEL], [.057, .191, TEAL, K.GLASS]], 4)
			k.rod(axle + Z * .188, axle + Z * .216, .037, K.GOLD, K.METAL, .026, 6)
			# Each strap closes around the arch and seats against the old case.
			for angle: float in [.19, .88, 1.42]:
				var swing := Basis(Z, angle * s)
				var at := Y * AXLE.y + swing.y * .904 - Z * .048
				k.box(at, Vector3(.081, .244, .102), BLUE, K.ENAMEL, swing)
				k.box(at + Z * .058, Vector3(.054, .21, .026), SUN, K.METAL, swing)
		var crown := Vector3(0., AXLE.y + AXLE.x, -.049)
		plate(crown, Vector3(.221, .221, .117), .034, K.GOLD, K.METAL, Basis(Z, PI * .25))
		k.hoop(crown + Z * .067, Z, .093, .031, .04, BLUE, K.ENAMEL, 16)
		k.rod(crown + Z * .053, crown + Z * .09, .055, AMBER, K.LIT)

	func _bearings() -> void:
		plate(Vector3(-.698, .615, -.015), Vector3(.496, .844, .153), .161, BLUE)
		for at: Vector3 in [SHAFT, PARTNER]:
			k.rod(at - Z * .116, at + Z * .025, .061, K.CU)
		# A curved feed from the scale to the little casting of the launch.
		pipe(PackedVector3Array([
			Vector3(.564, .584, .035), Vector3(.578, .734, .035),
			Vector3(.636, .819, .035), PORT - Z * .094]), .041, K.GOLD)
		turn(PORT, FRONT, [
			[.123, -.19, BLUE, K.ENAMEL], [.186, -.11, JADE, K.ENAMEL],
			[.186, .027, K.CU, K.METAL], [.165, .063, SUN, K.METAL],
			[.144, .063, GASKET, K.ENAMEL], [.135, .038, LENS, K.GLASS]], 5)
		var ship := PORT + Z * .073
		k.face(ship + Vector3(-.081, -.059, 0.), ship + Vector3(.061, -.059, 0.),
				ship + Vector3(.119, -.008, 0.), ship + Vector3(-.118, -.008, 0.), BLUE, K.ENAMEL)
		k.box(ship + Y * .022, Vector3(.144, .062, .015), BLUE, K.ENAMEL)
		k.box(ship + Y * .058, Vector3(.175, .014, .021), SUN, K.METAL)
		for i in 3:
			k.box(ship + Vector3((i - 1) * .044, .024, .01), Vector3(.025, .03, .01), IVORY, K.LIT)

	func _scale() -> void:
		var centre := METER + Y * .148
		form(centre, FRONT, [
			[.558, .245, .113, -.339, JADE, K.ENAMEL],
			[.558, .245, .113, -.11, TEAL, K.ENAMEL],
			[.532, .224, .098, -.062, K.CU, K.METAL],
			[.517, .21, .086, -.035, SUN, K.METAL],
			[.483, .191, .071, -.035, BLUE, K.ENAMEL],
			[.466, .178, .056, -.047, IVORY, K.TILE]], 3)
		var pivot := METER - Z * .041
		var arc := PackedVector3Array()
		for i in 17:
			var spin := Basis(Z, lerpf(TRAVEL, -TRAVEL, i / 16.))
			var major := i % 4 == 0
			var length := .071 if major else .032
			var dye := FEED if i == 0 else TEAL if i >= 12 else BLUE
			arc.append(pivot + spin.y * .249)
			k.box(pivot + spin.y * (.316 - length * .5),
					Vector3(.019 if major else .009, length, .009), dye, K.ENAMEL, spin)
		pipe(arc, .006, K.CU, K.METAL, 4)
		for s: float in K.SIDES:
			var screw := centre + X * s * .403
			k.rod(screw - Z * .048, screw - Z * .022, .032, K.CU)
			k.box(screw - Z * .02, Vector3(.038, .009, .006), GASKET, K.ENAMEL, Basis(Z, s * .57))
		k.rod(pivot - Z * .014, METER + Z * .036, .043, K.GOLD)
		k.rod(METER + Z * .036, METER + Z * .044, .026, BLUE, K.ENAMEL)

	func gear(host: Node3D, at: Vector3, pitch: float, teeth: int, crank: bool) -> MeshInstance3D:
		var metal := K.GOLD if crank else K.CU
		var rim := pitch - .022
		k.hoop(Vector3.ZERO, Z, rim, .028, .048, metal, K.METAL, 2 * teeth)
		for i in teeth:
			var spin := Basis(Z, TAU * i / teeth)
			k.box(spin.y * (pitch - .005), Vector3(.036, .046, .039), metal, K.METAL, spin)
		var spokes := 6 if crank else 5
		for i in spokes:
			var spin := Basis(Z, TAU * i / spokes)
			k.box(spin.y * rim * .5, Vector3(.027, rim - .027, .031), metal, K.METAL, spin)
		k.rod(-Z * .031, Z * .043, .056, metal, K.METAL, .047, 12)
		if crank:
			plate(Vector3(0., .08, .058), Vector3(.069, .223, .04), .032, FEED)
			var grip := Y * .154
			k.rod(grip + Z * .067, grip + Z * .159, .025, COPAL, K.WOOD, .039)
			k.rod(grip + Z * .156, grip + Z * .176, .04, AMBER, K.LIT)
		k.rod(Z * .039, Z * (.088 if crank else .064), .024, SUN, K.METAL, .022, 6)
		return _part(host, "Crank" if crank else "Pinion", at, K.Finish.shared())

	func pointer(host: Node3D) -> MeshInstance3D:
		k.box(Y * .135, Vector3(.023, .292, .014), FEED, K.ENAMEL)
		k.box(Y * .206, Vector3(.043, .043, .019), FEED, K.ENAMEL, Basis(Z, PI * .25))
		return _part(host, "FerryNeedle", METER, K.Finish.shared())

	func glazing(host: Node3D, coat: Material) -> void:
		for s: float in K.SIDES:
			pipe(_bow(.19 * s, 1.42 * s, 16, -.047), .022, MINT)
		k.rod(PORT + Z * .037, PORT + Z * .053, .139, MINT, K.GLASS, .139, 24)
		_part(host, "SignalGlass", Vector3.ZERO, coat)
