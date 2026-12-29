# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A rolled strip of ship plating. The outside trusses carry the overhang,
## leaving the entire inside and both lateral exits clear for the suit.
const K = preload("bay.gd")
const Plan = preload("layout.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var k: K


func build(bay: K) -> MeshInstance3D:
	k = bay
	_runway()
	_bend()
	_landing()
	_downhill()
	return _winch()


func _runway() -> void:
	var start: Vector3 = Plan.POINTS.start
	var mat: Vector3 = Plan.POINTS.catch_mat
	k.pad(mat+Y*.009,Vector3(5.2,.026,3.18),.4,K.DARK,K.CLOTH)
	for i in 5:
		k.pad(mat+Vector3((i-2)*1.02,.022,0),Vector3(.99,.026,3.06),.08,
				K.LAGOON if i%2 == 0 else K.TEAL,K.CLOTH)
	k.hoop(mat+Y*.039,Y,.69,.09,.006,K.LINEN,K.CLOTH)
	k.wear(mat+Y*.041,5,K.PLATE)
	# Keep the approach from the west and the tutor's pocket in bare earth.
	k.pad(Vector3(31.8,6.005,13),Vector3(13.9,.018,3.78),.43,K.RUBBER,K.CLOTH)
	for i in 12:
		var p := Vector3(25.45+i*1.15,6.016,13)
		k.pad(p,Vector3(1.121,.016,3.56),.089,K.INDIGO if i < 7 else K.TEAL,K.CLOTH)
		for side: float in K.SIDES:
			k.box(p+Vector3(0,.013,1.52*side),Vector3(1.09,.007,.074),K.LINEN,K.CLOTH)
		if i >= 3:
			k.arrow(p+Y*.016,X,Z,.63,K.FLARE if i < 7 else K.FOAM)
	k.hoop(start+Y*.033,Y,1.27,.148,.01,K.GOLD,K.ENAMEL,24)
	k.hoop(start+Y*.032,Y,.96,.037,.008,K.FOAM,K.LIT,24)
	k.arrow(start+Y*.039,X,Z,.63,K.LINEN)
	for x: float in [26.4,29.2,34.4,37.2]:
		k.wear(Vector3(x,6.038,13.28),6,K.PLATE)
	k.flush()


func _bend() -> void:
	var back := Plan.CENTER+X*Plan.RADIUS
	# The same endpoints that locate the pilot give the inward face of
	# every solid chord. No broad collision box closes the hollow of the U.
	for i in Plan.PANELS:
		var a := Plan.boot_frame(Plan.RUN+Plan.ARC*i/Plan.PANELS).origin
		var b := Plan.boot_frame(Plan.RUN+Plan.ARC*(i+1)/Plan.PANELS).origin
		var axes := K.span(a,b)
		var length := a.distance_to(b)
		var p := (a+b)*.5
		var mid := p-axes.y*.15
		var size := Vector3(length,.3,Plan.HALF_WIDTH*2.)
		k.box(mid,size,K.TEAL if i != 5 else K.CU,K.ENAMEL,axes)
		k.solid(mid,size,axes)
		for side: float in K.SIDES:
			var rail := mid+Z*side*1.98
			k.box(rail,Vector3(length+.096,.36,.165),K.GOLD,K.METAL,axes)
			k.box(p+axes.y*.006+Z*side*1.51,Vector3(length-.04,.012,.069),K.FOAM,K.LIT,axes)
		k.use(K.CARVING)
		if i%3 == 1:
			k.arrow(p+axes.y*.01,axes.x,Z,.56,K.LINEN)
		k.box(p+axes.y*.003-axes.x*(length*.41),Vector3(.028,.008,3.45),K.PLATE,K.CLOTH,axes)
		k.use(K.FRAME)
		# Pairs keep the camera hulls tight at the changing pitch.
		if i%2:
			k.seal()
	var overhang: float = Plan.CENTER.x-Plan.POINTS.anchor.x
	var deck := Vector3(Plan.CENTER.x-overhang*.5,10.775,13)
	var beam_size := Vector3(overhang,.55,4.)
	k.box(deck,beam_size,K.INDIGO,K.ENAMEL)
	k.solid(deck,beam_size)
	for i in 5:
		var p := Vector3(33.575+i*1.15,10.498,13)
		k.box(p,Vector3(1.117,.009,3.62),K.TEAL,K.ENAMEL)
		k.arrow(p-Y*.012,-X if i >= 3 else -Z,Z if i >= 3 else X,.66,K.FOAM)
	for side: float in K.SIDES:
		k.box(deck+Z*1.989*side,Vector3(5.73,.196,.133),K.GOLD,K.METAL)
		k.box(deck+Z*2.056*side,Vector3(5.72,.065,.027),K.FOAM,K.LIT)
	k.seal()
	for side: float in K.SIDES:
		var foot := Vector3(42.1,6,13+side*2.22)
		var hub := back+Vector3(.35,0,side*2.22)
		var shoulder := Vector3(38.16,11.14,foot.z)
		k.pad(foot+Y*.165,Vector3(1.87,.33,1.15),.25,K.PLATE,K.METAL)
		k.beam(foot+X*.37,hub,.64,.54,K.INDIGO,K.ENAMEL)
		k.beam(foot-X*.5,hub-.74*Y,.18,.44,K.GOLD,K.METAL)
		k.rod(hub-.34*Z,hub+.34*Z,.438,K.CU,K.METAL,-1.,12)
		k.rod(hub-.379*Z,hub+.379*Z,.25,K.DARK)
		k.beam(hub,shoulder,.27,.36,K.INDIGO,K.ENAMEL)
		k.rod(hub+Y*.14,shoulder+Y*.456,.061,K.CU)
		k.solid(foot+Vector3(-.34,1.17,0),Vector3(1.58,2.34,.81))
		k.seal()
		var tip := Vector3(33.5,11.26,foot.z)
		k.beam(shoulder,tip,.38,.36,K.CU,K.METAL)
		k.beam(shoulder-Y*.56,shoulder+Y*1.04,.23,.38,K.TEAL,K.ENAMEL)
		k.rod(shoulder+Y*.86,tip,.045,K.BEAM)
		k.drum(shoulder+Y*1.016,.22,.24,K.FLARE,K.LIT)
		k.seal()


func _winch() -> MeshInstance3D:
	var p: Vector3 = Plan.POINTS.anchor
	k.rod(p,p+X*.37,.355,K.DARK,K.METAL,.6,16)
	k.rod(p-X*.007,p+X*.012,.156,K.FLARE,K.LIT,-1.,12)
	k.hoop(p+X*.185,X,.584,.094,.328,K.GOLD,K.METAL,20)
	for side: float in K.SIDES:
		k.beam(p+Vector3(.15,.22,side*.48),p+Vector3(.5,.47,side*2.21),.196,.2,K.CU)
		k.box(p+Vector3(.029,0,side*.94),Vector3(.071,.16,.612),K.FOAM,K.LIT)
	k.solid(p+X*.204,Vector3(.408,1.12,1.12))
	k.seal()
	k.begin_part()
	k.hoop(Vector3.ZERO,X,.461,.081,.05,K.TEAL,K.ENAMEL)
	for i in 3:
		var rot := Basis(X,TAU*i/3.)
		k.box(rot.y*.396,Vector3(.06,.128,.192),K.FOAM,K.LIT,rot)
	return k.finish_part("Pawl",p-X*.012,45.)


func _landing() -> void:
	var p: Vector3 = Plan.POINTS.landing
	k.pad(p-1.86*Y,Vector3(3.55,.28,3.55),.27,K.PLATE,K.METAL)
	k.pad(p-Y*1.05,Vector3(3.24,1.56,3.24),.28,K.TEAL,K.ENAMEL)
	for side: float in K.SIDES:
		for cross: float in K.SIDES:
			var shaft := p+Vector3(side*1.37,0,cross*1.37)
			k.rod(shaft-Y*1.87,shaft-Y*.2,.213,K.GOLD,K.METAL,.14)
			k.drum(shaft-Y*.68,.183,.26,K.DARK)
		k.box(p+Z*1.621*side-Y*1.14,Vector3(1.53,.563,.047),K.INDIGO,K.ENAMEL)
		for i in 5:
			k.box(p+Z*1.661*side+Vector3((i-2)*.24,-1.14,0),Vector3(.118,.34,.061),
					K.FOAM if i == 2 else K.CU,K.LIT if i == 2 else K.METAL,Basis(Z,-.27))
	var width := Plan.LAND_HALF*2.
	k.pad(p-.159*Y,Vector3(width,.318,width),.17,K.DARK,K.CLOTH)
	k.solid(p-Y,Vector3(width,2.,width))
	k.hoop(p+Y*.006,Y,1.58,.194,.012,K.FLARE,K.ENAMEL,28)
	k.hoop(p+Y*.006,Y,1.29,.063,.012,K.FOAM,K.LIT,24)
	for i in 4:
		var dir := X.rotated(Y,PI*.5*i)
		k.arrow(p+Y*.012+dir*.82,-dir,dir.cross(Y),.324,K.LINEN)
	k.wear(p+Y*.012,6,K.PLATE)
	k.seal()


func _downhill() -> void:
	var foot: Vector3 = Plan.POINTS.ramp_foot
	var top: Vector3 = Plan.POINTS.landing-X*Plan.LAND_HALF
	var axis := K.span(foot,top)
	var width := 2.4
	var span_z := Z*width*.5
	# A closed wedge avoids trapping an upright player below the incline.
	var corners := PackedVector3Array()
	for side: float in K.SIDES:
		var a := foot+span_z*side
		var b := top+span_z*side
		var c := b-Y*2.
		corners.append(a-foot)
		corners.append(b-foot)
		corners.append(c-foot)
		if side > 0.:
			k.face(a,c,b,b,K.INDIGO,K.ENAMEL)
		else:
			k.face(a,b,c,c,K.INDIGO,K.ENAMEL)
		k.beam(a,b,.048,.125,K.GOLD,K.METAL)
		k.beam(b,b-Y*2.,.124,.124,K.CU,K.METAL)
		k.beam(a,b-Y*2.,.072,.104,K.PLATE,K.METAL)
	k.face(foot+span_z,top+span_z,top-span_z,foot-span_z,K.OAK,K.WOOD)
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	var slide := CollisionShape3D.new()
	slide.name = "ReturnSlope"
	slide.shape = shape
	slide.position = foot-k.root.position
	k.body.add_child(slide)
	for i in 15:
		var p := foot.lerp(top,(i+.5)/15.)
		k.box(p+axis.y*.005,Vector3(.045,.013,width-.06),K.BEAM,K.WOOD,axis)
		if i%4 == 1:
			k.arrow(p+axis.y*.017,-axis.x,Z,.464,K.LINEN)
	k.flush()
	for i in 5:
		var low := foot.lerp(top,i/5.)-span_z
		var high := foot.lerp(top,(i+1)/5.)+span_z
		low.y = foot.y
		k.hulls.append(AABB(low,high-low).grow(.06))
	# A painted dogleg back to start. No bollards along the pedestrian route.
	for i in 4:
		k.arrow(Vector3(23.3+.54*i,6.013,6.2+1.54*i),Z,X,.353,K.TEAL)
	k.flush()
