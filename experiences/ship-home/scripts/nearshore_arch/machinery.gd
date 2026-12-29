# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## The equipment which shapes the technical buildings. Fixed inlet vanes,
## winding jackets and optical paths only. No imitation gameplay indicators.
# Sight line from the mat and the bell is along local -Z. Keep the broad
# foot of the sail out over the leading edge, ahead of the two intakes.
const TACK := Vector3(-2.138,4.933,3.843)
const CLEW := Vector3(3.181,5.431,4.525)
const HEAD := Vector3(-1.553,10.943,3.522)
const GORES := 8
const BATTENS := 10
const TURQUOISE := Color("09beba")
const SEA_LIGHT := Color("4fffe4")

func build(kit: K) -> void:
	k = kit
	match k.kind:
		"clinic": _field()
		"academy": _school()
		"lab": _optics()
		"magic": _collector()
		"smith": _forge()

# Two cast yokes carry an open diagnostic toroid. Face the bright bore
# towards the approach from the reception gallery as well as the stairs.
func _field() -> void:
	k.place(Vector3(0,5.358,-.174),.629)
	var axle := Y*2.534
	for side: float in K.SIDES:
		var foot := X*side*2.129
		form(foot,DECK,[
			[.912,1.34,.619,0.,JADE,K.ENAMEL],
			[.866,1.218,.626,.243,k.paint,K.ENAMEL],
			[.796,1.113,.604,.473,PEARL,K.ENAMEL],
			[.458,.742,.446,1.123,PEARL,K.ENAMEL,Vector2(side*.193,0)],
			[.358,.607,.344,2.427,PEARL,K.ENAMEL,Vector2(side*.342,0)],
			[.307,.521,.261,2.678,TEAL,K.ENAMEL,Vector2(side*.352,0)]])
		k.solid(foot+Vector3(.204*side,1.333,0),Vector3(.911,2.666,1.351))
		k.rod(axle+X*side*1.897,axle+X*side*2.973,.309,BRONZE,K.METAL,-1.,12)
		k.rod(axle+X*side*2.943,axle+X*side*3.021,.194,k.light,K.LIT)
		for edge: float in K.SIDES:
			pipe(PackedVector3Array([foot+Vector3(-side*.309,.171,edge*.924),
					foot+Vector3(-side*.342,.69,edge*.924),
					foot+Vector3(-side*.278,.944,edge*.849),
					foot+Vector3(side*.019,1.339,edge*.497),
					foot+Vector3(side*.209,1.446,edge*.327)]),.082,BRONZE)
	k.seal()
	turn(axle,Basis.IDENTITY,[
		[1.612,-.359,GASKET,K.METAL],[1.726,-.426,PEARL,K.ENAMEL],
		[2.081,-.431,PEARL,K.ENAMEL],[2.216,-.369,k.paint,K.ENAMEL],
		[2.269,-.254,k.paint,K.ENAMEL],[2.269,.241,k.paint,K.ENAMEL],
		[2.219,.346,PEARL,K.ENAMEL],[2.108,.421,PEARL,K.ENAMEL],
		[1.907,.427,BRONZE,K.METAL],[1.819,.391,GASKET,K.ENAMEL],
		[1.746,.315,k.light,K.LIT],[1.633,.314,k.light,K.LIT],
		[1.579,.287,TEAL,K.ENAMEL],[1.579,-.264,k.light,K.LIT]],8,RIM)
	# Tangential contacts around the opening, never a slab across the eye.
	for j in 16:
		var axis := Basis(Z,TAU*j/16.)
		var seat := axle+axis.y*1.993
		k.solid(seat-Z*.008,Vector3(.821,.637,.758),axis)
		k.box(seat+Z*.432,Vector3(.421,.167,.051),JADE,K.ENAMEL,axis)
		k.box(seat+Z*.461,Vector3(.294,.087,.029),k.light if j%4 else AMBER,K.LIT,axis)
	for side: float in K.SIDES:
		var a := axle+Y*side*1.714
		var b := axle+Y*side*.776
		k.rod(a,b,.476,IVORY,K.ENAMEL,.246,12)
		k.rod(b+Y*side*.226,b,.391,BRONZE,K.METAL,.297,12)
		k.rod(b,b-Y*side*.108,.238,k.light,K.LIT,.154,12)
		k.solid((a+b)*.5,Vector3(.55,1.02,.55))

