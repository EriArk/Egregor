# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## The boulevard, two through alleys and forge receiver are one level.
## Only the fixed working beds sit above the pavement.
const Lane = preload("lane.gd")
const Sign = preload("marks.gd")
const District = preload("../nearshore/district.gd")
const ROAD := Color("6a7376")
const TAR := Color("38424a")
const CLAY := Color("c7925f")
const SLATE := Color("394f58")
const KERB := Color("dfc6a1")
const BOARD := Vector3(11.55,2.47,86.53)
const SCALE := .046

static func plot(p: Vector3) -> Vector3:
	return BOARD+Vector3(-(p.x+16.)*SCALE,(59.-p.z)*SCALE,-.212)

func _tile(at: Vector3, w: float, d: float, tone: Color, material := K.STONE) -> void:
	var a := X*w*.5
	var b := Z*d*.5
	k.face(at-a+b,at+a+b,at+a-b,at-a-b,tone,material)

func street(kit: K, lines: Array) -> void:
	k = kit
	var lot: Rect2 = District.LOTS.depot[0]
	var size := Vector3(lot.size.x,.52,lot.size.y)
	var centre := lot.get_center()
	var slab := Vector3(centre.x,-.26,centre.y)
	k.box(slab-Y*.022,size,TAR,K.STONE)
	k.solid(slab,size)
	# One cut face per slab rather than hundreds of hidden box sides.
	for j in 16:
		var pitch := size.z/16.
		for n in 24:
			var width := size.x/24.
			var p := Vector3(lot.position.x+(n+.5)*width,-.012,lot.position.y+(j+.5)*pitch)
			var patina := float(posmod(17*n+7*j,5))*.022
			var tint := ROAD if j<8 else SLATE
			_tile(p,width-.026,pitch-.026,tint.darkened(patina))
	for side: float in K.SIDES:
		var band := Z*side*2.73
		_tile(Vector3(49,-.001,80)+band,85.98,.24,BRONZE,K.METAL)
		_tile(Vector3(49,.001,80)+band,85.98,.055,SOFT,K.LIT)
		_tile(Vector3(87,0,74.57)+X*side*2.48,.17,5.13,IVORY,K.TILE)
	for i in 43:
		var x := 7.+i*2.
		for j in 4:
			_tile(Vector3(x,-.004,78.05+1.3*j),1.983,1.278,
				KERB.darkened(.045*posmod(i*3+j,4)),K.TILE)
	for j in 4:
		_tile(Vector3(87,-.003,72.67+j*1.33),4.76,1.309,CLAY,K.TILE)
	# Paired metal guides turn into the garden descent at the last joint.
	for s: float in K.SIDES:
		var x := 87.-s*.24
		var z := 80.-s*.24
		_tile(Vector3((6.+x)*.5,.002,z),x-6.,.084,JADE,K.ENAMEL)
		_tile(Vector3(x,.003,(72.+z)*.5),.087,z-72.,JADE,K.ENAMEL)
	for i in 3:
		var mark := Vector3(Lane.GATES[i],.001,82.)
		for s: float in K.SIDES:
			_tile(mark+X*2.58*s+Z*5.99,1.72,10.33,SLATE)
			_tile(mark+X*2.58*s+Z*6.31+Y*.002,.17,10.79,Lane.ENAMEL[i],K.ENAMEL)
		for n in 6:
			_tile(mark+X*.66*(n-2.5)+Z*1.68+Y*.004,.38,1.12,IVORY,K.TILE)
	for x: float in [34.,60.]:
		_tile(Vector3(x,-.003,100.94),3.26,35.71,CLAY,K.TILE)
		for s: float in K.SIDES:
			_tile(Vector3(x+s*1.51,.001,100.95),.14,35.72,IVORY,K.ENAMEL)
	k.seal()
	_chart(lines)
	k.seal()
	for i in 3:
		k.place(Vector3(Lane.GATES[i]+3.,0,74.03))
		_shelter(i)
		k.seal()
	k.place()
	_feeds()
	_returns()
	_charger()
	k.place()
	k = null

