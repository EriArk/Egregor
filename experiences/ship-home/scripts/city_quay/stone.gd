# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The two armoured brows face the fairway. Around and beyond them the
## granite breaks into clumps: dark drowned heels, warm dry fracture planes.
const K = preload("yard.gd")
const Survey = K.Survey
const Strand = preload("strand.gd")
const Brush = preload("../city_gardens/botany_mesh.gd")
const Lawns = preload("../city_gardens/survey.gd")
const Y := Vector3.UP
const GNEISS := [Color("8a7971"), Color("998679"), Color("777373"),
		Color("938b79"), Color("7b7772"), Color("828678")]
var k: K


func _init(kit: K) -> void:
	k = kit


func build(wall: Strand) -> void:
	_return_wall(k.land.launch_edge)
	for start: int in [6, 16]:
		for i in 5:
			_armour(wall, start + i, i)
	# The first three pockets are below the underside of the moving
	# gangway. Leave the middle of the passenger berth completely open.
	_scree(Vector2(-16.04, 54.31), .64, .76, -.553, 1.)
	_scree(Vector2(-10.75, 59.93), .77, 1.92, -.553, -1.)
	_scree(Vector2(-10.48, 62.25), .92, 3.27, -.553, -1.)
	for i: int in [5, 12, 14, 22]:
		var p := wall.rail[i] - Vector2(1.28, 0.)
		_scree(p, .74 + .19 * sin(i), .79 * i, -.177, -1.)
	# Break the long sightline into headlands and sheltered reed pockets.
	var pockets := PackedVector2Array()
	var spare := 0
	for east: bool in [true, false]:
		var marks := [87.4, 92.1, 94.6, 100.7, 105.8] if east else [65.7, 68.3, 74.9, 82.4, 91., 98.7, 105.3]
		for z: float in marks:
			var x := k.land.water(z, east)
			if not is_finite(x):
				continue
			var out := -1. if east else 1.
			var count := 2 + roundi(sin(z * 1.07))
			spare += _scree(Vector2(x + out * .18, z), .94 + .22 * sin(z * .51), z * .83, -.119, out, count)
			if not east:
				pockets.append(Vector2(x - 2.85 - 1.23 * cos(z * .42), z))
	_salt_grass(pockets, spare)


func _armour(wall: Strand, index: int, i: int) -> void:
	var arc := sin(PI * .25 * i)
	var p := wall.rail[index] - Vector2(.96 + .63 * arc, 0.)
	if not k.land.open(Rect2(p, Vector2.ZERO).grow(1.22)):
		return
	var base := minf(Survey.SEA - .43, k.land.height(p) - .18)
	var head := -.513 + arc * .221 + sin(index * 1.86) * .044
	var h := head - base
	k.place(Survey.at(p, head), wall.yaw(index))
	k.pad(-Y * (.5 * h), Vector3(1.96, h, 1.13), .25, K.WET, K.STONE)
	k.pad(Vector3(-.026, .039, 0), Vector3(1.85, .18, 1.057), .247,
			K.LIME.darkened(.07 * (index % 3)), K.STONE)
	k.box(Vector3(-.59, -.051, 0), Vector3(.19, .391, 1.073), K.DEEP, K.ENAMEL)
	k.use(K.CARVING)
	k.box(Vector3(-.59, .15, 0), Vector3(.119, .019, .69), K.STRAW, K.ENAMEL)
	k.box(Vector3(-.97, -.226, 0), Vector3(.093, .24, .532), K.TAR, K.STONE)
	k.end_piece()


func _scree(p: Vector2, scale: float, phase: float, ceiling: float, out: float, count := 4) -> int:
	# Stagger a key, an inland shoulder, and two smaller detached skerries.
	var spare := 0
	for i in 4:
		var offset: Vector2 = [Vector2.ZERO, Vector2(-.21, -.96),
				Vector2(.36, 1.01), Vector2(.94, .42)][i]
		offset.y *= 1. if sin(phase) > 0. else -1.
		offset.x *= out
		var q := p + scale * offset
		var ratio: float = [1., .72, .49, .39][i]
		var r := scale * ratio
		if not k.land.planted(q, r * 1.18):
			continue
		# The western shelf stops before the landing cradle.
		if out > 0. and q.y > 60. and q.x + r * 1.18 > Survey.KEEL.position.x - .13:
			continue
		var top := minf(ceiling, Survey.SEA + (.81 + .14 * sin(phase + i)) * r)
		var y := k.land.height(q)
		if not is_finite(y) or y > top - .047:
			continue
		if i >= count:
			spare += 1
			continue
		var width := .76 + .24 * sin(phase * 1.41 + i) if count < 4 else 1.
		_boulder(q, r, minf(y - .19, Survey.SEA - .34), top, phase + i * 2.17, width)
	k.end_piece()
	return spare


