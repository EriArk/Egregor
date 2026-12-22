# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Clan furnishings have their own art direction. Wire IDs, footprints, seat
## anchors and collider dimensions stay compatible with existing grounds.
const Plan=preload("ground_plan.gd")
const INK:="111c2a"
const RUBBER:="233345"
const STEEL:="51688299"
const PEARL:="e2e9e8"
const TRIM:="9bafc399"
const COPPER:="d9a37699"
const LIGHT:="84fffd00"
const ICE:="d8fdff00"
const AMBER:="ffbb6800"
const GLASS:="16445a"
const SIDES:=[-1.,1.]
var cache:Dictionary={}
var boxes:Array=[]
var paint:=""
var _forms:Dictionary={}
var _builder:=SurfaceTool.new()
var _vertex_count:=0
var _mat:=ShaderMaterial.new()
var _panes:=PackedVector3Array()
var _glass:=ShaderMaterial.new()

func pigment(code:String) -> Color:
	return Color(code).srgb_to_linear()

func pane(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	_panes.append_array(PackedVector3Array([a,b,c,a,c,d]))

func glass_mesh() -> ArrayMesh:
	if _panes.is_empty():return null
	var glass:=SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in _panes:glass.add_vertex(v)
	glass.generate_normals()
	glass.index()
	_panes.clear()
	var mesh:=glass.commit()
	mesh.surface_set_material(0,_glass)
	return mesh

func _ready() -> void:
	_glass.shader=preload("res://market/plaza/shaders/clan_glazing.gdshader")
	_mat.shader=preload("res://market/plaza/shaders/clan_alloy.gdshader")
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)

func _part(form:String,at:Vector3,size:Vector3,tint:String,basis:=Basis.IDENTITY) -> void:
	if not _forms.has(form):
		var mesh:PrimitiveMesh
		match form:
			"box":mesh=BoxMesh.new()
			"orb":
				var sphere:=SphereMesh.new()
				sphere.height=1;sphere.radial_segments=12;sphere.rings=6
				mesh=sphere
			"ring":
				var torus:=TorusMesh.new()
				torus.rings=32;torus.ring_segments=6;torus.inner_radius=.461;torus.outer_radius=.50
				mesh=torus
			_:
				var drum:=CylinderMesh.new()
				drum.height=1;drum.radial_segments=8 if form=="rod" else 24
				drum.rings=0;drum.top_radius=.5 if form!="cap" else .07
				mesh=drum
		_forms[form]=mesh.get_mesh_arrays()
	var arrays:Array=_forms[form]
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	_builder.set_color(pigment(tint))
	for i in points.size():
		_builder.set_normal(basis*(normals[i]/size).normalized())
		_builder.add_vertex(at+basis*(points[i]*size))
	for idx in arrays[Mesh.ARRAY_INDEX]:_builder.add_index(_vertex_count+idx)
	_vertex_count+=points.size()

func box(p:Vector3,d:Vector3,c:String,b:=Basis.IDENTITY) -> void:
	_part("box",p,d,c,b)

func drum(p:Vector3,w:float,h:float,c:String,b:=Basis.IDENTITY) -> void:
	_part("drum",p,Vector3(w,h,w),c,b)

func ring(p:Vector3,w:float,c:String,b:=Basis.IDENTITY) -> void:
	_part("ring",p,Vector3.ONE*w,c,b)

