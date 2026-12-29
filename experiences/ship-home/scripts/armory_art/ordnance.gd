# SPDX-License-Identifier: GPL-3.0-or-later
extends "workshop.gd"
## Keel Works. Station values run from the palm towards the muzzle.
## Sights and both hands share this datum with the moving assemblies.
const STATIONS := {
	# height, muzzle, fore-hand, back of receiver, length of stock
	"pistol":[.078,.167,.051,-.058,0.],
	"revolver":[.084,.271,.056,-.049,0.],
	"smg":[.073,.311,.17,-.086,.207],
	"carbine":[.073,.434,.201,-.093,.231],
	"rifle":[.083,.565,.237,-.104,.253],
	"shotgun":[.079,.616,.245,-.098,.25],
	"lmg":[.092,.54,.243,-.129,.268],
	"marksman":[.082,.663,.256,-.116,.265],
	"sniper":[.089,.802,.267,-.135,.284]
}
var height: float
var muzzle: float
var rest: float
var rear: float


func make() -> void:
	var row: Array = STATIONS[sku]
	height = row[0]
	muzzle = row[1]
	rest = row[2]
	rear = row[3]
	datums()
	if closed:
		holster()
	if case_only:
		return
	pistol_grip()
	if sku in SHORT:
		_sidearm()
	else:
		_long_arm(row[4])
	instruments()
	_mechanism()


func datums() -> void:
	var small := sku in SHORT
	marks.Tip = p(muzzle,height)
	marks.Edge = p(muzzle-.022,height-.014)
	marks.Support = p(.019,-.014,-.024) if small else p(rest,height-.056)
	if small:
		var thick := .079 if sku in ["gravity","ion","revolver"] else .058
		suspension(p(.032,height),p(muzzle*.78,height),thick-.025,thick+.022)
	else:
		var depth := .137 if sku=="lmg" else .094
		suspension(p(rear*.76,height),p(rest,height),.034,depth)


func holster() -> void:
	var small := sku in SHORT
	var front := muzzle+.017 if small else rest+.064
	var rear_lip := .012 if small else rest-.054
	var s := absf(marks.Mount.x)-.029 if small else .061
	var bottom := height - (.101 if small else .074)
	var top := height + (.072 if small else .06)
	# Gusset across the nose, side cheeks, rolled welt and press studs.
	for side: float in [-1.,1.]:
		plate([rear_lip,bottom+.024, rear_lip+.043,bottom, front-.014,bottom+.012,
			front,top-.013,front-.024,top,rear_lip+.039,top-.004,
			rear_lip+.017,height+.024],.011,LEATHER,.002,s*side,CORD)
		plate([rear_lip+.032,bottom+.024,front-.023,bottom+.028,front-.017,
			height+.011,rear_lip+.041,height+.031],.004,PAINT,.001,(s+.006)*side)
		for f: float in [front-.031,rear_lip+.051]:
			pin(p(f,height-.007,(s+.009)*side),.005,.005)
	block(p(front-.004,(bottom+top)*.5),Vector3(2.*s,.141 if small else .103,.012),LEATHER)
	block(p((front+rear_lip)*.5,bottom+.015),Vector3(s*2.,.009,front-rear_lip-.039),LEATHER)
	if case_only:
		cartouche(p((front+rear_lip)*.5,height-.037,s+.009),.052)


