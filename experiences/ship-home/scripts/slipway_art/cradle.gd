# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shoreside sockets stay outboard. Each working head ends at the real
## Wayfarer belt (tools/wayfarer_hull/shell.py, railway and running_lamps).
const K = preload("bench.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BELT := Vector3(-30,5.352-.49,48.26)
const POSTS := [Vector3(-41.246,0,46.46),Vector3(-17.078,0,45.332)]
const OWNER_LAYER := 1 << 18
const LIGHTS := {
	"": Color("ffc671"), "reserved": Color("ff9741"), "framed": Color("ffdd87"),
	"painted": Color("9cddff"), "trial": Color("71faff"), "issued": Color("8cf5c3")
}
var k: K
var mounted: Node3D
var jaws: MeshInstance3D
var signals: Array[MeshInstance3D] = []
var cowls: Array[MeshInstance3D] = []
var gauges: Array[MeshInstance3D] = []
var shines: Array[SpotLight3D] = []
var heat: MeshInstance3D
var phase := ""
var servicing := false

func build(bench: K, on_ship: Node3D) -> void:
	k = bench
	mounted = on_ship
	for i in POSTS.size():
		_tower(i)
		_semaphore(i)
		k.seal()
		var lamp := SpotLight3D.new()
		lamp.name = "RakingLight%d" % i
		lamp.position = POSTS[i]+Y*6.359+_axis(i).x*.592
		lamp.spot_range = 13.
		lamp.spot_angle = 28.
		lamp.spot_angle_attenuation = 1.1
		lamp.light_specular = .69
		lamp.light_cull_mask = 1 | OWNER_LAYER
		lamp.shadow_enabled = false
		mounted.add_child(lamp)
		shines.append(lamp)
	_both_arms()
	for i in POSTS.size():
		_spray_bow(i)
		_gauge(i)
	k = null

func _axis(i: int) -> Basis:
	var a: Vector3 = POSTS[i]
	var to := BELT - a
	return Basis(Y,atan2(-to.z,to.x))

func _tip(i: int) -> Vector3:
	# Use the true 1.025:1 ellipse. Leave space for the lights and bright
	# metal seam. Neither jaw penetrates the cream shell or a lift port.
	var approach := _axis(i).x
	var radius := 6.391 / Vector2(approach.x,approach.z/1.025).length()
	return BELT - approach*(radius+.07)

func _tower(i: int) -> void:
	var origin: Vector3 = POSTS[i]
	k.place(origin, _axis(i).get_euler().y)
	k.pad(Y*.259,Vector3(1.214,.518,1.398),.148,K.ROCK,K.STONE)
	k.pad(Y*.581,Vector3(1.091,.157,1.249),.143,K.INK,K.METAL)
	k.solid(Y*.295,Vector3(1.214,.59,1.398))
	for s: float in K.SIDES:
		var p := Z*.414*s
		k.box(p+Y*3.527,Vector3(.463,5.748,.251),K.JADE,K.ENAMEL)
		k.box(p+Y*3.46+X*.267,Vector3(.107,5.609,.29),K.CU,K.METAL)
		k.beam(p+Vector3(-.406,.553,0),p+Y*2.08,.189,.207,K.OXIDE,K.ENAMEL)
		k.rod(p+Vector3(-.298,.732,0),p+Vector3(-.298,4.712,0),.064,K.TAR)
	for n in 5:
		var foot := Vector3(0,.73+n*.744,(1-2*(n%2))*.403)
		k.beam(foot,foot*Vector3(1,1,-1)+Y*.744,.142,.135,K.LEMON,K.ENAMEL,X)
	k.solid(Y*3.472,Vector3(.732,5.844,1.038))
	k.rod(-X*.522+Y*BELT.y,X*.544+Y*BELT.y,.505,K.TAR,K.ENAMEL,.463,12)
	k.hoop(X*.493+Y*BELT.y,X,.486,.104,.169,K.CU)
	k.rod(X*.544+Y*BELT.y,X*.578+Y*BELT.y,.291,K.INK)
	k.box(Y*5.622,Vector3(.843,.415,1.139),K.OXIDE,K.ENAMEL)
	k.pad(Y*6.047,Vector3(1.091,.191,1.281),.092,K.TAR,K.METAL)
	k.rod(Y*6.359-X*.259,Y*6.359+X*.482,.241,K.PLATE,K.METAL,.326,10)
	k.rod(Y*6.359+X*.482,Y*6.359+X*.526,.263,K.GLINT,K.LIT)
	if i == 0:
		k.box(Y*6.765,Vector3(.268,.579,.368),K.CU,K.METAL)
	else:
		k.lantern(Y*6.983,.273,K.CYAN)
	k.solid(Y*5.636,Vector3(1.044,2.59,1.137))
	k.use(K.CARVING)
	for s: float in K.SIDES:
		for j in 3:
			k.box(Vector3((j-1)*.228,5.635,.58*s),Vector3(.092,.331,.035),K.LEMON,K.ENAMEL,Basis(Z,.39))
	k.wheel(Vector3(-.397,1.311,0),X,.319,K.OXIDE)
	k.use(K.FRAME)
	k.place()

# A physical all-clear even in daylight, when the raking lights are faint.
func _semaphore(i: int) -> void:
	var post: Vector3 = POSTS[i]
	var pivot := post+Vector3(0,5.625,-.826)
	k.rod(pivot+Z*.584,pivot,.152,K.TAR,K.METAL)
	k.hoop(pivot,Z,.213,.067,.11,K.CU)
	k.stud(pivot-Z*.152,-Z,.105,K.GOLD)
	k.hulls.append(AABB(pivot+Vector3(-.765,-.769,-.193),Vector3(1.53,1.54,.394)))
	k.begin_part()
	for s: float in K.SIDES:
		k.box(Vector3(s*.368,0,0),Vector3(.704,.192,.076),K.OXIDE,K.ENAMEL)
		k.box(Vector3(s*.543,0,0),Vector3(.194,.208,.091),K.MILK,K.ENAMEL)
		k.box(Vector3(s*.685,0,0),Vector3(.084,.21,.096),K.CYAN,K.LIT)
	signals.append(k.part(k.root,"ClearanceVanes%d" % i,pivot-Z*.089,0.,89.))

func _both_arms() -> void:
	k.begin_part()
	for i in POSTS.size():
		var post: Vector3 = POSTS[i]
		var yaw := _axis(i).get_euler().y
		var start := post+Y*BELT.y
		var end := _tip(i)
		var length := start.distance_to(end)
		k.place(start,yaw)
		k.rod(X*.153,X*(length*.553),.244,K.OXIDE,K.ENAMEL,.214,10)
		k.rod(X*(length*.49),X*(length-.436),.146,K.STEEL,K.METAL,-1.,10)
		for s: float in K.SIDES:
			var off := Z*.236*s
			k.rod(X*.256+off,X*(length-.495)+off,.041,K.GOLD)
			k.beam(off+Vector3(.097,.742,0),X*(length*.497)+off,.108,.105,K.JADE,K.ENAMEL)
		for j in 5:
			var q := X*(length*.55-j*.162)
			k.hoop(q,X,.277,.086,.099,K.GOLD if j%2 else K.TAR,K.METAL,10)
		k.place(end,yaw)
		k.box(-X*.512,Vector3(.304,.71,.849),K.TAR,K.METAL)
		k.box(-X*.201,Vector3(.404,.238,.49),K.INK,K.ENAMEL)
		for s: float in K.SIDES:
			var wrist := Vector3(-.461,.397*s,0)
			k.rod(wrist-Z*.46,wrist+Z*.46,.119,K.CU)
			k.beam(wrist,Vector3(-.027,.317*s,0),.13,.433,K.LEMON,K.ENAMEL)
			k.box(Vector3(-.019,.311*s,0),Vector3(.107,.163,.411),K.INK,K.METAL)
			k.stud(wrist+Z*.466*s,Z*s,.084)
	jaws = k.part(mounted,"CradleJaws",Vector3.ZERO,0.,84.)
	k.begin_part()
	for i in POSTS.size():
		k.place(_tip(i),_axis(i).get_euler().y)
		for s: float in K.SIDES:
			k.rod(Vector3(-.348,0,.279*s),Vector3(-.083,0,.279*s),.048,K.GLINT,K.LIT)
	heat = k.part(mounted,"BrazingShoes",Vector3.ZERO,0.,52.)

func _spray_bow(i: int) -> void:
	# An articulated booth over each shoulder, clear of the crew bubble.
	# Cross section in the radial/vertical plane. End spray bars follow
	# the arc; the pivot is the same pin used by the frame clamps.
	k.begin_part()
	var path := [Vector3.ZERO,Vector3(-.296,.84,0),Vector3(-.084,1.43,0),
			Vector3(.667,1.939,0),Vector3(1.577,2.277,0),Vector3(2.552,2.334,0)]
	for j in range(1,path.size()):
		var a: Vector3 = path[j-1]
		var b: Vector3 = path[j]
		k.beam(a,b,.264,.581,K.OXIDE if j < 4 else K.JADE,K.ENAMEL)
		for s: float in K.SIDES:
			var d := Z*.292*s
			k.rod(a+d,b+d,.069,K.GOLD)
		k.rod(b-Z*.388,b+Z*.388,.147,K.TAR)
		if j >= 2:
			var n := (b-a).normalized().cross(Z)
			var p := (a+b)*.5
			k.rod(p,p+n*.278,.076,K.STEEL,K.METAL,.152)
			k.box(p+n*.284,Vector3(.136,.089,.849),K.CYAN,K.LIT,K.span(a,b))
	var head := k.part(mounted,"GlazeBow%d" % i,_tip(i),0.,88.)
	cowls.append(head)

func _gauge(i: int) -> void:
	k.begin_part()
	k.box(Vector3(-.407,0,0),Vector3(.156,1.326,.213),K.JADE,K.ENAMEL)
	for s: float in K.SIDES:
		k.rod(Vector3(-.412,s*.568,0),Vector3(-.083,s*.568,0),.12,K.CU)
		k.rod(Vector3(-.083,s*.568,0),Vector3(-.042,s*.568,0),.117,K.CYAN,K.LIT)
	k.box(Vector3(-.314,0,0),Vector3(.069,.866,.085),K.CYAN,K.LIT)
	gauges.append(k.part(mounted,"CoatGauge%d" % i,_tip(i),0.,60.))

func configure(stage: String, repair: bool) -> void:
	phase = stage
	servicing = stage == "issued" and repair
	jaws.visible = phase in ["reserved","framed","painted"] or servicing
	heat.visible = phase == "reserved" or servicing
	for i in POSTS.size():
		cowls[i].visible = phase == "framed"
		gauges[i].visible = phase == "painted"
		shines[i].light_color = LIGHTS.reserved if servicing else LIGHTS[stage]
		var lifted := 1. if stage == "issued" else .52
		var clear := mounted.visible and not jaws.visible and not stage.is_empty()
		signals[i].rotation.z = PI*.5*lifted*(1-2*i) if clear else 0.

func pose(t: float, close: bool, response: float) -> void:
	if not mounted.visible:
		return
	for i in POSTS.size():
		var sweep := sin(t*.895 + i*PI)
		var axis := _axis(i)
		if cowls[i].visible:
			cowls[i].basis = axis*Basis(X,.54*sweep)
		if gauges[i].visible:
			gauges[i].basis = axis
			gauges[i].position = _tip(i)+axis.z*(.36*sweep)
		var lamp := shines[i]
		lamp.visible = close
		if not close:
			continue
		var working := heat.visible or cowls[i].visible or gauges[i].visible
		var reach := .88 if working else 1.44
		var aim := _tip(i)+axis.x*reach+axis.z*(2.07*sweep if working else .0)
		lamp.basis = Basis.looking_at(aim-lamp.position,Y)
		lamp.light_energy = (4.13 if working else 2.28)+response*1.84
		if heat.visible:
			lamp.light_energy += .82*cos(t*4.62+i*PI)
