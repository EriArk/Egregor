# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## Flight teaching hall. A ramp from the south street doubles back along
## the western edge so a pedestrian can look down onto the existing court.
const RAMP_X := 51.664
const RAMP_LOW := 11.6
const RAMP_HIGH := -2.8
const WIDTH := 2.54
const RISE := 3.
const WEST := 45.714
# The return and the rising approach have a common edge.
const RAIL := RAMP_X-WIDTH*.5

func build() -> void:
	k.place(Y*6.)
	_stand()
	k.seal()
	_balcony()
	k.seal()
	for z: float in [-4.161,12.881]:
		_portico(z)
		k.seal()
	_workshop()
	k.seal()
	_rotor()
	k.seal()

func _stand() -> void:
	approach(RAMP_X,RAMP_LOW,RAMP_HIGH,WIDTH,RISE)
	var east := RAMP_X+WIDTH*.5
	_landing(WEST,east,-5.992,RAMP_HIGH,RISE)
	_landing(WEST,RAIL,RAMP_HIGH,12.664,RISE)
	_fence(Vector3(WEST,RISE,-5.966),Vector3(WEST,RISE,12.664))
	_fence(Vector3(WEST,RISE,-5.966),Vector3(east,RISE,-5.966))
	_fence(Vector3(east,RISE,-5.966),Vector3(east,RISE,RAMP_HIGH))
	_fence(Vector3(WEST,RISE,12.664),Vector3(RAIL,RISE,12.664))
	_fence(Vector3(RAIL,RISE,RAMP_HIGH),Vector3(RAIL,RISE,12.664))
	for z: float in [1.383,8.114]:
		settle(Vector3(49.711,RISE,z),3.829,-PI*.5,LAGOON)
		var instrument := Vector3(46.479,RISE,z)
		k.use(K.CARVING)
		k.drum(instrument+Y*.111,.337,.222,BRONZE)
		k.drum(instrument+Y*.681,.17,1.099,JADE,K.ENAMEL,.113)
		var hub := instrument+Y*1.234
		var axes := Basis(Z,.143)*Basis(Y,-1.835)
		turn(hub,axes,[
			[.119,-.481,LENS,K.GLASS],[.228,-.339,IVORY,K.ENAMEL],
			[.151,-.149,TEAL,K.ENAMEL],[.231,.369,BRONZE,K.METAL],
			[.274,.424,SKY,K.GLASS]],2)
		k.solid(instrument+Y*.684,Vector3(.734,1.368,.597))
		k.use(K.FRAME)

func _balcony() -> void:
	var p := Vector3(49.977,0,4.836)
	for z: float in [-4.739,11.546]:
		var foot := Vector3(46.591,RISE,z)
		form(foot,DECK,[
			[.857,.952,.655,0.,TEAL,K.ENAMEL],
			[.787,.886,.679,.652,BRONZE,K.METAL],
			[.529,.689,.437,2.91,IVORY,K.ENAMEL],
			[.926,1.482,.817,5.433,IVORY,K.ENAMEL,Vector2(.302,0.)]],2)
		k.solid(foot+Y*2.647,Vector3(1.438,5.294,1.751))
	form(p,DECK,[
		[4.073,10.628,2.976,7.936,LINEN,K.TILE],
		[4.467,11.337,3.29,8.449,IVORY,K.ENAMEL],
		[4.652,11.671,3.347,9.572,LAGOON,K.ENAMEL],
		[4.598,11.637,3.35,10.119,BRONZE,K.METAL],
		[4.249,11.22,3.222,10.361,LENS,K.GLASS],
		[4.249,11.22,3.222,13.418,GLOW,K.LIT],
		[4.34,11.328,3.267,13.715,WING,K.ENAMEL],
		[4.699,11.502,3.442,14.193,WING,K.ENAMEL],
		[4.151,10.782,3.283,15.294,TEAL,K.ENAMEL],
		[3.428,9.653,2.913,16.632,TEAL,K.ENAMEL,Vector2(0,1.447)],
		[2.41,6.834,2.219,17.499,PEARL,K.ENAMEL,Vector2(0,3.441)]],4)
	k.solid(p+Y*11.319,Vector3(8.522,6.766,20.742))
	k.solid(p+Vector3(0,15.984,-2.121),Vector3(6.777,2.891,16.758))
	panes(p+Vector3(-4.263,11.882,0),15.633,2.84,10,-PI*.5,GLOW)
	for j in 6:
		var spar := p+Vector3(-4.448,8.38,(j-2.5)*2.23)
		var tip := spar+Vector3(8.69,0,0)
		k.beam(spar-Y*.542,tip-Y*.542,.249,.282,WALNUT)
		k.use(K.CARVING)
		k.beam(spar-Y*.688,tip-Y*.688,.066,.143,SOFT,K.LIT)
		k.use(K.FRAME)

