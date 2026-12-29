# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Distant walking fields only. Eye is global, all cached poses are local
## to FieldLanding. No autonomous simulation or changes to the Atlas model.
const Beds := preload("beds.gd")
const Corridors := preload("corridors.gd")
const LIBRARY := "res://assets/frontier/irises/"
const RANGE := {"Near":22.,"Normal":31.,"Far":38.}
const COVER := {"Sparse":.41,"Normal":.78,"Dense":1.}
const STEP := 3.
const CAP := 144
const REFILL := 4
const REFILL_USEC := 810
const MAX_CELLS := 144 # 12 by 12 at Far, including travel before refill
var beds := Beds.new()
var lanes := Corridors.new()
var _ink := ShaderMaterial.new()
var _shadow := ShaderMaterial.new()
var _leaves: MultiMeshInstance3D
var _contact: MultiMeshInstance3D
var _display: Node
var _cells: Dictionary[Vector2i,Array] = {}
var _near: Array[Vector2i] = []
var _waiting: Array[Vector2i] = []
var _slots: Array[Beds.Plant] = []
var _incoming: Array[Beds.Plant] = []
var _selection := 0
var _writes := 0
var _last := Vector3.INF
var _parked := Transform3D.IDENTITY
var _away := false
var _reach := 31.
var _density := .78
var _age := .0
var _flowering := INF
var _sun := Vector3.INF
var _phase := Vector2.INF
var _count := 0
var _new_cells := 0

func mount(field) -> void:
	if _leaves or field.entry.get("kind")!="island" or not field.climate or not field.underfoot:
		return
	if not beds.prepare(field):
		return
	name = "FrontierMeadow"
	var island := beds.patches.biome
	var model := load(LIBRARY+island+".res") as ArrayMesh
	if not model:
		return
	lanes.bind(field)
	_ink.shader = preload("res://shaders/irises/blossom.gdshader")
	_ink.set_shader_parameter(&"botany",model.get_meta(&"botany"))
	_ink.set_shader_parameter(&"vesper",island in ["fen","ember","prism"])
	_ink.set_shader_parameter(&"island_origin",field.terrain.global_position)
	var earth := field.terrain.get_active_material(0) as ShaderMaterial
	if earth:
		for key: StringName in [&"occlusion",&"shade_scale",&"ripples"]:
			_ink.set_shader_parameter(key,earth.get_shader_parameter(key))
	field.shade_materials.append(_ink)
	_shadow.shader = preload("res://shaders/irises/shade.gdshader")
	_shadow.set_shader_parameter(&"silhouettes",model.get_meta(&"silhouettes"))
	_shadow.render_priority = -24
	_shadow.set_shader_parameter(&"side",model.get_meta(&"side"))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*float(model.get_meta(&"side"))
	plane.subdivide_depth = 0
	plane.subdivide_width = 0
	_leaves = _batch("Blooms",model,_ink,field.SKY_LAYER)
	_contact = _batch("RootShade",plane,_shadow,field.SKY_LAYER)
	_slots.resize(CAP)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()

func _batch(label: String, shape: Mesh, ink: ShaderMaterial, layer: int) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = shape
	batch.instance_count = CAP
	batch.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.name = label
	view.multimesh = batch
	view.layers = layer
	view.material_override = ink
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.hide()
	add_child(view)
	return view

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = RANGE.get(values.get("Scenery distance"),31.)
	_density = COVER.get(values.get("Ground cover"),.78)
	_ink.set_shader_parameter(&"reach",_reach)
	_shadow.set_shader_parameter(&"reach",_reach)
	_last = Vector3.INF

func awaken() -> void:
	if not is_finite(_flowering):
		_flowering = _age

