# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One instance per local pilot and mounted shore. All positions, including
## query inputs and returned contacts, are in the parent's local space.
const Plan = preload("layout.gd")
const Bay = preload("bay.gd")
const Court = preload("court.gd")
const Ring = preload("ring.gd")
const Gallery = preload("gallery.gd")
const Targets = preload("targets.gd")
const Contact = preload("contact.gd")
const Response = preload("response.gd")
const Sparring = preload("sparring.gd")
const Service = preload("service_targets.gd")
const Fixtures = preload("service_art.gd")
const BOOT_LENGTH := Plan.LENGTH

var _root: Node3D
var _winch: MeshInstance3D
var _contact := Contact.new()
var _response := Response.new()
var _sparring := Sparring.new()
var _reduced := false
var _pivot_hit := {}
var service := Service.new()
var fixtures := Fixtures.new()


func mount(parent: Node3D, art, layer: int) -> Dictionary:
	if not is_instance_valid(parent) or not is_instance_valid(art) or layer <= 0 or layer > 0xffffffff:
		return {}
	if is_instance_valid(_root):
		return {}
	_root = Node3D.new()
	_root.name = "PracticeGrounds"
	var hulls: Array[AABB] = []
	var bodies: Array[StaticBody3D] = []
	_contact = Contact.new()
	_response = Response.new()
	fixtures = Fixtures.new()
	_sparring = Sparring.new()
	_reduced = false
	_pivot_hit.clear()
	for id: String in Plan.BOUNDS:
		var bay := Bay.new(id,layer)
		match id:
			"court":
				_winch = Court.new().build(bay)
			"ring":
				_sparring.arm = Ring.new().build(bay)
				_response.add(bay,"dummy",Targets.build(bay,"dummy"))
			"range":
				Gallery.new().build(bay)
				_response.add(bay,"pivot",Targets.pivot(bay))
				for suffix: String in Plan.LANES:
					var plate := "plate_"+suffix
					_response.add(bay,plate,Targets.build(bay,plate))
		fixtures.build(bay)
		var installed := bay.install(_root)
		hulls.append_array(installed.hulls)
		bodies.append(bay.body)
		_contact.screens.append_array(bay.screens)
	service.reset()
	fixtures.ready()
	parent.add_child(_root)
	return {"root":_root,"points":Plan.POINTS.duplicate(),"bounds":Plan.BOUNDS.duplicate(),
			"hulls":hulls,"bodies":bodies}


func tick(dt: float, observer: Vector3, reduced: bool) -> Dictionary:
	if not is_instance_valid(_root) or not observer.is_finite() or dt <= 0. or not is_finite(dt):
		return {}
	_reduced = reduced
	_pivot_hit.clear()
	if not reduced and observer.distance_squared_to(Plan.POINTS.anchor) < 29.*29.:
		_winch.rotation.x = fposmod(_winch.rotation.x+dt*.67,TAU)
	_response.tick(dt,reduced)
	fixtures.tick(dt,reduced)
	return _sparring.tick(dt,observer)


func spar(enabled: bool) -> void:
	if is_instance_valid(_root):
		_sparring.enable(enabled)


func reply(result: Dictionary) -> bool:
	return is_instance_valid(_root) and _sparring.reply(result)


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return Service.ray(a,b,_contact.ray(a,b)) if is_instance_valid(_root) else {}


func trace(event: Dictionary, frame: Transform3D, feet := Vector3.INF) -> Dictionary:
	if not is_instance_valid(_root):
		return {}
	var hit := _contact.trace(event,frame)
	if feet.is_finite():
		hit = service.trace(event,frame,feet,hit)
	if hit.get("id") == "pivot":
		# One matching Action.contact can turn the pad before the next tick.
		hit.sku = event.sku
		_pivot_hit = hit.duplicate()
	return hit


func start_work(action) -> bool:
	if not is_instance_valid(_root) or not service.bind(action):
		return false
	fixtures.sync(service)
	return true


func end_work(gear, ticket: int) -> void:
	# A late exit must not clear another captain's local rehearsal.
	if service.belongs(gear,ticket):
		service.reset()
		fixtures.sync(null)


func work(action, event: Dictionary, hit: Dictionary) -> Dictionary:
	if not is_instance_valid(_root) or not service.accepts(action):
		return {"ok":false,"reason":"denied"}
	var result := service.contact(event,hit)
	if result.ok:
		fixtures.sync(service)
	return result


func shot(result: Dictionary, hit: Dictionary) -> bool:
	var pivot: bool = hit.get("id") == "pivot"
	if pivot and (hit != _pivot_hit or result.get("sku") != hit.sku):
		return false
	if not is_instance_valid(_root) or not _response.shot(result,hit,_reduced):
		return false
	if pivot:
		_pivot_hit.clear()
	return true


func at_line(feet: Vector3) -> bool:
	return Contact.at_line(feet)


func release_frame(event: Dictionary, frame: Transform3D) -> Transform3D:
	return Contact.release_frame(event,frame)


func boot_frame(distance: float, z := 13.) -> Transform3D:
	return Plan.boot_frame(distance,z)


func boot_distance(feet: Vector3) -> float:
	return Plan.boot_distance(feet)


func support(feet: Vector3, up: Vector3) -> String:
	return Plan.support(feet,up)


func respawn(feet: Vector3) -> Vector3:
	return Plan.respawn(feet)


# Cast against the actual metal hub from the runway. The caller checks
# terrain visibility and line tension before reporting a grapple.
func anchor_hit(a: Vector3, b: Vector3) -> Dictionary:
	var hub: Vector3 = Plan.POINTS.anchor
	if not is_instance_valid(_root) or not a.is_finite() or not b.is_finite():
		return {}
	if a.x >= hub.x or b.x < hub.x:
		return {}
	var p := a.lerp(b,(hub.x-a.x)/(b.x-a.x))
	if p.distance_squared_to(hub) > .355*.355:
		return {}
	return {"position":p,"normal":Vector3.LEFT,"distance":a.distance_to(p)}
