# SPDX-License-Identifier: GPL-3.0-or-later
extends "ordnance.gd"
## Beacon Glass keeps the SDK's amber Pulse hood and the two tilted Prism
## orbits. Light is a separate, small moving core, never the housing or sight.
const EMITTERS := {
	"pulse":[.073,.164,.077,-.04],
	"prism":[.135,.124,.038,-.035],
	"needle":[.086,.304,.103,-.049],
	"ion":[.075,.265,.087,-.06],
	"gravity":[.087,.279,.089,-.068],
	"beam":[.081,.536,.202,-.093],
	"plasma":[.105,.465,.18,-.123],
	"rail":[.091,.721,.229,-.109],
	"experimental":[.09,.404,.167,-.074]
}


func make() -> void:
	var row: Array = EMITTERS[sku]
	height = row[0]
	muzzle = row[1]
	rest = row[2]
	rear = row[3]
	datums()
	if sku=="prism":
		suspension(p(-.03,.025),p(.036,.025),.052,.15)
		marks.Support = p(.026,.023,-.037)
	elif sku=="gravity":
		suspension(p(.03,height),p(.177,height),.057,.124)
	elif sku in ["experimental","plasma"]:
		suspension(p(-.045,height),p(.211,height),.04,.14)
	if closed and sku in SHORT:
		holster()
	if case_only:
		return
	if sku=="prism":
		_prism()
		return
	pistol_grip()
	match sku:
		"pulse": _pulse()
		"needle": _needle()
		"ion": _ion()
		"gravity": _gravity()
		"beam": _beam()
		"plasma": _plasma()
		"rail": _rail()
		"experimental": _spindle()
	if "sight" in mods:
		var y := height+.045 if sku in SHORT else height+.065
		sight(.012,y,.079 if sku in SHORT else .136)
	if "sink" in mods:
		cooler(.052,height,.052)
	if "lens" in mods and sku=="pulse":
		_lens(.031)
	instruments(true)
	_cell()
	_motion_parts()


func _crystal(center: Vector3, along: Vector3, length: float, radius: float,
		tint: int, sides := 6) -> void:
	var basis := axis(along)
	var mid := center-along*length*.16
	var a := circle(center-along*length*.5,basis,radius*.31,sides)
	var b := circle(mid,basis,radius,sides)
	var c := circle(center+along*length*.23,basis,radius*.78,sides)
	cap(a,center-along*length*.5,tint,true)
	join(a,b,GLASS if tint==QUARTZ else tint)
	for i in sides:
		var j := (i+1)%sides
		face(b[i],b[j],c[j],tint,c[i])
		face(c[i],c[j],center+along*length*.5,QUARTZ if i%3==1 else tint)


func _lens(radius: float) -> void:
	var target: Vector3 = marks.Tip
	tube(target+p(-.007,0),target+p(.024,0),radius,radius*.72,BRASS,14,1.16)
	rod(target,target+p(.017,0),radius*.84,GLASS,12)
	hoop(target+p(.019,0),Vector3.FORWARD,radius*.59,.0026,QUARTZ)
	marks.Tip = target+p(.024,0)


func _pulse() -> void:
	plate([rear,.051,-.025,.035,.126,.035,.156,.056,.156,.093,.119,.113,
		-.029,.113,rear,.098],.075,SEA,.007,0.,GUN)
	block(p(.051,.116),Vector3(.055,.023,.179),BONE,.005)
	block(p(.058,.127),Vector3(.014,.004,.174),INK,.001)
	block(p(.112,.074),Vector3(.081,.083,.014),COPPER)
	for s: float in [-1.,1.]:
		block(p(-.02,.124,s*.024),Vector3(.011,.025,.014),PAINT)
		for i in 6:
			var f := -.001+i*.014
			block(p(f,.081,s*.038),Vector3(.006,.036,.006),IRON,.0015)
	rod(p(.124,height),marks.Tip,.039,AMBER,12,.033,.004)
	tube(p(.153,height),marks.Tip,.037,.024,GUN,12)
	cartouche(p(.048,.053,.038),.067)