func _shelter(i: int) -> void:
	# Rolled ivory shade, a warm reading edge and two timber seats.
	var colour: Color = Lane.ENAMEL[i]
	form(Vector3.ZERO,DECK,[
		[5.21,1.72,.62,3.46,JADE,K.ENAMEL],[5.6,1.93,.91,3.67,colour,K.ENAMEL],
		[5.59,1.91,.89,3.93,PEARL,K.ENAMEL],[4.87,1.42,.56,4.22,PEARL,K.ENAMEL]],2)
	k.solid(Y*3.83,Vector3(10.8,.68,3.58))
	k.box(Vector3(0,3.41,1.46),Vector3(8.73,.116,.11),SOFT,K.LIT)
	for s: float in K.SIDES:
		var a := Vector3(s*3.64,0,-.77)
		k.beam(a,a+Vector3(.86*s,3.74,.44),.43,.53,BRONZE,K.METAL)
		k.beam(a+Y*1.15,a+Vector3(-1.26*s,3.58,1.18),.27,.36,colour,K.ENAMEL)
		k.solid(a+Vector3(0,1.75,.42),Vector3(.93,3.51,1.09))
		var p := Vector3(2.19*s,0,.63)
		k.pad(p+Y*.19,Vector3(3.56,.38,.77),.15,TEAL,K.ENAMEL)
		k.box(p+Y*.432,Vector3(3.74,.115,.83),K.HONEY)
		k.box(p+Vector3(0,.64,-.375),Vector3(3.66,.44,.123),WALNUT,K.WOOD,Basis(X,-.18))
		k.solid(p+Y*.38,Vector3(3.66,.77,.84))
		k.use(K.CARVING)
		for n in 5:
			k.box(p+Vector3((n-2)*.71,.494,0),Vector3(.034,.024,.816),BRONZE,K.METAL)
		k.use(K.FRAME)
	k.box(Vector3(0,2.69,-.71),Vector3(3.49,1.73,.14),GASKET,K.METAL)
	Sign.number(k,i+1,Vector3(0,2.68,-.61),.64,Basis.IDENTITY,Lane.LIGHT[i])
	for s: float in K.SIDES:
		k.box(Vector3(s*1.49,3.31,-.72),Vector3(.078,1.13,.1),BRONZE,K.METAL)
	k.solid(Vector3(0,2.7,-.71),Vector3(3.49,1.74,.16))

func _feeds() -> void:
	# The mains bridge the rear lanes, over eight metres clear underneath.
	for x: float in [34.,60.]:
		var c := Vector3(x,8.84,111.64)
		k.box(c,Vector3(6.01,1.27,2.21),JADE,K.ENAMEL)
		k.solid(c,Vector3(5.99,2.5,2.27))
		for s: float in K.SIDES:
			k.rod(c+Vector3(-3.1,.94,s*.54),c+Vector3(3.1,.94,s*.54),.38,BRONZE,K.METAL)
			k.box(c+Z*(s*1.12),Vector3(5.61,.114,.081),MINT,K.LIT)
			k.box(c+X*(s*1.54)+Y*.48,Vector3(.27,2.07,2.44),IVORY,K.ENAMEL)
		k.seal()