func rod(a:Vector3,b:Vector3,width:float,c:String) -> void:
	_part("rod",(a+b)*.5,Vector3(width,a.distance_to(b),width),c,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

# Chamfered shells with a narrow highlight along the rim. A local basis lets
# the same profile form both horizontal deck tiles and vertical instrument faces.
func shell(p:Vector3,d:Vector3,c:String,b:=Basis.IDENTITY) -> void:
	var x:=d.x*.5
	var z:=d.z*.5
	var cut:=minf(.24,minf(x,z)*.38)
	var rim:=minf(cut*.31,minf(.044,d.y*.24))
	var pts:=[Vector3(-x+cut,0,-z),Vector3(x-cut,0,-z),Vector3(x,0,-z+cut),Vector3(x,0,z-cut),Vector3(x-cut,0,z),Vector3(-x+cut,0,z),Vector3(-x,0,z-cut),Vector3(-x,0,-z+cut)]
	_builder.set_color(pigment(c))
	for i in 8:
		var a:Vector3=pts[i]
		var e:Vector3=pts[(i+1)%8]
		var norm:Vector3=(e-a).cross(Vector3.UP).normalized()
		for j in 2:
			var k:Vector3=a if j==0 else e
			var inner:=k-Vector3(signf(k.x)*rim,0,signf(k.z)*rim)
			for row in [[inner,-d.y*.5,Vector3.DOWN],[k,-d.y*.5+rim,norm],[k,d.y*.5-rim,norm],[inner,d.y*.5,Vector3.UP]]:
				_builder.set_normal(b*row[2]);_builder.add_vertex(p+b*(row[0]+Vector3.UP*row[1]))
		for j in 3:
			for n in [0,4,1,1,4,5]:_builder.add_index(_vertex_count+j+n)
		if i>0 and i<7:
			var start:=_vertex_count-8*i
			for n in [start,_vertex_count+4,_vertex_count,start+3,_vertex_count+3,_vertex_count+7]:_builder.add_index(n)
		_vertex_count+=8

func post(v:Vector3,height:float) -> void:
	shell(v+Vector3.UP*height*.5,Vector3(.34,height,.37),RUBBER)
	for step in [[.14,.28,.49,STEEL],[.33,.09,.44,paint],[height-.21,.39,.46,TRIM]]:
		shell(v+Vector3.UP*step[0],Vector3(step[2],step[1],step[2]),step[3])
	for s:float in SIDES:
		box(v+Vector3(0,height*.5,s*.19),Vector3(.20,height-.91,.032),paint)
		box(v+Vector3(0,height*.51,s*.21),Vector3(.049,height*.36,.021),LIGHT)
	boxes.append([v+Vector3.UP*height*.5,Vector3(.37,height,.37)])

func portal(key:String) -> void:
	var face:=Basis(Vector3.RIGHT,PI*.5)
	for s:float in SIDES:
		post(Vector3(s*1.65,0,0),3.18)
		var brace:=Basis(Vector3.BACK,s*PI*.25)
		box(Vector3(s*1.36,2.56,0),Vector3(.34,.91,.52),STEEL,brace)
		box(Vector3(s*1.28,2.47,0),Vector3(.10,.82,.54),LIGHT,brace)
		shell(Vector3(s*1.64,1.16,0),Vector3(.52,.86,.62),PEARL)
		for z:float in SIDES:
			box(Vector3(s*1.64,1.19,z*.32),Vector3(.3,.49,.04),INK)
			for j in 3:box(Vector3(s*1.64,1.30-j*.11,z*.346),Vector3(.18,.032,.024),AMBER if j==0 else LIGHT)
	shell(Vector3.UP*3.04,Vector3(3.92,.42,.83),PEARL)
	shell(Vector3.UP*2.81,Vector3(2.54,.19,.65),INK)
	box(Vector3.UP*2.70,Vector3(2.10,.038,.48),LIGHT)
	for z:float in SIDES:
		shell(Vector3(0,3.04,z*.42),Vector3(2.27,.09,.34),paint,face)
		for s:float in SIDES:
			for j in 3:box(Vector3(s*(1.25+j*.135),3.04,z*.423),Vector3(.066,.22,.025),STEEL,Basis(Vector3.BACK,s*.4))
		drum(Vector3(0,3.03,z*.46),.47,.08,INK,face)
		ring(Vector3(0,3.03,z*.51),.35,LIGHT,face)
		box(Vector3(0,3.03,z*.53),Vector3(.108,.108,.035),ICE,Basis(Vector3.BACK,.785))
	if key=="wall":
		box(Vector3.UP*1.4,Vector3(3.3,2.67,.10),INK)
		for i:float in SIDES:
			shell(Vector3(.78*i,1.4,0),Vector3(1.47,.225,2.52),PEARL,face)
			box(Vector3(i*.77,1.3,0),Vector3(1.42,.42,.24),paint)
			for j in 6:box(Vector3(i*.85,.35+j*.08,0),Vector3(.75,.034,.25),STEEL)
		boxes.append([Vector3.UP*1.42,Vector3(3.45,2.84,.23)])
	else:boxes.append([Vector3.UP*2.93,Vector3(3.91,.4,.54)])

# The hall's four doors meet the centre lines of the galleries. Frames
# belong to each piece so that moving a neighbour never leaves a hole.
func house(key:String) -> void:
	if key=="gallery":
		tunnel()
		return
	for side:float in SIDES:
		for end:float in SIDES:
			var base:=Vector3(side*3.06,0,end*2.59)
			post(base,3.06)
			shell(base+Vector3.UP*.41,Vector3(.67,.82,.62),PEARL)
			shell(base+Vector3.UP*2.77,Vector3(.78,.83,.69),STEEL)
			for j in 3:box(base+Vector3(0,2.55+j*.17,end*.351),Vector3(.43,.067,.023),LIGHT)
	for i in 4:
		var b:=Basis(Vector3.UP,PI*.5*i)
		var z:=2.59 if i%2==0 else 3.06
		var x:=3.06 if i%2==0 else 2.59
		var c:=b*Vector3(0,0,z)
		shell(c+Vector3.UP*2.97,Vector3(x*2-.1,.48,.6),PEARL,b)
		shell(c+Vector3.UP*3.26,Vector3(2*x-.27,.14,.48),paint,b)
		box(c+b*Vector3(0,2.87,.301),Vector3(2.35,.075,.019),LIGHT,b)
		box(c+Vector3.UP*2.72,Vector3(2.31,.042,.26),ICE,b)
		for s:float in SIDES:
			var w:=x-1.54
			var p:=c+b*Vector3(s*(x-w*.5),0,0)
			shell(p+Vector3.UP*.33,Vector3(w,.66,.42),STEEL,b)
			shell(p+Vector3.UP*.7,Vector3(w,.10,.46),paint,b)
			boxes.append([p+Vector3.UP*1.34,b.x.abs()*w+b.z.abs()*.43+Vector3.UP*2.68])
			var l:=p-b.x*w*.5;var r:=p+b.x*w*.5
			pane(l+Vector3.UP*.71,r+Vector3.UP*.71,r+Vector3.UP*2.79,l+Vector3.UP*2.79)
			var jamb:=c+b*Vector3(s*1.57,0,0)
			shell(jamb+Vector3.UP*1.45,Vector3(.205,2.9,.38),RUBBER,b)
			box(jamb+b*Vector3(0,1.38,.198),Vector3(.046,1.64,.015),LIGHT,b)
			rod(jamb+Vector3.UP*2.02,jamb+b*Vector3(-s*.73,2.79,0),.27,TRIM)
			rod(jamb+b*Vector3(0,2.02,.14),jamb+b*Vector3(-s*.73,2.79,.14),.055,LIGHT)
	var base:=Vector3.UP*3.12
	for layer in [[.0,5.88,.24,RUBBER],[.18,5.67,.24,TRIM],[.334,5.6,.075,LIGHT],[.42,5.51,.12,paint]]:
		# Hollow collar so the sky is visible through the glass from the floor.
		var radius:float=layer[1]*.5-.234
		for i in 32:
			var b:=Basis(Vector3.UP,i*TAU/32)
			box(base+b*Vector3(0,layer[0],radius),Vector3(layer[1]*.1,layer[2],.47),layer[3],b)
	for s:float in SIDES:
		for e:float in SIDES:
			shell(Vector3(2.38*s,3.12,2.02*e),Vector3(1.86,.31,1.61),STEEL)
			for j in 4:box(Vector3((2.22+.205*j)*s,3.3,2.05*e),Vector3(.115,.085,.94),RUBBER)
	# Transparent observatory cap with twelve ribs and a suspended astrolabe.
	var centre:=Vector3.UP*3.52
	for j in 8:
		var a:=j*.164;var b:=(j+1)*.164
		var p:=Vector3(0,1.66*sin(a),2.68*cos(a))
		var q:=Vector3(0,1.66*sin(b),2.68*cos(b))
		for i in 36:
			var u:=Basis(Vector3.UP,TAU*i/36);var v:=Basis(Vector3.UP,TAU*(i+1)/36)
			pane(centre+u*p,centre+u*q,centre+v*q,centre+v*p)
			if i%3==0:rod(centre+u*p,centre+u*q,.105,PEARL)
			if j==3:rod(centre+u*p,centre+v*p,.045,LIGHT)
	drum(Vector3.UP*5.13,1.51,.25,paint)
	ring(Vector3.UP*5.25,1.31,ICE)
	drum(Vector3.UP*5.29,.85,.14,STEEL)
	for i in 3:
		var b:=Basis(Vector3.UP,i*TAU/3)
		rod(Vector3.UP*3.02+b.z*2.12,Vector3.UP*2.62+b.z*1.53,.045,TRIM)
	for y in [2.58,2.68]:ring(Vector3.UP*y,3.15,ICE if y<2.6 else STEEL)
	ring(Vector3.UP*2.93,4.36,LIGHT)
	for i in 4:
		var b:=Basis(Vector3.UP,i*PI*.5)
		shell(b*Vector3(0,3.10,2.754 if i%2==0 else 2.882),Vector3(3.79,.16,.89 if i%2 else .59),RUBBER,b)
	boxes.append([Vector3.UP*3.17,Vector3(6.68,.75,5.75)])

func tunnel() -> void:
	# Curved skylight over a six-metre spine. Keep a clear lateral crossing.
	for z:float in SIDES:
		for x:float in SIDES:
			var a:=Vector3(x*1.26,0,z*1.75)
			var b:=Vector3(x*2.84,0,z*1.75)
			var p:=(a+b)*.5
			pane(a+Vector3.UP*.6,a+Vector3.UP*2.07,b+Vector3.UP*2.07,b+Vector3.UP*.6)
			shell(p+Vector3.UP*.32,Vector3(1.64,.64,.33),STEEL)
			box(p+Vector3.UP*.64,Vector3(1.58,.07,.36),LIGHT)
			boxes.append([p+Vector3.UP*1.01,Vector3(1.78,2.02,.38)])
		shell(Vector3(0,2.17,z*1.74),Vector3(5.97,.32,.4),paint)
		box(Vector3(0,2.12,z*1.949),Vector3(2.06,.055,.014),LIGHT)
	for i in 12:
		var a:=float(i)*PI/12;var b:=float(i+1)*PI/12
		var p:=Vector3(0,2.19+1.11*sin(a),1.75*cos(a))
		var q:=Vector3(0,2.19+1.11*sin(b),1.75*cos(b))
		pane(p-Vector3.RIGHT*2.9,q-Vector3.RIGHT*2.9,q+Vector3.RIGHT*2.9,p+Vector3.RIGHT*2.9)
		for x in [-2.84,-1.26,1.26,2.84]:
			var offset:Vector3=Vector3.RIGHT*x
			rod(p+offset,q+offset,.26,PEARL)
			rod(p+offset+Vector3.DOWN*.117,q+offset+Vector3.DOWN*.117,.048,LIGHT)
	for x in [-2.84,-1.26,1.26,2.84]:
		for z:float in SIDES:
			var p:=Vector3(x,1.11,z*1.75)
			shell(p,Vector3(.28,2.22,.41),PEARL)
			box(p+Vector3(0,0,z*.211),Vector3(.13,1.32,.03),RUBBER)
			box(p+Vector3(0,.09,z*.229),Vector3(.057,.94,.02),LIGHT)
	shell(Vector3.UP*3.27,Vector3(5.98,.27,.79),RUBBER)
	box(Vector3.UP*3.418,Vector3(5.44,.04,.15),LIGHT)
	boxes.append([Vector3.UP*3.09,Vector3(5.94,.42,3.44)])

func production_bay(science:bool) -> void:
	var glow:=LIGHT if science else AMBER
	for s:float in SIDES:
		var p:=Vector3(s*2.21,0,.21)
		shell(p+Vector3.UP*.42,Vector3(.46,.84,3.44),RUBBER)
		shell(p+Vector3.UP*.89,Vector3(.5,.13,3.46),paint)
		shell(p+Vector3.UP*2.91,Vector3(.55,.42,3.48),PEARL)
		var a:=p+Vector3.FORWARD*1.5;var b:=p+Vector3.BACK*1.48
		pane(a+Vector3.UP*.9,b+Vector3.UP*.9,b+Vector3.UP*2.91,a+Vector3.UP*2.91)
		boxes.append([p+Vector3.UP*1.45,Vector3(.51,2.9,3.41)])
		for z in [-.51,1.54]:
			var v:=Vector3(s*2.21,0,z)
			shell(v+Vector3.UP*1.49,Vector3(.46,2.99,.51),STEEL)
			shell(v+Vector3.UP*1.34,Vector3(.49,1.64,.54),INK)
			if science:
				for j in 3:drum(v+Vector3.UP*(.84+j*.47),.546,.32,glow)
			else:
				for j in 7:box(v+Vector3.UP*(.83+j*.17),Vector3(.51,.084,.56),COPPER)
		for h in [1.08,2.59]:rod(a+Vector3.UP*h,b+Vector3.UP*h,.07,TRIM)
		rod(b+Vector3(s*.13,.96,.13),b+Vector3(s*.13,2.67,.13),.07,glow)
		rod(Vector3(s*2.08,2.88,1.41),Vector3(s*1.45,3.18,.26),.11,TRIM)
		shell(Vector3(s*1.1,2.97,1.23),Vector3(2.14,.17,1.16),GLASS)
		box(Vector3(s*1.1,2.86,1.69),Vector3(1.71,.049,.093),glow)
	boxes.append([Vector3(0,3.04,0),Vector3(4.79,.32,3.51)])

func market_badge_height() -> float:return 2.971

func market_roof() -> void:
	shell(Vector3(0,2.66,-.17),Vector3(3.73,.26,2.45),PEARL)
	shell(Vector3(0,2.84,-.25),Vector3(3.34,.15,1.87),paint)
	# Service hatches and a product-specific marker visible to the overhead camera.
	shell(Vector3(0,2.93,-.25),Vector3(2.61,.052,1.37),RUBBER)
	for s:float in SIDES:
		for j in 5:box(Vector3(1.015*s,2.96,-.64+.19*j),Vector3(.35,.032,.068),TRIM)

func kiosk(key:String) -> void:
	var face:=Basis(Vector3.RIGHT,PI*.5)
	shell(Vector3(0,1.23,-1.),Vector3(3.,.16,2.37),RUBBER,face)
	shell(Vector3(0,.52,-.08),Vector3(3.2,1.02,1.87),PEARL)
	shell(Vector3(0,1.01,-.08),Vector3(3.4,.15,2.01),INK)
	shell(Vector3(0,.53,.86),Vector3(2.82,.074,.58),paint,face)
	box(Vector3(0,.53,.91),Vector3(1.61,.04,.016),LIGHT)
	for side:float in SIDES:
		post(Vector3(1.51*side,0,-.92),2.57)
		box(Vector3(side*1.5,2.29,-.39),Vector3(.19,.18,1.28),STEEL,Basis(Vector3.RIGHT,-.50))
	market_roof()
	var marker:=Vector3(0,market_badge_height(),-.25)
	match key:
		"cloth":
			for i in 3:box(marker+Vector3(0,0,(i-1)*.205),Vector3(.92,.035,.093),ICE,Basis(Vector3.UP,.23))
		"food":
			ring(marker,.83,ICE);ring(marker+Vector3(.46,0,0),.33,ICE)
		"games":
			for i in 2:box(marker+Vector3.LEFT*.24,Vector3(.57,.05,.14),ICE,Basis(Vector3.UP,i*PI*.5))
			for i in 2:drum(marker+Vector3(.28+.18*i,0,.08-.16*i),.15,.055,ICE)
	box(Vector3(0,2.51,.81),Vector3(2.7,.045,.22),ICE)
	for n in 4:
		var x:float=(n-1.5)*.71
		var shade:String=[paint,"88c6bf","bc8b9b","daac74"][n]
		shell(Vector3(x,1.77,-.85),Vector3(.66,.095,1.16),GLASS,face)
		for j in 3:
			box(Vector3(x-.06*j,2.14-j*.078,-.792),Vector3(.43-j*.1,.03,.014),LIGHT if j==0 else TRIM)
		var p:=Vector3(x,1.11,.11)
		drum(p,.61,.06,STEEL)
		if key=="cloth":
			for j in 3:shell(p+Vector3.UP*(.09+.117*j),Vector3(.55,.106,.66),shade if j!=1 else PEARL)
		elif key=="food":
			drum(p+Vector3.UP*.21,.34,.36,shade)
			drum(p+Vector3.UP*.41,.36,.072,INK)
			drum(p+Vector3.UP*.29,.35,.032,ICE)
		else:
			_part("orb",p+Vector3.UP*.31,Vector3(.55,.51,.5),shade)
			shell(p+Vector3(0,.32,.22),Vector3(.42,.12,.21),INK,face)
			for s:float in SIDES:
				drum(p+Vector3(.092*s,.33,.285),.065,.022,LIGHT,face)
				drum(p+Vector3(.23*s,.48,0),.12,.2,PEARL)
	boxes.append([Vector3(0,.65,-.1),Vector3(3.3,1.3,2.1)])

func frond(p:Vector3,angle:float,tilt:float,h:float,w:float,c:String) -> void:
	var b:=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,tilt)
	_part("cap",p+b.y*h*.48,Vector3(w,h,w*.41),c,b)

