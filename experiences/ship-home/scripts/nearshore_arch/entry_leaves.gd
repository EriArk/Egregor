# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## One opening in the actual house frame. Six telescoping sections per leaf
## fit the .39 m jamb even beside an open service window.
const Atelier = preload("atelier.gd")
const Walls = Atelier.Walls
const SEGMENTS := 6
const DEPTH := .21
const HEAD := Walls.HEAD
const LOCK_Y := 1.31

var root: Node3D
var half: float
var layer: int
var gap := 0.
var admitted := false
var _hold := 0.
var _pitch: float
var _shape := BoxShape3D.new()
var _leaves: Array[StaticBody3D] = []
var _contacts: Array[CollisionShape3D] = []
var _slats := MultiMesh.new()
var _screen: StaticBody3D
var _screen_shape := BoxShape3D.new()
var _beams: MeshInstance3D
var _lamp: MeshInstance3D
var _locked: ArrayMesh
var _free: ArrayMesh
var _number: Label3D


func mount(parent: Node3D, place: String, side: int, walk: int) -> void:
	layer = walk
	half = Walls.opening(side)-.195
	_pitch = half/SEGMENTS
	var axes := Basis(Y,side*PI*.5)
	var pose := Transform3D(axes,axes.z*Walls.DEPTH)
	k = K.new(place,pose,layer,Atelier.TRADES[place])
	root = k.root
	root.name = "Main" if side == 0 else "Gallery"
	_screen = k.body
	_screen.name = "LightCurtain"
	_screen.input_ray_pickable = false
	_screen.collision_layer = 0
	_curtain()
	_panels(place == "dorm")
	for sign_x: float in K.SIDES:
		_leaf(sign_x)
	if place == "dorm":
		_plaque(side == 0)
	_pose(0.)
	parent.add_child(root)
	k = null


