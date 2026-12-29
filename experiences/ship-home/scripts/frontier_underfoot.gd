# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Island-only foreground dressing. FieldLanding owns both the lifetime
## and the clock. Never parent a patch to the borrowed orbital landmark.
const Patches := preload("underfoot/patches.gd")
const Verges := preload("underfoot/verges.gd")
const LIBRARY := "res://assets/underfoot/"
const INLAY := {
	"orchard": Vector3.ZERO, "autumn": Vector3.ZERO, "reed": Vector3.ZERO,
	"steppe": Vector3.ZERO, "fen": Vector3(.035,.19,.14),
	"ember": Vector3(.78,.095,.009), "prism": Vector3(.062,.18,.26)
}
# Cleavage, pores and banding. Reuse the same fine relief at different
# strengths from waxy leaves to volcanic glass and split salt crystals.
const PATINA := {
	"orchard": Vector3(.0,.28,.49), "autumn": Vector3(.09,.66,.57),
	"reed": Vector3(.0,.36,.8), "fen": Vector3(.08,.61,.65),
	"steppe": Vector3(.26,.32,.91), "prism": Vector3(.62,.13,.95),
	"ember": Vector3(.78,1.09,.63)
}
const RANGE := {"Near": 8., "Normal": 10.7, "Far": 12.5}
const DENSITY := {"Sparse": .4, "Normal": .75, "Dense": 1.}
const FINES := {"Reduced": .56, "Normal": .85, "Full": 1.}
# Update before the eye can enter the unpopulated band. Even at Far a
# disc of radius 12.5 + 1.5 metres touches at most 8 cells across.
const STEP := 1.5
const MAX_COUNT := 8*8*Patches.LIMIT

var patches := Patches.new()
var verges: Verges
var _display: Node
var _paint := ShaderMaterial.new()
var _shade := ShaderMaterial.new()
var _shapes: MultiMesh
var _prints: MultiMesh
var _cells: Dictionary[Vector2i,Array] = {}
# A camera cut may touch 50 cells. Place close objects first and discard
# obsolete requests on the next cut. These cells are purely decorative.
const REFILL_LIMIT := 5
const REFILL_USEC := 980
var _pending: Array[Vector2i] = []
var _last := Vector3.INF
var _away := false
var _parked := Transform3D.IDENTITY
var _reach := .0
var _density := .0
var _fines := .0
var _rain := -1.
var _shadow := Vector4.ZERO
var _axis := Vector2.RIGHT

func build(field) -> void:
	if _shapes or not field.climate or not patches.build(field):
		return
	name = "FrontierUnderfoot"
	var model := load(LIBRARY+patches.biome+".res") as ArrayMesh
	var earth := field.terrain.get_active_material(0) as ShaderMaterial
	if not model or not earth:
		return
	_paint.shader = preload("res://shaders/underfoot/specimen.gdshader")
	_paint.set_shader_parameter(&"variants",model.get_meta(&"variants"))
	_paint.set_shader_parameter(&"relief",preload("res://assets/underfoot/relief.res"))
	_paint.set_shader_parameter(&"patina",PATINA[patches.biome])
	_paint.set_shader_parameter(&"grain",earth.get_shader_parameter(&"ripples"))
	_paint.set_shader_parameter(&"occlusion",earth.get_shader_parameter(&"occlusion"))
	_paint.set_shader_parameter(&"shade_scale",earth.get_shader_parameter(&"shade_scale"))
	_paint.set_shader_parameter(&"island_origin",field.terrain.global_position)
	_paint.set_shader_parameter(&"inlay",INLAY[patches.biome])
	field.shade_materials.append(_paint)
	var size: float = model.get_meta(&"side")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*size
	_shade.shader = preload("res://shaders/underfoot/contact.gdshader")
	_shade.set_shader_parameter(&"imprint",model.get_meta(&"contact"))
	_shade.set_shader_parameter(&"side",size)
	_shapes = _batch("Specimens",model,_paint,field.SKY_LAYER)
	_prints = _batch("Contacts",plane,_shade,field.SKY_LAYER)
	# Separate field layer so hiding the specimen / contact pair for a
	# comparison leaves its surroundings intact. Share one refill queue.
	verges = Verges.new()
	field.add_child(verges)
	verges.build(field,patches,earth)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()

func _batch(label: String, model: Mesh, material: Material, layer: int) -> MultiMesh:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = model
	row.use_custom_data = true
	row.instance_count = MAX_COUNT
	row.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.layers = layer
	node.multimesh = row
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return row

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = RANGE.get(values.get("Scenery distance"),10.7)
	_density = DENSITY.get(values.get("Ground cover"),.75)
	_fines = FINES.get(values.get("Particles"),.85)
	_paint.set_shader_parameter(&"reach",_reach)
	_shade.set_shader_parameter(&"reach",_reach)
	verges.settings(_reach,_density,STEP)
	_last = Vector3.INF