func _chart(lines: Array) -> void:
	# A real plan, facing the west approach. +Z on the island is down on
	# the chart. The two brass pins are driven by the flying tugs themselves.
	plate(BOARD,Vector3(7.42,4.17,.36),.48,JADE,K.ENAMEL,Sign.FRONT)
	k.solid(BOARD,Vector3(7.36,4.15,.36))
	for s: float in K.SIDES:
		var post := BOARD+Vector3(s*3.04,-.21,.26)
		k.box(post,Vector3(.36,4.56,.38),BRONZE,K.METAL)
		k.solid(post,Vector3(.36,4.56,.38))
	k.box(BOARD+Y*2.09,Vector3(7.36,.13,.52),IVORY,K.ENAMEL)
	for i in lines.size():
		var line: Lane = lines[i]
		for part: Lane.Path in [line.out,line.back]:
			var p := plot(part.points[0])
			for j in range(1,part.points.size()):
				var q := plot(part.points[j])
				if q.distance_to(p) < .086 and j+1 < part.points.size():
					continue
				if q.distance_to(p) > .001:
					var colour: Color = Lane.LIGHT[i] if part == line.out else NICKEL
					k.beam(p,q,.036 if part == line.out else .019,.026,colour,
						K.LIT if part == line.out else K.METAL)
				p = q
		# Each long cross-town leg is straight here. Warm arrows carry a
		# crate west, the thin return lane points back to the depot.
		for leg: Lane.Path in [line.out,line.back]:
			var west := leg == line.out
			var z := 0.
			for j in range(1,leg.points.size()):
				var a := leg.points[j-1]
				var b := leg.points[j]
				if (a.x+26.)*(b.x+26.)<=0.:
					z = lerpf(a.z,b.z,(-26.-a.x)/(b.x-a.x))
					break
			var arrow := plot(Vector3(-26.,0,z))-Z*.035
			var tip := X*(.149 if west else -.149)
			for side: float in K.SIDES:
				k.beam(arrow-tip*.43+Y*side*.064,arrow+tip*.52,.037,.028,
					Lane.LIGHT[i] if west else IVORY,K.LIT)
		var dot := plot(Lane.pad(i))
		k.rod(dot-Z*.03,dot+Z*.025,.115,Lane.LIGHT[i],K.LIT)
		Sign.number(k,i+1,dot-Y*.32,.156,Sign.FRONT,PEARL,K.LIT,false)
	var end := plot(Lane.PRESS)
	k.hoop(end, Z,.19,.077,.052,SOFT,K.LIT,10)
	Sign.number(k,4,end-Y*.41,.156,Sign.FRONT,PEARL,K.LIT,false)
	# A saucer and a striped negative space mark the protected approach.
	var apron := plot(Vector3(-30,0,51))
	k.hoop(apron,Z,.426,.078,.044,BRONZE,K.METAL,14)
	k.rod(apron-Z*.033,apron+Z*.016,.224,IVORY,K.ENAMEL)
	for j in 5:
		var mark := apron-Y*(.59+.164*j)
		k.box(mark,Vector3(.64,.052,.035),BRONZE,K.METAL,Basis(Z,.13))
	k.use(K.CARVING)
	for j in 13:
		k.box(BOARD+Vector3((j-6)*.45,1.82,-.19),Vector3(.078,.125,.057),
			PEARL if j%3 else SOFT,K.METAL if j%3 else K.LIT)
	k.use(K.FRAME)

func loading(kit: K, i: int) -> void:
	k = kit
	k.place(Vector3(Lane.GATES[i],0,0))
	var tint: Color = Lane.ENAMEL[i]
	var centre := Vector3(0,0,94.51)
	k.pad(centre+Y*.236,Vector3(2.97,.48,15.92),.32,JADE,K.ENAMEL)
	k.pad(centre+Y*.454,Vector3(2.78,.166,15.71),.29,GASKET,K.METAL)
	k.solid(centre+Y*.261,Vector3(2.94,.535,15.91))
	for s: float in K.SIDES:
		var rail := centre+X*(s*.81)
		k.box(rail+Y*.532,Vector3(.295,.12,15.27),BRONZE,K.METAL)
		k.box(rail+Y*.599,Vector3(.086,.018,15.21),Lane.LIGHT[i],K.LIT)
		for section: Vector2 in [Vector2(91.44,8.45),Vector2(99.37,5.9)]:
			var side := Vector3(s*1.416,.89,section.x)
			k.box(side,Vector3(.162,.16,section.y),tint,K.ENAMEL)
			k.box(side+Y*.102,Vector3(.105,.046,section.y),PEARL,K.ENAMEL)
			k.solid(side-Y*.165,Vector3(.16,.548,section.y))
			for j in 4:
				var z := (j/3.-.5)*(section.y-.15)
				k.box(side+Vector3(0,-.238,z),Vector3(.12,.52,.17),BRONZE,K.METAL)
		var p := Vector3(s*1.28,0,87.13)
		k.drum(p+Y*.62,.233,1.23,TEAL,K.ENAMEL,.18)
		k.drum(p+Y*1.278,.181,.15,Lane.LIGHT[i],K.LIT)
		k.solid(p+Y*.67,Vector3(.422,1.34,.421))
		# Induction heads and isolation guards at the public end.
		k.use(K.CARVING)
		for j in 9:
			k.box(Vector3(s*1.14,.527,87.41+j*.941),Vector3(.204,.061,.52),NICKEL,K.METAL)
		k.use(K.FRAME)
	k.box(Vector3(0,.692,86.882),Vector3(2.54,.62,.284),GASKET,K.METAL)
	k.box(Vector3(0,.964,86.86),Vector3(2.49,.12,.346),tint,K.ENAMEL)
	k.solid(Vector3(0,.728,86.88),Vector3(2.52,.6,.32))
	Sign.bolt(k,Vector3(0,.707,86.722),.27,SOFT)
	k.seal()
	k.place()
	_panel(i)
	k.seal()
	k = null

