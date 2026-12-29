# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Exterior datum is the actual walking surface of the landing disc. The
## pressure room uses the same axes, but has its own residency and lifetime.
const R = preload("res://scripts/egregore_regions.gd")
const Kit = preload("res://scripts/lantern/kit.gd")
const Wharf = preload("res://scripts/pier03/wharf/wharf.gd")
const Lenses = preload("res://scripts/lantern/lanterns.gd")
const FINISH = preload("finish.gdshader")
const CRYSTAL = preload("crystal.gdshader")
const HORIZON = preload("horizon.gdshader")
const Pad = preload("atlas_pad.gd")
const Dome = preload("res://scripts/glasshouse/dome.gd")
const Yard = preload("res://scripts/keel/yard.gd")
const Crown = preload("res://scripts/anchorages/crown/crown.gd")
const ASSETS := "res://assets/anchorages/"
const FAMILIES := {2:"prism", 4:"cinder", R.SOUNDING_BERTH:"sounding"}
const PIGMENT := {
	"prism": [Color("534a91"),Color("bca3ff")],
	"cinder": [Color("bc4c27"),Color("ff945c")],
	"sounding": [Color("216d84"),Color("7eecea")]}
const PROFILES := ["prism","cinder","sounding"]
const SIDES := [-1.,1.]
const HOOP := Vector3(0,6.9,-22)
const RADIUS := 16.
const INCLINE := 1.28
static var maps := {}
static var finishes := {}


static func supports(site: int) -> bool:
	return FAMILIES.has(site)


static func _map(key: String) -> Texture2D:
	if maps.has(key):
		var previous := maps[key].get_ref() as Texture2D
		if previous:return previous
	var result := ImageTexture.create_from_image(load(ASSETS+key+".res") as Image)
	maps[key]=weakref(result)
	return result


static func coating(family: String, glass: bool, quay: bool) -> ShaderMaterial:
	var key := family + ("/glass" if glass else ("/quay" if quay else "/paint"))
	if finishes.has(key):
		var previous := finishes[key].get_ref() as ShaderMaterial
		if previous:return previous
	var paint := ShaderMaterial.new()
	paint.shader = CRYSTAL if glass else FINISH
	paint.set_shader_parameter("signal_colour",PIGMENT[family][1])
	paint.set_shader_parameter("grain",Wharf._map("grain"))
	if not glass:
		paint.set_shader_parameter("enamel",PIGMENT[family][0])
		var folder := "quay/" if quay else ""
		paint.set_shader_parameter("quay",quay)
		paint.set_shader_parameter("radiance",_map(folder+"radiance"))
		paint.set_shader_parameter("contacts",_map(folder+"contacts"))
	finishes[key]=weakref(paint)
	return paint


static func section(parent: Node3D, family: String, key: String, reach := 0.) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := load(ASSETS+key+".res") as ArrayMesh
	part.name = key.get_file().to_pascal_case()
	part.mesh = mesh
	for i in mesh.get_surface_count():
		part.set_surface_override_material(i,coating(family,mesh.surface_get_name(i)=="Crystal",key.begins_with("quay/")))
	part.lod_bias=.54
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end=reach
	part.visibility_range_end_margin=minf(reach*.11,13.)
	parent.add_child(part)
	return part


## Port keys share the same "/A" suffix. Use the region generator's stable
## sampler so their final character does not determine the skyline.
static func distant_style(entry: Dictionary) -> String:
	var sample := R.Generator.sample(String(entry.key)+"/architecture")
	return PROFILES[floori(sample*PROFILES.size())]


## The far explorer owns the 143 m avoidance radius and the signal's lifetime.
## One direct child per signal, including the visible apron in flight and
## on foot. Leave the parent's order intact for the echo selection index.
static func mount_distant(parent: Node3D, entry: Dictionary) -> Node3D:
	var family := distant_style(entry)
	var hub := MeshInstance3D.new()
	hub.mesh=load(ASSETS+"distant/"+family+".res") as ArrayMesh
	hub.position=entry.p
	hub.rotation.y=entry.turn
	var ink := ShaderMaterial.new()
	ink.shader=HORIZON
	ink.set_shader_parameter("grain",Wharf._map("grain"))
	ink.set_shader_parameter("enamel",PIGMENT[family][0])
	ink.set_shader_parameter("signal_colour",entry.tint)
	hub.material_override=ink
	hub.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hub.lod_bias=1.24
	parent.add_child(hub)
	hub.name="OuterPort"
	var pad := Node3D.new()
	pad.name="TransferApron"
	pad.transform=berth(entry)
	hub.add_child(pad)
	section(pad,family,"quay/pier",785.).lod_bias=1.32
	section(pad,family,"quay/plates",772.)
	section(pad,family,"quay/pavilion",718.).lod_bias=.81
	Crown.mount(hub, entry, family)
	var garden := Dome.new()
	hub.add_child(garden)
	garden.build(entry, family)
	var yard := Yard.new()
	hub.add_child(yard)
	yard.build(entry, family)
	return hub


## Pad plane in OuterPort coordinates, bow -Z, passenger exit +X.
static func berth(_entry: Dictionary) -> Transform3D:
	return Pad.SOCKET


## Parent already coincides with the pad. Free it on departure. Both returned
## points are pad-local. Entry and the permanent art remain untouched.
static func board(parent: Node3D, _entry: Dictionary, walk_layer: int) -> Dictionary:
	return Pad.install(parent,walk_layer)


