# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One inhabited undercroft. The host owns the visit, people, food and time.
## All meshes, contacts and camera cuts are local to the shared room root.

const Hull := preload("hull.gd")
const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const Lamps := preload("res://scripts/lantern/lanterns.gd")
const Amber := preload("res://shaders/hearth/amber.gdshader")
const ART := "res://assets/frontier/hearth/"
# Window light, bank, joinery and the family warp.
const GARDENS := {
	"orchard": ["92cef5","669750","178176","c24739"],
	"autumn": ["ffb875","b47845","226571","b63831"],
	"steppe": ["f4ba88","b46940","1c7778","a93f32"],
	"reed": ["94d4d0","7e9d53","267169","c35e29"],
	"fen": ["71a6b6","295958","26636f","a13958"],
	"prism": ["bfb7ff","557dba","4a4c93","b13864"],
	"ember": ["ed9073","8b4247","75344d","ce5032"]
}
const TRADES := {
	"fishery":"2b8d9c", "nursery":"679442", "range":"c18331", "lodge":"9b4a34",
	"mine":"ad3f2b", "council":"625797", "homes":"c9544b", "exchange":"28817a",
	"research":"44639c", "loom":"b82e59", "glass":"774f9e", "coolant":"1b8dab"
}

var _finish: ShaderMaterial
var _floor: Hull
var _cook: OmniLight3D
var _wheel: OmniLight3D
var _threads: MeshInstance3D
var _blooms: MeshInstance3D
var _day := .0
var _clock := .0
var _stage := -1
var _layer := 1


static func _color(swatch: String) -> Vector3:
	var rgb := Color(swatch)
	return Vector3(rgb.r, rgb.g, rgb.b)


