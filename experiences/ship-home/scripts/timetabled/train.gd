# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One pilot sighting, in Atlas model metres. The expedition owns visibility
## and time. Put this after the signal nodes so their indices remain stable.
const Route := preload("route.gd")
const ART := "res://assets/frontier/timetabled/"
const FINE := 32.
const COARSE := 19.
const HULL_LENGTH := 13.3
const WAKE_BOUND := AABB(Vector3(-14.,-7.,-10.), Vector3(28.,14.,38.))
var route: Route
var tender: Vector3
var _side := 1.
var _coat := ShaderMaterial.new()
var _light := ShaderMaterial.new()
var _near: MeshInstance3D
var _far: MeshInstance3D
var _beams: MeshInstance3D


func _init() -> void:
	hide()


func _piece(key: String, ink: ShaderMaterial) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.name = key.to_pascal_case()
	g.mesh = load(ART + key + ".res")
	g.material_override = ink
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The rotating vanes, offset tender and wakes move in the vertex shader.
	g.custom_aabb = WAKE_BOUND
	add_child(g)
	return g


func build(trip, slots: Array[int]) -> bool:
	hide()
	route = null
	if not trip or not trip.plan or not is_instance_valid(trip.model) \
			or get_parent() != trip.model or trip.region != trip.plan.id:
		return false
	var service := Route.new()
	if not service.plan(trip.plan.echoes, trip.bounds, slots):
		return false
	route = service
	if not _near:
		_coat.shader = preload("res://shaders/timetabled/coach.gdshader")
		_light.shader = preload("res://shaders/timetabled/beams.gdshader")
		_near = _piece("saloon", _coat)
		_far = _piece("profile", _coat)
		_beams = _piece("beams", _light)
	# Keep a single livery over the full run. A change of destination
	# must not repaint a moving coach or swap the escort to its other side.
	var first: Dictionary = trip.plan.echoes[route.stops[0]]
	var dye := Color("168481").lerp(first.tint, .23)
	_coat.set_shader_parameter(&"enamel", Vector3(dye.r,dye.g,dye.b))
	_side = -1. if Route.Seed.sample(first.key + "/observation/wing") < .5 else 1.
	return true


func _escort(beat: float, power: float) -> Vector3:
	# Draw up abeam on the through run. Fall back beside the wake over
	# the coast. Nothing protrudes into the other engine's swept volume.
	return Vector3(_side * (7.89 + 1.11*power + .43*cos(beat)),
			1.49 + 1.21*power + .39*sin(2.*beat), 6.16 - 5.9*power + .71*sin(beat))


func tick(now: float, camera: Camera3D) -> void:
	if not route or not is_finite(now) or not is_instance_valid(camera) \
			or not is_inside_tree() or not camera.is_inside_tree():
		hide()
		return
	var frame := route.frame(now)
	var beat := fposmod(now * .937, TAU)
	frame.origin += frame.basis.y * (.086 * sin(beat))
	transform = frame
	tender = _escort(beat, route.drive)
	var eye := to_local(camera.global_position)
	var saloon := Vector3(0.,0.,clampf(eye.z,-5.2,5.4))
	var space := minf(eye.distance_to(saloon),eye.distance_to(tender))
	# A free pilot can fly straight through the service. Yield optically
	# near the cockpit without an obstacle, steering or a simulation write.
	if space <= 8.:
		hide()
		return
	var fade := smoothstep(8., 16., space)
	var size := camera.get_viewport().get_visible_rect().size
	var span := size.y if camera.keep_aspect == Camera3D.KEEP_HEIGHT else size.x
	var pixels := HULL_LENGTH * span * .5 / (eye.length() * tan(deg_to_rad(camera.fov*.5)))
	var detail := smoothstep(COARSE,FINE,pixels)
	_near.visible = detail > 0.
	_far.visible = detail < 1. and pixels > .91
	if _near.visible or _far.visible:
		_coat.set_shader_parameter(&"run", Vector4(beat,route.drive,fade*smoothstep(.91,2.32,pixels),detail))
		_coat.set_shader_parameter(&"tender", tender)
	_light.set_shader_parameter(&"run", Vector4(beat,route.drive,fade,detail))
	_light.set_shader_parameter(&"tender", tender)
	show()
