# SPDX-License-Identifier: GPL-3.0-or-later
extends "workshop.gd"
## Keel Works protection, Spindle Weavers' flexible weapons and throwing ring.
func make() -> void:
	match sku:
		"bracers","gauntlets":
			_cuffs()
		"shield":
			_shield()
		"chakram":
			_rim()
		"whip","chain":
			_line()


func _cuffs() -> void:
	var gauntlet := sku == "gauntlets"
	var s := -1. if left else 1.
	var length := .164 if gauntlet else .247
	marks.Tip = p(.093,.005) if gauntlet else p(-.057,.052)
	marks.Edge = p(.064,.048) if gauntlet else p(-.171,.066)
	marks.Support = p(-.119,0.)
	suspension(p(-.073,0.),p(-length+.012,0.),.054,.086)
	if case_only:
		return
	# Keep the forearm hollow, including the rolled edges.
	tube(p(-.05,0.),p(-length,0.),.046,.039,LEATHER,12,1.31,.89)
	for i in 3:
		var t := i*.5
		var z := lerpf(.061,length-.013,t)
		var r := .049+t*.013
		tube(p(-z+.009,0.),p(-z-.009,0.),r+.004,r-.005,
			BRASS if i!=1 else SEA,12,1.01,.9)
	if grip == "wrap":
		var path := PackedVector3Array()
		for i in 51:
			var t := i*.02
			var r := .048+.014*t
			path.append(p(-lerpf(.075,length-.017,t),sin(t*TAU*5.)*r*.89,cos(t*TAU*5.)*r))
		sweep(path,.0032,CORD,5)
	else:
		for i in 3:
			var a := .068 + i*(length-.072)/3.
			var b := a+(length-.072)*.43
			plate([-a,.027,-a-.014,.05+i*.006,-b,.061+i*.005,-b,.012,-a,.009],
				.043,PAINT if i==1 else GUN,.004,s*.032,BRASS)
			pin(p(-a-.014,.04+i*.005,s*.032),.05,.006)
	if gauntlet:
		tube(p(-.065,0.),p(-.011,.003),.046,.039,GUN,10,1.14,.87)
		plate([-.066,.018,-.047,.048,.027,.062,.067,.039,.048,.021],
			.094,PAINT,.006,0.,BRASS)
		for i in 4:
			var x := s*(-.038+i*.025)
			var y := .032 - absf(i-1.5)*.006
			var f := .071 - absf(i-1.5)*.005
			block(p(f,y,x),Vector3(.023,.046,.052),BONE,.005)
			block(p(f-.004,y-.03,x),Vector3(.022,.022,.04),IRON,.004)
			rod(p(f+.019,y,x),p(f+.025,y,x),.008,BRASS,6)
		plate([-.04,.019,-.018,.034,.045,.021,.05,-.01,.015,-.024],
			.031,LEATHER,.006,-.047*s)
	else:
		# The swept rib protects the ulna. Its keel sits outside the elbow cuff.
		plate([-.044,.034,-.097,.072,-.24,.088,-.28,.06,-.19,.044],
			.046,STEEL,.005,.014*s,BRASS)
		block(p(-.158,.064,.043*s),Vector3(.017,.019,.114),JADE)
	cartouche(p(-.112,-.006,.057),.072)
	if "balance" in mods:
		tube(p(-length+.014,0.),p(-length-.016,0.),.07,.058,COPPER,12,1.,.93)
	if "guard" in mods:
		plate([-.031,.047,-.066,.091,-.15,.084,-.182,.046],
			.119,SEA,.007,0.,BRASS)


func _shield() -> void:
	marks.Tip = p(.157,0.)
	marks.Edge = p(.081,-.327)
	marks.Support = p(-.007,.102)
	suspension(p(.07,-.126),p(.07,.135),.033,.125,Vector3.FORWARD)
	if case_only:
		return
	var outline := [Vector2(0,.324),Vector2(.195,.275),Vector2(.251,.15),
		Vector2(.221,-.078),Vector2(.149,-.213),Vector2(0,-.327),
		Vector2(-.149,-.213),Vector2(-.221,-.078),Vector2(-.251,.15),Vector2(-.195,.275)]
	var back := PackedVector3Array()
	var rim := PackedVector3Array()
	var trim := PackedVector3Array()
	var inner := PackedVector3Array()
	var boss := PackedVector3Array()
	for v in outline:
		back.append(p(.056,v.y,v.x))
		rim.append(p(.08,v.y,v.x))
		trim.append(p(.089,v.y*.92,v.x*.92))
		inner.append(p(.093,v.y*.87,v.x*.87))
		boss.append(p(.125,v.y*.27,v.x*.27))
	cap(back,p(.072,0.),WOOD,true)
	join(back,rim,INK)
	join(rim,trim,BRASS)
	join(trim,inner,IRON)
	for i in outline.size():
		var j := (i+1)%outline.size()
		face(inner[i],inner[j],boss[j],SEA if i%2 else PAINT,boss[i])
		var stud := rim[i].lerp(trim[i],.53)
		rod(stud+Vector3.BACK*.002,stud+Vector3.FORWARD*.006,.007,STEEL,8)
		if i%2 == 0:
			rod(boss[i],inner[i],.005,BRASS,7,.003)
	cap(boss,p(.127,0.),GUN)
	rod(p(.106,0.),p(.142,0.),.081,BRASS,12,.064,.005)
	rod(p(.142,0.),p(.157,0.),.056,JADE,10,.045)
	handle(p(0,-.076),p(0,.076))
	for y: float in [-.081,.081]:
		rod(p(-.01,y),p(.073,y),.018,GUN)
	if "guard" in mods:
		for i in outline.size():
			rod(rim[i],rim[(i+1)%outline.size()],.017,IRON,7)
	if "balance" in mods:
		hoop(p(.121,0.),Vector3.FORWARD,.095,.012,COPPER)
	frame = Transform3D(Basis(Vector3.UP,PI*.5),Vector3.ZERO)
	cartouche(Vector3(.157,0.,0.),.068)
	tag.at = frame * tag.at
	frame = Transform3D.IDENTITY


