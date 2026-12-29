# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_boughs.gd"
## An evergreen with waxy, arching leaves. Its warm and cool varieties
## share the municipal cutting envelope and keep different fruit and tips.
const Leaf = preload("street_leaf.gd")
const BAY := Color("246a55")
const BUD := Color("a8c852")
const PEEL := Color("ef9c32")
const RUSSET := Color("91392b")
var _base: Vector3
var _size: float
var _cool: bool
var _wax: Color


func _init(kit: K) -> void:
	super(kit)
	habit = "fan"
	mature = false


# The north hall can cull Fretwork before Household on Near. Keep the
# whole fruiting lateral on one sheet, including the small hanging pair.
# The parent bough supplies a real crotch on its permanent lower lip.
func _split(p: Vector3, root: Vector3, a: Vector3, b: Vector3, unit: float,
		shade: Color, warm: Color, phase: float) -> void:
	var wave := sin(phase * 1.67)
	var split := .5 + .062 * wave
	var brow := a.lerp(b, split)
	var node := p.lerp(brow, .76)
	node.y = root.y + unit * (.18 + .062 * wave)
	k.use(K.CARVING)
	stem(PackedVector3Array([root, node]), PackedFloat32Array([.034 * unit, .018 * unit]),
			Color("756133"), 3, phase)
	var dye := shade.lerp(warm, .61 + .11 * wave)
	brow.y = node.y + unit * (.39 + .12 * wave)
	blade(node, brow - node, unit * .245, unit * .183, shade, warm)
	for side: float in K.SIDES:
		var end := a.lerp(b, split + side * .31)
		end.y = node.y - unit * (.36 + side * wave * .21)
		Leaf.draw(self, node, end - node, .173 * unit, .12 * unit, .048 * unit, shade, dye)


# Roll a single broad blade out of a shoulder and over the edge of each
# old spray. The two sides open at different heights. Leave a slit to
# the next blade, and turn the longest tips down inside the drip line.
func _curl(p: Vector3, bud: Vector3, unit: float, dye: Color, phase: float) -> void:
	var ray := (bud - p).slide(Y).normalized()
	var side := Y.cross(ray)
	var wave := sin(phase * 1.3)
	var cant := cos(phase * 2.1)
	var droop := .25 + .22 * wave
	var start := p.lerp(bud, .43) + Y * unit * .24
	var slack := maxf(0., _size * .321 - (bud - _base).slide(Y).length())
	var extra := minf(unit * (.39 + cant * .09), slack)
	var end := bud + ray * extra - Y * unit * droop
	end += side * cant * minf(extra * .53, slack - extra)
	var peak := dye.lerp(_wax, .41 + .19 * wave)
	var tip := _leaf(end, ray - Y * (.15 + droop), dye.lerp(peak, .23))
	var root := _leaf(start, Y - ray * .17, BAY)
	var first := k.sheet.vertices.size()
	for j in 2:
		var t := .37 + j * .396
		var mid := start.lerp(end, t)
		mid.y = lerpf(p.y, bud.y, .23 + j * .64) + unit * (.69 + wave * .14 - j * (.44 + .18 * wave))
		mid += side * unit * cant * (.114 if j == 0 else .071)
		var offset := side * unit * (.37 - .078 * j + .047 * wave)
		var face := Y * (1. - j * .82) + ray * (.33 + .91 * j)
		var left := mid - offset - Y * unit * (.18 + cant * .11)
		var right := mid + offset - Y * unit * (.21 - cant * .087)
		var tint := peak.lerp(dye, j * .61)
		_leaf(left, face - side * .77, tint.lerp(BAY, .31))
		_leaf(mid, face, tint)
		_leaf(right, face + side * .65, tint.lerp(BAY, .21))
	_pleat(root, first, 2, tip)


func _canopy(p: Vector3, ray: Vector3, scale: Vector3, light: Color,
		phase: float, leader: bool) -> void:
	var unit := scale.y
	var lobes := 5 if leader and k.kind.ends_with("_grove") else 4
	var shade := BAY.lerp(Color("33815d") if _cool else Color("548549"), .29 if leader else .13)
	k.use(K.FRAME)
	var buds := bough(p, ray, scale, shade, light, phase, lobes, .0 if leader else .18)
	k.use(K.CARVING)
	for j in lobes:
		var bud := buds[j]
		_curl(p, bud, unit, shade.lerp(light, .51 + .16 * sin(phase + j)), phase + GOLDEN * j)
		if leader and j in [1, 3]:
			var crown := p + Y * unit - ray * scale.x * .18 + Y.cross(ray) * scale.z * .08
			var shoulder := p.lerp(bud, .59) + Y * unit * .59
			_crest(crown, shoulder, buds[j - 1], bud, buds[(j + 1) % lobes],
					unit, shade, light, phase + j)