func _mount(key: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key.to_pascal_case()
	part.mesh = load(ART + key + ".res") as ArrayMesh
	part.material_override = _finish
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = _layer
	part.extra_cull_margin = .16
	add_child(part)
	return part


func _pool(label: String, at: Vector3, tint: Color, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.layers = _layer
	light.light_cull_mask = _layer
	light.position = at
	light.light_color = tint
	light.omni_range = radius
	light.omni_attenuation = 1.18
	light.shadow_enabled = false
	add_child(light)
	return light


func _halation() -> void:
	# Soft fringes are a single batch of depth-tested diffusers, not light nodes.
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	Lamps.spot(batch, Vector3(0,2.73,-1.38), 1.17, .251, Lamps.AMBER)
	Lamps.spot(batch, Vector3(0,2.876,2.26), .788, .228, Lamps.AMBER)
	Lamps.spot(batch, Vector3(0,2.189,4.111), .689, .094, Lamps.PILOT)
	for side: float in [-1.,1.]:
		for j: float in [-1.,1.]:
			Lamps.spot(batch, Vector3(side*4.027,2.082,.8+j*.966), .531, .121, Lamps.AMBER)
		Lamps.spot(batch, Vector3(side*1.877,1.385,-6.05), .625, .159, Lamps.PILOT)
	var glow := ShaderMaterial.new()
	glow.shader = Lamps.HALATION
	batch.set_material(glow)
	var diffusers := MeshInstance3D.new()
	diffusers.name = "Diffusers"
	diffusers.mesh = batch.commit()
	diffusers.extra_cull_margin = 1.479
	diffusers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diffusers.layers = _layer
	add_child(diffusers)


func build(spec: Dictionary) -> void:
	if _finish:
		return
	var biome := str(spec.get("biome","orchard"))
	var style := str(spec.get("style","terrace"))
	var layout := str(spec.get("layout","mews"))
	var craft := str(spec.get("craft","homes"))
	if not GARDENS.has(biome):
		biome = "orchard"
	if not TRADES.has(craft):
		craft = "homes"
	if style not in ["terrace","basin","estuary"]:
		style = "terrace"
	if layout not in ["mews","gallery","elbow"]:
		layout = "mews"
	var seed_value := int(spec.get("seed",str(spec.get("key","")).hash()))
	_layer = int(spec.get("light",1))
	_clock = float(seed_value % 1021)*TAU/1021.
	_finish = ShaderMaterial.new()
	_finish.shader = Amber
	_finish.set_shader_parameter("grain",Wharf._map("grain"))
	for key in ["parquet","wool"]:
		var surface := load(ART+key+".res") as Image
		_finish.set_shader_parameter(key,ImageTexture.create_from_image(surface))
	var swatches: Array = GARDENS[biome]
	var family := _color(swatches[3])
	var craft_color := _color(TRADES[craft])
	var warp := float((seed_value / 29) % 73)/72.
	_finish.set_shader_parameter("sky",_color(swatches[0]))
	_finish.set_shader_parameter("bank",_color(swatches[1]))
	_finish.set_shader_parameter("trim",_color(swatches[2]).lerp(craft_color,.16*warp))
	_finish.set_shader_parameter("fabric",family.lerp(craft_color,.36*warp))
	_finish.set_shader_parameter("trade",craft_color)
	_finish.set_shader_parameter("phase",float(seed_value%317)*TAU/317.)
	_finish.set_shader_parameter("pattern",float((seed_value/17)%3))
	for module in ["boards","west","east","envelope","entrance","service","buffet",
			"table","court","vault_"+style,"garden_"+biome,"cloth_"+layout,"trade_"+craft]:
		_mount(module)
	_threads = _mount("ribbons")
	_blooms = _mount("wreaths")
	_halation()
	# The house is lightmapped. Only people and service ware need the two pools.
	_cook = _pool("IronRange",Vector3(-3.03,1.61,.8),Color("ffae69"),2.196)
	_wheel = _pool("TableLight",Vector3(0,2.349,-1.38),Color("ffcf94"),3.93)
	_floor = Hull.new()
	add_child(_floor)
	_floor.build(int(spec.get("layer",1)))
	_stage = -1
	show()
	tick(.0,global_position if is_inside_tree() else Vector3.ZERO,spec)


func tick(dt: float, eye_global: Vector3, state: Dictionary) -> void:
	if not _finish:
		return
	var stage := clampi(int(state.get("stage",_stage)),0,2)
	if stage != _stage:
		_threads.visible = stage >= 1
		_blooms.visible = stage >= 2
		_stage = stage
	_day = clampf(float(state.get("day",_day)),.0,1.)
	var heat := clampf(float(state.get("heat",.0)),.0,1.)
	var toast := clampf(float(state.get("toast",.0)),.0,1.)
	var meal := 1. if state.get("ready",false) else .0
	var guests := clampi(int(state.get("guests",0)),0,2)
	# Explicit motion clock. A paused view doesn't accumulate minutes of wind.
	if is_inside_tree() and eye_global.distance_squared_to(global_position) < 32.*32.:
		_clock = fposmod(_clock + clampf(dt,.0,.25),TAU*80.)
	_finish.set_shader_parameter("time_light",Vector4(_clock,_day,heat,_stage))
	_finish.set_shader_parameter("sitting",Vector4(meal,guests,toast,int(state.get("talking",-1))))
	_cook.light_energy = lerpf(.91,.53,_day)+heat*(.77+.052*sin(9.*_clock))
	_wheel.light_energy = lerpf(1.48,.843,_day)+.091*meal+.064*toast


# Resolve the horizontal bearing first, then the elevation. This moves the
# subject to 32%,40% of a 16:9 frame without introducing any roll.
static func _frame(eye: Vector3, subject: Vector3) -> Transform3D:
	var tangent := tan(deg_to_rad(25.))
	var ray := Vector3(-.36*(16./9.)*tangent,.2*tangent,-1.).normalized()
	var d := eye.direction_to(subject)
	var flat := Vector3(d.x,0,d.z)
	var yaw := asin(ray.x/flat.length())
	var basis_xz := Basis(Vector3.UP,yaw)*Basis.looking_at(flat)
	var pitch := atan2(d.y,-d.dot(basis_xz.z))-atan(.2*tangent)
	return Transform3D(basis_xz*Basis(Vector3.RIGHT,pitch),eye)


func lens(key: String) -> Transform3D:
	match key:
		"stove":
			return _frame(Vector3(-1.874,1.56,1.819),Vector3(-3.52,1.162,.8))
		"shelf":
			return _frame(Vector3(.447,1.912,1.44),Vector3(3.52,1.034,.8))
		"table":
			return _frame(Vector3(2.22,1.959,3.737),Vector3(0,.94,-1.38))
		_:
			var eye := Vector3(-1.857,1.572,2.834)
			return Transform3D(Basis.looking_at(Vector3(.264,1.687,-2.877)-eye),eye)


func drop() -> void:
	if not _finish:
		return
	hide()
	_floor.collision_layer = 0
	_cook = null
	_wheel = null
	_floor = null
	_threads = null
	_blooms = null
	_finish = null
	for part in get_children():
		part.queue_free()
