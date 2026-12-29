# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Field-local living water. The field owns the visit, clock and weather.
## The two observers are independent. Only the pilot can disturb a pool.
const School := preload("school.gd")
const Banks := School.Banks
const FORMS := "res://assets/frontier/shoallife/"
const RANGE := {"Near":13.5,"Normal":18.5,"Far":23.}
const MAX_SCHOOLS := 4
const CAP := School.MAX_MEMBERS*MAX_SCHOOLS
const SLOP := Banks.RADIUS+.69

var schools: Array[School] = []
var _clock := .0
var _awoke := INF
var _reach := 18.5
var _display: Node
var _weather
var _body := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _swimmers: MultiMeshInstance3D
var _wakes: MultiMeshInstance3D
var _active: Array[School] = []
var _count := 0

func build(field) -> void:
	if _swimmers or field.entry.get("kind")!="island" or not field.climate \
			or not field.littoral or not field.underfoot:
		return
	name = "FrontierShoals"
	var biome: String = field.climate.id
	if not School.SPECIES.has(biome):
		return
	for pool in Banks.new().find_pools(field.littoral,field.underfoot.patches):
		schools.append(School.new(pool,biome))
	if schools.is_empty():
		return
	var model := load(FORMS+biome+".res") as ArrayMesh
	if not model:
		return
	_weather = field.climate.weather
	_body.shader = preload("res://shaders/shoallife/skin.gdshader")
	_water.shader = preload("res://shaders/shoallife/wake.gdshader")
	# Draw after the existing translucent shore. Top skins and their
	# soft water prints occupy the same unmodified opaque lagoon.
	_body.render_priority = -26
	_water.render_priority = -27
	for paint in [_body,_water]:
		paint.set_shader_parameter(&"family",model.get_meta(&"family"))
		paint.set_shader_parameter(&"accent",model.get_meta(&"accent"))
		paint.set_shader_parameter(&"ripples",field.water.get_shader_parameter(&"ripples"))
		field.shade_materials.append(paint)
	var surface := PlaneMesh.new()
	surface.size = Vector2(1.14,1.26)
	surface.center_offset = Vector3(.0,.011,.128)
	surface.subdivide_width = 0
	surface.subdivide_depth = 0
	_swimmers = _batch("Swimming",model,_body,field.SKY_LAYER)
	_wakes = _batch("Surface",surface,_water,field.SKY_LAYER)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()

func _batch(label: String, mesh: Mesh, paint: ShaderMaterial, layer: int) -> MultiMeshInstance3D:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_custom_data = true
	# Compatibility multiplies the baked vertex pigment by an instance
	# tint. Pin it once on the skins. The wake never reads COLOR.
	data.use_colors = paint==_body and RenderingServer.get_current_rendering_method()=="gl_compatibility"
	data.mesh = mesh
	data.instance_count = CAP
	if data.use_colors:
		for i in CAP:
			data.set_instance_color(i,Color.WHITE)
	data.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.layers = layer
	batch.multimesh = data
	batch.material_override = paint
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	batch.hide()
	add_child(batch)
	return batch

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = RANGE.get(values.get("Scenery distance"),18.5)
	_body.set_shader_parameter(&"reach",_reach)
	_water.set_shader_parameter(&"reach",_reach)

# A visit can start with both springs already heard. Repeating the
# notification never replays a pulse or changes any persistent state.
func awaken() -> void:
	if not is_finite(_awoke):
		_awoke = _clock

func _visible_pools(camera: Camera3D) -> void:
	_active.clear()
	var eye := to_local(camera.global_position)
	if eye.y<=schools[0].pool.centre.y or eye.y>schools[0].pool.centre.y+_reach+SLOP:
		return
	var planes: Array[Plane]
	var limit := (_reach+SLOP)*(_reach+SLOP)
	for school in schools:
		var centre := school.pool.centre
		if eye.distance_squared_to(centre)>limit:
			continue
		if planes.is_empty():
			planes = camera.get_frustum()
		var p := to_global(centre)
		var offscreen := false
		for plane in planes:
			if plane.distance_to(p)>SLOP:
				offscreen = true
				break
		if not offscreen:
			_active.append(school)
	if _active.size()>MAX_SCHOOLS:
		_active.sort_custom(func(a,b):return eye.distance_squared_to(a.pool.centre)<eye.distance_squared_to(b.pool.centre))
		_active.resize(MAX_SCHOOLS)

func tick(dt: float, camera: Camera3D, local_feet: Vector3) -> void:
	if not _swimmers or not camera or dt<.0 or not is_visible_in_tree() or get_tree().paused:
		return
	_clock += dt
	_visible_pools(camera)
	if _active.is_empty() and _count==0:
		return
	var count := 0
	if not _active.is_empty():
		var rain: float = _weather.rain
		var awake := smoothstep(.0,1.6,_clock-_awoke) if is_finite(_awoke) else .0
		var flow := Vector3(_clock,rain,awake)
		_body.set_shader_parameter(&"flow",flow)
		_water.set_shader_parameter(&"flow",flow)
		var bodies := _swimmers.multimesh
		var wakes := _wakes.multimesh
		for school in _active:
			if dt>.0:
				school.approach(_clock,local_feet)
			school.pose(_clock,rain,awake)
			for fish in school.members:
				bodies.set_instance_transform(count,fish.pose)
				bodies.set_instance_custom_data(count,fish.skin)
				wakes.set_instance_transform(count,fish.pose)
				wakes.set_instance_custom_data(count,fish.wake)
				count += 1
	if count!=_count:
		_count = count
		_swimmers.multimesh.visible_instance_count = count
		_wakes.multimesh.visible_instance_count = count
		_swimmers.visible = count>0
		_wakes.visible = count>0
