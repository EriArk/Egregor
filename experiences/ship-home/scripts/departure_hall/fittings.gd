# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Combine pressure shell, specimen beds and furniture in six permanent
## planting positions. An address always gets the same sightlines.
const Ports = preload("res://scripts/anchorages/port.gd")
const Wharf = preload("res://scripts/pier03/wharf/wharf.gd")
const Lenses = preload("res://scripts/lantern/lanterns.gd")
const Finish = preload("res://shaders/departure_hall/iron.gdshader")
const Pane = preload("res://shaders/departure_hall/pane.gdshader")
const Deck = preload("deck.gd")
const ROOT := "res://assets/frontier/departure_hall/"
const SPECIMENS := {
	"prism":["wisteria","trellis","tea","lotus"],
	"cinder":["citrus","palm","tea","trellis"],
	"sounding":["reeds","lotus","tea","wisteria"]
}
const FLAGS := {
	"prism":["51468c","5a509f","46478b","6c5190"],
	"cinder":["9f452f","943a2d","88442e","825129"],
	"sounding":["1b727b","177e79","1c5d72","287368"]
}
const TRIM := {
	"prism":["ae3a70","368484","7562a7"],
	"cinder":["267b73","4a6c8c","347459"],
	"sounding":["c65854","d38445","995166"]
}

var uniform_colour: Color
var ledger: MeshInstance3D
var mobile: MeshInstance3D
var planting: Array[String] = []
var _base: String
var _family: String
var _shades: PackedStringArray
var _speed: float
var _rotation: float
var _iron := ShaderMaterial.new()
var _pane := ShaderMaterial.new()
var _halos := SurfaceTool.new()


func _sample(channel: String) -> float:
	return Ports.R.Generator.sample(_base+channel)


func _init(entry: Dictionary, family: String) -> void:
	_base = String(entry.key)+"/conservatory/"
	_family = family
	var colour := Color(FLAGS[family][floori(4.*_sample("enamel"))])
	uniform_colour = Color(TRIM[family][floori(3.*_sample("velvet"))])
	_rotation = _sample("phase")*TAU
	_speed = (.139+.078*_sample("winding"))*(-1. if family=="cinder" else 1.)
	var probe := ImageTexture.create_from_image(load(ROOT+family+"_sky.res") as Image)
	var contact := ImageTexture.create_from_image(load(ROOT+family+"_light.res") as Image)
	var exhibits := load(ROOT+"specimens.res") as Image
	_shades = exhibits.get_meta("beds")
	var grain := Wharf._map("grain")
	_iron.shader = Finish
	_pane.shader = Pane
	for finish: ShaderMaterial in [_iron,_pane]:
		finish.set_shader_parameter("grain",grain)
		finish.set_shader_parameter("radiance",probe)
		finish.set_shader_parameter("signal_tint",Ports.PIGMENT[family][1])
	_iron.set_shader_parameter("enamel",Vector3(colour.r,colour.g,colour.b))
	_iron.set_shader_parameter("cloth",Vector3(uniform_colour.r,uniform_colour.g,uniform_colour.b))
	_iron.set_shader_parameter("contacts",contact)
	_iron.set_shader_parameter("specimens",ImageTexture.create_from_image(exhibits))
	_halos.begin(Mesh.PRIMITIVE_TRIANGLES)


func mount(root: Node3D, deck: Deck, key: String, frame := Transform3D.IDENTITY) -> MeshInstance3D:
	var mesh := load(ROOT+key+".res") as ArrayMesh
	var part := MeshInstance3D.new()
	part.name = key.to_pascal_case()
	part.mesh = mesh
	part.transform = frame
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.lod_bias = .94 if key.begins_with("bed_") else 1.23
	for i in mesh.get_surface_count():
		part.set_surface_override_material(i,_pane if mesh.surface_get_name(i)=="Crystal" else _iron)
	root.add_child(part)
	deck.fit(mesh,frame)
	if mesh.has_meta("lamps"):
		var marks: PackedFloat32Array = mesh.get_meta("lamps")
		for i in range(0,marks.size(),6):
			var p := frame*Vector3(marks[i],marks[i+1],marks[i+2])
			var tint := Lenses.AMBER if marks[i+5]>.5 else Lenses.SEA
			Lenses.spot(_halos,p,marks[i+3],marks[i+4],tint)
	return part


