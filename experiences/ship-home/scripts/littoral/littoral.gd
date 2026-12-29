# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## An outdoor FieldLanding owns the artwork and clock. Nothing attaches
## to the borrowed landmark or modifies its water, ground or collision.
const Waterline := preload("waterline.gd")
const Drifts := preload("drifts.gd")
const Weather := preload("../island_weather.gd")
# Backwash, crest, exposure, then mobility and maximum draft in metres
# for a unit silhouette. Higher draft lets water bury low broken edges.
const PALETTE := {
	"orchard": ["167f70","fffad4",.89,Vector2(.95,.021)],
	"autumn": ["19635e","ffe6ad",1.,Vector2(1.,.023)],
	"reed": ["1b513b","eaffbd",.62,Vector2(.74,.008)],
	"fen": ["103454","7cffdb",.51,Vector2(.78,.009)],
	"prism": ["3052aa","d0ffff",1.17,Vector2(.014,.031)],
	"steppe": ["53494d","ffdfae",.85,Vector2(.023,.024)],
	"ember": ["401e35","ffb278",.76,Vector2(.19,.039)],
}
const DISTANCE := {"Near": 59., "Normal": 82., "Far": 106.}
const STEP := 2.5
const COVER := {"Sparse":.47, "Normal":.82, "Dense":1.}
const LIMIT := Waterline.LIMIT
const FORMS := "res://assets/frontier/littoral/"

var _edge := Waterline.new()
var _drifts := Drifts.new()
var _paint := ShaderMaterial.new()
var _rafts: MultiMeshInstance3D
var _beds: Dictionary[Vector2i, Array] = {}
var _density := .0
var _display: Node
var _weather: Weather
var _sheet: MeshInstance3D
var _wash := ShaderMaterial.new()
var _reach := .0
var _growth_range := .0
var _last := Vector3.INF
var _flow := Vector4.INF

func build(field) -> void:
	if _sheet or field.entry.get("kind") != "island" or not field.climate or not PALETTE.has(field.climate.id):
		return
	var terrain: MeshInstance3D = field.terrain
	if not terrain or not _edge.trace(terrain,field.entry.land.form):
		return
	name = "FrontierLittoral"
	position = field.child.position + terrain.position + Vector3.UP*Waterline.Shelf.SEA
	_weather = field.climate.weather
	var palette: Array = PALETTE[field.climate.id]
	_wash.shader = preload("res://shaders/littoral/wash.gdshader")
	_wash.set_shader_parameter(&"ripples",field.water.get_shader_parameter(&"ripples"))
	_wash.set_shader_parameter(&"undertow",Color(palette[0]))
	_wash.set_shader_parameter(&"pearl",Color(palette[1]))
	_wash.set_shader_parameter(&"exposure",palette[2])
	_wash.set_shader_parameter(&"level",Waterline.Shelf.SEA)
	_wash.set_shader_parameter(&"limit",Waterline.DEPTH)
	_wash.set_shader_parameter(&"climb",Waterline.CLIMB)
	_wash.render_priority = -30
	field.shade_materials.append(_wash)
	_sheet = MeshInstance3D.new()
	_sheet.name = "Swash"
	_sheet.mesh = _edge.sheet
	_sheet.material_override = _wash
	_sheet.layers = field.SKY_LAYER
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sheet.hide()
	add_child(_sheet)
	var biome: String = field.climate.id
	var forms := load(FORMS+biome+".res") as ArrayMesh
	if forms:
		_drifts.survey(field,_edge)
		_wash.set_shader_parameter(&"imprint",forms.get_meta(&"contact"))
		_wash.set_shader_parameter(&"side",forms.get_meta(&"side"))
		_paint.shader = preload("res://shaders/littoral/drift.gdshader")
		_paint.set_shader_parameter(&"forms",forms.get_meta(&"forms"))
		_paint.set_shader_parameter(&"flotation",palette[3])
		field.shade_materials.append(_paint)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = forms
		batch.instance_count = LIMIT
		batch.visible_instance_count = 0
		_rafts = MultiMeshInstance3D.new()
		_rafts.name = "Drifts"
		_rafts.layers = field.SKY_LAYER
		_rafts.multimesh = batch
		_rafts.material_override = _paint
		_rafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rafts.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_rafts.hide()
		add_child(_rafts)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = DISTANCE.get(values.get("Scenery distance"),82.)
	_wash.set_shader_parameter(&"reach",_reach)
	_density = COVER.get(values.get("Ground cover"),.82)
	_growth_range = _reach*.38
	_paint.set_shader_parameter(&"reach",_growth_range)
	_wash.set_shader_parameter(&"growth",_growth_range)
	_last = Vector3.INF

