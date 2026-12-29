# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_boughs.gd"
## Four growth habits. The permanent wood follows the contact to the first
## fork. From there the leader bends with the load of the crown. Intermediate
## shoots and near leaves both grow from points on the permanent branches.
const BARK := Color("895539")
const PLUM := Color("744243")
const SAND := Color("a37756")
const COOL := Color("195c54")
const PEA := Color("acd452")
const MINT := Color("88c966")
const TEA := Color("db586c")
const PETAL := Color("ffb3a5")
const BRASS := Color("be814d")


func _init(bench: K) -> void:
	super(bench)


func grow(h: float, kind: String, radius: float, fork: Vector3, turn: float) -> void:
	habit = kind
	# Restrict extra branching to full-size trees. Small standards also
	# share their triangle budget with the lecture gardens and their lawn.
	mature = h >= (4. if kind == "bloom" else 7.)
	var seed := h * .73 + turn * 1.31
	var willow := kind == "cascade"
	var cherry := kind == "bloom"
	var cypress := kind == "spire"
	var bark := (PLUM if cherry else SAND if cypress else BARK).lerp(Color("ae7041"), .12 + .12 * sin(seed))
	var wind := direction(.39 + .47 * cos(seed))
	var heel := wind * radius * .18 + Y * h * .079
	var knee := Y * h * .247 - wind * radius * (.27 if cherry else .14)
	k.use(K.FRAME)
	if cypress:
		stem(PackedVector3Array([-Y * .106, heel, knee, fork]),
				PackedFloat32Array([radius * 1.23, radius, radius * .79, radius * .41]), bark, 7, seed)
		_cypress(h, seed, wind)
	else:
		var shift := .081 if cherry else .057
		var bend := (wind * shift + Y * .537) * h
		var shoulder := (wind * -.018 + Y * .686 + Y.cross(wind) * .027) * h
		var peak := (wind * (.087 if willow else .044) + Y * .817) * h
		stem(PackedVector3Array([-Y * .106, heel, knee, fork, bend, shoulder, peak]),
				PackedFloat32Array([radius * 1.23, radius, radius * .81, radius * .71,
						radius * .55, radius * .36, radius * .19]), bark, 8, seed)
		if willow:
			_willow(h, seed, fork, bend, shoulder, peak, bark)
		elif cherry:
			_cherry(h, seed, fork, bend, shoulder, peak, bark)
		else:
			_plane(h, seed, fork, bend, shoulder, peak, bark)
	_foot(h, radius, seed, bark, cherry)


func _foot(h: float, r: float, seed: float, bark: Color, young: bool) -> void:
	k.use(K.CARVING)
	# The roots sit inside the old drip ring. Broad seams lean out of the
	# trunk and disappear into the soil, with no horizontal cut ends.
	for i in 5:
		var ray := direction(i * GOLDEN + seed)
		var side := Y.cross(ray)
		var a := (ray * .38 + Y * (1.63 + .31 * cos(i + seed))) * r
		var b := (ray * 1.12 + Y * .45 - side * .21) * r
		var c := ray * r * (2.04 + .22 * sin(i * 3.72)) - Y * .052
		stem(PackedVector3Array([a, b, c]), PackedFloat32Array([r * .57, r * .43, r * .16]), bark, 4, seed + i)
	if young:
		# Two cane braces, tied together below the crook of the young tree.
		for sign_x: float in K.SIDES:
			var d := direction(seed) * sign_x
			var base := d * (r * 2.34) - Y * .038
			var knot := d * r * .89 + Y * h * .234
			k.rod(base, knot + Y * .068, .031, K.HONEY, K.WOOD, .026, 5)
			k.rod(knot - Y * .042, knot + Y * .017, .04, COOL, K.CLOTH, .04, 5)
		k.rod(Y * h * .234 - direction(seed) * r, Y * h * .234 + direction(seed) * r,
				.029, COOL, K.CLOTH, .029, 5)
	else:
		# Three low bronze arcs leave gaps for drainage.
		for group in 3:
			var angle := group * TAU / 3. + seed
			for j in 4:
				var a := direction(angle + j * .469)
				var b := direction(angle + (j + 1) * .469)
				var x := a * (2.48 * r) + Y * .048
				var y := b * (2.48 * r) + Y * .048
				k.face(x, x - a * .047, y - b * .047, y, BRASS, K.METAL)
				k.face(x, y, y - Y * .054, x - Y * .054, K.CU, K.METAL)