func _rim() -> void:
	marks.Tip = p(0,.198)
	marks.Edge = p(.198,0.)
	marks.Support = p(0,-.073)
	suspension(p(0,-.154),p(0,.154),.019,.048)
	if case_only:
		return
	var normal := Vector3.RIGHT
	var lo := circle(-normal*.011,axis(normal),.142,40)
	var hi := circle(normal*.011,axis(normal),.142,40)
	var a := circle(-normal*.009,axis(normal),.174,40)
	var b := circle(normal*.009,axis(normal),.174,40)
	var rim := circle(Vector3.ZERO,axis(normal),.198,40)
	join(hi,lo,GUN)
	join(lo,a,DAMASK)
	join(a,rim,HONED)
	join(rim,b,HONED)
	join(b,hi,DAMASK)
	hoop(Vector3.ZERO,normal,.14,.009,BRASS,1.,32)
	handle(p(0,-.078),p(0,.078),.016)
	for s: float in [-1.,1.]:
		plate([-.025,.07*s,.025,.07*s,.066,.143*s,0,.165*s,-.066,.143*s],
			.024,JADE,.003,0.,BRASS)
		pin(p(0,.13*s),.036,.011)
	for i in 8:
		var point := Vector3.UP.rotated(normal,(i+.5)*TAU/8.)*.154
		pin(point,.026,.006,COPPER)
	if "balance" in mods:
		hoop(Vector3.ZERO,normal,.127,.008,COPPER)
	if "guard" in mods:
		sweep(PackedVector3Array([p(0,.08),p(.07,.061),p(.083,0.),p(.07,-.061),p(0,-.08)]),.009,PAINT)
	cartouche(p(.155,0.,.011),.057,true)


func _line() -> void:
	var chain := sku=="chain"
	var start := p(0,.168)
	marks.Support = p(0,-.085)
	marks.Tip = start
	marks.Edge = start
	suspension(p(0,-.064),p(0,.126),.021,.085)
	if case_only:
		return
	handle(p(0,-.095),p(0,.079),.019,WOOD)
	rod(p(0,-.095),p(0,-.132),.025,BRASS,10,.032,.004)
	rod(p(0,.079),p(0,.153),.035,SEA if chain else LEATHER,10,.024,.004)
	for y: float in [.091,.129,.143]:
		rod(p(0,y),p(0,y+.008),.036 if y<.1 else .03,BRASS,10)
	hoop(p(0,.166),Vector3.RIGHT,.025,.005,IRON)
	cartouche(p(0,.112,.032),.049,true)
	if "guard" in mods:
		hoop(p(0,.077),Vector3.UP,.064,.008,PAINT)
	if "balance" in mods:
		rod(p(0,-.126),p(0,-.17),.036,COPPER,10,.026,.004)
	# One instanced double-link or tapered leather section, no joint nodes.
	rig["anchor"] = start
	rig["count"] = 24 if chain else 32
	rig["pitch"] = .106 if chain else .072
	rig["stored"] = mounted
	part("Links")
	if chain:
		hoop(p(0,.0265),Vector3.RIGHT,.034,.0056,STEEL,.49,12,5)
		hoop(p(0,.0795),Vector3.BACK,.0167,.0056,BRASS,2.035,12,5)
	else:
		rod(p(0,-.002),p(0,.074),.010,LEATHER,8,.0095)
		rod(p(0,0.),p(0,.008),.0115,CORD,8)
	part("Hook")
	if chain:
		hoop(p(0,0.),Vector3.RIGHT,.024,.005,BRASS)
		plate([-.014,.014,-.047,.093,-.013,.22,.025,.263,.015,.17,.07,.11,
			.094,.029,.037,.067,.021,.023],.027,DAMASK,.006,0.,HONED)
		pin(p(.004,.085),.033,.017,JADE)
		rig["point"] = p(.025,.263)
		rig["cut"] = p(.07,.11)
	else:
		rod(Vector3.ZERO,p(0,.039),.009,BRASS,7,.005)
		sweep(PackedVector3Array([p(0,.032),p(.009,.067),p(-.004,.112),p(0,.164)]),
			.005,CORD,6,.0018)
		rig["point"] = p(0,.164)
		rig["cut"] = p(-.004,.112)
