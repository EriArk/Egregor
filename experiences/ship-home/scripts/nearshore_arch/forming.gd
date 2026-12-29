# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pressed shells, glazing reveals and machinery. Only writes to the current
## Joinery sheet. All sections are in metres and follow the active local frame.
const K = preload("joinery.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DECK := Basis(X, Vector3.FORWARD, Y)
const ACROSS := Basis(Vector3.FORWARD, Y, X)
# tools/wayfarer_hull/common.py, wayfarer_engine/stock.py and living/sewing.py
const IVORY := Color("efdec7")
const PEARL := Color("f5ebdf")
const TEAL := Color("0e6071")
const JADE := Color("16454e")
const GASKET := Color("14232a")
const NICKEL := Color("adb4b6")
const BRONZE := Color("bc8461")
const FEED := Color("a5412e")
const AMBER := Color("ffc16a")
const MINT := Color("58ffdf")
const GLOW := Color("ffcd80")
const SOFT := Color("ffe1ad")
const LINEN := Color("efe0c5")
const WALNUT := Color("945535")
const LENS := Color("285566")
enum { CLOSED, RIM, HATCH }
var k: K

class Course:
	var points := PackedVector3Array()
	var tangent := PackedVector3Array()

# Joinery.face deliberately has a flat normal for sawn pieces. Here vertices
# along a curved strip share indices and a tangent. Keep an actual crease at
# steps in the section, and retain separate UV2 codes across a finish change.
func _vertex(p: Vector3, n: Vector3, dye: Color, material: int) -> void:
	var sheet := k.sheet
	var q := k.frame*p
	sheet.vertices.append(q)
	sheet.normals.append(k.frame.basis*n)
	sheet.pigments.append(dye)
	sheet.codes.append(Vector2(material,k.age))
	sheet.grain.append(Vector2(q.x+.42*q.z,q.y-.81*q.z)*.77)

func _join(base: int, count: int, wrap: bool) -> void:
	var sheet := k.sheet
	for i in (count if wrap else count-1):
		var a := base+i
		var b := base+(i+1)%count
		sheet.indices.append(a)
		sheet.indices.append(b+count)
		sheet.indices.append(b)
		sheet.indices.append(a)
		sheet.indices.append(a+count)
		sheet.indices.append(b+count)

func _cap(c: Course, p: Vector3, axis: Vector3, dye: Color, material: int, front: bool) -> void:
	var sheet := k.sheet
	var start := sheet.vertices.size()
	var n := axis if front else -axis
	_vertex(p,n,dye,material)
	var count := c.points.size()
	for i in count:
		_vertex(c.points[i],n,dye,material)
		var a := start+1+i
		var b := start+1+(i+1)%count
		sheet.indices.append(start)
		sheet.indices.append(b if front else a)
		sheet.indices.append(a if front else b)

# Quarter arcs run CCW. For the two hatches the last tangent ends on the
# floor. There is no bottom segment, invisible sill or face across the door.
func _section(p: Vector3, axes: Basis, row: Array, cuts: int, arch: bool) -> Course:
	var c := Course.new()
	var x: float = row[0]
	var y: float = row[1]
	var r: float = minf(row[2],minf(x,y)-.001)
	var offset: Vector2 = row[6] if row.size()>6 else Vector2.ZERO
	var origin := p+axes.z*float(row[3])+axes.x*offset.x+axes.y*offset.y
	if arch:
		c.points.append(origin+axes.x*x)
		c.tangent.append(axes.y)
	var stride := cuts+1
	for corner in (2 if arch else 4):
		var sx := 1. if corner == 0 or corner == 3 else -1.
		var sy := 1. if corner < 2 else -1.
		for j in stride:
			var v: Vector2
			var t: Vector2
			if r < 0.:
				var unit := Vector2.from_angle((corner+(j+.5)/stride)*PI*.5)
				v = unit*Vector2(x,y)
				t = Vector2(-unit.y*x,unit.x*y)
			else:
				var unit := Vector2.from_angle((corner+float(j)/cuts)*PI*.5)
				v = Vector2(sx*(x-r),sy*(y-r))+r*unit
				t = Vector2(-unit.y,unit.x)
			c.points.append(origin+axes.x*v.x+axes.y*v.y)
			c.tangent.append(axes.x*t.x+axes.y*t.y)
	if arch:
		c.points.append(origin-axes.x*x)
		c.tangent.append(-axes.y)
	return c

func _strip(a: Course, b: Course, dye: Color, material: int, wrap: bool,
		prev: Course, following: Course, reuse: bool) -> bool:
	var count := a.points.size()
	var base := k.sheet.vertices.size()
	if reuse:
		base -= count
	else:
		for i in count:
			var normal := a.tangent[i].cross(b.points[i]-a.points[i]).normalized()
			if prev:
				var prior := a.tangent[i].cross(a.points[i]-prev.points[i]).normalized()
				if prior.dot(normal) > .48:
					normal = (normal+prior).normalized()
			_vertex(a.points[i],normal,dye,material)
	var smooth := true
	for i in count:
		var normal := b.tangent[i].cross(b.points[i]-a.points[i]).normalized()
		if following:
			var after := b.tangent[i].cross(following.points[i]-b.points[i]).normalized()
			if after.dot(normal) > .48:
				normal = (normal+after).normalized()
			else:
				smooth = false
		_vertex(b.points[i],normal,dye,material)
	_join(base,count,wrap)
	return smooth

func _skin(courses: Array[Course], rows: Array, closed: bool, wrap: bool, pigment: int) -> void:
	var count := courses.size()
	var smooth := false
	for i in (count-1 if closed else count):
		var row: Array = rows[i]
		var prev: Course = courses[i-1] if i>0 or not closed else null
		var following: Course = courses[(i+2)%count] if i+2<count or not closed else null
		var reuse: bool = smooth and row[pigment]==rows[i-1][pigment] and row[pigment+1]==rows[i-1][pigment+1]
		smooth = _strip(courses[i],courses[(i+1)%count],row[pigment],row[pigment+1],
				wrap,prev,following,reuse)

# Station = [half width, half height (HATCH: crown), corner radius (-1 for
# ellipse), distance along axis, colour, finish, optional in-plane offset].
# Each row colours the strip TO the next row. RIM and HATCH turn back on
# themselves to line a real opening. CLOSED gets plane end caps instead.
func form(p: Vector3, axes: Basis, rows: Array, cuts := 3, style := CLOSED) -> void:
	var courses: Array[Course] = []
	for row: Array in rows:
		courses.append(_section(p,axes,row,cuts,style == HATCH))
	var closed := style == CLOSED
	if closed:
		var first: Array = rows[0]
		var last: Array = rows[-1]
		var lo: Vector2 = first[6] if first.size()>6 else Vector2.ZERO
		var hi: Vector2 = last[6] if last.size()>6 else Vector2.ZERO
		_cap(courses[0],p+axes*Vector3(lo.x,lo.y,first[3]),axes.z,first[4],first[5],false)
		_cap(courses[-1],p+axes*Vector3(hi.x,hi.y,last[3]),axes.z,last[4],last[5],true)
	_skin(courses,rows,closed,style != HATCH,4)

# Rolled faceplates and fairings with a flat fitting surface on the back.
func plate(p: Vector3, size: Vector3, radius: float, dye: Color, finish := K.ENAMEL,
		axes := Basis.IDENTITY, cuts := 2) -> void:
	var x := size.x*.5
	var y := size.y*.5
	var z := size.z*.5
	var lip := minf(radius*.52,z*.63)
	form(p,axes,[
		[x,y,radius,-z,dye,finish],
		[x,y,radius,z-lip,dye,finish],
		[x-lip,y-lip,radius-lip,z,dye,finish]],cuts)

# Transport one moving section around the whole bend, with no internal caps.
# Both ends terminate inside fittings. The path need not lie in one plane.
func pipe(path: PackedVector3Array, r: float, dye: Color, material := K.METAL, sides := 6) -> void:
	var guide := K.span(path[0],path[1]).y
	var tail := path.size()-1
	for i in path.size():
		var axis := (path[mini(i+1,tail)]-path[maxi(i-1,0)]).normalized()
		guide = guide.slide(axis).normalized()
		var across := axis.cross(guide)
		for j in sides:
			var v := Vector2.from_angle(TAU*j/sides)
			var n := guide*v.x+across*v.y
			_vertex(path[i]+n*r,n,dye,material)
		if i>0:
			_join(k.sheet.vertices.size()-2*sides,sides,true)

# Concentric fittings use the same tangents and crease rules as the shells.
# Stations are [radius, axial position, colour, finish].
func turn(p: Vector3, axes: Basis, rows: Array, cuts := 4, style := CLOSED) -> void:
	var profile := []
	for row: Array in rows:
		profile.append([row[0],row[0],-1.,row[1],row[2],row[3]])
	form(p,axes,profile,cuts,style)
