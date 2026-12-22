# SPDX-License-Identifier: GPL-3.0-or-later
extends "ground_kit.gd"
## Coastal building techniques, identical survey grid and interaction anchors.
const TEAK:="86472b"
const BEAM:="603121"
const GOLD:="e9aa58"
const CORD:="f8d697"
const WARM:="ffac4200"
const CANE:="bc713d"
const IVORY:="ffefcc"
const LEAF:="217458"
const BAMBOO:="449e6d"
const RED:="f46b48"
const BARK:={INK:"402831",RUBBER:"61382a",STEEL:"a65e34",TRIM:"dc9a55",
	PEARL:"ecc18b",LIGHT:"ffb05400",ICE:"ffe19800",GLASS:"145555",COPPER:"efa947"}

func _ready() -> void:
	super._ready()
	_mat.set_shader_parameter("coastal",true)

func pigment(code:String) -> Color:
	return Color(BARK.get(code,code)).srgb_to_linear()

func lash(p:Vector3,width:=.29) -> void:
	for h in [-.064,.0,.064]:drum(p+Vector3.UP*h,width,.052,CORD)

func post(p:Vector3,height:float) -> void:
	drum(p+Vector3.UP*height*.5,.255,height,TEAK)
	drum(p+Vector3.UP*.19,.43,.38,BEAM)
	drum(p+Vector3.UP*.46,.36,.16,paint)
	for y in [.59,height-.29]:lash(p+Vector3.UP*y)
	boxes.append([p+Vector3.UP*height*.5,Vector3(.31,height,.31)])

func lantern(p:Vector3) -> void:
	rod(p,p+Vector3.DOWN*.32,.036,BEAM)
	var bulb:=p+Vector3.DOWN*.49
	_part("orb",bulb,Vector3(.37,.49,.37),WARM)
	for i in [-1.,1.]:
		drum(bulb+Vector3.UP*i*.21,.236,.087,BEAM)
		drum(bulb+Vector3.UP*i*.117,.333,.019,GOLD)
	drum(bulb+Vector3.DOWN*.31,.064,.13,RED)

func flowers(p:Vector3,scale_factor:=1.) -> void:
	drum(p+Vector3.UP*.17,.49,.34,TEAK)
	for h in [.095,.30]:drum(p+Vector3.UP*h,.51,.045,GOLD)
	for i in 9:
		var a:=i*2.4
		frond(p+Vector3.UP*.32,a,.39+.094*i,(.64+.22*sin(a*3.))*scale_factor,.22*scale_factor,LEAF if i%2 else BAMBOO)
	for i in 3:
		var at:=p+Vector3(.2*sin(i*2.),.53+.25*scale_factor,.2*cos(i*2.))
		_part("orb",at,Vector3(.16,.19,.17),RED if i else "ffbe2b")
		_part("orb",at+Vector3.UP*.076,Vector3(.085,.05,.085),IVORY)

# Two-sided tapered blades overlap in courses along four curved hips.
# Vertex colours shade the underside without another material or shadow pass.
func reed_face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color) -> void:
	var normal:=(c-a).cross(b-a).normalized()
	if normal.y<0.:
		normal=-normal
		var temp:=b;b=d;d=temp
	for side in [1.,-1.]:
		_builder.set_normal(normal*side)
		for v in [a,b,c,d]:
			var lit:=tone*(1. if side>0. else .45)
			lit.a=1.
			_builder.set_color(lit)
			_builder.add_vertex(v)
		for n in ([0,1,2,0,2,3] if side>0. else [0,2,1,0,3,2]):
			_builder.add_index(_vertex_count+n)
		_vertex_count+=4

