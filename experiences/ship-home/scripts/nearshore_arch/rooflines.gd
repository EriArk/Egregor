# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## The rounded square at the cabin ceiling is the only common section.
## The next deck follows the load, footprint and axis of the plant above.
## DECK's plane is (X,-Z). Positive second offsets move towards the back.
const SOLE := 4.204

func build(kit: K) -> void:
	k = kit
	k.use(K.FRAME)
	k.place()
	match k.kind:
		"reception": _landing()
		"clinic": _scanner()
		"dorm": _sleepers()
		"cafe": _terrace()
		"archive": _slip()
		"academy": _wing()
		"lab": _observatory()
		"magic": _cistern()
		"smith": _anvil()
		"council": _bridge()
	k.seal()

# Box contacts for the flight boots. The end strips retreat with the roll
# of the edge. No broad box above the highest point of the selected course.
func _deck(lo: float, hi: float, x: float, z: float, cut: float,
		dx := 0., dz := 0.) -> void:
	var p := Vector3(dx,(lo+hi)*.5,dz)
	var h := hi-lo
	k.solid(p,Vector3(x*2.,h,(z-cut)*2.))
	for side: float in K.SIDES:
		k.solid(p+Z*side*(z-cut*.5),Vector3((x-cut)*2.,h,cut))

# A forward-reaching recovery blister. Both canopies lie below the belt.
func _landing() -> void:
	var bias := Vector2(.55,-.49)
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,LINEN,K.TILE],
		[4.69,4.68,1.22,4.236,BRONZE,K.METAL],
		[4.93,4.91,1.62,4.347,k.paint,K.ENAMEL],
		[5.03,4.998,1.88,4.493,k.paint,K.ENAMEL,Vector2(.085,-.07)],
		[4.95,4.94,2.01,4.604,GASKET,K.ENAMEL,Vector2(.11,-.09)],
		[4.89,4.88,2.04,4.651,IVORY,K.ENAMEL,Vector2(.12,-.11)],
		[4.68,4.612,2.18,4.794,IVORY,K.ENAMEL,Vector2(.186,-.156)],
		[3.948,3.832,2.53,5.092,IVORY,K.ENAMEL,Vector2(.367,-.293)],
		[3.12,2.83,-1.,5.26,TEAL,K.ENAMEL,bias],
		[2.86,2.532,-1.,5.309,TEAL,K.ENAMEL,bias]],5)
	_deck(SOLE,4.674,4.957,4.893,.836,.066,.076)
	_deck(4.674,5.209,4.024,3.851,1.119,.31,.27)

# An insulated circular load path from the annular magnets to the liner.
func _scanner() -> void:
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,LINEN,K.TILE],
		[4.49,4.49,.88,4.239,k.paint,K.ENAMEL],
		[4.55,4.53,1.07,4.371,PEARL,K.ENAMEL],
		[4.512,4.454,1.41,4.506,PEARL,K.ENAMEL],
		[4.19,4.12,2.41,4.827,IVORY,K.ENAMEL],
		[3.98,3.866,3.49,4.961,GASKET,K.METAL],
		[3.88,3.75,-1.,5.021,k.paint,K.ENAMEL],
		[3.742,3.584,-1.,5.37,k.paint,K.ENAMEL],
		[3.682,3.504,-1.,5.419,NICKEL,K.METAL],
		[3.577,3.409,-1.,5.44,PEARL,K.ENAMEL]],6)
	_deck(SOLE,4.73,4.417,4.365,.719)
	_deck(4.73,5.394,3.795,3.552,1.194)
	# Short calibration marks, with deliberate gaps round the yoke.
	for i in 20:
		var a := TAU*i/20.
		var bearing := Basis(Y,a)
		var p := Vector3(3.812*sin(a),5.193,3.675*cos(a))
		k.box(p,Vector3(.645 if i%5 else .313,.117,.09),
				k.light if i%5 else k.accent,K.LIT,bearing*Basis(X,-.397))

func _sleepers() -> void:
	# Common pressure deck. A real valley separates the staggered cabins.
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,WALNUT,K.WOOD],
		[4.719,4.63,.958,4.247,JADE,K.ENAMEL],
		[4.842,4.74,1.02,4.339,k.paint,K.ENAMEL],
		[4.833,4.73,1.09,4.486,k.accent,K.ENAMEL],
		[4.763,4.66,1.125,4.557,IVORY,K.ENAMEL],
		[4.587,4.524,1.198,4.646,WALNUT,K.WOOD]])
	_deck(SOLE,4.646,4.762,4.626,.477)

