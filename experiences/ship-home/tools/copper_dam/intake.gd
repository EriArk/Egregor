# SPDX-License-Identifier: GPL-3.0-or-later
extends "cutter.gd"
## The seven vanes from the public Weir are the great lifting crown here.
## Make the chamber behind the door dark enough to read the opening from
## either instrument. The mask above the runners conceals the lifted leaf.
const SPRING := Vector3(0,6.91,-20.04)
const CROWN := Vector3(0,9.26,-20.78)

func build(dest: String) -> int:
	throat()
	for side: float in [-1.,1.]:
		aqueduct(side)
		flume(side)
	steps()
	flush(dest,"intake")
	leaf()
	flush(dest,"leaf")
	# A telltale on the crown repeats the witness chevrons at wall scale.
	for k in 2:
		var a := Y*(k-.5)*.41
		for s: float in [-1.,1.]:
			bar(a-X*.402*s-Y*.147,a+X*.041*s+Y*.174,.146,.112,STATE)
	flush(dest,"vane")
	for open in [false,true]:
		lantern(open)
		flush(dest,"orrery" if open else "cupola")
	return total

func throat() -> void:
	var o := SPRING
	block(Vector3(0,4.05,-22.56),Vector3(8.,10.4,2.16),INK,.32)
	block(Vector3(0,1.22,-20.47),Vector3(7.78,5.21,2.8),PETROL)
	for i in 19:
		var x := (i-9)*.305
		bar(Vector3(x,3.66,-21.44),Vector3(x,7.22,-21.44),.093,.18,MALACHITE)
		if i%3==0:
			block(Vector3(x,5.42,-21.33),Vector3(.042,2.,.03),STATE)
	block(o+Y*1.02-Z*.20,Vector3(6.56,2.12,.40),DEEP)
	# Fan-shaped stone tympanum and its stepped archivolts.
	var curve := [o-X*3.28-Z*.53]
	for j in 17:
		var t := PI*(1.-float(j+1)/17.)
		curve.append(o+Vector3(3.28*cos(t),3.28*sin(t),-.53))
	polygon(curve,Z*.82,PETROL)
	arch(o,3.60,.82,1.38,17,PALE)
	arc(o+Z*.15,3.094,.21,1.,RED,32,0.,PI)
	arc(o+Z*.71,3.17,.074,.07,BRASS,32,0.,PI)
	arc(o+Z*.61,4.04,.21,.39,MALACHITE,26,0.,PI)
	arc(o+Z*.82,4.08,.048,.04,AQUA,26,.07,PI-.14)
	for j in 7:
		var t := PI*(j+.5)/7.
		var a := X*cos(t)+Y*sin(t)
		var b := Z.cross(a)
		var centre := o+Y*.03+Z*.18
		var tip := centre+a*2.85
		polygon([centre+a*.72-b*.10,tip-b*.47,tip+b*.19,centre+a*1.83+b*.32],Z*.28,JADE)
		polygon([centre+a*1.17-b*.035,tip-b*.22,tip+b*.18],Z*.33,COPPER)
		gem(tip+Z*.21,.15,.19,.11,STATE)
		var pin := o+a*4.16+Z*.50
		rod(pin,pin+a*(.44 if j%2 else .67),.18,.033,BRASS,5)
	arc(o+Z*.46,2.22,.113,.10,BRASS,28,0.,PI)
	arc(o+Z*.42,1.76,.052,.08,STATE,26,0.,PI)
	block(o+Z*.24,Vector3(8.59,.48,1.44),PALE,.18)
	block(o+Z*.41-Y*.28,Vector3(8.13,.17,1.27),RED)
	block(o+Z*.98,Vector3(7.42,.19,.07),MALACHITE)
	coin(o+Z*.71,1.03,.67,OXIDE,24)
	coin(o+Z*1.07,.92,.15,MALACHITE,24)
	arc(o+Z*1.18,.85,.078,.09,BRASS,24)
	coin(o+Z*1.203,.694,.17,DEEP,24)
	arc(o+Z*1.274,.712,.048,.081,COPPER,24)
	for side: float in [-1.,1.]:
		var a := o+X*side*3.52
		block(a-Y*2.50-Z*.67,Vector3(1.33,5.12,2.69),STONE,.14)
		block(a-Y*1.56+Z*.52,Vector3(.79,3.27,.64),MALACHITE,.11)
		block(a-Y*1.62+Z*.86,Vector3(.41,3.18,.08),INK)
		bar(a-Y*3.17+Z*.94,a+Z*.94,.165,.21,BRASS)
		for j in 6:
			block(a-Y*(.63+.41*j)+Z*1.03,Vector3(.38,.12,.13),COPPER)
		coin(a+Z*1.07,.42,.23,OXIDE,12)
		coin(a+Z*1.22,.29,.16,BRASS,8)
		gem(a+Z*1.32,.125,.18,.10,LAMP)

