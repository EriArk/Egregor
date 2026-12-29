# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The village rain archive. Local art and walk contacts only. Both water
## routes, the observation and the age of the trees come from the caller.
const Kit := preload("res://scripts/frontier_art/kit.gd")
const Habitat := preload("res://scripts/island_biome.gd")
const Surface := preload("res://shaders/copper_garden/terrace.gdshader")
const Glazing := preload("res://shaders/copper_garden/witness.gdshader")
const ART := "res://assets/frontier/copper_garden/"
const ROOFS := ["pavilion","sail","vault"]
const STOCK := {
	"orchard": ["6db749","ffdba3","ff6b25","167c78"],
	"autumn": ["f89a31","fff49e","cf3637","803e42"],
	"fen": ["34a28f","bbffdd","66ebfd","36517c"],
	"reed": ["8dc547","fa90c0","ffb85d","158073"],
	"ember": ["eb5430","ffdf87","f9b239","3e4e7f"],
	"prism": ["5fd5eb","fff2c3","bc8bff","4f55a0"],
	"steppe": ["d8af31","e9624b","ffc26a","26758a"]
}
const FEET := {
	"door":Vector3(0,0,7), "clue":Vector3(-5.85,0,1.05),
	"station":Vector3(5.85,0,-.65), "vista":Vector3(-.55,0,-6.70)
}
const BOOK := Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-8.87,0,1.05))
const SERVICE := Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(8.87,0,-.65))
const DIAL := Vector3(.955,1.908,.796)
const PUMP := Vector3(-.57,1.624,.794)
const HALF := 7.50
const NORTH := -8.42
const SOUTH := 11.28
const BENT := 2.76
const POST := 10.135
const WALK_HEIGHT := 4.3

var biome := ""
var roof := ""
var notch := 0
var _coat: ShaderMaterial
var _wheel: MeshInstance3D
var _lever: MeshInstance3D
var _pressure: MeshInstance3D
var _falls: MeshInstance3D
var _bypass: MeshInstance3D
var _reading: OmniLight3D
var _switch: OmniLight3D
var _gate := Vector4(-1,-1,-1,-1)
var _season := Vector3.ZERO
var _mine := 1.
var _turn := 0.
var _wait := 0.


func points() -> Dictionary:
	return FEET.duplicate()


func contains(at: Vector3) -> bool:
	if not _coat or not at.is_finite() or at.y<-.45 or at.y>WALK_HEIGHT:
		return false
	var width := HALF if at.z<=POST else BENT
	return absf(at.x)<=width and NORTH<=at.z and at.z<=SOUTH


func _frame(centre: Vector3, outward: Vector3, distance: float, incline: float) -> Transform3D:
	# Offset the subject to the upper left of a 50-degree vertical camera.
	# The right column and bottom of the screen belong to the pilot HUD.
	var along := Vector3.UP.cross(outward)
	var frame := Basis.looking_at(-outward+along*.075-Vector3.UP*incline)
	return Transform3D(frame,centre+frame*Vector3(.216,-.111,1.)*distance)


func lens(key: String) -> Transform3D:
	match key:
		"clue":
			return _frame(BOOK*Vector3(0,1.878,.713),Vector3.RIGHT,5.52,.207)
		"station":
			return _frame(SERVICE*Vector3(0,1.98,.736),Vector3.LEFT,5.793,.18)
		"vista":
			return _frame(Vector3(0,4.56,-11.649),Vector3.BACK,18.65,.176)
		_:
			return _frame(Vector3(0,2.67,10.63),Vector3.FORWARD,7.4,.037)


func _block(body: StaticBody3D, label: String, p: Vector3, size: Vector3) -> void:
	var block := BoxShape3D.new()
	block.size = size
	var contact := CollisionShape3D.new()
	contact.name = label
	contact.shape = block
	contact.position = p
	body.add_child(contact)


