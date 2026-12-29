# SPDX-License-Identifier: GPL-3.0-or-later
extends "workshop.gd"
## Rusk's forged sections. Each row is height, forward offset, breadth,
## half-thickness. The blade and its case use the same centre line.
const LINES := {
	"sword":[[.074,0.,.058,.009],[.135,0.,.072,.010],[.18,0.,.060,.009],
		[.435,0.,.052,.008],[.571,0.,.061,.007],[.65,0.,.039,.006],[.733,0.,.002,.001]],
	"sabre":[[.075,0.,.052,.009],[.18,.008,.046,.008],[.35,.005,.041,.007],
		[.485,-.012,.045,.007],[.604,-.042,.058,.007],[.697,-.081,.065,.006],
		[.762,-.118,.044,.005],[.818,-.17,.002,.001]],
	"rapier":[[.068,0.,.036,.009],[.15,0.,.026,.008],[.24,0.,.021,.007],
		[.67,0.,.014,.005],[.84,0.,.009,.0035],[.932,0.,.001,.0006]],
	"katana":[[.072,0.,.043,.008],[.235,.004,.043,.007],[.432,-.001,.041,.007],
		[.60,-.014,.040,.006],[.745,-.033,.037,.005],[.78,-.039,.034,.005],
		[.811,-.064,.0015,.0008]],
	"greatsword":[[.082,0.,.075,.015],[.158,0.,.081,.014],[.219,0.,.053,.012],
		[.264,0.,.134,.012],[.32,0.,.092,.012],[.624,0.,.081,.011],
		[.943,0.,.066,.008],[1.039,0.,.048,.006],[1.124,0.,.002,.001]],
	"twins":[[.072,0.,.069,.01],[.158,.017,.06,.009],[.27,.012,.052,.008],
		[.382,-.018,.08,.007],[.447,-.034,.086,.007],[.51,-.027,.055,.006],
		[.583,.012,.002,.001]],
	"daggers":[[.067,0.,.059,.011],[.095,0.,.066,.010],[.15,0.,.039,.009],
		[.231,.012,.052,.007],[.276,.023,.033,.005],[.345,.044,.002,.001]],
	"spear":[[.965,0.,.035,.014],[1.057,0.,.05,.013],[1.119,0.,.096,.011],
		[1.18,0.,.076,.009],[1.264,0.,.034,.006],[1.375,0.,.002,.001]],
	"glaive":[[.803,0.,.044,.013],[.893,.013,.087,.012],[.977,.017,.066,.011],
		[1.074,.013,.096,.010],[1.169,-.008,.132,.010],[1.227,-.043,.115,.008],
		[1.291,-.099,.069,.006],[1.333,-.16,.002,.001]],
	"halberd":[[.948,0.,.042,.014],[1.11,0.,.05,.012],[1.172,0.,.076,.01],
		[1.238,0.,.038,.008],[1.335,0.,.002,.001]]
}
const DOUBLE := [[.0,-.5],[.69,-.33],[1.,-.14],[.65,0.],[1.,.14],[.69,.33],
	[0.,.5],[-.69,.33],[-1.,.14],[-.65,0.],[-1.,-.14],[-.69,-.33]]
const SINGLE := [[-.62,-.5],[.62,-.5],[1.,-.31],[.96,.09],[.65,.31],
	[0.,.5],[-.65,.31],[-.96,.09],[-1.,-.31]]


func make() -> void:
	if sku in BLADES:
		_sword()
	else:
		_pole()