func plant(key:String) -> void:
	var flower:=key=="tree"
	for step in [[.16,1.43,.32,STEEL],[.35,1.53,.09,LIGHT],[.50,1.7,.25,PEARL],[.64,1.49,.045,GLASS]]:
		drum(Vector3.UP*step[0],step[1],step[2],step[3])
	for i in 8:
		var a:=i*TAU/8.
		box(Vector3(sin(a)*.85,.49,cos(a)*.85),Vector3(.18,.21,.04),paint,Basis(Vector3.UP,a))
	var stem:=Vector3.UP*.65
	rod(stem,Vector3.UP*3.37,.18,"24516a")
	for i in 18:
		var a:=i*2.4
		var u:=i/18.
		var n:=Vector3(sin(a),0,cos(a))
		var base:=stem+Vector3.UP*(.44+u*2.18)
		var tip:=base+n*(.86-.49*u)+Vector3.UP*.46
		var shade:String=["178988","60c6a9","4688b0","315a77"][i%4]
		if flower:
			rod(base,tip,.06,shade)
			for j in 3:frond(tip,a+j*TAU/3.,.83,.45,.23,shade if j==0 else "93c6d3")
			_part("orb",tip+Vector3.UP*.24,Vector3(.174,.28,.174),AMBER if i%3 else LIGHT)
		else:
			frond(base,a,1.04,1.22-u*.88,.42,shade)
			frond(base+Vector3.UP*.045,a,1.02,1.19-u*.88,.086,LIGHT if i%3==0 else TRIM)
	boxes.append([Vector3.UP*.7,Vector3(1.28,1.4,1.28)])

