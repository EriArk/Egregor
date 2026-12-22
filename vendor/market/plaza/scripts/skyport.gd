# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Same waterfront on the flight map and in the multiplayer square.
## +Z goes out to sea. The island adds its own inland end of the promenade.
const INK := "243856"
const BLUE := "276981"
const JADE := "289891"
const SUN := "ffc85c"
const MILK := "fff0c5"
const WOOD := "ad6551"
const RED := "e95855"
const PAINT := [RED,JADE,"6378ba","ef943e"]
const HUB := Vector3(-4,12.15,10)
const RADIUS := 10.8
const COUNT := 12
const BOARD := Vector3(-4,0,6)
const PERIOD := 44.0
var hulls:Array[AABB]=[]
var body:=StaticBody3D.new()
var rotor:=Node3D.new()
var cars:Array[MeshInstance3D]=[]
var shuttles:Array[Node3D]=[]
var clock:=0.0
var riding:=-1
var finish:=0.0
var departing:=0.0
var heading:=0.0
signal arrived
var _builder:=SurfaceTool.new()
var _forms:Dictionary={}
var _mat:=StandardMaterial3D.new()

# Bake the static architecture in one batch. Unit primitives and their normals
# are shared during construction, independently moving parts have their own pivots.
func _part(form:String,at:Vector3,size:Vector3,tint:String,basis:=Basis.IDENTITY) -> void:
	if not _forms.has(form):
		var mesh:PrimitiveMesh
		if form=="box":
			mesh=BoxMesh.new()
		elif form=="orb":
			var sphere:=SphereMesh.new()
			sphere.height=1;sphere.radial_segments=16;sphere.rings=7
			mesh=sphere
		else:
			var roundel:=CylinderMesh.new()
			roundel.height=1;roundel.radial_segments=8 if form=="rod" else 24
			roundel.rings=0;roundel.top_radius=.5 if form!="cap" else .085
			mesh=roundel
		_forms[form]=mesh.get_mesh_arrays()
	var arrays:Array=_forms[form]
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	_builder.set_color(Color(tint).srgb_to_linear())
	var offset:int=_vertex_count
	for i in points.size():
		_builder.set_normal(basis*(normals[i]/size).normalized())
		_builder.add_vertex(at+basis*(points[i]*size))
	for idx in arrays[Mesh.ARRAY_INDEX]:_builder.add_index(offset+idx)
	_vertex_count+=points.size()

var _vertex_count:=0
func _bake(parent:Node3D,at:=Vector3.ZERO) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.mesh=_builder.commit()
	item.mesh.surface_set_material(0,_mat)
	parent.add_child(item);item.position=at
	_builder.clear();_builder.begin(Mesh.PRIMITIVE_TRIANGLES);_vertex_count=0
	return item

