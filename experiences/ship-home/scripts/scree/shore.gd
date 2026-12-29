# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Two opaque outcrops from the current province. The shore host supplies
## the finished survey, global eye and weather clock. No autonomous process.
const Strand := preload("strand.gd")
const Paint := preload("res://shaders/scree/beds.gdshader")
const PIGMENT := "res://assets/frontier/geodes/oxides.res"
const ART := "res://assets/frontier/scree/"
const RANGES := {"Near":90., "Normal":132., "Far":Strand.FAR}
const STEP := 3.
# Deep cut, host rock, resistant ledge, cap, vein. The final vector gives
# strike gradient, amplitude of folding, bed spacing and mineral radiance.
const SERIES := {
	"orchard": ["584554","bc996e","f1d992","83ae3d","ffe09b",Vector4(.09,.39,1.38,.06)],
	"autumn": ["391f3b","a34430","e1934d","c19a30","ffb84d",Vector4(-.52,.93,1.04,.22)],
	"prism": ["23214e","4053b0","82cef6","736dcd","54f6ff",Vector4(.26,.11,1.76,.89)],
	"fen": ["20243c","44615d","99904c","64a542","5effbe",Vector4(.13,.73,1.27,.64)],
	"reed": ["44273b","a55e32","e1b266","9fc73f","ffdd88",Vector4(.035,.21,.55,.04)],
	"steppe": ["512536","bd502c","f1ab58","caa041","ffd476",Vector4(-.07,.31,1.38,.09)],
	"ember": ["231831","483746","986253","af5134","ff6a20",Vector4(.12,.33,1.86,.67)]
}
var beds: Array[Dictionary] = []
var _groups: Array[MultiMeshInstance3D] = []
var _paint: ShaderMaterial
var _display: Node
var _weather
var _reach := .0
var _scale := 1.
var _eye := Vector3.INF
var _mask := 0
var _elapsed := .0
var _wind := Vector2.INF

func mount(field, map: Strand.Map) -> void:
	if _paint or not map or field.entry.get("kind")!="island" or not field.climate \
			or not field.terrain or map.floor_map._outer.is_empty():
		return
	var key: String = field.climate.id
	if not SERIES.has(key): return
	var art: Array[ArrayMesh] = [load(ART+key+"_a.res"),load(ART+key+"_b.res")]
	if not art[0] or not art[1]: return
	beds = Strand.new().survey(field,map,art)
	if beds.is_empty(): return
	name = "CoastalOutcrops"
	_weather = field.climate.weather
	_scale = Strand.distance_scale(key)
	var colours: Array = SERIES[key]
	_paint = ShaderMaterial.new()
	_paint.shader = Paint
	_paint.set_shader_parameter(&"oxides",ImageTexture.create_from_image(load(PIGMENT) as Image))
	_paint.set_shader_parameter(&"fold",colours.back())
	_paint.set_shader_parameter(&"jointed",key=="ember")
	var names := [&"shale",&"stone",&"ledge",&"crown",&"vein"]
	for i in names.size():
		var c := Color(colours[i])
		_paint.set_shader_parameter(names[i],Vector3(c.r,c.g,c.b))
	for mesh in art: _batch(mesh)
	_display = get_node_or_null("/root/GameDisplay")
	if _display: _display.changed.connect(_settings)
	_settings()

func _batch(mesh: ArrayMesh) -> void:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = mesh
	data.use_custom_data = true
	# Pin the instance multiplier on Compatibility to keep the baked weights.
	data.use_colors = RenderingServer.get_current_rendering_method()=="gl_compatibility"
	data.instance_count = (beds.size()+1)/2
	data.visible_instance_count = 0
	if data.use_colors:
		for i in data.instance_count: data.set_instance_color(i,Color.WHITE)
	var group := MultiMeshInstance3D.new()
	group.name = "Stratum"+str(_groups.size())
	group.multimesh = data
	group.material_override = _paint
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	group.layers = 1<<15
	group.hide()
	add_child(group)
	_groups.append(group)

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = _scale*RANGES.get(values.get("Scenery distance"),132.)
	_paint.set_shader_parameter(&"reach",_reach)
	_eye = Vector3.INF

# Only repack on a visibility transition. Three metres of slack keeps
# the last stippled pixels inside the active set even during a fast pan.
func _select(eye: Vector3) -> void:
	_eye = eye
	var mask := 0
	if eye.is_finite() and eye.y>Strand.Map.SEA-2. and eye.y<_reach+STEP:
		for i in beds.size():
			if eye.distance_squared_to(beds[i].pose.origin)<(_reach+STEP)*(_reach+STEP):
				mask |= 1<<i
	if mask==_mask: return
	_mask = mask
	for kind in _groups.size():
		var group := _groups[kind]
		var batch := group.multimesh
		var count := 0
		var bounds := AABB()
		for i in beds.size():
			if not (mask & (1<<i)) or beds[i].kind!=kind: continue
			var pose: Transform3D = beds[i].pose
			var ink: Color = beds[i].ink
			batch.set_instance_transform(count,pose)
			batch.set_instance_custom_data(count,ink)
			var box := pose*batch.mesh.get_aabb()
			box = box.expand(pose.origin-Vector3.UP*(ink.r*Strand.DEPTH+.1))
			bounds = box if count==0 else bounds.merge(box)
			count += 1
		if count: group.custom_aabb = bounds.grow(.6)
		batch.visible_instance_count = count
		group.visible = count>0

func tick(dt: float, eye_global: Vector3, day: float, tide: float, _feet: Vector3) -> void:
	if not _paint: return
	_elapsed = fposmod(_elapsed+maxf(.0,dt),TAU*100.)
	var eye := eye_global-global_position
	if not eye.is_finite() or not _eye.is_finite() or _eye.distance_squared_to(eye)>STEP*STEP:
		_select(eye)
	if not _mask: return
	var wind: Vector2 = _weather.wind
	if _wind!=wind:
		_wind = wind
		_paint.set_shader_parameter(&"wind",wind)
	_paint.set_shader_parameter(&"visit",Vector4(_elapsed,day,tide,_weather.rain))

func clear() -> void:
	_select(Vector3.INF)

func drop() -> void:
	clear()
	if is_instance_valid(_display) and _display.changed.is_connected(_settings):
		_display.changed.disconnect(_settings)
	_display = null
	for group in _groups: group.free()
	_groups.clear()
	beds.clear()
	_paint = null
	_weather = null
	_wind = Vector2.INF
	_elapsed = .0
