# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Same clearances in both environments. The left bay is a stairwell, the
## right one houses the lift. The middle remains free for the player's layout.
const H=preload("ground_plan.gd").ROOM_HEIGHT
const SIDES:=[-1.,1.]
const PAD:=Vector3(4.72,0,0)
var k
var island:bool
var trim:String
var glow:String

func build(kit) -> void:
	k=kit;island=k.has_method("thatch")
	trim="e5ac63" if island else k.TRIM
	glow="ffb85700" if island else k.LIGHT
	roof()
	k.split_layer(19)
	deck()
	veranda()
	fascia()
	k.split_layer(18)
	stairs()
	supports()
	alcove()
	k=null

func slab(x:float,z:float,w:float,d:float) -> void:
	var p:=Vector3(x,H-.107,z)
	var size:=Vector3(w,.214,d)
	k.box(p,size,k.RUBBER)
	k.boxes.append([p,size])
	var n:=ceili(d/(.32 if island else 1.42))
	for i in n:
		var at:=Vector3(x,H+.011,z-d*.5+(i+.5)*d/n)
		if island:
			k.box(at,Vector3(w,.022,d/n-.011),["a05e37","bd7646","ad653a","b86d40"][i%4])
		else:
			k.shell(at,Vector3(w-.013,.024,d/n-.021),k.STEEL)

func deck() -> void:
	slab(0,0,7.36,9.8)
	slab(-4.79,-3.85,2.22,2.1)
	slab(-4.79,4.15,2.22,1.5)
	# Leave a real opening for the moving carriage.
	for s:float in SIDES:slab(4.79,s*3.,2.22,3.8)
	for s:float in SIDES:
		k.box(Vector3(s*3.51,H+.034,0),Vector3(.055,.018,9.72),trim)
		k.box(Vector3(s*3.49,H-.24,0),Vector3(.19,.19,9.76),k.STEEL)
		for z in [-3.7,3.7]:
			k.box(Vector3(s*1.62,H-.26,z),Vector3(2.8,.073,.13),glow)

func rail(a:Vector3,b:Vector3,solid:=true) -> void:
	var parts:=ceili(a.distance_to(b)/1.45)
	for i in parts+1:
		var p:=a.lerp(b,float(i)/parts)
		k.rod(p,p+Vector3.UP*1.03,.113,k.RUBBER)
		k.drum(p+Vector3.UP*.18,.15,.14,trim)
		k.drum(p+Vector3.UP*.98,.17,.087,trim)
	for h in [.18,.91,1.035]:k.rod(a+Vector3.UP*h,b+Vector3.UP*h,.104 if h>1. else .045,k.paint if h>1. else trim)
	if island:
		for i in parts*4:
			var p:=a.lerp(b,i/(parts*4.))
			var q:=a.lerp(b,(i+1)/(parts*4.))
			k.rod(p+Vector3.UP*(.19 if i%2 else .88),q+Vector3.UP*(.88 if i%2 else .19),.044,k.CANE)
	else:
		k.pane(a+Vector3.UP*.18,b+Vector3.UP*.18,b+Vector3.UP*.9,a+Vector3.UP*.9)
		k.rod(a+Vector3.UP*.86,b+Vector3.UP*.86,.035,glow)
	if solid:
		k.boxes.append([(a+b)*.5+Vector3.UP*.51,(b-a).abs()+Vector3(.095,1.02,.095)])

func stairs() -> void:
	# Seventeen visible treads over one walkable ramp avoid jitter at the risers.
	var low:=Vector3(-4.75,0,3.26);var high:=Vector3(-4.75,H,-2.8)
	var slope:=Basis(Vector3.RIGHT,atan2(H,6.06))
	k.boxes.append([(low+high)*.5-slope.y*.088,Vector3(2.05,.176,low.distance_to(high)),slope])
	for i in 17:
		var p:=low.lerp(high,(i+.5)/17.)
		k.box(p-Vector3.UP*.038,Vector3(2.04,.15,.365),k.STEEL)
		k.box(p+Vector3(0,.041,.145),Vector3(2.035,.021,.047),trim if island or i%3 else glow)
	for s:float in SIDES:
		var a:=low+Vector3.RIGHT*s*.998;var b:=high+Vector3.RIGHT*s*.998
		k.rod(a-Vector3.UP*.134,b-Vector3.UP*.134,.195,k.RUBBER)
		rail(a,b,false)
	# Inner stair rail separates the lower room from the sloping edge.
	k.boxes.append([Vector3(-3.74,2.,.23),Vector3(.133,4.,6.05)])
	rail(Vector3(-3.73,H,-2.8),Vector3(-3.73,H,3.38))
	rail(Vector3(-5.81,H,3.4),Vector3(-3.78,H,3.4))

