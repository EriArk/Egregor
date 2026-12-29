# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The terminal is mounted only during a visit. Coordinates, eyes and
## cameras are local to its floor. The caller alone owns the commission.
const Ports := preload("../anchorages/port.gd")
const Kit := preload("../frontier_art/kit.gd")
const Terrace := preload("terrace.gd")
const Fitter := preload("fitter.gd")
const Overlook := preload("overlook.gd")
const PAINT := preload("res://shaders/copper_port/enamel.gdshader")
const ROOT := "res://assets/frontier/copper_port/copper_port_"
const OFFSET := Vector3(11.4,33.,133.)
const DOOR := Vector3(0.,0.,7.)
const CLUE := Vector3(-5.2,0.,-.45)
const STATION := Vector3(5.2,0.,-.45)
const VISTA := Vector3(0.,0.,-8.45)
const TUG := Vector3(-14.22,2.67,-12.82)
const SADDLE := Vector3(-4.08,1.96,-23.49)
const NOTCH := Vector3(-.925,1.748,.325)
const PIERS := [Color("ff4b35"),Color("41eeff"),Color("ffcc48"),Color("7cf27c")]
const UNIONS := [Color("ffdf83"),Color("96baff"),Color("ff7434")]
enum { DELAY, PUMPS, CLEAR, ORE }

var family := ""
var _paint: ShaderMaterial
var _board: Node3D
var _shop: Node3D
var _worker: Fitter
var _sky := Overlook.new()
var _index: MeshInstance3D
var _block: MeshInstance3D
var _wheel: MeshInstance3D
var _pressure: MeshInstance3D
var _saddle: MeshInstance3D
var _carrier: MeshInstance3D
var _ore: MeshInstance3D
var _water: MeshInstance3D
var _escort: MeshInstance3D
var _mode := -1
var _access := -1
var _growth := -1.
var _time := .0
var _lane := .0
var _fluid := .0
var _notch := 0
var _fixed := false
var _relief := false
var _offset := .0


func points() -> Dictionary:
	return {"door":DOOR, "clue":CLUE, "station":STATION, "vista":VISTA}


func contains(at: Vector3) -> bool:
	return Terrace.encloses(at)


static func _shop_frame(point: Vector3, bearing: float) -> Transform3D:
	var axes := Basis(Vector3.UP,bearing)
	return Transform3D(axes,point-axes.z*2.52)


func lens(key: String) -> Transform3D:
	match key:
		"clue":
			return _shop_frame(CLUE,1.12) * Transform3D(Basis.IDENTITY,
					Vector3(.548,1.756,4.52)).looking_at(Vector3(.701,1.51,.13))
		"station":
			return _shop_frame(STATION,-1.12) * Transform3D(Basis.IDENTITY,
					Vector3(-.65,1.52,4.12)).looking_at(Vector3(.14,1.049,.45))
		"vista":
			return Transform3D(Basis.IDENTITY,Vector3(.0,1.69,-7.52)).looking_at(Vector3(-.862,3.914,-29.))
	return Transform3D(Basis.IDENTITY,Vector3(.0,1.44,5.8)).looking_at(Vector3(.0,1.69,-3.))