func pistol_grip() -> void:
	var wheel := sku == "revolver"
	var wood := wheel or sku in ["marksman","shotgun","crossbow"]
	var angle := .3 if sku=="pulse" else .21
	var base := -.054 * angle
	if wheel:
		plate([-.052,-.064,-.024,-.005,-.024,.047,.028,.053,.023,.016,
			-.003,-.06,-.022,-.078],.041,GUN,.005)
	else:
		plate([base-.026,-.065,base+.025,-.065,.039,.037,.028,height,
			-.023,height,-.028,.014],.041,GUN,.004)
	for side: float in [-1.,1.]:
		var x: float = side*.021
		var mat := BONE if grip=="inlay" else (WOOD if wood else LEATHER)
		plate([base-.025,-.057,base+.018,-.055,.023,.011,.017,.033,-.016,.028,
			-.026,-.021],.007,mat,.002,x)
		if grip=="wrap":
			for i in 5:
				var y := -.048+i*.014
				var f := y*angle
				plate([f-.022,y+.006,f+.017,y-.006,f+.019,y+.004,
					f-.022,y+.015],.004,CORD,.001,x*1.21)
		elif grip=="inlay":
			plate([-.019,-.036,-.014,-.005,.009,.01,.001,-.021],.002,JADE,.0005,x*1.2)
		else:
			for i in 3:
				var y := -.029+i*.012
				rod(p(-.02,y+.005,x*1.17),p(.009,y-.004,x*1.17),.0015,
					CORD if wood else RUBBER,5)
	pin(p(base,-.046),.052,.004)
	pin(p(0,.019),.052,.004,IRON)
	block(p(base,-.063),Vector3(.046,.012,.05),BRASS if wheel else IRON)
	block(p(base,-.056),Vector3(.05,.006,.049),PAINT,.001)
	# Leave the trigger well open, including in profile.
	sweep(PackedVector3Array([p(.016,.003),p(.034,-.001),p(.062,.002),p(.071,.014),
		p(.07,.039),p(.06,.05)]),.0045,GUN,7)
	sweep(PackedVector3Array([p(.042,.043),p(.037,.025),p(.04,.015),
		p(.048,.012)]),.004,BRASS,6,.002)
	if "balance" in mods:
		block(p(base,-.075),Vector3(.057,.02,.064),COPPER,.004)
		pin(p(base,-.075),.061,.006,BRASS)


func _sidearm() -> void:
	var wheel := sku=="revolver"
	if wheel:
		plate([-.045,.028,-.058,.087,-.029,.108,.044,.106,
			.049,.031,.028,.021],.044,IRON,.004,0.,BRASS)
		plate([.019,.093,.132,.095,.153,.114,.057,.118,.011,.109],.032,GUN,.002)
		plate([.002,.046,.036,.014,.104,.01,.151,.04,.137,.057,.116,.037,.058,.034],
			.033,STEEL,.003)
		barrel(.128,.022,.237)
		block(p(.193,.057),Vector3(.032,.029,.135),PAINT)
		rod(p(.123,.039),p(.237,.039),.008,BRASS,8)
		block(p(.149,.077),Vector3(.054,.072,.045),GUN,.005)
		block(p(.25,.111),Vector3(.009,.019,.021),BRASS)
		pin(p(.018,.075),.048,.009)
		cartouche(p(.194,.053,.016),.073)
	else:
		plate([-.054,.052,-.029,.028,.014,.025,.032,.034,.123,.037,
			.147,.051,.147,.072,-.05,.072],.049,GUN,.004,0.,IRON)
		barrel(.072,.015,.146)
		pin(p(.007,.044),.055,.006)
		cartouche(p(.081,.052,.0245),.061)
	if "sight" in mods:
		sight(-.01,.114,.065)


func barrel(start: float, radius: float, collar: float) -> void:
	rod(p(start,height),p(collar+.003,height),radius,GUN,12)
	tube(p(collar,height),marks.Tip,radius*1.22,radius*.61,IRON,12)
	tube(p(collar-.004,height),p(collar+.005,height),radius*1.34,radius*.92,BRASS,12)
	rod(p(collar+.002,height),p(collar+.0035,height),radius*.8,INK,10)


func _stock(length: float) -> void:
	if sku in ["smg","carbine","sniper","rail","beam"]:
		var low := -.015 if sku=="smg" else -.041
		for s: float in [-1.,1.]:
			var x := s*.018
			sweep(PackedVector3Array([p(rear+.022,height+.011,x),
				p(-length+.014,height,x),p(-length,.036,x),p(-length,low,x),
				p(rear+.003,height-.018,x)]),.008 if sku=="smg" else .011,IRON)
		if sku!="smg":
			plate([-length,.059,-length+.026,.117,rear+.009,.111,
				rear+.01,.081],.055,PAINT,.005)
	else:
		var wood := sku in ["shotgun","marksman","crossbow"]
		plate([rear+.03,height+.024,-length+.014,height+.015,-length,.011,
			-length,-.041,-length+.026,-.04,rear-.008,.026,rear+.047,.036],
			.054,WOOD if wood else SEA,.007,0.,IRON)
		for s: float in [-1.,1.]:
			plate([-length+.022,.063,-length+.031,.023,rear-.021,.052,
				rear+.001,.077],.005,LEATHER if wood else PAINT,.001,s*.027)
	block(p(-length,.028),Vector3(.057,.101 if sku=="smg" else .145,.025),RUBBER,.006)
	block(p(-length+.015,.028),Vector3(.059,.094 if sku=="smg" else .134,.01),PAINT)
	pin(p(-length,.061),.061,.007)