# Wide terrace sunshield curves up into a shorter rear heat plenum.
func _terrace() -> void:
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,WALNUT,K.WOOD],
		[4.848,4.834,1.37,4.227,WALNUT,K.WOOD,Vector2(.201,-.198)],
		[4.972,4.959,1.58,4.265,BRONZE,K.METAL,Vector2(.238,-.24)],
		[5.004,4.986,1.67,4.387,k.paint,K.ENAMEL,Vector2(.245,-.241)],
		[4.965,4.951,1.72,4.47,k.paint,K.ENAMEL,Vector2(.226,-.206)],
		[4.709,4.618,1.81,4.584,IVORY,K.ENAMEL,Vector2(.136,-.031)],
		[4.421,4.016,2.125,4.717,IVORY,K.ENAMEL,Vector2(.029,.378)],
		[3.957,3.139,2.25,4.92,k.paint,K.ENAMEL,Vector2(-.224,1.061)],
		[3.655,2.271,1.751,5.119,k.paint,K.ENAMEL,Vector2(-.397,1.742)],
		[3.173,1.689,1.337,5.201,JADE,K.ENAMEL,Vector2(-.48,2.192)]],4)
	_deck(SOLE,4.522,4.959,4.951,.732,.228,.229)
	_deck(4.522,4.809,4.17,3.962,.875,0.,-.504)
	_deck(4.809,5.18,3.53,2.18,.72,-.44,-1.738)

func _slip() -> void:
	# Two pieces of the old timber ways remain under the archive drum.
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,LINEN,K.TILE],
		[4.482,4.541,.87,4.241,BRONZE,K.METAL],
		[4.503,4.594,.913,4.344,k.paint,K.ENAMEL],
		[4.317,4.396,.949,4.52,k.paint,K.ENAMEL],
		[4.056,3.911,.926,4.642,IVORY,K.ENAMEL],
		[3.95,3.821,.94,4.672,JADE,K.METAL]])
	_deck(SOLE,4.624,4.31,4.372,.431)
	for side: float in K.SIDES:
		var rail := Vector3(side*2.63,4.765,0)
		plate(rail,Vector3(.63,8.298,.35),.163,WALNUT,K.WOOD,DECK)
		k.solid(rail,Vector3(.63,.35,8.298))
		for end: float in K.SIDES:
			var shoe := rail+Z*end*3.733
			k.box(shoe,Vector3(.717,.392,.242),BRONZE,K.METAL)
			k.rod(shoe+Y*.177,shoe+Y*.228,.089,K.GOLD)

# The flight school's twin pressure towers carry a narrow central spar.
# The plate sweeps back, exposing two copper paths at the front of the wing.
func _wing() -> void:
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,LINEN,K.TILE],
		[4.641,4.59,.927,4.227,NICKEL,K.METAL],
		[5.02,4.724,1.62,4.361,k.paint,K.ENAMEL],
		[5.176,4.72,1.921,4.472,k.paint,K.ENAMEL],
		[5.117,4.513,1.862,4.58,PEARL,K.ENAMEL,Vector2(0,.135)],
		[4.811,3.753,1.578,4.791,PEARL,K.ENAMEL,Vector2(0,.562)],
		[4.623,2.951,1.395,4.93,TEAL,K.ENAMEL,Vector2(0,.866)],
		[4.507,2.719,1.384,4.992,JADE,K.ENAMEL,Vector2(0,.963)]],4)
	_deck(SOLE,4.561,5.076,4.638,.781)
	_deck(4.561,4.966,4.656,3.299,.624,0.,-.667)
	for side: float in K.SIDES:
		pipe(PackedVector3Array([Vector3(side*1.69,4.415,4.6),Vector3(side*1.807,4.6,4.235),
				Vector3(side*2.35,4.836,3.131),Vector3(side*2.548,4.953,2.127),
				Vector3(side*2.583,4.963,1.214)]),.087,K.GOLD)

func _observatory() -> void:
	# A sloping shoulder and dark equatorial strip feed the optical mount.
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,IVORY,K.TILE],
		[4.703,4.641,1.19,4.29,k.paint,K.ENAMEL],
		[4.723,4.647,1.44,4.476,k.paint,K.ENAMEL],
		[4.51,4.389,1.876,4.64,PEARL,K.ENAMEL,Vector2(.089,.133)],
		[4.111,3.961,2.182,4.948,PEARL,K.ENAMEL,Vector2(.294,.323)],
		[3.653,3.426,2.787,5.261,GASKET,K.METAL,Vector2(.549,.597)],
		[3.581,3.369,2.851,5.324,LENS,K.GLASS,Vector2(.597,.631)],
		[3.026,2.848,-1.,5.871,k.paint,K.ENAMEL,Vector2(.902,.881)],
		[2.746,2.695,-1.,6.002,NICKEL,K.METAL,Vector2(.961,.922)]],5)
	_deck(SOLE,4.822,4.503,4.365,.716,.076,-.125)
	_deck(4.822,5.281,3.88,3.594,1.093,.432,-.534)
	_deck(5.281,5.977,3.013,2.824,1.022,.89,-.85)