func _prism() -> void:
	# Palm cup, thumb recess and separated setting for the crystal.
	handle(p(0,-.063),p(0,.013),.016,LEATHER)
	block(p(0,.022),Vector3(.113,.026,.09),SEA,.006)
	block(p(0,.038),Vector3(.107,.009,.083),BRASS)
	cartouche(p(0,.023,.057),.063)
	for s: float in [-1.,1.]:
		block(p(-.011,.049,s*.045),Vector3(.012,.031,.019),PAINT)
		rod(p(.021,.041,s*.041),p(0,.077,s*.027),.007,BRASS,7,.004)
	rod(p(0,.039),p(0,.057),.026,INK,10,.022)
	if "sight" in mods:
		sight(-.032,.044,.064)
	if "lens" in mods:
		sweep(PackedVector3Array([p(.017,.043),p(.089,.052),p(.125,.108)]),.006,BRASS)
		_lens(.034)
	var center := p(0,.135)
	part("Flame",center)
	_crystal(center,Vector3.UP,.15,.058,QUARTZ,5)
	part("Sun",center)
	var sun := Basis.from_euler(Vector3(.7,0,.4))
	hoop(center,sun.y,.117,.007,BRASS,1.,28)
	rod(center+sun.x*.108,center+sun.x*.126,.014,BONE,8,.008)
	part("Moon",center)
	var moon := Basis.from_euler(Vector3(-.63,.5,-.54))
	hoop(center,moon.y,.117,.006,BRASS,1.,28)
	for s: float in [-1.,1.]:
		rod(center+s*moon.z*.105,center+s*moon.z*.13,.011,COPPER,8,.008)
	part("Field",center)
	hoop(center,Vector3.UP,.062,.004,FIELD,1.,18)
	_crystal(center+p(.04,0),Vector3.FORWARD,.053,.017,FIELD)


func _housing(end: float, width: float, tone: int) -> void:
	var h := height
	plate([rear,h-.012,rear+.015,.039,.033,.029,end-.024,.041,
		end,h+.022,end-.032,h+.045,rear+.022,h+.045,rear,h+.021],
		width,tone,.008,0.,IRON)
	for s: float in [-1.,1.]:
		plate([rear+.014,h-.008,rear+.026,h+.031,.061,h+.032,
			.027,h-.007],.008,PAINT,.002,s*width*.495)
	pin(p(rear+.036,h+.012),width+.014,.008)
	cartouche(p(.059,.052,width*.5),.068)


func _needle() -> void:
	_housing(.126,.056,BONE)
	# A comb of visible ampoules behind the guide, then a fine floating nose.
	for i in 5:
		var f := .027+i*.018
		rod(p(f,.124),p(f+.013,.166),.008,GLASS,7,.007)
		rod(p(f+.013,.163),p(f+.015,.171),.008,BRASS,7)
	rod(p(.083,height),p(.203,height),.025,IRON,10,.013)
	for s: float in [-1.,1.]:
		sweep(PackedVector3Array([p(.088,.098,s*.027),p(.176,.114,s*.022),
			p(.242,.09,s*.009)]),.006,COPPER,6,.0035)
	rod(p(.187,height),p(.284,height),.012,STEEL,10,.006)
	tube(p(.263,height),marks.Tip,.01,.005,INK,10,.7)
	tube(p(.151,height),p(.166,height),.024,.019,JADE,10)


