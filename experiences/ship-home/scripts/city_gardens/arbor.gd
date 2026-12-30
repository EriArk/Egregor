# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_mesh.gd"
## A compact opaque heart keeps the crown solid at a distance. Each pair
## of sunlit and shaded leaf tips shares the rounded shoulder beneath it.
## All coordinates are in the same frame as the bough or fruiting shoot.


func _init(bench: K) -> void:
	super(bench)


# Keep a solid core at distance. Only the nearest planting batch carries
# these arching filaments. The twig texture is the Atlas orchard's, with
# its existing mip chain. The blade bases and the deep shade stay fixed.
func cluster(p: Vector3, out: Vector3, size: Vector3, deep: Color, light: Color,
		phase: float, count: int, slope := .0) -> PackedVector3Array:
	var first := k.sheet.vertices.size()
	var tips := tuft(p,out,size*Vector3(.81,.73,.81),deep,light,phase,maxi(5,count-2),slope)
	var main := k.sheet
	# Store the pivot in the same space as the combined mesh. At close
	# range the solid heart recedes *inside* the sprays. It expands again
	# before the near ribbon batch is culled, leaving no holes in the LOD.
	var pivot := k.frame * p
	for j in range(first, main.vertices.size()):
		main.grain[j] = Vector2(pivot.x,pivot.z)
		main.codes[j] = Vector2(K.CANOPY,pivot.y)
	k.use(K.INSIDE)
	var side := Y.cross(out)
	# A spiral of bent compound shoots, from low shade to the top of
	# the plume. The first pair of leaves grows within the dark centre.
	var n := 3 * count
	var branch := deep.lerp(light, .28)
	for i in n:
		var a := phase + i * GOLDEN
		var b := sin(a * 4.63 + phase)
		var lift := (i + .46 + .32*b) / n
		var altitude := -.87 + 1.91 * lift
		var f := out*cos(a) + side*sin(a)
		var r := out*cos(a)*size.x + side*sin(a)*size.z
		var y := Y * size.y
		var across := Y.cross(f)
		var tip := 1.25 - .74 * altitude * altitude + .079 * b
		var length := (.257 + .027 * sin(a*1.52)) * (size.x + size.z)
		var span := (across + Y*.57*b).normalized() * length
		var root := p + (r + y*altitude)*.094
		var end := p + r*tip + y*(altitude + .48*slope*cos(a))
		var bend := y * (.24 - .18*altitude) + span * (.23 * b) + r*.082
		var sun := branch.lerp(light,.19 + .74*lift)
		var aim := f + Y * (.91*altitude + .07*b)
		_sweep(root,end,bend,span,aim,deep.lerp(branch,lift),sun)
	k.sheet = main
	return tips


func _sweep(start: Vector3, end: Vector3, arch: Vector3, span: Vector3,
		face: Vector3, deep: Color, light: Color) -> void:
	var first := k.sheet.vertices.size()
	var side := span.normalized()
	var forward := (end-start).normalized()
	for row in 3:
		var t := .5 * row
		var ridge := start.lerp(end,t) + arch * (4.*t*(1.-t))
		var tint := deep.lerp(light, .33 + .67*t)
		for direction_x: float in K.SIDES:
			var at := ridge + span * direction_x * (.66 + .34 * t)
			var n := face + side * (.39 * direction_x) + forward * (.48 * t - .26)
			var j := vertex(at,n,tint)
			k.sheet.grain[j] = Vector2(.5+.5*direction_x,1.-t)
			k.sheet.codes[j] = Vector2(K.SPRAY,.0)
		if row != 0:
			var b := first + 2 * row
			tri(b-2,b,b-1)
			tri(b-1,b,b+1)