func stir(eye_position: Vector3, dt: float) -> void:
	if not _leaves or dt<.0 or not is_finite(dt) or not eye_position.is_finite() \
			or not is_visible_in_tree() or get_tree().paused:
		return
	_age += dt
	_writes = 0
	_new_cells = 0
	var field = get_parent()
	var eye := to_local(eye_position)
	if not eye.is_finite():
		return
	var revise := lanes.refresh(field)
	var frame := Transform3D.IDENTITY
	if field.away:
		frame = field.hull.transform
		frame.origin.y = .0
	if _away!=field.away or frame!=_parked:
		_parked = frame
		_away = field.away
		revise = true
	if _last.distance_squared_to(eye)>=STEP*STEP:
		_last = eye
		_schedule(eye)
		revise = true
	# Never plant the whole island. A cut discards obsolete requests.
	var end := Time.get_ticks_usec()+REFILL_USEC if not _waiting.is_empty() else 0
	for i in mini(REFILL,_waiting.size()):
		if i and Time.get_ticks_usec()>=end:
			break
		var cell: Vector2i = _waiting.pop_back()
		var plants := beds.generate(cell)
		_cells[cell] = plants
		_new_cells += 1
		if not plants.is_empty():
			revise = true
	if revise:
		_select(field.hull.industrial)
	if not _count:
		return
	var weather = field.climate.weather
	var day = field.sky.get_shader_parameter(&"day_factor")
	var sun = field.sky.get_shader_parameter(&"vault_light")
	var light := float(day) if day!=null else 1.
	var direction: Vector3 = sun if sun is Vector3 else Vector3(.51,.81,-.28)
	var bloom := smoothstep(.0,4.3,_age-_flowering) if is_finite(_flowering) else .0
	_ink.set_shader_parameter(&"weather",Vector4(weather.wind.x,weather.wind.y,weather.rain,_age))
	if _phase!=Vector2(light,bloom):
		_phase = Vector2(light,bloom)
		_ink.set_shader_parameter(&"cycle",_phase)
	if _sun!=direction:
		_sun = direction
		_ink.set_shader_parameter(&"solar",direction)
		_shadow.set_shader_parameter(&"solar",direction)

# Only the sweep around the new eye is examined, never the whole island.
# Insertion order is near to far for overflow. Reuse developed cells and
# their instance slots even after another quality setting is selected.
func _schedule(eye: Vector3) -> void:
	_near.clear()
	_waiting.clear()
	var radius := _reach+STEP
	if eye.y<Beds.SEA-1. or not beds.patches.bounds.grow(radius).has_point(eye):
		_cells.clear()
		return
	var p := Vector2(eye.x,eye.z)
	var low := Vector2i(((p-Vector2.ONE*radius)/Beds.CELL).floor())
	var high := Vector2i(((p+Vector2.ONE*radius)/Beds.CELL).floor())
	var rings := [[],[],[],[],[],[],[]]
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var cell := Vector2i(x,z)
			var a := Vector2(cell)*Beds.CELL
			var b := a+Vector2.ONE*Beds.CELL
			if p.distance_squared_to(p.clamp(a,b))>radius*radius:
				continue
			var ring := floori(p.distance_to((a+b)*.5)/Beds.CELL)
			rings[ring].append(cell)
	var retained: Dictionary[Vector2i,Array] = {}
	for ring: Array in rings:
		for cell: Vector2i in ring:
			_near.append(cell)
			if _cells.has(cell):
				retained[cell] = _cells[cell]
			else:
				_waiting.append(cell)
	_waiting.reverse()
	_cells = retained
	var extent := Vector3.ONE*(radius+1.3)
	var box := AABB(eye-extent,extent*2.)
	_leaves.custom_aabb = box
	_contact.custom_aabb = box

func _select(heavy: bool) -> void:
	_selection += 1
	_incoming.clear()
	var count := 0
	var limit := (_reach+STEP)*(_reach+STEP)
	var inverse := _parked.affine_inverse()
	for cell in _near:
		if not _cells.has(cell):
			continue
		for plant: Beds.Plant in _cells[cell]:
			var at := plant.frame.origin
			if plant.rank>_density or at.distance_squared_to(_last)>limit:
				continue
			var r := plant.frame.basis.y.length()*Beds.RADIUS
			if not lanes.clear(Vector2(at.x,at.z),r):
				continue
			if _away:
				var local := inverse*at
				if Beds.Patches.boarding(Vector2(local.x,local.z),r,heavy):
					continue
			plant.selection = _selection
			if not plant.planted:
				_incoming.append(plant)
			count += 1
			if count==CAP:
				break
		if count==CAP:
			break
	# Keep a dense prefix without re-uploading the entire disc when the
	# eye crosses a cell edge. Relocate only survivors of a shortened tail.
	for i in range(count,_count):
		var tail := _slots[i]
		tail.planted = false
		if tail.selection==_selection:
			_incoming.append(tail)
		_slots[i] = null
	for i in count:
		var old := _slots[i]
		if old and old.selection==_selection:
			continue
		if old:
			old.planted = false
		var plant := _incoming[_writes]
		_writes += 1
		_slots[i] = plant
		plant.planted = true
		_leaves.multimesh.set_instance_transform(i,plant.frame)
		_leaves.multimesh.set_instance_custom_data(i,plant.ink)
		_contact.multimesh.set_instance_transform(i,plant.frame)
		_contact.multimesh.set_instance_custom_data(i,plant.ink)
	_incoming.clear()
	if count!=_count:
		_count = count
		_leaves.multimesh.visible_instance_count = count
		_contact.multimesh.visible_instance_count = count
		_leaves.visible = count>0
		_contact.visible = count>0
