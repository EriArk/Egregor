# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/household.gd"
## The same stock, grain and three distance groups as the houses next door.
## Work in the island frame except while cutting a part on its own axis.
const EYE := Vector3(0,2.43,-3.17)
const LEAN := .147
const EMBER := Color("e45e3e")
const SEA := Color("186673")
const SHELL := Color("fff1c8")
const JADE := Color("35aaa0")
const VERDIGRIS := Color("3d8076")
const COPPER := Color("ce7645")
const LIGHT := Color("88ffed")
const PLUM := Color("753449")
const BRASS := Color("efac50")
const INK := Color("29304b")
const BRINE := Color("14647a")

static func spindle() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT,LEAN),EYE)

# The cut proceeds counterclockwise around local +Z. One pigment per facet
# across the section lets a worn bright lip catch the sky even in shadow.
func sweep(section: Array[Vector2], dyes: Array[Color], finishes: Array[int],
		begin: float, end: float, cuts: int, capped := true) -> void:
	var previous := Vector3.RIGHT.rotated(Vector3.BACK,begin)
	for i in cuts:
		var ray := Vector3.RIGHT.rotated(Vector3.BACK,lerpf(begin,end,float(i+1)/cuts))
		for j in section.size():
			var u := section[j]
			var v := section[(j+1)%section.size()]
			var a := previous*u.x+Vector3.BACK*u.y
			var b := previous*v.x+Vector3.BACK*v.y
			var c := ray*v.x+Vector3.BACK*v.y
			var d := ray*u.x+Vector3.BACK*u.y
			k.face(a,b,c,d,dyes[j],finishes[j])
			if capped and j > 0 and j < section.size()-1:
				if i == 0:
					k.face(previous*section[0].x+Vector3.BACK*section[0].y,b,a,a,INK,K.METAL)
				if i == cuts-1:
					k.face(ray*section[0].x+Vector3.BACK*section[0].y,d,c,c,INK,K.METAL)
		previous = ray

func ribbon(radius: float, width: float, depth: float, z: float, begin: float, end: float,
		cuts: int, dye: Color, finish := K.METAL) -> void:
	var r := radius-width
	var back := z-depth
	sweep([Vector2(r,z),Vector2(radius,z),Vector2(radius,back),Vector2(r,back)],
		[dye,dye,dye,dye],[finish,finish,finish,finish],begin,end,cuts)

# Joined sections, no end caps inside a bend. Keep a consistent meridian
# across the knots rather than independently rotating short cylinders.
func pipe(points: PackedVector3Array, radius: float, dye: Color, finish := K.METAL, sides := 6) -> void:
	var guide := K.span(points[0],points[1]).y
	var last := PackedVector3Array()
	var tail := points.size()-1
	for i in points.size():
		var tangent := (points[mini(i+1,tail)]-points[maxi(i-1,0)]).normalized()
		guide = guide.slide(tangent).normalized()
		var across := tangent.cross(guide)
		var rim := PackedVector3Array()
		for j in sides:
			var dir := Vector2.from_angle(TAU*j/sides)
			rim.append(points[i]+(guide*dir.x+across*dir.y)*radius)
		for j in sides:
			var other := (j+1)%sides
			if i > 0:
				k.face(last[j],last[other],rim[other],rim[j],dye,finish)
			if i == 0:
				k.face(points[i],rim[other],rim[j],rim[j],dye,finish)
			elif i == tail:
				k.face(points[i],rim[j],rim[other],rim[other],dye,finish)
		last = rim

func line_drop(a: Vector3, b: Vector3, dip: float, radius: float, dye: Color) -> void:
	var pts := PackedVector3Array()
	for j in 9:
		var t := j/8.
		pts.append(a.lerp(b,t)+Vector3.DOWN*(4.*dip*t*(1.-t)))
	pipe(pts,radius,dye,K.METAL,5)

# A fork-tailed shore bird. Also cut into the old paving and worked in
# pale thread on the new covers. The mark is legible without text.
func tern(mid: Vector3, r: float, dye: Color, finish: int) -> void:
	for sign_x: float in K.SIDES:
		var x := Vector3.RIGHT*r*sign_x
		var y := Vector3.UP*r
		var tip := mid+x+y*.37
		var joint := mid+x*.47+y*.34
		var chest := mid+x*.11-y*.04
		var keel := mid-y*.152
		k.face(keel,chest,joint,mid+y*.108,dye,finish)
		k.face(chest,tip,joint,joint,dye,finish)
		k.face(keel,mid+x*.245-y*.42,chest,chest,dye,finish)