func supports() -> void:
	for s:float in SIDES:
		for z in [-4.62,-1.23,1.23,4.62]:
			k.post(Vector3(s*5.68,0,z),H)
		for z:float in SIDES:
			var p:=Vector3(s*3.48,0,z*4.57)
			k.post(p,H)
			k.rod(p+Vector3.UP*2.03,p+Vector3(-s*.88,2.98,0),.19,k.STEEL)
			k.rod(p+Vector3.UP*2.27,p+Vector3(s*.96,2.99,0),.17,trim)
			if island:k.lantern(p+Vector3(-s*.68,2.9,.05))
			else:
				k.shell(p+Vector3.UP*1.56,Vector3(.41,.86,.44),k.INK)
				for j in 3:k.box(p+Vector3(0,1.39+j*.16,z*.23),Vector3(.23,.064,.027),glow)
		rail(Vector3(s*5.79,0,-4.66),Vector3(s*5.79,0,4.65))
	rail(Vector3(-5.71,0,-4.76),Vector3(5.71,0,-4.76))
	if island:
		for x in [-5.1,4.46]:k.flowers(Vector3(x,0,4.3))
	else:
		for i in 4:
			var p:=Vector3(-4.29+i*2.86,0,-4.71)
			k.pane(p+Vector3(-1.4,1,0),p+Vector3(1.4,1,0),p+Vector3(1.4,2.92,0),p+Vector3(-1.4,2.92,0))
			k.rod(p+Vector3(1.43,0,0),p+Vector3(1.43,2.99,0),.12,k.PEARL)

func veranda() -> void:
	for s:float in SIDES:
		rail(Vector3(s*5.75,H,-4.77),Vector3(s*5.75,H,4.74))
		rail(Vector3(-5.75,H,4.74*s),Vector3(5.75,H,4.74*s))
		for z in [-4.52,-1.2,1.2,3.31]:
			k.post(Vector3(s*5.65,H,z),2.88)
		k.shell(Vector3(0,H-.12,s*4.87),Vector3(11.84,.30,.17),k.paint)
		k.box(Vector3(0,H-.12,s*4.968),Vector3(6.48,.053,.032),glow)
		rail(Vector3(3.81,H,s*1.11),Vector3(5.69,H,s*1.11))
		if island:
			k.flowers(Vector3(s*5.42,H,4.32))
			for j in 4:
				var p:=Vector3(s*(1.+1.1*j),H-.14,4.94)
				for i in 4:k.frond(p,i*1.55,2.66+.25*sin(j+i),.52+.22*sin(j-i),.19,k.LEAF if i%2 else k.BAMBOO)
		else:
			for j in 5:
				var p:=Vector3(s*(3.7+.34*j),H-.1,4.97)
				k.box(p,Vector3(.13,.26,.04),trim,Basis(Vector3.BACK,-s*.46))

func alcove() -> void:
	for s:float in SIDES:
		var a:=PAD+Vector3(.77,0,s*.83)
		k.rod(a,a+Vector3.UP*5.88,.195,k.STEEL)
		k.rod(a-Vector3.RIGHT*.076,a-Vector3.RIGHT*.076+Vector3.UP*5.75,.076,glow)
		for h in [0.,H]:
			k.box(PAD+Vector3(0,h+.09,s*1.08),Vector3(1.81,.15,.09),k.paint)
			k.box(PAD+Vector3(-.95,h+.05,s*.74),Vector3(.43,.045,.094),glow,Basis(Vector3.UP,-s*.68))
	k.boxes.append([PAD+Vector3(.77,2.9,0),Vector3(.19,5.8,1.72)])
	k.ring(PAD+Vector3.UP*5.72,1.88,glow)

