# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabrication.gd"
## A two-ended observation car. The rolled perimeter, dark equator and
## stepped induction bells follow the shipyard's pressed ceramic sections.
## Make each sheet only once. Nothing here instantiates a room or a ship.
const SIGN_Y := 1.615
const WELL := 1.035
const SLIDE := 1.09
const POD_X := 1.17
const POD_Z := 2.39
const WINDOW := [
	[1.437,3.71,1.22,.49,LENS,K.GLASS],
	[1.465,3.76,1.26,1.29,LENS,K.GLASS],
	[1.425,3.68,1.23,1.71,LENS,K.GLASS],
	[1.34,3.49,1.16,2.06,LENS,K.GLASS]
]

func build() -> Dictionary:
	begin()
	var out := {}
	_profile()
	out.far = take()
	_shell()
	_posts()
	_bells()
	out.body = take()
	_windows()
	out.panes = take()
	_motors()
	out.drive = take()
	_trim()
	out.trim = take()
	_saloon()
	out.cabin = take()
	_shutter()
	out.shutter = take()
	_pallet()
	out.pallet = take()
	_guard()
	out.rail = take()
	finish()
	return out

# Single opaque silhouette beyond the range of visible furnishings. Keep
# the skylight, twin boots, light belt and alternating window mullions.
func _profile() -> void:
	form(Vector3.ZERO,DECK,[
		[1.12,3.41,.94,-.42,TEAL,K.ENAMEL],
		[1.55,3.91,1.21,.09,IVORY,K.ENAMEL],
		[1.46,3.77,1.18,.53,Color("e8a858"),K.LIT],
		[1.43,3.72,1.19,1.76,JADE,K.ENAMEL],
		[1.39,3.59,1.17,2.04,PEARL,K.ENAMEL],
		[1.52,3.67,1.25,2.19,TEAL,K.ENAMEL],
		[1.14,3.12,.95,2.53,IVORY,K.ENAMEL],
		[.82,1.97,.73,2.69,TIDE,K.ENAMEL]],1)
	for side: float in K.SIDES:
		for z: float in [-2.23,-.93,.93,2.23]:
			k.box(Vector3(side*1.449,1.12,z),Vector3(.112,1.29,.126),JADE,K.ENAMEL)
		k.box(Vector3(0,1.12,3.742*side),Vector3(.16,1.3,.09),TEAL,K.ENAMEL)
		for x: float in K.SIDES:
			k.drum(Vector3(x*POD_X,-.39,side*POD_Z),.43,.64,JADE,K.ENAMEL,.566,6)
			k.drum(Vector3(x*POD_X,-.739,side*POD_Z),.41,.09,MINT,K.LIT,-1.,6)

func _shell() -> void:
	# Turn the deck skin back into the central well. Neither face covers
	# the opening. The two copper leaves retract under the wooden floor.
	form(Vector3.ZERO,DECK,[
		[WELL,WELL,1.012,-.46,NICKEL,K.METAL],
		[1.108,1.108,1.078,-.51,MINT,K.LIT],
		[1.158,1.158,1.11,-.51,JADE,K.ENAMEL],
		[1.301,3.35,1.18,-.448,TEAL,K.ENAMEL],
		[1.517,3.796,1.31,-.152,GASKET,K.METAL],
		[1.56,3.86,1.28,-.046,BRONZE,K.METAL],
		[1.56,3.86,1.28,.012,WALNUT,K.WOOD],
		[1.133,1.133,1.104,.012,BRONZE,K.METAL],
		[WELL,WELL,1.012,.012,GASKET,K.METAL]],4,RIM)
	form(Vector3.ZERO,DECK,[
		[1.497,3.79,1.27,.01,IVORY,K.ENAMEL],
		[1.534,3.835,1.26,.194,PEARL,K.ENAMEL],
		[1.49,3.79,1.25,.396,TIDE,K.ENAMEL],
		[1.461,3.74,1.24,.443,BRONZE,K.METAL],
		[1.456,3.739,1.24,.471,GASKET,K.ENAMEL],
		[1.45,3.735,1.235,.534,WALNUT,K.WOOD],
		[1.308,3.557,1.185,.512,LINEN,K.CLOTH],
		[1.295,3.573,1.16,.008,JADE,K.ENAMEL]],4,RIM)
	# Rolled visor and headlining. A second, lower-radius, raised roof
	# draws the eye down the middle of the car from the hills above.
	form(Vector3.ZERO,DECK,[
		[1.259,3.406,1.07,1.986,GASKET,K.METAL],
		[1.395,3.561,1.175,1.975,TEAL,K.ENAMEL],
		[1.494,3.684,1.267,2.052,MINT,K.LIT],
		[1.511,3.719,1.284,2.088,IVORY,K.ENAMEL],
		[1.507,3.722,1.281,2.172,PEARL,K.ENAMEL],
		[1.35,3.51,1.2,2.351,TEAL,K.ENAMEL],
		[1.03,3.111,.91,2.433,JADE,K.ENAMEL]],4)
	form(Vector3.ZERO,DECK,[
		[1.085,2.906,.94,2.36,BRONZE,K.METAL],
		[1.091,2.896,.98,2.476,GASKET,K.METAL],
		[.976,2.72,.86,2.542,TIDE,K.ENAMEL],
		[.962,2.71,.84,2.604,IVORY,K.ENAMEL],
		[.747,2.435,.694,2.692,PEARL,K.ENAMEL]],3)
	# Cast cheek pieces and a central high lamp give both noses a face.
	for side: float in K.SIDES:
		var turn_end := Basis(Y,PI if side < 0. else 0.)
		var at := Vector3(0,.164,side*3.832)
		plate(at,Vector3(1.236,.342,.198),.155,TEAL,K.ENAMEL,turn_end)
		plate(at+Z*.103*side,Vector3(.955,.144,.076),.065,LIGHT,K.LIT,turn_end)
		k.box(Vector3(0,2.135,side*3.721),Vector3(.535,.09,.075),AMBER,K.LIT)
		for x: float in K.SIDES:
			var axis := turn_end * Basis(Y,.33*x)
			turn(Vector3(.813*x*side,-.114,3.567*side),axis,[
				[.245,-.147,JADE,K.METAL],[.223,.298,NICKEL,K.METAL],
				[.198,.378,GASKET,K.METAL],[.154,.385,MINT,K.LIT],
				[.104,.263,MINT,K.LIT]],2)

