# SPDX-License-Identifier: GPL-3.0-or-later
extends "smith.gd"
## Right corner of the original town counter. The overhanging case and
## signal are borne by this one post and two braces, clear of the walk.
const FACE := Transform3D(Basis(Vector3.UP, -.41), Vector3(.733, 1.398, .475))
const IVORY := Color("fff1ce")
const INK := Color("112e3c")
const DARK := Color("233e48")
const WOODEN := Color("824424")
const COPPER := Color("b25e3c")
const GOLD := Color("eebb69")
const WATER := Color("69dbcb")
const AMBER := Color("ffb756")
const COLORS := {
	"terrace": [Color("285e4d"), Color("e7952d"), Color("b4432c")],
	"estuary": [Color("174b61"), Color("39b5aa"), Color("c45735")],
	"basin": [Color("254166"), Color("6ea9dd"), Color("266886")],
}
var style: String
var lacquer: Color
var canvas: Color
var edge: Color

func _init(profile: String) -> void:
	style = profile
	lacquer = COLORS[style][0]
	canvas = COLORS[style][1]
	edge = COLORS[style][2]
	_stand()
	frame = FACE
	_case()
	_awning()
	_roundel()
	_pennon()

func _stand() -> void:
	var enamel := style == "basin"
	# Cast foot with a shoe plate flush to the deck. Leave the original
	# shop shutters, service window and narrow brass rail to either side.
	slab(Y * .032, Vector3(.186,.084,.184), INK, BRASS, .012)
	var upright := lacquer if enamel else WOODEN
	var grain := PAINT if enamel else WOOD
	# An elbow puts the crown in front of the deepest eave. The case
	# then runs along the rail, away from the passing neighbour's head.
	var bend := Z * .182
	rod(Y*.066, Y*1.145, .086, upright, grain, 8, .84)
	rod(Y*1.11, Y*1.322+bend, .07, COPPER)
	rod(Y*1.29+bend, Y*1.53+bend, .068, upright, grain)
	for h: float in [.09,.22,.72,1.104,1.32,1.49]:
		var at := Y*h + (bend if h > 1.2 else Vector3.ZERO)
		rod(at, at+Y*.042, .09, GOLD if h > .1 else COPPER, BRASS)
	# A writing ledge. Stacked tickets, clip, pencil, the perforated end
	# of the last roll and a brass handle just under the roller.
	# Place the projecting ledge above the highest gallery rail lamp.
	frame = Transform3D(Basis.IDENTITY, Y * .410)
	slab(Vector3(.024,.56,.036), Vector3(.219,.464,.155), lacquer, PAINT, .025)
	slab(Vector3(.025,.556,.114), Vector3(.188,.402,.014), GOLD, BRASS, .018)
	slab(Vector3(.026,.557,.123), Vector3(.165,.381,.008), INK, PAINT, .012)
	for j in 3:
		var h := .426 + j * .068
		slab(Vector3(.027,h,.133), Vector3(.141,.039,.016), WOODEN, WOOD, .008)
		slab(Vector3(.029,h+.015,.149), Vector3(.047,.006,.026), GOLD, BRASS)
	slab(Vector3(.041,.588,.171), Vector3(.295,.039,.25), COPPER, WOOD, .009)
	slab(Vector3(.041,.584,.29), Vector3(.3,.024,.019), GOLD, BRASS)
	slab(Vector3(.0,.615,.211), Vector3(.13,.018,.135), IVORY)
	rod(Vector3(.099,.617,.16),Vector3(.14,.617,.263),.007,canvas,PAINT,5)
	slab(Vector3(.02,.69,.148),Vector3(.103,.06,.032),IVORY)
	rod(Vector3(-.064,.724,.156),Vector3(.12,.724,.156),.029,GOLD)
	for i in 5:
		disc(Vector3(i*.017-.014,.673,.165),.004,INK,PAINT,5)
	frame = Transform3D.IDENTITY
	# Main case attached to the upright by load-bearing scroll brackets.
	var low := FACE * Vector3(-.43,-.314,-.092)
	var high := FACE * Vector3(.47,-.31,-.09)
	for end in [low,high]:
		rod(Y * .77, end, .038, lacquer)
		rod(Y * 1.133, end, .033, GOLD)
	rod(Y * 1.419 + bend, FACE * Vector3(-.28,.32,-.11), .043, WOODEN, WOOD)
	rod(Y * 1.302 + bend, FACE * Vector3(.32,.31,-.14), .034, edge, BRASS)
	# The cable links the payment press to the lights above.
	var prev := Y * .88
	for i in range(1, 7):
		var t := float(i) / 6.
		var q := (Y * .88).lerp(high, t) - Y * (.192 * sin(PI*t))
		rod(prev, q, .012, INK, PAINT, 5)
		prev = q