func aqueduct(s: float) -> void:
	var pillar := X*(s*P.PIER)+Z*CROWN.z
	# Beyond the copper towers the bridge breaks off, exposing the sky
	# and the old foundation teeth of the public excavation.
	var outer := pillar+X*s*7.47-Z*.59
	var top := 6.2 if s>0. else 4.85
	var vault := (outer+pillar)*.5+Y*2.41
	arch(vault,3.15,.80,1.75,11,STONE)
	arc(vault+Z*.9,2.71,.13,.14,COPPER,17,0.,PI)
	block(vault+Y*3.48,Vector3(8.42,.71,2.57),PETROL,.22)
	block(vault+Y*3.84,Vector3(8.53,.18,2.38),PALE)
	for k in 6:
		var offset := X*(k-2.5)*1.35
		block(vault+offset+Y*4.16,Vector3(.53,.56,.76),STONE,.07)
		block(vault+offset+Y*3.51+Z*1.31,Vector3(.35,.13,.07),AQUA)
	block(outer+Y*1.37,Vector3(2.69,8.21,3.18),PETROL,.39,.79)
	for k in 5:
		var v := outer+Y*(k*1.27+.1)
		block(v+Z*1.21,Vector3(2.21,1.23,.97),STONE.darkened(.06*k),.24,.96)
	rod(outer+Y*5.98,outer+Y*(top+1.72),1.65,.84,MALACHITE)
	rod(outer+Y*(top+1.72),outer+Y*(top+3.07),.92,.06,PALE,5)
	# Octagonal cutwater with stepped belt courses.
	rod(pillar-Y*2.38,pillar+Y*8.84,2.72,1.61,PETROL,8)
	for k in 8:
		var t := k*TAU/8.
		var a := X*cos(t)+Z*sin(t)
		var foot := pillar+a*2.40
		var head := pillar+a*1.49+Y*8.91
		bar(foot,head,.64,.44,PALE,a)
		bar(foot+a*.24+Y*2.04,head+a*.24,.24,.08,JADE,a)
		if k<5:
			bar(foot+a*.31+Y*1.7,head+a*.28-Y*.44,.066,.08,STATE,a)
	for band: Vector3 in [Vector3(2.72,2.56,.43),Vector3(5.57,2.31,.18),
			Vector3(8.23,2.06,.36),Vector3(8.71,2.19,.48),Vector3(9.09,2.30,.19)]:
		var y := pillar+Y*band.x
		rod(y,y+Y*band.z,band.y-.05,band.y,STONE if band.z>.3 else COPPER)
	# Vertical feeder descends into the lion spout between tower and gate.
	var mouth := Vector3(P.SPILL*s,3.69,-19.56)
	block(mouth+Vector3(0,-.75,-1.04),Vector3(2.13,8.15,2.1),PETROL,.23)
	block(mouth+Y*1.64,Vector3(1.54,3.64,.67),PALE,.15)
	rod(mouth+Z*.38,mouth+Z*.38+Y*3.81,.41,.30,RED,10)
	for j in 4:
		coin(mouth+Z*.38+Y*(.89+j*.91),.47-.035*j,.16,BRASS,10,Y)
	rod(mouth+Y*3.73+Z*.38,mouth+Y*3.73+Z*.38+X*s*1.42,.31,.32,COPPER)
	coin(mouth,.95,1.37,OXIDE,10)
	coin(mouth+Z*.74,.90,.29,JADE,10)
	coin(mouth+Z*.90,.73,.07,INK,16)
	arc(mouth+Z*.94,.72,.092,.10,BRASS,16)
	for j in 5:
		var t := PI*float(j)/4.
		gem(mouth+X*(.81*cos(t))+Y*(.81*sin(t))+Z*.96,.066,.10,.04,BYPASS)
	block(mouth-Y*.76+Z*.70,Vector3(1.91,.32,1.61),STONE,.12)
	# A staggered return at either end, with angled outriggers.
	for j in 2:
		var p := Vector3(s*(8.44+j*.78),0,-14.80+j*5.72)
		var h := 5.02-j*2.20+(.49 if s>0. else 0.)
		block(p+Y*(h*.5-1.31),Vector3(3.06,h+2.62,2.68),PETROL,.38,.68)
		block(p+Y*h,Vector3(2.36,.35,2.10),PALE,.18)
		block(p+Y*(h+.26),Vector3(2.48,.19,2.19),RED,.17)
		rod(p+Y*(h+.33),p+Y*(h+1.44),1.05,.47,JADE,6)
		rod(p+Y*(h+1.44),p+Y*(h+1.95),.54,.042,BRASS,6)
		var v := p+X*(-s*1.23)
		bar(v-Z*.86-Y*.9,v+X*s*.34-Y*.57+Y*h,.54,.41,STONE,X)
		bar(v+Z*.86-Y*.9,v+X*s*.34+Z*.86-Y*.57+Y*h,.54,.41,STONE,X)
		coin(p+Z*1.06+Y*(h-.78),.47,.27,OXIDE,10)
		coin(p+Z*1.24+Y*(h-.78),.36,.09,LAMP,10)
	# The feeder lines disappear into the foundations at the promenade.
	var a := Vector3(7.21*s,2.6,-19.54)
	var b := Vector3(7.95*s,1.1,-8.3)
	rod(a,b,.34,.34,COPPER,10)
	for j in 7:
		var start := a.lerp(b,float(j+1)/8.)
		rod(start,start+a.direction_to(b)*.17,.408,.408,MALACHITE,10)