func pool() -> void:
	for step in [[.14,3.87,.27,STEEL],[.29,3.81,.07,LIGHT],[.37,3.73,.10,PEARL],[.426,3.5,.042,"237d92"]]:
		drum(Vector3.UP*step[0],step[1],step[2],step[3])
	for i in 9:
		var a:=i*TAU/9.
		var v:=Vector3(cos(a)*1.29,.47,sin(a)*1.29)
		drum(v,.48,.042,"58bba9")
		if i%2:
			for j in 4:frond(v,a+j*PI*.5,.94,.24,.15,ICE)
			_part("orb",v+Vector3.UP*.13,Vector3.ONE*.13,AMBER)
	for i in 3:
		drum(Vector3.UP*(.56+i*.26),1.38-i*.37,.19,paint if i==1 else PEARL)
		ring(Vector3.UP*(.67+i*.26),1.31-i*.37,LIGHT)
	_part("orb",Vector3.UP*1.57,Vector3.ONE*.62,"3bb6ce")
	ring(Vector3.UP*1.57,1.12,ICE,Basis(Vector3.BACK,.42))
	boxes.append([Vector3.UP*.43,Vector3(3,.86,3)])

func furniture(wide:bool) -> void:
	var top:=.76 if wide else .43
	var w:=3.43 if wide else 2.74
	var d:=1.33 if wide else .66
	for s:float in SIDES:
		shell(Vector3(s*w*.34,top*.5,0),Vector3(.38,top,d*.74),STEEL)
		shell(Vector3(s*w*.34,.071,0),Vector3(.67,.14,d*.92),INK)
	shell(Vector3.UP*(top-.1),Vector3(w-.07,.10,d-.06),LIGHT)
	shell(Vector3.UP*top,Vector3(w,.14,d),PEARL)
	if wide:
		shell(Vector3.UP*(top+.076),Vector3(1.25,.031,d),paint)
		for i in 3:
			for s:float in SIDES:
				var p:=Vector3((i-1)*.91,.863,s*.394)
				drum(p,.39,.031,RUBBER)
				drum(p+Vector3.UP*.025,.32,.029,TRIM)
				drum(p+Vector3(.305,.069,0),.127,.158,GLASS)
	else:
		for i in 3:
			var p:=Vector3((i-1)*.89,.525,0)
			shell(p,Vector3(.857,.085,.61),paint)
			shell(p+Vector3(0,.25,-.34),Vector3(.875,.61,.15),RUBBER)
			shell(p+Vector3(0,.27,-.27),Vector3(.77,.47,.13),paint)
			box(p+Vector3(0,.43,-.196),Vector3(.49,.028,.02),ICE)
	boxes.append([Vector3.UP*top*.5,Vector3(w,top,d)])