# Three staggered latitudes with a shallow depression under the stalk.
# The amber fruit is plumper near its foot, the coral one at its shoulder.
func _pome(neck: Vector3, r: float, skin: Color, phase: float) -> void:
	const N := 7
	var length := 2.35 if _cool else 2.02
	var sun := skin.lerp(Color("ffde74"), .56)
	var low := vertex(neck - Y * r * length, -Y, skin.lerp(RUSSET, .73))
	var top := vertex(neck - Y * r * .104, Y, RUSSET)
	var first := k.sheet.vertices.size()
	for row in 3:
		var extent: float = [.716, 1., .614 if _cool else .745][row]
		var depth: float = [.841, .566 if _cool else .471, .126][row]
		for j in N:
			var angle := phase - TAU * (j - row * .5) / N
			var ray := direction(angle)
			var side := cos(angle * 2. + phase)
			var point := neck + (ray * extent - Y * length * depth) * r
			var normal := ray + Y * (row - 1.) * 1.12
			var shade := skin.lerp(RUSSET, .44 - .17 * side)
			var tint := shade.lerp(sun, .17 + .27 * row + .117 * side)
			vertex(point, normal, tint)
		if row:
			stitch(first + (row - 1) * N, first + row * N, N)
	for j in N:
		var after := (j + 1) % N
		tri(low, first + after, first + j)
		tri(top, first + 2 * N + j, first + 2 * N + after)
	# A four-point calyx overlaps the shoulder and catches the end of
	# the stalk. It is present in the very same LOD as the peel.
	for j in 4:
		var ray := direction(phase + j * PI * .5)
		var wing := Y.cross(ray) * r * .24
		var ridge := neck + (ray * .34 + Y * .094) * r
		var mid := vertex(neck + Y * .036 * r, Y, BAY)
		var left := vertex(ridge - wing - Y * .19 * r, Y + ray, BAY.lerp(BUD, .42))
		var tip := vertex(neck + (ray * .69 - Y * .33) * r, Y + ray * .53, BUD)
		var right := vertex(ridge + wing - Y * .19 * r, Y + ray, BAY)
		tri(mid, tip, right)
		tri(mid, left, tip)


func _spur(elbow: Vector3, ray: Vector3, bark: Color, blossom: Color, phase: float, index: int) -> void:
	var h := _size
	var side := Y.cross(ray)
	var bud := elbow + (ray * .106 - side * .133 + Y * .068) * h
	var crook := elbow.lerp(bud, .49) - (side * .016 + Y * .014) * h
	k.use(K.CARVING)
	stem(PackedVector3Array([elbow, crook, bud]), PackedFloat32Array([.015 * h, .012 * h, .006 * h]),
			bark, 3, phase)
	var rim := bough(bud, -side, Vector3(.119, .083, .117) * h, BAY, BUD, phase, 4, -.24)
	var neck := bud + (ray * .033 - side * .051 - Y * .065) * h
	var join := neck + Y * .036 * h - ray * .004 * h
	var r := h * (.0298 + .0027 * sin(phase * 3.1))
	stem(PackedVector3Array([bud, join, neck - Y * r * .19]),
			PackedFloat32Array([.007 * h, .0047 * h, .0054 * h]), Color("739240"), 3, phase, false)
	_pome(neck, r, PEEL if _cool else blossom, phase)
	# On the narrow beds these end points are also the limits of the
	# flight envelope. Both leaves are rooted on the actual petiole.
	for sign_x: float in K.SIDES:
		var d := (ray + side * sign_x * .72).normalized()
		var leaf := join.lerp(bud, .39 + sign_x * .19)
		var end := bud + (d * .136 + Y * (.003 + sign_x * .03)) * h
		Leaf.draw(self, leaf, end - leaf, .032 * h, .031 * h, .012 * h, BAY, BUD)
	if _cool and index == 1:
		bloom(rim[0], (ray - side + Y * .47).normalized(), h * .031, blossom, HONEY, phase)


func grow(p: Vector3, h: float, phase: float, lean: Vector3, leader: Vector3,
		axes: PackedVector3Array, elbows: PackedVector3Array, tips: PackedVector3Array,
		bark: Color, blossom: Color) -> void:
	_base = p
	_size = h
	_cool = blossom.g > blossom.r
	_wax = Color("9fdb84") if _cool else Color("d1db67")
	_canopy(leader, lean, Vector3(.189, .158, .18) * h, _wax, phase, true)
	for i in 3:
		var tint := Color("429968") if _cool else Color("83ae4d")
		var light := tint.lerp(_wax, .16 + i * .17)
		_canopy(tips[i], axes[i], Vector3(.176, .136, .198) * h, light, phase + i, false)
		_spur(elbows[i], axes[i], bark, blossom, atan2(axes[i].z, axes[i].x), i)
	k.use(K.FRAME)
