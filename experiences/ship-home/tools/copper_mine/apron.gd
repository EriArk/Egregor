# SPDX-License-Identifier: GPL-3.0-or-later
extends "smith.gd"
## The landing is one plane from the lift to the three readings. Planks,
## embedded strips and bolt heads are flush with the motor datum.
func _mark(p: Vector3, forward: Vector3) -> void:
	var centre := p+Y*.013
	var bearing := atan2(forward.z,forward.x)
	for hand: float in HANDS:
		var a := bearing+hand*.66
		var path := PackedVector3Array()
		for i in 11:
			var d := X.rotated(-Y,a+hand*i*.171)
			path.append(centre+d*.918)
			if i%2==0:
				var spot := centre+d*.801
				rod(spot-Y*.019,spot+Y*.022,.047,"diffuser" if i==0 else "brass",6)
		tube(path,.022,"brass",false,5)
	var right := forward.cross(Y).normalized()
	for j in 3:
		var offset := centre+forward*(1.023+j*.128)
		var spread := right*(.269-j*.062)
		rod(offset-spread,offset+spread,.023,"copper",5)

func _guard(x: float) -> Vector3:
	return Vector3(x,.0,Plan.lip(x)+.097)

func apron() -> void:
	var a := _guard(-Plan.BEAM)-Z*.097
	var b1 := _guard(Plan.BEAM)-Z*.097
	var c := Vector3(-Plan.BEAM,0.,Plan.BACK)
	var d := Vector3(Plan.BEAM,0.,Plan.BACK)
	grid([[a,b1],[c,d]],"tread",-1.)
	var bottom := -Y*Plan.FOOT
	grid([[a-bottom,b1-bottom],[a,b1]],"stone",-1.)
	grid([[c-bottom,a-bottom],[c,a]],"chestnut",-1.)
	grid([[b1-bottom,d-bottom],[b1,d]],"chestnut",-1.)
	beam(a-Y*.148,b1-Y*.148,.276,.203,"bronzite")
	beam(a+Y*.034,b1+Y*.034,.092,.202,"copper")
	for h: float in HANDS:
		var p := _guard(h*(Plan.BEAM-.123))
		beam(p+Y*.115,Vector3(p.x,.115,Plan.GATE),.275,.183,"chestnut",X)
	var last := Vector3.ZERO
	for x: float in [-9.57,-7.56,-5.31,-3.65,-1.881,1.221,3.12,4.847,7.465,9.618]:
		var p := _guard(x)
		rod(p,p+Y*.854,.061,"bronzite",7,.052)
		rod(p,p+Y*.217,.124,"copper",7,.092)
		rod(p+Y*.821,p+Y*.919,.081,"brass",7,.057)
		if x== -5.31 or x==3.12 or x==9.618:
			lamp(p+Y*.916,.084)
		if last!=Vector3.ZERO:
			if x in [1.221,7.465,-1.881]:
				chain(last+Y*.796,p+Y*.796,.185,.02,"bronzite")
			else:
				rod(last+Y*.842,p+Y*.842,.041,"brass",6)
				rod(last+Y*.447,p+Y*.447,.023,"steel",5)
		last = p
	_mark(Plan.POINTS.door,Z)
	_mark(Plan.POINTS.station,-X)
	_mark(Plan.POINTS.clue,-Z)
	_mark(Plan.POINTS.vista,-Z)
	# Flushed copper edging, inlaid beside the walk.
	for x: float in [-3.715,3.715]:
		var path := PackedVector3Array([Vector3(x,.009,7.741),Vector3(x,.009,4.22),
				Vector3(1.98*signf(x),.009,2.53),Vector3(1.98*signf(x),.009,-.223)])
		bent(path,.48,.024,"copper",5)
	# Falsework and side boards tie the timber floor to the open cut.
	for h: float in HANDS:
		for i in 6:
			var q := Vector3(h*9.788,.562,-3.55+i*2.266)
			beam(q-Y*.589,q+Y*1.112,.243,.277,"bronzite")
			beam(q-Y*.128,q+Y*.135,.31,.31,"copper")
		for j in 3:
			beam(Vector3(h*9.877,.177+j*.633,-4.104),
					Vector3(h*9.877,.177+j*.633,8.91),.221,.204,"elder",X)

