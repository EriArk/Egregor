# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## A walk-through gallery below the two training drums. The suspended
## orrery frames the city to the west. There is no wall across the lane.
const Dial = preload("cockpit.gd")
const Exhibition = preload("studio_benches.gd")
const CENTRE := Vector3(.46,0,0)
const ARCH := -4.98

func build() -> void:
	var dial := Dial.new()
	dial.k = k
	var exhibits := Exhibition.new()
	exhibits.k = k
	_spine()
	_compass()
	for side: float in K.SIDES:
		var emergency := side < 0.
		var glow := AMBER if emergency else MINT
		var dye := FEED if emergency else LAGOON
		_jamb(side,dye,glow)
		_wayfinding(dial,side,dye,glow)
		_aisle(side,dye,glow)
		exhibits.install(side,emergency,glow,dye)
	k.use(K.FRAME)

# A continuous deep lintel hung from the upper gallery. In section each
# slope meets a column outside the six metre carriageway.
func _spine() -> void:
	k.use(K.FRAME)
	var cap := Vector3(ARCH,5.39,0)
	form(cap,ACROSS,[
		[4.93,2.17,.83,-.62,TEAL,K.ENAMEL],
		[5.03,2.19,.82,-.37,IVORY,K.ENAMEL],
		[5.02,2.18,.78,.38,BRONZE,K.METAL],
		[4.91,2.04,.73,.54,JADE,K.ENAMEL]],2)
	k.solid(cap,Vector3(1.11,4.32,9.43))
	k.use(K.CARVING)
	var panel := cap+X*.573
	plate(panel,Vector3(8.87,3.22,.153),.51,PORT,K.ENAMEL,ACROSS)
	var skin := panel+X*.085
	inset(skin,Z*-3.91,Y*.94,LENS,K.GLASS)
	for side: float in K.SIDES:
		inset(skin+Y*side*.963,-Z*3.95,Y*.028,BRONZE,K.METAL)
		for j in 5:
			var span := 3.72-j*.46
			inset(skin+X*.005+Z*side*span,-Z*.04,Y*.886,JADE,K.ENAMEL)
	# The suspended brass gimbal echoes the great Academy instrument.
	var centre := Vector3(ARCH+1.72,4.23,0)
	k.beam(centre+Y*.83,centre+Y*3.24,.22,.28,BRONZE,K.METAL)
	for y: float in [3.19,5.28]:
		k.box(Vector3(centre.x,y,0),Vector3(.42,.18,.42),TEAL,K.ENAMEL)
	k.hoop(centre,X,1.096,.151,.242,IVORY,K.ENAMEL,24)
	k.hoop(centre+X*.114,X,1.017,.047,.096,SOFT,K.LIT,24)
	k.hoop(centre,Vector3(.24,.91,.33),.889,.067,.079,BRONZE,K.METAL,20)
	k.rod(centre-X*.24,centre+X*.19,.254,SKY,K.GLASS,.168,12)
	k.rod(centre+X*.18,centre+X*.223,.158,MINT,K.LIT,.121,12)
	k.use(K.INSIDE)
	for i in 12:
		var n := Vector3(0,sin(TAU*i/12.),cos(TAU*i/12.))
		inset(centre+n*.86+X*.1,Vector3(0,n.z,-n.y)*.023,n*(.086 if i%3==0 else .052),GLOW,K.LIT)
	for side: float in K.SIDES:
		var head := centre+Z*side
		k.rod(head-Z*.15,head+Z*.15,.147,BRONZE,K.METAL,-1.,8)
		k.box(head+Z*side*.736,Vector3(.11,.084,1.26),BRONZE,K.METAL)
		k.box(head+Z*side*1.324-X*.56,Vector3(1.19,.148,.182),TEAL,K.ENAMEL)
		k.box(centre+X*.23+Z*side*2.19+Y*2.06,Vector3(.25,.115,2.81),WALNUT,K.WOOD)
	# Continuous downlight under the lintel rather than a point light.
	k.box(Vector3(ARCH,3.174,0),Vector3(.298,.067,5.971),SOFT,K.LIT)