func bar(a:Vector3,b:Vector3,width:float,dye:String) -> void:
	_part("rod",(a+b)*.5,Vector3(width,a.distance_to(b),width),dye,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func block(at:Vector3,size:Vector3,dye:String,solid:=false,slope:=0.) -> void:
	_part("box",at,size,dye,Basis(Vector3.RIGHT,slope))
	if solid:collider(at,size,slope)

func collider(at:Vector3,size:Vector3,slope:=0.) -> void:
	var box:=BoxShape3D.new();box.size=size
	var shape:=CollisionShape3D.new();shape.shape=box
	body.add_child(shape);shape.position=at;shape.rotation.x=slope

func hull(at:Vector3,size:Vector3) -> void:
	hulls.append(AABB(at-size*.5,size))

func fence(a:Vector3,b:Vector3) -> void:
	var n:=ceili(a.distance_to(b)/2.6)
	for i in n+1:
		var p:=a.lerp(b,float(i)/n)
		bar(p,p+Vector3.UP*1.05,.16,BLUE)
		_part("orb",p+Vector3.UP*1.06,Vector3.ONE*.23,SUN)
	for h:float in [.38,.88]:bar(a+Vector3.UP*h,b+Vector3.UP*h,.1,MILK)
	collider((a+b)*.5+Vector3.UP*.51,(b-a).abs()+Vector3(.13,1.02,.13))

func lantern_tower(at:Vector3) -> void:
	for tier in [[1.2,2.4,5.2,INK],[2.55,.42,5.6,SUN],[4.3,3.25,4.45,MILK],[7.1,2.4,4.2,RED],[9.8,3.,4.,MILK],[12.,1.6,3.8,RED],[13.1,.65,5.,BLUE],[13.53,.21,5.6,SUN],[14.8,2.4,3.,SUN],[16.02,.23,4.2,MILK]]:
		_part("drum",at+Vector3.UP*tier[0],Vector3(tier[2],tier[1],tier[2]),tier[3])
	for i in 10:
		var out:=Vector3(sin(i*TAU/10),0,cos(i*TAU/10))
		bar(at+out*1.53+Vector3.UP*13.6,at+out*1.53+Vector3.UP*16,.16,INK)
		if i%2==0:
			for h:float in [4.3,9.8]:
				_part("orb",at+out*(2.18 if h<6 else 1.96)+Vector3.UP*h,Vector3(.77,1.26,.77),BLUE)
	_part("cap",at+Vector3.UP*17.2,Vector3(5,2.4,5),JADE)
	bar(at+Vector3.UP*18,at+Vector3.UP*20,.14,INK)
	_part("orb",at+Vector3.UP*20,Vector3.ONE*.6,SUN)
	collider(at+Vector3.UP*6.7,Vector3(4.6,13.4,4.6))
	hull(at+Vector3.UP*10,Vector3(5.6,20,5.6))

func wheel() -> void:
	for depth:float in [9.35,10.65]:
		for side:float in [-1.,1.]:
			var foot:=Vector3(HUB.x+side*5,0,depth)
			bar(foot,Vector3(HUB.x,HUB.y,depth),.56,BLUE)
			block(foot,Vector3(1.25,1,1.25),SUN)
	collider(Vector3(HUB.x,1,10),Vector3(11,2,2.45))
	bar(HUB+Vector3.BACK*1.4,HUB+Vector3.FORWARD*2.5,.78,INK)
	block(BOARD+Vector3(0,.1,1.25),Vector3(3.6,.2,1.45),WOOD,true)
	hull(HUB,Vector3(25,24.3,5.6))
	_bake(self)
	add_child(rotor);rotor.position=HUB
	var ray:=Vector3.DOWN*RADIUS
	for i in COUNT:
		var a:=ray.rotated(Vector3.BACK,TAU*i/COUNT)
		bar(Vector3.ZERO,a,.17,MILK)
		bar(a,a+Vector3.FORWARD*1.74,.14,INK)
		for j in 4:
			var p:=a.rotated(Vector3.BACK,j*TAU/(COUNT*4))
			var q:=p.rotated(Vector3.BACK,TAU/(COUNT*4))
			bar(p,q,.25,RED)
			bar(p*.91,q*.91,.14,SUN)
			bar(p,q*.91,.08,MILK)
			_part("orb",p+Vector3.FORWARD*.12,Vector3.ONE*.31,MILK)
		if i%2==0:bar(a*.15,a*.34,.32,SUN)
	var axis:=Basis(Vector3.RIGHT,PI/2)
	_part("drum",Vector3.FORWARD*2.55,Vector3(4.1,.28,4.1),SUN,axis)
	_part("drum",Vector3.FORWARD*2.72,Vector3(3.6,.19,3.6),JADE,axis)
	for i in 8:bar(Vector3.FORWARD*2.85,Vector3.UP.rotated(Vector3.BACK,TAU*i/8)*(1.5 if i%2==0 else .92)+Vector3.FORWARD*2.85,.23,MILK)
	_part("orb",Vector3.FORWARD*2.9,Vector3.ONE*1.1,SUN)
	_bake(rotor)
	for i in COUNT:
		if i>=PAINT.size():
			var copy:=MeshInstance3D.new()
			copy.mesh=cars[i%PAINT.size()].mesh
			add_child(copy);cars.append(copy)
			continue
		var paint:String=PAINT[i]
		_part("orb",Vector3.DOWN*.77,Vector3(2.2,.84,1.8),paint)
		block(Vector3.DOWN*.49,Vector3(1.68,.14,1.24),MILK)
		block(Vector3(0,-.26,.48),Vector3(1.7,.42,.16),paint)
		for s:float in [-1.,1.]:
			bar(Vector3(.79*s,-.49,.35),Vector3(.79*s,.99,.35),.085,BLUE)
			bar(Vector3(.79*s,-.22,.35),Vector3(.79*s,-.22,-.51),.11,SUN)
		_part("orb",Vector3.UP*1.03,Vector3(2.31,.46,1.89),paint)
		_part("drum",Vector3.UP*.95,Vector3(2.22,.11,1.82),MILK)
		cars.append(_bake(self))

# Closest cabin is always in the boarding bay. Ease its final few degrees to
# the platform before moving the passenger. The physical player stays ashore.
func board() -> void:
	if riding>=0:return
	var step:=TAU/COUNT
	var bay:=roundi(heading/step)
	riding=posmod(-bay,COUNT)
	finish=bay*step+TAU
	departing=1.0

func seat() -> Vector3:
	var p:=cars[riding].position+Vector3.DOWN*.42
	return to_global(p.lerp(BOARD+Vector3(0,.72,1.75),smoothstep(0.,1.,departing)))

func leave() -> void:
	riding=-1

func _update_wheel() -> void:
	rotor.rotation.z=heading
	for i in COUNT:
		cars[i].position=HUB+Vector3.FORWARD*2.25+Vector3.DOWN.rotated(Vector3.BACK,heading+i*TAU/COUNT)*RADIUS

func pavilion(p:Vector3,dye:String,scale_m:float) -> void:
	var h:=scale_m
	_part("drum",p+Vector3.UP*h*.5,Vector3(7.4,h,7.4),MILK)
	for i in 12:
		var out:=Vector3.FORWARD.rotated(Vector3.UP,TAU*i/12)
		var b:=Basis(Vector3.UP,TAU*i/12)
		_part("box",p+out*3.62+Vector3.UP*h*.52,Vector3(1.38,h*.58,.25),BLUE,b)
		_part("box",p+out*3.79+Vector3.UP*h*.44,Vector3(1.42,.16,.21),SUN,b)
	for y:float in [.5,h-.5]:_part("drum",p+Vector3.UP*y,Vector3(8,.47,8),WOOD)
	_part("drum",p+Vector3.UP*h,Vector3(9,.4,9),SUN)
	_part("orb",p+Vector3.UP*h,Vector3(8.7,6.4,8.7),dye)
	_part("cap",p+Vector3.UP*(h+3),Vector3(2.4,2.2,2.4),dye)
	_part("orb",p+Vector3.UP*(h+4.3),Vector3.ONE*1.1,SUN)
	collider(p+Vector3.UP*h*.5,Vector3(7.2,h,7.2))
	hull(p+Vector3.UP*(h+4)*.5,Vector3(9,h+4,9))

func hall() -> void:
	block(Vector3(0,-1.35,-17),Vector3(43,2.7,18),WOOD,true)
	hull(Vector3(0,-1.35,-17),Vector3(43,2.7,18))
	for s:float in [-1.,1.]:
		pavilion(Vector3(s*16,0,-19),JADE if s>0 else RED,8 if s>0 else 6)
		pavilion(Vector3(s*17,0,-9),BLUE if s>0 else JADE,4.8)
		fence(Vector3(s*2,0,-26),Vector3(s*21.5,0,-26))
		fence(Vector3(s*21.5,0,-26),Vector3(s*21.5,0,-8))
		fence(Vector3(s*21.5,0,-8),Vector3(s*15,0,-8))
		for i in 4:
			var p:=Vector3(7.7*s,0,-22+i*5.)
			block(p+Vector3.UP*.61,Vector3(3.6,1.22,4.15),BLUE,true)
			block(p+Vector3.UP*1.23,Vector3(3.9,.15,4.4),SUN)
			for side:float in [-1.,1.]:
				bar(p+Vector3(0,1,side*1.93),p+Vector3(0,3.35,side*1.93),.17,WOOD)
				for j in 7:
					var b:=Basis(Vector3.BACK,-side*.35)
					_part("box",p+Vector3(1.15*side,2.96,(j-3)*.66),Vector3(2.5,.2,.66),PAINT[(i+int(s)+2)%4] if j%2==0 else MILK,b)
			for j in 4:_part("orb",p+Vector3(-s,.0,j-.1)+Vector3(0,1.42,-1.4),Vector3(1,.7,.94),PAINT[j])
		hull(Vector3(7.7*s,1.7,-14.5),Vector3(4.8,3.4,20))
	for i in 8:
		block(Vector3(0,.01,-24+i*2.4),Vector3(3.6,.022,2.29),"c77c5a" if i%2 else "d08760")
	for z:float in [-23.,-12.]:
		for side:float in [-1.,1.]:
			var p:=Vector3(side*4.5,0,z)
			bar(p,p+Vector3.UP*4.6,.16,BLUE)
			collider(p+Vector3.UP*2.3,Vector3(.16,4.6,.16))
			bar(p+Vector3.UP*4.6,Vector3(0,3.72,z),.062,INK)
			for i in 5:
				var lamp:=Vector3(side*(i+.5)*.89,3.67+i*.175,z)
				_part("orb",lamp,Vector3(.4,.6,.4),MILK if i%2 else SUN)
				_part("drum",lamp-Vector3.UP*.31,Vector3(.18,.13,.18),RED)
	# A shallow ramp from the last node of the original settlement boardwalk.
	var slope:=-atan2(.96,10.21)
	block(Vector3(0,-.59,-31.1),Vector3(4,.22,10.45),WOOD,true,slope)
	for s:float in [-1.,1.]:
		bar(Vector3(1.86*s,-.9,-36.25),Vector3(1.86*s,.04,-26),.13,SUN)

func pier(island:bool) -> void:
	block(Vector3(0,-1.35,6),Vector3(30,2.7,28),WOOD,true)
	hull(Vector3(0,-1.35,6),Vector3(30,2.7,28))
	block(Vector3(0,-1.35,30),Vector3(12,2.7,20),WOOD,true)
	hull(Vector3(0,-1.35,30),Vector3(12,2.7,20))
	for i in 60:
		var z:=i*.8-7.6
		block(Vector3(0,-.021,z),Vector3(30 if z<20 else 12,.052,.783),["d28b61","dc9769","d99264"][i%3])
	for s:float in [-1.,1.]:
		block(Vector3(s*1.8,.009,16),Vector3(.11,.01,47.7),MILK)
		if not island:fence(Vector3(15*s,0,-8),Vector3(11*s,0,-8))
		fence(Vector3(15*s,0,-8),Vector3(15*s,0,20))
		fence(Vector3(15*s,0,20),Vector3(6*s,0,20))
		fence(Vector3(6*s,0,20),Vector3(6*s,0,40))
		for i in 5:
			var p:=Vector3(5.55*s,0,21+i*4.5)
			bar(p-Vector3.UP*5,p+Vector3.UP*1.35,.53,INK)
			_part("drum",p+Vector3.UP*1.26,Vector3(.61,.18,.61),SUN)
	fence(Vector3(-6,0,40),Vector3(6,0,40))
	for side:float in [-1.,1.]:
		for z:float in [-3.,3.]:
			var pole:=Vector3(side*10.4,0,z)
			bar(pole,pole+Vector3.UP*3.,.115,INK)
			_part("cap",pole+Vector3.UP*2.75,Vector3(4.4,.88,4.4),JADE if z>0 else RED)
			_part("drum",pole+Vector3.UP*2.3,Vector3(4.45,.18,4.45),MILK)
			_part("orb",pole+Vector3.UP*3.2,Vector3.ONE*.42,SUN)
			collider(pole+Vector3.UP,Vector3(.21,2,.21))
		hull(Vector3(side*10.4,1.6,0),Vector3(4.5,3.2,10.5))
	lantern_tower(Vector3(10.6,0,13))
	gate(-4)

func gate(z:float) -> void:
	for s:float in [-1.,1.]:
		var p:=Vector3(4.5*s,0,z)
		bar(p,p+Vector3.UP*5.4,.36,BLUE)
		collider(p+Vector3.UP*2.7,Vector3(.4,5.4,.4))
		_part("orb",p+Vector3.UP*5.58,Vector3.ONE*.74,SUN)
		bar(p+Vector3.UP*4.55,Vector3(0,5.27,z),.26,JADE)
	for i in 15:
		var x:float=(i-7)*.56
		var p:=Vector3(x,4.33+.47*pow(x/4.,2),z)
		_part("cap",p,Vector3(.58,.82,.16),PAINT[i%4],Basis(Vector3.RIGHT,PI))
	hull(Vector3(0,2.8,z),Vector3(10,5.6,1))

func shuttle(dye:String) -> void:
	# Two mail clippers circle the water, taking turns hovering off the end berth.
	_part("orb",Vector3.ZERO,Vector3(5.4,4.6,11.6),MILK)
	_part("orb",Vector3.UP*.42,Vector3(5.24,4.34,11.44),dye)
	_part("orb",Vector3.DOWN*1.82,Vector3(3,2.4,6.1),BLUE)
	_part("orb",Vector3.DOWN*2.35,Vector3(3.1,1.53,6.33),WOOD)
	for s:float in [-1.,1.]:
		bar(Vector3(1.9*s,-1.5,-1.7),Vector3(1.9*s,-1.5,2),.83,SUN)
		_part("orb",Vector3(1.9*s,-1.5,2),Vector3(.79,.79,.65),JADE)
		_part("box",Vector3(1.2*s,1.26,4.25),Vector3(.33,2.88,2.4),dye,Basis(Vector3.BACK,-s*.56))
	var ship:=_bake(self)
	shuttles.append(ship)

func build(island:bool,layer:int) -> void:
	_mat.vertex_color_use_as_albedo=true
	_mat.roughness=.8
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	body.collision_layer=layer;body.collision_mask=0
	add_child(body)
	if island:hall()
	pier(island)
	wheel()
	shuttle(RED);shuttle(JADE)
	_forms.clear()
	_process(0)

func _process(delta:float) -> void:
	clock=fmod(clock+delta,84.)
	if riding>=0 and departing>0:
		var part:=minf(1.,delta/departing)
		heading=lerpf(heading,finish-TAU,part)
		departing=maxf(0.,departing-delta)
	else:heading+=TAU*delta/PERIOD
	if riding>=0 and heading>=finish:
		heading=finish
		leave()
		arrived.emit()
	if riding<0:heading=fmod(heading,TAU)
	_update_wheel()
	for i in shuttles.size():
		var phase:=TAU*(clock/84.+i*.5)
		var rise:=1.-cos(phase)
		var ship:=shuttles[i]
		ship.position=Vector3(52*sin(phase),6.6+rise*21+.32*sin(phase*11),40+rise*48)
		ship.rotation.y=atan2(-52*cos(phase),-48*sin(phase))
		ship.rotation.z=.09*sin(phase*2)
