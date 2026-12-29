# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_beds.gd"
## The verge grows through the existing soil. Nothing here replaces a
## planter wall, the water, a walking surface or a lamp socket.
const Leaf = preload("street_leaf.gd")
const MOSS := Color("6e9750")
const JADE := Color("1a6254")


func _init(kit: K) -> void:
	super(kit)


# A soft edge of moss, lower in the middle around the roots. The outer
# skirt ends below the original flat inlay, inside its eight-sided lip.
func bank(foot: Vector3, half: Vector2) -> void:
	const N := 12
	var phase := .57 * foot.x - .84 * foot.z
	var earth := JADE.lerp(Color("785437"), .46)
	# Wide beds already have permanent shrubs at the ends. The six
	# short ones need the moss even from the far end of the boulevard.
	k.use(K.FRAME if half.y <= 4. and k.kind.ends_with("_grove") else K.CARVING)
	var top := vertex(foot + Y * .532, Y, earth)
	var first := k.sheet.vertices.size()
	for layer in 2:
		for j in N:
			var angle := TAU * j / N
			var c := cos(angle)
			var s := -sin(angle)
			var a := signf(c) * pow(absf(c), .46) * (half.x - .209)
			var b := signf(s) * pow(absf(s), .46) * (half.y - .209)
			var wave := sin(phase + j * GOLDEN)
			var shoulder := .79 + .091 * wave
			var point := foot + Vector3(a, 0., b) * (shoulder if layer == 0 else 1.)
			point.y += .621 + .052 * wave if layer == 0 else .467
			var normal := Y + Vector3(c, 0., s) * (.12 if layer == 0 else 1.15)
			var tint := JADE.lerp(MOSS, .61 + .29 * wave)
			vertex(point, normal, tint if layer == 0 else earth)
	for j in N:
		tri(top, first + j, first + (j + 1) % N)
	stitch(first + N, first, N)
	k.use(K.FRAME)


# Low island thyme under three larger, curved leaves. The original foot
# determines the palette and the lift, even on opposite sides of one bed.
func verge(p: Vector3, size: float, angle: float, colour: Color, flower: Color) -> void:
	var phase := angle + p.x * .91 - p.z * .54
	var root := p + Y * size * .331
	var tone := colour.lerp(MOSS, .43 + .31 * sin(phase * 3.4))
	var cap := vertex(root + Y * size * .15, Y, tone.lightened(.14))
	var first := k.sheet.vertices.size()
	for j in 8:
		var ray := direction(phase - j * PI * .25)
		var reach := .913 + .069 * sin(2.1 * j + phase)
		var lift := .027 if j % 2 else .232
		var tip := p + (ray * reach + Y * lift) * size
		vertex(tip, ray + Y * .47, JADE.lerp(tone, .74 if j % 2 == 0 else .11))
	for j in 8:
		tri(cap, first + j, first + (j + 1) % 8)
	for j in 3:
		var ray := direction(phase + j * GOLDEN)
		var reach := (ray * (.91 - j * .17) + Y * (.053 + .137 * j)) * size
		if j == 2:
			blade(root, reach, size * .156, size * .14, tone, LIME)
		else:
			Leaf.draw(self, root, reach, size * .234, size * .184, size * .079,
					JADE, colour.lerp(LIME, .28 + j * .22))
	if flower.a > 0.:
		var ray := direction(phase + 1.7)
		var tip := root + (ray * .24 + Y * .65) * size
		stem(PackedVector3Array([root, tip]), PackedFloat32Array([.021, .014]), MOSS, 3, angle, false)
		bloom(tip, (ray + Y).normalized(), size * .202, flower, HONEY, phase, 4)


# Keep the outer leaves and their original tips at all distances. Three
# smaller rolled blades open from the core at the range of the bench.
func tuft(p: Vector3, size: float, angle: float, colour: Color, count: int) -> void:
	if count > 7 or k.sheet != k.sheets[K.FRAME]:
		rosette(p, size, colour, angle, count)
		return
	var shade := colour.lerp(PINE, .64)
	for i in count:
		var a := angle + GOLDEN * i
		var t := float(i) / count
		var delta := direction(a) * (.98 - .49 * t) + Y * (.16 + .57 * t + .14 * sin(a))
		var tint := colour.lerp(LIME, .19 + .41 * t)
		if i < count - 3:
			blade(p, delta * size, size * (.147 + .042 * (i % 2)), size * .216, shade, tint)
		else:
			k.use(K.CARVING)
			Leaf.draw(self, p, delta * size, size * .214, size * .196, size * .067, shade, tint)
	k.use(K.FRAME)


# A luminous water lily. The bronze reed and its lit core are already
# installed by Court. Gather the sepals around the neck of that same reed.
func lily(p: Vector3, lower: float, inner: float, angle: float, pale: Color) -> void:
	k.use(K.FRAME)
	for j in 8:
		var a := angle + j * PI * .25
		var ray := direction(a)
		var f := .5 + .5 * sin(j * 2.75 + angle)
		var span := (ray * (.77 + .18 * f) + Y * (.09 + .23 * f)) * lower
		blade(p, span, lower * .243, lower * .256, JADE, Color("6eb779"))
	for j in 7:
		var a := angle + j * TAU / 7. + .36
		var wave := cos(j * GOLDEN + angle)
		# The highest heel of the old outer whorl defines the flight box.
		var lift := lower * .60 - .09 if j == 3 else (.63 - .114 * wave) * inner
		var span := direction(a) * (.778 + .111 * wave) * inner + Y * lift
		Leaf.draw(self, p + Y * .09, span, inner * .238, -inner * .145, -inner * .077,
				Color("f4ad56"), pale.lightened(.18))
	k.use(K.CARVING)
	for j in 4:
		var ray := direction(angle + j * GOLDEN)
		var foot := p - Y * (.32 + .084 * j)
		Leaf.draw(self, foot, (ray * (.63 - j * .061) - Y * .081) * lower,
				lower * .159, lower * .198, lower * .056, JADE, SEDGE)
	k.use(K.FRAME)


func blossom(p: Vector3, head: Vector3, ray: Vector3, phase: float, dye: Color) -> void:
	var mid := p.lerp(head, .55) - Y.cross(ray) * .083
	stem(PackedVector3Array([p, mid, head]), PackedFloat32Array([.027, .021, .013]), K.MOSS, 3, phase, false)
	bloom(head, (ray * .68 + Y).normalized(), .277, dye, HONEY, phase, 4, .57)
