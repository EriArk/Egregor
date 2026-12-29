# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Watch-local metres. The working vessel, yard, officer, instrument and
## camera belong to the caller. The room never moves any of their sockets.
const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const Lamps := preload("res://scripts/lantern/lanterns.gd")
const Crown := preload("res://scripts/anchorages/crown/crown.gd")
const Biome := preload("res://scripts/island_biome.gd")
const CAST := preload("res://shaders/loft/cast.gdshader")
const GLASS := preload("res://shaders/loft/glass.gdshader")
const RELIEF := preload("res://shaders/loft/relief.gdshader")
const ART := "res://assets/frontier/loft/"
const COATS := {
	"prism":[Color("647ab8"),Color("a18bd9"),Color("669cba")],
	"cinder":[Color("ba4333"),Color("df6033"),Color("af4034")],
	"sounding":[Color("208786"),Color("397a87"),Color("4d927b")]
}
const SHARED := ["hull","deck","sill","aft","lift","west","east","overhead","bracket","gimbal",
		"shutters","rail","gauge"]
const SIDES := [-1.,1.]
var _room: Node3D
var _finish: ShaderMaterial
var _glass: ShaderMaterial
var _chart: ShaderMaterial
var _sheets := {}
var _biomes := {}
var _home := -1
var _selected := -1
var _body: StaticBody3D
var _light: int
var _regular := false
var _stage := 0
var _last := Vector4(-1.,-1.,-1.,-1.)
var _running := -1
var _flash := -1.


func lens(key: String) -> Transform3D:
	# KEEP_HEIGHT, vertical 50 degrees. Room for instrument prompts to the right.
	var eye := Vector3(0.,1.77,.68)
	var target := Vector3(0.,-1.10,-26.59)
	match key:
		"signal":
			eye = Vector3(.39,2.24,3.05)
			target = eye+Vector3(.147,-.37,-1.)
		"chart":
			eye = Vector3(.98,2.12,3.31)
			target = eye+Vector3(1.,-.247,.24)
		"door":
			eye = Vector3(-.07,1.84,1.67)
			target = Vector3(-1.483,1.89,6.94)
	return Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)


func build(spec: Dictionary) -> void:
	var family: String = spec.family
	if _room or not COATS.has(family):
		return
	_room = Node3D.new()
	_room.name = "Loft"
	add_child(_room)
	_light = spec.light
	_stage = clampi(spec.stage,0,2)
	var palette: Array = COATS[family]
	var seed: int = spec.seed
	var base: Color = palette[seed%3]
	var tint: Color = spec.entry.get("tint",Color("ffba62"))
	var coast: Dictionary = Biome.PALETTES.get(spec.biome,Biome.PALETTES.orchard)
	var green := Color(coast.leaf).lerp(Color("fcdaa6"),.17)
	_finish = ShaderMaterial.new()
	_finish.shader = CAST
	_finish.set_shader_parameter("grain",Wharf._map("grain"))
	_finish.set_shader_parameter("floor_shade",ImageTexture.create_from_image(load(ART+"shade.res") as Image))
	_finish.set_shader_parameter("side",float(spec.hand))
	_finish.set_shader_parameter("leaf",Vector3(green.r,green.g,green.b))
	_finish.set_shader_parameter("house",Vector3(base.r,base.g,base.b))
	_finish.set_shader_parameter("flag",Vector3(tint.r,tint.g,tint.b))
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS
	_glass.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
	for section: String in SHARED:
		_section(section,_finish)
	_section(family,_finish)
	_section("mini_"+family,_finish)
	var work: String = spec.work
	var niche: String = spec.gallery
	if work.begins_with(family+"_") and work.trim_prefix(family+"_") in Crown.WORKS[family]:
		_section(work,_finish)
	for pair: Array in Crown.GALLERIES:
		if niche.begins_with("gallery_") and niche.trim_prefix("gallery_") in pair:
			_section(niche,_finish)
			break
	_section("laminate",_glass)
	_coast(spec.key)
	_pools(family)
	_solids(spec.layer)
	tick(0.,Vector3.ZERO,{"stage":_stage})


