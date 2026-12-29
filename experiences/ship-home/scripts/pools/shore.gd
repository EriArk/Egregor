# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Two local batches for the nearest coves. No floor, game state or timer.
## The survey is borrowed only during mount. Positions stay in field space.
const IslandWeather = preload("../island_weather.gd")
const Paint = preload("palette.gd")
const Bays = preload("../tidelands/bays.gd")
const ART := "res://assets/frontier/pools/"
const CAP := 2
const FRAGMENTS := 18
const RANGES := {"Near":20., "Normal":27., "Far":34.}
const EDGE := 1.75

class Cove:
	var pose: Transform3D
	var properties: Color
	var strand: Vector4
	var bed: float

var _coves: Array[Cove] = []
var _stone := ShaderMaterial.new()
var _film := ShaderMaterial.new()
var _ledges: MultiMeshInstance3D
var _water: MultiMeshInstance3D
var _inks: Array
var _weather: IslandWeather
var _display: Node
var _reach := 27.
var _clock := 0.
var _last_eye := Vector3.INF
var _last_axis := Vector3.INF
var _last_fov := .0
var _near := -1
var _next := -1
var _focus := -1
var _phase := 0
var _hint := 0.

func mount(field, map: Bays) -> void:
	if _ledges or not map or map.sites.is_empty() or field.entry.get("kind")!="island": return
	var id: String = field.entry.habitat.biome
	if not Paint.PIGMENT.has(id): return
	var model := load(ART+id+".res") as ArrayMesh
	if not model: return
	var profiles := PackedVector4Array()
	profiles.resize(Bays.LIMIT)
	var roots: PackedVector2Array = model.get_meta(&"footholds",PackedVector2Array())
	if roots.size()!=FRAGMENTS: return
	var faces := PackedVector4Array()
	faces.resize(Bays.LIMIT*FRAGMENTS)
	for i in mini(Bays.LIMIT,map.sites.size()):
		var site := _fit(map,map.sites[i],i)
		profiles[i] = site.strand
		for j in roots.size():
			faces[i*FRAGMENTS+j] = _face(map,site.pose,roots[j])
		_coves.append(site)
	name = "FrontierPools"
	_weather = field.climate.weather
	_inks = field.shade_materials
	_stone.shader = preload("res://shaders/pools/ledge.gdshader")
	_stone.set_shader_parameter("footholds",faces)
	_stone.set_shader_parameter("grain",preload("res://assets/pier03/coast/granite.res"))
	_film.shader = preload("res://shaders/pools/film.gdshader")
	_film.set_shader_parameter("formation",Paint.FORMATIONS.find(id))
	_film.set_shader_parameter("strand",profiles)
	_film.set_shader_parameter("ripples",preload("res://assets/pier03/coast/ripples.res"))
	_film.set_shader_parameter("bowl",Paint.rgb(id,6))
	_film.set_shader_parameter("shallows",Paint.rgb(id,7))
	# After the visible lagoon wash, below the passing schools.
	_film.render_priority = -28
	for ink in [_stone,_film]:
		ink.set_shader_parameter("nacre",Paint.rgb(id,3))
		ink.set_shader_parameter("tip",Paint.rgb(id,4))
		_inks.append(ink)
	_ledges = _batch("Strand",model,_stone,field.SKY_LAYER)
	_water = _batch("Basin",preload("res://assets/frontier/pools/film.res"),_film,field.SKY_LAYER)
	_display = get_node_or_null("/root/GameDisplay")
	if _display: _display.changed.connect(_settings)
	_settings()

func _fit(map: Bays, bay: Dictionary, ordinal: int) -> Cove:
	var site := Cove.new()
	var seed_id: int = bay.seed
	var axes: Basis = bay.frame.basis
	# Mirror the complete formation, including its shell seats. Keep the
	# centre of the tide film exactly on the common specimen anchor.
	var width := .962+.039*float(seed_id%137)/136.
	if (seed_id/137)%2: width = -width
	site.pose = Transform3D(Basis(axes.x*width,axes.y,axes.z),bay.centre)
	# Bury the rock feet in the actual submerged faces. On a steep cut
	# the sea masks the longer skirts, never a floating underside.
	var floor_y := -.04
	for x: float in [-1.25,-.64,.0,.64,1.25]:
		for z: float in [-.70,.0,.63]:
			var y := map.ground(site.pose*Vector3(x,0,z))
			if is_finite(y): floor_y = minf(floor_y,y-site.pose.origin.y)
	site.bed = floor_y-.13
	# Three short cross-sections fit the wet-sand tongue. Sample both
	# flanks because the coastline may turn inside a single pool.
	var rise := _height(map,site,.0,1.01)
	site.strand = Vector4(_height(map,site,-.88,.68),_height(map,site,-.88,1.01),
		_height(map,site,.88,.68),_height(map,site,.88,1.01))
	var variation := float(seed_id%997)/997.
	site.properties = Color(variation,(ordinal+.5)/Bays.LIMIT,clampf(-site.bed*.25,.0,1.),clampf(rise/.33,.0,1.))
	return site

func _height(map: Bays, site: Cove, x: float, z: float) -> float:
	var y := map.ground(site.pose*Vector3(x,0,z))
	return y-site.pose.origin.y if is_finite(y) else .0