func _panel(i: int) -> void:
	var p := Lane.panel(i)
	var origin := Vector3(p.x,0,p.z+.18)
	k.pad(origin+Y*.087,Vector3(1.66,.174,.73),.15,GASKET,K.METAL)
	for s: float in K.SIDES:
		k.beam(origin+X*(s*.57),p+Vector3(.38*s,-.09,.07),.174,.187,BRONZE,K.METAL)
	plate(p+Z*.13,Vector3(2.25,1.25,.22),.17,GASKET,K.ENAMEL,Sign.FRONT,1)
	k.box(p+Vector3(0,.644,.084),Vector3(2.3,.089,.347),Lane.ENAMEL[i],K.ENAMEL)
	k.box(p+Vector3(0,.574,.017),Vector3(1.86,.026,.036),Lane.LIGHT[i],K.LIT)
	k.box(p+Vector3(0,-.647,0),Vector3(2.29,.15,.32),JADE,K.METAL)
	k.box(p+Vector3(0,-.595,-.158),Vector3(.54,.11,.19),Lane.LIGHT[i],K.LIT)
	k.solid(origin+Vector3(0,.99,-.115),Vector3(2.23,2.02,.47))

func receiver(kit: K) -> void:
	k = kit
	k.place(Lane.PRESS)
	# Keep the entire structure (including the stanchions and the rear
	# processing hood) within the nine metre recess in the forge apron.
	k.box(Vector3(0,-.282,0),Vector3(8.99,.52,8.99),GASKET,K.METAL)
	k.solid(Vector3(0,-.26,0),Vector3(9.,.52,9.))
	for j in 6:
		_tile(Z*(1.5*j-3.75)+Y*.015,8.98,1.481,SLATE if j%2 else ROAD,K.TILE)
	for s: float in K.SIDES:
		_tile(X*(s*4.22)+Y*.019,.12,8.67,AMBER,K.ENAMEL)
	for i in 2:
		var bed := Lane.receive(i)-Lane.PRESS-Y*Lane.DECK
		var shade: Color = Lane.ENAMEL[i]
		for s: float in K.SIDES:
			for z: float in [-.76,2.77]:
				var foot := bed+Vector3(.977*s,0,z)
				k.drum(foot+Y*.087,.316,.17,GASKET,K.METAL)
				k.rod(foot+Y*.161,foot+Y*.78,.218,BRONZE,K.METAL,.148)
				k.drum(foot+Y*.629,.24,.21,shade,K.ENAMEL)
			k.beam(bed+Vector3(.92*s,.16,-.76),bed+Vector3(.92*s,.74,1.02),.128,.134,IVORY,K.METAL,X)
		k.pad(bed+Vector3(0,.764,1.31),Vector3(2.83,.363,5.41),.24,TEAL,K.ENAMEL)
		k.box(bed+Vector3(0,.841,-1.393),Vector3(2.23,.094,.042),Lane.LIGHT[i],K.LIT)
		k.solid(bed+Vector3(0,.523,1.32),Vector3(2.79,1.045,5.32))
		for j in 10:
			var p := bed+Vector3(0,.96,-1.+j*.402)
			k.rod(p-X*1.21,p+X*1.21,.10,NICKEL if j%2 else BRONZE,K.METAL,-1.,6)
		for s: float in K.SIDES:
			var side := bed+X*(1.353*s)
			k.box(side+Vector3(0,1.02,1.27),Vector3(.12,.19,4.73),shade,K.ENAMEL)
			k.box(side+Vector3(0,1.11,1.27),Vector3(.07,.048,4.71),Lane.LIGHT[i],K.LIT)
	k.seal()
	# Totes move from the rollers into the two open throats. At the end of
	# the batch they are completely behind the closed intake doors.
	for x: float in [-3.55,0.,3.55]:
		var pier := Vector3(x,1.38,3.17)
		k.box(pier,Vector3(.426,2.79,2.34),JADE,K.ENAMEL)
		k.box(pier-Z*1.183,Vector3(.232,2.34,.073),BRONZE,K.METAL)
		k.solid(pier,Vector3(.426,2.79,2.38))
	k.box(Vector3(0,1.36,4.25),Vector3(7.46,2.72,.25),GASKET,K.METAL)
	k.solid(Vector3(0,1.36,4.25),Vector3(7.46,2.72,.25))
	form(Vector3(0,0,3.13),DECK,[
		[4.,1.21,.32,2.59,JADE,K.ENAMEL],[4.26,1.34,.51,2.86,IVORY,K.ENAMEL],
		[4.26,1.34,.51,3.84,BRONZE,K.METAL],[3.96,1.12,.33,4.19,TEAL,K.ENAMEL]],2)
	k.solid(Vector3(0,3.4,3.135),Vector3(8.22,1.6,2.59))
	plate(Vector3(0,3.36,1.743),Vector3(2.14,1.28,.184),.18,GASKET,K.ENAMEL,Sign.FRONT,1)
	Sign.number(k,4,Vector3(0,3.373,1.626),.452,Sign.FRONT,SOFT)
	for i in 2:
		k.box(Vector3(-2.458+4.916*i,3.34,1.768),Vector3(2.36,.139,.091),Lane.LIGHT[i],K.LIT)
	k.seal()
	k.place()
	_panel(3)
	k.seal()
	k = null

