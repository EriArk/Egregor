# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Passenger side of the flight office. Pad-local metres, identity under
## the landing. The host owns the traveller, camera, desk and ticket.
const Ports = preload("res://scripts/anchorages/port.gd")
const Dial = preload("res://shaders/platform_station/departures.gdshader")
const ROOT := "res://assets/frontier/platform_station/"
const LETTERS := "ABCDEF"
const STOWED := 8.
const PERIOD := 60.
var guest := Transform3D.IDENTITY
var portrait := Transform3D.IDENTITY
var _roof: MeshInstance3D
var _dial: MeshInstance3D
var _paint: ShaderMaterial
var _family := ""
var _angle := .0


func _part(label: String, key: String, paint: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = load(ROOT+_family+key+".res") as ArrayMesh
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 108.
	part.visibility_range_end_margin = 6.
	add_child(part)
	return part


func _install(family: String) -> void:
	if family==_family:
		return
	if is_instance_valid(_roof):
		_roof.free()
		_dial.free()
		_paint = null
	_family = family
	if family.is_empty():
		return
	_roof = _part("Canopy","",Ports.coating(_family,false,true))
	_paint = ShaderMaterial.new()
	_paint.shader = Dial
	_paint.set_shader_parameter("accent",Ports.PIGMENT[_family][1])
	_dial = _part("Departures","_drive",_paint)
	# Allow for the outermost plate and the full revolution of the shuttle.
	_dial.extra_cull_margin = .94


func build(shore, destinations: Array[int]) -> void:
	var entry: Dictionary = shore.entry
	var label := String(entry.get("key","")).get_file()
	var source := LETTERS.find(label) if label.length()==1 else -1
	var stops := PackedInt32Array()
	if entry.get("kind")=="station" and source>=0:
		for slot in destinations:
			if slot>=0 and slot<LETTERS.length() and slot!=source and not stops.has(slot):
				stops.append(slot)
	if stops.is_empty():
		_install("")
		return
	_install(Ports.distant_style(entry))
	# The left side of the optical line has a clear strip between the return
	# lane and the forward lamp post. Point +Z towards the arriving pilot.
	var desk: Vector3 = shore.desk
	var at := Vector3(desk.x-1.204,.006,desk.z-1.851)
	guest = Transform3D(Basis(Vector3.UP,-1.276),at)
	var eye := at+Vector3(-1.519,1.094,.656)
	portrait = Transform3D(Basis.IDENTITY,eye).looking_at(at+Vector3(0,.917,.504))
	# Each real slot has a different pair of engraved flaps. Slide these
	# alone into the rail, in the host's order. Spare brass stays stowed.
	var tracks := PackedFloat32Array([STOWED,STOWED,STOWED,STOWED,STOWED,STOWED])
	var stride := minf(.428,1.504/stops.size())
	var span := stride*(stops.size()-1)*.5
	for i in stops.size():
		tracks[stops[i]] = i*stride-span
	_paint.set_shader_parameter("abc",Vector3(tracks[0],tracks[1],tracks[2]))
	_paint.set_shader_parameter("def",Vector3(tracks[3],tracks[4],tracks[5]))
	_paint.set_shader_parameter("width",stride/.428)
	_paint.set_shader_parameter("span",span)
	_paint.set_shader_parameter("angle",_angle)
	# Also cover hosts that layer the field before attaching the stop.
	_roof.layers = shore.SKY_LAYER
	_dial.layers = shore.SKY_LAYER


func tick(dt: float, camera: Camera3D) -> void:
	if not _paint or dt<=0. or not is_finite(dt):
		return
	_angle = fposmod(_angle+dt*TAU/PERIOD,TAU)
	if camera and camera.global_position.distance_squared_to(global_position)>144.*144.:
		return
	_paint.set_shader_parameter("angle",_angle)
