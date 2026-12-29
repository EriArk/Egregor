# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One set of shared maps and finishes for the selected pressure hall.
## No resource for another family or address needs to be loaded.
const Ports = preload("res://scripts/anchorages/port.gd")
const Wharf = preload("res://scripts/pier03/wharf/wharf.gd")
const Lenses = preload("res://scripts/lantern/lanterns.gd")
const Finish = preload("res://shaders/atrium_finish.gdshader")
const Pane = preload("res://shaders/atrium_pane.gdshader")
const ROOT := "res://assets/atrium/"
const PAINT := {
	"prism": ["6b54ad", "56438a", "654194", "425298"],
	"cinder": ["cb5328", "ad4228", "ca652d", "b13d27"],
	"sounding": ["117b82", "105881", "16766c", "276899"]
}
const UPHOLSTERY := {
	"prism": ["b13864", "168580", "c45d50"],
	"cinder": ["279396", "1e6181", "14947d"],
	"sounding": ["ac3553", "de753c", "da554c"]
}
const HEAD := {"prism":"optical", "cinder":"impeller", "sounding":"sonar"}
const CROPS := ["saffron", "fuchsia", "indigo"]
const STOPS := [-16., 0., 16., 0., -16.]
const CENTRES := {"prism":3.685, "cinder":3.621, "sounding":3.69}
const SEA := Color(.174,.864,1.,.27)
var paint := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var loose: ShaderMaterial
var colour: Color
var trim: Color
var cart: Vector3
var instrument: MeshInstance3D
var spindle: MeshInstance3D
var car: MeshInstance3D
var plant: String
var speed: float
var phase: float
var family: String
var _key: String


func _pick(field: String, choices: Array) -> Variant:
	var sample := Ports.R.Generator.sample(_key + field)
	return choices[floori(sample*choices.size())]


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _init(entry: Dictionary, style: String) -> void:
	family = style
	_key = String(entry.key) + "/atrium/"
	colour = Color(_pick("enamel", PAINT[family]))
	trim = Color(_pick("suede", UPHOLSTERY[family]))
	plant = _pick("nursery", CROPS)
	speed = .81 + .46 * Ports.R.Generator.sample(_key + "drive")
	phase = Ports.R.Generator.sample(_key + "timetable") * TAU
	cart = _pick("freight", [Vector3(-4.62,0,4.61), Vector3(4.52,0,4.57),
			Vector3(-3.79,0,-4.74), Vector3(3.38,0,-4.22)])
	var grain := Wharf._map("grain")
	var panorama := ImageTexture.create_from_image(load(ROOT + family + ".res") as Image)
	glass.shader = Pane
	glass.set_shader_parameter("grain", grain)
	glass.set_shader_parameter("radiance", panorama)
	paint.shader = Finish
	paint.set_shader_parameter("grain", grain)
	paint.set_shader_parameter("radiance", panorama)
	paint.set_shader_parameter("enamel", _rgb(colour))
	paint.set_shader_parameter("trim", _rgb(trim))
	paint.set_shader_parameter("sky", _rgb(Ports.PIGMENT[family][1]))
	paint.set_shader_parameter("cart", Vector2(cart.x, cart.z))
	paint.set_shader_parameter("contacts", ImageTexture.create_from_image(load(ROOT + "contacts.res") as Image))
	loose = paint.duplicate() as ShaderMaterial
	loose.set_shader_parameter("anchored", false)


func mount(parent: Node3D, key: String, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := load(ROOT + key + ".res") as ArrayMesh
	part.name = key.get_file().to_pascal_case()
	part.position = at
	part.mesh = mesh
	var finish := loose if key.begins_with("moving/") else paint
	for i in mesh.get_surface_count():
		part.set_surface_override_material(i, glass if mesh.surface_get_name(i)=="Crystal" else finish)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Keep the narrow panes and running lights connected at the far end
	# of the carriage track. The rest uses the standard indoor detail bias.
	part.lod_bias = 3.64 if key in ["hall/bank","moving/car"] else .91
	parent.add_child(part)
	return part


func install(parent: Node3D, art: ShipInterior) -> void:
	for part in ["hull", "market", "deck", "tea", "shop", "bank"]:
		mount(parent, "hall/" + part)
	mount(parent, "vault/" + family)
	instrument = mount(parent, "moving/" + HEAD[family], Vector3(0,CENTRES[family],-3.446))
	spindle = mount(parent, "moving/" + HEAD[family], Vector3(-4.626,1.454,-1.679))
	# The bench uses a shallow optical head. Its back ring passes in
	# front of the flywheel housing when the technician turns the lever.
	spindle.scale = Vector3(.592, .592, .215 if family=="prism" else .592)
	car = mount(parent, "moving/car", Vector3(0,0,-11.85))
	mount(parent, "moving/cart", cart).rotation.y = .11 * signf(cart.x)
	for side: float in [-1.,1.]:
		var home := Vector3(side*2.575,0,4.077)
		mount(parent, "moving/" + plant, home).rotation.y = phase + side
	var address := _key.get_slice("/",3)
	if art and address.is_valid_int():
		art.label(parent, "EG–%04d A" % (int(address)+1), Vector3(0,2.14,-2.94), 0., 61, Color("ffefa4"))
		parent.get_child(-1).name = "StationAddress"
	_lenses(parent)


func _lenses(parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.,1.]:
		Lenses.spot(st, Vector3(side*1.141,1.163,6.766), .72, .075, SEA)
		Lenses.spot(st, Vector3(side*.939,1.656,-3.685), .64, .139, Lenses.AMBER)
		Lenses.spot(st, Vector3(side*1.506,1.469,6.762), .83, .069, SEA)
		for z: float in [-.881,2.092,5.064]:
			Lenses.spot(st, Vector3(side*2.469,2.577,z), .994, .227, Lenses.AMBER)
	Lenses.spot(st, Vector3(0,.805,-3.259), .474, .047, SEA)
	Lenses.spot(st, Vector3(4.582,1.956,.774), .803, .218, Lenses.AMBER)
	var coat := ShaderMaterial.new()
	coat.shader = Lenses.HALATION
	st.set_material(coat)
	var glow := MeshInstance3D.new()
	glow.name = "LensBloom"
	glow.mesh = st.commit()
	glow.extra_cull_margin = 1.
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)


func move(t: float, load_factor: float) -> void:
	# A reversible shuttle. Both ends of travel are inside the covered parts
	# of the track. Dwell at the central landing before going on.
	var shift := fposmod(t * .045 + phase / TAU, 1.) * 4.
	var leg := floori(shift)
	var u := smoothstep(.12, .986, fposmod(shift,1.))
	car.position.x = lerpf(STOPS[leg], STOPS[leg+1], u)
	var angle := fposmod(t * speed + phase, TAU)
	if family == "prism":
		instrument.rotation.y = fposmod(.344 * t * speed + phase, TAU)
		spindle.rotation.z = -angle
	elif family == "cinder":
		instrument.rotation.z = -angle
		spindle.rotation.z = fposmod(t * speed * 1.72 + phase + load_factor * .192, TAU)
	else:
		instrument.rotation.z = fposmod(.548 * t * speed + phase, TAU)
		spindle.rotation.z = -.641 + .773 * sin(angle) + load_factor * .22