func _case() -> void:
	slab(-Z*.071, Vector3(1.167,.784,.168), lacquer, WOOD, .066)
	slab(Z*.011, Vector3(1.158,.768,.03), GOLD, BRASS, .066)
	slab(Z*.032, Vector3(1.107,.718,.024), DARK, PAINT, .054)
	slab(Z*.05, Vector3(1.065,.678,.017), INK, PAINT, .043)
	for i: float in [-1., 1.]:
		for j: float in [-1., 1.]:
			disc(Vector3(i*.548,j*.299,.028),.012,DARK,BRASS,8)
		slab(Vector3(0.,i*.373,.015),Vector3(.86,.013,.041),IVORY,LAMP)
	# Stylised observation car in profile with a roof collector, glazing,
	# suspension and separate head and tail lamps.
	slab(Vector3(.129,.14,.073),Vector3(.58,.139,.024),IVORY,PAINT,.035)
	slab(Vector3(.126,.111,.09),Vector3(.577,.034,.013),edge,TRIM,.006)
	for i in 5:
		slab(Vector3(-.09+i*.108,.165,.092),Vector3(.085,.061,.014),WATER,GLASS,.008)
	for x: float in [-.067,.32]:
		disc(Vector3(x,.06,.08),.036,IVORY,BRASS,9)
		disc(Vector3(x,.06,.083),.024,INK,BRASS,9)
	for i in [-1.,1.]:
		var s := float(i)
		disc(Vector3(.129+s*.259,.108,.10),.014,AMBER if s<0. else IVORY,LAMP,8)
		stripe(Vector3(.102,.209,.076), Vector3(.102+s*.073,.253,.076), .014,GOLD,BRASS)
		stripe(Vector3(.102,.299,.076), Vector3(.102+s*.073,.253,.076), .014,GOLD,BRASS)
	stripe(Vector3(-.155,.30,.076),Vector3(.386,.30,.076),.009,GOLD,BRASS)
	stripe(Vector3(-.484,.007,.068),Vector3(.484,.007,.068),.009,GOLD,BRASS)
	for i in 6:
		ticket = i
		_card(i)
	ticket = .0

# Vector stamps. The shader moves each whole card into its current bed.
# The upper card names this stop. Only connected lower cards are visible.
func _card(index: int) -> void:
	slab(Vector3(.0,.0,.077),Vector3(.169,.192,.018),lacquer,TILE,.019)
	disc(Vector3(.0,-.128,.096),.018,WATER,BULB,10)
	const GLYPHS := [
		[[-4, -6, -1, 6, 1, 6, 4, -6], [-3, -1, 3, -1]],
		[[-4,-6,-4,6,2,6,4,4,4,2,2,0,-4,0],[2,0,4,-2,4,-4,2,-6,-4,-6]],
		[[4,4,2,6,-2,6,-4,4,-4,-4,-2,-6,2,-6,4,-4]],
		[[-4,-6,-4,6,1,6,4,3,4,-3,1,-6,-4,-6]],
		[[4,6,-4,6,-4,-6,4,-6],[-4,0,2,0]],
		[[4,6,-4,6,-4,-6],[-4,0,2,0]],
	]
	for line: Array in GLYPHS[index]:
		for j in range(2, line.size(), 2):
			var a := Vector3(line[j-2]*.012, line[j-1]*.011, .092)
			var b := Vector3(line[j]*.012, line[j+1]*.011, .092)
			var pad := a.direction_to(b) * .008
			stripe(a-pad, b+pad, .023, IVORY, TYPE)

func _roof(x: float, z: float) -> Vector3:
	var y := .59
	match style:
		"terrace": y += .164 * sqrt(maxf(.0, 1. - x*x))
		"estuary": y += .148*x*x + .021*cos(x*PI*3.)
		"basin": y += .212 * (1. - absf(x))
	return Vector3(x*.653, y-.26*z+.081*z*z, z)