# Flattened, rising shelves. The secondary branch forks at the elbow,
# filling one side of each opening while leaving the other open to the sky.
func _plane(h: float, seed: float, fork: Vector3, bend: Vector3,
		shoulder: Vector3, peak: Vector3, bark: Color) -> void:
	var leaf := PEA.lerp(MINT, .46 + .39 * sin(seed))
	var crest := direction(seed)
	var top := bough(peak, crest, Vector3(.204, .16, .178) * h, COOL, leaf, seed, 6)
	_tufts(top, peak, h, leaf, seed)
	for i in 5:
		var a := i * GOLDEN + .26 * sin(seed * .73 + i)
		var out := direction(a)
		var side := Y.cross(out) * (-1. if i % 2 else 1.)
		var root := fork.lerp(bend, i * .32) if i < 3 else bend.lerp(shoulder, .23 + .43 * (i - 3))
		var reach := .235 - .016 * i + .016 * cos(2.7 * i + seed)
		var tip := (out * reach + Y * (.552 + .058 * i + .022 * sin(a + seed))) * h
		var elbow := root.lerp(tip, .54) + (side * .028 - Y * (.037 if i < 3 else .013)) * h
		var sun := leaf.lerp(Color("478e50"), .46 - .072 * i)
		k.use(K.FRAME)
		stem(PackedVector3Array([root, elbow, tip]),
				PackedFloat32Array([.022 * h, .015 * h, .008 * h]), bark, 4, a)
		var tips := bough(tip, out, Vector3(.163, .119, .174) * h, COOL, sun, seed - i, 6, .23)
		_tufts(tips, tip, h, sun, seed - i)
		var split := elbow + (side * .067 + Y * .038) * h
		var shoot := tip + (side * .115 - out * .079 + Y * (.097 - .023 * i)) * h
		k.use(K.CARVING)
		stem(PackedVector3Array([elbow, split, shoot]),
				PackedFloat32Array([.013 * h, .01 * h, .005 * h]), bark, 3, seed)
		var buds := bough(shoot, side, Vector3(.127, .096, .108) * h, COOL, sun.lerp(leaf, .47), a, 4, .28)
		# A pair of palmate leaves overhangs each secondary branch.
		k.use(K.INSIDE)
		for j in 2:
			var d := buds[j] - shoot
			var ray := Vector3(d.x, 0., d.z).normalized()
			_palm(buds[j], ray, h * (.071 - j * .009), sun, seed + j + i)
		if i in [0, 2]:
			# A twin winged seed just below the older wood.
			var start := elbow.lerp(tip, .56)
			var nut := start - Y * .041 * h
			stem(PackedVector3Array([start, nut]), PackedFloat32Array([.0047 * h, .0033 * h]), bark, 3, a)
			for sign_x: float in K.SIDES:
				blade(nut, (side * sign_x * .024 - Y * .041) * h, .011 * h, .008 * h,
						Color("bc7741"), Color("eabb58"), out)


func _palm(p: Vector3, out: Vector3, size: float, dye: Color, phase: float) -> void:
	var side := Y.cross(out)
	var tilt := .13 + .41 * sin(phase)
	var up := (Y - out * tilt).normalized()
	var along := (out + Y * tilt).normalized()
	var start := vertex(p, up, COOL)
	var previous := 0
	for j in 11:
		var t := (j - 5) * .224
		var d := along * cos(t) + side * sin(t)
		var lobe := j % 2 != 0
		var reach := (.98 if lobe else .68) - .19 * absf(t)
		var q := p + (d * reach + up * (.18 * cos(t) - .14 * t * t)) * size
		var ink := dye.lerp(TIPS, .41 if lobe else .13)
		var twist := sin(phase + 2. * t)
		if mature:
			# Roll each palmate lobe back over a high midrib. The
			# original serrations remain the outermost vertices.
			var rib := p.lerp(q, .57) + Y * size * ((.19 if lobe else .027) + twist * .046)
			vertex(rib, up + side * twist * .47, ink.lerp(COOL, .15 if lobe else .53))
		var next := vertex(q, up + side * t * .48 - along * (.13 + .23 * twist), ink)
		if j and mature:
			tri(start, previous - 1, next - 1)
			tri(previous - 1, previous, next)
			tri(previous - 1, next, next - 1)
		elif j:
			tri(start, previous, next)
		previous = next