func roof() -> void:
	var at:=Vector3(0,H+2.88,-.61)
	if island:
		k.thatch(at,5.91,4.25,1.87,6)
		for s:float in SIDES:
			k.rod(at+Vector3(5.64*s,-.1,-3.88),at+Vector3(5.64*s,-.1,3.88),.19,k.BEAM)
			for x in [-4.67,-2.33,0.,2.33,4.67]:
				k.lantern(at+Vector3(x,-.09,s*3.94))
		k.rod(at+Vector3(-5.6,-.14,3.92),at+Vector3(5.6,-.14,3.92),.17,k.TEAK)
		k.canvas(at+Vector3(0,-.33,4.74),10.85,1.64,.39,23)
	else:
		for s:float in SIDES:
			k.shell(at+Vector3(s*4.36,0,0),Vector3(3.19,.43,8.49),k.PEARL)
			k.shell(at+Vector3(s*4.36,.24,0),Vector3(2.43,.15,7.7),k.paint)
			k.box(at+Vector3(s*4.36,-.23,0),Vector3(.24,.028,7.37),glow)
			for j in 8:
				k.box(at+Vector3(s*4.36,.33,-2.9+j*.24),Vector3(1.84,.069,.134),k.RUBBER)
			for j in 3:
				k.rod(at+Vector3(s*(3.68+.39*j),.52,.09),at+Vector3(s*(3.68+.39*j),.52,3.24),.195,trim)
			k.shell(at+Vector3(0,0,s*4.12),Vector3(6.2,.44,.34),k.STEEL)
		for i in 12:
			var u:=i*PI/12;var v:=(i+1)*PI/12
			var p:=at+Vector3(cos(u)*2.94,1.25*sin(u),0)
			var q:=at+Vector3(cos(v)*2.94,1.25*sin(v),0)
			k.pane(p+Vector3.FORWARD*4.1,p+Vector3.BACK*4.1,q+Vector3.BACK*4.1,q+Vector3.FORWARD*4.1)
			for z in [-4.12,-2.06,0.,2.06,4.12]:
				var offset:Vector3=Vector3.BACK*z
				k.rod(p+offset,q+offset,.156,k.PEARL)
				if absf(z)>4.:k.rod(p+offset-Vector3.UP*.067,q+offset-Vector3.UP*.067,.044,glow)
	k.boxes.append([at,Vector3(11.7,.43,8.35)])

func fascia() -> void:
	# Deep sills, vented service hatches and individually framed bays.
	for side:float in SIDES:
		var x:=side*4.5
		if island:
			var planter:=Vector3(x,H+.22,4.33)
			k.shell(planter,Vector3(1.64,.43,.55),k.BEAM)
			for i in 8:
				var q:=planter+Vector3(.192*(i-3.5),.165,.09)
				k.frond(q,i,.54,.34+.25*sin(3.5*i),.18,k.BAMBOO)
				k.frond(q,i+2.,1.12,.412,.17,k.LEAF)
				k._part("orb",q+Vector3(0,.28+.08*cos(i),.04),Vector3(.157,.124,.151),k.RED if i%2 else "ffd25a")
			for i in 4:
				var q:=Vector3(side*(.78+i*.71),H-.07,4.983)
				k.box(q,Vector3(.19,.19,.031),k.CORD,Basis(Vector3.BACK,PI*.25))
				k.box(q+Vector3.BACK*.022,Vector3(.117,.117,.029),k.TEAK,Basis(Vector3.BACK,PI*.25))
			for y in [H-.19,H+.01]:k.rod(Vector3(-5.71,y,4.94),Vector3(5.71,y,4.94),.051,k.GOLD)
		else:
			var cap:=Vector3(x,H+2.83,3.674)
			k.shell(cap,Vector3(2.93,.51,.173),k.RUBBER)
			for j in 9:k.box(cap+Vector3((j-4)*.265,.038,.098),Vector3(.115,.24,.057),trim,Basis(Vector3.BACK,.45))
			k.box(cap+Vector3(0,-.159,.105),Vector3(2.37,.041,.032),glow)
			k.shell(Vector3(side*5.71,H*.53,4.59),Vector3(.46,1.41,.64),k.PEARL)
			for i in 4:k.box(Vector3(side*5.71,1.33+.22*i,4.925),Vector3(.22,.112,.032),glow if i==3 else k.INK)
			for y in [.29,2.85]:
				k.box(Vector3(side*5.88,y,0),Vector3(.16,.22,9.56),k.STEEL)
				k.box(Vector3(side*5.971,y,0),Vector3(.018,.052,8.21),glow)
			for z in [-3.84,3.84]:
				for i in 3:
					var p:=Vector3(side*(5.51-i*.21),2.8,z)
					k.rod(p,p+Vector3.FORWARD*signf(z)*2.1,.146,k.COPPER)
	# Painted header above the main doors with a split compass rose.
	var emblem:=Vector3(0,H-.115,4.992)
	k.shell(emblem,Vector3(1.16,.53,.075),k.RUBBER)
	k.ring(emblem+Vector3.BACK*.05,.439,trim,Basis(Vector3.RIGHT,PI*.5))
	for s:float in SIDES:
		k.box(emblem+Vector3(.058*s,.052*s,.067),Vector3(.081,.25,.02),glow,Basis(Vector3.BACK,-.576))