func _windows() -> void:
	# One curved skin shared by the exterior and the actual passenger eye.
	# Avoid caps at sill or lintel height crossing the rider or the door.
	var a := _section(Vector3.ZERO,DECK,WINDOW[0],6,false)
	for i in range(1,WINDOW.size()):
		var b := _section(Vector3.ZERO,DECK,WINDOW[i],6,false)
		_strip(a,b,LENS,K.GLASS,true,null,null,false)
		a = b

func _posts() -> void:
	for s: float in K.SIDES:
		for z: float in K.SIDES:
			for span: float in [.953,2.354]:
				var edge := span-.154 if span > 2. else span
				var foot := Vector3(1.426*s,.49,span*z)
				var bend := Vector3(1.457*s,1.287,span*z)
				var top := Vector3(1.333*s,2.023,edge*z)
				k.beam(foot,bend,.138,.09,JADE,K.ENAMEL)
				k.beam(bend,top,.138,.09,TEAL,K.ENAMEL)
				k.beam(bend+X*s*.063,top+X*s*.063,.035,.061,IVORY,K.ENAMEL)
			# Bow ribs climb towards the brow in two tangential steps.
			var foot := Vector3(s*.704,.49,3.61*z)
			var bend := Vector3(s*.704,1.293,3.663*z)
			var top := Vector3(s*.61,2.014,3.45*z)
			k.beam(foot,bend,.136,.078,JADE,K.ENAMEL,X)
			k.beam(bend,top,.136,.078,TEAL,K.ENAMEL,X)
		k.beam(Vector3(0,.49,3.704*s),Vector3(0,1.30,3.754*s),.147,.105,TEAL,K.ENAMEL,X)
		k.beam(Vector3(0,1.28,3.754*s),Vector3(0,2.019,3.483*s),.147,.105,TEAL,K.ENAMEL,X)
		# Solid destination cassette just above the panoramic centre pane.
		k.box(Vector3(1.354*s,SIGN_Y,0),Vector3(.173,.352,1.91),JADE,K.ENAMEL)
		k.box(Vector3(1.259*s,SIGN_Y,0),Vector3(.029,.274,1.815),GASKET,K.ENAMEL)
		k.box(Vector3(1.448*s,SIGN_Y,0),Vector3(.021,.261,1.806),GASKET,K.ENAMEL)

func _bells() -> void:
	for x: float in K.SIDES:
		for z: float in K.SIDES:
			var at := Vector3(x*POD_X,0,z*POD_Z)
			turn(at,DECK,[
				[.374,-.144,JADE,K.METAL],[.572,-.122,IVORY,K.ENAMEL],
				[.592,-.242,TEAL,K.ENAMEL],[.535,-.411,GASKET,K.METAL],
				[.52,-.461,BRONZE,K.METAL],[.541,-.533,IVORY,K.ENAMEL],
				[.463,-.743,TEAL,K.ENAMEL],[.421,-.784,GASKET,K.METAL],
				[.366,-.782,BRONZE,K.METAL],[.343,-.683,JADE,K.METAL]],3,RIM)
			k.drum(at-Y*.462,.352,.258,LENS,K.GLASS,.423,12)
			k.drum(at-Y*.626,.174,.147,BRONZE,K.METAL,.19,12)