func steps() -> void:
	block(Vector3(0,-1.71,-13.96),Vector3(19.,1.95,11.55),INK,.44)
	for j in 3:
		var lip: Vector2 = P.LIPS[j]
		var depth := 3.06 if j else 2.42
		var r := Vector3(0,lip.y,lip.x)
		block(r-Y*((lip.y+1.44)*.5)-Z*(depth*.5),Vector3(6.76,lip.y+1.17,depth),DEEP)
		block(r-Y*.20-Z*.09,Vector3(6.90,.16,.27),JADE)
		block(r-Y*.34-Z*.12,Vector3(6.88,.098,.36),COPPER)
		for i in 9:
			block(r+X*(i-4)*.72-Y*.98-Z*.11,Vector3(.69,1.22,.31),PETROL)
		for s: float in [-1.,1.]:
			var edge := r+X*s*3.32
			var bed := edge-Z*(depth*.5-.13)
			block(bed-Y*1.51,Vector3(.68,3.41,depth),STONE,.09)
			block(bed+Y*.21,Vector3(.86,.17,depth-.02),PALE,.09)
			block(bed+Y*.031,Vector3(.79,.089,depth),COPPER)
			block(edge+Y*.31-Z*.15,Vector3(.81,.36,.74),MALACHITE,.14)
			block(edge+Y*.52-Z*.15,Vector3(.83,.12,.76),BRASS,.15)
			coin(edge+Z*.25+Y*.29,.115,.06,STATE,8)
			# Small side windows show the current even at deck level.
			bar(edge-Y*1.19+Z*.184,edge-Y*.08+Z*.184,.31,.12,MALACHITE)
			bar(edge-Y*1.12+Z*.25,edge-Y*.16+Z*.25,.083,.055,STATE)
			for k in 3:
				block(bed+Z*(k-1)*.73+Y*.34,Vector3(.14,.10,.62),JADE)

func flume(s: float) -> void:
	var a := Vector3(P.SPILL*s,3.02,-18.96)
	var b := Vector3(P.SPILL*s,-.82,-11.39)
	bar(a,b,2.01,.35,PETROL,Y)
	for signum: float in [-1.,1.]:
		var v := X*signum*.95+Y*.22
		bar(a+v,b+v,.24,.51,STONE,Y)
		bar(a+v+Y*.30,b+v+Y*.30,.26,.13,COPPER,Y)
		for k in 4:
			var t := a.lerp(b,.21*k+.10)+v+Y*.35
			bar(t,t+a.direction_to(b)*.85,.095,.09,BYPASS,Y)
	for i in 12:
		var step := a.lerp(b,float(i)/12.)+Y*.24
		bar(step-X*.92,step+X*.92,.087,.105,JADE)