func _jamb(side: float, dye: Color, glow: Color) -> void:
	k.use(K.FRAME)
	var foot := Vector3(ARCH,0.,side*3.973)
	form(foot,DECK,[
		[.647,.798,.271,0.,PORT,K.ENAMEL],
		[.681,.837,.293,.223,BRONZE,K.METAL],
		[.559,.707,.233,.56,IVORY,K.ENAMEL],
		[.487,.596,.209,2.26,IVORY,K.ENAMEL],
		[.644,.853,.329,3.67,TEAL,K.ENAMEL]],2)
	k.solid(foot+Y*1.798,Vector3(1.194,3.596,1.455))
	k.use(K.CARVING)
	var low := foot+Y*.363-Z*side*.748
	var high := foot+Y*2.19-Z*side*.586
	k.beam(low,high,.139,.356,dye,K.ENAMEL,X)
	k.beam(low-Z*side*.077,high-Z*side*.077,.043,.181,glow,K.LIT,X)
	var brace := high+Y*1.07-Z*side*.57
	k.beam(high,brace,.181,.742,WALNUT,K.WOOD,X)
	k.beam(high-Z*side*.061,brace-Z*side*.172,.077,.757,BRONZE,K.METAL,X)
	var push := foot+Y*2.27+X*.523
	k.box(push,Vector3(.185,.294,.936),dye,K.ENAMEL)
	inset(push+X*.098,-Z*.278,Y*.039,glow,K.LIT)
	# Split the broad return at each end of the aisle into lit fins.
	for hand: float in K.SIDES:
		var p := Vector3(4.199*hand,0.,side*4.38)
		k.use(K.FRAME)
		var fore := -Z*side
		k.box(p+Y*2.902,Vector3(2.337,.213,.477),WALNUT,K.WOOD)
		k.box(p+Y*2.773,Vector3(2.11,.076,.314),SOFT,K.LIT)
		k.box(p+Y*4.435-fore*.22,Vector3(2.254,.282,.385),TEAL,K.ENAMEL)
		for end: float in K.SIDES:
			var bracket := p+X*end*1.012
			k.beam(bracket+Y*2.961+fore*.107,bracket+Y*4.45-fore*.229,.16,.176,BRONZE,K.METAL,X)
		k.use(K.CARVING)
		# Main bus and the recessed louvres which cool the training rigs.
		var vent := p+Y*3.651-fore*.249
		k.box(vent,Vector3(1.715,1.285,.15),PORT,K.ENAMEL)
		for j in 5:
			var at := vent+Y*(j-2)*.207+fore*.094
			inset(at,fore.cross(Y)*-.687,Y*.058,dye if j==1 else LAGOON,K.ENAMEL)
			inset(at+Y*.067,fore.cross(Y)*-.688,Y*.011,glow if j==1 else NICKEL,K.LIT if j==1 else K.METAL)
		k.box(p+Y*2.919+fore*.244,Vector3(2.12,.052,.03),BRONZE,K.METAL)

# Orient the same enamel emblem in the heading arch as on each pod.
func _wayfinding(dial, side: float, dye: Color, glow: Color) -> void:
	k.use(K.CARVING)
	var p := Vector3(ARCH+1.62,3.61,side*2.707)
	var axes := Basis(Y,PI*.5+side*.19)
	var axis := axes.z
	var back := p-axis*.16
	k.box(back,Vector3(2.51,1.19,.209),IVORY,K.ENAMEL,axes)
	k.box(p,Vector3(2.44,1.11,.134),dye,K.ENAMEL,axes)
	k.box(p+axis*.081,Vector3(2.22,.956,.05),JADE,K.ENAMEL,axes)
	var edge := axes.x*side
	for hand: float in K.SIDES:
		var hanger := p+edge*hand*.91
		k.beam(hanger+Y*.539,hanger+Y*1.08,.103,.123,BRONZE,K.METAL,axis)
		k.beam(hanger+Y*1.08,hanger+Y*1.08-X*1.35,.103,.123,BRONZE,K.METAL,Y)
	var sign_face := p+axis*.118
	var original := k.frame
	k.frame = original*Transform3D(Basis(axes.x*1.91,axes.y*1.91,axes.z),sign_face)
	dial.emblem(side<0.)
	k.frame = original
	# A broad arrow to the aisle, plus one or two program bars so the
	# two paths stay distinct without colour or display text.
	for mirror: float in K.SIDES:
		var tip := sign_face-edge*.978
		var lift := Y*.212*mirror
		var tail := tip+edge*.273+lift
		inset((tip+tail)*.5,(tail-tip)*.5,axes.x*(-mirror*.061),glow,K.LIT)
	for i in (2 if side<0. else 1):
		inset(sign_face+edge*(.812-i*.176),axes.x*.044,Y*.226,glow,K.LIT)
	k.use(K.INSIDE)
	inset(p-axes.y*.56+axis*.023,axes.x*.776,axis*.03,glow,K.LIT)