func _school() -> void:
	for side: float in K.SIDES:
		var h := 4.168 if side<0. else 3.064
		var s := Vector2(side*.54,.551)
		k.place(Vector3(side*2.529,4.797,-.804))
		# Wide roots sweep aft into the two wind-tunnel housings.
		form(Vector3.ZERO,DECK,[
			[1.586,2.253,1.081,0.,TEAL,K.ENAMEL],
			[1.516,2.123,1.117,.483,IVORY,K.ENAMEL],
			[1.139,1.752,.957,1.157,IVORY,K.ENAMEL,s*.39],
			[.777,1.331,.654,h-.881,IVORY,K.ENAMEL,s*.825],
			[.924,1.513,.88,h-.537,k.paint,K.ENAMEL,s],
			[1.039,1.647,.99,h-.118,k.paint,K.ENAMEL,s]])
		k.solid(Vector3(s.x*.5,(h-.393)*.5,-.317),Vector3(1.926,h-.393,2.553))
		var centre := Vector3(s.x,h,-s.y)
		_fan(centre,1.164 if side<0. else 1.007,k.paint)
		pipe(PackedVector3Array([Vector3(side*1.337,.13,.124),Vector3(side*1.445,1.092,.124),
				Vector3(side*1.431,h-1.187,.071),Vector3(side*1.407,h-.861,-.089),
				centre+Vector3(side*.632,-.604,.681)]),.107,K.GOLD)
		k.seal()
	k.place(Vector3(0,6.317,-1.122))
	form(Vector3.ZERO,ACROSS,[
		[1.162,.664,.378,-2.512,TEAL,K.ENAMEL],
		[.778,.403,.273,-1.336,IVORY,K.ENAMEL],
		[.686,.375,.249,-1.221,LENS,K.GLASS],
		[.686,.375,.249,1.221,IVORY,K.ENAMEL],
		[.778,.403,.273,1.336,TEAL,K.ENAMEL],
		[1.162,.664,.378,2.512,TEAL,K.ENAMEL]])
	k.solid(Vector3.ZERO,Vector3(4.531,.796,1.463))
	k.box(Vector3(0,.202,.672),Vector3(2.477,.087,.059),GLOW,K.LIT)
	k.seal()
	_sail()

# A nacelle in local +Z. The shell rolls back inside the intake. A separate
# recessed hub and seven pitched blades sit behind the bright return lip.
func _fan(p: Vector3, radius: float, paint: Color) -> void:
	var r := radius
	turn(p,Basis.IDENTITY,[
		[r*.571,-2.087,GASKET,K.METAL],[r*.673,-2.159,BRONZE,K.METAL],
		[r*.767,-2.142,paint,K.ENAMEL],[r*.841,-1.774,paint,K.ENAMEL],
		[r*.917,-1.114,IVORY,K.ENAMEL],[r,-.685,IVORY,K.ENAMEL],
		[r,1.049,TEAL,K.ENAMEL],[r*.973,1.404,paint,K.ENAMEL],
		[r*.909,1.974,paint,K.ENAMEL],[r*.86,2.112,NICKEL,K.METAL],
		[r*.789,2.141,NICKEL,K.METAL],[r*.718,2.076,JADE,K.ENAMEL],
		[r*.676,1.954,k.light,K.LIT],[r*.647,1.852,GASKET,K.ENAMEL],
		[r*.647,1.343,GASKET,K.ENAMEL]],4)
	k.solid(p,Vector3(r*1.634,r*1.667,4.123))
	var hub := p+Z*1.669
	k.rod(hub-Z*.36,hub+Z*.168,r*.293,BRONZE,K.METAL,r*.146,10)
	for j in 7:
		var angle := Basis(Z,TAU*j/7.)
		k.box(hub+angle.x*r*.431,Vector3(r*.548,.174,.111),NICKEL,K.METAL,
				angle*Basis(Z,.384)*Basis(X,.454))

# A curved antenna panel. The two skins share a 110 mm rolled edge.
# The last section is short of the mathematical apex so it still has a
# finite tangent inside the cap. Sight checks use the actual triangular cut.
static func sail_point(u: float, v: float) -> Vector3:
	var p := TACK.lerp(CLEW,u).lerp(HEAD,v)
	p.x += lerpf(-.538,1.049,u)*sin(v*PI)
	p.z += .768*sin(u*PI)*(1.-v)+.674*sin(v*PI)
	return p

