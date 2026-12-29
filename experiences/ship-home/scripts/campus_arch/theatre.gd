# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## The lower lecture tiers face the garden. The centre aisle stays flat
## all the way to the inner face of the raised chart library.
const SWEEP := 1.772
const START := -SWEEP*.5
const BAYS := 18

func build() -> void:
	k.place(Vector3(74.5,6,-45.25),PI)
	_library()
	k.seal()
	for side: float in K.SIDES:
		_seating(side)
		k.seal()
	_table()

func _library() -> void:
	# Four springers touch the ground, each with a warm reading niche.
	for i in 4:
		var bearing := Basis(Y,(i-1.5)*.486)
		var root := bearing.z*22.631
		form(root,bearing*DECK,[
			[2.353,3.345,.892,0.,TEAL,K.ENAMEL],
			[2.286,3.281,.912,.574,BRONZE,K.METAL],
			[1.782,2.759,1.112,1.631,IVORY,K.ENAMEL],
			[1.516,2.483,1.227,5.408,IVORY,K.ENAMEL],
			[2.977,3.64,1.631,7.863,JADE,K.ENAMEL]],2)
		k.solid(root+Y*3.898,Vector3(3.699,7.796,5.584),bearing)
		k.use(K.CARVING)
		var seat := root-bearing.z*2.813
		plate(seat+Y*3.431,Vector3(2.707,4.966,.832),.644,TEAL,K.ENAMEL,bearing)
		for j in 4:
			k.box(seat+Y*(2.216+j*.593)-bearing.z*.428,
					Vector3(1.911-.34*absf(j-1.4),.192,.058),GLOW if j==2 else POOL,K.LIT,bearing)
		k.use(K.FRAME)
		settle(root-bearing.z*3.762,3.893,(i-1.5)*.486+PI,PORT)
	k.seal()
	arc(Vector3.ZERO,START,SWEEP,BAYS,[
		[17.918,7.486,LINEN,K.TILE],[25.839,7.486,PORT,K.ENAMEL],
		[26.287,7.886,IVORY,K.ENAMEL],[26.374,8.62,LAGOON,K.ENAMEL],
		[26.167,9.228,TEAL,K.ENAMEL],[17.206,9.228,LAGOON,K.ENAMEL],
		[17.024,8.877,IVORY,K.ENAMEL],[17.221,7.982,IVORY,K.ENAMEL]])
	arc(Vector3.ZERO,START+.028,SWEEP-.056,BAYS,[
		[18.271,9.087,PORT,K.ENAMEL],[25.609,9.087,SKY,K.GLASS],
		[25.553,14.186,GLOW,K.LIT],[25.452,14.506,LENS,K.GLASS],
		[18.519,14.506,SOFT,K.LIT],[18.314,14.088,LENS,K.GLASS]])
	arc(Vector3.ZERO,START,SWEEP,BAYS,[
		[17.801,14.371,BRONZE,K.METAL],[25.98,14.371,TEAL,K.ENAMEL],
		[26.423,14.871,WING,K.ENAMEL],[26.307,15.627,WING,K.ENAMEL],
		[25.398,16.426,WING,K.ENAMEL],[23.401,17.094,LAGOON,K.ENAMEL],
		[20.225,17.253,IVORY,K.ENAMEL],[17.332,15.414,IVORY,K.ENAMEL],
		[17.079,14.866,LAGOON,K.ENAMEL]])
	arc_floor(Y*12.186,START,SWEEP,9,17.526,26.091,9.35)
	for j in range(BAYS+1):
		var bearing := Basis(Y,START+.028+(SWEEP-.056)*j/BAYS)
		var r := bearing.z
		var full := j%3==0
		if not full:
			k.use(K.CARVING)
		k.beam(r*18.247+Y*9.143,r*18.327+Y*14.514,
				.257 if full else .113,.231,IVORY if full else BRONZE,K.ENAMEL,r)
		k.beam(r*25.681+Y*9.143,r*25.622+Y*14.514,.241,.256,TEAL,K.ENAMEL,r)
		if full:
			# A continuous copper path returns over the top of every third bay.
			k.use(K.CARVING)
			pipe(PackedVector3Array([r*18.321+Y*13.725,r*17.03+Y*14.667,
					r*17.33+Y*15.499,r*20.26+Y*17.342,r*23.399+Y*17.186,
					r*25.404+Y*16.508,r*26.347+Y*15.691,r*26.28+Y*14.719,
					r*25.544+Y*13.782]),.123,BRONZE)
		if j<BAYS:
			k.use(K.CARVING)
			var axes := bearing*Basis(Y,(SWEEP-.056)/BAYS*.5)
			var at := axes.z*18.203+Y*11.52
			k.box(at,Vector3(1.779,.17,.176),BRONZE,K.METAL,axes)
			k.box(at+Y*(1.279+.088*(j%4)),Vector3(1.341,.154,.092),
					SOFT if j%3 else MINT,K.LIT,axes)
			k.use(K.INSIDE)
			var beam := axes.z*20.511+Y*7.477
			k.box(beam,Vector3(.432,.131,4.752),WALNUT,K.WOOD,axes)
			k.box(beam-Y*.076,Vector3(.169,.042,3.892),SOFT,K.LIT,axes)
		k.use(K.FRAME)

