# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each clump has its own outline, low water-darkened edge and raised
## facets. Pigment alpha is the fraction of light retained at night.
const UP := Vector3.UP
const ZERO := Vector3.ZERO
var points := PackedVector3Array()
var ink := PackedColorArray()

func make(biome: String, variant: int) -> void:
	match biome:
		"reed","fen": _marsh(variant,biome=="fen")
		"orchard","autumn": _grove(variant,biome=="autumn")
		_: _scree(variant,biome)
	var extent := .001
	for p in points:
		extent = maxf(extent,Vector2(p.x,p.z).length())
	if extent > .58:
		for i in points.size():
			points[i] *= .58/extent

static func _c(hex: String, glow := .0) -> Color:
	return Color(Color(hex),glow)

static func _ray(angle: float) -> Vector3:
	return Vector3(cos(angle),0.,sin(angle))

func _tri(a: Vector3,b: Vector3,c: Vector3,x: Color,y: Color,z: Color) -> void:
	points.append_array(PackedVector3Array([a,b,c]))
	ink.append_array(PackedColorArray([x,y,z]))

# Tapered leaf or petal, with the two halves meeting along a folded rib.
func _blade(p: Vector3, tip: Vector3, width: float, curl: float, base: Color, end: Color) -> void:
	var side := UP.cross(tip-p).normalized()*width
	var rib := p.lerp(tip,.57)
	var mid := base.lerp(end,.52)
	for i: int in [-1,1]:
		var outside := rib+side*i+UP*curl
		var rim := end.lightened(.13) if i>0 else end.darkened(.22)
		_tri(p,outside,rib,base,rim,mid)
		_tri(rib,outside,tip,mid,rim,end)

func _bloom(at: Vector3, r: float, stem: Color, tint: Color, heart: Color) -> void:
	for i in 6:
		var a := i*TAU/6.+.71
		var edge := at+(_ray(a)+UP*(.46+.19*sin(i*3.)))*r
		_blade(at,edge,.326*r,.21*r,stem,tint)
	for i in 4:
		var edge := at+(_ray(i*PI*.5)*.49+UP*.75)*r
		_blade(at+UP*.018,edge,.226*r,.14*r,tint,heart)
	for i in 5:
		var p := at+_ray(i*TAU/5.)*.219*r+UP*.55*r
		var q := at+_ray((i+1)*TAU/5.)*.219*r+UP*.55*r
		_tri(p,q,at+UP*.87*r,heart,heart,heart.lightened(.5))

# The fen shield has a nearly closed notch. Reed leaves grow longer,
# with a bronze margin and a much more open split against the current.
func _pad(at: Vector3, size: float, yaw: float, fen: bool, old: bool) -> void:
	var base := _c("102d45" if fen else "174432")
	var middle := _c("208778",.06) if fen else _c("4e9438")
	var rim := _c("62efd4",.19) if fen else _c("bcd754")
	if old:
		middle = _c("293974" if fen else "81842a")
		rim = _c("cb91f6",.12) if fen else _c("efaf3e")
	var slit := .15 if fen else .41
	var hub := at + UP*.032 + _ray(yaw)*size*.22
	var prev := Vector3.ZERO
	var tip := Vector3.ZERO
	for i in 15:
		var a := slit+(TAU-2.*slit)*i/14.
		var radius := size*(.95+.051*cos(a*5.)+.036*sin(a*3.))
		var offset := (_ray(yaw)*cos(a)+_ray(yaw+PI*.5)*sin(a)*(.93 if fen else .71))*radius
		var next := at+offset+UP*(.039+.025*sin(a*2.)+.009*cos(a*5.))
		var foot := at+offset*1.036-UP*.01
		if i:
			var colour := middle.lerp(rim,.21) if i%3 else middle.darkened(.13)
			var fold := hub.lerp(prev,.61)
			_tri(hub,fold,next,base,middle,colour)
			_tri(fold,prev,next,middle,colour,colour.lerp(rim,.29))
			_tri(prev,tip,next,rim,base,rim.darkened(.23))
			_tri(tip,foot,next,base,base,rim)
			if i%2 == 1:
				var vein := hub.lerp(prev,.9)
				_tri(hub+UP*.003,vein+UP*.003,hub.lerp(next,.12)+UP*.003,
						middle,rim,middle)
				_tri(hub.lerp(prev,.49)+UP*.004,hub.lerp(prev,.56)+UP*.004,
						hub.lerp(prev.lerp(next,.47),.78)+UP*.004,middle,rim,middle)
		prev = next
		tip = foot

