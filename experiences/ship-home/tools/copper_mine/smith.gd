# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://tools/pier03/ferry/atelier.gd"
## Portable mine fittings, built in metres with the Reed shop's palette.
## Each complete static assembly or shaft member is a single opaque draw.
const Plan := preload("res://scripts/copper_mine/survey.gd")
const HANDS := [-1.,1.]
const FLAT := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const DYES := {
	"tread":["elder",9], "mark":["lightgold",10], "tell":["copper",11],
	"level":["teal",12], "jet":["cool",13], "bypass":["lit",14],
	"main":["cool",15], "stone":["smoke",16], "beacon":["lit",17],
	"tyre":["brass",18], "lump":["copper",19], "stop":["honey",20]}
var code := .0

func use(key: String, shade := 1.) -> void:
	if key in DYES:
		super.use(DYES[key][0],shade)
		v = Vector2(DYES[key][1],code)
	else:
		super.use(key,shade)
		v.x = .0 if key in ["pool","depth","keel"] else float(FAMILY.get(key,0))

func panel(p: Vector3, size: Vector3, key: String, r := .0, rot := I) -> void:
	box(p,size,key,r,.012 if r>0. else .0,rot,2)

func slab(p: Vector3, size: Vector3, key: String, r := .0) -> void:
	box(p,Vector3(size.x,size.z,size.y),key,r,.012 if r>0. else .0,FLAT,2)

func beam(a: Vector3, c: Vector3, w: float, d: float, key: String, face := Z) -> void:
	var along := a.direction_to(c)
	var up := face if absf(along.dot(face))<.99 else Y
	var horiz := along.cross(up).normalized()
	var axes := Basis(horiz,along,horiz.cross(along))
	box(a.lerp(c,.5),Vector3(w,a.distance_to(c),d),key,.0,.0,axes)

func hoop(p: Vector3, right: Vector3, up: Vector3, r: float, key: String, n := 16, sides := 5) -> void:
	var path := PackedVector3Array()
	for j in n:
		var t := TAU*j/n
		path.append(p+right*cos(t)+up*sin(t))
	tube(path,r,key,true,sides)

func wheel_rim(p: Vector3, size: float, thick: float, key: String, count := 20) -> void:
	hoop(p,X*size,Y*size,thick,key,count,6)

func gear(p: Vector3, r: float, n: int, key: String, edge: String) -> void:
	# Terminate each spoke in a real rim. A pair of sunk discs hold
	# the bearing apart from the shaft and hide no empty centre.
	wheel_rim(p,r,.083*r,key,24)
	wheel_rim(p+Z*r*.043,r*.895,r*.029,edge,20)
	for i in n:
		var dir := X.rotated(Z,i*TAU/n)
		beam(p+dir*r*.12,p+dir*r*.977,r*.102,r*.139,key)
		rivet(p+dir*r*.936+Z*r*.081,Z,edge,r*.044)
	rod(p-Z*.172*r,p+Z*.118*r,r*.226,"bronzite",12)
	rod(p+Z*.114*r,p+Z*.164*r,r*.185,edge,10)
	rod(p+Z*.159*r,p+Z*.196*r,r*.127,"steel",8,.111*r)

func valve(p: Vector3, r: float, key: String) -> void:
	wheel_rim(p,r,.116*r,key,14)
	for j in 3:
		var arm := X.rotated(Z,PI*j/3.)*r
		rod(p-arm,p+arm,.068*r,key,5)
	rod(p-Z*.214,p+Z*.052,.21*r,"brass",7)

func bent(path: PackedVector3Array, bend: float, r: float, key: String, sides := 8) -> void:
	var out := PackedVector3Array([path[0]])
	for i in range(1,path.size()-1):
		var p := path[i]
		var radius := minf(bend,.46*minf(p.distance_to(path[i-1]),p.distance_to(path[i+1])))
		var a := p+p.direction_to(path[i-1])*radius
		var c := p+p.direction_to(path[i+1])*radius
		for j in 5:
			var u := j*.25
			out.append(a.lerp(p,u).lerp(p.lerp(c,u),u))
	out.append(path[-1])
	tube(out,r,key,false,sides)

func collar(p: Vector3, axis: Vector3, r: float, key := "brass") -> void:
	var d := axis.normalized()*r
	rod(p-d*.268,p+d*.268,r*1.247,"bronzite",9)
	rod(p-d*.192,p+d*.192,r*1.303,key,9)

func chain(a: Vector3, c: Vector3, sag: float, r: float, key: String) -> void:
	var path := PackedVector3Array()
	for j in 7:
		var f := j/6.
		path.append(a.lerp(c,f)-Y*(4.*sag*f*(1.-f)))
	tube(path,r,key,false,5)

func lamp(p: Vector3, r: float, key := "lit") -> void:
	rod(p,p+Y*.74*r,1.14*r,"bronzite",7,r)
	rod(p+Y*.72*r,p+Y*2.21*r,r,key,9,.833*r)
	rod(p+Y*2.17*r,p+Y*2.93*r,1.31*r,"copper",8,.35*r)
	for h: float in HANDS:
		rod(p+Y*.59*r+X*h*r,p+Y*2.38*r+X*h*r,.108*r,"brass",4)

func tide_sign(p: Vector3, size: float, key := "diffuser") -> void:
	# A vertical water curl shared by the lintel, staff and pump.
	var path := PackedVector3Array()
	for i in 11:
		var f := i*.1
		path.append(p+Y*(f-.5)*size+X*(.173*size*sin(f*TAU)))
	tube(path,size*.063,key,false,6)

func ballast(p: Vector3, scale: float, tilt: float) -> void:
	var axis := Vector3(.22*cos(tilt),.94,.31*sin(tilt)).normalized()
	var h := scale*(.54+.27*absf(sin(tilt*3.)))
	rod(p-axis*.21*scale,p+axis*h,scale*.702,"lump",5,.49*scale)
	rod(p+axis*h,p+axis*(h+.37*scale),.49*scale,"lump",5,.131*scale)
