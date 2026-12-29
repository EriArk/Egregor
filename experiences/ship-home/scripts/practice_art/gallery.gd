# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Three open lanes under scalloped awnings. The protective bulkheads recorded
## by screen() are both walking contacts and solid stops for combat segments.
const K = preload("bay.gd")
const Plan = preload("layout.gd")
const Lining = preload("lining.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DYES := [Color("b34131"),Color("196979"),Color("3a4884")]
const LAMPS := [Color("ffb547"),Color("a6ffd9"),Color("abe4ff")]
var k: K


func build(bay: K) -> void:
	k = bay
	_floor()
	_bench()
	_booths()
	_pivot_arm()
	_stops()
	for i in Plan.LANES.size():
		_axle(i)


func _floor() -> void:
	k.pad(Vector3(22.94,3.008,40),Vector3(3.34,.029,9.18),.234,K.BEAM,K.WOOD)
	for i in Plan.LANES.size():
		var suffix: String = Plan.LANES[i]
		var line: Vector3 = Plan.POINTS["line_"+suffix]
		var target: Vector3 = Plan.POINTS["plate_"+suffix]
		Lining.track(k,line,target)
		k.pad(line+Y*.024,Vector3(3.01,.022,2.87),.147,DYES[i],K.CLOTH)
		k.box(line+X*.134+Y*.043,Vector3(.215,.014,2.823),K.GOLD,K.ENAMEL)
		k.box(line+X*.29+Y*.042,Vector3(.058,.012,2.835),K.CARMINE,K.ENAMEL)
		k.arrow(line-X*.81+Y*.041,X,Z,.39,K.LINEN)
		k.wear(line+Vector3(-.23,.043,.23),6,K.BEAM)
		# Range marks stop at the actual plane, never the rear of a stand.
		var metres := roundi(target.x-line.x)
		for side: float in K.SIDES:
			var p := line+Z*side*1.286
			k.box(p+Vector3(metres*.5+.85,.01,0),Vector3(metres-1.7,.019,.083),DYES[i],K.CLOTH)
			for j in range(2,metres+1,2):
				var length := .59 if j == metres else (.36 if j%10 == 0 else .166)
				k.box(p+Vector3(j,.022,-side*length*.46),Vector3(.099,.009,length),K.LINEN,K.CLOTH)
	k.flush()


func _bench() -> void:
	# Changed inserts, a repaired roll and the instructor's brass hand bell.
	# Store the inserts flat so they cannot be confused with active targets.
	var p := Vector3(18.92,3.,36.67)
	k.pad(p+Y*.356,Vector3(2.47,.712,1.09),.149,K.TEAL,K.ENAMEL)
	k.pad(p+Y*.756,Vector3(2.626,.107,1.194),.082,K.OAK,K.WOOD)
	for side: float in K.SIDES:
		k.box(p+Vector3(side*.964,.393,.529),Vector3(.117,.716,.087),K.CU,K.METAL)
		k.box(p+Vector3(side*.45,.411,.561),Vector3(.762,.442,.063),K.INDIGO,K.ENAMEL)
		k.box(p+Vector3(side*.45,.49,.626),Vector3(.245,.052,.075),K.GOLD,K.METAL)
	for i in 3:
		var disk := p+Vector3(-.752+.041*i,.854+.091*i,0)
		k.drum(disk,.422,.088,K.HONEY if i != 1 else K.BEAM,K.WOOD,-1.,12)
		if i == 2:
			k.hoop(disk+Y*.048,Y,.353,.082,.012,K.CARMINE,K.ENAMEL,12)
			for n in 3:
				k.box(disk+Vector3(.03*n,.048,.089*n-.122),Vector3(.179,.009,.021),K.BEAM,K.WOOD,Basis(Y,.29))
	k.rod(p+Vector3(-.168,.988,-.278),p+Vector3(.493,.988,-.278),.172,K.LINEN,K.CLOTH)
	k.rod(p+Vector3(.054,.988,-.278),p+Vector3(.186,.988,-.278),.179,K.CARMINE,K.CLOTH)
	var bell := p+Vector3(.795,.82,.193)
	k.drum(bell,.231,.071,K.DARK)
	k.drum(bell+Y*.167,.208,.236,K.GOLD,K.METAL,.081,12)
	k.hoop(bell+Y*.325,Z,.093,.036,.05,K.CU,K.METAL,10)
	k.screen(p+Y*.417,Vector3(2.616,.834,1.19))
	k.seal()


func _booths() -> void:
	for i in 4:
		var p := Vector3(23,3,35.5+i*3.)
		k.box(p+Y*.842,Vector3(2.48,1.684,.139),K.INDIGO,K.ENAMEL)
		k.box(p+Y*1.708,Vector3(2.59,.106,.209),K.CU,K.METAL)
		for side: float in K.SIDES:
			var post := p+X*1.23*side
			k.box(post+1.36*Y,Vector3(.185,2.72,.226),K.BEAM,K.WOOD)
			k.box(post+Y*.218,Vector3(.241,.436,.259),K.PLATE,K.METAL)
			k.drum(post+Y*2.535,.181,.161,K.GOLD,K.METAL)
			k.beam(post+Y*2.28,post+Vector3(side*.704,2.719,0),.146,.21,K.OAK)
			k.screen(post+Y*2.205,Vector3(.185,1.03,.226))
		k.screen(p+Y*.88,Vector3(2.65,1.76,.227))
		k.seal()
	for i in Plan.LANES.size():
		var line: Vector3 = Plan.POINTS["line_"+Plan.LANES[i]]
		var face: Vector3 = Plan.POINTS["plate_"+Plan.LANES[i]]
		var crown := line+Y*2.74
		for j in 4:
			var a := crown+Vector3(0,sin(PI*j/4.)*.538,.75*j-1.5)
			var b := crown+Vector3(0,sin(PI*(j+1)/4.)*.538,.75*j-.75)
			k.beam(a,b,.107,4.11,DYES[i] if j%2 == 0 else K.LINEN,K.CLOTH,X)
			for side: float in K.SIDES:
				k.beam(a+X*2.047*side,b+X*2.047*side,.18,.105,K.CU,K.METAL,X)
		k.box(crown-Y*.117,Vector3(3.93,.15,3.035),K.BEAM,K.WOOD)
		k.screen(crown-Y*.117,Vector3(4.09,.17,3.))
		_stencil(crown-X*2.039-Y*.036,roundi(face.x-line.x),LAMPS[i])
		k.seal()


# Clamp the short return arm to Near's forward right post. The axle
# and the walking stop are entirely behind the cloth, clear of the lane.
func _pivot_arm() -> void:
	var p: Vector3 = Plan.POINTS.pivot
	var back := p+X*Plan.THICKNESS
	var hub := back+X*.105
	var post := Vector3(hub.x,hub.y,Plan.POINTS.line_near.z+1.5)
	k.box(post,Vector3(.258,.34,.284),K.CU,K.METAL)
	k.beam(post,hub,.14,.145,K.INDIGO,K.ENAMEL,Y)
	k.beam(post-Y*.134,hub,.061,.074,K.GOLD,K.METAL,X)
	k.rod(back,hub+X*.139,.125,K.DARK,K.METAL,-1.,12)
	k.rod(hub+X*.127,hub+X*.156,.074,K.GOLD)
	k.screen((post+hub)*.5,Vector3(.15,.16,post.z-hub.z))
	k.seal()


# Brass distance stamps are cut into the awning, with no fonts or UI nodes.
func _stencil(p: Vector3, metres: int, lamp: Color) -> void:
	k.box(p,Vector3(.111,.674,1.352),K.GOLD,K.METAL)
	k.box(p-X*.063,Vector3(.052,.585,1.24),K.DARK,K.ENAMEL)
	var number := str(metres)
	for i in number.length():
		var digit: String = number[i]
		var center := p+Vector3(-.102,0,(i-(number.length()-1)*.5)*.411)
		if digit != "1":
			for row in 3:
				k.box(center+Y*(row-1)*.208,Vector3(.028,.042,.289),lamp,K.LIT)
		for side: float in K.SIDES:
			for end: float in K.SIDES:
				if digit == "1" and end < 0.: continue
				if digit == "3" and end < 0.: continue
				if digit == "2" and side != end: continue
				k.box(center+Z*end*.12+Y*side*.104,Vector3(.028,.168,.044),lamp,K.LIT)


func _stops() -> void:
	# A segmented, sand-filled catcher and a deep overhang behind the far plate.
	var center := Vector3(60.98,3.,40.4)
	k.box(center+Y*2.53,Vector3(1.04,5.06,10.12),K.DARK,K.METAL)
	for i in 12:
		var p := center+Vector3(-.54,.11,(i-5.5)*.829)
		k.rod(p,p+Y*4.88,.408,K.PLATE if i%3 else K.INDIGO,K.CLOTH,-1.,10)
		for height: float in [.36,3.73]:
			k.drum(p+Y*height,.422,.142,K.CU,K.METAL,-1.,10)
	k.box(center+Vector3(-.76,4.339,0),Vector3(.478,.216,10.04),K.FLARE,K.ENAMEL)
	k.screen(center+Vector3(-.21,2.53,0),Vector3(1.46,5.06,10.16))
	k.seal()
	k.box(center+Vector3(-1.845,5.126,0),Vector3(5.116,.203,10.472),K.TEAL,K.ENAMEL)
	for i in 6:
		var edge := center+Vector3(-.74-.704*i,4.79,0)
		k.box(edge,Vector3(.21,.727,10.27),K.BEAM,K.WOOD,Basis(Z,.33))
		k.box(edge-Y*.331,Vector3(.28,.063,10.29),K.GOLD,K.METAL)
	k.screen(center+Vector3(-1.845,4.813,0),Vector3(5.116,.806,10.44))
	k.seal()
	for side: float in K.SIDES:
		var post := center+Z*5.*side
		k.box(post+Vector3(-2.29,2.354,0),Vector3(4.22,4.708,.229),K.INDIGO,K.ENAMEL)
		k.beam(post+Y*.36,post+Vector3(-4.23,4.824,0),.254,.405,K.CU,K.METAL)
		k.screen(post+Vector3(-2.29,2.401,0),Vector3(4.22,4.802,.272))
		k.seal()
		var wall := Vector3(40.486,3.,post.z)
		Lining.panels(k,wall,side)
		k.screen(wall+Y*.95,Vector3(32.31,1.9,.262))
		k.seal()


func _axle(index: int) -> void:
	var id: String = "plate_"+Plan.LANES[index]
	var p: Vector3 = Plan.POINTS[id]
	var r: float = Plan.TARGETS[id].radius
	# The largest disk dips below the top of the plinth. Keep the whole
	# plinth aft of the strike plane, even for a grazing shot at the toe.
	var base := Vector3(p.x+.61,3.,p.z)
	k.pad(base+Y*.113,Vector3(1.06,.226,1.38),.142,K.PLATE,K.METAL)
	k.screen(base+Y*.112,Vector3(1.042,.224,1.36))
	k.drum(base+Y*.678,.212,1.081,K.CU,K.METAL,.158)
	k.rod(p+X*.169,p+X*.762,.316,K.DARK,K.METAL,.187)
	k.screen(base+Y*.584,Vector3(.395,1.168,.411))
	# A distinct arch profile above every disk. The two uprights leave an
	# uninterrupted sight line along the adjacent lanes.
	for side: float in K.SIDES:
		var foot := base+Z*(r+.181)*side
		var tip := foot+Y*(1.62+r)
		k.beam(foot,tip,.171,.145,K.BEAM)
		k.beam(foot+Y*.15,base+Y*.14,.134,.125,K.CU,K.METAL,Y)
		k.drum(tip,.145,.218,K.GOLD)
		k.screen((foot+tip)*.5,Vector3(.181,1.62+r,.179))
		var peak := base+Y*(1.87+r+.17*index)
		k.beam(tip-X*.21,peak-X*.21,.112,.857,DYES[index],K.ENAMEL,X)
		k.beam(tip-X*.689,peak-X*.689,.163,.11,K.GOLD,K.METAL,X)
		k.box(tip-X*.115-Y*.222,Vector3(.1,.362,.113),LAMPS[index],K.LIT)
	var lintel := base+Vector3(-.237,1.695+r,0)
	var size := Vector3(.97,.139,2.*r+.325)
	k.box(lintel,size,DYES[index],K.ENAMEL)
	k.screen(lintel,size)
	var line: Vector3 = Plan.POINTS["line_"+Plan.LANES[index]]
	_stencil(lintel-X*.5+Y*.05,roundi(p.x-line.x),LAMPS[index])
	k.seal()
