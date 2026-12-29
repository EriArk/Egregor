# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Hand-shaped in metres. Closed and open flower points share a topology.
## Class 0 is structural, 1 follows the day and 2 is a dormant flower.
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ZERO := Vector3.ZERO
const IVORY := Color("fff7d9")
const SUN := Color("ffbd35")
var points := PackedVector3Array()
var folded := PackedVector3Array()
var pigments := PackedColorArray()
var classes := PackedByteArray()
var dark: Color
var green: Color
var edge: Color
var flower: Color
var lip: Color

func palette(a: String,b: String,c: String,d: String,e: String) -> void:
	dark = Color(a)
	green = Color(b)
	edge = Color(c)
	flower = Color(d)
	lip = Color(e)

static func ray(a: float) -> Vector3:
	return Vector3(cos(a),.0,sin(a))

func tri(a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color,
		glow := .0,group := 0,aa := ZERO,bb := ZERO,ccp := ZERO) -> void:
	points.append_array(PackedVector3Array([a,b,c]))
	folded.append_array(PackedVector3Array([aa,bb,ccp] if group else [a,b,c]))
	pigments.append_array(PackedColorArray([Color(ca,glow),Color(cb,glow),Color(cc,glow)]))
	classes.append_array(PackedByteArray([group,group,group]))

# Tube with a shared ring at each elbow. Three planes catch the light
# differently as the stem turns. Terminate inside the bud or leaf joint.
func stalk(path: Array, width: float, base: Color, tip: Color) -> void:
	var previous: Array[Vector3] = []
	for i in path.size():
		var f := float(i)/(path.size()-1)
		var at: Vector3 = path[i]
		var along: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var tangent := along.cross(X if absf(along.x)<.87 else Z).normalized()
		var ring: Array[Vector3] = []
		for k in 3:
			ring.append(at+tangent.rotated(along,k*TAU/3.)*width*(1.-.49*f))
		if i:
			for k in 3:
				var j := (k+1)%3
				var ink := base.lerp(tip,f).darkened(.12*k)
				var shade := base.lerp(tip,f-.5/(path.size()-1)).darkened(.12*k)
				tri(previous[k],ring[k],ring[j],shade,ink,ink)
				tri(previous[k],ring[j],previous[j],shade,ink,shade)
		previous = ring

# A bent blade with a bright folded keel. The second half can lie flat,
# arch down from a stem, or end upright on the dry side of a bank.
func leaf(a: Vector3,b: Vector3,width: float,curl: float,base: Color,tip: Color,
		rib := false,roll := .0) -> void:
	var axis := (b-a).normalized()
	var side := axis.cross(Y if absf(axis.y)<.999 else Z).normalized().rotated(axis,roll)
	var keel := a.lerp(b,.57)+Y*curl
	var mid := base.lerp(tip,.52)
	for k: int in [-1,1]:
		var skirt := a.lerp(keel,.68)+side*width*.87*k+Y*width*.32
		var bend := keel.lerp(b,.24)+side*width*k+Y*width*(.27+k*.14)
		var rim := tip if k>0 else tip.darkened(.29)
		tri(a,skirt,keel,base,mid,rim)
		tri(keel,skirt,bend,mid,base.lerp(rim,.63),rim)
		tri(keel,bend,b,mid,rim,tip)
		if rib:
			tri(a+Y*.002,keel+Y*.003,bend.lerp(keel,.84)+Y*.003,mid,tip,tip)
			tri(keel+Y*.003,b+Y*.001,bend.lerp(keel,.82)+Y*.003,tip,rim,mid)

# Each tepal has a narrow foot, shoulder, central crease, rolled lip and
# tip. The inner pose rolls the lip in toward the flower's own axis.
func petal(p: Vector3, spoke: Vector3, axis: Vector3, reach: float, rise: float, width: float,
		bow: float, inside: Color, outside: Color, group := 1, glow := .0, beard := false) -> void:
	var side := spoke.cross(axis).normalized()
	var length := Vector2(reach,rise).length()
	var a := p+spoke*reach*.5+axis*(rise*.49+bow)
	var b := p+spoke*reach+axis*rise
	var ca := p+axis*(length*.56)+spoke*(length*.29)
	var cb := p+axis*(length*.94)+spoke*(length*.14)
	for s: int in [-1,1]:
		var u := p.lerp(a,.77)+side*width*.71*s+axis*width*.33
		var v := a.lerp(b,.68)+side*width*s+axis*width*(.39+.14*s)
		var cu := p.lerp(ca,.78)+side*width*.39*s
		var cv := ca.lerp(cb,.5)+side*width*.31*s
		var rim := outside if s>0 else outside.darkened(.15)
		var mid := inside.lerp(rim,.58)
		tri(p,u,a,inside,mid,inside.lightened(.09),glow,group,p,cu,ca)
		tri(a,u,v,mid,inside,rim,glow,group,ca,cu,cv)
		tri(a,v,b,mid,rim,outside.lightened(.13),glow,group,ca,cv,cb)
		if beard:
			var e := axis*.003
			tri(p+e,a+e,u.lerp(a,.76)+e,SUN,IVORY,SUN,glow+.19,group,p,ca,cu.lerp(ca,.76))

func bloom(at: Vector3, axis: Vector3, size: float, petals: int, inside: Color, tip: Color,
		group := 1,glow := .0) -> void:
	axis = axis.normalized()
	var tangent := axis.cross(X if absf(axis.x)<.9 else Z).normalized()
	for j in petals:
		var spoke := tangent.rotated(axis,TAU*j/petals)
		var rise := size*(.21+.19*sin(5.*j))
		petal(at,spoke,axis,size,rise,size*minf(.65,3.61/petals),-size*.094,inside,tip,group,glow)
	gem(at+axis*size*.09,axis,size*.245,size*.285,SUN,IVORY,glow+.12,5)

func gem(at: Vector3,axis: Vector3,r: float,h: float,base: Color,tip: Color,glow := .0,n := 5) -> void:
	axis = axis.normalized()
	var across := axis.cross(X if absf(axis.x)<.86 else Z).normalized()
	for i in n:
		var a := at+across.rotated(axis,TAU*i/n)*r
		var b := at+across.rotated(axis,TAU*(i+1)/n)*r
		var tone := base.lerp(tip,.53 if i%2 else .22)
		tri(at-axis*h,a,b,base,base,tone,glow)
		tri(a,b,at+axis*h,tone,base.lerp(tip,.61),tip,glow)

func rosette(n: int, reach: float, height: float, width: float, twist: float) -> void:
	for i in n:
		var angle := twist+i*2.39996
		var d := ray(angle)
		var reach_i := reach*(.78+.21*cos(3.46*i))
		var h := height*(.69+.29*sin(3.01*i+twist))
		var tip := green.lerp(edge,.56+.36*cos(i))
		leaf(Y*-.013,d*reach_i+Y*h,width*(.85+.14*sin(angle)),reach_i*.32,dark,tip,i%3==0,.36*cos(i))

# Keep a known clearance for the frame tilt, wind and all petal poses.
func fit() -> void:
	var far := .001
	var top := .001
	for row: PackedVector3Array in [points,folded]:
		for v in row:
			far = maxf(far,Vector2(v.x,v.z).length())
			top = maxf(top,v.y)
	var factor := Vector3(minf(1.,.393/far),minf(1.,.97/top),minf(1.,.393/far))
	for i in points.size():
		points[i] *= factor
		folded[i] *= factor