func lighting(key:String) -> void:
	post(Vector3.ZERO,2.4)
	if key=="lamp":
		for step in [[1.79,.49,.25,paint],[2.25,.36,.69,ICE],[2.61,.55,.092,STEEL],[2.72,.45,.09,paint]]:
			drum(Vector3.UP*step[0],step[1],step[2],step[3])
		for s:float in SIDES:box(Vector3(s*.211,2.22,0),Vector3(.061,.68,.074),STEEL)
		ring(Vector3.UP*2.65,.78,LIGHT)
	else:
		shell(Vector3(0,1.7,.2),Vector3(.8,.08,1.34),paint,Basis(Vector3.RIGHT,PI*.5))
		for s:float in SIDES:
			box(Vector3(s*.252,1.72,.25),Vector3(.028,1.15,.018),TRIM)
			box(Vector3(s*.101,1.52,.25),Vector3(.23,.037,.021),LIGHT,Basis(Vector3.BACK,s*.6))
		ring(Vector3(0,1.93,.252),.37,ICE,Basis(Vector3.RIGHT,PI*.5))
		box(Vector3(0,1.93,.27),Vector3(.14,.14,.026),ICE,Basis(Vector3.BACK,.785))

func floor_piece(key:String) -> void:
	var extent:=Plan.rect([key,0,0,0,0]).size
	var color:String={"path":STEEL,"deck":RUBBER,"rug":paint}[key]
	box(Vector3.UP*.03,Vector3(extent.x-.025,.05,extent.y-.025),INK)
	shell(Vector3.UP*.057,Vector3(extent.x-.075,.023,extent.y-.075),color)
	for side:float in SIDES:
		var x:=side*(extent.x*.5-.23)
		box(Vector3(x,.074,0),Vector3(.05,.008,extent.y-.44),TRIM if key!="path" else LIGHT)
		if key=="path":
			box(Vector3(side*.194,.077,0),Vector3(.46,.009,.072),ICE,Basis(Vector3.UP,-side*.49))
		else:
			for j in 4:
				box(Vector3(side*(1.25-j*.19),.075,side*(extent.y*.5-.25)),Vector3(.113,.008,.12),AMBER if j==0 else TRIM)
	if key!="path":
		ring(Vector3.UP*.085,1.72,TRIM)
		ring(Vector3.UP*.086,1.38,ICE if key=="deck" else PEARL)
		box(Vector3.UP*.078,Vector3(.6,.012,.6),paint if key=="deck" else RUBBER,Basis(Vector3.UP,PI*.25))