func _tufts(tips: PackedVector3Array, p: Vector3, h: float, colour: Color, phase: float) -> void:
	for i in range(0, tips.size(), 2):
		var d := tips[i] - p
		var out := Vector3(d.x, 0., d.z).normalized()
		var side := Y.cross(out)
		var foot := tips[i].lerp(p, .21)
		var dye := colour.lerp(TIPS, .25 + .19 * sin(phase + i))
		k.use(K.CARVING)
		# A short dark stipule ties all three leaf bases to the bud.
		blade(tips[i], foot - tips[i], h * .008, h * .006, COOL, colour, side)
		blade(foot, (out * .067 + side * .032 + Y * .029) * h, .027 * h, .024 * h, COOL, dye)
		k.use(K.INSIDE)
		blade(foot, (out * .036 - side * .069 - Y * .013) * h, .024 * h, .026 * h, COOL, colour)
		blade(foot, (out * .046 + Y * .057) * h, .018 * h, .013 * h, colour, dye)


# Flowering cherry. A bent, low trunk carries long lateral branches. The
# pink runs along those branches from wine-coloured calyxes to pale petals.
func _cherry(h: float, seed: float, fork: Vector3, bend: Vector3,
		shoulder: Vector3, peak: Vector3, bark: Color) -> void:
	var light := PETAL.lerp(Color("ffe3bc"), .21 + .19 * cos(seed))
	var shade := Color("ab365e")
	var tips := bough(peak, direction(seed), Vector3(.204, .154, .166) * h, TEA, light, seed, 6, .14)
	_petals(tips, peak, h, light, seed)
	for i in 4:
		var a := 1.62 * i + .27 * cos(seed + i * 4.)
		var out := direction(a)
		var side := Y.cross(out)
		var root := fork.lerp(bend, .49 * i) if i < 3 else bend.lerp(shoulder, .52)
		var lift := .54 + .068 * i + .028 * cos(seed + i * 2.47)
		var end := (out * (.258 - .024 * i) + Y * lift + side * .038) * h
		var crook := root.lerp(end, .33) + (Y * .041 - side * .037) * h
		var wrist := end - (out * .064 + Y * .072 - side * .021) * h
		var tone := TEA.lerp(light, .63 + .10 * i)
		k.use(K.FRAME)
		stem(PackedVector3Array([root, crook, wrist, end]),
				PackedFloat32Array([.022 * h, .018 * h, .012 * h, .005 * h]), bark, 4, seed + i)
		tips = bough(end, out, Vector3(.153, .129, .182) * h, shade, tone, seed + i, 6, -.23)
		_petals(tips, end, h, tone, seed + i)
		# A younger upright twig comes off the bend underneath the flowers.
		var twig := end + (Y * .087 - side * .119 - out * .073) * h
		k.use(K.CARVING)
		stem(PackedVector3Array([crook, twig]), PackedFloat32Array([.012 * h, .006 * h]), bark, 3, a)
		var cluster := bough(twig, -side, Vector3(.123, .111, .123) * h, TEA, light, a, 5, .19)
		k.use(K.INSIDE)
		bloom(cluster[0], (-side + Y * .62).normalized(), .037 * h, light, HONEY, a)


func _petals(tips: PackedVector3Array, p: Vector3, h: float, colour: Color, phase: float) -> void:
	for i in range(0, tips.size(), 2):
		var d := tips[i] - p
		var out := Vector3(d.x, 0., d.z).normalized()
		var side := Y.cross(out)
		var face := (out + Y * (.31 + .48 * sin(phase + i))).normalized()
		var blush := colour.lerp(Color("fff2d8"), .39 + .34 * cos(i + phase))
		k.use(K.CARVING)
		blade(tips[i], (out * .037 + side * .051 - Y * .018) * h,
				.021 * h, .02 * h, Color("674339"), Color("8cad47"))
		k.use(K.INSIDE)
		bloom(tips[i], face, h * (.037 + .007 * cos(phase + i * 4.2)), blush, HONEY, phase + i)
		blade(tips[i], (out * .022 - side * .045 + Y * .029) * h,
				.018 * h, .008 * h, TEA, blush, face)