func _walk(layer: int) -> void:
	var body := StaticBody3D.new()
	body.name = "Forecourt"
	body.collision_mask = 0
	body.collision_layer = layer
	add_child(body)
	var mid := (NORTH+SOUTH)*.5
	var length := SOUTH-NORTH
	var y := WALK_HEIGHT*.5
	_block(body,"Paving",Vector3(0,-.21,mid),Vector3(2.*HALF+.28,.42,length+.28))
	# The archive, pressure house and tanks below the garden meet at a
	# continuous coping. Full-height containment also catches a field jump.
	for s: float in [-1.,1.]:
		_block(body,"Records" if s<0. else "Irrigation",Vector3(s*(HALF+1.32),y,mid),
				Vector3(2.64,WALK_HEIGHT,length+.86))
		_block(body,"ArchWest" if s<0. else "ArchEast",Vector3(s*(HALF+BENT)*.5,y,(SOUTH+POST)*.5),
				Vector3(HALF-BENT,WALK_HEIGHT,SOUTH-POST))
	_block(body,"Pool",Vector3(0,y,NORTH-.81),Vector3(HALF*2.,WALK_HEIGHT,1.62))
	_block(body,"Threshold",Vector3(0,y,SOUTH+.15),Vector3(BENT*2.,WALK_HEIGHT,.3))


func _part(key: String, local := Transform3D.IDENTITY) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = key.to_pascal_case()
	item.mesh = load(ART+key+".res")
	item.transform = local
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.extra_cull_margin = .46
	item.visibility_range_end = 97.
	if key=="glass":
		var sleeve := ShaderMaterial.new()
		sleeve.shader = Glazing
		item.material_override = sleeve
	else:
		item.material_override = _coat
	add_child(item)
	return item


