# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## The tall pair face west towards the arrival mat. The open angular
## instrument hangs on two bearings, clear of the glazed chart room.
const BASE := Vector3(106.45,6,-45.8)
const AZIMUTH := -1.225
const AXLE := Vector3(0,32.44,6.694)
const STOREY := 9.742
const FIRST := 9.412

func build() -> void:
	k.place(BASE,AZIMUTH)
	for side: float in K.SIDES:
		_pier(side)
		k.seal()
		var floors := 4 if side<0. else 3
		for i in floors:
			_room(side,i)
		_crown(side,floors)
		k.seal()
	_atlas()
	k.seal()
	_meridian()
	k.seal()

# The entrance between the foundations continues through to the east.
func _pier(side: float) -> void:
	var foot := X*side*11.514
	form(foot,DECK,[
		[5.836,8.92,2.999,0.,PORT,K.ENAMEL],
		[5.788,8.898,3.062,.694,BRONZE,K.METAL],
		[5.489,8.534,3.019,1.117,WING,K.ENAMEL],
		[5.138,8.172,2.853,2.638,TEAL,K.ENAMEL],
		[4.628,7.432,2.704,3.029,LENS,K.GLASS],
		[4.628,7.432,2.704,6.301,GLOW,K.LIT],
		[4.692,7.479,2.724,6.593,GASKET,K.METAL],
		[5.229,7.917,2.867,6.957,IVORY,K.ENAMEL],
		[5.743,8.411,3.097,8.173,IVORY,K.ENAMEL],
		[5.561,8.27,2.978,9.62,LAGOON,K.ENAMEL]])
	k.solid(foot+Y*4.7,Vector3(9.33,9.4,15.391))
	k.solid(foot+Y*1.317,Vector3(10.94,2.634,12.79))
	panes(foot+Vector3(0,4.665,7.442),3.679,3.122,3)
	panes(foot+Vector3(-side*4.637,4.665,0),9.217,3.12,7,-side*PI*.5)
	for z: float in [-4.464,4.464]:
		var origin := foot+Vector3(-side*4.759,0,z)
		form(origin,DECK,[
			[1.106,.918,.471,.32,TEAL,K.ENAMEL],
			[1.224,.792,.562,1.39,IVORY,K.ENAMEL],
			[.744,.668,.416,4.342,IVORY,K.ENAMEL,Vector2(-side*.427,0)],
			[1.151,.874,.568,7.773,BRONZE,K.METAL,Vector2(-side*.576,0)]],2)
		k.solid(origin+Vector3(-side*.36,3.843,0),Vector3(1.97,7.686,1.465))
		k.use(K.CARVING)
		var rail := origin-X*side*1.115
		pipe(PackedVector3Array([rail+Y*.794,rail+Y*3.861,
				rail+Vector3(-side*.343,5.794,0),rail+Vector3(-side*.664,7.62,0)]),.091,SUN)
		k.use(K.FRAME)
	settle(foot-X*side*6.132,4.71,-side*PI*.5,LAGOON)

# Each pair of levels steps aft. The load returns to the same two long
# keels, with the sunbreakers carried on the outside of the glazed band.
func _origin(side: float, i: int) -> Vector3:
	return Vector3(side*(11.514+.32*i),FIRST+STOREY*i,-.617*i)

