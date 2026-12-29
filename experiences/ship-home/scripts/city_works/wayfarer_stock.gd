# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## Unassigned Wayfarer. Sample the exterior's own metre sections, without
## instantiating the flight scene, cabin, owner layers, optics or exhaust.
## tools/wayfarer_hull/{shell,bridge,engines,keel}.py, +Z towards the stern.
const EDGE := 6.285
const OVAL := 1.025
const CUTS := 56
const LINER := Color("b4a088")
const ALLOY := Color("676874")
const STRIPE := Color("105166")

func draw(bench: K) -> void:
	k = bench
	# Face the open doors. Centre the eccentric belt on the circular jaws.
	k.frame = Transform3D(Basis(Y,PI),Vector3(0,.22,.26))
	_body()
	_crown()
	_canopy()
	_drives()
	_fittings()
	k.place()
	k = null

static func _rise(z: float) -> float:
	return .236*smoothstep(4.1,6.37,z)

static func _top(x: float, z: float) -> float:
	var v := (z-.26)/OVAL
	var r2 := x*x+v*v
	return .47-.013*r2-.000146*r2*r2+_rise(z)

static func bottom(r: float) -> float:
	return -2.675+1.96*pow(smoothstep(2.34,6.61,r),.89)

# The same elliptical press sections are used for the unskinned workpiece.
static func section(a: float, r: float) -> Vector3:
	var z := .26-r*OVAL*cos(a)
	return Vector3(r*sin(a),bottom(r)+_rise(z),z)

func _ring(points: PackedVector3Array) -> Course:
	var c := Course.new()
	c.points = points
	for i in points.size():
		c.tangent.append(points[(i+1)%points.size()]-points[i-1])
	return c

func _body() -> void:
	var rows := []
	for r: float in [.54,2.34,2.96,3.8,4.63,5.4,5.91,EDGE]:
		rows.append([r,bottom(r),JADE if r<2.96 else LINER,K.METAL if r<2.96 else K.ENAMEL])
	rows.append_array([[6.332,-.716,NICKEL,K.METAL],[6.353,-.661,GASKET,K.METAL],
		[6.367,-.62,JADE,K.ENAMEL],[6.391,-.57,TEAL,K.ENAMEL],
		[6.391,-.41,JADE,K.ENAMEL],[6.36,-.32,GASKET,K.METAL],
		[6.364,-.281,NICKEL,K.METAL],[6.331,-.238,BRONZE,K.METAL],
		[EDGE,_top(EDGE,.26),IVORY,K.ENAMEL]])
	var rings: Array[Course] = []
	for row: Array in rows:
		var points := PackedVector3Array()
		for i in CUTS:
			var a := -TAU*i/CUTS
			var z: float = .26-row[0]*OVAL*cos(a)
			points.append(Vector3(row[0]*sin(a),row[1]+_rise(z),z))
		rings.append(_ring(points))
	_skin(rings,rows,true,true,2)
	_cap(rings[0],Vector3(0,bottom(.54),.26),Y,JADE,K.METAL,false)
	# Dead running-light sockets alternate with structural belt splices.
	for i in 26:
		var a := TAU*(i+.5)/26.
		var out := Vector3(sin(a),0,-cos(a)/OVAL).normalized()
		var z := .26-6.383*OVAL*cos(a)
		var p := Vector3(6.383*sin(a),-.492+_rise(z),z)
		var axis := Basis(Y.cross(out),Y,out)
		k.box(p,Vector3(.87,.141,.093),GASKET,K.METAL,axis)
		k.box(p+out*.051,Vector3(.69,.076,.037),FROST,K.GLASS,axis)
		k.box(p+axis.x*.763-out*.052,Vector3(.094,.304,.107),BRONZE,K.METAL,axis)

# Split each transverse strip at the two paint boundaries from
# shaders/wayfarer_hull.gdshader. No floating decals, even at the stern rise.
func _deck_vertex(x: float, z: float, tone: Color) -> void:
	var dx := _top(x-.01,z)-_top(x+.01,z)
	var dz := _top(x,z-.01)-_top(x,z+.01)
	_vertex(Vector3(x,_top(x,z),z),Vector3(dx,.02,dz).normalized(),tone,K.ENAMEL)