func _cistern() -> void:
	# A single rolled return under the throat. No disk behind the collector.
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,JADE,K.ENAMEL],
		[4.62,4.62,1.1,4.259,k.paint,K.ENAMEL],
		[4.787,4.787,1.476,4.468,k.paint,K.ENAMEL],
		[4.802,4.802,1.607,4.654,BRONZE,K.METAL],
		[4.704,4.704,1.772,4.731,IVORY,K.ENAMEL],
		[4.516,4.516,1.948,4.743,IVORY,K.ENAMEL],
		[3.912,3.912,3.019,4.635,TEAL,K.ENAMEL],
		[3.673,3.673,-1.,4.597,JADE,K.METAL],
		[3.562,3.562,-1.,4.609,k.paint,K.ENAMEL],
		[2.473,2.473,-1.,5.237,k.paint,K.ENAMEL],
		[2.159,2.159,-1.,5.43,BRONZE,K.METAL],
		[1.768,1.768,-1.,5.437,k.accent,K.ENAMEL],
		[1.687,1.687,-1.,5.357,JADE,K.ENAMEL],
		[1.729,1.729,-1.,5.162,IVORY,K.ENAMEL],
		[2.436,2.436,-1.,4.926,IVORY,K.ENAMEL],
		[3.408,3.408,-1.,4.292,k.plaster,K.TILE]],6,RIM)
	for i in 4:
		var axes := Basis(Y,PI*i*.5)
		k.solid(axes*Vector3(0,4.426,4.036),Vector3(7.96,.434,1.356),axes)
	# Short sloped boxes keep the oculus open to the same boots as the cabin.
	for i in 12:
		var axes := Basis(Y,TAU*i/12.)
		k.solid(axes*Vector3(0,4.901,2.634),Vector3(1.612,.336,2.079),
				axes*Basis(X,.487))

func _anvil() -> void:
	# The saddle is stepped down on the intake side of the forge.
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,IVORY,K.TILE],
		[4.578,4.605,.855,4.223,k.accent,K.ENAMEL],
		[4.718,4.703,.877,4.312,k.paint,K.ENAMEL],
		[4.766,4.706,.914,4.562,k.paint,K.ENAMEL],
		[4.639,4.592,.986,4.692,BRONZE,K.METAL],
		[4.527,4.475,1.115,4.72,IVORY,K.ENAMEL],
		[4.331,3.936,1.294,4.901,IVORY,K.ENAMEL,Vector2(.052,.359)],
		[4.199,3.431,1.153,5.013,JADE,K.METAL,Vector2(.143,.709)]])
	_deck(SOLE,4.683,4.696,4.657,.399)
	_deck(4.683,4.994,4.271,3.805,.561,.082,-.484)

# Wayfarer's flared equator, recessed dark band and a smaller forward
# elliptical canopy. Leave the whole observation lip clear of antennae.
func _bridge() -> void:
	form(Vector3.ZERO,DECK,[
		[4.36,4.36,.61,SOLE,LINEN,K.TILE],
		[4.548,4.519,1.263,4.274,k.paint,K.ENAMEL],
		[4.774,4.651,2.329,4.496,k.paint,K.ENAMEL],
		[4.998,4.827,3.682,4.676,IVORY,K.ENAMEL],
		[5.206,4.951,-1.,4.791,IVORY,K.ENAMEL,Vector2(0,-.135)],
		[5.241,4.96,-1.,4.876,GASKET,K.METAL,Vector2(0,-.139)],
		[5.232,4.956,-1.,4.963,k.accent,K.ENAMEL,Vector2(0,-.139)],
		[5.156,4.916,-1.,5.036,PEARL,K.ENAMEL,Vector2(0,-.14)],
		[4.673,4.413,-1.,5.186,PEARL,K.ENAMEL,Vector2(0,-.236)],
		[3.926,3.593,-1.,5.289,PEARL,K.ENAMEL,Vector2(0,-.448)],
		[3.676,3.286,-1.,5.31,TEAL,K.ENAMEL,Vector2(0,-.496)]],7)
	_deck(SOLE,4.608,4.62,4.551,.85)
	_deck(4.608,5.113,5.171,4.814,1.462,0.,.111)
	_deck(5.113,5.292,4.239,3.87,1.192,0.,.329)