func portal() -> void:
	var origin := Z*Plan.GATE
	for hand: float in HANDS:
		var h := X*hand
		var pillar := origin+h*3.615
		panel(pillar+Y*2.616,Vector3(.978,5.263,.881),"pool",.174)
		for y: float in [.38,4.954]:
			slab(pillar+Y*y,Vector3(1.274,.739,1.16),"stone",.117)
			slab(pillar+Y*(y+.271),Vector3(1.353,.089,1.145),"copper",.056)
		for side: float in HANDS:
			var rim_p := pillar+Z*side*.492
			rod(rim_p+Y*.571,rim_p+Y*4.938,.144,"copper",9)
			for level: float in [1.,2.86,4.35]: collar(rim_p+Y*level,Y,.144)
			panel(pillar+Z*side*.607+Y*2.173,Vector3(.512,1.241,.229),"depth",.11)
			tide_sign(pillar+Z*side*.743+Y*2.173,.874)
		var bulkhead := origin+h*6.849
		panel(bulkhead+Y*2.475,Vector3(5.921,4.956,.733),"stone")
		for i in 7:
			var plank := bulkhead+X*(i-3)*.827-Z*.432
			panel(plank+Y*2.473,Vector3(.791,4.934,.162),"chestnut" if i%2 else "elder")
		for y: float in [.62,3.781,5.046]:
			beam(pillar-Z*.486+Y*y,pillar-Z*.486+h*6.32+Y*y,.238,.231,"depth")
		for i in 2:
			var foot := pillar-Z*.627+h*(1.022+2.832*i)
			beam(foot+Y*.685,foot+Y*3.821+h*2.199,.186,.183,"brass")
			lamp(foot+Y*.728,.171)
	# The wide arch stays above the third-person boom even at the threshold.
	var crest := origin+Y*5.295
	panel(crest,Vector3(9.136,.59,1.033),"chestnut")
	for side: float in HANDS:
		var path := PackedVector3Array()
		for i in 17:
			var a := PI*i/16.
			var p := crest+Z*side*.519+X*(3.72*cos(a))+Y*(1.524*sin(a))
			path.append(p)
			if i%2==0 and i>0 and i<16:
				beam(p,Vector3(p.x,5.248,p.z),.107,.105,"brass")
		tube(path,.189,"copper",false,7)
		var p := crest+Z*side*.613+Y*.706
		rod(p-Z*.151,p+Z*.151,.849,"pool",18)
		wheel_rim(p+Z*side*.161,.795,.079,"brass")
		tide_sign(p+Z*side*.201,1.171,"warm")
	# Recessed return gate with an offset cage of bars and a sunlit header.
	var far := Vector3(0.,2.686,Plan.BACK+.076)
	panel(far,Vector3(8.325,5.383,.212),"depth")
	for side: float in HANDS:
		var leaf := far+X*side*1.68-Z*.115
		panel(leaf,Vector3(3.27,5.263,.147),"pool",.099)
		panel(leaf+Y*.318-Z*.104,Vector3(2.831,3.689,.096),"keel",.173)
		for j in 9:
			var p := leaf+Z*-.21+X*(j-4)*.312
			rod(p-Y*1.587,p+Y*2.22,.047,"brass",6)
	panel(far+Y*2.353-Z*.173,Vector3(5.827,.206,.208),"diffuser",.089)

func tackle() -> void:
	# The wet shift's drying rack, helmets and cable spools.
	slab(Y*.162,Vector3(4.357,.326,1.55),"stone")
	for h: float in HANDS:
		var post := X*(h*1.917)-Z*.45
		beam(post,post+Y*3.563,.174,.211,"chestnut")
		beam(post+Y*2.656,post+Y*3.414+Z*.981,.133,.127,"brass")
		lamp(post+Y*1.268+Z*.181,.138)
	box(Y*3.591,Vector3(4.566,.211,1.875),"sea",.0,.0,Basis(X,.118))
	rod(Vector3(-2.11,2.879,-.142),Vector3(2.11,2.879,-.142),.047,"brass",7)
	slab(Y*.971,Vector3(3.923,.138,1.423),"elder")
	for h: float in HANDS:
		beam(X*h*1.59,X*h*1.59+Y*.933,.245,1.173,"depth")
	for i in 3:
		var p := Vector3(i*1.123-1.091,2.372,-.144)
		var coat := "pool" if i==0 else ("leather" if i==1 else "twill")
		rod(p+Y*.318,p+Y*.53,.046,"brass",5)
		panel(p-Y*.23,Vector3(.626,1.273,.21),coat,.132)
		for h: float in HANDS:
			beam(p+Y*.231+X*h*.214,p-Y*.534+X*h*.496,.169,.178,coat)
			beam(p+Y*.287+X*h*.261,p+Y*.137+Z*.133,.124,.137,"age")
		panel(p-Y*.542+Z*.107,Vector3(.584,.087,.039),"pearl",.009)
		panel(p-Y*.27+Z*.114,Vector3(.028,1.019,.032),"brass")
		var hat := p-Y*1.306+Z*.457
		rod(hat,hat+Y*.037,.278,"brass",9)
		rod(hat+Y*.037,hat+Y*.251,.231,"honey",10,.144)
		rod(hat+Y*.151+Z*.166,hat+Y*.151+Z*.254,.074,"diffuser",7)
		var coil := Vector3(p.x,.621,.248)
		rod(coil-Z*.42,coil+Z*.42,.261,"bronzite",9)
		for j in 4: wheel_rim(coil+Z*j*.128,.267,.054,"tan",11)