# Hard fragments need a different fit from the soft edge of the wash.
# Pull the true plane under each pivot into the (possibly mirrored)
# local frame only once. The shader can then seat every corner on it.
func _face(map: Bays, frame: Transform3D, root: Vector2) -> Vector4:
	var surface := map.floor_map.contact(Bays.plan(frame*Bays.at(root,.0)))
	if not surface.is_finite() or surface.y<=.01: return Vector4(.0,.0,-.35,-.35)
	var n := Vector3(surface.x,surface.y,surface.z)
	var slope := -Vector2(n.dot(frame.basis.x),n.dot(frame.basis.z))/n.y
	var height := surface.w-Bays.Coast.GAP-frame.origin.y
	return Vector4(slope.x,slope.y,height-slope.dot(root),height)

func _batch(label: String, form: Mesh, ink: ShaderMaterial, layer: int) -> MultiMeshInstance3D:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_custom_data = true
	data.use_colors = ink==_stone
	data.mesh = form
	data.instance_count = CAP
	# Compatibility multiplies the baked vertex pigment by this tint.
	if data.use_colors:
		for i in CAP: data.set_instance_color(i,Color.WHITE)
	data.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = data
	batch.layers = layer
	batch.material_override = ink
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	batch.hide()
	add_child(batch)
	return batch

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = RANGES.get(values.get("Scenery distance"),27.)
	for ink in [_stone,_film]: ink.set_shader_parameter("reach",_reach)
	_last_eye = Vector3.INF

func apply(focus: int, phase: int, hint: float) -> void:
	_focus = focus if focus>=0 and focus<_coves.size() else -1
	_phase = clampi(phase,0,3)
	_hint = clampf(hint,0.,1.)

func _visible(p: Vector3, planes: Array[Plane]) -> bool:
	for plane in planes:
		if plane.distance_to(p)>EDGE: return false
	return true

func _select(eye: Vector3, camera: Camera3D) -> void:
	var axis := -camera.global_basis.z if camera else Vector3.ZERO
	# A stationary visitor can zoom. At the longest range the movement
	# tolerance stays inside the slack between the mesh and its cull sphere.
	var fov := camera.fov if camera else .0
	if fov==_last_fov and eye.distance_squared_to(_last_eye)<.0064 and axis.distance_squared_to(_last_axis)<.000036:
		return
	_last_fov = fov
	_last_eye = eye
	_last_axis = axis
	var planes: Array[Plane] = []
	var best := _reach*_reach
	var second := best
	var a := -1
	var b := -1
	for j in _coves.size():
		var p := _coves[j].pose.origin
		var d := eye.distance_squared_to(p)
		if d>=second or eye.y<p.y-.12: continue
		if camera:
			if planes.is_empty(): planes = camera.get_frustum()
			if not _visible(p+global_position,planes): continue
		if d<best:
			second = best
			b = a
			best = d
			a = j
		else:
			second = d
			b = j
	if _near==a and _next==b: return
	_near = a
	_next = b
	var count := int(a>=0)+int(b>=0)
	var box := AABB()
	for i in count:
		var c := _coves[a if i==0 else b]
		for batch in [_ledges,_water]:
			batch.multimesh.set_instance_transform(i,c.pose)
			batch.multimesh.set_instance_custom_data(i,c.properties)
		var bounds := AABB(c.pose.origin+Vector3(-EDGE,c.bed,-EDGE),Vector3(2.*EDGE,.32-c.bed,2.*EDGE))
		box = bounds if i==0 else box.merge(bounds)
	for batch in [_ledges,_water]:
		batch.multimesh.custom_aabb = box
		batch.multimesh.visible_instance_count = count
		batch.visible = count>0

func tick(dt: float, eye_global: Vector3, day: float, tide: float, feet: Vector3) -> void:
	if not _ledges or not is_visible_in_tree() or get_tree().paused: return
	if not eye_global.is_finite():
		clear()
		return
	_clock += maxf(0.,dt)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(eye_global)>.0625: camera = null
	_select(eye_global-global_position,camera)
	if _near<0: return
	var air := Vector4(_weather.wind.x,_weather.wind.y,_weather.rain,_weather.cloud)
	var time := Vector4(_clock,clampf(day,.0,1.),clampf(tide,.0,1.),float(_phase))
	var visit := Vector4(_focus,_hint,0.,0.)
	if feet.is_finite():
		visit.z = 1.-smoothstep(.45,2.7,feet.distance_to(_coves[_near].pose.origin))
		visit.w = _near
	for ink in [_stone,_film]:
		ink.set_shader_parameter("weather",air)
		ink.set_shader_parameter("cycle",time)
		ink.set_shader_parameter("visit",visit)

func clear() -> void:
	_last_eye = Vector3.INF
	_near = -1
	_next = -1
	_focus = -1
	_hint = 0.
	if _ledges:
		for batch in [_ledges,_water]:
			batch.multimesh.visible_instance_count = 0
			batch.hide()

func drop() -> void:
	clear()
	if is_instance_valid(_display) and _display.changed.is_connected(_settings):
		_display.changed.disconnect(_settings)
	for ink in [_stone,_film]: _inks.erase(ink)
	_inks = []
	_weather = null
	_coves.clear()
	if _ledges:
		_ledges.free()
		_water.free()
		_ledges = null
		_water = null