func leaf() -> void:
	block(Y*1.45,Vector3(6.16,2.90,.22),INK)
	for j in 13:
		var a := X*((j-6)*.457)
		block(a+Y*1.48+Z*.131,Vector3(.428,2.68,.12),JADE if j%2 else MALACHITE)
		block(a+Y*1.46+Z*.213,Vector3(.085,2.54,.048),RED)
	for y: float in [.14,1.99,2.77]:
		block(Y*y+Z*.24,Vector3(6.22,.24,.20),RED)
		block(Y*(y+.062)+Z*.35,Vector3(6.18,.06,.065),BRASS)
		for k in 7:
			coin(Y*(y-.042)+Z*.352+X*(k-3)*.91,.066,.09,BRASS,6)
	for s: float in [-1.,1.]:
		bar(Y*.21+Z*.34+X*s*.77,X*2.75*s+Y*1.94+Z*.34,.24,.16,COPPER)
		bar(Y*.22+Z*.43+X*s*.77,X*2.75*s+Y*1.94+Z*.43,.066,.052,BRASS)
	coin(Y*1.07+Z*.34,.79,.21,OXIDE)
	coin(Y*1.07+Z*.48,.62,.13,DEEP)
	arc(Y*1.07+Z*.55,.65,.061,.073,BRASS,20)
	# Two chased waves on the bronze seal.
	for j in 2:
		var p := Y*(.89+j*.31)+Z*.577
		for i in 9:
			var q := Vector3((i-4)*.105,.084*sin(i*PI*.25),0)
			bar(p+q,p+Vector3(q.x+.105,.084*sin((i+1)*PI*.25),0),.066,.06,STATE)

func lantern(open: bool) -> void:
	# Either tower accepts either cap without moving its supports.
	rod(Y*(-.08),Y*.29,1.84,1.64,MALACHITE,12)
	coin(Y*.31,1.67,.11,BRASS,12,Y)
	if open:
		for s: float in [-1.,1.]:
			var base := X*s*1.24+Y*.32
			rod(base,base-X*s*.28+Y*1.41,.45,.27,PALE)
			rod(base-X*s*.28+Y*1.41,base+Y*2.11,.31,.04,BRASS)
		var o := Y*1.97
		arc(o,1.52,.25,.51,JADE,20,.44,TAU-.83)
		arc(o+Z*.31,1.52,.077,.083,BRASS,20,.44,TAU-.83)
		arc(o,1.02,.079,.14,BRASS,18,0.,TAU,X,Y.rotated(X,.44))
		gem(o,.63,1.18,.44,AQUA)
		for j in 3:
			var t := PI*(.32+.18*j)
			var d := X*cos(t)+Y*sin(t)
			rod(o+d*1.61,o+d*(2.42 if j==1 else 2.04),.15,.025,COPPER,6)
		return
	rod(Y*.34,Y*1.63,1.31,1.25,DEEP,12)
	for k in 12:
		var a := X.rotated(Y,k*TAU/12.)
		bar(a*1.27+Y*.33,a*1.27+Y*1.67,.49,.14,LAMP,a)
		var b := a.rotated(Y,PI/12.)*1.51
		rod(b+Y*.32,b+Y*1.60,.14,.11,PALE,6)
	rod(Y*1.55,Y*1.76,1.58,1.83,RED,12)
	coin(Y*1.79,1.92,.13,BRASS,12,Y)
	rod(Y*1.83,Y*2.38,1.98,1.21,JADE,12)
	rod(Y*2.38,Y*3.36,1.21,.36,MALACHITE,12)
	for k in 12:
		var a := X.rotated(Y,(k+.5)*TAU/12.)
		bar(a*1.99+Y*1.84,a*1.22+Y*2.39,.082,.083,COPPER,a)
		bar(a*1.22+Y*2.39,a*.37+Y*3.39,.062,.071,BRASS,a)
	rod(Y*3.32,Y*3.75,.41,.16,BRASS)
	rod(Y*3.74,Y*4.47,.18,.012,AQUA,6)