func _seating(side: float) -> void:
	# Gaps between the paired tiers are doorways, not dark glass.
	for i in 3:
		var radius := 8.487+i*3.299
		var gap := asin(1.842/radius)
		var run := .946-gap
		var start := gap if side>0. else -.946
		var r := radius+1.343
		var rise := .391+i*.057
		var dye := LAGOON if i!=1 else PORT
		arc(Vector3.ZERO,start,run,6,[
			[radius,0.,TEAL,K.ENAMEL],[r,0.,dye,K.ENAMEL],
			[r,rise,WALNUT,K.WOOD],[radius+.121,rise,K.HONEY,K.WOOD],
			[radius,rise-.12,TEAL,K.ENAMEL]])
		arc_floor(Y*(rise*.5),start,run,5,radius,r,rise)
		k.use(K.CARVING)
		arc(Vector3.ZERO,start,run,8,[
			[r-.303,rise-.096,PORT,K.ENAMEL],[r,rise-.096,dye,K.ENAMEL],
			[r+.078,rise+.573,BRONZE,K.METAL],[r-.174,rise+.573,dye,K.CLOTH]])
		for j in range(7):
			var bearing := Basis(Y,start+j*run/6.)
			var p := bearing.z*(r-.71)+Y*(rise+.074)
			k.box(p,Vector3(.098,.243,1.107),BRONZE,K.METAL,bearing)
			k.use(K.INSIDE)
			if j<6:
				var axes := bearing*Basis(Y,run/12.)
				var pad := axes.z*(r-.864)+Y*(rise+.052)
				k.box(pad,Vector3(run*(r-.864)/6.-.159,.132,.651),
						LINEN if j%3 else SUN,K.CLOTH,axes)
			k.use(K.CARVING)
		k.use(K.FRAME)

func _table() -> void:
	var p := Z*5.503
	turn(p,DECK,[
		[2.011,0.,JADE,K.ENAMEL],[2.129,.217,BRONZE,K.METAL],
		[1.396,.395,IVORY,K.ENAMEL],[1.161,.695,LAGOON,K.ENAMEL],
		[1.703,.788,TEAL,K.ENAMEL],[1.661,.971,PORT,K.GLASS]],4)
	k.solid(p+Y*.479,Vector3(3.287,.958,3.287))
	var star := p+Y*2.077
	k.rod(p+Y*.962,star,.103,BRONZE)
	turn(star,DECK,[
		[.195,-.559,SUN,K.ENAMEL],[.516,-.281,SOFT,K.LIT],
		[.581,0.,AMBER,K.LIT],[.489,.302,AMBER,K.LIT],[.167,.547,SUN,K.ENAMEL]],2)
	k.solid(star-Y*.237,Vector3(1.184,1.726,1.184))
	k.use(K.CARVING)
	for j in 3:
		var normal := Vector3(.138+j*.153,1.,-.44+.29*j).normalized()
		var radius := .812+.294*j
		var dir := normal.cross(Z).normalized()
		k.hoop(star,normal,radius,.041,.038,K.GOLD,K.METAL,24)
		k.rod(star-dir*radius,star+dir*radius,.024,BRONZE,K.METAL,-1.,6)
		var planet := star+dir.rotated(normal,j*2.09)*radius
		k.drum(planet,.119,.213,POOL if j!=1 else K.RED,K.ENAMEL,.082)
	k.use(K.FRAME)