func thatch(center:Vector3,x:float,z:float,rise:float,tiers:int) -> void:
	var tip:=Vector2(maxf(.22,(x-z)*.62),maxf(.22,(z-x)*.62))
	var straw:=[Color("c98032"),Color("e89e45"),Color("f2ba60"),Color("d18536"),Color("e6a044")]
	for i in 4:
		var b:=Basis(Vector3.UP,i*PI*.5)
		var a:=Vector2(x,z) if i%2==0 else Vector2(z,x)
		var t:=tip if i%2==0 else Vector2(tip.y,tip.x)
		var edge:=center+b.z*(a.y-.15)
		box(edge,Vector3(a.x*2-.25,.17,.17),BEAM,b)
		box(edge-Vector3.UP*.126,Vector3(a.x*2-.29,.12,.14),paint,b)
		for j in tiers:
			var u:=j/float(tiers);var v:=(j+1.)/tiers
			var lo:=a.lerp(t,u);var hi:=a.lerp(t,v)
			var foot:=center+b.z*lo.y+Vector3.UP*(rise*u*(.56+.44*u))
			var crest:=center+b.z*hi.y+Vector3.UP*(rise*v*(.56+.44*v)+.117)
			# A continuous inner lining seals the small gaps between the
			# irregular tips, including along the diagonal hip rafters.
			var inside:=foot-Vector3.UP*.112
			var upper:=crest-Vector3.UP*.229
			reed_face(inside-b.x*lo.x,inside+b.x*lo.x,upper+b.x*hi.x,upper-b.x*hi.x,pigment(CANE if j%2 else "cc8c4c"))
			rod(inside-b.x*lo.x,inside+b.x*lo.x,.073,TEAK)
			rod(inside-b.x*lo.x,upper-b.x*hi.x,.118,BEAM)
			var count:=ceili(lo.x*7)
			for n in count:
				var l:=(2.*n/count-1.);var r:=(2.*(n+1)/count-1.)
				var drop:=(.032+.035*sin(3.41*n+2.1*j)) if j>0 else (.064+.064*sin(3.41*n))
				var lower:=foot+(b.z-Vector3.UP)*drop
				var tint:Color=straw[(n*3+i+j)%5]
				reed_face(lower+b.x*(l*lo.x-.018),lower+b.x*(r*lo.x+.018),crest+b.x*(r*hi.x+.013),crest+b.x*(l*hi.x-.013),tint.srgb_to_linear())
			rod(foot+b.x*lo.x,crest+b.x*hi.x,.155,CANE)
		# Painted coir diamonds below the eaves.
		for n in range(-floori(a.x*1.42)+1,floori(a.x*1.42)):
			box(edge+b*Vector3(n*.66,-.113,.085),Vector3(.115,.115,.032),IVORY,b*Basis(Vector3.BACK,PI*.25))
	shell(center+Vector3.UP*(rise-.091),Vector3(tip.x*2+.084,.332,tip.y*2+.084),TEAK)
	var top:=center+Vector3.UP*(rise+.145)
	shell(top,Vector3(tip.x*2+.28,.21,tip.y*2+.28),TEAK)
	shell(top+Vector3.UP*.133,Vector3(tip.x*2+.17,.09,tip.y*2+.17),paint)

