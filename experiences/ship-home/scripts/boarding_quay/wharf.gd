# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A fixed, deck-local landing. The parent owns the water datum, the two
## craft, the passenger, the derrick, the visual layer and the commission.
const Kit := preload("res://scripts/frontier_art/kit.gd")
const SALT := preload("res://shaders/boarding_quay/salt.gdshader")
const ART := "res://assets/frontier/boarding_quay/"
const MARKET := ["seine", "kiln", "bough"]
const STOCK := ["seedlings", "seals", "charts", "bread", "post", "lenses"]
const LOCAL := {"fen":0, "reed":0, "ember":1, "prism":1, "orchard":2, "autumn":2, "steppe":2}
const COLOURS := [Color("147b86"), Color("b23e24"), Color("3e527b")]
const HALF := 6.20
const SEA := -5.90
const LAND := 6.40
const WATER := -.85
const WEST := -3.52
const CABINET := Rect2(-6.04,-4.54,6.04+WEST,9.58)
const REACH := 360.
const RAIL := 1.0
const EDGE := .192
const FACE := Vector3(-3.83, 1.94, .25)

var style := ""
var trading := false
var _ink: ShaderMaterial
var _lamp: OmniLight3D
var _window: MeshInstance3D
var _hatch: ArrayMesh
var _wares: ArrayMesh
var _phase := Vector2.ZERO
var _rest := .0


static func family(key: String, biome: String) -> int:
	# Designs travel between islands. Climate favours the local one.
	# The same quay survives a change of worker, language or stock.
	var h := (key + "/tide/loft").hash()
	return LOCAL.get(biome, 0) if h % 6 < 3 else h % 3


static func livery_side(key: String) -> int:
	# Take a high bit so the colour pair stays independent of family().
	return ((key + "/tide/bolt").hash() >> 13) & 1


func _block(body: StaticBody3D, label: String, centre: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var part := CollisionShape3D.new()
	part.name = label
	part.shape = box
	part.position = centre
	body.add_child(part)


func _deck(layer: int) -> void:
	var body := StaticBody3D.new()
	body.name = "Landing"
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	var mid := (LAND + SEA) * .5
	var span := LAND - SEA
	_block(body, "Floor", Vector3(.0,-.175,mid), Vector3(2.*HALF,.35,span))
	# The gates are open for slings and the camera. Their continuous low
	# curb still stops the motor, independent of the visual detail tier.
	for s: float in [-1.,1.]:
		_block(body, "East" if s > .0 else "West",
				Vector3(s*(HALF-.5*EDGE),.5*RAIL,mid), Vector3(EDGE,RAIL,span))
		_block(body, "Ferry" if s > .0 else "Freight",
				Vector3(.0,.5*RAIL,mid+s*.5*(span-EDGE)), Vector3(2.*HALF,RAIL,EDGE))
	# Include the drawer pulls at the front and both hanging life rings.
	# A walker can still cross between each ring and the end rail.
	var centre := CABINET.get_center()
	_block(body,"Market",Vector3(centre.x,1.09,centre.y),Vector3(CABINET.size.x,2.18,CABINET.size.y))


func _part(label: String, geometry: ArrayMesh, reach: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = geometry
	part.material_override = _ink
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = .09
	part.visibility_range_end = reach
	part.visibility_range_end_margin = 4.
	add_child(part)
	return part


func build(spec: Dictionary) -> void:
	if _ink:
		set_open(spec.get("open",false))
		return
	var key := String(spec.get("key",""))
	var biome := String(spec.get("biome",""))
	var role := int(spec.get("role",-1))
	var layer := int(spec.get("layer",0))
	if key.is_empty() or role < 0 or role >= STOCK.size() or layer <= 0:
		return
	name = "FloatingQuay"
	var variant := family(key,biome)
	style = MARKET[variant]
	var livery: Array = Kit.LIVERY.get(biome,Kit.LIVERY.orchard)
	var side := livery_side(key)
	var local := Color(livery[side])
	var enamel: Color = COLOURS[variant].lerp(local,.22)
	var trim := Color(livery[1-side]).lerp(Color("ffd582"),.15)
	_ink = ShaderMaterial.new()
	_ink.shader = SALT
	_ink.set_shader_parameter("hull",Vector3(enamel.r,enamel.g,enamel.b))
	_ink.set_shader_parameter("tape",Vector3(trim.r,trim.g,trim.b))
	_ink.set_shader_parameter("grain",Kit.Wharf._map("grain"))
	_phase.x = float((key + "/tide/wind").hash() % 16384) * TAU / 16384.
	_phase.y = _phase.x * .25
	_ink.set_shader_parameter("phase",_phase)
	_deck(layer)
	_part("Pontoons",load(ART+"landing.res"),REACH)
	_part("Market",load(ART+style+".res"),REACH)
	_hatch = load(ART+"shutter.res")
	_wares = load(ART+STOCK[role]+".res")
	_window = _part("Counter",_hatch,93.)
	_lamp = OmniLight3D.new()
	_lamp.name = "WorkLight"
	_lamp.position = FACE
	_lamp.light_color = Color("ffc581")
	_lamp.omni_range = 3.45
	_lamp.shadow_enabled = false
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 10.
	_lamp.distance_fade_length = 9.
	add_child(_lamp)
	set_open(spec.get("open",false))


func set_open(value: bool) -> void:
	if not _window:
		return
	# Preserve the Field-assigned layer and any host visibility override.
	trading = value
	_window.mesh = _wares if trading else _hatch
	_ink.set_shader_parameter("trading",trading)
	_lamp.light_energy = .81 if trading else .29


func tick(dt: float, eye: Vector3) -> void:
	if not _ink or dt <= .0 or not is_finite(dt) or not is_visible_in_tree() or get_tree().paused:
		return
	# All frequencies for cloth, plants and buoys repeat after 20 turns.
	# Integrate the fan separately so starting the works never jumps a vane.
	_phase.x = fposmod(_phase.x+dt,TAU*20.)
	_phase.y = fposmod(_phase.y+dt*(.95 if trading else .25),TAU)
	_rest -= dt
	if _rest > .0:
		return
	var d2 := eye.distance_squared_to(FACE)
	if d2 > 48.*48.:
		_rest = .25
		return
	_rest = .033 if d2 < 14.*14. else .091
	_ink.set_shader_parameter("phase",_phase)