# Weeping willow. The long limbs rise above the line of the fork and then
# sag under their own weight. Curtains start on the actual scallop tips.
func _willow(h: float, seed: float, fork: Vector3, bend: Vector3,
		shoulder: Vector3, peak: Vector3, bark: Color) -> void:
	var tips := bough(peak, direction(seed), Vector3(.217, .17, .217) * h, COOL, MINT, seed, 6)
	_tufts(tips, peak, h, MINT, seed)
	for i in 6:
		var a := i * TAU / 6. + .105 * sin(seed + i * 3.7)
		var out := direction(a)
		var side := Y.cross(out)
		var root := fork.lerp(bend, i * .27) if i < 4 else bend.lerp(shoulder, .37 + .35 * (i - 4))
		var p := (out * (.219 + .028 * sin(seed + i * 1.7)) + Y * (.621 + .023 * i)) * h
		var knee := root.lerp(p, .48) + Y * .07 * h
		var arch := p + (Y * .026 - out * .074 + side * .031) * h
		var tint := Color("5fb17b").lerp(MINT, .5 + .47 * sin(a - seed))
		k.use(K.FRAME)
		stem(PackedVector3Array([root, knee, arch, p]),
				PackedFloat32Array([.021 * h, .016 * h, .011 * h, .006 * h]), bark, 4, a)
		tips = bough(p, out, Vector3(.158, .136, .18) * h, COOL, tint, seed + i, 6, -.42)
		for j: int in [5, 0, 1]:
			var face := (out + side * (.56 if j == 1 else -.56 if j == 5 else .0)).normalized()
			var phase := seed + 3.48 * i + j
			var length := (.216 + .074 * sin(phase * 2.49)) * h
			k.use(K.FRAME if j != 1 else K.CARVING)
			_fall(tips[j], face, length, h * .041, phase, tint)
		k.use(K.CARVING)
		var shoot := knee + (side * .125 + out * .04 + Y * .057) * h
		stem(PackedVector3Array([knee, shoot]), PackedFloat32Array([.014 * h, .007 * h]), bark, 3, a)
		bough(shoot, side, Vector3(.133, .134, .149) * h, COOL, MINT, a, 5, -.26)


# Four bends, a raised midrib and unequal margins. Connect the leaf stalks
# to the actual folds so they stay attached at either detail distance.
func _fall(start: Vector3, face: Vector3, length: float, width: float, phase: float, tint: Color) -> void:
	var side := Y.cross(face)
	var curl := side * sin(phase) * width
	var b := start + face * width * .52 - Y * length * .26
	var c := start + curl * .69 + face * width * .27 - Y * length * .66
	var d := start + curl - face * width * .25 - Y * length
	var top := vertex(start, face + Y, COOL)
	var tail := vertex(d, face - Y, tint.lerp(TIPS, .39))
	var first := k.sheet.vertices.size()
	var joints := PackedVector3Array()
	for i in 4:
		var cut := i % 2 == 1
		var at := b if i < 2 else c
		var radius := width * (1. if i < 2 else .59)
		var twist := sin(phase + 1.79 * i)
		var shade := COOL.lerp(tint, .33 + .17 * i)
		if cut:
			at = at.lerp(c if i == 1 else d, .41 + twist * .09)
			radius *= .49 if i == 1 else .53
		var ridge := at + face * radius * (.26 if cut else .64)
		var along := side * radius + Y * length * .051 * twist
		var left := at - along
		var right := at + along
		vertex(left, face * .62 - side, shade.lerp(COOL, .21))
		vertex(ridge, face - Y * (.09 * i), shade.lerp(MINT, .41))
		vertex(right, face * .72 + side, shade.lerp(tint, .24))
		if not cut:
			joints.append(left.lerp(ridge, .32))
			joints.append(right.lerp(ridge, .32))
	_pleat(top, first, 4, tail)
	for i in 2:
		var sign_x: float = K.SIDES[i]
		var away := side * sign_x
		var root := b + away * width * .68
		var fall := length * (.41 + .094 * sin(phase + sign_x))
		k.use(K.CARVING)
		_lock(joints[i], root, away * width * 1.13 - Y * fall, .49 * width, .59 * width, COOL, tint, face)
		k.use(K.INSIDE)
		_lock(joints[2 + i], c + away * width * .31, away * width * .73 - Y * fall,
				.26 * width, .54 * width, tint, tint.lerp(TIPS, .51), face)
		_lock(joints[i], root, away * width * .93 - Y * fall * .64, .31 * width, .73 * width, COOL, MINT, face)


