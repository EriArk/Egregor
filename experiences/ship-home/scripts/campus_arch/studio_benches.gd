# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## Sectioned training rigs behind the actual simulators. All benches start
## outside the carriageway and clear the boarding marks at both chairs.

func install(side: float, emergency: bool, glow: Color, dye: Color) -> void:
	var saved := k.frame
	k.frame = saved*Transform3D(Basis(Y,PI-.56 if side>0. else .56),Vector3(-3.633,0.,side*4.021))
	_stand(glow,dye)
	if emergency:
		_distribution()
	else:
		_flight_path()
	k.frame = saved*Transform3D(Basis(Y,PI if side>0. else 0.),Vector3(4.199,0.,side*3.828))
	if not emergency:
		_course_table()
	else:
		_ready_rack()
	k.frame = saved
	k.use(K.FRAME)

func _stand(glow: Color, dye: Color) -> void:
	k.use(K.CARVING)
	k.box(Y*.395,Vector3(1.486,.779,.684),PORT,K.ENAMEL)
	k.box(Y*.14,Vector3(1.559,.112,.729),BRONZE,K.METAL)
	k.box(Y*.752,Vector3(1.655,.12,.747),WALNUT,K.WOOD)
	plate(Vector3(0,1.61,-.229),Vector3(1.55,1.966,.214),.19,dye,K.ENAMEL)
	inset(Vector3(0,1.601,-.117),X*.713,Y*.839,PORT,K.ENAMEL)
	inset(Vector3(0,.524,.348),X*.587,Y*.109,TEAL,K.ENAMEL)
	inset(Vector3(0,.529,.353),X*.437,Y*.019,glow,K.LIT)
	k.box(Vector3(0,2.339,.032),Vector3(1.456,.138,.459),IVORY,K.ENAMEL)
	inset(Vector3(0,2.266,.027),X*.55,Z*.127,SOFT,K.LIT)
	k.solid(Y*1.262,Vector3(1.496,2.524,.687))

# Three isolators, a divided feed, protected lines and the three matching
# load bars on the meter. Keep the two bus colours distinct from the casing.
func _distribution() -> void:
	for i in 3:
		var foot := Vector3((i-1)*.435,.822,.098)
		var colour := GLOW if i==1 else MINT
		k.rod(foot,foot+Y*.826,.15,LENS,K.GLASS,-1.,8)
		for height: float in [.056,.769]:
			var cap := foot+Y*height
			k.rod(cap-Y*.064,cap+Y*.064,.181,NICKEL,K.METAL,-1.,8)
		k.use(K.INSIDE)
		var view := foot+Z*.155
		var level: float = [.389,.186,.507][i]
		inset(view+Y*.412,X*.074,Y*.269,GASKET,K.METAL)
		inset(view+Z*.005+Y*(.15+level*.5),X*.056,Y*(level*.5),colour,K.LIT)
		var top := foot+Y*.822
		k.rod(top,top+Y*.205,.052,BRONZE,K.METAL,-1.,6)
		inset(foot+Y*1.229-Z*.208,X*.148,Y*.111,JADE,K.ENAMEL)
		for j in 3:
			inset(foot+Vector3((j-1)*.079,1.228,-.201),X*.024,Y*.054,
					colour if j<[2,1,3][i] else SKY,K.LIT)
		k.use(K.CARVING)
	k.rod(Vector3(-.612,1.847,.089),Vector3(.612,1.847,.089),.074,FEED,K.ENAMEL,-1.,8)

# Course gates shrink along a banked curve over a grid on an enamel back.
func _flight_path() -> void:
	k.use(K.INSIDE)
	for i in 7:
		inset(Vector3((i-3)*.194,1.518,-.11),X*.005,Y*.656,SKY,K.GLASS)
		inset(Vector3(0.,1.52+(i-3)*.194,-.109),X*.645,Y*.005,SKY,K.GLASS)
	var last := Vector3(-.631,.927,.132)
	for i in 3:
		var centre := Vector3((i-1)*.427,1.176+i*.328,.134-i*.051)
		k.rod(last,centre,.022,SOFT,K.LIT,-1.,5)
		k.rod(centre-Z*.026,centre+Z*.026,.047,IVORY,K.ENAMEL,-1.,6)
		var radius := .245-i*.042
		k.hoop(centre,Vector3(.47,.12,1.),radius,.033,.063,MINT if i<2 else AMBER,K.LIT,12)
		k.beam(centre-Y*radius-Z*.113,centre-Y*radius+Z*.028,.05,.048,BRONZE,K.METAL,Y)
		last = centre
	k.use(K.CARVING)

