# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One outdoor visit. FieldLanding forwards actual pilot contacts in field
## metres. Motion, weathering and culling are all driven by its shared tick.
const Fit := preload("fit.gd")
const Scatter := preload("scatter.gd")
const Pad := preload("../frontier_pad.gd")
const Town := preload("../districts/survey.gd")
const LIMIT := 24 # Four vec4s per sole in pressed.gdshader.
const RANGE := {"Near":8., "Normal":10.7, "Far":12.5}
const DENSITY := {"Reduced":.56, "Normal":.85, "Full":1.}
enum { SAND, GRASS, LEAVES, BASALT, GLASS, STONE, WATER, FILM }
const SURFACE := {"sand":SAND,"grass":GRASS,"leaves":LEAVES,"basalt":BASALT,
	"glass":GLASS,"stone":STONE,"water":WATER}
const LASTS := [36., 6.8, 8.7, 9.3, 5.5, 3.4, 1.28]
const PRESS := [1., .68, .77, .7, .6, .59, 1.]


class Mark:
	var pose: Transform3D
	var relief: PackedVector4Array
	var family: int
	var number: int
	var age: float
	var life: float
	var pressure: float
	var wet: float


var _field: WeakRef
var _fit: Fit
var _biome := ""
var _press: MultiMeshInstance3D
var _skips: Scatter
var _ink := ShaderMaterial.new()
var _pool: Array[Mark] = []
var _relief := PackedVector4Array()
var _seat := PackedInt64Array()
var _serial := 0
var _active := false
var _reach := 10.7
var _density := .85
var _transfer := .0
var _tide := .0
var _origin := Vector3.INF
var _display: Node
var _sun := -1.
var _breeze := Vector2.INF


func _build() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.subdivide_width = 1
	plane.subdivide_depth = 3
	_ink.shader = preload("res://shaders/prints/pressed.gdshader")
	_ink.set_shader_parameter(&"pressure",preload("res://assets/frontier/prints/pressed.res"))
	_ink.render_priority = 2
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = plane
	row.use_custom_data = true
	row.instance_count = LIMIT
	row.visible_instance_count = 0
	_press = MultiMeshInstance3D.new()
	_press.name = "Impressions"
	_press.multimesh = row
	_press.material_override = _ink
	_press.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_press.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_press.extra_cull_margin = .07
	add_child(_press)
	_skips = Scatter.new()
	add_child(_skips)
	_relief.resize(4*LIMIT)
	_seat.resize(LIMIT)
	for i in LIMIT:
		_pool.append(Mark.new())


func mount(field) -> void:
	drop()
	if field.entry.get("kind")!="island" or not field.climate or not Scatter.PETAL.has(field.climate.id):
		return
	var fit := Fit.new()
	if not fit.bind(field) or not is_finite(fit.sea):
		return
	if not _press:
		_build()
	name = "FrontierPrints"
	_field = weakref(field)
	_fit = fit
	_biome = field.climate.id
	_press.layers = field.SKY_LAYER
	_skips.layers = field.SKY_LAYER
	_skips.tune(_biome,field.climate.tile_seed)
	var palette: Dictionary = field.climate.recipe
	_ink.set_shader_parameter(&"earth",Color(palette.ground))
	_ink.set_shader_parameter(&"rock",Color(palette.rock))
	_ink.set_shader_parameter(&"foam",Color("fffde7").lerp(Color(palette.water),.26))
	_ink.set_shader_parameter(&"sea",_fit.sea)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()
	clear()


func _settings() -> void:
	var prefs: Dictionary = _display.values if _display else {}
	_reach = RANGE.get(prefs.get("Scenery distance"),10.7)
	_density = DENSITY.get(prefs.get("Particles"),.85)


func clear() -> void:
	_active = false
	_transfer = 0.
	_tide = 0.
	_serial = 0
	_origin = Vector3.INF
	if _press:
		_seat.fill(0)
		for mark in _pool:
			mark.life = 0.
		_press.multimesh.visible_instance_count = 0
		_press.hide()
		_skips.clear()


func drop() -> void:
	clear()
	if is_instance_valid(_display) and _display.changed.is_connected(_settings):
		_display.changed.disconnect(_settings)
	_display = null
	_field = null
	_fit = null
	_biome = ""