func _ion() -> void:
	_housing(.123,.064,SEA)
	rod(p(.08,height),p(.22,height),.021,GLASS,12)
	for i in 5:
		var f := .104+i*.022
		hoop(p(f,height),Vector3.FORWARD,.03-i*.001,.007,COPPER,1.,14)
	for s: float in [-1.,1.]:
		plate([.093,.11,.134,.15,.228,.142,.265,.10,.232,.109,.118,.118],
			.021,BONE,.004,.022*s,BRASS)
		sweep(PackedVector3Array([p(.092,.054,s*.027),p(.144,.018,s*.027),
			p(.22,.028,s*.02),p(.26,.06,s*.014)]),.01,IRON,8,.007)
	tube(p(.197,height),p(.224,height),.026,.015,BRASS)


func _gravity() -> void:
	_housing(.126,.081,INK)
	rod(p(.088,height),p(.143,height),.065,IRON,12,.074,.005)
	hoop(p(.15,height),Vector3.FORWARD,.077,.011,BRASS)
	rod(p(.129,height),p(.169,height),.056,GLASS,12,.027)
	# Three disconnected jaws with copper registration pads at the focus.
	for i in 3:
		frame = Transform3D(Basis(Vector3.FORWARD,i*TAU/3.),p(0,height))
		plate([.093,.043,.144,.092,.211,.106,.274,.059,.279,.026,.249,.036,
			.201,.071,.156,.058,.122,.031],.039,PAINT,.005,0.,BONE)
		pin(p(.143,.071),.047,.014)
		block(p(.262,.047),Vector3(.043,.029,.022),COPPER)
	frame = Transform3D.IDENTITY


func _beam() -> void:
	_stock(.214)
	_housing(.165,.071,SEA)
	rod(p(.115,height),p(.496,height),.028,GLASS,12,.017)
	for s: float in [-1.,1.]:
		sweep(PackedVector3Array([p(.111,.103,s*.032),p(.183,.125,s*.033),
			p(.378,.135,s*.032),p(.497,.102,s*.025)]),.012,BONE,8,.009)
		sweep(PackedVector3Array([p(.12,.046,s*.028),p(.331,.042,s*.022),
			p(.478,.06,s*.013)]),.008,BRASS)
	for f: float in [.159,.299,.453]:
		tube(p(f,height),p(f+.022,height),.049,.027,IRON,12)
	tube(p(.471,height),marks.Tip,.034,.021,GUN,14,1.32)
	rod(p(.493,height),p(.528,height),.028,QUARTZ,14)
	handle(p(.144,.027),p(.269,.027),.021,LEATHER)


func _plasma() -> void:
	_housing(.174,.092,PAINT)
	plate([-.198,.153,-.134,.163,-.071,.12,-.073,.071,-.167,.012,-.209,.021],
		.067,SEA,.009)
	block(p(-.204,.082),Vector3(.081,.14,.026),RUBBER)
	rod(p(.116,height),p(.236,height),.067,GUN,12,.081,.006)
	for f: float in [.164,.218,.377]:
		hoop(p(f,height),Vector3.FORWARD,.091,.011,COPPER,1.,18)
	for i in 6:
		frame = Transform3D(Basis(Vector3.FORWARD,i*TAU/6.),p(0,height))
		plate([.196,.052,.246,.104,.33,.122,.393,.089,.428,.052,
			.358,.069,.271,.077,.23,.054],.035,BONE,.004,0.,BRASS)
	frame = Transform3D.IDENTITY
	tube(p(.366,height),marks.Tip,.083,.058,IRON,16,.77)
	rod(p(.174,.036),p(.199,-.086),.023,LEATHER,10,.026,.004)
	marks.Support = p(.185,-.031)
	_crystal(p(.304,height),Vector3.FORWARD,.171,.062,AMBER)


