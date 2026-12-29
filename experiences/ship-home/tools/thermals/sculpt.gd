# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Model space points towards -Z. One unit is a half span. Parts share a
## surface and a vertex hinge. Paint is sRGB, alpha is luminous pigment.
enum { BODY, FORE, AFT, TAIL, FEELER, BELL }
const SIDES := [-1., 1.]
const BLACK := Color("140e21")
const MILK := Color("fff0c2")
const SKY := Color("befdff")
const BRASS := Color("ffbc48")
const PINK := Color("ff8166")
var part := BODY
var small := false
var ink: Color
var dark: Color
var dye: Color
var bright: Color
var rim: Color
var pen: SurfaceTool
var badge := Vector4.ZERO

func _init(profile: bool, colours: Array) -> void:
	small = profile
	ink = Color(colours[0])
	dark = Color(colours[1])
	dye = Color(colours[2])
	bright = Color(colours[3])
	rim = Color(colours[4])
	pen = SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)

func _v(p: Vector3, n: Vector3, colour: Color, u: float, heat: float) -> void:
	pen.set_normal(n)
	pen.set_uv(Vector2(part+(8 if small else 0),u))
	pen.set_color(Color(colour,heat))
	var eye := Vector2(3.,3.)
	if badge.z > 0.:
		eye = Vector2((absf(p.x)-badge.x)/badge.z,(p.z-badge.y)/badge.w)
	pen.set_uv2(eye)
	pen.add_vertex(p)

# A ruled strip. Omit the empty triangle at the point of a horn or tail.
func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		uv: Vector4, heat := .0, finish := Color.TRANSPARENT) -> void:
	if finish.a == .0: finish = tint
	var n := (c-a).cross(b-a)
	if n.length_squared() > 1.e-16:
		n = n.normalized()
		_v(a,n,tint,uv.x,heat)
		_v(b,n,tint,uv.y,heat)
		_v(c,n,finish,uv.z,heat)
	n = (d-a).cross(c-a)
	if n.length_squared() > 1.e-16:
		n = n.normalized()
		_v(a,n,tint,uv.x,heat)
		_v(c,n,finish,uv.z,heat)
		_v(d,n,finish,uv.w,heat)

func _skin(phi: float, theta: float) -> Vector3:
	if theta <= 0.: return Vector3.DOWN
	if theta >= PI-.00001: return Vector3.UP
	return Vector3(cos(phi)*sin(theta),-cos(theta),sin(phi)*sin(theta))

func oval(at: Vector3, half: Vector3, tint: Color, heat := .0, detail := 8,
		underside := Color.TRANSPARENT, lean := Basis.IDENTITY, weight := .0) -> void:
	var n := 5 if small else detail
	var m := 3 if small else ceili(.6*detail)
	for i in n:
		for j in m:
			var a := _skin(TAU*i/n,PI*j/m)
			var b := _skin(TAU*(i+1)/n,PI*j/m)
			var c := _skin(TAU*(i+1)/n,PI*(j+1)/m)
			var d := _skin(TAU*i/n,PI*(j+1)/m)
			var ring := [a,c,d] if j == 0 else ([a,b,c] if j == m-1 else [a,b,c,a,c,d])
			for p: Vector3 in ring:
				var shade := tint
				if underside.a > .0:
					shade = underside.lerp(tint,smoothstep(-.53,.04,p.y))
				_v(at+lean*(half*p),lean*(p/half).normalized(),shade,weight,heat)

# Parallel transport keeps the cross section continuous round a curled tip.
func spine(path: Array, widths: Array, colours: Array, heat := .0, sides := 5,
		flatten := 1., start := .0, end := 1.) -> void:
	var n := 3 if small else sides
	var prior := PackedVector3Array()
	var across := Vector3.RIGHT
	var last := start
	for i in path.size():
		var p: Vector3 = path[i]
		var direction: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if absf(direction.dot(across))>.99: across = Vector3.UP
		across = across.slide(direction).normalized()
		var deep := direction.cross(across)
		var ring := PackedVector3Array()
		var u := lerpf(start,end,float(i)/(path.size()-1))
		for j in n:
			var a := TAU*j/n
			ring.append(p+(cos(a)*across+sin(a)*deep*flatten)*float(widths[i]))
		if i:
			for j in n:
				var k := (j+1)%n
				panel(prior[j],prior[k],ring[k],ring[j],colours[(i-1)%colours.size()],
						Vector4(last,last,u,u),heat)
		prior = ring
		last = u

# Each station has two endpoints (x,z), leading edge then trailing edge.
# The second pair may run much farther out, forming radiating fingers.
func _web(r: Vector4, hand: float, v: float, curl: float) -> Vector3:
	var x := lerpf(r.x,r.z,v)
	var y := .052*sin(PI*v)*sin(PI*x)+curl*x*x
	return Vector3(x*hand,y,lerpf(r.y,r.w,v))

func wing(stations: Array, colours: Array, curl: float, mark := Vector4.ZERO,
		fingers := false, glow := .12) -> void:
	var chord := [0.,.095,.19,.48,.69,.755,.855,.93,1.]
	if small: chord = [0.,.65,1.]
	badge = mark if not small else Vector4.ZERO
	for hand: float in SIDES:
		for i in range(1,stations.size()):
			var a: Vector4 = stations[i-1]
			var b: Vector4 = stations[i]
			var tip := i == stations.size()-1
			var joint := fingers and not small and i>1
			var bone := a.lerp(b,.093) if joint else a
			for j in chord.size()-1:
				var u: float = chord[j]
				var v: float = chord[j+1]
				var weights := Vector4(u,u,v,v)
				var tint: Color = colours[j]
				var edge := tint
				var heat := .0
				if small:
					tint = dark if tip else (dye if j == 0 else ink)
					edge = bright if j == 0 else dark
				elif tip:
					tint = ink if j != 2 else rim
					edge = dark if j != 2 else bright
				elif j == 2 or j == 3:
					edge = tint.lerp(bright,.26+.27*sin(i*2.))
				elif j == 5:
					if i%2:
						tint = rim
						heat = glow
					edge = bright
				elif j == 6 and i%3 == 1:
					tint = bright
					edge = rim
					heat = glow*.62
				if joint:
					panel(_web(a,hand,u,curl),_web(bone,hand,u,curl),_web(bone,hand,v,curl),
							_web(a,hand,v,curl),dark,weights,.0,ink)
				panel(_web(bone,hand,u,curl),_web(b,hand,u,curl),_web(b,hand,v,curl),
						_web(bone,hand,v,curl),tint,weights,heat,edge)
	badge = Vector4.ZERO

func eyes(x: float, y: float, z: float, r: float, colour: Color) -> void:
	if small: return
	for hand: float in SIDES:
		var p := Vector3(x*hand,y,z)
		oval(p,Vector3(.87,1.,.91)*r,colour,.41,7)
		oval(p+Vector3(.36*hand,.0,-.32)*r,Vector3.ONE*r*.69,BLACK,.0,6)
		oval(p+Vector3(.635*hand,.38,-.74)*r,Vector3.ONE*r*.25,SKY,.96,5)