func _garden(root: Node3D, deck: Deck) -> void:
	var specimens: Array = SPECIMENS[_family]
	var order := floori(_sample("course")*3.)
	var side := -1. if _sample("bank")<.5 else 1.
	var rake := side*(.254+.086*_sample("saw"))
	var port := Vector3.ZERO
	var starboard := Vector3.ZERO
	for i in 3:
		var row := Vector4.ZERO
		var bearings := Vector4.ZERO
		for j in 2:
			var s := -1. if j==0 else 1.
			var label := str(i)+"/"+str(j)
			var x := (i-1)*7.03+(_sample(label+"/post")-.5)*.408
			var z := 5.59+(_sample(label+"/depth")-.5)*.232
			# Formal paired avenues, staggered boiler bays or two
			# crescents opening onto the water garden.
			var tilt := .0
			if _family=="cinder":
				x += s*(-.135 if i==1 else .59)
				z += .241 if i==1 else .331
				tilt = rake
			elif _family=="sounding":
				x += s*(.217 if i==1 else -.141)
				z += [-.183,.619,.317][i]
				tilt = (i-1)*s*.336
			else:
				z += -.121 if i==1 else .187
			var at := Vector3(x,0.,s*z)
			# Mirror the service side. A specimen from the neighbouring
			# greenhouse sometimes takes the second flower bed.
			var index := (order+i+int(s==side))%3
			if s==side and index==1 and _sample("exchange")>.39:
				index = 3
			var stock: String = specimens[index]
			if s<0.:
				port[i] = _shades.find(stock)
			else:
				starboard[i] = _shades.find(stock)
			var frame := Transform3D(Basis(Vector3.UP,(PI if s>0. else 0.)+tilt),at)
			var bed := mount(root,deck,"bed_"+stock,frame)
			bed.name = stock.to_pascal_case()+str(i*2+j)
			planting.append(stock)
			row[j*2] = at.x
			row[j*2+1] = at.z
			bearings[j*2] = frame.basis.z.z
			bearings[j*2+1] = frame.basis.z.x
		_iron.set_shader_parameter("bearing_"+str(i),bearings)
		_iron.set_shader_parameter("course_"+str(i),row)
	_iron.set_shader_parameter("port",port)
	_iron.set_shader_parameter("starboard",starboard)


func install(root: Node3D, deck: Deck) -> void:
	_iron.set_shader_parameter("origin",root.global_position if root.is_inside_tree() else root.position)
	var house := mount(root,deck,"vault_"+_family)
	mount(root,deck,"promenade_"+_family)
	mount(root,deck,"office")
	_garden(root,deck)
	mobile = mount(root,deck,"mobile_"+_family)
	mobile.position.y = float(house.mesh.get_meta("pivot"))
	ledger = mount(root,deck,"ledger")
	# One additive batch aligned with the actual lamp diffusers.
	var lens := ShaderMaterial.new()
	lens.shader = Lenses.HALATION
	_halos.set_material(lens)
	var halo := MeshInstance3D.new()
	halo.name = "LampGlass"
	halo.mesh = _halos.commit()
	halo.extra_cull_margin = 1.7
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	_halos = null
	# Geometry uses local irradiance. A single shadowless key lights the
	# original character rigs at both the desk and the guest bay.
	var light := OmniLight3D.new()
	light.name = "ReadingLamp"
	light.position = Vector3(4.57,2.173,-.513)
	light.light_color = Color("ffdfa9")
	light.light_energy = 2.38
	light.omni_range = 4.21
	light.shadow_enabled = false
	root.add_child(light)


func wind(dt: float) -> void:
	_rotation = fposmod(_rotation+dt*_speed,TAU)
	mobile.rotation.y = _rotation
	_iron.set_shader_parameter("phase",_rotation)