func _rail() -> void:
	_stock(.272)
	_housing(.181,.077,GUN)
	# The air gap between the two yokes runs to the muzzle.
	for s: float in [-1.,1.]:
		var y := height+s*.041
		plate([.137,y-.023,.606,y-.021,.721,y-.014,.699,y+.016,
			.204,y+.027,.14,y+.02],.049,IRON,.005,0.,STEEL)
		for x: float in [-1.,1.]:
			rod(p(.214,y,x*.025),p(.667,y,x*.025),.006,COPPER,7)
		for i in 6:
			block(p(.238+i*.063,y),Vector3(.064,.054,.022),SEA,.004)
	rod(p(.14,height),p(.361,height),.017,GLASS,10)
	handle(p(.171,.006),p(.295,.006),.019)
	marks.Support = p(.23,.006)
	if "sight" not in mods:
		sight(.021,.14,.131)


func _spindle() -> void:
	_housing(.121,.065,WOOD)
	# Shed overlapping shell plates, a resonator seed and a fibre return loop.
	for i in 5:
		var f := .063+i*.052
		var y := .128+sin(i*.69)*.039
		plate([f-.048,y-.041,f-.017,y+.032,f+.044,y+.074,
			f+.024,y+.016,f+.076,y-.037,f+.009,y-.024],
			.058-i*.005,BONE if i%2==0 else JADE,.005,0.,COPPER)
		pin(p(f+.009,y-.007),.069-i*.005,.009)
	for s: float in [-1.,1.]:
		sweep(PackedVector3Array([p(-.052,.086,s*.027),p(.052,.159,s*.052),
			p(.193,.202,s*.053),p(.297,.166,s*.036),p(.404,.098,s*.012)]),.008,CORD,6,.003)
		sweep(PackedVector3Array([p(.069,.054,s*.021),p(.166,.019,s*.043),
			p(.264,.004,s*.051),p(.351,.037,s*.031),p(.39,.077,s*.012)]),.014,WOOD,8,.006)
	hoop(p(.363,height),Vector3.FORWARD,.051,.007,BRASS)
	handle(p(.119,.021),p(.225,.012),.019,CORD)
	marks.Support = p(.17,.016)


func _cell() -> void:
	var short := sku in SHORT
	var at := p(-.012,-.062) if short else p(.109,.034)
	part("Cell",at)
	var end := at+Vector3.DOWN*(.021 if short else .098)
	rod(at+Vector3.UP*.036,end,.022 if short else .032,SEA,10)
	rod(end+Vector3.UP*.02,end,.024 if short else .034,AMBER,10)
	rod(end,end+Vector3.DOWN*.009,.025 if short else .035,BRASS,10)
	rig["cell_run"] = .107 if short else .164


func _motion_parts() -> void:
	var f := muzzle-.05
	match sku:
		"experimental":
			part("Spindle",p(.243,height))
			_crystal(p(.243,height),Vector3.FORWARD,.207,.053,QUARTZ,7)
			hoop(p(.258,height),Vector3(.3,.5,.7).normalized(),.071,.004,BRASS)
		"gravity":
			part("Spindle",p(.195,height))
			hoop(p(.195,height),Vector3.FORWARD,.052,.007,QUARTZ)
			for i in 3:
				var a := Vector3.UP.rotated(Vector3.FORWARD,i*TAU/3.)*.052
				rod(a+p(.186,height),a+p(.211,height),.012,BRASS,7)
		_:
			if sku=="pulse":
				f = .136
			elif sku=="rail":
				f = .475
			elif sku=="plasma":
				f = .407
			elif sku=="needle":
				f = .181
			elif sku=="ion":
				f = .205
			part("Shutter",p(f,height))
			var radius: float = {"pulse":.043,"rail":.079,"plasma":.085,
				"beam":.046,"needle":.021,"ion":.037}[sku]
			tube(p(f-.009,height),p(f+.009,height),radius,radius*.82,BRASS,12)
	var energy := HOT if sku in ["plasma","pulse"] else FIELD
	var core := p(muzzle-.006,height)
	part("Field",core)
	var size := .033 if sku in ["gravity","plasma"] else (.007 if sku=="needle" else .016)
	_crystal(core,Vector3.FORWARD,size*2.75,size,energy)