# The return frames are deliberately open: no decorative full cargo, even
# when every warehouse is short of material. Match the moving sling slots.
func _skids(at: Vector3, count: int) -> void:
	for j in count:
		var base := at+Y*(j*.214)
		for n in 3:
			k.box(base+Vector3((n-1)*.809,.064,0),Vector3(.183,.128,1.439),WALNUT)
		for n in 5:
			k.box(base+Vector3(0,.171,.294*(n-2)),Vector3(2.054,.086,.256),K.HONEY if j%2 else K.OAK)
	if count > 2:
		var h := count*.214
		for s: float in K.SIDES:
			k.box(at+Vector3(s*.654,h*.5,0),Vector3(.076,h+.015,1.475),TEAL,K.CLOTH)
		k.solid(at+Y*h*.5,Vector3(2.053,h,1.438))

func _returns() -> void:
	k.place(Vector3(13.12,0,91.95))
	k.pad(Y*.12,Vector3(5.55,.24,4.131),.254,JADE,K.ENAMEL)
	k.solid(Y*.12,Vector3(5.44,.24,4.061))
	for s: float in K.SIDES:
		k.box(Vector3(s*2.55,.722,.43),Vector3(.24,1.32,2.814),IVORY,K.ENAMEL)
		k.solid(Vector3(s*2.55,.73,.43),Vector3(.24,1.344,2.814))
		k.box(Vector3(s*2.55,1.41,.43),Vector3(.247,.091,2.836),AMBER,K.ENAMEL)
		k.use(K.CARVING)
		for j in 2:
			_skids(Vector3(s*1.21,.24,j*1.807-.893),3+j*2+int(s>0.))
		k.use(K.FRAME)
	k.seal()

