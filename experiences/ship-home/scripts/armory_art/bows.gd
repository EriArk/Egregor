# SPDX-License-Identifier: GPL-3.0-or-later
extends "ordnance.gd"
## Both strings end on the actual limb tips. The loose arrow, rest and draw
## line share the origin of the projectile, independently of the camera.
func make() -> void:
	var crossbow := sku=="crossbow"
	height = .116 if crossbow else .078
	rear = -.089 if crossbow else -.021
	muzzle = .437 if crossbow else .092
	rest = .182
	if crossbow:
		datums()
		if closed:
			holster()
	else:
		suspension(p(0,-.104),p(0,.152),.025,.063)
	if case_only:
		return
	if crossbow:
		_stock(.213)
		pistol_grip()
		plate([rear,.107,rear,.054,.042,.029,.238,.032,.381,.076,
			.393,.099,.198,.107],.051,WOOD,.005,0.,LEATHER)
		for s: float in [-1.,1.]:
			rod(p(-.019,.105,s*.013),p(.407,.105,s*.013),.005,BRASS,7)
		block(p(.339,.083),Vector3(.134,.046,.052),SEA,.005)
		hoop(p(.416,.081),Vector3.UP,.054,.006,IRON,1.28)
		handle(p(.122,.018),p(.242,.018),.02,LEATHER)
		marks.Support = p(.183,.018)
		cartouche(p(.061,.064,.026),.077)
		if "sight" in mods:
			sight(-.016,.129,.089)
			for s: float in [-1.,1.]:
				block(p(-.012,.122,s*.023),Vector3(.013,.053,.024),GUN)
	else:
		handle(p(0,-.069),p(0,.056),.018,WOOD)
		plate([-.03,-.063,-.038,-.145,-.019,-.178,.027,-.168,.024,-.066],
			.04,SEA,.004,0.,BRASS)
		plate([-.024,.049,-.045,.124,-.03,.206,.021,.211,.038,.135,.024,.048],
			.018,SEA,.004,-.027,BRASS)
		block(p(0,.059),Vector3(.063,.015,.044),BONE)
		block(p(0,.178),Vector3(.057,.048,.043),WOOD)
		cartouche(p(0,-.11,.02),.068,true)
		if "sight" in mods:
			sweep(PackedVector3Array([p(0,.052,.019),p(.063,.074,.04),
				p(.059,.134,.035)]),.005,BRASS)
			hoop(p(.057,.129,.015),Vector3.FORWARD,.026,.004,GUN)
		if "balance" in mods:
			rod(p(0,-.106),p(.134,-.131),.008,IRON)
			rod(p(.121,-.129),p(.168,-.139),.022,BRASS,10,.024,.003)
	rig["height"] = height
	rig["span"] = .378 if crossbow else .547
	rig["brace"] = .246 if crossbow else -.119
	rig["draw"] = .014 if crossbow else -.422
	rig["seated"] = p(rig.draw,height)
	rig["exit"] = p(rig.draw+rig.span,height)
	marks.Tip = rig.exit
	marks.Edge = marks.Tip
	for s: float in [1.,-1.]:
		_limb(s,crossbow)
	for label: String in ["StringA","StringB"]:
		part(label)
		rod(Vector3.ZERO,Vector3.UP,.00185,LINEN,6)
	_arrow()


func _limb(s: float, crossbow: bool) -> void:
	var origin := p(.343,height,s*.045) if crossbow else p(0,.02+.16*s)
	var name_tag := "LimbA" if s>0. else "LimbB"
	part(name_tag,origin)
	# Build both limbs in the same forward/up plane, then turn the crossbow
	# limbs into the horizontal bed. The tips curl back to a reinforced nock.
	var basis := Basis(Vector3.BACK,-PI*.5) if crossbow else Basis.IDENTITY
	frame = Transform3D(basis,origin)
	var path := [[0.,0.],[.028,.09],[.017,.184],[-.025,.277],
		[-.098,.371],[-.151,.417],[-.122,.471]]
	if crossbow:
		path = [[0.,0.],[.011,.074],[-.009,.137],[-.045,.211],[-.099,.276],[-.087,.303]]
	var last := PackedVector3Array()
	for i in path.size():
		var t := float(i)/(path.size()-1)
		var f: float = path[i][0]
		var h: float = path[i][1]*s
		var r := lerpf(.016,.007,t)
		var w := lerpf(.021,.009,t)
		var ring := PackedVector3Array([p(f-r,h,-w),p(f-r,h,w),p(f+r,h,w),p(f+r,h,-w)])
		if s<0.:
			ring.reverse()
		if i==0:
			cap(ring,p(f,h),BRASS,true)
		else:
			for j in 4:
				var k := (j+1)%4
				var mat := WOOD if j%2==0 else BONE
				if i==path.size()-1:
					mat = BRASS
				face(last[j],last[k],ring[k],mat,ring[j])
		if i in [1,3]:
			block(p(f,h),Vector3(2.*w+.006,.017,2.*r+.009),PAINT)
		last = ring
	var tip := p(path[-1][0],s*path[-1][1])
	cap(last,tip,BRASS)
	pin(tip,.032,.009)
	hoop(tip,Vector3.RIGHT,.014,.003,INK,1.,12)
	rig[name_tag] = basis * tip


func _arrow() -> void:
	part("Arrow")
	var length: float = rig.span
	rod(p(0,0),p(length-.04,0),.0045,WOOD,8)
	for i in 3:
		frame = Transform3D(Basis(Vector3.FORWARD,i*TAU/3.),Vector3.ZERO)
		plate([.016,.003,.017,.019,.048,.014,.083,.003],.002,
			OXBLOOD if i==0 else BONE,.0005)
	frame = Transform3D.IDENTITY
	rod(p(length-.073,0),p(length-.036,0),.007,BRASS,8)
	if rig.head=="beacon":
		rod(p(length-.043,0),p(length-.011,0),.014,QUARTZ,10,.013,.002)
		rod(p(length-.011,0),p(length,0),.012,IRON,8,.005)
	elif rig.head=="thread":
		hoop(p(length-.033,.012),Vector3.RIGHT,.011,.003,BRASS)
		rod(p(length-.041,0),p(length,0),.012,IRON,8,.002)
	else:
		plate([length-.05,-.018,length,0,length-.05,.018,length-.04,0],
			.009,STEEL,.002,0.,HONED)
