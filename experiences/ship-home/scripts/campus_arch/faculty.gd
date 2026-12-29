# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## The western gate springs between the two halls. Beyond the gate
## a walk-through lobby supports a pair of cantilevered simulator drums.
const Pods = preload("pods.gd")
const Concourse = preload("studio_hall.gd")

func build() -> void:
	k.place(Vector3(46.82,6,-18),-PI*.5)
	_gate()
	k.seal()
	k.place(Y*6.)
	_reading_deck()
	k.seal()
	k.place(Vector3(47.432,6,-40.62))
	_studios()
	k.seal()
	_cradle()
	k.seal()
	for side: float in K.SIDES:
		_simulator(side)
		k.seal()

# Second accessible overlook. A shorter return on the north edge looks
# south over the water table to the flight studios and west to the city.
func _reading_deck() -> void:
	var h := 2.46
	approach(52.621,-58.21,-70.5,2.62,h,true)
	_landing(40.857,53.931,-74.316,-70.5,h)
	_fence(Vector3(40.91,h,-74.248),Vector3(53.879,h,-74.248))
	_fence(Vector3(40.91,h,-74.248),Vector3(40.91,h,-70.568))
	_fence(Vector3(40.91,h,-70.568),Vector3(51.311,h,-70.568))
	_fence(Vector3(53.879,h,-74.248),Vector3(53.879,h,-70.5))
	for x: float in [41.674,50.551]:
		var foot := Vector3(x,h,-73.589)
		form(foot,DECK,[
			[.441,.437,.32,0.,LAGOON,K.ENAMEL],
			[.283,.353,.257,1.561,IVORY,K.ENAMEL],
			[.226,.422,.191,3.67,IVORY,K.ENAMEL,Vector2(0,-.216)],
			[.493,1.32,.419,5.084,TEAL,K.ENAMEL,Vector2(0,-1.054)]],2)
		k.solid(foot+Y*2.454,Vector3(.663,4.908,.826))
	form(Vector3(46.198,7.161,-72.427),DECK,[
		[4.978,1.761,1.408,0.,WALNUT,K.WOOD],
		[5.351,2.057,1.411,.217,BRONZE,K.METAL],
		[5.419,2.173,1.618,.452,TEAL,K.ENAMEL],
		[5.158,1.931,1.453,.814,IVORY,K.ENAMEL],
		[4.271,1.087,.969,1.076,IVORY,K.ENAMEL]],2)
	k.solid(Vector3(46.198,7.649,-72.427),Vector3(10.214,.966,3.694))
	for x: float in [44.206,47.994]:
		settle(Vector3(x,h,-73.596),3.116,0.,LAGOON)
		k.use(K.CARVING)
		k.box(Vector3(x,7.144,-72.286),Vector3(3.241,.086,.178),SOFT,K.LIT)
		k.use(K.FRAME)