# A charging lift at the east end. Its two steel tines sit *between* the
# pallet runners. The port side plug and insulated lead reach a live post.
func _charger() -> void:
	k.place(Vector3(79.65,0,91.06))
	_tile(Y*.004,5.12,6.31,SLATE,K.TILE)
	for s: float in K.SIDES:
		_tile(X*2.46*s+Y*.009,.13,6.04,AMBER,K.ENAMEL)
	form(Vector3.ZERO,DECK,[
		[.89,1.23,.28,.29,GASKET,K.METAL],[1.02,1.44,.48,.41,FEED,K.ENAMEL],
		[1.08,1.49,.51,.88,AMBER,K.ENAMEL],[.92,1.37,.39,1.23,JADE,K.ENAMEL]],2)
	k.solid(Y*.99,Vector3(2.25,1.98,2.94))
	for s: float in K.SIDES:
		for j in 2:
			var hub := Vector3(1.004*s,.388,-.746+1.623*j)
			k.rod(hub-X*s*.19,hub+X*s*.184,.391,GASKET,K.ENAMEL,-1.,10)
			k.rod(hub+X*s*.187,hub+X*s*.216,.223,BRONZE,K.METAL,-1.,8)
		var leg := Vector3(.851*s,.978,.873)
		k.beam(leg,leg+Vector3(-.119*s,1.79,-.295),.14,.161,IVORY,K.ENAMEL)
		k.box(Vector3(.774*s,1.473,-1.374),Vector3(.183,2.92,.208),TEAL,K.METAL)
		k.box(Vector3(.774*s,1.586,-1.496),Vector3(.111,2.64,.065),NICKEL,K.METAL)
		k.box(Vector3(.52*s,.483,-2.246),Vector3(.209,.10,1.731),BRONZE,K.METAL)
		k.box(Vector3(.52*s,.89,-1.594),Vector3(.211,.91,.126),BRONZE,K.METAL)
		k.box(Vector3(.678*s,1.01,1.385),Vector3(.274,.137,.131),MINT,K.LIT)
	k.box(Vector3(0,1.167,-1.532),Vector3(1.963,.43,.131),JADE,K.METAL)
	k.box(Vector3(0,2.75,-1.371),Vector3(1.705,.179,.236),AMBER,K.ENAMEL)
	k.pad(Vector3(0,2.73,-.271),Vector3(1.86,.216,2.18),.31,IVORY,K.ENAMEL)
	k.box(Vector3(0,1.973,.734),Vector3(1.556,1.338,.126),LENS,K.GLASS,Basis(X,-.164))
	k.solid(Vector3(0,2.397,-.48),Vector3(1.88,.966,2.06))
	k.box(Vector3(0,1.389,-.23),Vector3(.927,.207,.926),GASKET,K.CLOTH)
	k.box(Vector3(0,1.654,.159),Vector3(.922,.677,.158),GASKET,K.CLOTH)
	_skids(Vector3(0,.405,-2.331),1)
	k.solid(Vector3(0,.492,-2.32),Vector3(2.058,.272,1.623))
	var post := Vector3(1.964,0,1.71)
	k.pad(post+Y*.94,Vector3(.927,1.87,.793),.179,TEAL,K.ENAMEL)
	k.solid(post+Y*.94,Vector3(.927,1.87,.793))
	k.box(post+Y*1.942,Vector3(.924,.135,.743),MINT,K.LIT)
	Sign.bolt(k,post+Vector3(0,1.04,-.419),.624,SOFT)
	pipe(PackedVector3Array([post+Vector3(-.371,1.49,0),Vector3(1.336,1.41,1.78),
		Vector3(1.223,.714,1.87),Vector3(.889,.544,1.823),Vector3(.545,.779,1.421)]),.063,GASKET,K.ENAMEL,6)
	k.seal()