func _room(side: float, i: int) -> void:
	var p := _origin(side,i)
	var x := 5.538-.154*i
	var d := 8.195-.417*i
	var r := 2.84-.169*i
	var coat := LAGOON if i==1 or (i==3 and side<0.) else WING
	var line := SOFT if i%2==0 else MINT
	var shift := Vector2(side*.32,.617)
	form(p,DECK,[
		[x-.249,d-.322,r,0.,BRONZE,K.METAL],
		[x,d,r,.382,coat,K.ENAMEL],
		[x-.084,d-.115,r,.954,coat,K.ENAMEL],
		[x-.525,d-.588,r-.343,1.289,LENS,K.GLASS],
		[x-.525,d-.588,r-.343,4.496,line,K.LIT],
		[x-.478,d-.537,r-.311,4.734,JADE,K.ENAMEL],
		[x-.468,d-.522,r-.317,5.047,SKY,K.GLASS],
		[x-.468,d-.522,r-.317,8.146,GASKET,K.METAL],
		[x-.17,d-.137,r,8.366,coat,K.ENAMEL],
		[x+.018,d,r,8.819,coat,K.ENAMEL],
		[x-.353,d-.602,r-.292,STOREY+.12,NICKEL,K.METAL,shift]],3)
	k.solid(p+Y*(STOREY*.5),Vector3(2.*x-.898,STOREY,2.*d-1.126))
	# Stand the mullions in the recess rather than on the white rims.
	panes(p+Vector3(0,2.878,d-.574),4.877,2.989,4,0.,SOFT,i)
	panes(p+Vector3(0,6.59,d-.514),4.877,2.919,4,0.,line,i+1)
	panes(p+Vector3(0,2.881,.58-d),4.881,2.941,4,PI,MINT,i)
	panes(p+Vector3(side*(x-.513),2.883,0),2.*(d-r)-.627,2.954,6,side*PI*.5,SOFT,i)
	panes(p+Vector3(side*(x-.456),6.58,0),2.*(d-r)-.596,2.925,6,side*PI*.5,line,i+2)
	for s: float in K.SIDES:
		var a := p+Vector3(s*(x-2.157),.233,d-.115)
		var b := a+Vector3(side*.063,8.452,0)
		k.beam(a,b,.341,.496,IVORY,K.ENAMEL)
		k.use(K.CARVING)
		k.rod(a+Z*.282,b+Z*.282,.063,BRONZE,K.METAL,-1.,6)
		k.use(K.FRAME)
	var start := p+X*side*(x-.252)
	var end := _origin(side,i+1)+X*side*(x-.406)
	k.beam(start,end,.683,2.576,TEAL,K.ENAMEL)
	k.beam(start+X*side*.37,end+X*side*.37,.112,.779,SUN,K.ENAMEL)

func _crown(side: float, floors: int) -> void:
	var at := _origin(side,floors)
	var high := side<0.
	var rise := 10.662 if high else 5.19
	var lean := Vector2(side*.797,1.126)
	form(at,DECK,[
		[4.881,6.729,2.351,-.191,JADE,K.ENAMEL],
		[5.259,7.117,2.654,.72,LAGOON,K.ENAMEL],
		[5.278,7.183,2.798,1.175,BRONZE,K.METAL],
		[5.021,6.874,2.761,1.527,SKY,K.GLASS],
		[4.204,6.122,2.469,rise*.603,WING,K.ENAMEL,lean*.64],
		[3.373,5.471,2.3,rise*.733,WING,K.ENAMEL,lean],
		[2.127,4.903,1.849,rise-.327,LAGOON,K.ENAMEL,lean],
		[1.715,4.331,1.546,rise,TEAL,K.ENAMEL,lean]],4)
	k.solid(at+Y*rise*.5,Vector3(7.402,rise,10.383))
	for edge: float in K.SIDES:
		var a := at+Vector3(edge*2.611,1.384,6.675)
		var tip := at+Vector3(edge*1.186+lean.x,rise-.107,2.694)
		pipe(PackedVector3Array([a,a.lerp(tip,.5)+Z*.689,tip]),.212,IVORY,K.ENAMEL)
	var mast := at+Vector3(lean.x,rise-.28,-3.317)
	if high:
		turn(mast,DECK,[
			[1.197,0.,BRONZE,K.METAL],[.969,.766,IVORY,K.ENAMEL],
			[.524,1.212,LAGOON,K.ENAMEL],[.237,4.114,JADE,K.METAL]],2)
		k.solid(mast+Y*1.951,Vector3(.854,4.09,.854))
		mast.y += 4.1
	else:
		mast.y += .27
	beacon(mast,MINT if high else AMBER)
	k.use(K.CARVING)
	for j in range(-2,3):
		plate(at+Vector3(lean.x,rise-.018,j*1.078-.472),Vector3(2.486,.842,.142),.127,
				NICKEL if j==0 else LENS,K.GLASS,DECK,1)
	k.use(K.FRAME)