# Flush engraved traffic lanes turn toward each coloured foot plate.
func _stripe(a: Vector3, b: Vector3, width: float, hue: Color, finish: int) -> void:
	var along := (b-a)*.5
	inset((a+b)*.5,along,Y.cross(along).normalized()*width*.5,hue,finish)

func _compass() -> void:
	k.use(K.CARVING)
	var p := CENTRE+Y*.014
	for i in 24:
		var a := Basis(Y,TAU*i/24.).z
		var b := Basis(Y,TAU*(i+1)/24.).z
		k.face(p,p+a*1.37,p+b*1.37,p+b*1.37,JADE,K.TILE)
		k.face(p+a*1.37,p+a*1.46,p+b*1.46,p+b*1.37,BRONZE,K.METAL)
		var dye := LAGOON if a.z>0. else FEED
		k.face(p+a*1.116,p+a*1.23,p+b*1.23,p+b*1.116,dye,K.ENAMEL)
		if i%3==0:
			_stripe(p+a*.847+Y*.003,p+a*1.066+Y*.003,.038,SOFT,K.LIT)
	for side: float in K.SIDES:
		var point := p+Z*side*.793+Y*.004
		var flank := p+X*.276*side+Y*.004
		var foot := p-X*.276*side+Y*.004
		k.face(point,flank,foot,foot,MINT if side>0. else AMBER,K.LIT)

func _aisle(side: float, dye: Color, glow: Color) -> void:
	k.use(K.CARVING)
	var wing := Z*side
	var p := CENTRE+Y*.01
	for hand: float in K.SIDES:
		var start := p+X*hand*1.416+wing*.49
		var end := p+X*(5.81*hand-CENTRE.x)+wing*.49
		_stripe(start,end,.085,TEAL,K.ENAMEL)
		_stripe(start+wing*.12,end+wing*.12,.054,BRONZE,K.METAL)
		# The west rail ends before the angled foot mark of either pod.
		# Leave both boarding chevrons entirely visible at ground level.
		var lateral := X*hand*.956
		var end_rail := p+lateral+wing*3.062
		_stripe(p+lateral+wing*1.162,end_rail,.054,dye,K.ENAMEL)
		_stripe(end_rail-X*.071,end_rail+X*.071,.075,BRONZE,K.METAL)
		for i in 3:
			var a := p+lateral+wing*(1.49+i*.293)
			_stripe(a,a+wing*.153,.116,dye,K.ENAMEL)
		var goal := p+X*hand*1.66+wing*2.871
		var bend := goal+wing*.293+X*hand*.415
		var jamb := Vector3(5.946*hand,.01,3.164*side)
		_stripe(goal,bend,.139,TEAL,K.ENAMEL)
		_stripe(bend,jamb,.139,TEAL,K.ENAMEL)
		_stripe(bend+Y*.004,jamb+Y*.004,.044,glow,K.LIT)
	for i in 2:
		var tip := p+wing*(2.46+i*.475)
		for hand: float in K.SIDES:
			_stripe(tip,tip+X*hand*.348-wing*.198,.099,dye,K.ENAMEL)
	k.use(K.FRAME)