var _sections:Array=[]

func split_layer(layer:int) -> void:
	var mesh:=_builder.commit()
	mesh.surface_set_material(0,_mat)
	_sections.append([layer,mesh,glass_mesh()])
	_builder.clear();_builder.begin(Mesh.PRIMITIVE_TRIANGLES);_vertex_count=0

func craft(key:String) -> void:
	match key:
		"loft":preload("ground_loft.gd").new().build(self)
		"shop","lab":workplace(key=="lab")
		"receiver":receiver()
		"quarters":quarters()
		"hall","gallery":house(key)
		"wall","gate":portal(key)
		"cloth","food","games":kiosk(key)
		"pine","tree":plant(key)
		"table","bench":furniture(key=="table")
		"pool":pool()
		"lamp","flag":lighting(key)
		"path","deck","rug":floor_piece(key)
		"bed":
			shell(Vector3.UP*.24,Vector3(2.87,.48,.85),PEARL)
			shell(Vector3.UP*.44,Vector3(2.9,.061,.89),LIGHT)
			shell(Vector3.UP*.51,Vector3(2.94,.08,.94),STEEL)
			for i in 8:
				var p:=Vector3((i-3.5)*.338,.56,sin(i)*.10)
				drum(p,.32,.096,paint)
				for j in 3:frond(p,i+j*TAU/3.,.45,.34+.10*sin(i),.148,"63cab3")
				_part("orb",p+Vector3.UP*(.32+.1*sin(i)),Vector3(.148,.22,.148),LIGHT if i%2 else AMBER)
			boxes.append([Vector3.UP*.32,Vector3(2.9,.64,.9)])

func piece(item:Array,ghost:=false) -> MeshInstance3D:
	var key:String=item[0]
	var slot:=key+str(item[4])
	if not cache.has(slot):
		paint=Plan.TINTS[int(item[4])]
		boxes=[]
		craft(key)
		var mesh:=_builder.commit()
		mesh.surface_set_material(0,_mat)
		cache[slot]=[mesh,boxes,glass_mesh(),_sections]
		_sections=[]
		_builder.clear();_builder.begin(Mesh.PRIMITIVE_TRIANGLES);_vertex_count=0
	var model:=MeshInstance3D.new()
	model.mesh=cache[slot][0]
	model.position=Vector3(item[1],Plan.ROOM_HEIGHT if Plan.layer(item)==2 else 0.,item[2])
	if key=="hall":model.layers=1<<18
	elif Plan.layer(item):model.layers=1<<(15+Plan.layer(item))
	for pair in cache[slot][3]:
		var part:=MeshInstance3D.new()
		part.layers=1<<(pair[0]-1);part.mesh=pair[1];model.add_child(part)
		if pair[2]!=null:
			var panel:=MeshInstance3D.new()
			panel.mesh=pair[2];panel.layers=part.layers;panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.add_child(panel)
	model.rotation.y=item[3]*PI*.5
	if cache[slot][2]!=null:
		var glazing:=MeshInstance3D.new()
		glazing.mesh=cache[slot][2];glazing.layers=model.layers
		glazing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(glazing)
	if ghost:return model
	if not cache[slot][1].is_empty():
		var solid:=StaticBody3D.new()
		model.add_child(solid)
		for spec in cache[slot][1]:
			var shape:=CollisionShape3D.new()
			var box:=BoxShape3D.new();box.size=spec[1]
			shape.shape=box;solid.add_child(shape);shape.position=spec[0]
			if spec.size()>2:shape.basis=spec[2]
	return model