func _section(key: String, material: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key
	part.mesh = load(ART+key+".res") as ArrayMesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = _light
	if key=="sill" or key=="gauge":
		part.lod_bias = 3.
	if key=="shutters":
		part.extra_cull_margin = .061
	_room.add_child(part)
	return part


static func atlas_for(key: String) -> Image:
	var index := load(ART+"survey.res") as Resource
	var pages: Dictionary = index.get_meta("ports",{}) if index else {}
	if not pages.has(key):
		return null
	return load(ART+String(pages[key])) as Image


func climate(id: int) -> String:
	return _biomes.get(id if id>=0 else _home,"")


func select_island(id: int) -> bool:
	if id<0:
		id = _home
	if not _chart or not _sheets.has(id):
		return false
	if _selected==id:
		return true
	var palette: Dictionary = Biome.PALETTES[_biomes[id]]
	var green := Color(palette.leaf).lerp(Color("fcdaa6"),.17)
	var sea := Color(palette.water)
	_chart.set_shader_parameter("slot",_sheets[id])
	_chart.set_shader_parameter("leaf",Vector3(green.r,green.g,green.b))
	_chart.set_shader_parameter("water",Vector3(sea.r,sea.g,sea.b))
	_selected = id
	return true


func _coast(key: String) -> void:
	var plates := atlas_for(key)
	if not plates:
		return
	_sheets = plates.get_meta("sheets")
	_biomes = plates.get_meta("biomes")
	_home = plates.get_meta("home")
	_chart = ShaderMaterial.new()
	_chart.shader = RELIEF
	_chart.set_shader_parameter("sheets",ImageTexture.create_from_image(plates))
	select_island(_home)
	var dial := _section("relief",_chart)
	# A flat undisturbed bed has no simplifier-visible crests.
	dial.lod_bias = 128.
	dial.extra_cull_margin = .18


func _pools(family: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cold := Color(.334,.77,1.,.234)
	for s: float in SIDES:
		Lamps.spot(st,Vector3(s*1.169,1.25,6.388),.492,.108,Lamps.SEA)
		Lamps.spot(st,Vector3(s*3.98,1.09,.391),.419,.089,Lamps.SEA)
		Lamps.spot(st,Vector3(s*3.98,3.37,.391),.419,.089,Lamps.SEA)
		for z: float in [1.32,3.20,5.25]:
			var p := Vector3(s*3.85,3.21,z)
			if family=="cinder":
				p = Vector3(s*3.89,3.18,z)
			Lamps.spot(st,p,.751,.22,cold if family=="prism" else Lamps.PILOT)
		# Shadowless spill for visiting characters. No per-piece lights.
		var fill := OmniLight3D.new()
		fill.position = Vector3(s*2.83,2.816,3.211)
		fill.layers = _light
		fill.light_cull_mask = _light
		fill.light_color = Color("f7debd" if family!="prism" else "e0e1ff")
		fill.omni_range = 3.72
		fill.omni_attenuation = 1.33
		fill.light_energy = .71
		fill.shadow_enabled = false
		_room.add_child(fill)
	Lamps.spot(st,Vector3(3.978,2.372,3.20),.419,.089,Lamps.PILOT)
	Lamps.spot(st,Vector3(0.,2.86,6.489),.713,.123,Lamps.SEA)
	var paint := ShaderMaterial.new()
	paint.shader = Lamps.HALATION
	st.set_material(paint)
	var glow := MeshInstance3D.new()
	glow.mesh = st.commit()
	glow.name = "LampGlass"
	glow.extra_cull_margin = .80
	glow.layers = _light
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room.add_child(glow)


func _stop(label: String, p: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var node := CollisionShape3D.new()
	node.name = label
	node.shape = box
	node.position = p
	_body.add_child(node)


func _solids(layer: int) -> void:
	_body = StaticBody3D.new()
	_body.name = "WatchHull"
	_body.collision_layer = layer
	_body.collision_mask = 0
	_room.add_child(_body)
	_stop("Floor",Vector3(0.,-.079,3.5),Vector3(10.,.158,7.))
	_stop("Roof",Vector3(0.,4.411,3.5),Vector3(10.,1.178,7.))
	_stop("Glazing",Vector3(0.,2.,.167),Vector3(10.,4.,.334))
	_stop("Return",Vector3(0.,2.,6.965),Vector3(10.,4.,.07))
	for s: float in SIDES:
		var wall := "West" if s<0. else "East"
		_stop(wall,Vector3(s*4.548,2.,3.5),Vector3(.904,4.,7.))
		_stop(wall+"Jamb",Vector3(s*4.335,2.,.395),Vector3(1.33,4.,.79))
		_stop(wall+"Bank",Vector3(s*3.025,2.,6.648),Vector3(3.95,4.,.704))
		_stop(wall+"Arch",Vector3(s*4.218,3.414,3.5),Vector3(1.564,1.172,7.))
	_stop("LiftSeal",Vector3(0.,3.12,6.675),Vector3(2.23,1.556,.65))
	_stop("Survey",Vector3(3.827,1.331,3.20),Vector3(1.024,2.662,1.722))
	# Includes the reserved instrument on top. Seal the 18 cm cable gap
	# behind it to prevent trapping a camera probe or landing a boot there.
	_stop("Console",Vector3(0.,.6525,.73),Vector3(1.72,1.305,.86))


func tick(_dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _room:
		return
	var stage := clampi(state.get("stage",_stage),0,2)
	if stage!=_stage or _running<0:
		_stage = stage
		_finish.set_shader_parameter("service",float(stage)*.5)
		var festive := stage==2
		if festive!=_regular:
			_regular = festive
			if _regular:
				if not _room.has_node("pennants"):
					_section("pennants",_finish)
			_room.get_node("pennants").visible = festive
	var run := clampf(state.get("run",0.),0.,1.)
	var link := clampf(state.get("lock",0.),0.,1.)
	var pulse := clampf(state.get("pulse",0.),0.,1.)
	var door := clampf(state.get("door",0.),0.,1.)
	var values := Vector4(run,link,pulse,door)
	if values!=_last:
		_last = values
		_finish.set_shader_parameter("berth",values)
		_glass.set_shader_parameter("pulse",pulse)
		if _chart:
			_chart.set_shader_parameter("lamp",link+.62*pulse)
	var running := int(stage!=0 or run>0. or link>0.)
	if running!=_running:
		_running = running
		_finish.set_shader_parameter("busy",float(running))
	var glow := .25 if state.get("hold",false) else (1. if running else .13)
	if glow!=_flash:
		_flash = glow
		_finish.set_shader_parameter("runner",Vector3(1.,.773,.275)*glow)


func drop() -> void:
	if _room:
		_body.collision_layer = 0
		_room.hide()
		_room.queue_free()
	_room = null
	_body = null
	_finish = null
	_glass = null
	_chart = null
	_sheets = {}
	_biomes = {}
	_home = -1
	_selected = -1
	_running = -1
	_flash = -1.
	_last = Vector4(-1.,-1.,-1.,-1.)
	_regular = false
