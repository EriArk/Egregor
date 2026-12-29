# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Isolated waterworks. The caller is the only owner of evidence, time,
## supply, freight and access decisions. Everything here is reversible art.
const Plan := preload("survey.gd")
const Quarry := preload("quarry.gd")
const ART := "res://assets/frontier/copper_mine/"
const Coat := preload("res://shaders/copper_mine/works.gdshader")
const Flood := preload("res://shaders/copper_mine/sump.gdshader")
const Grain := preload("res://assets/frontier/geodes/oxides.res")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var _gear := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _sump: MeshInstance3D
var _stone := ShaderMaterial.new()
var _parts := {}
var _time := .0
var _phase := .0
var _transit := .0
var _initial := true
var _notch := 0
var _ready_set := false
var _repaired := false
var _bypass := false
var _intake := .0

func points() -> Dictionary:
	return Plan.POINTS.duplicate()

func contains(at: Vector3) -> bool:
	return Plan.inside(at)

func lens(key: String) -> Transform3D:
	var pair: Array = Plan.SHOTS.get(key,Plan.SHOTS.clue)
	return Transform3D(Basis.IDENTITY,pair[0]).looking_at(pair[1],Y)

func _part(title: String, base := Vector3.ZERO, axes := Basis.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title.to_pascal_case()
	node.mesh = load(ART+title+".res")
	node.material_override = _gear
	node.transform = Transform3D(axes,base)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	_parts[title] = node
	return node

func build(spec: Dictionary) -> void:
	if _ready_set: return
	_ready_set = true
	name = "CopperMine"
	var entry: Dictionary = spec.get("entry",{})
	var biome := str(spec.get("biome",entry.get("habitat",{}).get("biome","ember")))
	var seed_id := int(spec.get("seed",0))
	var address := str(spec.get("key",entry.get("key","mine")))
	var rock := Quarry.new()
	var variant := rock.choose(biome,address,seed_id)
	_notch = posmod(int(spec.get("notch",0)),8)
	_repaired = spec.get("fixed",false)
	_bypass = spec.get("relief",false)
	_gear.shader = Coat
	_water.shader = Flood
	_stone.shader = Quarry.Strata
	var pigment := ImageTexture.create_from_image(Grain)
	for paint: ShaderMaterial in [_gear,_water,_stone]:
		paint.set_shader_parameter("grain",pigment)
		rock.pigments(paint)
	rock.excavate(self,_stone)
	_sump = rock.sump(self,_water)
	Plan.fit(self,int(spec.get("layer",1<<19)))
	_part("apron")
	_part("portal")
	_part("tackle",Plan.RACK,Plan.FACE.transposed())
	_part("head",Plan.PIT)
	_part(["bonnet","gable","lantern"][variant],Plan.PIT)
	_part("wheel",Plan.PIT+Plan.PULLEY)
	_part("run",Plan.PIT)
	_part("cage",Plan.PIT)
	_part("counterweight",Plan.PIT+X*Plan.PITCH*2.)
	_part("hoist",Plan.PIT+Y*Plan.PULLEY.y)
	_part("return_line",Plan.PIT+Y*Plan.PULLEY.y+X*Plan.PITCH*2.)
	_part("cart",Plan.PIT)
	_part("staff",Plan.STAFF)
	_part("buoy",Plan.STAFF)
	var rose := _part("notch",Plan.STAFF+Plan.ROSE)
	rose.rotation.z = -_notch*TAU/8.
	_part("pipes")
	for key: String in ["engine","wheelcase","piston","link","needle","column"]:
		_part(key,Plan.PLANT,Plan.FACE)
	_part("fall",Plan.OUTLET)
	_part("landing",Plan.LANDING)
	_part("survey",Plan.LANDING)
	_part("stewards",Plan.LANDING)
	tick(.0,Plan.POINTS.door,spec)
	_initial = true

func _wind(level: float, freight: bool, dt: float) -> void:
	# The mine lift and returning weight use opposite runs of one rope.
	# Stop at the rails. No ore crosses the gap with the cage below them.
	var raised := 1.-smoothstep(.134,.967,level)
	var released := freight and (raised>=.99999 or _transit>.0)
	var destination := 1. if released else .0
	if _initial:
		_transit = destination
	else:
		_transit = move_toward(_transit,destination,dt/3.42)
	var rail := smoothstep(.0,1.,_transit)
	var rise := Plan.STOP*(1.-raised)
	if _transit>.0: rise = .0
	var weight := 1.873-rise
	_parts.cage.position.y = rise
	_parts.counterweight.position.y = weight
	_parts.hoist.scale.y = Plan.PULLEY.y-rise-Plan.TOP
	_parts.return_line.scale.y = Plan.PULLEY.y-weight-.85
	_parts.wheel.rotation.z = -rise/Plan.PITCH
	_parts.cart.position = Plan.PIT+Y*rise-X*(rail*Plan.GALLERY)

func _pump(dt: float, level: float, effort: float, progress: float, fixed: bool, relief: bool) -> void:
	var power := maxf(effort,.73 if relief else (.284 if fixed else .0))
	_phase = fposmod(_phase+dt*(power*4.9),TAU)
	var crank := Basis(Z,-_phase)
	_parts.wheelcase.transform = Transform3D(Plan.FACE*crank,Plan.PLANT+Plan.FACE*Plan.FLY)
	var pin := Plan.FLY+crank.x*Plan.THROW+Z*.166
	var offset := pin.x-Plan.FLY.x
	var rise := sqrt(Plan.BAR*Plan.BAR-offset*offset)
	_parts.link.transform = Transform3D(Plan.FACE*Basis(Z,asin(offset/Plan.BAR)),Plan.PLANT+Plan.FACE*pin)
	_parts.piston.position = Plan.PLANT+Plan.FACE*(pin+Vector3(-offset,rise,0.))
	var pressure := clampf(.07+power*.62+.237*(1.-level)+.05*progress+.037*sin(_phase)*power,.05,1.)
	_parts.needle.transform = Transform3D(Plan.FACE*Basis(Z,lerpf(1.98,-1.98,pressure)),
			Plan.PLANT+Plan.FACE*Plan.DIAL)
	_parts.column.transform = Transform3D(Plan.FACE.scaled(Vector3(1.,.023+level*Plan.HEAD,1.)),
			Plan.PLANT+Plan.FACE*Plan.TUBE)
	_parts.fall.visible = power>.012 and (relief or effort>.012)
	_intake = power

func tick(dt: float, eye: Vector3, pose: Dictionary) -> void:
	if not _ready_set: return
	var fixed := bool(pose.get("fixed",_repaired))
	var relief := bool(pose.get("relief",_bypass)) and not fixed
	var default_level := .0 if fixed else (.34 if relief else 1.)
	var level := clampf(float(pose.get("water",default_level)),.0,1.)
	var progress := clampf(float(pose.get("progress",.0)),.0,1.)
	var effort := clampf(float(pose.get("effort",.0)),.0,1.)
	var access := int(pose.get("access",0))
	var freight := bool(pose.get("freight",false))
	var found := bool(pose.get("found",false))
	_time = fposmod(_time+maxf(.0,dt),128.)
	var tide := lerpf(Plan.LOW,Plan.FLOOD,level)
	_parts.buoy.position.y = tide
	_parts.fall.scale.y = Plan.OUTLET.y-tide+.082
	_parts.survey.visible = access==1
	_parts.stewards.visible = access==2
	_sump.position.y = tide
	_wind(level,freight,dt)
	_pump(dt,level,effort,progress,fixed,relief)
	var cycle := Vector4(_time,tide,1.-level,_intake)
	for paint: ShaderMaterial in [_gear,_water,_stone]:
		paint.set_shader_parameter("cycle",cycle)
	_gear.set_shader_parameter("readout",Vector4(_notch+1,1. if found else 0.,
			2. if fixed else (1. if relief else .0),_transit))
	_stone.set_shader_parameter("claim",float(access))
	_water.set_shader_parameter("look",eye)
	_initial = false