# One omitted five-sided boulder pays for up to six folded leaves (24
# triangles). The exposed shelf stays below the same datum as the rushes.
func _salt_grass(pockets: PackedVector2Array, budget: int) -> void:
	var pen := Brush.new(k)
	var dock: Vector3 = Survey.Site.SHIPYARD[0]
	var span: Vector2 = Survey.Site.SHIPYARD[1]
	var lip := dock.z + span.y * .5
	# Carry the sheltered pockets back from the water to the two ends
	# of the gantry walk. Leave clear ground between successive fans.
	for i in 3:
		var z := lerpf(lip + 3.5, Survey.Site.WALK_IN.z, i * .5)
		var x := lerpf(Survey.APRON.position.x, Survey.CHANNEL.position.x, .62 + .3 * cos(i * Brush.GOLDEN + .74))
		pockets.insert(i, Vector2(x, z))
	for j in 3:
		for anchor: Vector2 in pockets:
			if budget <= 0:
				return
			var phase := anchor.x * .91 + anchor.y * .54 + j * Brush.GOLDEN
			var p := anchor + Vector2.from_angle(phase) * sqrt(float(j)) * 1.43
			var reach := 1.42 + .31 * sin(phase * 1.78) - .13 * j
			# Only the clipped apron lacks the regular lawn. Keep the whole
			# fan there so its footprint cannot displace grass on either bank.
			if not Lawns.APRON.encloses(Rect2(p, Vector2.ZERO).grow(reach)):
				continue
			if not k.land.planted(p, reach) or p.x + reach > Survey.KEEL.position.x - .13:
				continue
			var y := k.land.height(p)
			if not is_finite(y) or y < Survey.SEA + .09 or y > Survey.LOW - .075:
				continue
			var foot := Survey.at(p, y - .035)
			var height := minf(.49, Survey.LOW - foot.y)
			for i in 6:
				var a := phase + i * Brush.GOLDEN
				var tip := Brush.direction(a) * reach * (.73 + .24 * cos(a * 2.1))
				tip += Y * height * (.49 + .16 * sin(a))
				var dye := Color("589462").lerp(Color("a6b565"), .46 + .34 * cos(a + phase))
				pen.blade(foot, tip, minf(.22 * reach, 1.2 * height), .18 * height, Color("224d40"), dye)
			k.end_piece()
			budget -= 1


func _boulder(p: Vector2, r: float, bottom: float, top: float, phase: float, width: float) -> void:
	var ink: Color = GNEISS[floori(phase * 3.1) % GNEISS.size()]
	var cap := ink.lerp(Color("c0b183"), .29 + .17 * sin(phase))
	var low := PackedVector3Array()
	var ledge := PackedVector3Array()
	var crown := PackedVector3Array()
	var peak := Survey.at(p, top)
	for i in 5:
		var a := phase - TAU * i * .2
		var v := Vector2(cos(a) * .88 * width, sin(a)) * r * (1. + .13 * cos(phase - i * 3.7))
		var cut := r * (.231 + .073 * sin(a + phase))
		low.append(Survey.at(p + v, bottom))
		ledge.append(Survey.at(p + v * .92, top - cut))
		crown.append(Survey.at(p + v * (.56 + .14 * sin(a)), top - cut * .21))
	for i in 5:
		var j := (i + 1) % 5
		k.face(low[i], low[j], ledge[j], ledge[i], K.WET.lerp(ink, .37), K.STONE)
		k.face(ledge[i], ledge[j], crown[j], crown[i], ink.darkened(.058 * (i % 3)), K.STONE)
		k.face(peak, crown[i], crown[j], crown[j], cap, K.STONE)


# Follow the boardwalk's diagonal on the other side of the inlet. Four
# chamfered stone sills step down towards the open end. All are lower
# than Alder's swept volume, including the heads of their retaining pins.
func _return_wall(edge: PackedVector2Array) -> void:
	if edge.size() != 2:
		return
	var dir := edge[0].direction_to(edge[1])
	var out := Vector2(-dir.y, dir.x)
	for i in 4:
		var p := edge[0].lerp(edge[1], .14 + i * .219) + out * (.37 + .23 * sin(i * 1.94))
		if not k.land.open(Rect2(p, Vector2.ZERO).grow(1.29)):
			continue
		var y := k.land.height(p)
		if not is_finite(y) or y > -.56:
			continue
		var cap := -.701 + .033 * i
		var h := cap - minf(y - .24, Survey.SEA - .33)
		k.place(Survey.at(p, cap), atan2(-dir.x, -dir.y))
		k.pad(-Y * (.5 * h), Vector3(1.39, h, 1.67), .29, K.GRANITE, K.STONE)
		k.pad(Y * .006, Vector3(1.33, .096, 1.59), .281, K.LIME, K.STONE)
		k.use(K.CARVING)
		for side: float in K.SIDES:
			k.box(Vector3(.257, -.101, .412 * side), Vector3(.889, .343, .138), K.DEEP, K.ENAMEL)
		k.end_piece()