func _steel(rows: Array) -> void:
	var one := sku in ["sabre","katana","glaive","twins"]
	var outline: Array = SINGLE if one else DOUBLE
	var trim := [IRON,STEEL,DAMASK,STEEL,HONED,HONED,STEEL,DAMASK,STEEL] if one else [
		HONED,DAMASK,IRON,GUN,DAMASK,HONED,HONED,DAMASK,GUN,IRON,DAMASK,HONED]
	var last := PackedVector3Array()
	for row in rows:
		var section := PackedVector3Array()
		for point in outline:
			section.append(p(row[1]+row[2]*point[1],row[0],row[3]*point[0]))
		if last.is_empty():
			cap(section,p(row[1],row[0]),GUN,true)
		else:
			for i in section.size():
				var j := (i+1)%section.size()
				face(last[i],last[j],section[j],trim[i],section[i])
		last = section
	var top: Array = rows[-1]
	cap(last,p(top[1],top[0]),HONED)


func _sample(rows: Array, h: float) -> Vector3:
	for i in range(1, rows.size()):
		var a: Array = rows[i-1]
		var b: Array = rows[i]
		if h <= b[0]:
			var t := clampf(inverse_lerp(a[0],b[0],h),0.,1.)
			return Vector3(lerpf(a[1],b[1],t),lerpf(a[2],b[2],t),lerpf(a[3],b[3],t))
	return Vector3(rows[-1][1],rows[-1][2],rows[-1][3])


func _case_loop(rows: Array, h: float, extra: float) -> PackedVector3Array:
	var cut := _sample(rows,h)
	var thick := maxf(.005,cut.z) + extra
	var wide := maxf(.012,cut.y*.5) + extra
	var rim := PackedVector3Array()
	for v: Vector2 in [Vector2(-.64,-1),Vector2(.64,-1),Vector2(1,-.72),Vector2(1,.72),
			Vector2(.64,1),Vector2(-.64,1),Vector2(-1,.72),Vector2(-1,-.72)]:
		rim.append(p(cut.x+wide*v.y,h,thick*v.x))
	return rim


func _scabbard(rows: Array) -> void:
	var high: float = rows[-1][0]
	var low := .089
	var steps := PackedFloat32Array([low])
	for row in rows:
		if row[0] > low+.001:
			steps.append(row[0])
	steps.append(high+.014)
	var trim := LEATHER if sheath == "sling" else SEA
	var last := _case_loop(rows,low,.008)
	var cavity := _case_loop(rows,low,.002)
	join(cavity,last,BRASS)
	for i in range(1,steps.size()):
		var next := _case_loop(rows,steps[i],.008)
		var inside := _case_loop(rows,steps[i],.002)
		for j in 8:
			var k := (j+1)%8
			face(last[j],last[k],next[k],PAINT if j in [0,4] else trim,next[j])
		join(inside,cavity,INK)
		cavity = inside
		last = next
	var end := p(rows[-1][1],high+.014)
	cap(last,end,BRASS)
	cap(cavity,end,INK,true)
	for h: float in [low,.152,lerpf(low,high,.64),high-.027]:
		var start := _case_loop(rows,h,.011)
		var stop := _case_loop(rows,h+.011,.011)
		join(_case_loop(rows,h,.007),start,BRASS)
		join(start,stop,BRASS)
		join(stop,_case_loop(rows,h+.011,.007),COPPER)
	var cut := _sample(rows,.132)
	cartouche(p(cut.x,.131,cut.z+.008),.04,true)


func _sword() -> void:
	var rows: Array = LINES[sku]
	var end: Array = rows[-1]
	var h: float = end[0]
	var center := _sample(rows,h*.76)
	var length := .078
	if sku == "greatsword":
		length = .265
	elif sku == "katana":
		length = .175
	marks.Tip = p(end[1],h)
	marks.Edge = p(center.x+center.y*.5,h*.76)
	marks.Support = p(0,-.145 if length>.11 else -.058)
	var low := _sample(rows,.157)
	var high := _sample(rows,h*.68)
	suspension(p(low.x,.157),p(high.x,h*.68),.019,.084 if sku=="rapier" else .052)
	if closed:
		_scabbard(rows)
	else:
		_steel(rows)
	if case_only:
		return
	handle(p(0,-length),p(0,.054),.0185,WOOD if sku=="katana" else LEATHER)
	rod(p(0,-length+.002),p(0,-length-.026),.024,BRASS,10,.032,.003)
	rod(p(0,-length-.026),p(0,-length-.04),.027,JADE if sku=="twins" else PAINT,10,.016)
	if "balance" in mods:
		rod(p(0,-length-.035),p(0,-length-.076),.034,COPPER,8,.026,.005)
		pin(p(0,-length-.055),.067,.008)
	_guard()
	if not closed:
		var base := _sample(rows,.114)
		cartouche(p(base.x,.116,base.z),.054,true)
	if sku in ["katana","twins","greatsword"]:
		hoop(p(0,-length-.043),Vector3.RIGHT,.013,.003,BRASS)
		tail(p(0,-length-.055),.12 if sku!="greatsword" else .185)