func _crown() -> void:
	for side: float in K.SIDES:
		var last := PackedFloat32Array()
		var prior := .0
		for i in range((CUTS>>1)+1):
			var a := i*TAU/CUTS
			var z := .26-EDGE*OVAL*cos(a)
			var edge := 0. if i==0 or i==(CUTS>>1) else EDGE*sin(a)
			var path := 1.32+3.73*smoothstep(-6.35,-.38,z)-2.91*smoothstep(.34,5.9,z)
			var width := .372+.111*smoothstep(-6.22,-1.37,z)
			var lo := minf(edge,path-width)
			var hi := minf(edge,path+width)
			var next := PackedFloat32Array([0.,lo*.25,lo*.5,lo*.75,lo,hi,(hi+edge)*.5,edge])
			if i>0:
				for j in next.size()-1:
					var rear := next[j+1]>next[j]
					var fore := last[j+1]>last[j]
					if not rear and not fore:
						continue
					var color := STRIPE if j==4 else IVORY
					var n := k.sheet.vertices.size()
					_deck_vertex(side*last[j],prior,color)
					_deck_vertex(side*last[j+1],prior,color)
					_deck_vertex(side*next[j+1],z,color)
					_deck_vertex(side*next[j],z,color)
					if fore:
						_triangle(n,n+1,n+2,side)
					if rear:
						_triangle(n,n+2,n+3,side)
			last = next
			prior = z

func _triangle(a: int, b: int, c: int, side: float) -> void:
	k.sheet.indices.append(a)
	k.sheet.indices.append(b if side>0 else c)
	k.sheet.indices.append(c if side>0 else b)

# Radii, height, crown weight and aft sweep from the bridge loft.
const HOOD := [
	[3.15,2.59,-.055,1.,0.,GASKET,K.METAL],
	[3.191,2.624,.081,.91,0.,NICKEL,K.METAL],
	[3.119,2.553,.157,.803,0.,TEAL,K.ENAMEL],
	[3.04,2.487,.199,.773,0.,LENS,K.GLASS],
	[2.84,2.314,.699,.413,.043,LENS,K.GLASS],
	[2.42,1.971,1.108,.123,.123,LENS,K.GLASS],
	[1.823,1.49,1.329,0.,.166,BRONZE,K.METAL],
	[1.918,1.579,1.365,0.,.166,TEAL,K.ENAMEL],
	[1.904,1.565,1.422,0.,.166,TEAL,K.ENAMEL],
	[1.75,1.43,1.462,0.,.166,IVORY,K.ENAMEL],
	[1.17,.955,1.63,0.,.166,PEARL,K.ENAMEL],
	[.36,.29,1.721,0.,.166,PEARL,K.ENAMEL]]

static func _hood_point(a: float, row: Array) -> Vector3:
	var deck := _top(3.15*sin(a),-1.54-2.59*cos(a))
	return Vector3(row[0]*sin(a),row[2]+deck*row[3],-1.54+row[4]-row[1]*cos(a))

func _canopy() -> void:
	var courses: Array[Course] = []
	for row: Array in HOOD:
		var points := PackedVector3Array()
		for i in 40:
			points.append(_hood_point(-TAU*i/40.,row))
		courses.append(_ring(points))
	_skin(courses,HOOD,true,true,5)
	_cap(courses[-1],Vector3(0,1.727,-1.374),Y,PEARL,K.ENAMEL,true)
	for side: float in K.SIDES:
		for a: float in [.532,1.336,2.217,2.768]:
			var radial := Vector3(sin(a*side),0,-cos(a*side))
			for i in range(2,6):
				var p := _hood_point(a*side,HOOD[i])
				var q := _hood_point(a*side,HOOD[i+1])
				k.beam(p,q,.109,.132,NICKEL,K.METAL,radial)
				k.beam(p+radial*.058,q+radial*.058,.067,.071,JADE,K.ENAMEL,radial)