func _motors() -> void:
	# One sprung counter-frame with four inductors, carried independently
	# of the upper shells. Copper conductors stop inside the bell lips.
	for x: float in K.SIDES:
		for z: float in K.SIDES:
			var at := Vector3(x*POD_X,0,z*POD_Z)
			k.hoop(at-Y*.757,Y,.374,.068,.082,MINT,K.LIT,16)
			k.drum(at-Y*.727,.145,.171,MINT,K.LIT,.118,10)
			for j in 9:
				var axis := Basis(Y,TAU*j/9.)
				k.box(at+axis*Vector3(.227,-.662,0),Vector3(.189,.035,.038),
					BRONZE,K.METAL,axis*Basis(Y,.42))
		k.box(Vector3(1.537*x,-.078,0),Vector3(.04,.032,3.72),MINT,K.LIT)

func _trim() -> void:
	for side: float in K.SIDES:
		# Cooling fins inset under the roof ridge and twin luminous keels.
		for j in 9:
			k.box(Vector3(0,2.695,side*(1.25+.095*j)),Vector3(1.01,.022,.048),JADE,K.METAL)
		k.rod(Vector3(.897*side,2.543,-1.7),Vector3(.897*side,2.543,1.7),.058,BRONZE)
		k.rod(Vector3(1.284*side,-.443,-2.18),Vector3(1.284*side,-.443,2.18),.047,BRONZE)
		for z: float in K.SIDES:
			var rib := side*1.466
			k.rod(Vector3(rib,.55,.952*z),Vector3(side*1.524,1.307,.952*z),.022,BRONZE)
			for i in 3:
				var tip := Vector3(1.276*side,-.433,z*(1.4+.215*i))
				k.rod(tip-Z*.026,tip+Z*.026,.069,NICKEL)
			# A split feather on the cream band repeats on the plinth.
			var a := Vector3(1.535*side,.21,1.98*z)
			for j in 3:
				var b := a - Z*z*(.17*j)
				k.beam(b-Y*.084,b+Y*.082-Z*z*.187,.037,.036,TEAL,K.ENAMEL,X)
		k.box(Vector3(side*1.535,.181,0),Vector3(.034,.141,1.88),TIDE,K.ENAMEL)
		k.hoop(Vector3(side*1.561,.196,0),X,.165,.038,.043,BRONZE,K.METAL,16)
		k.hoop(Vector3(side*1.567,.196,0),X,.101,.034,.044,MINT,K.LIT,12)
	# Flush compass medallion on the roof, readable on approach by air.
	k.hoop(Y*2.704,Y,.603,.093,.032,TEAL,K.ENAMEL,24)
	k.hoop(Y*2.716,Y,.431,.028,.038,BRONZE,K.METAL,24)
	for s: float in K.SIDES:
		k.beam(Vector3(s*.212,2.728,-.27),Vector3(-s*.032,2.728,.27),
			.039,.095,TIDE,K.ENAMEL)