func sight(f: float, y: float, length: float) -> void:
	var long := length > .12
	var r := .021 if long else .014
	var center := y+r+.014
	var front := f+length*.5
	var back := f-length*.5
	block(p(f,y),Vector3(.029,.017,length*.69),INK)
	for at: float in [f-length*.23,f+length*.23]:
		block(p(at,y+.013),Vector3(.034,.029,.015),IRON)
		tube(p(at-.006,center),p(at+.006,center),r+.004,r*.82,BRASS,12)
	rod(p(back,center),p(front,center),r,GUN,12)
	for s: float in [-1.,1.]:
		var a := p(f+s*length*.33,center)
		var b := p(f+s*length*.61,center)
		tube(a,b,r*1.03,r*.79,INK,12,1.37)
		rod(b+Vector3.BACK*s*.009,b+Vector3.BACK*s*.004,r*1.13,GLASS,12)
	if long:
		rod(p(f,center),p(f,center+.034),.014,IRON,10,.018,.002)
		pin(p(f,center),.059,.013,IRON)
	rig["sight"] = p(back-length*.11,center)


func _long_arm(length: float) -> void:
	_stock(length)
	var heavy := sku=="lmg"
	var wood := sku in ["shotgun","marksman"]
	var h := height
	var width := .081 if heavy else .059
	var end := .168 if heavy else .144
	plate([rear,h+.022,rear+.022,h+.043,end-.017,h+.039,end,h+.012,
		end,h-.038,.079,h-.059,.028,h-.046,rear+.021,h-.035,rear,h-.013],
		width,SEA if sku=="carbine" else GUN,.006,0.,IRON)
	for s: float in [-1.,1.]:
		plate([rear+.011,h-.009,rear+.028,h+.027,.009,h+.026,
			.022,h-.014,rear+.044,h-.022],.006,WOOD if wood else PAINT,.002,s*width*.51)
	pin(p(rear+.038,h-.002),width+.011,.007)
	cartouche(p(.076,h+.02,width*.5),.084)
	if sku=="lmg":
		block(p(.189,h),Vector3(.128,.129,.106),IRON,.013)
		rod(p(.212,h),p(.256,h),.083,GUN,12,.07,.007)
		for s: float in [-1.,1.]:
			sweep(PackedVector3Array([p(-.049,h+.032,s*.023),p(-.017,h+.11,s*.023),
				p(.105,h+.11,s*.023),p(.134,h+.034,s*.023)]),.011,BRASS,8)
		block(p(.043,h+.109),Vector3(.059,.025,.127),RUBBER)
		rod(p(.208,.034),p(.219,-.099),.022,LEATHER,10,.024,.003)
		marks.Support = p(.214,-.027)
	elif sku=="shotgun":
		barrel(.116,.021,.586)
		rod(p(.119,.039),p(.494,.039),.015,IRON,12,.016,.002)
		block(p(.457,.055),Vector3(.047,.073,.018),GUN)
		rod(p(.584,.093),p(.584,.11),.005,BRASS,8)
		marks.Support = p(rest,.032)
	else:
		var front := {"smg":.232,"carbine":.337,"rifle":.38,"marksman":.396,"sniper":.484}
		var stop: float = front[sku]
		var r := .018 if sku=="sniper" else .013
		var collar := muzzle-(.087 if sku=="sniper" else .047)
		barrel(.13,r,collar)
		plate([.131,h-.028,.161,h-.05,stop-.03,h-.046,stop,h-.012,
			stop-.012,h+.025,.143,h+.026],.055,WOOD if wood else PAINT,.006,0.,IRON)
		var vents := clampi(roundi((stop-.165)/.029),2,10)
		for i in vents:
			var f := .158+i*.027
			if not wood:
				block(p(f,h+.004),Vector3(.057,.019,.014),INK,.003)
			else:
				tube(p(f,h),p(f+.007,h),.034,.027,LEATHER,10)
		for f: float in [.143,stop-.039]:
			tube(p(f,h),p(f+.014,h),.04,.029,GUN,10,1.,1.09)
		rod(p(.134,h+.024),p(stop-.015,h+.024),.009,IRON,8)
		if sku=="rifle":
			plate([-.036,h+.029,-.01,h+.082,.14,h+.082,.174,h+.026,
				.149,h+.026,.124,h+.062,.004,h+.062,-.008,h+.029],.026,INK)
			plate([stop-.037,h,stop,h+.075,stop+.013,h+.075,stop+.019,h],.017,IRON)
		if sku=="sniper":
			for i in 3:
				block(p(collar+.014+.026*i,h),Vector3(.063,.054,.012),IRON)
			_bipod(stop-.079)
		elif sku=="carbine":
			block(p(.245,h-.052),Vector3(.047,.022,.083),LEATHER)
			sweep(PackedVector3Array([p(.174,h-.032),p(.168,h-.093),
				p(.214,h-.107),p(.293,h-.034)]),.008,GUN)
		elif sku=="smg":
			hoop(p(.214,h+.034),Vector3.FORWARD,.018,.004,INK)
	if sku in ["sniper","marksman"] or "sight" in mods:
		var zoom := .241 if sku=="sniper" else (.166 if sku=="marksman" else .089)
		var base := h+(.122 if heavy else (.079 if sku=="rifle" else .043))
		sight(.037,base,zoom*(1.26 if "sight" in mods else 1.))
	elif sku!="shotgun" and not heavy:
		block(p(-.056,h+.042),Vector3(.035,.017,.025),IRON)
	if "sink" in mods:
		cooler(.175,h)