func tick(dt: float, camera: Camera3D) -> void:
	if not _shapes or not camera or dt < .0 or not is_visible_in_tree() or get_tree().paused:
		return
	var field = get_parent()
	var wet: float = field.climate.weather.rain
	if wet != _rain:
		_rain = wet
		_paint.set_shader_parameter(&"wet",wet)
	# The landing lamp and central shadow are inside the exclusion,
	# but their soft outer shade can extend onto a neighbouring bed.
	var shadow := Vector4.ZERO
	var axis := Vector2.RIGHT
	if field.away and field.soil:
		shadow = field.soil.get_shader_parameter(&"parked")
		axis = field.soil.get_shader_parameter(&"starboard")
	if shadow != _shadow or axis != _axis:
		_shadow = shadow
		_axis = axis
		_paint.set_shader_parameter(&"parked",shadow)
		_paint.set_shader_parameter(&"starboard",axis)
		verges.shadow(shadow,axis)
	var eye := to_local(camera.global_position)
	var posed := Transform3D.IDENTITY
	if field.away:
		posed = field.hull.transform
		posed.origin.y = .0 # vertical deployment does not change the reserved footprint
	if not eye.is_finite():
		return
	var changed: bool = _away != field.away or posed != _parked or _last.distance_squared_to(eye) >= STEP*STEP
	var revised := verges.refresh(field,dt,posed)
	if not changed and not revised and _pending.is_empty():
		return
	var deadline := Time.get_ticks_usec()+REFILL_USEC
	if changed:
		var cut := _pending.size()>REFILL_LIMIT or _last.distance_squared_to(eye)>Patches.CELL*Patches.CELL
		_last = eye
		_away = field.away
		_parked = posed
		# On the cut from the lift, develop the ground just beyond the
		# pilot first. This only orders missing cells, never the live set.
		var focus := eye
		if _away and cut:
			focus = eye-global_basis.inverse()*camera.global_basis.z*4.8
			if camera==field.get(&"lens") and eye.y>field.spawn.y+_reach:
				focus = field.spawn+posed.basis.x*2.8
		_recentre(eye,focus)
	if changed or revised:
		verges.select(_last,_cells,_shapes.custom_aabb,revised)
	_fill(changed,field.hull.industrial,deadline)
	verges.publish()

func _recentre(eye: Vector3, focus: Vector3) -> void:
	var radius := _reach+STEP
	var ahead := Vector2(eye.x,eye.z)
	var priority := Vector2(focus.x,focus.z)
	var low := Vector2i(((ahead-Vector2.ONE*radius)/Patches.CELL).floor())
	var high := Vector2i(((ahead+Vector2.ONE*radius)/Patches.CELL).floor())
	var next: Dictionary[Vector2i,Array] = {}
	_pending.clear()
	if patches.bounds.grow(radius).has_point(eye):
		# The concentric rings are drained from the end of the list.
		var rings := [[],[],[],[],[],[]]
		var nearest := Vector2i.ZERO
		var distance := INF
		for x in range(low.x,high.x+1):
			for z in range(low.y,high.y+1):
				var cell := Vector2i(x,z)
				var corner := Vector2(cell)*Patches.CELL
				var near := ahead.clamp(corner,corner+Vector2.ONE*Patches.CELL)
				if near.distance_squared_to(ahead) > radius*radius:
					continue
				if _cells.has(cell):
					next[cell] = _cells[cell]
				else:
					var centre := corner + Vector2.ONE*(.5*Patches.CELL)
					var d := centre.distance_to(priority)
					var ring := mini(5,floori(d/Patches.CELL))
					rings[ring].append(cell)
					if d<distance:
						distance = d
						nearest = cell
		for i in range(rings.size()-1,-1,-1):
			_pending.append_array(rings[i])
		if priority!=ahead and not _pending.is_empty():
			_pending.erase(nearest)
			_pending.append(nearest)
	_cells = next
	var extent := Vector3.ONE*(radius+1.)
	var box := AABB(eye-extent,2.*extent)
	_shapes.custom_aabb = box
	_prints.custom_aabb = box

func _fill(changed: bool, heavy: bool, deadline: int) -> void:
	var parked := _parked.affine_inverse()
	var count := _shapes.visible_instance_count
	if changed:
		count = 0
		for cell: Vector2i in _cells:
			count = _append(_cells[cell],parked,heavy,count)
	# A single patch is indivisible. Never pause between its roots and
	# contact prints, or between state changes of the per-cell RNG.
	for i in mini(_pending.size(),REFILL_LIMIT):
		var cell: Vector2i = _pending.pop_back()
		var items := patches.generate(cell)
		_cells[cell] = items
		count = _append(items,parked,heavy,count)
		verges.populate(cell,items)
		if Time.get_ticks_usec() >= deadline:
			break
	_shapes.visible_instance_count = count
	_prints.visible_instance_count = count

func _append(items: Array, parked: Transform3D, heavy: bool, count: int) -> int:
	var radius := _reach+STEP
	for plant: Patches.Specimen in items:
		var p := plant.frame.origin
		if p.distance_squared_to(_last) > radius*radius:
			continue
		var size := plant.frame.basis.y.length()
		if plant.rank > _density*(_fines if size < .76 else 1.):
			continue
		if _away:
			var at := parked*p
			if Patches.boarding(Vector2(at.x,at.z),size*Patches.RADIUS,heavy):
				continue
		_shapes.set_instance_transform(count,plant.frame)
		_shapes.set_instance_custom_data(count,plant.pigment)
		_prints.set_instance_transform(count,plant.frame)
		_prints.set_instance_custom_data(count,plant.pigment)
		count += 1
	return count