func _finish(part: GeometryInstance3D, parent: Node3D, title: String) -> void:
	part.name = title
	part.material_override = K.Finish.shared()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _part(parent: Node3D, title: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = k.sheet.mesh()
	_finish(part,parent,title)
	return part


# The two contacts end exactly at the moving leading edges. No displaced
# boxes inside the pocket, and no animated platform velocity on a walker.
func _pose(opening: float) -> void:
	gap = opening
	var width := half-gap
	var covered := width > .001
	if covered:
		_shape.size = Vector3(width,HEAD,DEPTH)
	_slats.visible_instance_count = _slats.instance_count if covered else 0
	for i in 2:
		var s: float = K.SIDES[i]
		var leaf := _leaves[i]
		leaf.visible = covered
		leaf.collision_layer = layer if covered else 0
		leaf.position.x = s*gap
		_contacts[i].position.x = s*width*.5
		if leaf.is_inside_tree():
			_contacts[i].force_update_transform()
			leaf.force_update_transform()
		for j in range(1,SEGMENTS):
			var x := minf(half,gap+j*_pitch)+_pitch*.5
			var at := Vector3(s*x,0,.061-j*.026)
			_slats.set_instance_transform(i*(SEGMENTS-1)+j-1,Transform3D(Basis.IDENTITY,at))


func present(dt: float, request: bool, clearance: float, free_pass: bool,
		plate_text: String, reduced: bool) -> void:
	admitted = free_pass
	if _number and _number.text != plate_text:
		_number.text = plate_text
	var lamp := _free if admitted else _locked
	if _lamp.mesh != lamp:
		_lamp.mesh = lamp
	_hold = .24 if request else maxf(0.,_hold-dt)
	var target := half if request or _hold > 0. else 0.
	var travel := dt*half/(.25 if target > gap else .43)
	var next := target if reduced else move_toward(gap,target,travel)
	next = maxf(next,minf(half,clearance))
	if next != gap:
		_pose(next)
	# A resident may pass the reader without lending their clearance to
	# the player. The amber beams visibly occupy the entire remaining gap.
	var barred := not admitted and gap > 0.
	if barred and not is_equal_approx(_screen_shape.size.x,gap*2.):
		_screen_shape.size = Vector3(gap*2.,HEAD,DEPTH)
		_beams.scale.x = gap/half
	if _beams.visible != barred:
		_screen.collision_layer = layer if barred else 0
		_beams.visible = barred


func _curtain() -> void:
	var contact := CollisionShape3D.new()
	_screen_shape.size = Vector3(half*2.,HEAD,DEPTH)
	contact.shape = _screen_shape
	contact.position.y = HEAD*.5
	_screen.add_child(contact)
	k.sheet = K.Sheet.new()
	for i in 15:
		var y := .115+i*.241
		k.box(Y*y,Vector3(half*2.,.018,.024),AMBER,K.LIT)
		if i in [3,5,7]:
			for j in range(-4,5):
				var mark := Vector3(j*half*.21,y+.051,0)
				k.beam(mark-X*.029,mark+X*.028+Y*.074,.029,.018,AMBER,K.LIT)
	_beams = _part(_screen,"Access")
	_beams.hide()


# All ten backing sections are a single draw. Tracks are staggered in depth
# behind the two lock stiles, so the sliding panels never cross the glass.
func _panels(dorm: bool) -> void:
	k.sheet = K.Sheet.new()
	var core := Y*(HEAD*.5)
	var boards := K.OAK if dorm else k.paint
	k.box(core,Vector3(_pitch+.012,HEAD-.018,.021),boards,K.WOOD if dorm else K.ENAMEL)
	for s: float in K.SIDES:
		var edge := core+X*s*(_pitch*.5-.018)
		k.box(edge,Vector3(.018,HEAD-.018,.024),K.BEAM if dorm else JADE,K.METAL)
	for y: float in [.17,.74,2.59,3.41]:
		k.box(Y*y,Vector3(_pitch+.005,.092,.024),JADE,K.ENAMEL)
		k.box(Y*(y+.036),Vector3(_pitch+.005,.012,.025),K.GOLD,K.METAL)
	if dorm:
		var p := Y*2.08
		k.box(p,Vector3(.128,.128,.024),k.accent,K.ENAMEL,Basis(Z,PI*.25))
		k.box(p,Vector3(.072,.072,.025),k.paint,K.ENAMEL,Basis(Z,PI*.25))
	else:
		k.box(Y*1.89,Vector3(.037,.864,.024),k.accent,K.ENAMEL)
	_slats.transform_format = MultiMesh.TRANSFORM_3D
	_slats.mesh = k.sheet.mesh()
	_slats.instance_count = 2*(SEGMENTS-1)
	var slats := MultiMeshInstance3D.new()
	slats.multimesh = _slats
	_finish(slats,root,"Shutters")


func _leaf(s: float) -> void:
	var leaf := StaticBody3D.new()
	leaf.name = "Left" if s < 0. else "Right"
	leaf.input_ray_pickable = false
	leaf.collision_mask = 0
	var contact := CollisionShape3D.new()
	contact.shape = _shape
	contact.position.y = HEAD*.5
	leaf.add_child(contact)
	_leaves.append(leaf)
	_contacts.append(contact)
	root.add_child(leaf)
	k.sheet = K.Sheet.new()
	var x := X*(s*_pitch*.5)
	var mid := x+Vector3(0,HEAD*.5,.061)
	k.box(mid,Vector3(_pitch,HEAD-.018,.025),JADE,K.ENAMEL)
	k.box(mid-X*s*(_pitch*.5-.014),Vector3(.028,HEAD-.018,.041),GASKET,K.METAL)
	k.box(mid+X*s*(_pitch*.5-.034),Vector3(.022,HEAD-.024,.031),K.GOLD,K.METAL)
	# Outgoing chevrons are always visible on the unkeyed escape side.
	var back := x+Vector3(0,LOCK_Y,.042)
	for d: float in K.SIDES:
		k.beam(back+Vector3(-s*.056,d*.129,0),back+X*s*.051,.035,.012,MINT,K.LIT)
	var lock := x+Vector3(0,LOCK_Y,.079)
	if s > 0.:
		plate(lock,Vector3(.248,.352,.032),.064,BRONZE,K.METAL)
		plate(lock+Z*.014,Vector3(.217,.318,.012),.048,GASKET)
	else:
		for y: float in [.87,1.72]:
			k.rod(x+Vector3(0,y,.066),x+Vector3(0,y,.099),.041,K.GOLD)
		k.rod(x+Vector3(0,.87,.093),x+Vector3(0,1.72,.093),.017,BRONZE)
	_part(leaf,"Stile")
	if s > 0.:
		_free = _symbol(lock+Z*.027,true)
		_locked = _symbol(lock+Z*.027,false)
		_lamp = MeshInstance3D.new()
		_lamp.mesh = _locked
		_finish(_lamp,leaf,"Lock")


func _symbol(p: Vector3, released: bool) -> ArrayMesh:
	k.sheet = K.Sheet.new()
	var light := MINT if released else AMBER
	var rise := .119 if released else .087
	pipe(PackedVector3Array([p+Vector3(-.058,-.01,0),p+Vector3(-.058,rise-.028,0),
			p+Vector3(-.032,rise,0),p+Vector3(.032,rise,0),p+Vector3(.058,rise-.028,0),
			p+Vector3(.058,.05 if released else -.01,0)]),.012,light,K.LIT)
	plate(p-Y*.044,Vector3(.164,.113,.014),.022,light,K.LIT)
	k.rod(p-Y*.031,p-Y*.031+Z*.012,.021,GASKET)
	k.box(p+Vector3(0,-.061,.009),Vector3(.018,.041,.009),GASKET,K.METAL)
	return k.sheet.mesh()


# Set just above the planter, below the usual on-screen task. No numbering
# on the public facades, no plate across the opening or the street socket.
func _plaque(main: bool) -> void:
	k.sheet = K.Sheet.new()
	var p := Vector3(-half-.88,1.57,.43 if main else .39)
	for s: float in K.SIDES:
		var peg := p+X*s*.39
		k.rod(Vector3(peg.x,peg.y,.114),peg,.043,BRONZE)
	plate(p,Vector3(1.174,.366,.104),.107,K.GOLD,K.METAL)
	plate(p+Z*.048,Vector3(1.112,.317,.036),.081,JADE)
	for s: float in K.SIDES:
		var pin := p+X*s*.505
		k.rod(pin+Z*.06,pin+Z*.075,.017,K.GLINT)
	_part(root,"Suite")
	_number = Label3D.new()
	_number.name = "RoomNumber"
	_number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_number.font_size = 84
	_number.pixel_size = .0037
	_number.outline_size = 0
	_number.double_sided = false
	_number.modulate = K.MILK
	_number.position = p+Z*.071
	_number.visibility_range_end = 26.
	_number.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_number)
