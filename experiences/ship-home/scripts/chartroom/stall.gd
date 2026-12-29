# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Field cartographer's bay. All quantities and work timing belong to the host.
const Chart := preload("res://scripts/chartroom/chart.gd")
const Paint := preload("res://shaders/chartroom/vellum.gdshader")
const CANOPIES := {
	"terrace": preload("res://assets/frontier/chartroom/sounder_terrace.res"),
	"estuary": preload("res://assets/frontier/chartroom/sounder_estuary.res"),
	"basin": preload("res://assets/frontier/chartroom/sounder_basin.res")
}
const Booth := preload("res://assets/frontier/chartroom/sounder_booth.res")
const Desk := preload("res://assets/frontier/chartroom/sounder_desk.res")
const Dividers := preload("res://assets/frontier/chartroom/sounder_dividers.res")
const Blank := preload("res://assets/frontier/chartroom/sounder_blank.res")
const Sealed := preload("res://assets/frontier/chartroom/sounder_sealed.res")
const Table := preload("res://assets/frontier/chartroom/sounder_table.res")
const Blind := preload("res://assets/frontier/chartroom/sounder_blind.res")
const Pen := preload("res://assets/frontier/chartroom/sounder_pen.res")
const Seal := preload("res://assets/frontier/chartroom/sounder_seal.res")
const Driver := preload("res://assets/frontier/chartroom/sounder_driver.res")
const Pinion := preload("res://assets/frontier/chartroom/sounder_pinion.res")
const Boom := preload("res://assets/frontier/chartroom/sounder_boom.res")
const Wrist := preload("res://assets/frontier/chartroom/sounder_wrist.res")

# Hull lacquer, dyed canvas, and the colour of high ground in the island inks.
const PALETTE := {
	"orchard": ["24676a","ff9d54","71a256"], "autumn": ["5a3643","eb813d","cd6943"],
	"reed": ["216177","7ed7ae","4da38f"], "prism": ["473773","ad93ec","9a74ba"],
	"fen": ["234e46","dab862","538d70"], "steppe": ["904237","f5bd55","c39248"],
	"ember": ["253f59","eb5a43","c36046"]
}
const TRADE := ["council","research","nursery","range","mine","fishery",
		"glass","loom","homes","coolant","lodge","exchange"]
const RAKE := Transform3D(Vector3.RIGHT,Vector3(0,.8660254,-.5),
		Vector3(0,.5,.8660254),Vector3(1.2,1.49,-.05))
const CENTRE := Vector2(.699,.083)
const STAMP := Vector2(-.524,-.411)
const COMPASS := Vector3(-.821,.822,-.344)
const REACH := .598
const SPAN := .632
const PARK := Vector2(.433,.368)
var _root: Node3D
var _table: Node3D
var _book: Chart
var _finish: ShaderMaterial
var _light: int
var _day: float
var _ink := Vector4.ONE * -1.
var _conditions := Vector4.ONE * -1.
var _work := -2.
var _cover := -1.
var _paper: MultiMeshInstance3D
var _charts: MultiMeshInstance3D
var _dividers: MeshInstance3D
var _blind: MeshInstance3D
var _wheel: MeshInstance3D
var _pinion: MeshInstance3D
var _boom: MeshInstance3D
var _wrist: MeshInstance3D
var _nib: MeshInstance3D
var _press: MeshInstance3D


static func _divider_pose(work: float) -> Transform3D:
	var arc := smoothstep(.06,.76,work)
	var lift := 1. - smoothstep(.0,.06,work) + smoothstep(.76,.82,work)
	return Transform3D(Basis(Vector3.UP,-TAU*arc),COMPASS + Vector3.UP*(.007*lift))


## The touch surface, before adding palm thickness. Side is the sign of stall X.
static func hand_target(work: float, side: int) -> Vector3:
	if side < 0:
		return _divider_pose(clampf(work,.0,1.)) * Vector3(.048,.067,0)
	return Vector3(-.437,.846,-.344)


func build(spec: Dictionary) -> void:
	drop()
	_light = spec.get("light",1)
	_day = clampf(spec.get("day",1.),0.,1.)
	var entry: Dictionary = spec.get("entry",{})
	_book = Chart.new(entry.get("land",{}))
	var colors: Array = PALETTE.get(spec.get("biome","orchard"),PALETTE.orchard)
	_finish = ShaderMaterial.new()
	_finish.shader = Paint
	_finish.set_shader_parameter("soundings",_book.plate)
	_finish.set_shader_parameter("berth",_book.berth)
	_finish.set_shader_parameter("charted",not _book.edge.is_empty())
	for i in 3:
		var c := Color(colors[i])
		_finish.set_shader_parameter(["hull","silk","summit"][i],Vector3(c.r,c.g,c.b))
	var shop := maxi(0,TRADE.find(spec.get("craft","")))
	var street := maxi(0,["gallery","elbow","mews"].find(spec.get("layout","")))
	_finish.set_shader_parameter("district",Vector3(shop,street,int(spec.get("seed",0))%401))
	_root = Node3D.new()
	_root.name = "SurveyStation"
	add_child(_root)
	_part(_root,"ChartChest",Booth)
	_part(_root,"Canopy",CANOPIES.get(spec.get("style","terrace"),CANOPIES.terrace))
	_part(_root,"Desk",Desk)
	_dividers = _part(_root,"Dividers",Dividers)
	_paper = _rack("Paper",Blank)
	_charts = _rack("Sealed",Sealed)
	_table = Node3D.new()
	_table.name = "Plotter"
	_table.transform = RAKE
	_root.add_child(_table)
	_part(_table,"DrawingBoard",Table)
	_blind = _part(_table,"Blind",Blind)
	_wheel = _part(_table,"Flywheel",Driver)
	_wheel.position = Vector3(CENTRE.x,CENTRE.y,.049)
	_pinion = _part(_table,"Pinion",Pinion)
	_pinion.position = _wheel.position - Vector3.UP*.225
	_boom = _part(_table,"Beam",Boom)
	_wrist = _part(_table,"Wrist",Wrist)
	_nib = _part(_table,"Pen",Pen)
	_press = _part(_table,"Seal",Seal)
	tick(.0,Vector3.ZERO,{})