# A projecting course table makes the flight side recognisable from the
# street. A small banked courier shows the approach to the training ring.
func _course_table() -> void:
	k.use(K.CARVING)
	form(Vector3.ZERO,DECK,[
		[.981,.296,.177,.002,PORT,K.ENAMEL],
		[.852,.252,.148,.581,JADE,K.ENAMEL],
		[1.272,.501,.204,.79,WALNUT,K.WOOD],
		[1.281,.521,.181,.864,BRONZE,K.METAL],
		[1.208,.466,.164,.919,TEAL,K.ENAMEL]],2)
	k.solid(Y*.456,Vector3(2.272,.912,.742))
	inset(Y*.922,X*1.124,-Z*.376,LENS,K.GLASS)
	var base := Y*.311
	k.box(base+Z*.251,Vector3(1.264,.236,.085),JADE,K.ENAMEL)
	k.box(base+Z*.307,Vector3(.951,.044,.033),MINT,K.LIT)
	for hand: float in K.SIDES:
		k.beam(base+X*(hand*.711)+Z*.208-Y*.297,base+X*(hand*.868)+Z*.358+Y*.444,.081,.085,BRONZE,K.METAL)
	k.use(K.INSIDE)
	for i in 7:
		inset(Y*.927+X*.299*(i-3),X*.005,-Z*.367,SKY,K.GLASS)
	for i in 3:
		inset(Y*.928+Z*.196*(i-1),X*1.112,-Z*.004,SKY,K.GLASS)
	k.rod(Vector3(.614,.931,0),Vector3(.614,1.136,0),.037,BRONZE,K.METAL,-1.,6)
	k.hoop(Vector3(.614,1.449,0),Vector3(.69,0,-.61),.349,.054,.1,MINT,K.LIT,16)
	var p := Vector3(-.462,1.331,0.)
	for i in 4:
		var flight := Vector3(-.08+i*.147,1.383+i*.018,0.)
		inset(flight,X*.039,Y*.012,GLOW,K.LIT)
		inset(flight-X*.039,-X*.011,Y*.013,GLOW,K.LIT)
	k.rod(p-Y*.402,p,.03,BRONZE,K.METAL,-1.,5)
	var normal := Vector3(.07,1.,.36).normalized()
	k.rod(p-normal*.072,p+normal*.04,.326,IVORY,K.ENAMEL,.371,12)
	k.rod(p+normal*.036,p+normal*.072,.362,TEAL,K.ENAMEL,.263,12)
	k.rod(p+normal*.069,p+normal*.157,.176,SKY,K.GLASS,.113,10)
	for side: float in K.SIDES:
		var tail := p+Vector3(-.21,-side*.043,side*.159)
		k.rod(tail-X*.246,tail+X*.12,.068,BRONZE,K.METAL,-1.,6)
		k.rod(tail-X*.26,tail-X*.243,.055,MINT,K.LIT,-1.,6)
	k.solid(Vector3(.012,1.336,0),Vector3(1.897,.862,.52))

# The one waiting bench is against the emergency wall. Open cubbies hold
# the spare breathing bottles alongside a roll of high-visibility webbing.
func _ready_rack() -> void:
	k.use(K.CARVING)
	var shelf := Vector3(0,1.641,-.277)
	k.box(shelf,Vector3(2.436,.931,.317),WALNUT,K.WOOD)
	inset(shelf+Z*.163,X*1.128,Y*.404,JADE,K.ENAMEL)
	for hand: float in K.SIDES:
		k.box(shelf+Vector3(hand*1.066,0.,-.384),Vector3(.083,.84,.471),BRONZE,K.METAL)
	for i in 4:
		k.box(shelf+Vector3((i-1.5)*.766,0.,.267),Vector3(.074,.942,.284),TEAL,K.ENAMEL)
	k.box(shelf+Vector3(0,-.451,.214),Vector3(2.456,.087,.459),BRONZE,K.METAL)
	k.use(K.INSIDE)
	for i in 4:
		var p := shelf+Vector3(-.916+i*.312 if i<2 else .61+(i-2)*.312,-.396,.299)
		k.rod(p,p+Y*.556,.114,IVORY if i<2 else FEED,K.ENAMEL,-1.,6)
		k.rod(p+Y*.546,p+Y*.653,.115,BRONZE,K.METAL,.055,6)
		k.rod(p+Y*.637,p+Y*.709,.041,PORT,K.METAL,-1.,6)
	var reel := shelf+Y*-.156+Z*.201
	k.rod(reel,reel+Z*.196,.243,FEED,K.CLOTH,-1.,10)
	k.rod(reel+Z*.193,reel+Z*.215,.142,AMBER,K.ENAMEL,-1.,10)
	k.rod(reel+Z*.213,reel+Z*.223,.091,PORT,K.METAL,-1.,8)
	k.solid(shelf+Z*.127,Vector3(2.416,.932,.566))
