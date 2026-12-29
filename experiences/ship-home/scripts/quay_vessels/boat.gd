# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One deck-local craft, +X ahead. The host owns the mooring, path,
## heading, external water height and the cargo carried by the sling.
const ART := "res://assets/frontier/quay_vessels/"
const Enamel := preload("res://shaders/quay_vessels/enamel.gdshader")
const Foam := preload("res://shaders/quay_vessels/foam.gdshader")
const Grain := preload("res://assets/pier03/ferry/field.res")
const FAMILIES := ["packet","wheel","jet"]
const BANDS := {
	"orchard": [0,"167367","f5af47"], "autumn": [0,"913427","ffb64a"],
	"steppe": [0,"26558a","ff9240"], "reed": [1,"39734c","ffce55"],
	"fen": [1,"324575","4de6c4"], "ember": [2,"983629","ffb84e"],
	"prism": [2,"314680","55dfe0"]
}
const WATER := -.85
# Axle centre x, y, radial offset from centreline, drive radians per metre.
const DRIVES := [Vector4(-3.29,-.27,1.338,1.34), Vector4(-5.14,-.32,.0,1.23),
		Vector4(-5.54,-.75,.819,3.84)]
const THROW := .224
const LINK := 1.225
var family: int
var passenger: bool
var heave := .0
var _body: MeshInstance3D
var _wake: MeshInstance3D
var _paint := ShaderMaterial.new()
var _foam := ShaderMaterial.new()
var _phase := .0
var _time := .0
var _travel := .0
var _turn := .0

func _part(label: String, paint: ShaderMaterial) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.name = label.to_pascal_case()
	o.mesh = load(ART+label+".res")
	o.material_override = paint
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(o)
	return o

func build(spec: Dictionary, is_passenger: bool) -> void:
	if _body: return
	passenger = is_passenger
	var band: Array = BANDS.get(spec.get("biome","orchard"), BANDS.orchard)
	family = band[0]
	var address := str(spec.get("key",""))+("/passenger" if passenger else "/freight")
	_phase = TAU*posmod(address.hash(),251)/251.
	var tint := Color(band[1]).lightened(.076 if passenger else .0)
	_paint.shader = Enamel
	_paint.set_shader_parameter("field",Grain)
	_paint.set_shader_parameter("livery",tint)
	_paint.set_shader_parameter("piping",Color(band[2]))
	_paint.set_shader_parameter("axle",DRIVES[family])
	_paint.set_shader_parameter("cargo",not passenger)
	_foam.shader = Foam
	_foam.set_shader_parameter("field",Grain)
	_body = _part(FAMILIES[family]+("_ferry" if passenger else "_lighter"),_paint)
	_wake = _part(FAMILIES[family]+"_wash",_foam)
	_wake.extra_cull_margin = .28
	tick(.0,position,.0)

# Pin-to-crosshead geometry of the packet engine. The rod cannot stretch
# or pass through a singular point at either end of the piston stroke.
static func linkage(turn: float) -> Vector4:
	var pin := Vector2.from_angle(turn)*THROW
	var dy := -pin.y/LINK
	return Vector4(pin.x-THROW,pin.y,sqrt(1.-dy*dy),dy)

func tick(dt: float, eye: Vector3, speed: float) -> float:
	if not _body: return .0
	var close := position.distance_squared_to(eye)
	var pace := maxf(.0,speed)
	_time += dt
	_travel = fposmod(_travel+pace*dt,32.)
	_turn = fposmod(_turn-pace*dt*DRIVES[family].w,TAU)
	var t := _time+_phase
	var wash := smoothstep(.02,5.6,pace)
	heave = .027*sin(1.91*t)+.012*sin(3.13*t+_phase)+.005*cos(.78*t)
	_body.position.y = heave
	if passenger:
		_body.rotation = Vector3(.007*sin(1.38*t),.0,.007*cos(1.9*t)+wash*.012)
	var light := .94+.06*sin(2.41*t)
	_paint.set_shader_parameter("running",Vector4(_turn,wash,light,.46*sin(t*.93)))
	if family==0: _paint.set_shader_parameter("crank",linkage(_turn))
	_wake.visible = close < 81.*81.
	if _wake.visible:
		var fade := 1.-smoothstep(55.*55.,81.*81.,close)
		_foam.set_shader_parameter("flow",Vector4(fposmod(t,128.),_travel,wash,fade))
	return heave
