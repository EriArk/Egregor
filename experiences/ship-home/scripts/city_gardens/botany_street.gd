# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Compact orchard forms for the north boulevard and its winter gardens.
## Draw only. The raised soil, camera contact, parent frame and seal belong
## to Fabric. Preserve its two budgets, including the view down a long lane.
const Brush = preload("botany_mesh.gd")
const Beds = preload("botany_beds.gd")
const K = Brush.K
const Y := Vector3.UP
const BARK := Color("85543e")
const OLIVE := Color("91bc54")
const BAY := Color("277767")


static func tree(k: K, p: Vector3, height: float, yaw: float, bloom: Color) -> void:
	var pen := Brush.new(k)
	var cool := bloom.g > bloom.r
	var lean := Brush.direction(yaw)
	var seed := yaw + .23 * p.x + .17 * p.z
	var bend := p + (Y * .354 + lean * .024) * height
	var shoulder := p + (Y * .58 - lean * .026) * height
	var crown := p + (Y * .804 + lean * .046) * height
	var light := Color("83cd83") if cool else Color("b9ce58")
	k.use(K.FRAME)
	pen.stem(PackedVector3Array([p - Y * .024, bend, shoulder, crown]),
			PackedFloat32Array([.063 * height, .041 * height, .029 * height, .011 * height]), BARK, 6, seed)
	var rim := pen.spray(crown, lean, Vector3(.189, .158, .18) * height, BAY, light, seed, 4)
	k.use(K.CARVING)
	for i in 4:
		var ray := Brush.direction(yaw + i * Brush.GOLDEN)
		pen.stem(PackedVector3Array([p + Y * .109 * height, p + (ray * .113 - Y * .013) * height]),
				PackedFloat32Array([height * .035, height * .012]), BARK, 3, seed + i)
		var reach := (rim[i] - crown).normalized()
		pen.blade(rim[i] - reach * .058 * height, (reach * .082 + Y * .051) * height,
				.031 * height, .023 * height, OLIVE, Brush.TIPS)
	for i in 3:
		var phase := yaw + i * 2.14 + .17 * sin(seed + 4.3 * i)
		var ray := Brush.direction(phase)
		var side := Y.cross(ray)
		var fork := bend.lerp(shoulder, .11 + .32 * i)
		var limb := fork + (ray * .117 + Y * .091 + side * .025) * height
		var tip := p + (ray * (.207 - .019 * i) + Y * (.552 + i * .087)) * height
		var dye := BAY.lerp(OLIVE, .22 + .16 * i)
		k.use(K.FRAME)
		pen.stem(PackedVector3Array([fork, limb, tip]),
				PackedFloat32Array([height * .025, height * .017, height * .008]), BARK, 3, phase)
		pen.spray(tip, ray, Vector3(.176, .136, .198) * height, BAY.darkened(.19),
				dye.lerp(light, .62), seed + i, 4, .18)
		_scion(pen, limb, ray, side, height, bloom, phase, cool)
	k.use(K.FRAME)


static func _scion(pen: Brush, elbow: Vector3, ray: Vector3, side: Vector3,
		h: float, colour: Color, phase: float, cool: bool) -> void:
	var bud := elbow + (ray * .106 - side * .133 + Y * .068) * h
	pen.k.use(K.CARVING)
	pen.stem(PackedVector3Array([elbow, bud]), PackedFloat32Array([.014 * h, .007 * h]), BARK, 3, phase)
	var rim := pen.spray(bud, -side, Vector3(.119, .083, .117) * h, BAY, OLIVE, phase, 4, -.24)
	var stalk := bud + (ray * .033 - side * .051 - Y * .065) * h
	pen.stem(PackedVector3Array([bud, stalk]), PackedFloat32Array([.006 * h, .004 * h]), OLIVE, 3, phase, false)
	pen.fruit(stalk, h * .031, Color("e39c39") if cool else colour, phase)
	for sign_x: float in K.SIDES:
		var d := (ray + side * sign_x * .72).normalized()
		pen.blade(bud, (d * .136 + Y * .033) * h, .032 * h, .021 * h, BAY, OLIVE)
		var node := bud + (d * .062 + Y * .03) * h
		pen.blade(node, (d * .066 + Y * .046) * h, .022 * h, .011 * h, OLIVE, Brush.TIPS)
	pen.k.use(K.INSIDE)
	var face := (ray - side + Y * .47).normalized()
	pen.bloom(rim[0], face, h * .047, colour, Brush.HONEY, phase)


# Optional replacement for a ground-level spray in Court._arbour or
# Garden._plot. Preserve the sheet and four triangles per original leaf.
static func underplant(k: K, p: Vector3, size: float, angle: float, dye: Color, count := 7) -> void:
	Beds.new(k).rosette(p, size, dye, angle, count)
