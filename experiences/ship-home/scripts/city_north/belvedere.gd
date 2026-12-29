# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabric.gd"
## A continuous public walk up to the bow window over the north avenue.
## No teleport, lift script or stairs required by the pedestrian controller.
const AXIS := -92.
const HEIGHT := 3.28
const WEST := -41.
const LEFT := -21.
const RIGHT := -6.
const EAST := 14.
const CENTRE := (LEFT+RIGHT)*.5
const HALF := (RIGHT-LEFT)*.5
const EDGE := 3.13

static func rise(x: float) -> float:
	return HEIGHT*clampf(minf((x-WEST)/(LEFT-WEST),(EAST-x)/(EAST-RIGHT)),0.,1.)

func build(kit: K) -> void:
	start(kit)
	_ramp(WEST,LEFT)
	k.seal()
	_ramp(RIGHT,EAST)
	k.seal()
	_terrace()
	k.seal()

func _ramp(lo: float, hi: float) -> void:
	var a := Vector3(lo,rise(lo),0)
	var b := Vector3(hi,rise(hi),0)
	var foot := Vector3(lo,-.21,0)
	var heel := Vector3(hi,-.21,0)
	var edge := Z*EDGE
	# Make the whole retaining wedge solid, down to the district bed.
	# The two top edges lie exactly on the plateau and street sections.
	contact(PackedVector3Array([a-edge,a+edge,b-edge,b+edge,
			foot-edge,foot+edge,heel-edge,heel+edge]))
	k.face(a+edge,b+edge,b-edge,a-edge,JADE,K.ENAMEL)
	var span := b-a
	var axes := K.span(a,b)
	for j in 24:
		var p := a+span*(j+.5)/24.
		var half := span*.0203
		var z := Z*(EDGE-.254)
		var q := p+Y*.009
		k.face(q-half+z,q+half+z,q+half-z,q-half-z,
				K.HONEY if j%3 == 0 else Color("c08046"),K.WOOD)
	for side: float in K.SIDES:
		var out := edge*side
		k.face(foot+out,heel+out,b+out,a+out,TEAL,K.ENAMEL)
		var start_at := a+out
		var end := b+out
		k.beam(start_at-Y*.153,end-Y*.153,.296,.11,IVORY,K.ENAMEL)
		k.beam(start_at-Y*.379,end-Y*.379,.09,.095,BRONZE,K.METAL)
		_rail(start_at-Z*side*.086,end-Z*side*.086,8)
		k.use(K.CARVING)
		for i in 8:
			var p := start_at+span*(i+.5)/8.
			k.box(p+Vector3(0,.013,-side*.341),Vector3(.73,.024,.087),GLOW,K.LIT,axes)
			if p.y > .82:
				k.box(p+out.normalized()*.039-Y*(p.y*.5+.235),
						Vector3(.17,p.y-.42,.186),JADE,K.METAL)
		k.use(K.FRAME)

func _rail(a: Vector3, b: Vector3, posts: int) -> void:
	var normal := (b-a).cross(Y).normalized()
	var axis := K.span(a,b,normal)
	k.beam(a+Y*.94,b+Y*.94,.102,.124,WALNUT,K.WOOD,normal)
	k.beam(a+Y*.181,b+Y*.181,.241,.13,IVORY,K.ENAMEL,normal)
	k.solid((a+b)*.5+Y*.49,Vector3(a.distance_to(b),1.,.144),axis)
	k.use(K.CARVING)
	k.beam(a+Y*.824,b+Y*.824,.044,.082,GLOW,K.LIT,normal)
	for i in posts+1:
		k.box(a.lerp(b,float(i)/posts)+Y*.55,Vector3(.086,.78,.086),JADE,K.METAL)
	k.use(K.FRAME)

func _terrace() -> void:
	var p := Vector3(CENTRE,0,.75)
	casting(p,[
		[HALF-.51,3.64,1.11,-.17,JADE,K.ENAMEL],
		[HALF-.51,3.64,1.11,1.76,IVORY,K.ENAMEL],
		[HALF-.07,4.12,1.16,2.53,TEAL,K.ENAMEL],
		[HALF,4.42,1.18,2.87,k.accent,K.METAL],
		[HALF,4.42,1.18,3.08,IVORY,K.ENAMEL],
		[HALF,4.42,1.18,HEIGHT,K.OAK,K.WOOD]],2)
	# Overlap the short straight returns where the hull's rounded corners
	# meet the ends of the ramps, closing the last centimetres of the rim.
	for side: float in K.SIDES:
		var x := CENTRE+side*(HALF-.43)
		k.box(Vector3(x,HEIGHT-.131,0),Vector3(.86,.246,2.*EDGE),TEAL,K.ENAMEL)
		k.solid(Vector3(x,HEIGHT-.135,0),Vector3(.86,.27,2.*EDGE))
		var rear := Vector3(x+side*.41,HEIGHT,-EDGE+.086)
		_rail(rear,Vector3(CENTRE+side*6.3,HEIGHT,-3.56),1)
		var corner := Vector3(CENTRE+side*6.26,HEIGHT,5.)
		_rail(Vector3(rear.x,HEIGHT,EDGE-.086),corner,1)
		bollard(corner,1.46,MINT)
		var seat := Vector3(CENTRE+side*3.68,HEIGHT,-2.64)
		home.bench(seat,3.65,PLUM if side > 0. else TEAL)
		k.use(K.CARVING)
		home.planter(seat+side*X*2.35,1.48)
		k.use(K.FRAME)
	_rail(Vector3(CENTRE-6.3,HEIGHT,-3.56),Vector3(CENTRE+6.3,HEIGHT,-3.56),6)
	_rail(Vector3(CENTRE-6.26,HEIGHT,5.),Vector3(CENTRE+6.26,HEIGHT,5.),7)
	for i in 16:
		var at := Vector3(CENTRE+(i-7.5)*.904,HEIGHT+.009,.09)
		mat(at,.886,6.25,K.HONEY if i%3 else Color("c68851"),K.WOOD)
	var front := Vector3(CENTRE,HEIGHT+.012,3.92)
	mat(front,12.56,1.31,JADE,K.ENAMEL)
	for i in 15:
		var notch := front+X*(i-7)*.81+Y*.004
		mat(notch,.117,.82 if i%3 == 1 else .37,GLOW if i == 7 else BRONZE,
				K.LIT if i == 7 else K.METAL)