# Five shared vertices per bud, no back-to-back cards. Roots of the
# short sprays at the next level are taken directly from this contour.
func tuft(p: Vector3, out: Vector3, size: Vector3, deep: Color, light: Color,
		phase: float, count: int, slope := .0) -> PackedVector3Array:
	var tips := PackedVector3Array()
	var side := Y.cross(out)
	var lean := (side * (.117 * sin(phase) * size.z) - out * (.106 * size.x))
	var rise := Y * size.y
	var crown := p + rise + lean
	var heel := p - rise * .81 - lean * .39
	var warm := light.lerp(Color("e1eb86"), .118)
	var low := deep.lerp(Color("155145"), .22)
	var top := vertex(crown, Y, warm)
	var bottom := vertex(heel, -Y, low)
	var under := k.sheet.vertices.size()
	var rim := under + count
	var shoulder := rim + count * 2
	var step := TAU / count
	var start := phase + .07 * sin(phase * 3.1)
	# Open the gaps underneath gently and roll them round the sides.
	# Neither pole touches the lip of the tuft.
	for row in 3:
		var n := count if row == 0 else count * 2
		for i in n:
			var a := i * TAU / n + start
			a += step * .048 * sin(phase + 3. * a)
			var wind := sin(2. * a + phase * 1.79)
			var curl := cos(3. * a - phase)
			var reach := out * (cos(a) * size.x) + side * (sin(a) * size.z)
			var axis := reach.normalized()
			var gap := i % 2 == 0
			var weight := clampf(.36 + .27 * wind + .14 * curl, .0, 1.)
			var lift := slope * cos(a)
			if row == 0:
				var foot := p + reach * (.616 + .056 * curl) - lean * .23
				foot += rise * (-.59 + .103 * wind + .58 * lift)
				vertex(foot, axis * .74 - Y, low.lerp(light, .09 + .18 * weight))
			elif row == 1:
				var span := .815 + .057 * curl if gap else .961 + .038 * wind
				var roll := .13 * wind + .104 * curl - (.057 if gap else .157)
				var bud := p + reach * span + rise * (roll + lift)
				var tint := deep.lerp(light, (.21 if gap else .36) + .27 * weight)
				vertex(bud, axis + Y * (roll + .04 - .47 * lift), tint)
				if not gap: tips.append(bud)
			else:
				var stretch := .606 + .051 * wind if gap else .727 + .052 * curl
				var crest := (.58 if gap else .69) + .115 * wind - .064 * curl
				var tip := p + lean * .52 + reach * stretch + rise * (crest + lift * .57)
				var sun := light.lerp(warm, weight)
				vertex(tip, axis * .77 + Y * (.82 - .22 * lift),
						deep.lerp(sun, (.56 if gap else .71) + .24 * weight))
	for i in count:
		var left := under + i
		var right := under + (i + 1) % count
		var a := rim + 2 * i
		var b := rim + 2 * ((i + 1) % count)
		tri(bottom, right, left)
		tri(left, a + 1, a)
		tri(left, right, a + 1)
		tri(right, b, a + 1)
	stitch(rim, shoulder, count * 2)
	for i in count * 2:
		tri(top, shoulder + i, shoulder + (i + 1) % (count * 2))
	return tips


# Two pairs of rolled edges along a bent midrib. Use the wider ones on
# apples and the short narrow tips round the plum clusters. A local UV is
# shared by all the little branches and follows the fold, even underneath.
func leaflet(root: Vector3, delta: Vector3, width: float, curl: float,
		base: Color, tip: Color, face: Vector3, turn: float) -> void:
	var side := face.cross(delta).normalized()
	if side.is_zero_approx(): side = K.span(Vector3.ZERO, delta).y
	var up := delta.cross(side).normalized()
	var along := delta.normalized()
	var rib := root + delta * .48 + up * curl
	var wing := up * (.27 * width)
	var fold := side * (.22 * width * sin(turn))
	var shade := base.lerp(tip, .47)
	var center := _leaf(rib + wing, up, base.lerp(tip, .66), .5, .46)
	var edge := _leaf(root, up - along * .42, base, .5, .0)
	var near := root + delta * .295 + up * curl * .74
	var far := root + delta * .679 + up * curl * .67
	var tilt := .26 * sin(turn * 1.79)
	var left := up - side * (.44 + tilt)
	var right := up + side * (.44 - tilt)
	_leaf(near - side * (.90 * width) - wing * tilt, left - along * .18, shade, .0, .3)
	_leaf(far - side * (.74 * width) + fold - wing, left + along * .32, shade.lerp(tip,.46), .09,.68)
	_leaf(root + delta + fold, up + along * .55, tip, .5, 1.)
	_leaf(far + side * (.83 * width) + fold - wing * .31, right + along * .24, tip.lerp(shade,.34), .95,.68)
	_leaf(near + side * (.85 * width) + wing * tilt, right - along * .22, shade, 1.,.3)
	for i in 6:
		tri(center, edge + i, edge + (i + 1) % 6)


func _leaf(point: Vector3, normal: Vector3, colour: Color, u: float, v: float) -> int:
	var index := vertex(point,normal,colour)
	k.sheet.codes[index] = Vector2(K.BLADE, .0)
	k.sheet.grain[index] = Vector2(u,v)
	return index