func house(key:String) -> void:
	var hall:=key=="hall"
	var x:=3.04 if hall else 2.69
	var z:=2.6 if hall else 1.65
	var y:=3.18 if hall else 2.66
	for s:float in SIDES:
		for end:float in SIDES:
			var p:=Vector3(s*x,0,end*z)
			post(p,y)
			var high:=p+Vector3.UP*(y-.13)
			rod(high-Vector3.UP*.7,high-Vector3.RIGHT*s*.76,.134,CANE)
			rod(high-Vector3.UP*.7,high-Vector3.BACK*end*.76,.134,CANE)
			lantern(high+Vector3(-s*.61,0,-end*.25))
			if hall:flowers(p+Vector3(-s*.46,0,-end*.48))
		rod(Vector3(x*s,y-.09,-z),Vector3(x*s,y-.09,z),.195,TEAK)
		rod(Vector3(-x,y-.09,z*s),Vector3(x,y-.09,z*s),.195,TEAK)
		if hall:
			for e:float in SIDES:
				var p:=Vector3(2.18*e,0,z*s)
				for j in 5:box(p+Vector3((j-2)*.27,.43,0),Vector3(.225,.76,.09),TEAK if j%2 else CANE)
				shell(p+Vector3.UP*.818,Vector3(1.49,.129,.19),paint)
				boxes.append([p+Vector3.UP*.43,Vector3(1.49,.86,.19)])
	if hall:
		thatch(Vector3.UP*y,x+.24,z+.24,1.77,5)
	else:
		canvas(Vector3.UP*y,x*2+.42,z*2+.42,.87,13)
	if hall:
		for j in 3:drum(Vector3.UP*(5.21+j*.175),.47-j*.10,.18,paint if j==1 else GOLD)
		rod(Vector3.UP*5.5,Vector3.UP*6.57,.066,TEAK)
		for j in 5:
			box(Vector3(j*.205+.14,6.26+.05*sin(j),.08*sin(j)),Vector3(.229,.48-.064*j,.052),paint if j!=1 else IVORY,Basis(Vector3.UP,-.36*cos(j)))
		for j in 8:
			var p:=Vector3(sin(j*PI/4),0,cos(j*PI/4))
			rod(p*2.84+Vector3.UP*3.14,Vector3.UP*4.79,.13,CANE)
		rod(Vector3.UP*3.66,Vector3.UP*5.,.087,BEAM)
		lantern(Vector3.UP*3.66)
	boxes.append([Vector3.UP*(y+.16),Vector3(x*2+.38,.39,z*2+.38)])

func cabin_roof() -> void:
	thatch(Vector3.UP*2.93,2.91,1.92,1.19,4)
	for s:float in SIDES:lantern(Vector3(s*1.66,2.75,1.58))

func lab_shell(science:bool) -> void:
	# The same tools fit under an airy, veranda-style envelope.
	for s:float in SIDES:
		for z in [-1.56,1.54]:post(Vector3(s*2.18,0,z),2.98)
		for y in [.22,.83]:rod(Vector3(s*2.19,y,-1.59),Vector3(s*2.19,y,1.56),.104,TEAK)
		for i in 10:
			var a:=Vector3(s*2.19,.24,-1.48+i*.3)
			rod(a,a+Vector3(0,.59,.27),.048,CANE)
			rod(a+Vector3(0,.59,0),a+Vector3(0,0,.27),.048,CANE)
		boxes.append([Vector3(s*2.19,.43,0),Vector3(.22,.86,3.13)])
		rod(Vector3(s*2.18,2.22,1.54),Vector3(s*1.48,2.94,1.54),.128,CANE)
		lantern(Vector3(s*1.56,2.89,1.55))
		flowers(Vector3(1.92*s,0,1.03),.82)
	thatch(Vector3.UP*2.97,2.41,1.92,1.04,4)
	var sign_at:=Vector3(0,2.64,1.78)
	var b:=Basis(Vector3.RIGHT,PI*.5)
	shell(sign_at,Vector3(1.84,.126,.6),BEAM,b)
	if science:
		for i in 3:_part("ring",sign_at+Vector3.BACK*.092,Vector3(.52,.33,.223),WARM,b*Basis(Vector3.UP,i*PI/3))
	else:
		drum(sign_at+Vector3.BACK*.086,.32,.061,WARM,b)
		for j in 8:
			var rot:=Basis(Vector3.BACK,TAU*j/8)
			box(sign_at+rot*Vector3(.18,0,.09),Vector3(.114,.071,.035),WARM,rot)
		drum(sign_at+Vector3.BACK*.14,.161,.03,BEAM,b)
	boxes.append([Vector3.UP*3.,Vector3(4.67,.29,3.68)])