func _marsh(i: int, fen: bool) -> void:
	var glow := _c("87fff4",.68) if fen else _c("ffbf36")
	var tip := _c("ffbcfa",.37) if fen else _c("ffffcc")
	var base := _c("7346ac") if fen else _c("eb8047")
	if i == 3:
		for j in 5:
			var q := _ray(j*2.4)*(.26+.06*j)
			_blade(UP*.022, q+UP*(.08+.09*sin(j*1.8)),.094,.052,
					_c("133844" if fen else "204e38"),_c("54d2af" if fen else "a7d944"))
		for j in 3:
			var p := _ray(j*1.76)*.1
			_blade(p, p+UP*(.23-.045*j)+_ray(j*1.76)*.08,.041,.07,base,tip)
		return
	_pad(ZERO,.49 if i<2 else .32,.33+i,fen,i==2)
	if i==0:
		_blade(Vector3(.07,.018,.02),Vector3(-.052,.059,-.018),.036,.004,base,tip)
		_bloom(Vector3(-.052,.056,-.018),.229 if fen else .171,base,tip,glow)
	if i==2:
		_pad(Vector3(.32,.026,.25),.202,-.5,fen,false)

# Pairs of sharp lobes meet on a gold vein. Tip and trailing edges lift
# out of the current, leaving the submerged edge in the shadow of the fold.
func _maple(p: Vector3, yaw: float, size: float, red: bool) -> void:
	var along := _ray(yaw)
	var side := along.cross(UP)
	var stem := _c("843025" if red else "b4481b")
	var mid := _c("e74023" if red else "f49312")
	var tip := _c("ff9930" if red else "ffe04d")
	var hub := p+UP*.027-along*size*.21
	var contour := [Vector2(-.68,.07),Vector2(-.56,.39),Vector2(-.73,.62),
			Vector2(-.13,.53),Vector2(.18,.91),Vector2(.15,.68),Vector2(.54,.76),
			Vector2(.28,.29),Vector2(.71,.31),Vector2(.59,.18),Vector2(1.,0.)]
	for signum: int in [-1,1]:
		var prev := hub
		for k in contour.size():
			var v: Vector2 = contour[k]
			var q := p+along*(v.x*size)+side*(v.y*signum*size)
			q.y += .019+size*(.11*v.x*v.x+.115*v.y+.024*sin(k*2.7))
			if k:
				_tri(hub,prev,q,stem,mid,tip if k%2==0 else mid.lightened(.16))
			if k in [2,4,6,10]:
				_tri(hub+UP*.004,hub.lerp(q,.88)+UP*.004,hub.lerp(prev,.25)+UP*.004,
						mid,tip,mid)
			prev = q
	_blade(hub,p-along*size*.94+UP*.042,.014,.006,stem,tip)

func _grove(i: int, amber: bool) -> void:
	if amber and i<2:
		_maple(Vector3(.025,.0,.028),.42,.43,i==0)
		_maple(Vector3(-.32,.0,.24),2.1,.145,i==1)
		return
	var stem := _c("642e29" if amber else "284739")
	var leaf := _c("fe7c16" if amber else "4baf36")
	var rim := _c("ffe751" if amber else "cae67b")
	var along := _ray(i*2.09)
	var heel := -along*.46+UP*.013
	var end := along*.42+UP*.042
	_blade(heel,end,.014,.015,stem,rim)
	for j in 5:
		var d := .21+.129*j
		var start := heel.lerp(end,d)
		var dir := _ray(i*2.09+(1.33-.12*j)*(-1. if j%2 else 1.))
		var width := (.095 if amber else .124)*(.84+.33*sin(j))
		var tip := start+dir*(.28+.14*cos(j*2.))+UP*(.034+.027*sin(j*3.9))
		_blade(start,tip,width,.043,stem,leaf if j%3 else rim)
		_tri(start+UP*.006,tip+UP*.002,start.lerp(tip,.34)+dir.cross(UP)*.016+UP*.014,
				leaf,rim,leaf)
	if not amber and i<2:
		_blade(along*.013+UP*.02,along*.073+UP*.073,.023,.0,stem,leaf)
		_bloom(along*.073+UP*.073,.164,_c("ef8d8d"),_c("fff5d4"),_c("ffc543"))
	if i==3 or (amber and i==2):
		for j in 4:
			var p := _ray(j*1.8)*.413+UP*.021
			_blade(p,p+_ray(PI*.5+j*1.8)*.156+UP*.017,.051,.026,
					leaf if amber else _c("ef83aa"),rim if amber else _c("fff9ef"))