func _portico(z: float) -> void:
	var south := z>0.
	var dye := LAGOON if south else PORT
	var p := Vector3(67.746,10.737,z)
	form(p,ACROSS,[
		[2.734,2.919,1.457,-18.949,WING,K.ENAMEL],
		[2.633,2.893,1.387,-14.919,dye,K.ENAMEL],
		[2.147,2.134,1.251,-12.105,IVORY,K.ENAMEL],
		[2.075,2.077,1.207,-11.621,SKY,K.GLASS],
		[2.075,2.077,1.207,11.773,IVORY,K.ENAMEL],
		[2.157,2.242,1.255,12.382,dye,K.ENAMEL],
		[2.793,2.894,1.557,17.992,TEAL,K.ENAMEL]],3)
	k.solid(p,Vector3(36.963,4.331,4.229))
	for side: float in K.SIDES:
		panes(p+Z*side*2.081,23.144,1.649,14,0. if side>0. else PI,SOFT)
	for x: float in [54.244,65.019]:
		var foot := Vector3(x,0,z)
		form(foot,DECK,[
			[1.038,1.877,.988,0.,PORT,K.ENAMEL],
			[1.139,1.972,1.034,.497,BRONZE,K.METAL],
			[.981,1.729,.884,1.226,dye,K.ENAMEL],
			[.684,1.318,.627,5.487,WING,K.ENAMEL],
			[1.127,1.891,1.043,7.548,TEAL,K.ENAMEL],
			[1.729,2.163,1.368,8.995,TEAL,K.ENAMEL]],2)
		k.solid(foot+Y*4.237,Vector3(1.897,8.474,3.079))
		k.use(K.CARVING)
		for edge: float in K.SIDES:
			var sign_at := foot+Vector3(0,3.323,edge*1.567)
			k.rod(sign_at-Y*1.979,sign_at+Y*1.979,.097,MINT if x<59. else AMBER,K.LIT)
			k.drum(sign_at-Y*1.927,.16,.283,BRONZE)
		k.use(K.FRAME)
	# A continuous glazed head over the teaching entrance, open to 7.47 m.
	form(Vector3(59.617,8.115,z),DECK,[
		[5.066,2.044,1.092,-.609,WALNUT,K.WOOD],
		[6.331,2.467,1.362,-.368,dye,K.ENAMEL],
		[6.633,2.571,1.489,.304,IVORY,K.ENAMEL],
		[6.112,2.289,1.328,.779,IVORY,K.ENAMEL]],2)
	k.solid(Vector3(59.616,8.232,z),Vector3(11.997,1.454,4.298))
	k.box(Vector3(59.514,7.498,z),Vector3(7.413,.049,1.24),SOFT,K.LIT)
	k.use(K.CARVING)
	for j in range(-2,3):
		var pylon := Vector3(72.932+j*2.652,9.891,z)
		var front := pylon+Z*2.131
		var back := pylon-Z*2.131
		pipe(PackedVector3Array([front+Y*1.12,front,front+Vector3(0,-.901,-.334),
				front+Vector3(0,-1.347,-1.288),back+Vector3(0,-1.347,1.288),
				back+Vector3(0,-.901,.334),back,back+Y*1.12]),.136,BRONZE)
	k.use(K.FRAME)