func _sail() -> void:
	k.place()
	var heel := Vector3(-2.128,4.456,3.711)
	var shoe := Vector3(3.328,4.424,3.724)
	var peak := sail_point(.5,.982)
	# Each foot is seated in the sloping wing. The thick spar carries
	# the antenna, the shorter shock strut takes the thrust at the clew.
	for anchor: Vector3 in [heel,shoe]:
		plate(anchor+Y*.199,Vector3(.627,1.051,.262),.268,TEAL,K.ENAMEL,DECK)
	k.rod(shoe,CLEW,.137,BRONZE,K.METAL,.074)
	k.rod(shoe,shoe.lerp(CLEW,.578),.181,IVORY,K.ENAMEL,.14)
	var luff := PackedVector3Array([heel])
	var leech := PackedVector3Array()
	for j in range(BATTENS+1):
		var v := .982*j/BATTENS
		luff.append(sail_point(0.,v))
		leech.append(sail_point(1.,v))
	pipe(luff,.151,IVORY,K.ENAMEL,8)
	pipe(leech,.09,SEA_LIGHT,K.LIT)
	k.drum(peak,.223,.362,k.accent,K.ENAMEL,.176,10)
	k.drum(peak+Y*.233,.135,.158,SEA_LIGHT,K.LIT,.081)
	k.rod(CLEW-Z*.16,CLEW+Z*.154,.146,K.GOLD)
	for level: int in [0,3,6,8]:
		var spar := PackedVector3Array()
		for i in range(GORES+1):
			spar.append(sail_point(float(i)/GORES,.982*level/BATTENS))
		if level==0:
			pipe(spar,.109,BRONZE)
			# A second lit edge meets the leech. It is also the one facing
			# a walker looking straight ahead from the promenade at dusk.
			var strip := PackedVector3Array()
			for point: Vector3 in spar:
				strip.append(point+Vector3(0,-.043,.092))
			pipe(strip,.037,TURQUOISE,K.LIT)
		else:
			pipe(spar,.068,IVORY,K.ENAMEL)
	for side: float in K.SIDES:
		for j in range(BATTENS+1):
			var v := .982*j/BATTENS
			for i in range(GORES+1):
				var u := float(i if side>0. else GORES-i)/GORES
				var p := sail_point(u,v)
				var across := sail_point(u+.001,v)-sail_point(u-.001,v)
				var rising := sail_point(u,v+.001)-sail_point(u,v-.001)
				var n := across.cross(rising).normalized()*side
				var col := TURQUOISE.lerp(SEA_LIGHT,.11+.52*v+.106*sin(u*PI))
				_vertex(p+Z*side*.055,n,col,K.ENAMEL)
			if j>0:
				_join(k.sheet.vertices.size()-2*(GORES+1),GORES+1,false)
	# Short contacts follow the camber, leaving sky either side of the fin.
	for j in 5:
		var v := (j+.5)*.2
		for i in 2:
			var a := sail_point(i*.5,v)
			var b := sail_point((i+1)*.5,v)
			k.solid((a+b)*.5,Vector3(a.distance_to(b),1.178,.312),K.span(a,b))
		var lo := luff[1+j*2]
		var hi := luff[3+j*2]
		k.solid((lo+hi)*.5,Vector3(lo.distance_to(hi),.282,.282),K.span(lo,hi))