func _mount(node: GeometryInstance3D, parent: Node3D, title: String) -> void:
	node.name = title
	node.material_override = _finish
	node.layers = _light
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func _part(parent: Node3D, title: String, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	_mount(node,parent,title)
	return node


static func roll_pose(mesh: Mesh, slot: int) -> Transform3D:
	# Upright paper tubes on the right, horizontal pigeonholes on the left.
	var at := Vector3(2.146+.153*slot,.897,.236) if mesh==Blank else Vector3(-2.052,.977+.149*slot,.298)
	return Transform3D(Basis.IDENTITY,at)


func _rack(title: String, mesh: Mesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var rack := MultiMesh.new()
	rack.transform_format = MultiMesh.TRANSFORM_3D
	rack.mesh = mesh
	rack.instance_count = 3
	for i in rack.instance_count:
		rack.set_instance_transform(i,roll_pose(mesh,i))
	node.multimesh = rack
	_mount(node,_root,title)
	return node


func tick(dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _root or dt<0. or not is_finite(dt):
		return
	var phase := clampi(state.get("phase",0),0,5)
	var busy := phase==3 and bool(state.get("staffed",false)) and not _book.edge.is_empty()
	var work := clampf(state.get("work",.0),0.,1.) if busy else -1.
	var light := clampf(state.get("day",_day),0.,1.)
	var flags := Vector4(phase,light,float(state.get("focus",false)),float(busy))
	if flags != _conditions:
		_conditions = flags
		_finish.set_shader_parameter("shift",flags)
	var goal := 1. if phase==0 else .0
	if goal!=_cover:
		# On reveal, skip and immediate resumption the nib must have a clear desk.
		_cover = goal if dt==.0 or busy else move_toward(_cover,goal,dt*2.65)
		_blind.visible = _cover>.0
		_finish.set_shader_parameter("cover",_cover)
	var stock := clampi(state.get("stock",0),0,3)
	var ready := clampi(state.get("ready",0),0,3)
	var progress := smoothstep(.06,.76,work) if busy else float(phase>=4)
	var wax := float(phase==4 or (busy and work>=.88))
	var markers := Vector4(progress,wax,stock,ready)
	if markers.z!=_ink.z:
		_paper.multimesh.visible_instance_count = stock
		_paper.visible = stock>0
	if markers.w!=_ink.w:
		_charts.multimesh.visible_instance_count = ready
		_charts.visible = ready>0
	if markers!=_ink:
		_ink = markers
		_finish.set_shader_parameter("inks",markers)
	if work!=_work:
		_work = work
		_stroke(work,progress)


func _stroke(work: float, progress: float) -> void:
	var arc := smoothstep(.0,.96,work)
	_wheel.rotation.z = arc*TAU
	_pinion.rotation.z = PI/16. - arc*TAU*1.5
	_dividers.visible = work>=0.
	_dividers.transform = _divider_pose(work)
	var travel := smoothstep(.0,.043,work)-smoothstep(.811,.92,work)
	var touch := smoothstep(.043,.06,work)-smoothstep(.76,.811,work)
	var target := PARK.lerp(_book.point(progress),travel)
	_nib.position = Vector3(target.x,target.y,.057*(1.-touch))
	# The die travels on a separate pair of rails. Slide, impress, lift, return.
	var reach := smoothstep(.718,.817,work)-smoothstep(.943,1.,work)
	var pressure := smoothstep(.817,.88,work)-smoothstep(.88,.943,work)
	_press.position = Vector3(STAMP.x-.097*(1.-reach),STAMP.y,.075*(1.-pressure))
	_aim(target)


func _aim(at: Vector2) -> void:
	# Two fixed length links. Take the upper intersection of the two circles
	# so the elbow always clears the register and never flips across the paper.
	var ray := at - CENTRE
	var u := ray.normalized()
	var d := ray.length()
	var along := (d*d + REACH*REACH - SPAN*SPAN)/(2.*d)
	var out := sqrt(maxf(.0,REACH*REACH-along*along))
	var joint := CENTRE + u*along + Vector2(u.y,-u.x)*out
	_boom.transform = Transform3D(Basis(Vector3.BACK,(joint-CENTRE).angle()),
			Vector3(CENTRE.x,CENTRE.y,.105))
	_wrist.transform = Transform3D(Basis(Vector3.BACK,(at-joint).angle()),
			Vector3(joint.x,joint.y,.162))


func drop() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	_table = null
	_finish = null
	_book = null
	_paper = null
	_charts = null
	_dividers = null
	_blind = null
	_wheel = null
	_pinion = null
	_boom = null
	_wrist = null
	_nib = null
	_press = null
	_ink = Vector4.ONE * -1.
	_conditions = Vector4.ONE * -1.
	_cover = -1.
	_work = -2.