# Stretched sailcloth for walks and market stalls, with a scalloped valance.
func canvas(at:Vector3,width:float,depth:float,high:float,segments:int) -> void:
	for i in segments:
		var a:=width*(i/float(segments)-.5);var b:=a+width/segments
		var cloth:=pigment(IVORY if i%3==1 else paint)
		for j in 10:
			var u:=(j*.1-.5);var v:=u+.1
			var p:=at+Vector3(0,high*(1.-pow(absf(u*2.),.72)),u*depth)
			var q:=at+Vector3(0,high*(1.-pow(absf(v*2.),.72)),v*depth)
			reed_face(p+Vector3.RIGHT*a,p+Vector3.RIGHT*b,q+Vector3.RIGHT*b,q+Vector3.RIGHT*a,cloth)
			if i==0 or i==segments-1:
				var end:=Vector3.RIGHT*(a if i==0 else b)
				rod(p+end,q+end,.077,GOLD)
		for s:float in SIDES:
			var edge:=at+Vector3((a+b)*.5,-.049,s*depth*.5)
			_part("orb",edge,Vector3(b-a+.002,.236,.053),IVORY if i%3==1 else paint)
	rod(at+Vector3(-width*.5,high,0),at+Vector3(width*.5,high,0),.101,TEAK)

func market_badge_height() -> float:return 3.31

func market_roof() -> void:
	shell(Vector3(0,3.264,-.25),Vector3(1.56,.088,1.01),BEAM)
	canvas(Vector3(0,2.55,-.08),3.83,2.69,.75,9)
	for s:float in SIDES:
		rod(Vector3(s*1.5,2.23,-.92),Vector3(s*1.5,2.53,1.24),.083,CANE)
		lantern(Vector3(s*1.52,2.52,1.13))

func portal(key:String) -> void:
	for s:float in SIDES:
		post(Vector3(s*1.68,0,0),2.83)
		rod(Vector3(s*1.68,2.17,0),Vector3(s*1.05,2.79,0),.14,CANE)
		lantern(Vector3(s*1.39,2.85,.29))
	thatch(Vector3.UP*2.86,1.93,.43,.68,2)
	if key=="wall":
		for i in 19:
			var p:=Vector3((i-9)*.172,1.36,0)
			drum(p,.18,2.69,TEAK if i%3 else CANE)
			for y in [.36,1.86]:drum(p+Vector3.UP*(y-1.36+.17*sin(i)),.194,.044,GOLD)
		for h in [.4,2.33]:box(Vector3.UP*h,Vector3(3.49,.17,.26),paint)
		boxes.append([Vector3.UP*1.35,Vector3(3.45,2.7,.19)])

func lighting(key:String) -> void:
	if key=="flag":
		super.lighting(key)
		return
	drum(Vector3.UP*1.34,.157,2.68,TEAK)
	drum(Vector3.UP*.17,.42,.34,BEAM)
	lash(Vector3.UP*.46,.22);lash(Vector3.UP*2.39,.22)
	rod(Vector3(-.466,2.57,0),Vector3(.466,2.57,0),.128,CANE)
	for s:float in SIDES:
		lantern(Vector3(.29*s,2.53,0))
		rod(Vector3(0,2.91,0),Vector3(.413*s,2.62,0),.034,CORD)
	drum(Vector3.UP*2.81,.115,.32,paint)
	boxes.append([Vector3.UP*1.29,Vector3(.26,2.58,.26)])