func _guard() -> void:
	rod(p(0,.051),p(0,.089),.027,GUN,10,.033,.003)
	match sku:
		"sword","greatsword":
			var long := sku == "greatsword"
			var d := .199 if long else .137
			plate([-d,.042,-d*.91,.08,-.036,.095,0,.117,.036,.095,
				d*.91,.08,d,.042,d*.77,.044,.04,.058,0,.034,-.04,.058,-d*.77,.044],
				.044,GUN,.006,0.,BRASS)
			for s: float in [-1.,1.]:
				pin(p(d*.895*s,.062),.052,.011)
				rod(p(.035*s,.079,.022),p(d*.77*s,.065,.022),.003,BRASS,6)
			pin(p(0,.074),.07,.019,JADE if long else OXBLOOD)
		"sabre":
			sweep(PackedVector3Array([p(-.085,.105),p(-.077,.073),p(.03,.065),p(.078,.055),
				p(.092,.016),p(.081,-.046),p(.05,-.082),p(0,-.095)]),.012,BRASS,9,.007)
			for s: float in [-1.,1.]:
				sweep(PackedVector3Array([p(.013,.066),p(.048,.026,s*.033),
					p(.055,-.022,s*.036),p(.033,-.067,s*.021),p(0,-.089)]),.005,COPPER)
			pin(p(-.076,.089),.028,.01)
		"rapier":
			tube(p(0,.051),p(0,.093),.069,.063,BRASS,18,.48)
			hoop(p(0,.051),Vector3.UP,.067,.004,STEEL)
			rod(p(-.136,.073),p(.136,.073),.0065,STEEL,9)
			for s: float in [-1.,1.]:
				sweep(PackedVector3Array([p(.038,.076,s*.036),p(.074,.024,s*.047),
					p(.075,-.032,s*.028),p(.054,-.065),p(0,-.089)]),.0048,BRASS)
				hoop(p(s*.105,.064),Vector3.RIGHT,.027,.004,BRASS,.94,14)
		"katana":
			rod(p(0,.055),p(0,.069),.059,GUN,18,.058,.002)
			hoop(p(0,.062),Vector3.UP,.057,.004,BRASS,1.,20)
			for i in 6:
				var at := Vector3(.043,0,0).rotated(Vector3.UP,i*TAU/6.)
				rod(at+p(0,.054),at+p(0,.07),.007,COPPER,6)
			plate([-.03,.069,.03,.069,.021,.094,-.023,.094],.025,BRASS)
		"twins":
			plate([-.119,.129,-.072,.07,.069,.047,.104,-.006,.091,.064,
				-.04,.096],.037,JADE,.004,0.,BRASS)
			pin(p(-.015,.073),.065,.013)
		"daggers":
			plate([-.088,.091,-.08,.051,-.035,.062,.02,.042,.079,.076,
				.06,.09,0,.074,-.051,.085],.038,IRON,.004,0.,BRASS)
			hoop(p(0,-.123),Vector3.RIGHT,.021,.006,BRASS)
	if "guard" in mods:
		sweep(PackedVector3Array([p(.036,.07),p(.111,.04),p(.115,-.038),
			p(.066,-.073),p(.015,-.069)]),.012,PAINT,8)
		pin(p(.111,.006),.026,.006)