func _exit_tree() -> void:
	drop()


# Replace an overlapping heel first, then a vacancy, then the oldest
# contact. Rings may overlap. No new nodes or timers on a running step.
func _mark(pose: Transform3D, family: int, pressure: float, wet: float,
		life: float, relief := PackedVector4Array()) -> void:
	var best := _pool[0]
	for mark in _pool:
		if mark.life <= 0.:
			best = mark
		elif family<WATER and mark.family<WATER and mark.pose.origin.distance_squared_to(pose.origin)<.007:
			best = mark
			break
		elif best.life>0. and mark.number<best.number:
			best = mark
	_active = true
	_serial += 1
	best.number = _serial
	best.age = 0.
	best.pose = pose
	best.family = family
	best.life = life
	best.pressure = pressure
	best.wet = wet
	best.relief = relief


func _print(at: Vector3, forward: Vector3, right: bool, family: int, force: float, wet: float) -> void:
	var face := _fit.sample(at)
	if face == Fit.MISSING or face.w<_fit.sea-.01:
		return
	# The physical boot is at the centre-line height plus a small lateral
	# shift. Allow its slope error, never bridge a deck down onto the soil.
	var gap := absf(at.y-Fit.Coast.GAP-face.w)
	if gap>.042+.116*sqrt(maxf(0.,1.-face.y*face.y)):
		return
	var pose := _fit.sole(at,face,forward,force)
	var relief := _fit.corrections(pose)
	if relief.is_empty():
		return
	var strength := (.52+.56*force)*float(PRESS[family])
	var length := (.76+.32*force)*float(LASTS[family])
	_mark(pose,family,strength if right else -strength,wet,length,relief)


# A thin wash across packed grains or a rain-saturated, near-level patch.
# Follow the same local facets as the boot. Leave the lasting tread below.
func _film(at: Vector3, face: Vector4, toe: Vector3, force: float) -> void:
	var pose := _fit.sole(at,face,toe,force)
	pose.basis.x = pose.basis.x.normalized()*(.36+.19*force)
	pose.basis.z = pose.basis.z.normalized()*(.38+.24*force)
	var relief := _fit.corrections(pose)
	if not relief.is_empty():
		_mark(pose,FILM,.33+.17*force,1.,.59+.16*force,relief)


func _splash(at: Vector3, toe: Vector3, land: bool, force: float) -> void:
	var depth := _fit.sea-at.y
	if depth<-.035:
		return
	at.y = _fit.sea+.009
	var along := Vector3(toe.x,0.,toe.z).normalized()
	var width := (.69+.54*force)* (1.38 if land else 1.)
	var pose := Transform3D(Basis(along.cross(Vector3.UP)*width,Vector3.UP,-along*width*1.11),at)
	var push := (.61+.39*force)*lerpf(.7,1.,smoothstep(-.025,.11,depth))
	_mark(pose,WATER,push,1.,LASTS[WATER]+.48*force)
	_skips.kick("water",at,Vector3.UP,along,push,1.,land,_density)
	_transfer = 1.