func _bipod(at: float) -> void:
	for s: float in [-1.,1.]:
		var a := p(at,height-.024,.026*s)
		var b := p(at+.08,-.109,.098*s)
		rod(a,b,.01,INK,8)
		rod(a,a.lerp(b,.48),.015,IRON,8)
		block(b,Vector3(.043,.017,.04),RUBBER)
	pin(p(at,height-.023),.087,.014)


func cooler(f: float, y: float, radius := .043) -> void:
	for s: float in [-1.,1.]:
		var x := s*radius
		block(p(f,y,x*.85),Vector3(.019,.043,.081),INK)
		for i in 5:
			var pt := f-.029+i*.015
			block(p(pt,y,x),Vector3(.018,.064,.007),COPPER,.0015)
		rod(p(f-.046,y-.02,x),p(f+.044,y-.02,x),.005,BRASS,7)


# Rear-facing sight glass. Scaling the fill from its left stop does not require
# duplicating the material or baking one receiver per ammunition count.
func instruments(field := false) -> void:
	var center := p(rear-.006,height)
	var width := .042 if sku!="pulse" else .052
	var frame_width := width+.011
	block(center,Vector3(frame_width,.032,.015),INK,.003)
	block(center+p(-.008,0.),Vector3(width+.003,.019,.003),RUBBER,.0006)
	for i in 5:
		block(center+p(-.008,.012,width*(i*.25-.5)),Vector3(.002,.004,.002),BONE,0.)
	var origin := center+p(-.010,.002,-width*.5)
	part("Reserve",origin)
	block(origin+Vector3.RIGHT*width*.5,Vector3(width,.007,.0025),AMBER if field else BONE,.0006)
	part("Thermal",origin+Vector3.DOWN*.007)
	block(pivot+Vector3.RIGHT*width*.5,Vector3(width,.003,.0026),OXBLOOD,0.)


