# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Low strand plants on the landward side of the existing Littoral.
## The host owns the clock, interactions and any durable specimen record.
const Bank := preload("bank.gd")
const Corridors := preload("../irises/corridors.gd")
const Coat := preload("res://shaders/wrack/frond.gdshader")
const ART := "res://assets/frontier/wrack/"
const DISTANCE := {"Near":18.,"Normal":26.,"Far":34.}
const COVER := {"Sparse":.41,"Normal":.78,"Dense":1.}
const STEP := 2.4
const FRINGE := 3.9
const CAP := 12
const DEVELOP := 2
const SLICE_USEC := 620

var bank := Bank.new()
var _lanes := Corridors.new()
var _ink := ShaderMaterial.new()
var _mature: MultiMeshInstance3D
var _fragments: MultiMeshInstance3D
var _display: Node
var _reach := 26.
var _density := .78
var _eye := Vector3.INF
var _lens := Vector3.INF
var _age := .0
var _away := false
var _parked := Transform3D.IDENTITY
var _inverse := Transform3D.IDENTITY
var _heavy := false
var _near: Array[Bank.Mark] = []
var _waiting: Array[Bank.Mark] = []
var _cache: Dictionary[String,Bank.Garden] = {}
var _shown: Dictionary[String,int] = {}
var _worked := 0


func mount(field) -> void:
	if _mature or field.entry.get("kind")!="island" or not field.climate or not bank.prepare(field):
		return
	var plant := load(ART+bank.biome+".res") as ArrayMesh
	var litter := load(ART+bank.biome+"_fall.res") as ArrayMesh
	if not plant or not litter:
		return
	name = "StrandGardens"
	_lanes.bind(field)
	_ink.shader = Coat
	_ink.set_shader_parameter(&"nocturnal",bank.biome in ["fen","prism","ember"])
	field.shade_materials.append(_ink)
	_mature = _batch("Seedheads",plant,CAP,field.SKY_LAYER)
	_fragments = _batch("Driftwood",litter,2*CAP,field.SKY_LAYER)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()


func _batch(label: String, model: Mesh, capacity: int, layer: int) -> MultiMeshInstance3D:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	# Compatibility multiplies COLOR (including the part tag in alpha)
	# by the instance tint. Keep a neutral tint beside the custom data.
	instances.use_colors = true
	instances.mesh = model
	instances.instance_count = capacity
	for i in capacity:
		instances.set_instance_color(i,Color.WHITE)
	instances.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.layers = layer
	node.multimesh = instances
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.extra_cull_margin = .49
	node.material_override = _ink
	node.hide()
	add_child(node)
	return node


func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = DISTANCE.get(values.get("Scenery distance"),26.)
	_density = COVER.get(values.get("Ground cover"),.78)
	_ink.set_shader_parameter(&"reach",_reach)
	_eye = Vector3.INF


# Keep only the moving disc around the travel or inspection camera.
# A cut removes old work. An empty horizon has no geometry or refill.
func _schedule(eye: Vector3) -> void:
	_near.clear()
	_waiting.clear()
	var radius := _reach+STEP+FRINGE
	var high := absf(eye.y-bank.offset.y-Bank.SEA)
	if high<radius and eye.y>bank.offset.y+Bank.SEA-1.:
		var p := Vector2(eye.x-bank.offset.x,eye.z-bank.offset.z)
		var half := sqrt(radius*radius-high*high)
		var lo := Vector2i(((p-Vector2.ONE*half)/Bank.CELL).floor())
		var hi := Vector2i(((p+Vector2.ONE*half)/Bank.CELL).floor())
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var cell := Vector2i(x,z)
				if bank.cells.has(cell):
					for mark: Bank.Mark in bank.cells[cell]:
						if mark.edge.distance_squared_to(p)<half*half:
							_near.append(mark)
		_near.sort_custom(func(a,b): return p.distance_squared_to(a.edge)<p.distance_squared_to(b.edge))
	var kept: Dictionary[String,Bank.Garden] = {}
	for mark in _near:
		if _cache.has(mark.id):
			kept[mark.id] = _cache[mark.id]
		else:
			_waiting.append(mark)
	_waiting.reverse()
	_cache = kept
	_eye = eye


func _free(p: Vector3, r: float) -> bool:
	if not _lanes.clear(Vector2(p.x,p.z),r):
		return false
	if not _away:
		return true
	var local := _inverse*p
	return not Bank.Patches.boarding(Vector2(local.x,local.z),r,_heavy)


func _put(batch: MultiMesh, index: int, sprig: Bank.Sprig, taken := false) -> void:
	var colour := sprig.ink
	colour.a = .0 if taken else 1.
	batch.set_instance_transform(index,sprig.pose)
	batch.set_instance_custom_data(index,colour)