static func mount(site: Node3D, flight, index: int) -> void:
	var family: String = FAMILIES[index]
	var apron := Node3D.new()
	apron.name="Anchorage"
	apron.position=Vector3.DOWN*3.9
	site.add_child(apron)
	section(apron,family,"common/apron").lod_bias=1.04
	section(apron,family,"common/plates")
	section(apron,family,"common/envelope")
	section(apron,family,family+"/vault")
	var at: Vector3 = flight.BERTHS[index]+Vector3.UP*flight.GROUND_Y
	# Local navigation, collision and services all refer to the original pad,
	# never to a second model-space origin or a transformed camera coordinate.
	flight.solid(at+Vector3(0,-1.533,17.244),Vector3(6.34,2.397,18.02))
	flight.solid(at+Vector3(6.411,1.21,17.243),Vector3(4.93,5.95,6.313))
	if family!="sounding":
		section(apron,family,"common/bridges")
		_side_landings(apron,flight,at,family)
	match family:
		"prism":
			section(apron,family,"prism/meridian").lod_bias=.72
			section(apron,family,"prism/relays").lod_bias=1.24
			_compass(flight,at)
		"cinder":
			section(apron,family,"cinder/heat").lod_bias=1.24
			flight.solid(at+Vector3(0,5.,18.86),Vector3(7.77,4.24,11.73))
			for side: float in SIDES:
				flight.solid(at+Vector3(side*9.54,-2.28,22.31),Vector3(9.96,4.217,3.82))
		"sounding":
			section(apron,family,"sounding/array").lod_bias=1.24
			_receivers(flight,at)
	_lenses(apron,family)


static func _side_landings(apron: Node3D, flight, at: Vector3, family: String) -> void:
	var prism := family=="prism"
	for s: float in SIDES:
		var x := s*14.
		Kit.box(apron,Vector3(s*10.39,-.201,2),Vector3(4.44,.402,2.3))
		for edge: float in SIDES:
			Kit.box(apron,Vector3(s*10.54,.439,2+edge*1.08),Vector3(4.146,.878,.104))
		var tower := StaticBody3D.new()
		tower.collision_layer=8
		tower.collision_mask=0
		tower.position=Vector3(x,-2.10,2)
		apron.add_child(tower)
		var shape := CollisionShape3D.new()
		var boundary := CylinderShape3D.new()
		boundary.radius=3.402
		boundary.height=13.
		shape.shape=boundary
		tower.add_child(shape)
		flight.solid(at+Vector3(x,-2.353,2),Vector3(8.143,14.55,8.143))
		if prism:flight.solid(at+Vector3(x,7.11,2),Vector3(3.615,5.18,3.615))
		flight.solid(at+Vector3(s*10.31,-.32,2),Vector3(4.35,2.466,2.34))
		flight.solid(at+Vector3(s*9.32,-4.33,2),Vector3(9.942,5.491,2.562))


static func _ring_at(angle: float) -> Vector3:
	return HOOP+Vector3(sin(angle)*RADIUS,0,cos(angle)*RADIUS).rotated(Vector3.RIGHT,INCLINE)


static func _compass(flight, at: Vector3) -> void:
	# Span each chord, including its second endpoint, rather than testing a
	# solid disc. The bore remains open and so does the entire launch column.
	for i in 24:
		var p := _ring_at(i*TAU/24.)
		var q := _ring_at((i+1)*TAU/24.)
		flight.solid(at+(p+q)*.5,(q-p).abs()+Vector3(3.59,3.59,2.76))
	for side: float in SIDES:
		flight.solid(at+Vector3(side*13.93,-2.09,-8.83),Vector3(1.24,5.186,22.08))
	flight.solid(at+Vector3(0,4.237,16.86),Vector3(6.39,2.27,7.974))
	flight.solid(at+Vector3(0,6.276,23.58),Vector3(6.308,6.644,6.104))
	flight.solid(at+Vector3(0,10.893,23.58),Vector3(5.71,2.921,1.40))


static func _receivers(flight, at: Vector3) -> void:
	flight.solid(at+Vector3(0,5.246,23.65),Vector3(5.35,4.62,5.35))
	for s: float in SIDES:
		var x := s*10.5
		flight.solid(at+Vector3(x,7.66,20),Vector3(9.432,7.968,9.441))
		flight.solid(at+Vector3(x,-.451,20),Vector3(4.646,11.805,4.646))
		flight.solid(at+Vector3(s*7.186,-1.176,21.61),Vector3(7.288,2.554,7.28))
		flight.solid(at+Vector3(s*4.412,-4.575,23.48),Vector3(2.528,7.703,.848))


static func _lenses(apron: Node3D, family: String) -> void:
	# One depth-tested lens batch. The lamps do not introduce light passes.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tone: Color = PIGMENT[family][1].srgb_to_linear()
	tone.a=.41
	for side: float in SIDES:
		Lenses.spot(st,Vector3(side*1.715,1.385,8.344),1.345,.071,Lenses.AMBER)
		if family=="prism":
			Lenses.spot(st,Vector3(side*14,6.735,2),3.071,1.36,Lenses.SEA if side<0 else tone)
		if family=="cinder":Lenses.spot(st,Vector3(side*14,4.141,2),2.74,.54,Lenses.AMBER)
	if family=="prism":
		Lenses.spot(st,Vector3(0,8.333,23.577),3.897,.857,tone)
		for i in 12:Lenses.spot(st,_ring_at(i*TAU/12.),1.873,.819,tone)
	for i in 20:
		var angle := TAU*i/20.
		Lenses.spot(st,Vector3(sin(angle)*8.395,.022,cos(angle)*8.395),.937,.041,Lenses.PILOT)
	var ink := ShaderMaterial.new()
	ink.shader=Lenses.HALATION
	st.set_material(ink)
	var halo := MeshInstance3D.new()
	halo.name="Optics"
	halo.mesh=st.commit()
	halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin=4.1
	halo.visibility_range_end=720.
	halo.visibility_range_end_margin=36.
	apron.add_child(halo)