func _saloon() -> void:
	# Indirect warm light along both eaves. The middle bay is for standing
	# and the lift, the four outer bays have inward-facing upholstered seats.
	plate(Y*1.986,Vector3(2.46,6.68,.092),1.003,LINEN,K.CLOTH,DECK)
	for s: float in K.SIDES:
		k.box(Vector3(.904*s,1.898,0),Vector3(.185,.075,5.184),WALNUT)
		k.box(Vector3(.904*s,1.855,0),Vector3(.115,.028,5.05),SOFT,K.LIT)
		k.box(Vector3(1.278*s,.537,0),Vector3(.118,.067,4.91),WALNUT)
		k.box(Vector3(1.221*s,.521,0),Vector3(.031,.037,4.89),AMBER,K.LIT)
		for z: float in K.SIDES:
			# Split cushions and low backs leave a view out at seated height.
			var at := Vector3(.959*s,0,1.859*z)
			k.pad(at+Y*.194,Vector3(.548,.345,1.494),.08,TEAL,K.ENAMEL)
			k.pad(at+Y*.327,Vector3(.714,.081,1.602),.115,WALNUT)
			k.box(at-X*s*.284+Y*.139,Vector3(.024,.033,1.287),GLOW,K.LIT)
			for pair: float in K.SIDES:
				var foot := at+Z*pair*.374
				var dye := VELVET if s*z > 0. else TIDE
				plate(foot+Y*.403,Vector3(.63,.714,.163),.148,dye,K.CLOTH,DECK,1)
				var back := foot+Y*.676+X*s*.293
				plate(back,Vector3(.704,.519,.139),.105,dye.lightened(.07),K.CLOTH,
					Basis(Z,-s*.156)*Basis(Y,-s*PI*.5),1)
				k.box(back-X*s*.036+Y*.14,Vector3(.067,.059,.61),LINEN,K.CLOTH)
			# Formed grab poles terminate at the lintel and the seat shoe.
			pipe(PackedVector3Array([
				Vector3(s*.735,.345,z*1.115),Vector3(s*.735,1.584,z*1.115),
				Vector3(s*.792,1.694,z*1.131),Vector3(s*.952,1.726,z*1.187),
				Vector3(s*1.248,1.726,z*1.187)]),.023,BRONZE)
			k.rod(Vector3(s*.735,.79,z*1.115),Vector3(s*.735,1.083,z*1.115),.033,JADE,K.ENAMEL)
			k.rod(Vector3(s*.623,1.777,z*1.55),Vector3(s*.623,1.777,z*2.59),.021,BRONZE)
			for a: float in [1.585,2.523]:
				k.rod(Vector3(s*.623,1.777,z*a),Vector3(s*.623,1.954,z*a),.018,BRONZE)
			for a: float in [1.801,2.286]:
				k.box(Vector3(s*.623,1.714,z*a),Vector3(.029,.142,.048),WALNUT)
				k.hoop(Vector3(s*.623,1.549,z*a),X,.106,.027,.03,IVORY,K.ENAMEL,10)
		# Floor joints continue up to the end windows. The centre seam
		# marks the clear area ahead of the forward and aft glazing.
		for j in 11:
			k.box(Vector3(0,.017,s*(1.164+j*.204)),Vector3(1.24,.007,.011),K.BEAM)
		k.box(Vector3(0,.329,3.411*s),Vector3(1.268,.629,.209),TEAL,K.ENAMEL)
		k.pad(Vector3(0,.656,3.333*s),Vector3(1.332,.067,.406),.115,WALNUT)
		k.box(Vector3(0,.639,3.125*s),Vector3(1.118,.031,.017),LIGHT,K.LIT)
		for i in 6:
			k.rod(Vector3((i-2.5)*.155,.461,3.308*s),Vector3((i-2.5)*.155,.461,3.288*s),
				.044,AMBER if i == 0 else MINT,K.LIT,-1.,8)
	# Skylight with concentric, stepped opal and brass reflectors.
	k.drum(Y*1.924,.518,.048,BRONZE,K.METAL,.54,24)
	k.drum(Y*1.892,.474,.03,SOFT,K.LIT,.433,24)
	k.hoop(Y*1.868,Y,.317,.028,.029,TEAL,K.ENAMEL,20)

func _shutter() -> void:
	# Half-moon cut to the diameter of the well. The second uses a half turn.
	var top := Y*-.159
	var bottom := Y*-.282
	var a := X*1.068
	for i in range(1,17):
		var b := X.rotated(Y,-PI*i/16.)*1.068
		k.face(top,top+b,top+a,top+a,JADE,K.ENAMEL)
		k.face(bottom,bottom+a,bottom+b,bottom+b,TEAL,K.ENAMEL)
		k.face(top+a,top+b,bottom+b,bottom+a,NICKEL,K.METAL)
		a = b
	k.box(Vector3(0,-.225,.026),Vector3(2.116,.143,.052),BRONZE,K.METAL)
	for side: float in K.SIDES:
		k.box(Vector3(0,-.221+side*.066,.118),Vector3(1.498,.025,.032),MINT,K.LIT)
		k.box(Vector3(0,-.221+side*.066,.616),Vector3(.733,.025,.053),AMBER,K.LIT)

func _pallet() -> void:
	turn(Vector3.ZERO,DECK,[
		[.741,-.173,TEAL,K.ENAMEL],[.872,-.157,TEAL,K.ENAMEL],
		[.919,-.107,MINT,K.LIT],[.922,-.07,BRONZE,K.METAL],
		[.899,-.018,JADE,K.TILE],[.855,-.004,WALNUT,K.WOOD]],6)
	k.hoop(Y*-.003,Y,.751,.031,.008,AMBER,K.LIT,28)
	for s: float in K.SIDES:
		k.box(Vector3(.172*s,.002,0),Vector3(.082,.009,.368),IVORY,K.ENAMEL)
		for z: float in K.SIDES:
			k.drum(Vector3(.562*s,-.014,.562*z),.076,.053,TEAL,K.ENAMEL)

func _guard() -> void:
	for s: float in K.SIDES:
		var x := .562*s
		for z: float in K.SIDES:
			k.rod(Vector3(x,0,z*.562),Vector3(x,.868,z*.562),.031,BRONZE)
			k.rod(Vector3(x,.231,z*.562),Vector3(x,.408,z*.562),.049,IVORY,K.ENAMEL)
		k.rod(Vector3(x,.847,-.593),Vector3(x,.847,.593),.043,JADE,K.ENAMEL)
		k.rod(Vector3(x,.842,-.431),Vector3(x,.842,.431),.048,AMBER,K.LIT)
