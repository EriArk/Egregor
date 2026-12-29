# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_mesh.gd"
## Only rooted plants in the existing planters and survey-approved sweeps.
## The meadows, lawns and wild banks have their own generators.
const PINE := Color("175a4e")
const EMERALD := Color("358756")
const LIME := Color("9dc455")
const SEDGE := Color("6fba75")
const IVORY := Color("fff4cf")


func _init(bench: K) -> void:
	super(bench)


# Curving leaves emerge with a high central spear and fall over at the
# edge of the clump. The lower tier shades the roots of the upper one.
func rosette(p: Vector3, size: float, colour: Color, turn: float, count: int) -> void:
	var shade := colour.lerp(PINE, .64)
	for i in count:
		var a := turn + GOLDEN * i
		var ray := direction(a)
		var t := float(i) / count
		var opening := size * (.98 - .49 * t)
		var rise := size * (.16 + .57 * t + .14 * sin(a))
		var tip := colour.lerp(LIME, .19 + .41 * t)
		blade(p, ray * opening + Y * rise, size * (.147 + .042 * (i % 2)), size * .216, shade, tip)


# At a distance the stems and the different leaf heights still read as
# a single shrub. The two flower habits share its footprint, not its rhythm.
func drift(size: float, turn: float, colour: Color) -> void:
	var phase := turn + .27 * k.frame.origin.x - .41 * k.frame.origin.z
	var tall := sin(phase * 3.7) > .0
	var dye := EMERALD.lerp(SEDGE, .33 + .28 * cos(phase))
	k.use(K.CARVING)
	rosette(-Y * .018, size * .66, dye, phase, 8)
	for i in 3:
		var a := phase + GOLDEN * i
		var ray := direction(a)
		var root := ray * (.177 * size) - Y * .026
		var joint := root + (ray * .071 + Y * (.34 - .062 * i)) * size
		var p := joint + (ray * .053 + Y * (.32 + .09 * cos(phase + i))) * size
		var tone := colour.lerp(IVORY, .13 * i)
		k.use(K.CARVING)
		rosette(joint, size * (.41 - .032 * i), dye, a, 5)
		if tall and i == 0:
			stem(PackedVector3Array([root, joint]), PackedFloat32Array([size * .042, size * .028]),
					EMERALD, 3, a, false)
			k.use(K.INSIDE)
			spire(joint, size * .81, a, colour, 4)
		else:
			stem(PackedVector3Array([root, joint, p]), PackedFloat32Array([size * .034, size * .027, size * .014]),
					dye, 3, a, false)
			var face := (ray * .83 + Y * (.92 + .24 * sin(a))).normalized()
			for sign_x: float in K.SIDES:
				blade(joint, (Y * .17 + ray * .098 + Y.cross(ray) * sign_x * .18) * size,
						size * .062, size * .085, dye, LIME)
				var sepals := (ray + Y.cross(ray) * sign_x) * .077 - Y * .042
				blade(p, sepals * size, .034 * size, .022 * size, PINE, dye)
			k.use(K.INSIDE)
			bloom(p, face, size * (.178 - i * .022), tone, HONEY, a, 5, .34)
			if not tall and i < 2:
				var q := p + (Y.cross(ray) * .168 - Y * .041) * size
				stem(PackedVector3Array([joint, q]), PackedFloat32Array([.021 * size, .012 * size]), dye, 3, a, false)
				bloom(q, (face + Y.cross(ray)).normalized(), size * .107, tone.lerp(IVORY, .39), HONEY, a, 4, .59)


# The two high curved beds use this as an evergreen ground layer. Preserve
# their active Joinery frame. These leaves root just below the soil line.
func cushion(p: Vector3, r: Vector3, colour: Color, turn: float) -> void:
	var foot := p - Y * r.y * .574
	rosette(foot, r.x * .89, colour, turn, 8)
	stem(PackedVector3Array([foot, p + Y * .185]), PackedFloat32Array([.029, .016]), PINE, 3, turn, false)
	for i in 3:
		var a := turn + i * GOLDEN
		var ray := direction(a)
		var root := foot + ray * r.x * .32
		var head := root + (ray * .26 + Y * (.72 + .16 * sin(a))) * r.y
		stem(PackedVector3Array([root, head]), PackedFloat32Array([.024, .014]), PINE, 3, a, false)
		rosette(head, r.x * .54, colour.lerp(SEDGE, .17 * i), a, 5)


# A raceme of bells along a bent stem. Flower throats lighten and tighten
# towards the young end. The last flower opens upwards.
func spire(root: Vector3, size: float, turn: float, colour: Color, bells := 7) -> void:
	var out := direction(turn)
	var joint := root + (Y * .36 + out * .082) * size
	var peak := root + (Y * .98 + out * .117 - Y.cross(out) * .059) * size
	stem(PackedVector3Array([root, joint, peak]), PackedFloat32Array([.023 * size, .018 * size, .009 * size]),
			EMERALD, 3, turn, false)
	for i in 3:
		var ray := direction(turn + GOLDEN * i)
		blade(root.lerp(joint, .19 + .23 * i), (ray * .19 + Y * .18) * size,
				.056 * size, .074 * size, PINE, LIME)
	for i in bells:
		var t := float(i) / (bells - 1)
		var a := turn + GOLDEN * i
		var face := (direction(a) * (1. - t) + Y * (.46 + t)).normalized()
		var tone := colour.lerp(IVORY, .51 * t)
		bloom(joint.lerp(peak, t), face, (.142 - .071 * t) * size,
				tone, HONEY, a, 4, .43 + .34 * t)


# Retain the orchard's district-specific palette. The stalks lean toward
# different sides of a walk instead of presenting one face to the camera.
func flower(p: Vector3, size: float, turn: float, species: Array, second: bool) -> void:
	var ray := direction(turn)
	var side := Y.cross(ray)
	var leaf: Color = species[3]
	var ink: Color = species[int(second)]
	var petals: int = species[4]
	var cup: float = species[5]
	var h := size * (.51 + .097 * cos(turn * 1.7))
	var joint := p + (Y * .48 - ray * .096) * h
	var peak := p + (Y + ray * .109 + side * .092) * h
	var face := (ray * .84 + Y * (.78 + .29 * cos(turn))).normalized()
	stem(PackedVector3Array([p - Y * .132, joint, peak]), PackedFloat32Array([.021 * size, .017 * size, .01 * size]),
			leaf, 3, turn, false)
	for i in 3:
		var d := direction(turn + GOLDEN * i)
		blade(p.lerp(joint, .17 + .34 * i), (d * .207 + Y * (.091 + .026 * i)) * size,
				size * .066, size * .071, PINE, leaf.lerp(LIME, .48))
	bloom(peak, face, .188 * size, ink, species[2], turn, petals, cup)
	var bud := joint + (Y * .121 - side * .14) * size
	stem(PackedVector3Array([joint, bud]), PackedFloat32Array([.015 * size, .008 * size]), leaf, 3, turn, false)
	bloom(bud, (Y - side).normalized(), .081 * size, ink.lerp(IVORY, .32), HONEY, turn, 4, .64)