func plant(key:String) -> void:
	# Asymmetric bending palm and flowering coastal shrub.
	var palm:=key=="tree"
	flowers(Vector3.ZERO,1.3)
	for i in 6:
		var p:=Vector3(.46*sin(i*TAU/6.),0,.46*cos(i*TAU/6.))
		frond(p+Vector3.UP*.03,i*TAU/6.,.68,.76,.39,BAMBOO)
	if not palm:
		for j in 5:
			var b:=Basis(Vector3.UP,j*2.4)
			var top:=b*Vector3(0,1.6+.51*sin(j*2.),.76)
			rod(Vector3.UP*.23,top,.113,TEAK)
			_part("orb",top,Vector3(1.04,.83,1.13),LEAF if j%2 else BAMBOO)
			for n in 7:
				var sprig:=top+Vector3(.47*sin(n),.32*sin(n*4.),.47*cos(n))
				for a in 3:
					frond(sprig,n+2.094*a,1.12,.3,.163,LEAF if a else "82bc54")
				if n%2==0:
					for a in 5:
						var axis:=a*TAU/5.
						var petal:=Vector3(.076*cos(axis),.081,.076*sin(axis))
						_part("orb",sprig+petal,Vector3(.118,.095,.123),RED if j%2 else "fff3be")
					drum(sprig+Vector3.UP*.146,.088,.051,GOLD)
	else:
		var top:=Vector3.ZERO
		for i in 11:
			var q:=Vector3(sin(i*.22)*.3,i*.323,0)
			if i>0:
				rod(top,q,.42-i*.017,TEAK if i%2==0 else CANE)
				drum(q,.44-i*.017,.039,BEAM)
			top=q
		for j in 11:
			var b:=Basis(Vector3.UP,j*2.4)
			var len:=1.27+.12*sin(j*7.)
			var tint:=pigment(["347852","52ab5e","2f8c68","8cc853"][j%4])
			for i in 6:
				var t:=i/6.;var u:=(i+1)/6.
				var a:=top+b*Vector3(0,sin(t*PI)*.54+t*(.32-.156*j),len*t)
				var q:=top+b*Vector3(0,sin(u*PI)*.54+u*(.32-.156*j),len*u)
				for s:float in SIDES:
					var l:=a+b*Vector3(s*.28*sin(PI*t),-.104,.061)
					var r:=q+b*Vector3(s*.28*sin(PI*u),-.104,.061)
					reed_face(a,l,r,q,tint)
		for j in 3:_part("orb",top+Vector3(.15*sin(j*2.),-.17,.15*cos(j*2.)),Vector3(.27,.37,.3),GOLD)
	boxes.append([Vector3.UP*.78,Vector3(.84,1.56,.84)])

func pool() -> void:
	drum(Vector3.UP*.155,3.77,.31,TEAK)
	drum(Vector3.UP*.32,3.64,.07,"35b3ad")
	for j in 22:
		var b:=Basis(Vector3.UP,TAU*j/22)
		shell(b*Vector3(0,.39,1.76),Vector3(.49,.21,.32),CANE if j%2 else TEAK,b)
		if j%4==0:
			var p:=b*Vector3(0,.369,1.09)
			drum(p,.62,.026,LEAF)
			for i in 6:frond(p+Vector3.UP*.014,TAU*i/6.,1.02,.179,.112,"ff9895")
			drum(p+Vector3.UP*.088,.104,.076,GOLD)
	boxes.append([Vector3.UP*.23,Vector3(3,.46,3)])

func floor_piece(key:String) -> void:
	var size:=Plan.rect([key,0,0,0,0]).size
	box(Vector3.UP*.026,Vector3(size.x-.016,.046,size.y-.016),BEAM)
	var strips:=roundi(4*size.y)
	for i in strips:
		var shade:String=paint if key=="rug" else [TEAK,CANE,"b66d40"][i%3]
		box(Vector3(0,.052,.125+i*.25-size.y*.5),Vector3(size.x-.041,.036,.245),shade)
	for s:float in SIDES:
		box(Vector3(s*(size.x*.5-.155),.073,0),Vector3(.11,.012,size.y-.11),paint if key!="rug" else IVORY)
		if key=="path":
			box(Vector3(s*.22,.077,0),Vector3(.59,.029,.082),CORD,Basis(Vector3.UP,-s*.58))
		if key=="rug":
			for i in 2:box(Vector3(0,.077,s*(1.18-i*.138)),Vector3(3.45,.014,.08),IVORY)
			for i in 4:box(Vector3(s*(.29+.56*i),.079,0),Vector3(.38,.02,.38),IVORY if i%2 else GOLD,Basis(Vector3.UP,PI*.25))

