# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One detached indoor volume per visit. The host owns admission, placement,
## controls, guidance, camera, time, transactions and all return paths.
const Survey = preload("../survey.gd")
const Worker = preload("res://scripts/frontier_art/worker.gd")
const Wharf = preload("res://scripts/pier03/wharf/wharf.gd")
const Lamps = preload("res://scripts/lantern/lanterns.gd")
const Palette = preload("res://scripts/island_biome.gd")
const Words = preload("res://scripts/game_language.gd")
const Floor = preload("floor.gd")
const Hall = preload("res://scripts/roofcraft/hall.gd")
const ROOT := "res://assets/frontier/inside/"
# The underside of a crown island can extend well past 465 m. Keep even
# the far plane of the visitor camera clear of the solid, two-sided shelf.
const OFFSET := Vector3(0,-1024,0)
const TRADES := {
	"mine":["a83222","fitter"], "council":["534692","scholar"],
	"nursery":["398242","botany"], "research":["31468f","scholar"],
	"exchange":["117976","attendant"], "fishery":["0c638c","fitter"],
	"range":["ab712d","botany"], "lodge":["546231","traveller"],
	"homes":["b74238","kitchen"], "loom":["ab2c61","resident"],
	"glass":["7344a7","scholar"], "coolant":["157c92","fitter"]
}
const TIMBER := {"fen":"236469", "reed":"417972", "prism":"48638a",
	"ember":"7c3834", "steppe":"a65a34", "orchard":"3a8053", "autumn":"a74429"}
const NAMES := ["Ari", "Odo", "Mei", "Iori", "Rue", "Koa", "Eli", "Umi", "Rio", "Noa", "Paz", "Suri", "Yuki", "Nao", "Remi", "Tavi"]

# All indoor positions are room-local metres, with a clear aisle along -Z.
# Enter a little left of the bell. A centred boom then leaves the worker
# and handoff visible, and walking straight ahead reaches the counter.
var spawn := Vector3(-1.218,.08,.573)
var yaw := -.169
var gate := Vector3(-1.038,0,3.931)
var desk := Vector3(-.329,.827,-1.509)
var approach := Vector3(-.89,0,-.804)
var craft: String
var worker_name: String:
	get:
		return craftsperson(_site) if not _site.is_empty() else ""
var _site: String
var worker: Worker
var _paint: ShaderMaterial
var _sample: MeshInstance3D
var _drive: MeshInstance3D
var _centre: Vector3
var _bell: MeshInstance3D
var _task: OmniLight3D
var _clock := .0
var _pose := -1.
var _phase := .0
var _speed := 1.
var _reply := 0.


## Field-local threshold on the left of the existing external display.
## The basis Z points away from the facade, onto the public porch.
static func door(plan: Survey) -> Transform3D:
	for lot in plan.plots:
		if lot.kind == "workshop":
			var frame := Transform3D(Basis(Vector3.UP, lot.yaw), Vector3(lot.center[0],lot.center[1],lot.center[2]))
			return frame.translated_local(Vector3(-.22*lot.width,.2,.5*lot.depth+.104))
	return Transform3D(Basis.IDENTITY, Vector3.INF)


## A display name only. The rig, shift and any host records use the site key.
static func craftsperson(key: String) -> String:
	var index: int = (key+"/workshop/name").hash()%NAMES.size()
	return Words.t(NAMES[index],"frontier-workshop")


static func _rgb(code: String) -> Vector3:
	var c := Color(code)
	return Vector3(c.r,c.g,c.b)


func _mount(key: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = key.replace("/","_").to_pascal_case()
	node.mesh = load(ROOT+key+".res")
	node.material_override = _paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _lamps() -> void:
	# The room is baked. One small shadowless light brings the field-lit
	# worker and pilot into the same warm pool at the worktop after dusk.
	_task = OmniLight3D.new()
	_task.name = "TaskLight"
	_task.position = Vector3(.34,1.636,-1.399)
	_task.omni_range = 1.962
	_task.light_color = Color("ffd09e")
	_task.light_energy = .786
	_task.shadow_enabled = false
	add_child(_task)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.,1.]:
		Lamps.spot(st, Vector3(1.12*s,1.986,-1.51),.914,.167,Lamps.AMBER)
		Lamps.spot(st, Vector3(-1.038+.744*s,1.264,3.971),.732,.112,Lamps.SEA)
		for z: float in [-1.106,2.197]:
			Lamps.spot(st, Vector3(3.486*s,1.807,z),.656,.109,Lamps.AMBER)
	Lamps.spot(st, Vector3(0,2.57,1.164),1.193,.232,Lamps.AMBER)
	Lamps.spot(st, desk,.494,.086,Lamps.SEA)
	var finish := ShaderMaterial.new()
	finish.shader = Lamps.HALATION
	st.set_material(finish)
	var lights := MeshInstance3D.new()
	lights.name = "LampGlass"
	lights.mesh = st.commit()
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights.extra_cull_margin = 1.2
	add_child(lights)