func _select() -> void:
	var plants := _mature.multimesh
	var pieces := _fragments.multimesh
	var count := 0
	var scraps := 0
	var limit := (_reach+STEP)*(_reach+STEP)
	_shown.clear()
	for mark in _near:
		if not _cache.has(mark.id):
			continue
		var bed := _cache[mark.id]
		if bed.root and count<CAP and bed.root.pose.origin.distance_squared_to(_eye)<limit \
				and _free(bed.root.pose.origin,Bank.PAD) and _free(bed.pod.stand,.52):
			_shown[mark.id] = count
			_put(plants,count,bed.root,bank.keys[mark.id])
			count += 1
		for piece in bed.litter:
			if scraps>=2*CAP or piece.rank>_density:
				continue
			if piece.pose.origin.distance_squared_to(_eye)<limit and _free(piece.pose.origin,.46):
				_put(pieces,scraps,piece)
				scraps += 1
	plants.visible_instance_count = count
	pieces.visible_instance_count = scraps
	_mature.visible = count>0
	_fragments.visible = scraps>0


func tick(dt: float, eye_global: Vector3, day: float, tide: float, feet: Vector3) -> void:
	if not _mature or not is_visible_in_tree() or get_tree().paused or dt<.0 or not is_finite(dt) \
			or not eye_global.is_finite() or not is_finite(day) or not is_finite(tide):
		return
	_worked = 0
	_age = fposmod(_age+dt,TAU*20.)
	var field = get_parent()
	var eye := eye_global-global_position
	_lens = eye
	var redraw := _eye.distance_squared_to(eye)>=STEP*STEP
	if redraw:
		_schedule(eye)
	if _near.is_empty():
		if redraw:
			_select()
		return
	if _lanes.refresh(field):
		redraw = true
	var frame := Transform3D.IDENTITY
	if field.away:
		frame = field.hull.transform
		frame.origin.y = .0
	if frame!=_parked or _away!=field.away or (_away and _heavy!=field.hull.industrial):
		_away = field.away
		_parked = frame
		_inverse = frame.affine_inverse()
		_heavy = _away and field.hull.industrial
		redraw = true
	if not _waiting.is_empty():
		var until := Time.get_ticks_usec()+SLICE_USEC
		for i in mini(DEVELOP,_waiting.size()):
			if i and Time.get_ticks_usec()>=until:
				break
			var mark: Bank.Mark = _waiting.pop_back()
			_cache[mark.id] = bank.develop(mark)
			_worked += 1
		redraw = true
	if redraw:
		_select()
	if not _mature.visible and not _fragments.visible:
		return
	var weather = field.climate.weather
	var foot := feet-eye if feet.is_finite() else Vector3.UP*100.
	_ink.set_shader_parameter(&"flow",Vector4(weather.wind.x,weather.wind.y,weather.rain,_age))
	_ink.set_shader_parameter(&"cycle",Vector2(clampf(day,.0,1.),clampf(tide,.0,1.)))
	_ink.set_shader_parameter(&"pilot",foot)


func _available(id: String) -> bool:
	if bank.keys[id]:
		return false
	var d := _cache[id].root.pose.origin.distance_squared_to(_lens)
	return d>.21*.21 and d<_reach*_reach


## Only mature pods admitted to the local batch are interaction candidates.
## Return copies. No overlay, pickup, claim or inventory mutation lives here.
func anchors() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _mature or not _mature.is_visible_in_tree():
		return result
	for id in _shown:
		if _available(id):
			result.append(_cache[id].pod.duplicate())
	return result


func nearest(feet: Vector3, radius := 1.55) -> Dictionary:
	if not feet.is_finite() or not is_finite(radius) or radius<=.0 or not _mature \
			or not _mature.is_visible_in_tree():
		return {}
	var closest := radius*radius
	var found := ""
	for id in _shown:
		if not _available(id):
			continue
		var pod := _cache[id].pod
		var d := feet.distance_squared_to(pod.ground)
		if d<=closest and absf(feet.y-pod.ground.y)<.56:
			closest = d
			found = id
	if found.is_empty():
		return {}
	var at := Vector2(feet.x-bank.offset.x,feet.z-bank.offset.z)
	var floor_y := bank.face(at).w+bank.offset.y+Bank.Coast.GAP
	if not is_finite(floor_y) or absf(floor_y-feet.y)>.19:
		return {}
	return _cache[found].pod.duplicate()


## Host may hydrate a key before its cell is developed. Hide only that
## whorl, leaving the calyx and the adjacent plants in the same slots.
func set_taken(key: String, taken := true) -> bool:
	if not bank.keys.has(key):
		return false
	if bank.keys[key]!=taken:
		bank.keys[key] = taken
		if _shown.has(key):
			var dye := _cache[key].root.ink
			dye.a = .0 if taken else 1.
			_mature.multimesh.set_instance_custom_data(_shown[key],dye)
	return true