func lab_shell(science:bool) -> void:
	var glow:=LIGHT if science else AMBER
	for s:float in SIDES:
		post(Vector3(s*2.12,0,-1.46),3.12)
		rod(Vector3(s*2.12,1.68,-1.46),Vector3(s*2.12,3.,.38),.13,STEEL)
		shell(Vector3(s*2.12,2.98,-.58),Vector3(.38,.34,2.62),paint)
	shell(Vector3(0,3.08,-.61),Vector3(4.86,.28,2.6),PEARL)
	# The roof also serves as a sign in the overhead editor.
	shell(Vector3(0,3.24,-.61),Vector3(4.26,.10,2.08),paint)
	drum(Vector3(0,3.31,-.61),1.87,.08,INK)
	var mark:=Vector3(0,3.37,-.61)
	if science:
		for angle in [0.,1.047,2.094]:
			_part("ring",mark,Vector3(1.54,.66,.65),glow,Basis(Vector3.UP,angle))
		drum(mark,.24,.07,ICE)
	else:
		drum(mark,1.14,.05,glow)
		for i in 8:
			var b:=Basis(Vector3.UP,i*TAU/8)
			box(mark+b*Vector3(0,0,.63),Vector3(.23,.04,.21),glow,b)
		drum(mark+Vector3.UP*.03,.58,.05,INK)
	for side:float in SIDES:
		for i in 5:
			var vent:=Vector3(side*(1.15+.17*i),3.31,-.59)
			box(vent,Vector3(.105,.04,1.13),RUBBER)
			box(vent+Vector3.UP*.025,Vector3(.045,.026,.79),glow if i==4 else TRIM)
	shell(Vector3(0,2.94,.64),Vector3(3.92,.33,.19),INK)
	box(Vector3(0,2.97,.75),Vector3(3.52,.054,.026),glow)
	production_bay(science)

func workplace(science:bool) -> void:
	lab_shell(science)
	var glow:=LIGHT if science else AMBER
	var face:=Basis(Vector3.RIGHT,PI*.5)
	shell(Vector3(0,1.65,-1.56),Vector3(4.28,.31,2.3),RUBBER,face)
	shell(Vector3(0,.46,-1.05),Vector3(4.12,.92,1.31),paint)
	shell(Vector3(0,.92,-1.04),Vector3(4.24,.12,1.38),PEARL)
	boxes.append([Vector3(0,1.39,-1.54),Vector3(4.26,2.78,.4)])
	boxes.append([Vector3(0,.48,-.98),Vector3(4.28,.96,1.32)])
	for i in 3:
		shell(Vector3(1.04,1.79+i*.28,-1.36),Vector3(1.21,.12,.21),STEEL,face)
		for j in 7:
			box(Vector3(.54+.16*j,1.79+i*.28,-1.28),Vector3(.11,.09,.03),glow if j<6-i*2 else INK)
		shell(Vector3(-1.36+i*1.36,.53,-.36),Vector3(1.28,.15,.62),STEEL,face)
		box(Vector3(-1.36+i*1.36,.65,-.27),Vector3(.31,.08,.045),glow)
	var p:=Vector3(-.93,1.,-.93)
	drum(p,1.18,.16,INK)
	drum(p+Vector3.UP*.09,.89,.05,glow)
	if science:
		p.y=1.77
		_part("orb",p,Vector3.ONE*.52,glow)
		for a in 3:ring(p,1.11+a*.17,ICE if a==0 else paint,Basis(Vector3.BACK,a*.82)*face)
		for j in 5:
			var v:=Vector3(.34+j*.31,1.,-.65)
			drum(v,.28,.11,INK)
			drum(v+Vector3.UP*.24,.16,.39,glow if j%2 else "89c8a6")
			drum(v+Vector3.UP*.43,.21,.10,TRIM)
	else:
		for s:float in SIDES:rod(p+Vector3(.7*s,0,0),p+Vector3(.7*s,1.35,0),.12,TRIM)
		box(p+Vector3.UP*1.31,Vector3(1.58,.16,.25),paint)
		drum(p+Vector3.UP*1.12,.28,.41,STEEL)
		drum(p+Vector3.UP*.83,.06,.25,glow)
		for i in 4:drum(p+Vector3.UP*(.16+.12*i),.82-i*.08,.10,COPPER)
		for i in 3:
			var v:=Vector3(.42+i*.54,1.25,-.85)
			shell(v,Vector3(.49,.59,.5),STEEL)
			box(v+Vector3.BACK*.26,Vector3(.33,.08,.02),AMBER)

