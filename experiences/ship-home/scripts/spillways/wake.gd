# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One FrontierField owns these two local water surfaces. All placements
## stay in field metres. Only the visiting eye is supplied in world space.
const Rim := preload("rim.gd")
const RANGES := {"Near":32.,"Normal":46.,"Far":60.}
const WATERLINE := -.85
const ART := "res://assets/frontier/spillways/"
const HULLS := {"reed":"wheel","fen":"wheel","prism":"jet","ember":"jet"}
const SIZES := [9.7,7.5,7.5]
var rim := Rim.new()
var _sea := Vector3.ZERO
var _falls: ShaderMaterial
var _weather
var _rolling := ShaderMaterial.new()
var _lapping := ShaderMaterial.new()
var _rollers: MultiMeshInstance3D
var _wash: MeshInstance3D
var _display: Node
var _reach := 46.
var _poses := PackedVector4Array()
var _seen := PackedVector4Array()
var _heave := Vector3.ZERO
var _dirty := false
var _bound := 0
var _flow := Vector4.INF
var _flow_at_hull := Vector4.INF

func mount(field) -> void:
	if _rollers or field.entry.get("kind")!="island" or not field.water or not field.climate:
		return
	var water := field.child.get_node_or_null("Water") as MeshInstance3D
	var sheets := field.child.get_node_or_null("Waterfalls") as MeshInstance3D
	if not water or not sheets or not sheets.mesh or not water.mesh is ArrayMesh:
		return
	_falls = sheets.get_active_material(0) as ShaderMaterial
	if not _falls or not rim.trace(field.entry.land,water.mesh):
		return
	name = "FrontierSpillways"
	_weather = field.climate.weather
	_sea = field.child.position+water.position+Vector3.UP*Rim.Coast.SEA_Y
	_rolling.shader = preload("res://shaders/spillways/roller.gdshader")
	_lapping.shader = preload("res://shaders/spillways/collar.gdshader")
	# The veil of the existing falls is transparent. The short new lip
	# lies on its first face. The water collars sit beneath the shore life.
	_rolling.render_priority = 1
	_lapping.render_priority = -31
	_rolling.set_shader_parameter(&"plunge",rim.plunge)
	_rolling.set_shader_parameter(&"spoke_length",TAU*Rim.Coast.SEA_RADIUS*float(field.entry.land.radius)/Rim.N)
	for ink in [_rolling,_lapping]:
		for param: StringName in [&"ripples",&"channel",&"shallows"]:
			ink.set_shader_parameter(param,field.water.get_shader_parameter(param))
		field.shade_materials.append(ink)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = load(ART+"roller.res")
	batch.instance_count = Rim.SLOTS
	batch.visible_instance_count = 0
	_rollers = MultiMeshInstance3D.new()
	_rollers.name = "Rollers"
	_rollers.multimesh = batch
	_rollers.material_override = _rolling
	_wash = MeshInstance3D.new()
	_wash.name = "Waterline"
	var hull: String = HULLS.get(field.climate.id,"packet")
	_wash.mesh = load(ART+hull+".res")
	_wash.material_override = _lapping
	for view: GeometryInstance3D in [_rollers,_wash]:
		view.position = _sea
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		view.layers = field.SKY_LAYER
		view.hide()
		add_child(view)
	_poses.resize(3)
	_seen.resize(3)
	_poses.fill(Vector4.ZERO)
	_seen.fill(Vector4.ZERO)
	_display = get_node_or_null("/root/GameDisplay")
	if _display:
		_display.changed.connect(_settings)
	_settings()

func _settings() -> void:
	var values: Dictionary = _display.values if _display else {}
	_reach = RANGES.get(values.get("Scenery distance"),46.)
	_rolling.set_shader_parameter(&"reach",_reach)
	_lapping.set_shader_parameter(&"reach",_reach*.84)
	rim.change_range()

func set_platform(frame: Transform3D) -> void:
	_place(0,frame)

func set_boat(passenger: bool, frame: Transform3D) -> void:
	_place(2 if passenger else 1,frame)

func clear_boat(passenger: bool) -> void:
	_clear(2 if passenger else 1)

func clear_platform() -> void:
	for i in 3:
		_clear(i)

func _clear(id: int) -> void:
	if not _wash or _poses[id]==Vector4.ZERO:
		return
	_poses[id] = Vector4.ZERO
	_heave[id] = .0
	_dirty = true
	# An explicit release can precede skipping the outdoor tick entirely.
	if _bound & (1<<id):
		_contacts()

func _place(id: int, frame: Transform3D) -> void:
	if not _wash:
		return
	var p := frame.origin-_sea
	var up := p.y+WATERLINE
	var axis := Vector2(frame.basis.x.x,frame.basis.x.z)
	if not frame.is_finite() or absf(up)>.36 or frame.basis.y.y<.92 or axis.length_squared()<.5:
		_clear(id)
		return
	axis = axis.normalized()
	var pose := Vector4(p.x,p.z,axis.x,axis.y)
	if _poses[id]!=pose or _heave[id]!=up:
		if not rim.supports(Vector2(p.x,p.z),SIZES[id]):
			_clear(id)
			return
		_poses[id] = pose
		_heave[id] = up
		_dirty = true

# Independent masks let a ferry leave the berth without leaving a foam
# ghost behind. Its own engine trail belongs to the vessel, not this trim.
func _contacts() -> void:
	var box := AABB()
	var used := 0
	for i in 3:
		var pose := _poses[i]
		if not (_bound & (1<<i)) or pose==Vector4.ZERO:
			_seen[i] = Vector4.ZERO
			continue
		var p := Vector3(pose.x,.0,pose.y)
		var extent := Vector3(SIZES[i],.13,SIZES[i])
		var bounds := AABB(p-extent,extent*2.)
		box = bounds if not used else box.merge(bounds)
		_seen[i] = pose
		used |= 1<<i
	_bound = used
	_dirty = false
	_wash.visible = used!=0
	if used:
		_wash.custom_aabb = box
		_lapping.set_shader_parameter(&"poses",_seen)
		_lapping.set_shader_parameter(&"heave",_heave)

func _near_hulls(eye: Vector3) -> void:
	var mask := 0
	if eye.y>.025 and eye.y<_reach:
		for i in 3:
			var pose := _poses[i]
			if pose==Vector4.ZERO:
				continue
			var at := Vector3(pose.x,.0,pose.y)
			var range_m: float = _reach*.84+SIZES[i]
			if eye.distance_squared_to(at)<range_m*range_m:
				mask |= 1<<i
	if _bound!=mask or (mask and _dirty):
		_bound = mask
		_contacts()

func tick(dt: float, eye_global: Vector3) -> void:
	if not _rollers or not is_visible_in_tree() or dt<.0 or not is_finite(dt) \
			or not eye_global.is_finite() or get_tree().paused:
		return
	var eye := to_local(eye_global)-_sea
	rim.update(_rollers,_rolling,eye,_reach)
	_near_hulls(eye)
	if not _rollers.visible and not _bound:
		return
	# Read the shared sheet's clock *after* coast.animate. This also handles
	# time spent indoors and zero-step camera cuts without another timer.
	var stamp = _falls.get_shader_parameter(&"flow_time")
	var t := float(stamp) if stamp!=null else .0
	var flow := Vector4(_weather.wind.x,_weather.wind.y,_weather.rain,t)
	if _rollers.visible and _flow!=flow:
		_rolling.set_shader_parameter(&"flow",flow)
		_flow = flow
	if _bound and _flow_at_hull!=flow:
		_lapping.set_shader_parameter(&"flow",flow)
		_flow_at_hull = flow