func _gate() -> void:
	# In the western frame +X points south. Three nested, splayed returns
	# instead of a flat sign. The whole middle of the street is open.
	form(Vector3.ZERO,Basis.IDENTITY,[
		[5.483,8.938,1.519,-4.114,LAGOON,K.ENAMEL],
		[6.806,10.33,2.692,-4.091,IVORY,K.ENAMEL],
		[6.987,10.581,2.773,-3.519,IVORY,K.ENAMEL],
		[6.811,10.393,2.625,3.537,TEAL,K.ENAMEL],
		[6.972,10.577,2.626,4.919,TEAL,K.ENAMEL],
		[6.849,10.447,2.521,5.679,BRONZE,K.METAL],
		[6.394,9.962,2.215,5.896,PEARL,K.ENAMEL],
		[5.781,9.273,1.601,5.739,POOL,K.ENAMEL],
		[5.487,8.975,1.567,5.427,GASKET,K.METAL],
		[5.442,8.909,1.539,5.126,MINT,K.LIT],
		[5.442,8.909,1.539,4.902,WALNUT,K.WOOD],
		[5.442,8.909,1.539,-3.893,BRONZE,K.METAL]],5,HATCH)
	k.solid(Vector3(0,9.645,.729),Vector3(12.833,1.483,9.603))
	for side: float in K.SIDES:
		k.solid(Vector3(side*6.146,4.633,.73),Vector3(1.392,9.266,9.604))
		var p := Vector3(side*6.18,3.869,5.833)
		k.use(K.CARVING)
		plate(p,Vector3(.941,5.837,.228),.41,JADE)
		plate(p+Z*.126,Vector3(.261,4.683,.086),.115,AMBER,K.LIT)
		for j in 4:
			k.box(Vector3(side*5.42,3.387,2.84-1.814*j),Vector3(.153,6.763,.289),BRONZE,K.METAL)
		k.use(K.FRAME)
	# A glazed crossing continues the hall over the gate to the south wing.
	form(Y*11.251,ACROSS,[
		[3.292,1.717,.971,-9.248,WING,K.ENAMEL],
		[2.611,1.426,.871,-6.217,TEAL,K.ENAMEL],
		[2.354,1.251,.813,-5.774,LENS,K.GLASS],
		[2.354,1.251,.813,7.713,WING,K.ENAMEL],
		[2.42,1.39,.931,8.683,IVORY,K.ENAMEL,Vector2(.814,0)],
		[2.586,1.727,1.04,13.187,TEAL,K.ENAMEL,Vector2(2.329,0)]])
	# Follow the elbow into the narrower south lot. One straight contact
	# across the bend would extend past the west end of the roof there.
	k.solid(Vector3(-.286,11.251,0),Vector3(17.32,2.511,4.712))
	var heel := Vector3(8.5,11.251,-.7)
	var toe := Vector3(12.344,11.251,-2.086)
	k.solid((heel+toe)*.5,Vector3(heel.distance_to(toe),2.943,4.518),K.span(heel,toe))
	panes(Vector3(.988,11.54,2.364),12.537,1.127,8)
	panes(Vector3(.988,11.54,-2.364),12.537,1.127,8,PI)
	# The wayfinding wedge has a luminous, swept trailing edge.
	k.use(K.CARVING)
	var a := Vector3(-3.796,9.349,5.938)
	var b := Vector3(3.796,9.349,5.938)
	k.beam(a,b,.649,.274,PORT,K.ENAMEL)
	for j in 5:
		var p := Vector3((j-2)*1.076,9.351,6.089)
		k.box(p,Vector3(.692,.204,.093),AMBER if j==2 else MINT,K.LIT,Basis(Z,.31))
	k.use(K.FRAME)

func _studios() -> void:
	for side: float in K.SIDES:
		for end: float in K.SIDES:
			var root := Vector3(side*4.199,0.,end*9.939)
			form(root,DECK,[
				[2.017,5.686,1.73,0.,PORT,K.ENAMEL],
				[2.171,5.791,1.922,.391,TEAL,K.ENAMEL],
				[2.071,5.681,1.906,.888,BRONZE,K.METAL],
				[1.716,5.312,1.504,1.249,SKY,K.GLASS],
				[1.716,5.312,1.504,4.775,GLOW,K.LIT],
				[1.827,5.417,1.582,5.176,WING,K.ENAMEL],
				[2.377,6.086,1.948,7.791,TEAL,K.ENAMEL]],3)
			k.solid(root+Y*3.811,Vector3(3.661,7.622,10.852))
			panes(root+Vector3(side*1.725,3.024,0.),7.438,3.257,5,side*PI*.5,SOFT)
			panes(root+Vector3(-side*1.724,3.024,0.),7.301,3.227,5,-side*PI*.5,MINT)
			for j in [-1.,1.]:
				var a := root+Vector3(side*1.793,.618,3.81*j)
				k.beam(a,a+Y*5.199,.177,.24,IVORY,K.ENAMEL)
			if side>0. and end<0.:
				settle(root-Z*end*6.243,2.788,0.,PORT)
	k.use(K.CARVING)
	for j in range(-3,4):
		plate(Vector3(0,7.298,4.034*j),Vector3(4.547,.607,.224),.288,WALNUT,K.WOOD,DECK)
		k.box(Vector3(0,7.176,4.034*j),Vector3(3.488,.058,.188),SOFT,K.LIT)
	k.use(K.FRAME)
	var hall := Concourse.new()
	hall.k = k
	hall.build()
	var pods := Pods.new()
	pods.k = k
	pods.build()