# Twin through-ducts on a swept yoke. Their dark, recessed rotors are at
# rest. The fore and aft openings have different diameters and collars.
func _drives() -> void:
	for side: float in K.SIDES:
		var at := Vector3(3.79*side,1.42,0.)
		turn(at,Basis.IDENTITY,[[.604,3.38,NICKEL,K.METAL],[.654,3.395,TEAL,K.ENAMEL],
			[.737,3.676,IVORY,K.ENAMEL],[.812,4.11,IVORY,K.ENAMEL],
			[.836,4.462,TEAL,K.ENAMEL],[.854,5.123,TEAL,K.ENAMEL],
			[.825,5.957,JADE,K.ENAMEL],[.795,6.257,ALLOY,K.METAL],
			[.748,6.477,IVORY,K.ENAMEL],[.74,6.648,TEAL,K.ENAMEL],
			[.707,7.051,NICKEL,K.METAL],[.633,7.085,BRONZE,K.METAL],
			[.57,7.04,GASKET,K.METAL],[.483,6.63,ALLOY,K.METAL],
			[.405,6.44,GASKET,K.METAL],[.405,4.02,ALLOY,K.METAL],
			[.509,3.61,BRONZE,K.METAL],[.52,3.42,NICKEL,K.METAL]],5,RIM)
		k.rod(at+Z*3.956,at+Z*6.622,.45,GASKET,K.METAL,.49,16)
		k.rod(at+Z*6.604,at+Z*6.87,.295,NICKEL,K.METAL,.235,12)
		k.rod(at+Z*6.85,at+Z*6.99,.19,LENS,K.GLASS,.13,10)
		k.rod(at+Z*3.72,at+Z*4.,.118,BRONZE,K.METAL,.195,10)
		for j in 8:
			var angle := Basis(Z,j*TAU/8.)
			k.box(at+Z*3.859+angle.y*.298,Vector3(.068,.32,.118),ALLOY,K.METAL,angle*Basis(Y,.48))
		var intake := at+Vector3(side*.815,-.061,5.203)
		k.box(intake,Vector3(.16,.526,1.205),JADE,K.ENAMEL)
		for j in 4:
			k.box(intake+Vector3(side*.087,0,.271*(j-1.5)),Vector3(.082,.45,.127),GASKET,K.METAL,Basis(X,.32))
		var root := Vector3(side*2.19,.24,3.55)
		var tip := Vector3(side*3.243,1.436,5.23)
		k.beam(root,tip,.46,.874,TEAL,K.ENAMEL,Y)
		k.beam(root+Y*.17,tip+Y*.132,.28,.895,IVORY,K.ENAMEL,Y)
		for j in 4:
			var a := _wing(side*j*.25)
			var b := _wing(side*(j+1)*.25)
			k.beam(a,b,.193,.934+.09*j,IVORY,K.ENAMEL)
			k.beam(a+Z*(.447+.044*j),b+Z*(.49+.044*j),.137,.109,TEAL,K.ENAMEL)

static func _wing(u: float) -> Vector3:
	return Vector3(u*3.16,1.19+.29*u*u,4.64+.685*u*u)

func _fittings() -> void:
	# Bay closed for storage. No extended ramp, name plate or captain's pennant.
	var stern := Vector3(0,-1.60,5.75)
	form(stern,Basis.IDENTITY,[[1.96,1.143,.38,-3.06,JADE,K.ENAMEL],
		[1.97,1.152,.38,-.11,IVORY,K.ENAMEL],[1.88,1.065,.31,.08,BRONZE,K.METAL],
		[1.65,.959,.233,.08,GASKET,K.METAL],[1.6,.917,.21,-.14,STEEL,K.METAL]],3)
	for side: float in K.SIDES:
		k.box(stern+Vector3(side*.78,0,-.116),Vector3(1.484,1.642,.075),TEAL,K.ENAMEL)
		for z: float in [-3.72,4.24]:
			var p := Vector3(side*3.92,-1.49,z)
			turn(p,DECK,[[.245,-.08,GASKET,K.METAL],[.432,-.054,BRONZE,K.METAL],
				[.54,.097,IVORY,K.ENAMEL],[.46,.392,JADE,K.METAL],[.389,.722,JADE,K.METAL]],2)
		for angle: float in [.595,1.074,1.682,2.485]:
			var p := section(angle*side,5.56)
			p.y = _top(p.x,p.z)
			var axis := Basis(Y,-angle*side)*Basis(X,-.24)
			k.box(p,Vector3(.78,.119,.416),ALLOY,K.METAL,axis)
			k.box(p+axis.y*.054,Vector3(.672,.064,.316),SAND,K.ENAMEL,axis)
