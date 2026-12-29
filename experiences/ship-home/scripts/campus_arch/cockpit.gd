# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## Compact version of the Wayfarer helm. Keep the stick to pilot right,
## even where the student boards from the other side of the chair.
const HIDE := Color("a65e35")
const SADDLE := Color("713622")

func fit(side: float, emergency: bool, glow: Color) -> void:
	k.use(K.CARVING)
	_insignia(side,emergency)
	_chair()
	for hand: float in K.SIDES:
		_arm(hand,emergency,glow)
	if emergency:
		# A tall system annunciator and a lower, raked load monitor.
		_display(Vector3(-side*.262,1.071,-.503),Vector2(.367,.541),
				Basis(Y,side*.46)*Basis(X,-.159),_breaker)
		_display(Vector3(side*.194,.977,-.51),Vector2(.477,.341),
				Basis(Y,side*.094)*Basis(X,-.39),_loads)
	else:
		_display(Vector3(0,1.038,-.526),Vector2(.926,.442),
				Basis(Y,side*.217)*Basis(X,-.218),_course)

# Readable from the crossing before the small instruments come into view.
func _insignia(side: float, emergency: bool) -> void:
	var axes := Basis(Y,side*PI*.5)
	var p := Vector3(side*.61,.537,-.795)
	turn(p,axes,[[.236,-.088,BRONZE,K.METAL],[.231,.04,BRONZE,K.METAL],
			[.201,.061,JADE,K.ENAMEL]],2)
	var pose := k.frame
	k.frame = pose*Transform3D(axes,p+axes.z*.065)
	emblem(emergency)
	k.frame = pose

# The floor, the gantry and the actual chair share a direction and a symbol.
func emblem(emergency: bool) -> void:
	if emergency:
		_breaker()
	else:
		var tip := Y*.171
		var wing := Vector3(.143,-.119,0)
		var keel := -Y*.052
		k.face(tip,Vector3(-wing.x,wing.y,0),keel,keel,MINT,K.LIT)
		k.face(tip,keel,wing,wing,SOFT,K.LIT)

func _chair() -> void:
	form(Z*.334,DECK,[
		[.221,.217,.107,.159,JADE,K.ENAMEL],
		[.177,.186,.124,.385,BRONZE,K.METAL],
		[.349,.319,.137,.431,TEAL,K.ENAMEL],
		[.347,.323,.113,.508,TEAL,K.ENAMEL]],2)
	plate(Vector3(0,.534,.319),Vector3(.61,.553,.131),.112,HIDE,K.CLOTH,DECK)
	var back := Vector3(0,.857,.558)
	var tilt := Basis(X,.166)*Basis(Y,PI)
	form(back,tilt,[
		[.299,.324,.108,-.111,JADE,K.ENAMEL],
		[.343,.349,.139,-.064,TEAL,K.ENAMEL],
		[.324,.338,.127,.043,SADDLE,K.CLOTH],
		[.259,.29,.091,.107,HIDE,K.CLOTH]],2)
	for hand: float in K.SIDES:
		k.box(Vector3(hand*.133,1.22,.626),Vector3(.038,.23,.041),NICKEL,K.METAL)
	plate(Vector3(0,1.341,.605),Vector3(.503,.224,.196),.099,SADDLE,K.CLOTH,tilt)
	k.use(K.INSIDE)
	for hand: float in K.SIDES:
		var low := back+tilt*Vector3(hand*.089,-.21,.116)
		var high := back+tilt*Vector3(hand*.185,.264,.116)
		k.beam(low,high,.046,.017,GASKET,K.CLOTH,tilt.z)
		k.box(low+tilt.z*.015,Vector3(.067,.068,.018),BRONZE,K.METAL,tilt)
		k.box(Vector3(hand*.137,.213,-.244),Vector3(.166,.052,.27),NICKEL,K.METAL,Basis(X,.29))
	k.use(K.CARVING)