func _workshop() -> void:
	var p := Vector3(85.371,0,4.873)
	for end: float in K.SIDES:
		var a := p+Z*end*8.074
		form(a,DECK,[
			[4.678,2.718,1.643,0.,PORT,K.ENAMEL],
			[4.511,2.687,1.697,.863,BRONZE,K.METAL],
			[4.084,2.373,1.48,1.261,IVORY,K.ENAMEL],
			[3.394,1.944,1.453,5.778,IVORY,K.ENAMEL],
			[4.758,3.028,1.872,8.447,TEAL,K.ENAMEL]],2)
		k.solid(a+Y*4.213,Vector3(7.458,8.426,4.853))
		settle(a-end*Z*3.189,4.928,PI if end>0. else 0.,LAGOON)
	k.seal()
	# A long constant-height laboratory above the drive and a second,
	# swept-back shell that leaves the southern roof terrace uncovered.
	form(p,DECK,[
		[4.742,10.327,3.216,7.616,LINEN,K.TILE],
		[5.717,11.464,3.547,8.646,TEAL,K.ENAMEL],
		[6.124,11.684,3.918,9.334,BRONZE,K.METAL],
		[6.103,11.66,3.856,9.792,WING,K.ENAMEL],
		[5.732,11.339,3.619,10.235,LENS,K.GLASS],
		[5.732,11.339,3.619,13.544,SOFT,K.LIT],
		[5.819,11.454,3.863,13.873,WING,K.ENAMEL],
		[6.161,11.722,3.978,14.316,WING,K.ENAMEL],
		[6.201,11.754,4.026,15.021,TEAL,K.ENAMEL],
		[5.903,11.469,3.982,15.412,JADE,K.ENAMEL]],4)
	k.solid(p+Y*11.578,Vector3(11.149,7.669,21.829))
	for side: float in K.SIDES:
		panes(p+Vector3(side*5.746,11.911,0),15.172,3.011,10,side*PI*.5)
	var shift := Vector2(.831,4.153)
	form(p,DECK,[
		[4.978,8.036,3.831,15.283,LAGOON,K.ENAMEL,shift*.514],
		[5.132,8.127,3.991,16.112,IVORY,K.ENAMEL,shift*.582],
		[4.849,7.723,3.911,16.593,SKY,K.GLASS,shift*.623],
		[4.121,6.931,3.821,20.106,GLOW,K.LIT,shift],
		[4.042,6.796,3.831,20.547,TEAL,K.ENAMEL,shift],
		[4.499,7.037,3.957,21.036,TEAL,K.ENAMEL,shift],
		[4.184,6.648,3.733,21.728,WING,K.ENAMEL,shift],
		[3.748,5.437,-1.,22.814,WING,K.ENAMEL,shift],
		[2.371,4.283,-1.,23.374,PORT,K.ENAMEL,shift]],4)
	k.solid(p+Vector3(.622,19.392,-3.41),Vector3(8.269,7.915,13.73))
	for side: float in K.SIDES:
		beacon(p+Vector3(.913,23.348,-4.173+side*3.09),MINT if side>0. else AMBER)
		var planter := p+Vector3(side*2.533,15.637,7.623)
		plate(planter,Vector3(3.971,1.329,.561),.454,BRONZE,K.METAL,DECK)
		for i in 3:
			leaves(planter+Vector3((i-1)*1.107,.269,0),1.93,i*1.267)

func _rotor() -> void:
	# Full-scale compressor in section. Its shaft is horizontal over a
	# display plinth, leaving an independent aisle on each side.
	var p := Vector3(85.321,0,4.836)
	plate(p+Y*.353,Vector3(5.913,6.546,.763),1.753,TEAL,K.ENAMEL,DECK)
	k.solid(p+Y*.378,Vector3(5.673,.756,6.073))
	var axle := p+Y*3.193
	turn(axle,ACROSS,[
		[1.842,-1.217,TEAL,K.ENAMEL],[2.346,-1.229,IVORY,K.ENAMEL],
		[2.602,-.879,IVORY,K.ENAMEL],[2.643,.783,BRONZE,K.METAL],
		[2.367,1.191,TEAL,K.ENAMEL],[1.971,1.159,MINT,K.LIT],
		[1.843,.967,GASKET,K.METAL]],5,RIM)
	k.rod(axle-X*1.91,axle+X*1.983,.526,BRONZE,K.METAL,.389,12)
	k.solid(axle,Vector3(2.731,4.975,4.881))
	for side: float in K.SIDES:
		var tip := axle+X*side*1.746
		k.rod(tip-Y*2.562,tip,.277,PORT,K.ENAMEL)
		k.rod(tip,tip+X*side*.431,.712,LAGOON,K.ENAMEL,.444,12)
	k.use(K.CARVING)
	for j in 11:
		var fan := Basis(X,j*TAU/11.)
		var a := axle+fan.z*.401
		var b := axle+fan.z*1.839+fan.y*.481
		k.beam(a,b,.541,.153,BRONZE if j%4==0 else NICKEL,K.METAL,(X+fan.y*.667).normalized())
	k.use(K.FRAME)