func _asset(parent: Node3D, label: String, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label.to_pascal_case()
	part.mesh = load(ROOT + label + ".res")
	part.position = at
	part.material_override = _paint
	part.lod_bias = .65
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _stall(node: Node3D, label: String, frame: Transform3D) -> void:
	node.name = label
	node.transform = frame
	add_child(node)
	var task := OmniLight3D.new()
	task.name = "TaskLight"
	task.light_color = Color("ffdea5")
	task.light_energy = .74
	task.omni_range = 3.62
	task.position = Vector3(-.28,2.45,1.34)
	task.distance_fade_enabled = true
	task.distance_fade_begin = 6.3
	task.distance_fade_length = 3.2
	node.add_child(task)


static func _rgb(tint: Color) -> Vector3:
	return Vector3(tint.r,tint.g,tint.b)


func build(spec: Dictionary) -> void:
	if _paint:
		return
	name = "CopperPort"
	var station: Dictionary = spec.get("entry",{})
	var key := String(station.get("key",spec.get("key","port")))
	family = Ports.distant_style({"key":key})
	var seed_value := int(spec.get("seed",0))
	var biome := String(spec.get("biome","orchard"))
	var pigments: Array = Kit.LIVERY.get(biome,Kit.LIVERY.orchard)
	_offset = float(posmod((key+"/freight").hash()+seed_value,32768))/32768.
	_fixed = spec.get("fixed",false)
	_relief = spec.get("relief",false)
	_notch = posmod(int(spec.get("notch",0)),8)
	var side := int(_offset>.661)
	var enamel: Color = Ports.PIGMENT[family][0]
	enamel = enamel.lerp(Color(pigments[side]),.26+.19*_offset)
	var piping := Color(pigments[1-side]).lerp(Color("ffcf75"),.234)
	_paint = ShaderMaterial.new()
	_paint.shader = PAINT
	_paint.set_shader_parameter(&"grain",Kit.Wharf._map("grain"))
	_paint.set_shader_parameter(&"mosaic",ImageTexture.create_from_image(load(ROOT+"mosaic.res") as Image))
	_paint.set_shader_parameter(&"coat",_rgb(enamel))
	_paint.set_shader_parameter(&"lining",_rgb(piping))
	_asset(self,"deck")
	_asset(self,"rails")
	_asset(self,"gate").lod_bias = 3.88
	_asset(self,family).lod_bias = 2.57
	_board = Node3D.new()
	_shop = Node3D.new()
	_worker = Fitter.new()
	_stall(_board,"Dispatch",_shop_frame(CLUE,1.12))
	_stall(_shop,"PumpWorks",_shop_frame(STATION,-1.12))
	_asset(_board,"dispatch")
	_index = _asset(_board,"index",NOTCH)
	_index.rotation.z = -TAU*_notch/8.
	_block = _asset(_board,"semaphore",Vector3(.309,1.806,.223))
	_asset(_shop,"workshop")
	_wheel = _asset(_shop,"impeller",Vector3(-1.286,1.12,.637))
	_pressure = _asset(_shop,"pointer",Vector3(-1.29,2.143,.279))
	_worker.mount(_shop,key,enamel.lerp(Color("ce563f"),.42),
			_asset(_shop,"spanner"),_asset(_shop,"coupling"))
	var walk := Terrace.new()
	add_child(walk)
	walk.install(int(spec.get("layer",1<<19)),_board.transform,_shop.transform)
	_asset(self,"berth")
	_saddle = _asset(self,"saddle",SADDLE)
	_saddle.lod_bias = 3.1
	var tug := _asset(self,"tug",TUG)
	tug.rotation.y = .241
	# The small handrails, pump seal and spool tell the vessels apart.
	# Hold their detail through the inspection shots at either end of the lane.
	tug.lod_bias = 2.97
	_carrier = _asset(self,"tender")
	_carrier.lod_bias = 5.3
	_ore = _asset(_carrier,"cargo")
	_water = _asset(_carrier,"tanker")
	_escort = _asset(_carrier,"escort",Vector3(-5.42,.0,.0))
	_escort.lod_bias = 5.3
	_sky.mount(self,load(ROOT+"estuary.res") as Image,biome,_offset)
	_apply(.0,DOOR+Vector3.UP*1.2,spec)


func tick(dt: float, eye: Vector3, pose: Dictionary) -> void:
	if not _paint or not is_visible_in_tree() or get_tree().paused or not is_finite(dt) or dt <= .0:
		return
	_apply(dt,eye if eye.is_finite() else DOOR+Vector3.UP*1.2,pose)


func _dispatch(mode: int) -> void:
	_mode = mode
	_paint.set_shader_parameter(&"line",_rgb(PIERS[mode]))
	_ore.visible = mode == ORE
	_water.visible = mode == PUMPS
	_escort.visible = mode == PUMPS
	_block.rotation.z = [.0,.689,1.072,1.466][mode]


static func _unit(value: float, fallback := .0) -> float:
	return clampf(value,.0,1.) if is_finite(value) else fallback


func _apply(dt: float, eye: Vector3, pose: Dictionary) -> void:
	_time += dt
	var fixed: bool = pose.get("fixed",_fixed)
	var relief: bool = pose.get("relief",_relief)
	var mode := ORE if pose.get("freight",false) else (CLEAR if fixed else (PUMPS if relief else DELAY))
	if mode != _mode:
		_dispatch(mode)
	var access := clampi(int(pose.get("access",0)),0,2)
	if access != _access:
		_access = access
		_paint.set_shader_parameter(&"guild",_rgb(UNIONS[access]))
	var working := mode == ORE or mode == PUMPS
	var level := _unit(float(pose.get("water",.0 if fixed else 1.)),.0 if fixed else 1.)
	var growth := _unit(float(pose.get("growth",1. if fixed else .16)))
	if growth != _growth:
		_growth = growth
		_paint.set_shader_parameter(&"orchard",growth)
	var effort := _unit(float(pose.get("effort",.0)))
	var progress := _unit(float(pose.get("progress",.0)))
	var running := maxf(effort,1. if relief and not fixed else (.46 if fixed else .0))
	_pressure.rotation.z = 1.961 - 3.922*level
	_fluid = fposmod(_fluid + dt*running*4.77,TAU)
	_wheel.rotation.z = -_fluid - progress*TAU
	_paint.set_shader_parameter(&"motion",Vector4(fposmod(_time*3.12+_offset*TAU,TAU),
			_fluid,1. if pose.get("found",false) else .0,running))
	# The waiting lighter carries nothing. The water annex and the ore
	# bolster are mutually exclusive, even on a restored or expired job.
	# Lower the yoke clear of the lane before taking a turn. Expired
	# relief away from the pier must not raise it through a passing hull.
	var lift := SADDLE.y if not working and is_zero_approx(_lane) else .61
	_saddle.position.y = move_toward(_saddle.position.y,lift,2.72*dt) if dt>0. else lift
	if working:
		_lane = fposmod(_lane + dt*(.274 if mode == PUMPS else .393),TAU)
	if working or dt==.0:
		_place_carrier()
	_sky.turn(_time)
	_worker.pose(dt,_time,_shop.transform.affine_inverse()*eye,working)


func _place_carrier() -> void:
	var s := sin(_lane)
	var c := cos(_lane)
	var heading := Basis(Vector3.UP,atan2(4.67*s,5.63*c))
	# The tow crosses a shallow swell. Ease the trim in as the saddle
	# lowers, so a restored convoy and a stopped ship do not lurch.
	var underway := smoothstep(.0,1.35,SADDLE.y-_saddle.position.y)
	var trim := atan2(.45*c+.41*s,Vector2(5.63*c,4.67*s).length())
	var lean := (.046+.037*sin(_lane*2.))*underway
	heading = heading*Basis(Vector3.BACK,trim*underway)*Basis(Vector3.RIGHT,lean)
	_carrier.transform = Transform3D(heading,
			Vector3(SADDLE.x+5.63*s,3.27+.45*s-.41*c,SADDLE.z+4.67*(c-1.)))