# A willow switch rolls out from its hinge, then hangs almost vertically.
# The widest section and tip keep the spread of the original blade.
func _lock(joint: Vector3, root: Vector3, reach: Vector3, width: float, bow: float,
		base: Color, light: Color, face: Vector3) -> void:
	var side := face.cross(reach).normalized()
	var normal := reach.cross(side).normalized()
	var knee := root + reach * .47 + normal * bow
	var end := root + reach
	var start := vertex(joint, normal, base)
	var tip := vertex(end, normal - Y * .45, light)
	var first := k.sheet.vertices.size()
	var rows := 3 if mature else 1
	for i in rows:
		var at := knee
		var span := width
		var twist := 0.
		if rows == 3 and i != 1:
			at = knee.lerp(joint if i == 0 else end, .38 if i == 0 else .35)
			at.y = lerpf(knee.y, joint.y if i == 0 else end.y, .51 if i == 0 else .56)
			span *= .53 if i == 0 else .31
			twist = -.33 if i == 0 else .29
			at += side * width * twist * .44
		var dye := base.lerp(light, float(i + 1) / (rows + 1))
		var up := normal + side * twist
		vertex(at - side * span, up - side * .64, dye.lerp(base, .21))
		vertex(at + normal * span * .37, up, dye.lerp(light, .36))
		vertex(at + side * span, up + side * .64, dye)
	_pleat(start, first, rows, tip)


# A single taper supports the entire spire. Stagger each fluted edge
# vertically, with ascending, scale-like branchlets following its ridges.
func _cypress(h: float, seed: float, wind: Vector3) -> void:
	var shade := Color("164f50")
	var light := Color("8eba60")
	var foot := vertex(Y * h * .181, -Y, shade)
	var top := vertex((Y * .995 + wind * .046) * h, Y + wind * .29, light)
	var first := k.sheet.vertices.size()
	var roots := PackedVector3Array()
	const SIDES := 9
	const ROWS := 8
	for i in ROWS:
		var t := float(i) / (ROWS - 1)
		var r := (.086 + .047 * sin(.39 + t * PI) - .058 * t * t) * h
		var p := (Y * (.256 + .684 * t) + wind * (.038 * t * t + .009 * sin(t * 5.))) * h
		for j in SIDES:
			var a := seed - TAU * j / SIDES + .125 * i
			var out := direction(a)
			var wave := sin(seed + 2.1 * i + 4.89 * j)
			var at := p + out * r * (1. + .109 * wave) + Y * .028 * h * wave
			# Graded blue-green pockets between ascending yellow-green
			# scales give the spires a different rhythm from the willow.
			var band := .5 + .5 * sin(a * 3. + t * 16. + seed)
			var tone := shade.lerp(light, .07 + .55 * t + .16 * band + .08 * wave)
			tone = tone.lerp(COOL, .21 * (1. - band))
			vertex(at, out + Y * (t * .77 - .19 + .16 * wave), tone)
			if (i + j) % 2 == 0 and i < ROWS - 1:
				roots.append(at)
		if i:
			stitch(first + (i - 1) * SIDES, first + i * SIDES, SIDES)
	for i in SIDES:
		var j := (i + 1) % SIDES
		var last := first + (ROWS - 1) * SIDES
		tri(foot, first + j, first + i)
		tri(top, last + i, last + j)
	for i in roots.size():
		var p := roots[i]
		var t := p.y / h
		var ray := Vector3(p.x, 0., p.z).normalized()
		var side := Y.cross(ray)
		var length := h * (.158 - .05 * t + .019 * sin(seed + i))
		var tint := shade.lerp(light, t)
		var start := p - ray * length * .09
		k.use(K.CARVING)
		blade(start, (Y + ray * .22 + side * .19) * length, .31 * length,
				.13 * length, tint, tint.lerp(light, .47), ray)
		k.use(K.INSIDE)
		blade(start, (Y * .72 + ray * .32 - side * .39) * length, .19 * length,
				.13 * length, tint, tint.lerp(MINT, .54), ray)
		blade(start, (Y * .51 + ray * .39 + side * .29) * length, .14 * length,
				.089 * length, tint, tint.lerp(light, .41), ray)