func _optics() -> void:
	# Slewing table and elevation trunnions carry the full tube. Both the
	# colour filter and the recessed objective share the inclined bore axis.
	k.place(Vector3(.961,5.963,-.922),-.775)
	turn(Vector3.ZERO,DECK,[
		[1.965,0.,TEAL,K.ENAMEL],[1.892,.244,BRONZE,K.METAL],
		[1.778,.276,GASKET,K.METAL],[1.753,.357,k.paint,K.ENAMEL],
		[1.694,.511,k.paint,K.ENAMEL],[1.577,.608,PEARL,K.ENAMEL]],5)
	k.solid(Y*.308,Vector3(3.086,.616,2.975))
	var pivot := Y*1.721
	var elevation := Basis(X,-.36)
	for side: float in K.SIDES:
		var foot := X*side*1.119+Y*.524
		form(foot,DECK,[
			[.297,.883,.286,0.,IVORY,K.ENAMEL],
			[.274,.773,.269,.298,IVORY,K.ENAMEL],
			[.211,.438,.192,1.172,k.paint,K.ENAMEL],
			[.173,.376,.164,1.289,k.paint,K.ENAMEL]])
		k.rod(pivot+X*side*.795,pivot+X*side*1.528,.501,TEAL,K.ENAMEL,-1.,16)
		k.rod(pivot+X*side*1.52,pivot+X*side*1.622,.357,BRONZE,K.METAL,.311,12)
		k.rod(pivot+X*side*1.612,pivot+X*side*1.645,.223,k.light,K.LIT,-1.,12)
		k.solid(foot+Y*.592,Vector3(.726,1.643,1.019))
	k.seal()
	turn(pivot,elevation,[
		[.459,-2.653,LENS,K.GLASS],[.566,-2.595,BRONZE,K.METAL],
		[.617,-2.463,k.paint,K.ENAMEL],[.644,-1.789,GASKET,K.METAL],
		[.848,-1.657,IVORY,K.ENAMEL],[.96,-.774,IVORY,K.ENAMEL],
		[1.008,.451,k.paint,K.ENAMEL],[1.026,1.417,GASKET,K.METAL],
		[1.055,1.456,PEARL,K.ENAMEL],[1.231,1.927,PEARL,K.ENAMEL],
		[1.249,2.566,k.paint,K.ENAMEL],[1.191,2.742,NICKEL,K.METAL],
		[1.071,2.784,GASKET,K.METAL],[.996,2.716,JADE,K.ENAMEL],
		[.93,2.453,k.light,K.LIT],[.883,2.411,LENS,K.GLASS],
		[.626,2.524,Color("5695b6"),K.GLASS],[.229,2.614,Color("99dce4"),K.GLASS]],5)
	k.solid(pivot+elevation.z*.199,Vector3(1.833,1.791,4.926),elevation)
	k.solid(pivot+elevation.z*2.303,Vector3(2.162,2.189,1.008),elevation)
	for side: float in K.SIDES:
		var a := pivot+elevation.x*side*.723+elevation.y*.665
		k.rod(a-elevation.z*.846,a+elevation.z*1.811,.082,K.GOLD)
		k.rod(a+elevation.z*1.664,a+elevation.z*2.114,.14,JADE,K.ENAMEL)

func _collector() -> void:
	# Eight scoops feed a continuous annular drain. Keep their centres
	# clear, including the sight line straight up through both lips.
	var level := 5.362
	k.hoop(Y*(level+.047),Y,1.925,.309,.217,BRONZE,K.METAL,28)
	k.hoop(Y*(level+.147),Y,1.831,.157,.074,k.light,K.LIT,28)
	for j in 8:
		k.place(Vector3.ZERO,PI*j*.25)
		var long := j%2 == 1
		var h := 2.436 if long else 1.419
		var scoop := Vector3(0,level,1.985)
		form(scoop,DECK,[
			[.656,.19,.147,0.,JADE,K.ENAMEL],
			[.739,.235,.193,.137,BRONZE,K.METAL,Vector2(0,-.116)],
			[.932,.256,.211,h*.181,k.paint,K.ENAMEL,Vector2(0,-.784)],
			[1.101,.243,.231,h*.419,k.paint,K.ENAMEL,Vector2(0,-1.488)],
			[1.099,.176,.162,h*.687,TEAL,K.GLASS,Vector2(0,-1.973)],
			[.966,.147,.141,h*.898,k.accent,K.GLASS,Vector2(0,-2.201)],
			[.819,.114,.103,h-.083,PEARL,K.ENAMEL,Vector2(0,-2.251)],
			[.711,.071,.063,h,PEARL,K.ENAMEL,Vector2(0,-2.254)]])
		var knee := scoop+Vector3(0,h*.419,1.488)
		var tip := scoop+Vector3(0,h,2.254)
		for pair: Array in [[scoop,knee],[knee,tip]]:
			var a: Vector3 = pair[0]
			var b: Vector3 = pair[1]
			k.solid((a+b)*.5,Vector3(a.distance_to(b),.271,1.585),K.span(a,b,X))
		pipe(PackedVector3Array([scoop,scoop+Vector3(0,.165,-.095),
				scoop+Vector3(0,h*.181,.542),knee-Z*.235,
				scoop+Vector3(0,h*.687,1.798),tip+Vector3(0,-.119,-.143),tip-Y*.041]),
				.064,BRONZE)
	k.seal()
	k.place()
	# This return ends over the wall bowl, separate from the player's basin.
	var outlet := Vector3(-3.443,1.123,0.)
	pipe(PackedVector3Array([Vector3(-1.822,5.257,0),Vector3(-1.817,4.795,0),
			Vector3(-1.993,4.612,0),Vector3(-3.544,3.911,0),Vector3(-3.716,3.721,0),
			Vector3(-3.716,1.464,0),Vector3(-3.64,1.369,0),
			Vector3(-3.488,1.282,0),outlet]),.119,K.CU,K.METAL,8)
	k.drum(outlet,.118,.13,BRONZE,K.METAL,.149)
	k.solid(Vector3(-3.716,2.624,0),Vector3(.258,2.616,.258))
	for y: float in [1.612,3.418]:
		k.box(Vector3(-3.852,y,0),Vector3(.312,.132,.327),JADE,K.ENAMEL)
		k.drum(Vector3(-3.716,y,0),.154,.083,K.GOLD)