func _mechanism() -> void:
	match sku:
		"pistol":
			part("Slide",p(.032,height))
			plate([-.06,.069,-.058,.091,-.039,.109,.119,.109,.148,.094,.148,.066],
				.048,PAINT,.004,0.,STEEL)
			for i in 5:
				var f := -.042+i*.01
				plate([f,.075,f+.007,.099,f+.012,.099,f+.005,.075],.05,GUN,.0008)
			block(p(.073,.094),Vector3(.05,.016,.044),INK)
			block(p(.134,.113),Vector3(.006,.011,.012),BRASS)
			for s: float in [-1.,1.]:
				block(p(-.036,.112,s*.013),Vector3(.012,.013,.015),INK)
			part("Magazine",p(-.012,-.066))
			plate([-.031,-.066,.005,-.066,.023,.011,-.012,.011],.023,IRON)
			block(p(-.013,-.072),Vector3(.044,.012,.048),RUBBER)
		"revolver":
			part("Cylinder",p(.081,.057))
			rod(p(.043,.057),p(.12,.057),.044,GUN,18,.044,.003)
			for i in 6:
				var spoke := Vector3.UP.rotated(Vector3.FORWARD,i*TAU/6.)
				var hole := Vector3.UP*.057+spoke*.027
				rod(hole+p(.04,0),hole+p(.044,0),.011,BRASS,9)
				rod(hole+p(.039,0),hole+p(.041,0),.005,COPPER,7)
				tube(hole+p(.119,0),hole+p(.123,0),.011,.007,STEEL,9)
				rod(spoke*.039+p(.058,.057),spoke*.039+p(.105,.057),.008,IRON,7)
			for f: float in [.048,.107]:
				tube(p(f,.057),p(f+.005,.057),.045,.042,BRASS,18)
			part("Hammer",p(-.017,.087))
			plate([-.025,.069,-.01,.094,-.039,.13,-.069,.136,-.067,.121,-.045,.115],
				.014,GUN,.002)
			pin(p(-.017,.087),.051,.008)
		"shotgun":
			part("Pump",p(rest,.034))
			plate([.17,.041,.17,.018,.194,.001,.303,.001,.324,.02,.319,.053,.19,.058],
				.061,WOOD,.006,0.,LEATHER)
			for i in 7:
				var f := .199+i*.016
				block(p(f,.026),Vector3(.064,.046,.007),LEATHER,.001)
			part("Shell",p(.061,.026))
			rod(p(.026,.026),p(.091,.026),.014,OXBLOOD,9)
			rod(p(.022,.026),p(.038,.026),.0145,BRASS,9)
		"lmg":
			part("Rotor",p(.29,height))
			for i in 4:
				var radial := Vector3.RIGHT.rotated(Vector3.FORWARD,i*TAU/4.)*.037
				rod(p(.236,height)+radial,p(.478,height)+radial,.015,IRON,10)
				tube(p(.473,height)+radial,p(muzzle,height)+radial,.018,.009,GUN,10)
			for f: float in [.28,.424,.49]:
				tube(p(f,height),p(f+.019,height),.065,.051,BRASS if f<.32 else GUN,12)
				rod(p(f,height),p(f+.008,height),.055,GUN,12)
			rig["bore"] = Vector3.RIGHT*.037
			marks.Tip += rig.bore
			part("Magazine",p(.083,-.04))
			rod(p(.083,-.04,-.07),p(.083,-.04,.07),.091,GUN,14,.091,.006)
			for s: float in [-1.,1.]:
				hoop(p(.083,-.04,s*.07),Vector3.RIGHT,.071,.006,BRASS)
				rod(p(.083,-.04,s*.068),p(.083,-.04,s*.074),.046,PAINT,10)
			pin(p(.083,-.04),.162,.012)
		_:
			part("Magazine",p(.099,.034))
			var end := -.081
			if sku=="smg":
				end = -.154
			elif sku=="rifle":
				end = -.147
			elif sku in ["sniper","marksman"]:
				end = -.051
			var toe := .163 if sku=="rifle" else (.067 if sku=="smg" else .113)
			var w := .021 if sku=="smg" else .034
			plate([.099-w,.04,.099+w,.04,.111+w,end*.44,toe+w,end+.007,toe-w,end,
				.111-w,end*.44],.043,GUN,.004,0.,IRON)
			block(p(toe,end),Vector3(.047,.014,w*2.+.005),RUBBER)
			for s: float in [-1.,1.]:
				sweep(PackedVector3Array([p(.097,.026,s*.022),p(.109,end*.44,s*.022),
					p(toe,end+.014,s*.022)]),.003,IRON,5)
			part("Bolt",p(.015,height))
			block(p(.021,height-.006,.031),Vector3(.008,.025,.071),STEEL)
			rod(p(.006,height,.029),p(-.018,height-.012,.068),.006,GUN,8)
			rod(p(-.018,height-.012,.06),p(-.018,height-.012,.084),.012,BRASS,9,.014,.003)