func piece_title(key:String) -> String:
	return {"loft":"Balcony lodge","hall":"Palm pavilion","gallery":"Sailcloth walk","gate":"Garden arch","wall":"Cane screen",
		"food":"Tea stall","cloth":"Textile stall","games":"Toy stall","lamp":"Twin lantern",
		"tree":"Coconut palm","pine":"Hibiscus","deck":"Timber deck","path":"Boardwalk",
		"quarters":"Guest bungalow","bed":"Herb bed"}.get(key,Plan.CATALOG[key][0])

func furniture(wide:bool) -> void:
	var top:=.76 if wide else .43
	var width:=3.43 if wide else 2.74
	var depth:=1.33 if wide else .66
	for x:float in SIDES:
		for z:float in SIDES:
			var p:=Vector3(x*(width*.5-.24),0,z*(depth*.5-.12))
			rod(p,p+Vector3.UP*top,.14,BEAM)
			drum(p+Vector3.UP*.083,.158,.088,GOLD)
		box(Vector3(x*(width*.5-.24),top*.49,0),Vector3(.084,.122,depth-.12),TEAK)
	box(Vector3.UP*(top-.15),Vector3(width-.24,.19,depth-.18),BEAM)
	for n in (7 if wide else 4):
		var step:=depth/(7. if wide else 4.)
		shell(Vector3(0,top,-.5*depth+step*(n+.5)),Vector3(width,.13,step-.008),CANE if n%2 else "b87440")
	if wide:
		box(Vector3.UP*(top+.075),Vector3(1.02,.024,depth+.025),paint)
		for s:float in SIDES:
			box(Vector3(s*.37,top+.09,0),Vector3(.044,.014,depth),CORD)
			for n in 7:rod(Vector3(n*.132-.4,top+.06,s*depth*.5),Vector3(n*.132-.4,top-.06,s*(depth*.5+.03)),.018,CORD)
			for e:float in SIDES:
				var p:=Vector3(s*1.,top+.08,e*.34)
				drum(p,.5,.026,TEAK)
				drum(p+Vector3.UP*.032,.397,.042,IVORY)
				ring(p+Vector3.UP*.058,.34,paint)
				drum(p+Vector3(.34,.08,0),.148,.16,paint)
				drum(p+Vector3(.34,.163,0),.126,.014,"562d21")
		var tea:=Vector3.UP*1.028
		_part("orb",tea,Vector3(.42,.31,.38),paint)
		drum(tea+Vector3.UP*.163,.236,.059,IVORY)
		drum(tea+Vector3.UP*.216,.067,.055,TEAK)
		rod(tea+Vector3(.12,0,0),tea+Vector3(.32,.142,0),.09,paint)
		ring(tea-Vector3.RIGHT*.218,.227,GOLD,Basis(Vector3.RIGHT,PI*.5))
	else:
		for i in 12:
			var x:=(i-5.5)*.218
			box(Vector3(x,.758,-.293),Vector3(.16,.54,.07),TEAK if i%2 else CANE)
		rod(Vector3(-1.35,1.,-.285),Vector3(1.35,1.,-.285),.095,BEAM)
		for x in [-.634,.634]:
			shell(Vector3(x,.523,.057),Vector3(1.21,.092,.536),paint)
			_part("orb",Vector3(x,.768,-.158),Vector3(1.16,.46,.244),paint)
			for s:float in SIDES:box(Vector3(x+s*.399,.767,-.075),Vector3(.032,.278,.048),CORD)
	boxes.append([Vector3.UP*top*.5,Vector3(width,top,depth)])