func tail(at: Vector3, length: float) -> void:
	part("Pennant",at)
	var last := at
	for i in range(1,6):
		var t := i*.2
		var next := at + p(length * t*.32,-length*t,.01*sin(t*TAU))
		rod(last,next,.006*(1.-t*.35),OXBLOOD,6)
		last = next
	rod(last,last+Vector3.DOWN*.01,.01,BRASS,8)
	rod(last+Vector3.DOWN*.009,last+Vector3.DOWN*.048,.008,PAINT,8,.019)


func _pole() -> void:
	var ends: Array = {
		"hammer":[-.26,.58], "axe":[-.21,.67], "spear":[-.47,1.04],
		"halberd":[-.405,1.058], "glaive":[-.4,.871], "staff":[-.642,.754],
		"scythe":[-.415,.934]
	}[sku]
	var bottom: float = ends[0]
	var top: float = ends[1]
	var heavy := sku in ["axe","hammer","halberd"]
	var r := .019 if heavy else .016
	marks.Support = p(0,.222 if heavy else .279)
	var lower := .112
	if rig.back and top>.82:
		lower = .49
	suspension(p(0,lower),p(0,top-.105),.021,.092 if sku=="hammer" else .057)
	if case_only:
		return
	rod(p(0,bottom),p(0,top),r,WOOD if sku!="staff" else SEA,12,r*.9)
	handle(p(0,-.091),p(0,.074),r+.0025)
	handle(marks.Support-Vector3.UP*.064,marks.Support+Vector3.UP*.06,r+.0015,OXBLOOD)
	for y: float in [bottom,top-.105]:
		rod(p(0,y),p(0,y+.098),r+.004,GUN,10,r+.006,.002)
		for d: float in [.004,.018,.084]:
			rod(p(0,y+d),p(0,y+d+.008),r+.007,BRASS,10)
	cartouche(p(0,bottom+.053,r+.005),.059,true)
	rod(p(0,bottom),p(0,bottom-.052),.027,IRON,8,.009,.003)
	rod(p(0,top-.142),p(0,top-.109),r+.003,PAINT,10)
	if "balance" in mods:
		rod(p(0,bottom-.013),p(0,bottom-.073),.042,COPPER,10,.027,.005)
		hoop(p(0,bottom-.03),Vector3.UP,.04,.004,BRASS)
	if "guard" in mods:
		plate([-.096,.121,-.07,.083,.065,.075,.108,.098,.071,.124,0,.103],
			.045,PAINT,.004,0.,BRASS)
		pin(p(0,.093),.055,.009)
	if sku in ["spear","glaive","halberd"]:
		var rows: Array = LINES[sku]
		_steel(rows)
		marks.Tip = p(rows[-1][1],rows[-1][0])
		var cut: Array = rows[rows.size()-3]
		marks.Edge = p(cut[1]+cut[2]*.5,cut[0])
	match sku:
		"hammer":
			# A ribbed ballast press with a broad chalk-coloured face and a
			# narrow copper drift on the far side of the through-eye.
			plate([-.155,.481,-.128,.429,.092,.442,.16,.467,.16,.578,
				.088,.613,-.101,.621,-.155,.588],.143,GUN,.013,0.,IRON)
			plate([-.102,.484,-.076,.464,.093,.475,.116,.517,.083,.58,
				-.086,.59,-.121,.551],.151,PAINT,.006)
			for f: float in [-.114,.101]:
				block(p(f,.529),Vector3(.167,.182,.019),BRASS,.005)
			rod(p(.13,.527),p(.194,.527),.116,STEEL,8,.104,.009)
			rod(p(.187,.527),p(.202,.527),.085,BONE,8,.083,.004)
			rod(p(-.13,.527),p(-.208,.527),.091,COPPER,8,.042,.005)
			pin(p(0,.527),.169,.043)
			marks.Tip = p(.202,.527)
			marks.Edge = p(.202,.58)
		"axe","halberd":
			var y := .605 if sku=="axe" else .978
			plate([-.032,y+.064,.104,y+.092,.203,y+.151,.238,y+.093,
				.253,y+.013,.243,y-.064,.195,y-.151,.145,y-.186,.14,y-.083,
				.079,y-.038,-.032,y-.046],.036,DAMASK,.007,0.,STEEL)
			# Ground wedge follows the whole crescent, including the beard.
			var curve := [p(.203,y+.151),p(.238,y+.093),p(.253,y+.013),
				p(.243,y-.064),p(.195,y-.151),p(.145,y-.186)]
			for i in range(1,curve.size()):
				var a: Vector3 = curve[i-1]
				var b: Vector3 = curve[i]
				var u := (a-p(.047,y)).normalized()*.027
				var v := (b-p(.047,y)).normalized()*.027
				for s: float in [-1.,1.]:
					var w := Vector3.RIGHT*s*.014
					if s>0:
						face(a+w,b+w,b+v,HONED,a+u)
					else:
						face(b+w,a+w,a+u,HONED,b+v)
			if sku=="halberd":
				plate([.024,y+.07,-.115,y+.056,-.209,y-.064,-.117,y-.025,
					-.038,y-.039,.025,y-.041],.032,IRON,.006,0.,HONED)
			else:
				rod(p(-.019,y),p(-.089,y),.053,GUN,8,.042,.005)
				marks.Tip = p(.28,y+.013)
			rod(p(0,y-.065),p(0,y+.087),.038,GUN,10,.04,.005)
			pin(p(0,y),.086,.015)
			pin(p(.114,y+.038),.042,.01)
			marks.Edge = p(.267,y-.066)
		"staff":
			for y: float in [bottom,top]:
				var s := signf(y)
				rod(p(0,y-.004*s),p(0,y+.054*s),.032,BONE,10,.043,.004)
				hoop(p(0,y+.045*s),Vector3.UP,.042,.005,JADE)
				rod(p(0,y+.054*s),p(0,y+.074*s),.036,BRASS,10,.022)
				for side: float in [-1.,1.]:
					var t := y-.156*s
					sweep(PackedVector3Array([p(0,t-.055*s),p(.033*side,t),
						p(.04*side,t+.051*s),p(0,t+.12*s)]),.006,PAINT)
			marks.Tip = p(0,top+.074)
			marks.Edge = p(.04,top+.049)
		"scythe":
			plate([-.11,.91,-.064,.976,.066,1.,.215,.974,.346,.916,.479,.814,
				.579,.693,.659,.524,.554,.639,.41,.75,.287,.814,.141,.853,
				-.018,.861],.031,DAMASK,.007,0.,STEEL)
			for s: float in [-1.,1.]:
				plate([-.01,.884,.144,.877,.287,.838,.421,.774,.553,.659,
					.659,.524,.554,.639,.41,.75,.287,.814,.141,.853,-.01,.861],
					.002,HONED,.0005,.015*s)
			pin(p(.014,.925),.073,.049,BRASS)
			pin(p(.142,.929),.039,.013)
			rod(p(0,.293),p(.097,.33),.015,BRASS,9)
			handle(p(.088,.32),p(.135,.413),.015,WOOD)
			marks.Support = p(.107,.366)
			marks.Tip = p(.659,.524)
			marks.Edge = p(.41,.75)
		"spear":
			for s: float in [-1.,1.]:
				plate([0,1.02,.098*s,1.07,.075*s,1.02,0,.982],.022,BRASS)
		"glaive":
			pin(p(.013,.891),.037,.014)
			hoop(p(-.061,1.142),Vector3.RIGHT,.028,.005,BRASS)
	if sku in ["scythe","spear","glaive","staff"]:
		hoop(p(-.027,top-.095),Vector3.RIGHT,.018,.003,BRASS)
		tail(p(-.042,top-.095),.194)