func _arm(hand: float, emergency: bool, glow: Color) -> void:
	var p := X*hand*.389
	k.beam(p+Vector3(0,.155,.369),p+Vector3(0,.706,.192),.103,.108,TEAL,K.ENAMEL)
	k.box(p+Vector3(0,.719,.146),Vector3(.174,.115,.668),JADE,K.ENAMEL)
	k.box(p+Vector3(0,.791,.307),Vector3(.16,.061,.307),SADDLE,K.CLOTH)
	k.use(K.INSIDE)
	var base := p+Vector3(0,.773,-.08)
	k.drum(base+Y*.024,.072,.055,BRONZE,K.METAL,.044,6)
	var tip := base+Vector3(-hand*.026,.192,.047)
	k.beam(base,tip,.032,.043,NICKEL,K.METAL)
	if hand>0.:
		k.rod(tip-Y*.076,tip+Y*.046,.039,GASKET,K.ENAMEL,.049,6)
		k.drum(tip+Y*.052,.028,.017,glow,K.LIT,-1.,6)
	else:
		k.box(tip,Vector3(.147,.069,.082),FEED if emergency else GASKET,K.ENAMEL)
		if emergency:
			# Raised guard either side of the cut-off lever.
			for edge: float in K.SIDES:
				var guard := base+X*edge*.083
				k.beam(guard,guard+Vector3(0,.153,.038),.019,.086,SUN,K.METAL)
	inset(p+Vector3(hand*.089,.723,-.032),Z*.117,Y*.014,glow,K.LIT)
	k.use(K.CARVING)

# Give the dials the actual inclined face as their drawing plane. The
# mineral blue bezel survives the near cut with its dark glass intact.
func _display(p: Vector3, size: Vector2, axes: Basis, draw: Callable) -> void:
	plate(p,Vector3(size.x,size.y,.092),.057,PORT,K.ENAMEL,axes,1)
	var front := p+axes.z*.049
	inset(front,axes.x*(size.x*.5-.045),axes.y*(size.y*.5-.045),GASKET,K.GLASS)
	k.use(K.INSIDE)
	var pose := k.frame
	k.frame = pose*Transform3D(axes,front+axes.z*.004)
	draw.call()
	k.frame = pose
	k.use(K.CARVING)

func _course() -> void:
	# Banked horizon, centre wings and the next two waypoints.
	var bank := Basis(Z,.156)
	var dial := -X*.129
	inset(dial+bank.y*.062,bank.x*.177,bank.y*.051,SKY,K.ENAMEL)
	inset(dial,bank.x*.218,bank.y*.009,MINT,K.LIT)
	for sign_x: float in K.SIDES:
		inset(dial+X*sign_x*.067+Z*.003,X*.048,Y*.008,AMBER,K.LIT)
		inset(dial+bank.y*sign_x*.062+Z*.003,bank.x*.039,bank.y*.006,SOFT,K.LIT)
	var a := Vector3(.148,-.098,0)
	var b := Vector3(.304,.017,0)
	var c := Vector3(.243,.117,0)
	for point: Vector3 in [b,c]:
		inset((a+point)*.5,(point-a)*.5,X*.012,MINT,K.LIT)
		inset(point+Z*.003,(X+Y)*.019,(Y-X)*.019,GLOW,K.LIT)
		a = point

func _breaker() -> void:
	var a := Vector3(.081,.181,0)
	var b := Vector3(-.104,-.026,0)
	var c := Vector3(.092,.031,0)
	var d := Vector3(-.068,-.173,0)
	var upper := b.lerp(c,.43)
	var lower := b.lerp(c,.59)
	k.face(a,b,lower,lower,AMBER,K.LIT)
	k.face(d,c,upper,upper,GLOW,K.LIT)

func _loads() -> void:
	for i in 5:
		var height: float = [.148,.092,.185,.126,.065][i]
		var base := Vector3((i-2)*.067,-.096,0)
		inset(base+Y*height*.5,X*.019,Y*height*.5,AMBER if i==2 else MINT,K.LIT)
		inset(base+Y*.194,X*.021,Y*.006,SOFT,K.LIT)