# A sheared glass sliver. Keep one bright edge at the fracture, lean
# the taller shards with the fan and splay the short ones almost flat.
func _crystal(at: Vector3, r: float, h: float, yaw: float, cool: bool) -> void:
	var low := _c("102b69")
	var body := _c("2968b6" if cool else "494698")
	var rim := _c("65f8ff" if cool else "df93ff",.27)
	var tip := _c("c3ffff",.28)
	var axis := _ray(yaw)
	var point := at+axis*r*1.35+UP*h
	var upper := at+axis*r*.6+UP*h*.55
	for i in 5:
		var a := _ray(yaw+TAU*i/5.)
		var b := _ray(yaw+TAU*(i+1)/5.)
		var p := at+a*r-UP*.032
		var q := at+b*r-UP*.032
		var u := upper+a*.76*r+UP*h*(.18*a.dot(axis))
		var v := upper+b*.76*r+UP*h*(.18*b.dot(axis))
		var face := body if i%2==0 else body.lightened(.18)
		var facet := u.lerp(v,.09)
		_tri(p,q,u,low,low,face)
		_tri(u,q,v,rim if i%2 else face,low,face)
		_tri(u,facet,point,rim,tip if i%2 else face,tip)
		_tri(facet,v,point,face,rim if i%2 else body,tip)

# Plates erode along a short axis. The direction and spacing of each
# fracture also set its height. Salt gathers on the top bevel. Freshly
# broken scoria has a dark hollow and a few short incandescent cracks.
func _slab(at: Vector3, r: float, h: float, yaw: float, salt: bool, hot: bool, sides: int) -> void:
	var foot := _c("784036" if salt else "110f1e")
	var body := _c("b55d2e" if salt else "382336")
	var top := _c("e6a869" if salt else "594556")
	var seam := _c("ffe6a0") if salt else (_c("fc6627",.52) if hot else _c("854331"))
	var crown := _c("fcf0ce") if salt else _c("221529")
	var centre := at+_ray(yaw+.61)*r*.24+UP*h*(.91 if salt else .47)
	var along := _ray(yaw)*r
	var side := along.cross(UP)*(.61+.18*sin(yaw*1.2))
	var p := ZERO
	var u := ZERO
	var x := ZERO
	for i in sides+1:
		var k := i%sides
		var a := TAU*k/sides+.157*sin(k*5.6+yaw*2.)
		var d := (along*cos(a)+side*sin(a))*(.94+.17*cos(3.*a+.5*yaw))
		var q := at+d-UP*.035
		var y := h*(.97+.35*cos(a+yaw)+.21*sin(a*2.1))
		var v := at+d*(.92+.11*sin(a*4.))+UP*y*.64
		var b := at+d*(.73+.13*cos(a*3.))+UP*y
		if i:
			var edge := seam if salt or k%3==1 else top
			var skin := top.lerp(crown,.49) if k%2==0 else top
			_tri(p,q,u,foot,foot,body)
			_tri(u,q,v,body,foot,body.lightened(.043))
			_tri(u,v,b,body,body,skin)
			_tri(u,b,x,body,skin,edge if salt else top)
			_tri(x,b,centre,skin,edge if salt else top,crown)
			if (salt and k%2==1) or (not salt and k%3==1):
				var cut := x.lerp(b,.14)
				var a1 := x.lerp(centre,.82)
				_tri(x+UP*.002,cut+UP*.002,a1+UP*.002,edge,edge,crown if salt else seam)
				_tri(x+UP*.002,cut+UP*.002,u.lerp(v,.16)+UP*.001,edge,skin,edge)
		p = q
		u = v
		x = b

func _scree(i: int, biome: String) -> void:
	var yaw := i*.79
	if biome=="prism":
		var h := [.36,.19,.276,.12]
		_crystal(-_ray(yaw)*.1,.122,h[i],yaw,true)
		for j in 5-i:
			var a := yaw+.91+j*2.39
			var size := .075+.031*cos(j*2.11)
			var angle := a if j%2 else a-.65
			_crystal(_ray(a)*(.24+.095*sin(a)),size,size*(1.27+.93*cos(a)),angle,j%3!=0)
		return
	var salt := biome=="steppe"
	var scale := .72 if salt else 1.
	match i:
		0:
			_slab(ZERO,.307,.14*scale,.38,salt,true,8)
			_slab(Vector3(-.28,.0,-.16),.206,.086*scale,2.3,salt,false,6)
			_slab(Vector3(.17,.0,-.283),.105,.071*scale,1.2,salt,false,5)
			_slab(Vector3(.35,.0,.17),.087,.048,3.5,salt,true,4)
		1:
			_slab(Vector3(-.07,.0,.12),.42,.108*scale,2.67,salt,false,7)
			_slab(Vector3(.098,.0,-.19),.27,.132*scale,-.36,salt,true,7)
		2:
			_slab(Vector3(-.08,.0,.0),.172,.185*scale,3.3,salt,true,7)
			_slab(Vector3(.16,.0,.1),.235,.091*scale,1.61,salt,false,6)
			_slab(Vector3(.36,.0,-.03),.132,.073*scale,1.43,salt,false,6)
		3:
			for j in 4:
				var a := j*1.84
				_slab(_ray(a)*(.26+.038*j),.16-.024*j,.076-.009*j,a+.61,salt,j==1,5)