func _lamp(label: String, p: Vector3, colour: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.position = p
	light.light_color = colour
	light.omni_range = 3.667
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 9.
	light.distance_fade_length = 7.
	add_child(light)
	return light


func _tint(key: String, c: Color) -> void:
	_coat.set_shader_parameter(key,Vector3(c.r,c.g,c.b))


func _garden(reference: String) -> void:
	_part("nursery")
	# Clay sockets are part of the original bed, never scaled with the tree.
	var places := [Vector3(0,3.123,-11.94),Vector3(-4.794,1.591,-10.57),
			Vector3(4.794,1.591,-10.57),Vector3(-6.258,4.594,-13.49),Vector3(6.258,4.594,-13.49)]
	var sizes := [1.033,.776,.737,.645,.593]
	for i in places.size():
		var seedling := (reference+"/graft/"+str(i)).hash()
		var angle := TAU*(seedling%257)/257.
		var height := .95+.01*float((seedling>>11)%11)
		var axes := Basis(Vector3.UP,angle).scaled(Vector3(1,height,1)*float(sizes[i]))
		var tree := _part(biome,Transform3D(axes,places[i]))
		tree.name = "Tree"+str(i)


func build(spec: Dictionary) -> void:
	if _coat:
		return
	var layer := int(spec.get("layer",0))
	var key := String(spec.get("key",""))
	if key.is_empty() or layer<=0:
		return
	name = "RainArchive"
	var seed := maxi(0,int(spec.get("seed",0)))
	var reference := key+"/terrace/"+str(seed)
	biome = String(spec.get("biome","orchard"))
	if not STOCK.has(biome):
		biome = "orchard"
	roof = ROOFS[((reference+"/roof").hash()>>9)%ROOFS.size()]
	notch = posmod(int(spec.get("notch",0)),8)
	var livery: Array = Kit.LIVERY[biome]
	var palette: Array = STOCK[biome]
	var habitat: Dictionary = Habitat.PALETTES[biome]
	var trim := int(((reference+"/dye").hash()>>14)&1)
	_coat = ShaderMaterial.new()
	_coat.shader = Surface
	_coat.set_shader_parameter("grain",Kit.Wharf._map("grain"))
	_tint("roof",Color(palette[3]).lerp(Color(livery[trim]),.272))
	_tint("rock",Color(habitat.rock))
	_tint("leaf",Color(palette[0]).lerp(Color(habitat.leaf),.171))
	_tint("flower",Color(palette[1]))
	_tint("fruit",Color(palette[2]).lerp(Color(livery[1-trim]),.087))
	_season.x = float((reference+"/drops").hash()%1024)*TAU/1024.
	_walk(layer)
	_part("court")
	_part("beds")
	_part(roof)
	_garden(reference)
	_part("archive",BOOK)
	_part("glass",BOOK)
	_part("needle",BOOK*Transform3D(Basis(Vector3.BACK,-notch*TAU/8.),DIAL))
	_part("workshop",SERVICE)
	_wheel = _part("wheel",SERVICE.translated_local(PUMP))
	_lever = _part("handle",SERVICE.translated_local(Vector3(-1.53,1.324,.625)))
	_pressure = _part("pressure",SERVICE.translated_local(Vector3(-.57,2.817,.68)))
	_falls = _part("headwater")
	_bypass = _part("bypass")
	_reading = _lamp("ArchiveLamp",BOOK*Vector3(-.517,2.971,1.264),Color("ffcf8b"))
	_switch = _lamp("CisternLamp",SERVICE*Vector3(.426,2.858,1.486),Color("ffba73"))
	_mine = .0 if spec.get("fixed",false) else 1.
	_season.y = 1. if spec.get("fixed",false) else .481 if spec.get("relief",false) else .0
	_apply(spec)
	_animate()


func _apply(pose: Dictionary) -> bool:
	var fixed := bool(pose.get("fixed",_gate.z>.0))
	var relief := not fixed and bool(pose.get("relief",_gate.w>.0))
	var found := bool(pose.get("found",_gate.y>.0))
	_mine = clampf(float(pose.get("water",_mine)),.0,1.)
	var growth := clampf(float(pose.get("growth",_season.y)),.0,1.)
	var effort := clampf(float(pose.get("effort",.0)),.0,1.)
	# The current record is a separate float. Temporary water reaches
	# the low channel only, even when the orchard has fully leafed out.
	var height := .187
	if fixed:
		height = lerpf(.762,1.,1.-_mine)
	elif relief:
		height = lerpf(.452,.624,1.-_mine)
	var next := Vector4(height,float(found),float(fixed),float(relief))
	var changed := _gate!=next or not is_equal_approx(_season.y,growth) or not is_equal_approx(_season.z,effort)
	_season.y = growth
	_season.z = effort
	if next!=_gate:
		_gate = next
		_falls.visible = fixed
		_bypass.visible = relief
		_lever.basis = SERVICE.basis*Basis(Vector3.BACK,.126 if relief else 2.091)
		_pressure.basis = SERVICE.basis*Basis(Vector3.BACK,lerpf(1.418,-1.423,height))
		_reading.light_energy = .643 if found else .493
		_switch.light_energy = .853 if relief else .413
		_coat.set_shader_parameter("sluice",_gate)
	return changed


func _animate() -> void:
	_wheel.basis = SERVICE.basis*Basis(Vector3.BACK,_turn)
	_coat.set_shader_parameter("season",_season)


func tick(dt: float, eye: Vector3, pose: Dictionary) -> void:
	if not _coat or not is_visible_in_tree() or get_tree().paused or not is_finite(dt) or dt<.0:
		return
	var changed := _apply(pose)
	_season.x = fposmod(_season.x+dt,TAU*20.)
	_turn = fposmod(_turn+dt*(_gate.w*1.566+_season.z*.65),TAU)
	_wait -= dt
	if not changed and (_wait>.0 or dt==.0):
		return
	_wait = .033 if eye.length_squared()<26.*26. else .11
	_animate()
