# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabric.gd"
## One flat bed. Only the collector at the back rises. Directional inlays
## cross at different depths, with a brass rose at the busy junctions.
const PAVERS := [Color("bfae94"),Color("c8b79d"),Color("bcad96"),Color("ccbca1")]
const ARBOURS := [
	# XZ centre, half sizes, height of the fruit tree, planting angle.
	[-30.,-34.7,2.9,2.1,5.1,.3], [-15.,-34.7,2.4,2.1,4.1,2.6],
	[-52.8,-32.3,2.6,2.8,5.9,1.2], [-52.9,-70.2,2.42,6.9,6.8,-.5],
	[-32.,-62.8,3.45,2.1,4.3,1.7], [-28.1,-74.,3.35,6.3,7.1,-1.2],
	[-16.2,-76.5,1.98,3.3,4.8,2.9], [23.9,-44.,2.48,8.6,5.5,.7],
	[24.7,-69.,2.12,5.7,5.8,3.9], [4.1,-78.,1.84,2.9,3.7,1.9],
	[-48.7,-93.,1.95,4.21,4.4,1.4], [22.1,-91.,2.3,4.6,5.8,-.9]]
const ROSES := [
	Vector2(-21,-30.75),Vector2(-21,-40),Vector2(-21,-54),Vector2(-21,-83),
	Vector2(-53,-40),Vector2(-42,-54),Vector2(-42,-83),Vector2(14,-30.75),
	Vector2(-6,-57),Vector2(14,-57),Vector2(-6,-83),Vector2(14,-83)]

func build(kit: K, lot: Rect2) -> void:
	start(kit)
	_bed(lot)
	# The large south distributor belongs to Paving. Keep its crown in
	# sight; the inset of the axial walk starts after its northern edge.
	_lane(-21,-85.5,-28.42,4.66,false,true)
	_lane(-53,-56,-38,3.4)
	_lane(-42,-85,-52,3.9)
	_lane(14,-85,-29,3.8)
	_lane(-6,-85,-55,3.9)
	_lane(6,-58,-39,2.98)
	_lane(-30.75,-22.5,16,3.15,true)
	_lane(-40,-55,7.45,4.,true)
	_lane(-54,-55,-19,3.85,true)
	_lane(-57,-23,16,3.85,true)
	_lane(-83,-46,19,3.72,true)
	for side: float in K.SIDES:
		var end := -44.5 if side < 0. else 17.5
		_lane(end,-94,-83,3.66)
		_lane(-92,end-1.84 if side < 0. else 14.,-41. if side < 0. else end+1.84,4.,true)
	for point: Vector2 in ROSES:
		_rose(Vector3(point.x,0.,point.y))
	k.place()
	k.seal()
	_pool()
	_lamps()

func grove(kit: K, west: bool) -> void:
	start(kit)
	# Keep per-grove boxes so neither the elevated walk nor the forecourt
	# is treated as one massive flight obstacle.
	for i in ARBOURS.size():
		if (ARBOURS[i][0] < -21.) == west:
			_arbour(ARBOURS[i],i)

func _bed(lot: Rect2) -> void:
	var middle := lot.get_center()
	var at := Vector3(middle.x,0,middle.y)
	var slab := Vector3(lot.size.x,.48,lot.size.y)
	k.solid(at-Y*.24,slab)
	k.box(at-Y*.26,slab,JADE,K.ENAMEL)
	k.box(at-Y*.097,Vector3(slab.x-.012,.167,slab.z-.012),K.ROCK,K.STONE)
	var stride := lot.size/Vector2(23,21)
	for row in 21:
		for col in 23:
			var p := lot.position+Vector2(col+.5,row+.5)*stride
			var dye: Color = PAVERS[(row*7+col*5+row*col)%4]
			mat(Vector3(p.x,-.003,p.y),stride.x-.023,stride.y-.023,dye,K.STONE)

func _lane(axis: float, lo: float, hi: float, width: float, east := false, main := false) -> void:
	var mid := (hi+lo)*.5
	var run := hi-lo
	var p := Vector3(axis,0.,mid)
	k.place(Vector3(mid,.008,axis) if east else p,PI*.5 if east else 0.)
	var cut := ceili(run/1.53)
	var wood := not east and not main
	var dye := Color("dca36a") if wood else (Color("eed8ad") if main else Color("dbbf96"))
	mat(Y*.0004,width,run,TEAL,K.ENAMEL)
	for j in cut:
		var z := run*((j+.5)/cut-.5)
		var tint := dye.darkened(float((j*7)%4)*.032)
		mat(Vector3(0,.002,z),width-.39,run/cut-.013,tint,K.WOOD if wood else K.TILE)
	for sign_x: float in K.SIDES:
		var x := sign_x*(width*.5-.089)
		mat(Vector3(x,.003,0),.072,run,BRONZE,K.METAL)
		for i in range(0,cut,3):
			var z := run*((i+.5)/cut-.5)
			mat(Vector3(x,.005,z),.087,.74,MINT if main else GLOW,K.LIT)
	k.place()