func _awning() -> void:
	for side: float in [-1.,1.]:
		var x := .531 * side
		rod(Vector3(x,.177,-.078), Vector3(x,.587,-.083), .028, GOLD)
		rod(Vector3(x,.314,-.036), Vector3(x,.505,.27), .021, GOLD)
		rod(Vector3(x,.397,-.187), Vector3(x,.397,.27), .031, WOODEN, WOOD, 6)
		var lamp := Vector3(.595*side,.272,.155)
		rod(lamp+Y*.076,lamp+Y*.29,.009,GOLD)
		rod(lamp-Y*.081,lamp+Y*.064,.046,IVORY,LAMP,8,1.3)
		rod(lamp+Y*.055,lamp+Y*.105,.08,COPPER,BRASS,8,.29)
		rod(lamp-Y*.113,lamp-Y*.078,.023,GOLD,BRASS,8,2.55)
		for a in 4:
			var v := .056 * (X*cos(a*PI*.5) + Z*sin(a*PI*.5))
			rod(lamp+v-Y*.079,lamp+v+Y*.056,.006,INK,BRASS,4)
	var panels := 12 if style=="basin" else 10
	for i in panels:
		var x := 2.*i/panels-1.
		var b := 2.*(i+1)/panels-1.
		var shade := canvas if i%2==0 else IVORY if style!="basin" else edge
		var kind := BRASS if style=="basin" else CLOTH
		for j in 3:
			var z := -.15 + .166*j
			face([_roof(x,z),_roof(x,z+.166),_roof(b,z+.166),_roof(b,z)],shade,kind)
		var left := _roof(x,.348)
		var right := _roof(b,.348)
		rod(left, right, .012, GOLD, BRASS, 5)
		rod(left, _roof(x,-.15), .008, GOLD, BRASS, 5)
		var tail := .076 if style=="terrace" else .042 if style=="basin" else .089
		var trim := IVORY if style=="estuary" else shade
		var rim := PackedVector3Array([left, right])
		for k in range(4,-1,-1):
			var f := float(k) / 4.
			var fall := (.46 + .54*sin(f*PI)) if style=="terrace" else (.35 + .65*f)
			rim.append(left.lerp(right,f) - Y * tail * fall)
		face(rim,trim,kind)
		if style=="estuary":
			rod(right-Y*.076,right-Y*.134,.009,edge,PAINT,5,1.9)

func _roundel() -> void:
	var c := Vector3(.0,1.124,-.018)
	rod(Y*.36-Z*.1, Y*1.455-Z*.1, .048, GOLD)
	for side: float in [-1.,1.]:
		rod(Vector3(.49*side,.36,-.122), c-Z*.093, .023, lacquer)
	var sides := 24 if style=="terrace" else 10 if style=="basin" else 32
	rod(c-Z*.1,c,.338,COPPER,BRASS,sides)
	disc(c+.006*Z,.326,GOLD,BRASS,sides)
	disc(c+.01*Z,.299,IVORY,LAMP,sides)
	disc(c+.012*Z,.277,lacquer,TRIM,sides)
	# Railway roundel. The same two headlamps appear on the car below.
	slab(c+Z*.023,Vector3(.312,.282,.018),IVORY,LAMP,.046)
	slab(c+Z*.034+Y*.046,Vector3(.258,.112,.01),INK,GLASS,.016)
	for s: float in [-1.,1.]:
		disc(c+Vector3(s*.086,-.073,.042),.033,INK,PAINT,12)
		disc(c+Vector3(s*.086,-.073,.044),.021,AMBER,LAMP,10)
		stripe(c+Vector3(s*.052,-.138,.026),c+Vector3(s*.128,-.209,.026),.028,IVORY,LAMP)
		stripe(c+Vector3(s*.071,.123,.026),c+Vector3(s*.148,.215,.026),.024,IVORY,LAMP)
	stripe(c+Vector3(-.142,.212,.026),c+Vector3(.142,.212,.026),.017,IVORY,LAMP)
	if style == "basin":
		for i in 10:
			var a := TAU*(i+.5)/10.
			rod(c+Vector3(cos(a),sin(a),.0)*.318,c+Vector3(cos(a),sin(a),.0)*.384,.032,GOLD,BRASS,6,.86)

func _pennon() -> void:
	var start := Vector3(-.259,1.317,-.101)
	rod(start,start+Y*.729,.015,GOLD)
	rod(start+Y*.72,start+Y*.781,.048,GOLD,BRASS,8,.28)
	rod(start+Y*.099,start+Vector3(.254,.009,.0),.025,COPPER)
	for i in 12:
		var u := i/12.
		var v := (i+1)/12.
		for j in 6:
			var h := j/6.
			var k := (j+1)/6.
			var fill := edge
			if j in [0,5] or i in [2,3]:
				fill = IVORY
			elif i in [5,6,7] and j in [2,3]:
				fill = canvas
			face([start+_cloth(u,h),start+_cloth(u,k),start+_cloth(v,k),start+_cloth(v,h)],fill,SILK)
	# A row of brass tell-tales chases across the outer pole.
	for i in 7:
		ticket = float(i) / 7.
		disc(Vector3(-.422+.14*i,.344,.065),.009,AMBER,CHASER,7)
	ticket = .0

func _cloth(t: float, h: float) -> Vector3:
	var l := .83
	if style=="estuary":
		l -= .176*(1.-absf(2.*h-1.))
	elif style=="terrace":
		l -= .12 * absf(h*2.-1.)
	return Vector3(l*t,.364+.309*h-.046*t*t,.079*sin(6.2*t)+.013*h)