func _forge() -> void:
	# Keep the flue concentric with the hearth. The induction jacket is
	# deliberately cut back around its winding between the two cast shoes.
	k.place(Vector3(2.784,4.934,-2.988))
	turn(Vector3.ZERO,DECK,[
		[1.221,0.,GASKET,K.METAL],[1.302,.243,k.paint,K.ENAMEL],
		[1.192,.494,k.paint,K.ENAMEL],[1.003,.696,k.accent,K.ENAMEL],
		[.968,.894,BRONZE,K.METAL],[.713,.967,GASKET,K.METAL],
		[.713,2.237,BRONZE,K.METAL],[1.002,2.321,k.paint,K.ENAMEL],
		[1.033,2.711,IVORY,K.ENAMEL],[.985,2.866,IVORY,K.ENAMEL],
		[.814,3.109,k.accent,K.ENAMEL],[.767,3.398,BRONZE,K.METAL],
		[.823,3.472,GASKET,K.METAL],[.638,3.479,GASKET,K.METAL],
		[.579,3.034,GASKET,K.ENAMEL]],5)
	var coil := PackedVector3Array()
	for j in 53:
		var point := Z.rotated(Y,TAU*4.*j/52.)
		coil.append(point*.804+Y*(.882+1.478*j/52.))
	pipe(coil,.093,K.CU)
	for j in 4:
		k.hoop(Y*(1.068+j*.364),Y,.733,.046,.083,k.light,K.LIT,16)
	k.solid(Y*1.707,Vector3(1.837,3.487,1.824))
	k.seal()
	k.place()
	# Air drawn through the axial intake crosses the manifold before it
	# returns to the hot side. Twin ferrules stand proud of the insulation.
	var centre := Vector3(-1.971,6.302,.216)
	form(centre,DECK,[
		[1.776,2.436,.659,-1.393,TEAL,K.ENAMEL],
		[1.661,2.314,.637,-1.166,k.accent,K.ENAMEL],
		[1.212,1.723,.465,-.746,k.paint,K.ENAMEL],
		[1.096,1.473,.449,-.512,k.paint,K.ENAMEL]])
	_fan(centre,1.404,k.accent)
	k.solid(centre-Y*1.008,Vector3(2.917,.759,4.132))
	for side: float in K.SIDES:
		var y := 6.447+side*.293
		var p := Vector3(.813,y,-.679+side*.151)
		pipe(PackedVector3Array([Vector3(-1.036,y,p.z),p-X*.568,p+Vector3(-.162,0,-.081),
				p+Vector3(.166,0,-.35),Vector3(2.023,y,-1.902),
				Vector3(2.431,y,-2.149),Vector3(2.659,y,-2.516)]),
				.192,BRONZE if side>0. else FEED,K.ENAMEL,8)
		for x: float in [-.417,.118]:
			k.rod(Vector3(x-.074,y,p.z),Vector3(x+.074,y,p.z),.248,JADE)
	k.solid(Vector3(.241,6.447,-.697),Vector3(2.14,.975,.64))
	var a := Vector3(.812,6.447,-.849)
	var b := Vector3(2.616,6.447,-2.331)
	k.solid((a+b)*.5,Vector3(a.distance_to(b),.975,.637),K.span(a,b))