func touch(material: String, at: Vector3, up: Vector3, land: bool,
		crouch: bool, speed: float, right: bool, forward: Vector3) -> void:
	if not _field or not is_inside_tree() or get_tree().paused:
		return
	var field = _field.get_ref()
	if not field or not at.is_finite() or not up.is_finite() or not forward.is_finite() or not is_finite(speed):
		return
	var normal := up.normalized()
	var toe := forward.slide(normal).normalized()
	if normal.y<.48 or toe.is_zero_approx():
		return
	var force := 1. if land else (.27+.62*smoothstep(.32,6.2,speed))
	if crouch and not land:
		force *= .51
	if material=="water":
		_splash(at,toe,land,force)
		return
	var family: int = SURFACE.get(material,-1)
	if family<0 and material not in ["timber","copper"]:
		return
	var xz := Vector2(at.x,at.z)
	var deck := family<0 or (absf(at.y)<.2 and xz.length_squared()<Pad.RADIUS*Pad.RADIUS)
	if field.town and (Town.LANDING.has_point(xz) or Town.PARCEL.has_point(xz)):
		deck = true
	var rain: float = field.climate.weather.rain
	var wet := maxf(rain,_transfer)
	if deck:
		# Uncertain seams and moving boards take just a momentary kick.
		_skips.kick(material,at,normal,toe,force,wet,land,_density)
		return
	var face := _fit.sample(at)
	if face == Fit.MISSING or absf(at.y-Fit.Coast.GAP-face.w)>.15:
		return
	var height := face.w-_fit.sea
	var wash := 1.-smoothstep(.07,.28+.26*_tide,height)
	wet = maxf(wet,wash)
	if _biome in ["fen","reed"]:
		wet = maxf(wet,.62)
	if land:
		var heel := toe.cross(normal)*.083+toe*(.021 if right else -.021)
		_print(at-heel,toe,false,family,force,wet)
		_print(at+heel,toe,true,family,force,wet)
	else:
		_print(at,toe,right,family,force,wet)
	if family in [SAND,LEAVES] and face.y>.974 and force>.5:
		if rain>.83 or (wash>.84 and _tide>.5):
			_film(at,face,toe,force)
	at.y = face.w
	_skips.kick(material,at,normal,toe,force,wet,land,_density)


func tick(dt: float, eye_global: Vector3, day: float, tide: float, feet: Vector3) -> void:
	if not _field or not is_inside_tree() or get_tree().paused or dt<=0. or not is_finite(dt):
		return
	var field = _field.get_ref()
	if not field:
		drop()
		return
	_tide = clampf(tide,0.,1.)
	if not _active and not _skips.active and _transfer<=0.:
		return
	var eye := eye_global-global_position if feet.is_finite() else Vector3.INF
	var wind: Vector2 = field.climate.weather.wind
	var rain: float = field.climate.weather.rain
	var gust := clampf(wind.length(),0.,1.)
	_transfer = maxf(.0,_transfer-dt*(.47+.24*gust))
	_skips.step(dt,eye,wind,day,_reach*.83)
	if not _active:
		return
	var batch := _press.multimesh
	var shown := 0
	var changed := false
	var moved := false
	var bounds := AABB()
	_active = false
	for mark in _pool:
		if mark.life<=0.:
			continue
		var rate := 1.
		if mark.family<WATER:
			var height := mark.pose.origin.y-_fit.sea
			var surge := 1.-smoothstep(.021,.093+.19*_tide,height)
			rate += surge*(3.+19.*_tide)+rain*1.68+gust*(1.-mark.wet)*1.13
			mark.wet = move_toward(mark.wet,maxf(surge,rain),dt*(.028+.04*gust))
		mark.age += dt*rate/mark.life
		if mark.age>=1.:
			mark.life = 0.
			continue
		_active = true
		var d := eye.distance_squared_to(mark.pose.origin)
		if d>=_reach*_reach:
			continue
		# Bound only the live prefix. A previous landing at the opposite
		# end of an island must not keep the whole batch in the frustum.
		bounds = AABB(mark.pose.origin,Vector3.ZERO) if not shown else bounds.expand(mark.pose.origin)
		if _seat[shown]!=mark.number:
			moved = true
			_seat[shown] = mark.number
			batch.set_instance_transform(shown,mark.pose)
			if not mark.relief.is_empty():
				for j in 4:
					_relief[4*shown+j] = mark.relief[j]
				changed = true
		var gain := 1.-smoothstep(.42,1.,d/(_reach*_reach))
		batch.set_instance_custom_data(shown,Color(mark.family,mark.age,mark.pressure*gain,mark.wet))
		shown += 1
	if shown and (moved or batch.visible_instance_count!=shown):
		# Half diagonal of the broadest landing ripple is 1.27 m.
		batch.custom_aabb = bounds.grow(1.29)
	batch.visible_instance_count = shown
	_press.visible = shown>0
	if shown:
		if changed:
			_ink.set_shader_parameter(&"fit",_relief)
		if _origin!=global_position:
			_origin = global_position
			_ink.set_shader_parameter(&"field_origin",_origin)
		if _sun!=day:
			_sun = day
			_ink.set_shader_parameter(&"day",day)
		if _breeze!=wind:
			_breeze = wind
			_ink.set_shader_parameter(&"breeze",wind)