func build(plan: Survey, walk_layer: int) -> void:
	if _paint:
		return
	name = "WindWorkshop"
	craft = plan.craft
	_site = plan.key
	var coast: Dictionary = Palette.PALETTES[plan.biome]
	_paint = ShaderMaterial.new()
	_paint.shader = preload("mill.gdshader")
	_paint.set_shader_parameter("grain",Wharf._map("grain"))
	_paint.set_shader_parameter("parquet",ImageTexture.create_from_image(load(ROOT+"floor.res") as Image))
	_paint.set_shader_parameter("from_world",global_transform.affine_inverse())
	_paint.set_shader_parameter("sky",_rgb(coast.haze))
	_paint.set_shader_parameter("hill",_rgb(coast.ground))
	_paint.set_shader_parameter("trim",_rgb(TIMBER[plan.biome]))
	_paint.set_shader_parameter("trade",_rgb(TRADES[craft][0]))
	for part in ["flanks","cabinets","sundries"]:
		_mount("room/"+part)
	_mount("sill/"+plan.biome)
	var bay := _mount("work/"+craft)
	var contacts := bay.mesh.get_meta("contacts") as Image
	_paint.set_shader_parameter("benches",ImageTexture.create_from_image(contacts))
	_drive = _mount("drive/"+craft)
	_centre = _drive.mesh.get_meta("pivot")
	_drive.position = _centre
	_sample = _mount("sample/"+craft)
	_bell = _mount("moving/bell")
	_lamps()
	var floor_body := Floor.new()
	add_child(floor_body)
	floor_body.fit(walk_layer)
	Hall.fit(floor_body,plan,_paint)
	var id := plan.key+"/workshop"
	worker = Worker.new()
	add_child(worker)
	worker.outfit(id,TRADES[craft][1],Color(TRADES[craft][0]))
	worker.name = "Craftworker"
	worker.position = Vector3(.426,.182,-2.237)
	_phase = Survey.Seed.sample(id+"/phase")*TAU
	_speed = .84 + .32*Survey.Seed.sample(id+"/drive")
	tick(0.,spawn)


func illuminate(day: float) -> void:
	if _paint:
		_paint.set_shader_parameter("day",clampf(day,0.,1.))
		_task.light_energy = lerpf(2.06,.786,clampf(day,0.,1.))


func outside(feet: Vector3) -> bool:
	return not feet.is_finite() or absf(feet.x)>3.91 or absf(feet.z)>4.37 or feet.y < -1.12 or feet.y>4.05


func nearby(feet: Vector3) -> String:
	if not worker or outside(feet) or absf(feet.y)>.73:
		return ""
	if feet.distance_squared_to(gate)<1.47*1.47:
		return "gate"
	if feet.z > -1.45 and feet.distance_squared_to(desk)<1.836*1.836:
		return "desk"
	return ""


## Only a visual acknowledgement. Host calls this after a successful action.
func react() -> void:
	_reply = 1.92
	_pose = -1.


func tick(dt: float, feet: Vector3) -> void:
	if not worker or not feet.is_finite() or not is_finite(dt) or dt<0.:
		return
	_clock += dt
	_reply = maxf(0.,_reply-dt)
	var t := _clock*_speed + _phase
	match craft:
		"mine":
			var cycle := fposmod(t*.623,1.)
			_drive.position.y = _centre.y+.419*smoothstep(.14,.74,cycle)*(1.-smoothstep(.773,.967,cycle))
		"exchange", "range":
			_drive.rotation.z = -.91*t
		"coolant":
			_drive.rotation.z = -3.06*t
		"loom":
			_drive.position.x = _centre.x+.527*sin(2.47*t)
		"fishery", "lodge":
			_drive.rotation.z = .122*sin(1.96*t)
		"research":
			var stage := t*.83
			_drive.rotation.y = (floorf(stage)+smoothstep(.0,.569,fposmod(stage,1.)))*TAU/6.
		_:
			_drive.rotation.y = t*.65
	if _clock-_pose < .032:
		return
	_pose = _clock
	if craft == "homes":
		_paint.set_shader_parameter("flame",t)
	var time := 1.92-_reply
	var pass_item := smoothstep(.04,.56,time)*smoothstep(.0,.46,_reply)
	var press := smoothstep(.0,.074,time)*(1.-smoothstep(.075,.23,time))
	_paint.set_shader_parameter("reply",pass_item)
	_paint.set_shader_parameter("feet",feet)
	_bell.position = Vector3(-.329,.842-.031*press,-1.586)
	var delta := feet-worker.position
	# A short glance up as the door opens. At a distance the craftworker
	# then returns to the tray until a visitor comes to the counter.
	var welcome := smoothstep(.13,.62,_clock)*(1.-smoothstep(1.74,2.61,_clock))
	var attend := 1.-smoothstep(1.86,3.23,delta.length())
	attend = maxf(attend,welcome*(1.-smoothstep(3.52,4.72,delta.length())))
	attend *= smoothstep(.32,1.05,delta.z)
	var glance := clampf(atan2(delta.x,maxf(.1,delta.z)),-.78,.78)
	var nod := .262*sin(PI*smoothstep(.36,.99,time))
	worker.look_at_work(_clock,lerpf(.39,-.057,attend)+nod,
			lerpf(.16*sin(t),glance,attend),.147+.131*pass_item)
	_sample.position = Vector3(.426,.694,-1.951+.018*sin(2.061*t)+.092*pass_item)
	_sample.rotation.y = .061*sin(t*2.613)*(1.-pass_item)
	_paint.set_shader_parameter("tray_z",_sample.position.z)
	for s: float in [-1.,1.]:
		var grip := _sample.transform*Vector3(.184*s,.074,-.092)
		worker.hold_at(s>0.,grip,-1.094,-s*.16)