func _cradle() -> void:
	form(Vector3.ZERO,DECK,[
		[5.437,15.32,3.438,7.379,LINEN,K.TILE],
		[6.274,16.216,4.279,7.782,WING,K.ENAMEL],
		[6.833,16.784,4.924,8.711,TEAL,K.ENAMEL],
		[6.938,16.819,4.995,9.334,BRONZE,K.METAL],
		[6.487,16.519,4.791,9.58,GASKET,K.METAL],
		[6.196,16.139,4.427,9.849,SKY,K.GLASS],
		[6.196,16.139,4.427,12.953,SOFT,K.LIT],
		[6.229,16.218,4.521,13.246,TEAL,K.ENAMEL],
		[6.491,16.483,4.802,13.55,IVORY,K.ENAMEL],
		[6.342,16.211,4.753,14.244,IVORY,K.ENAMEL],
		[5.797,15.446,4.36,14.839,JADE,K.ENAMEL]],4)
	k.solid(Y*11.073,Vector3(12.407,7.351,30.838))
	for side: float in K.SIDES:
		panes(Vector3(side*6.211,11.403,0),23.217,2.884,14,side*PI*.5,SOFT)
		for j in range(-2,3):
			var foot := Vector3(side*6.444,8.347,j*4.844)
			k.rod(foot,foot+Y*5.483,.271,TEAL,K.ENAMEL,.186,6)
	# Central transfer between the two simulator floors.
	plate(Vector3(-2.461,16.184,0),Vector3(6.146,11.696,4.489),2.183,TEAL,K.ENAMEL,DECK)
	k.solid(Vector3(-2.461,16.32,0),Vector3(5.786,4.139,11.392))

func _simulator(side: float) -> void:
	var high := side<0.
	var p := Vector3(0,19.201 if high else 18.012,side*7.641)
	var axes := Basis(Z,.114 if high else -.04)*ACROSS
	var dye := LAGOON if high else PORT
	# Each cockpit is mounted in a cradle, with an iris and an actual
	# recessed convex front. The strip between the pods is open to the sky.
	form(p,axes,[
		[3.739,3.536,-1.,-5.694,TEAL,K.ENAMEL],
		[4.531,4.143,-1.,-4.991,dye,K.ENAMEL],
		[5.354,4.788,-1.,-3.484,WING,K.ENAMEL],
		[5.801,5.193,-1.,-.776,WING,K.ENAMEL],
		[5.878,5.249,-1.,.789,BRONZE,K.METAL],
		[5.572,4.983,-1.,1.041,dye,K.ENAMEL],
		[5.129,4.461,-1.,3.224,dye,K.ENAMEL],
		[4.59,3.941,-1.,4.861,WING,K.ENAMEL],
		[4.174,3.526,-1.,5.271,TEAL,K.ENAMEL],
		[3.724,3.073,-1.,5.266,PORT,K.ENAMEL],
		[3.532,2.919,-1.,4.877,MINT,K.LIT],
		[3.318,2.764,-1.,4.822,LENS,K.GLASS],
		[2.246,1.803,-1.,5.873,SKY,K.GLASS],
		[.814,.641,-1.,6.214,SKY,K.GLASS]],5)
	k.solid(p,Vector3(9.779,8.966,9.476),axes)
	for sign_x: float in K.SIDES:
		var joint := p+axes.x*sign_x*5.513
		k.rod(joint-axes.x*sign_x*.744,joint+axes.x*sign_x*.523,1.156,JADE,K.ENAMEL,.981,12)
		k.rod(joint+axes.x*sign_x*.501,joint+axes.x*sign_x*.618,.648,SUN,K.METAL)
		k.use(K.CARVING)
		var foot := joint-Y*(4.895 if high else 3.608)
		k.beam(foot,joint,1.941,.779,TEAL,K.ENAMEL,axes.x)
		k.rod(foot-Z*.346,joint-Z*.346,.121,BRONZE)
		k.rod(foot+Z*.346,joint+Z*.346,.121,BRONZE)
		k.use(K.FRAME)
	k.use(K.CARVING)
	for j in 12:
		var dir := Vector3(cos(TAU*j/12.),sin(TAU*j/12.),0)
		pipe(PackedVector3Array([p+axes*(dir*Vector3(5.59,5.,0)+Z*.921),
				p+axes*(dir*Vector3(5.157,4.509,0)+Z*3.211),
				p+axes*(dir*Vector3(4.627,3.98,0)+Z*4.891),
				p+axes*(dir*Vector3(4.193,3.547,0)+Z*5.312)]),.076,NICKEL)
	k.use(K.FRAME)