# Thin mosaic only. No cylinder collision seams between the paving courses.
func _rose(at: Vector3) -> void:
	var large := at.x == -21
	var radius := 2.37 if large else 1.69
	var p := at+Y*.017
	for i in 12:
		var a := X.rotated(Y,TAU*i/12.)
		var b := X.rotated(Y,TAU*(i+1)/12.)
		k.face(p+a*radius,p+b*radius,p+b*(radius-.18),p+a*(radius-.18),JADE,K.ENAMEL)
		k.face(p+a*(radius-.18),p+b*(radius-.18),p+b*.237,p+a*.237,
				IVORY if i%2 else k.plaster,K.TILE)
		k.face(p+a*.237,p+b*.237,p,p,MINT if large else GLOW,K.LIT)
		var spoke := p+Y*.004
		var length := radius*(.82 if i%3 == 1 else .52)
		k.face(spoke+a*.24,spoke+(a+b)*.5*length,spoke+b*.24,spoke+b*.24,
				k.paint if i%3 == 1 else BRONZE,K.METAL)

func _arbour(row: Array, index: int) -> void:
	var p := Vector3(row[0],0.,row[1])
	var half := Vector2(row[2],row[3])
	var yaw: float = row[5]
	var blossom := CORAL if index%3 else ICE
	cushion_bed(p,half,IVORY if index%2 else k.paint,GLOW)
	tree(p+Y*.48,row[4],yaw,blossom)
	for side: float in K.SIDES:
		var q := p+Z*side*(half.y-.77)
		if half.y > 4.:
			preload("../city_gardens/botany_street.gd").underplant(k,q+Y*.48,1.57,yaw+side,MALACHITE,10)
			preload("../city_gardens/botany_street.gd").underplant(k,q+Y*.63,.98,side,LIME)
		k.use(K.CARVING)
		for i in 4:
			var foot := q+X*(half.x-.65)*(i-1.5)*.64+Y*.48
			preload("../city_gardens/botany_street.gd").underplant(k,foot,.51+.13*(i%2),yaw-i,K.MOSS,5)
		k.use(K.FRAME)
	# A pair of low wooden sitting ledges on the garden side of the paths.
	if index in [0,1,4,5,6,7,11]:
		var side := 1. if index in [0,4,5] else -1.
		k.place(p+X*side*(half.x+.213),PI*.5*side)
		k.use(K.CARVING)
		home.bench(Vector3.ZERO,minf(half.y*1.42,3.35),PLUM if index%2 else TEAL)
		k.use(K.FRAME)
		k.place()
	k.seal()

# Reclaimed condensate feeds the three night-blooming cups. The water
# meets the rim below its lip. Large leaves silhouette against the windows.
func _pool() -> void:
	var at := Vector3(-13,0,-51.1)
	casting(at,[
		[4.3,2.61,-1.,0.,JADE,K.ENAMEL],
		[4.8,3.12,-1.,.38,IVORY,K.ENAMEL],
		[4.78,3.1,-1.,.63,BRONZE,K.METAL],
		[4.41,2.76,-1.,.67,LAKE,K.GLASS]],4)
	form(at,DECK,[
		[4.73,3.044,-1.,.62,PEARL,K.ENAMEL],
		[4.69,3.0,-1.,.71,IVORY,K.ENAMEL],
		[4.31,2.64,-1.,.73,JADE,K.ENAMEL],
		[4.32,2.65,-1.,.64,BRONZE,K.METAL]],4,RIM)
	for i in 3:
		var ray := X.rotated(Y,TAU*i/3.+.37)
		var foot := at+Y*.66+ray*.32
		var head := at+ray*(1.21+i*.33)+Y*(4.7-i*1.32)
		pipe(PackedVector3Array([foot,foot.lerp(head,.28)-ray*.41,head-Y*.74,head]),
				.115,BRONZE,K.METAL,6)
		spray(head,1.44-i*.16,i*.86,MALACHITE,8)
		spray(head+Y*.09,1.-i*.09,i*.51,IVORY,7)
		k.drum(head+Y*.37,.26,.68,GLOW,K.LIT,.135,8)
		var elbow := head-Y*.53
		k.solid(elbow,Vector3(.58,2.38,.58))
		k.use(K.CARVING)
		k.hoop(at+Y*.684+ray*1.35,Y,.69,.036,.012,ICE,K.GLASS,16)
		k.use(K.FRAME)
	k.seal()

func _lamps() -> void:
	for point: Vector2 in [Vector2(-24.5,-29),Vector2(-17.5,-29),
			Vector2(-24,-45),Vector2(-18,-45),Vector2(-24,-61),Vector2(-18,-61),
			Vector2(-46,-57),Vector2(-49,-43.5),Vector2(10.4,-33.6),
			Vector2(17.6,-54),Vector2(10.6,-60.3),Vector2(-24,-81)]:
		bollard(Vector3(point.x,0,point.y),1.29,GLOW if point.x < 0. else MINT)
	k.seal()