func _atlas() -> void:
	# Freestanding double-height public room. Leave a clear line at floor
	# level and an open slot between this dome and the crossing above.
	form(Vector3.ZERO,DECK,[
		[9.242,7.291,3.992,7.491,LINEN,K.TILE],
		[10.914,8.666,4.287,7.939,BRONZE,K.METAL],
		[11.704,9.334,5.131,8.822,LAGOON,K.ENAMEL],
		[11.761,9.413,5.226,9.451,PEARL,K.ENAMEL],
		[10.788,8.646,5.239,10.037,LENS,K.GLASS],
		[10.562,8.411,5.161,12.139,SOFT,K.LIT],
		[10.521,8.398,5.229,12.422,IVORY,K.ENAMEL],
		[9.636,7.738,5.892,13.052,IVORY,K.ENAMEL],
		[7.148,5.647,-1.,13.849,TEAL,K.ENAMEL]],4)
	k.solid(Y*10.509,Vector3(17.415,6.016,15.691))
	for side: float in K.SIDES:
		for j in range(-2,3):
			var rib := Vector3(2.069*j,9.75,side*8.71)
			k.rod(rib,rib+Vector3(0,2.894,-side*.301),.147,BRONZE,K.METAL,-1.,6)
		k.use(K.CARVING)
		plate(Vector3(0,7.478,side*4.47),Vector3(9.38,.73,.125),.28,SOFT,K.LIT,DECK)
		k.use(K.FRAME)
	k.seal()
	form(Y*18.135,ACROSS,[
		[3.247,2.372,1.484,-8.67,IVORY,K.ENAMEL],
		[2.627,1.839,1.219,-5.371,LAGOON,K.ENAMEL],
		[2.502,1.661,1.196,-5.023,LENS,K.GLASS],
		[2.502,1.661,1.196,5.023,LAGOON,K.ENAMEL],
		[2.627,1.839,1.219,5.371,IVORY,K.ENAMEL],
		[3.247,2.372,1.484,8.67,IVORY,K.ENAMEL]])
	k.solid(Y*18.135,Vector3(16.811,3.563,5.192))
	panes(Vector3(0,18.135,2.511),9.955,2.233,7)
	panes(Vector3(0,18.135,-2.511),9.955,2.233,7,PI)

func _meridian() -> void:
	# A large through sight on a bearing at each side. There is no backing
	# behind the hole, even on the last draw at the horizon.
	turn(AXLE,Basis.IDENTITY,[
		[6.261,-.623,PORT,K.ENAMEL],[6.742,-1.044,IVORY,K.ENAMEL],
		[7.844,-1.032,IVORY,K.ENAMEL],[8.383,-.721,TEAL,K.ENAMEL],
		[8.431,.593,TEAL,K.ENAMEL],[7.974,.951,PEARL,K.ENAMEL],
		[7.118,.973,BRONZE,K.METAL],[6.831,.748,GASKET,K.METAL],
		[6.641,.502,MINT,K.LIT],[6.237,.471,LAGOON,K.ENAMEL]],9,RIM)
	for side: float in K.SIDES:
		var seat := AXLE+X*side*8.126
		k.rod(seat-Z*5.085,seat+Z*1.561,1.603,BRONZE,K.METAL,1.211,12)
		k.rod(seat+Z*1.557,seat+Z*1.734,.913,PORT,K.ENAMEL,.761,12)
		k.rod(seat+Z*1.726,seat+Z*1.798,.516,AMBER,K.LIT,-1.,12)
		k.solid(seat-Z*1.683,Vector3(2.611,2.754,6.863))
	for i in 20:
		var axes := Basis(Z,TAU*i/20.)
		var p := AXLE+axes.y*7.338
		k.solid(p,Vector3(2.389,2.204,1.813),axes)
		k.use(K.CARVING)
		k.box(p+Z*.976,Vector3(.226,.917,.174),SUN if i%5 else AMBER,K.LIT,axes)
		k.use(K.FRAME)
	var axis := Vector3(.356,.507,.786).normalized()
	k.hoop(AXLE,axis,5.874,.221,.266,SUN,K.METAL,32)
	var spindle := Z.cross(axis).normalized()
	for side: float in K.SIDES:
		k.rod(AXLE+spindle*side*5.441,AXLE+spindle*side*6.49,.237,IVORY,K.ENAMEL)
		k.rod(AXLE+spindle*side*5.237,AXLE+spindle*side*5.676,.309,GLOW,K.LIT)