func receiver() -> void:
	var face:=Basis(Vector3.RIGHT,PI*.5)
	shell(Vector3(0,.12,0),Vector3(2.95,.24,1.96),INK)
	shell(Vector3(0,.74,-.18),Vector3(2.66,1.31,1.48),PEARL)
	shell(Vector3(0,1.35,-.17),Vector3(2.79,.14,1.5),paint)
	shell(Vector3(0,.87,.56),Vector3(1.94,.25,.78),RUBBER,face)
	shell(Vector3(0,.88,.695),Vector3(1.68,.04,.51),INK,face)
	for i in 7:
		var x:=(i-3)*.20
		rod(Vector3(x,.685,.69),Vector3(x,.685,.97),.144,STEEL)
	shell(Vector3(0,.535,.79),Vector3(1.88,.16,.39),paint)
	box(Vector3(0,.54,.991),Vector3(1.34,.031,.018),LIGHT)
	for s:float in SIDES:
		shell(Vector3(s*1.21,.81,.61),Vector3(.34,1.25,.33),STEEL)
		for j in 4:box(Vector3(s*1.21,.65+j*.14,.78),Vector3(.21,.064,.031),AMBER if j==3 else LIGHT)
		for z in [-.64,.24]:
			shell(Vector3(s*1.33,.73,z),Vector3(.26,1.27,.26),paint)
	shell(Vector3(0,1.91,-.46),Vector3(1.94,.32,1.29),STEEL,face)
	shell(Vector3(0,1.94,-.28),Vector3(1.73,.07,1.11),GLASS,face)
	box(Vector3(0,2.17,-.23),Vector3(.11,.38,.02),ICE)
	for s:float in SIDES:
		box(Vector3(.136*s,1.993,-.228),Vector3(.39,.10,.025),ICE,Basis(Vector3.BACK,.74*s))
		box(Vector3(.44*s,1.75,-.228),Vector3(.07,.25,.025),LIGHT)
	box(Vector3(0,1.65,-.228),Vector3(.92,.073,.026),LIGHT)
	for i in 3:
		box(Vector3(0,1.422,.01+i*.18),Vector3(1.59,.017,.05),LIGHT if i==0 else INK)
	boxes.append([Vector3(0,.72,0),Vector3(2.84,1.44,1.94)])
	boxes.append([Vector3(0,1.94,-.45),Vector3(1.94,1.2,.34)])

func cabin_roof() -> void:
	shell(Vector3(0,2.94,-.17),Vector3(5.94,.21,3.64),paint)
	for s:float in SIDES:
		var x:=s*1.91
		shell(Vector3(x,3.085,-.24),Vector3(1.44,.13,2.3),STEEL)
		for j in 7:box(Vector3(x,3.16,-1.+j*.25),Vector3(1.19,.07,.12),TRIM)

func quarters() -> void:
	# Two bunks with individual lockers, reading lights and a walk-in centre aisle.
	var face:=Basis(Vector3.RIGHT,PI*.5)
	shell(Vector3(0,1.40,-1.74),Vector3(5.84,.36,2.8),RUBBER,face)
	shell(Vector3(0,1.53,-1.53),Vector3(1.38,.15,2.2),GLASS,face)
	for z in [-1.35,1.42]:
		shell(Vector3(0,2.74,z),Vector3(5.93,.34,.38),PEARL)
		box(Vector3(0,2.56,z),Vector3(4.69,.048,.21),AMBER)
	cabin_roof()
	for s:float in SIDES:
		var x:=s*1.91
		shell(Vector3(s*2.77,1.34,-.11),Vector3(.32,2.68,3.5),STEEL)
		shell(Vector3(x,.27,-.29),Vector3(1.66,.54,2.98),PEARL)
		shell(Vector3(x,.59,-.32),Vector3(1.58,.24,2.63),"f8ecd2")
		shell(Vector3(x,.728,.13),Vector3(1.65,.21,1.71),paint)
		for n in 3:box(Vector3(x,.837,.37+n*.14),Vector3(1.54,.015,.057),PEARL)
		shell(Vector3(x,.83,-1.07),Vector3(1.25,.28,.54),PEARL)
		shell(Vector3(x,1.55,-1.5),Vector3(1.49,.15,1.13),"995f42",face)
		shell(Vector3(x,1.98,-1.32),Vector3(1.16,.14,.32),AMBER)
		shell(Vector3(s*2.55,1.22,1.37),Vector3(.63,2.52,.68),paint)
		for y in [.7,1.78]:
			shell(Vector3(s*2.55,y,1.71),Vector3(.51,.08,.94),RUBBER,face)
			box(Vector3(s*2.55,y+.26,1.77),Vector3(.25,.047,.03),LIGHT)
		boxes.append([Vector3(s*1.99,.42,-.24),Vector3(1.8,.84,2.89)])
		boxes.append([Vector3(s*2.75,1.35,0),Vector3(.41,2.7,3.46)])
		boxes.append([Vector3(s*2.55,1.23,1.37),Vector3(.67,2.46,.73)])
	shell(Vector3(0,2.74,1.62),Vector3(1.73,.16,.52),INK,face)
	for x in [-.29,.29]:
		box(Vector3(x,2.7,1.72),Vector3(.43,.11,.017),AMBER)
		box(Vector3(x-.15,2.815,1.72),Vector3(.115,.09,.017),ICE)
	boxes.append([Vector3(0,1.36,-1.71),Vector3(5.84,2.72,.42)])
	boxes.append([Vector3(0,2.79,-.14),Vector3(5.9,.33,3.56)])

func piece_title(key:String) -> String:
	return {"loft":"Orbital duplex","hall":"Observatory","gallery":"Glass corridor","gate":"Transit arch"}.get(key,Plan.CATALOG[key][0])

# Only solid parts displace a visitor after a shared-plan edit. The rectangle
# of a hall includes open floor, and its overhead shell clears standing height.
func blocks_visitor(item:Array,local_feet:Vector3,radius:float,height:float) -> bool:
	var shapes:Array=cache[item[0]+str(item[4])][1]
	for spec in shapes:
		var half_size:Vector3=spec[1]*.5
		var rel:Vector3=local_feet-spec[0]
		if spec.size()>2:continue # sloped walk surface
		if rel.y>=half_size.y-.001 or rel.y+height<=-half_size.y:continue
		var dx:=maxf(absf(rel.x)-half_size.x,0.)
		var dz:=maxf(absf(rel.z)-half_size.z,0.)
		if dx*dx+dz*dz<radius*radius:return true
	return false