func _near(eye: Vector3) -> bool:
	if eye.y > _reach + STEP or eye.y < -STEP:
		return false
	var p := Vector2(eye.x,eye.z)
	var reach := _reach + STEP + Waterline.CELL*.71
	var limit := reach*reach-eye.y*eye.y
	for cell in _edge.cells:
		var centre := (Vector2(cell)+Vector2.ONE*.5)*Waterline.CELL
		if centre.distance_squared_to(p) < limit:
			return true
	return false

# Refill only after travelling STEP metres, including for landing and
# photo cameras. The shader tapers each stem inside the refill radius.
func _populate(eye: Vector3) -> void:
	var limit := _growth_range+STEP
	var p := Vector2(eye.x,eye.z)
	var visible: Array[Drifts.Piece] = []
	var kept: Dictionary[Vector2i,Array] = {}
	if _sheet.visible and absf(eye.y) <= limit:
		# A satellite may reach outside its parent cell. Include the
		# entire clump before filtering each piece by its own distance.
		var extent := sqrt(limit*limit-eye.y*eye.y)+Drifts.SPAN
		var lo := Vector2i(((p-Vector2.ONE*extent)/Drifts.CELL).floor())
		var hi := Vector2i(((p+Vector2.ONE*extent)/Drifts.CELL).floor())
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var cell := Vector2i(x,z)
				if not _drifts.anchors.has(cell):
					continue
				var min_at := Vector2(cell)*Drifts.CELL
				if p.distance_squared_to(p.clamp(min_at,min_at+Vector2.ONE*Drifts.CELL)) > extent*extent:
					continue
				kept[cell] = _beds[cell] if _beds.has(cell) else _drifts.grow(cell)
				for item: Drifts.Piece in kept[cell]:
					if item.rank <= _density and eye.distance_squared_to(item.pose.origin) <= limit*limit:
						visible.append(item)
	_beds = kept
	if visible.size() > LIMIT:
		visible.sort_custom(func(a,b): return eye.distance_squared_to(a.pose.origin) < eye.distance_squared_to(b.pose.origin))
		visible.resize(LIMIT)
	if visible.is_empty() and not _rafts.visible:
		return
	var batch := _rafts.multimesh
	# One vec4 per silhouette, refreshed only when crossing the step.
	# XZ axis length stores scale (<1.6) and variant in separate ranges.
	var contacts := PackedVector4Array()
	contacts.resize(LIMIT)
	for i in visible.size():
		var pose := visible[i].pose
		var dye := visible[i].dye
		batch.set_instance_transform(i,pose)
		batch.set_instance_custom_data(i,dye)
		var axis := Vector2(pose.basis.x.x,pose.basis.x.z)
		axis += axis.normalized()*(2.*floorf(dye.r*4.))
		contacts[i] = Vector4(pose.origin.x,pose.origin.z,axis.x,axis.y)
	_wash.set_shader_parameter(&"contacts",contacts)
	batch.visible_instance_count = visible.size()
	_rafts.visible = not visible.is_empty()

func tick(clock: float, camera: Camera3D) -> void:
	if not _sheet or not camera or not is_visible_in_tree() or get_tree().paused:
		return
	var eye := to_local(camera.global_position)
	if _last.distance_squared_to(eye) > STEP*STEP:
		_last = eye
		_sheet.visible = _near(eye)
		if _rafts:
			_populate(eye)
	if not _sheet.visible:
		return
	var flow := Vector4(_weather.wind.x,_weather.wind.y,_weather.rain,clock)
	if flow != _flow:
		_flow = flow
		_wash.set_shader_parameter(&"flow",flow)
		if _rafts:
			_paint.set_shader_parameter(&"flow",flow)
