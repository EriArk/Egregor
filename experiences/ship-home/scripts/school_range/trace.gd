# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One launch frame per path, shared by the two legs of a returning weapon.
## No retargeting at flight time. Flight geometry and lifetime belong to Action.
const Contact = preload("../practice_art/contact.gd")
const Field = preload("expedition.gd")
const Bridge = preload("bridge.gd")
const FX = preload("../echo_fx.gd")
var field := Field.new()
var _flights := {}
var _bodies := {}
var _marks: Array = []
var _hit := -1


func _drop(path: int) -> void:
	_flights.erase(path)
	if _bodies.has(path):
		var body: Node3D = _bodies[path]
		if is_instance_valid(body):
			body.queue_free()
		_bodies.erase(path)


func clear(reset := true) -> void:
	for path: int in _flights.keys():
		_drop(path)
	for mark in _marks:
		if is_instance_valid(mark.node):
			mark.node.queue_free()
	_marks.clear()
	if reset:
		field.clear()
	_hit = -1


func tick(dt: float) -> void:
	for i in range(_marks.size()-1,-1,-1):
		var mark: Dictionary = _marks[i]
		mark.life -= dt
		if not is_instance_valid(mark.node):
			_marks.remove_at(i)
		elif mark.life <= 0.:
			mark.node.queue_free()
			_marks.remove_at(i)
		else:
			mark.node.transparency = 1.-minf(1.,mark.life*3.)


static func _tone(sku: String) -> Color:
	match sku:
		"plasma","experimental": return FX.HOT
		"gravity","prism","rail": return FX.VIOLET
		"ion","beam","pulse","needle": return FX.ICE
		_: return FX.GOLD


static func _wall(h, a: Vector3, b: Vector3) -> Dictionary:
	if not a.is_finite() or not b.is_finite():
		return {"clear":false,"position":a}
	if a.distance_squared_to(b) < .000001:
		return {}
	var hit: Dictionary = h.kit.obstruction(a,b)
	if not hit.is_empty():
		return {"clear":false,"position":hit.position}
	return {}


static func _nearer(h, start: Vector3, end: Vector3, hit: Dictionary) -> Dictionary:
	var stop: Vector3 = hit.get("position",end)
	var wall := _wall(h,start,stop)
	# A practice plate has both a real CylinderShape and a scored disc.
	# Never let its own coplanar face turn a confirmed contact into a miss.
	if not wall.is_empty() and (hit.is_empty() or wall.position.distance_squared_to(stop) > .000025):
		return wall
	return hit


# Only the point along the camera ray is given to the pose. A clear reticle
# is never a licence to shoot through a wall between shoulder and muzzle.
static func sight(h, isle, zone: String, camera: Transform3D) -> Vector3:
	var a := camera.origin
	var b := a-camera.basis.z*112.
	var wall := _wall(h,a,b)
	if not wall.is_empty():
		b = wall.position
	if isle:
		var hit: Dictionary = isle.practice.ray(isle.origin.to_local(a),isle.origin.to_local(b))
		if not hit.is_empty():
			b = isle.origin.to_global(hit.position)
	elif zone == "circuit":
		return Bridge.first(h.island_trail(),a,b).get("position",b)
	elif zone in ["rift","crown"]:
		var seen := Field.first(h.echoes.foes,a,b)
		if not seen.is_empty():
			b = seen.position
	return b


static func _covered(h, source: Vector3, grip: Vector3, camera: Transform3D) -> bool:
	var w = h.walker
	var chest: Vector3 = w.global_position+w.up_direction*(.65 if w.motor.crouched else .94)
	return not _wall(h,chest,grip).is_empty() or not _wall(h,grip,source).is_empty() \
			or not _wall(h,camera.origin,source).is_empty()


func _line(h, e: Dictionary, a: Vector3, b: Vector3, gain: float) -> void:
	if not is_instance_valid(h.echoes.fx) or not a.is_finite() or not b.is_finite():
		return
	var fx = h.echoes.fx
	var color := _tone(e.sku)
	if e.kind == "flight":
		if e.sku == "chakram":
			return # The existing stance carries and returns the real mesh.
		var path: int = e.path
		var bolt: Node3D = _bodies.get(path)
		if not is_instance_valid(bolt):
			var orb: bool = e.sku in ["plasma","experimental"]
			var size := Vector3.ONE*.16 if orb else Vector3(.038,.49,.038)
			bolt = fx.part(fx,"orb" if orb else "gem",Vector3.ZERO,size,color)
			_bodies[path] = bolt
		bolt.global_position = b
		if a.distance_squared_to(b) > .00001:
			bolt.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
	elif gain > .1 and e.pellet < (3 if gain > .45 else 1):
		fx.thread(a,b,color)


func _signal(h, r: Dictionary, at: Vector3) -> void:
	if not is_instance_valid(h.echoes.fx) or r.effect not in ["thread","beacon","tag","trace","bridge","lift","weld","seed"]:
		return
	if _marks.size() == 6:
		var old: Dictionary = _marks.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()
	var fx = h.echoes.fx
	var pin: MeshInstance3D = fx.part(fx,"ring",Vector3.ZERO,Vector3(.22,.08,.22),_tone(r.sku))
	pin.global_position = at
	pin.quaternion = Quaternion(Vector3.UP,h.walker.camera.global_basis.z.normalized())
	_marks.append({"node":pin,"life":clampf(r.status_time,.45,12.)})


func _feedback(h, e: Dictionary, r: Dictionary, at: Vector3) -> Dictionary:
	if r.get("ok",false):
		_hit = e.swing
		h.sound.quay.practice(r,at)
		if not r.training:
			_signal(h,r,at)
	return r


func _sweep(h, action, drill, feet: Vector3, e: Dictionary, frame: Transform3D,
		isle, move: Dictionary) -> Dictionary:
	if isle:
		var transform: Transform3D = isle.origin.global_transform.affine_inverse()*frame
		var hit: Dictionary = isle.practice.trace(e,transform,feet)
		if hit.is_empty():
			return {}
		var at: Vector3 = isle.origin.to_global(hit.position)
		if not hit.get("clear",false) or not _wall(h,frame.origin,frame.origin.move_toward(at,
				maxf(0.,frame.origin.distance_to(at)-.004))).is_empty():
			return action.contact(e.token,{"clear":false})
		if hit.get("service",false):
			return _feedback(h,e,drill.operate(h.day,feet,action,e,hit),at)
		var r: Dictionary = action.contact(e.token,hit)
		if not r.ok:
			return {} if r.reason == "duplicate" else r
		if not drill.landed(h.day,feet,e,r,hit):
			return {"ok":false,"reason":"denied"}
		return _feedback(h,e,r,at)
	var last := {}
	for row: Dictionary in Field.sweep(h,e,frame,move):
		var outcome := field.impact(h,action,e,row.foe,row.hit)
		if outcome.get("ok",false):
			last = _feedback(h,e,outcome,row.hit.position)
		elif last.is_empty() and outcome.get("reason") != "duplicate":
			last = outcome
	return last


static func _practice(isle, e: Dictionary, frame: Transform3D, feet: Vector3) -> Dictionary:
	var launch: Transform3D = isle.origin.global_transform.affine_inverse()*frame
	if e.sku == "chakram" and e.kind == "flight":
		# The thrown edge is a ring exercise. Gallery fire cannot reach this target.
		var path := Contact.release_frame(e,launch)
		var hit: Dictionary = isle.practice.ray(path*e.from,path*e.to)
		if hit.get("clear",false):
			if hit.id != "dummy":
				return {"clear":false,"position":hit.position}
			hit.distance = lerpf(e.start,e.end,hit.fraction)
			hit.swing = e.swing
			hit.instance = e.id
		return hit
	return isle.practice.trace(e,launch,feet)


func _ray(h, action, drill, feet: Vector3, e: Dictionary, frame: Transform3D,
		isle, zone: String, gain: float, origin: Vector3) -> Dictionary:
	var path := Contact.release_frame(e,frame)
	var flying: bool = e.kind == "flight"
	var a: Vector3 = path*e.from if flying else path.origin
	var b: Vector3 = path*e.to if flying else path.origin-path.basis.z*e.reach
	var hit := {}
	var training := {}
	if isle:
		training = _practice(isle,e,frame,feet)
		if not training.is_empty():
			hit = {"position":isle.origin.to_global(training.position),"clear":training.get("clear",false)}
	elif zone in ["rift","crown"]:
		hit = Field.first(h.echoes.foes,a,b)
	hit = _nearer(h,a,b,hit)
	var end: Vector3 = hit.get("position",b)
	if zone in ["rift","crown"] and (h.echoes.on_crown() or h.echoes.shared()):
		# Visual path only. A local intersection is not a damage receipt.
		_line(h,e,a if flying else origin,end,gain)
		if flying and hit and (e.mode != "return" or not hit.get("clear",true)):
			_drop(e.path)
		return {"ok":false,"reason":"pending"}
	if not isle and not hit.has("foe"):
		# A wall beyond a real web or adult does not hide it. Limit the
		# segment to the first obstacle; never continue through cover.
		var hunt := Field.outdoors(h,e,a,end)
		if hunt.is_finite():
			end = hunt
			hit = {}
	_line(h,e,a if flying else origin,end,gain)
	if hit.is_empty():
		return {}
	var result := {}
	if not hit.get("clear",true):
		result = action.contact(e.token,{"clear":false})
		if gain > .35 and e.pellet == 0 and is_instance_valid(h.echoes.fx):
			h.echoes.fx.burst(end,FX.GOLD,3)
	elif isle and training.get("service",false):
		result = drill.operate(h.day,feet,action,e,training)
	elif isle:
		result = action.contact(e.token,training)
		if result.ok and not drill.landed(h.day,feet,e,result,training):
			result = {"ok":false,"reason":"denied"}
	else:
		var distance := lerpf(e.start,e.end,hit.fraction) if flying else a.distance_to(end)
		result = field.impact(h,action,e,hit.foe,Field.target(hit.foe,end,distance))
	if flying and (e.mode != "return" or not hit.get("clear",true) or result.get("reason") == "blocked"):
		_drop(e.path)
	return _feedback(h,e,result,end)


func resolve(h, action, pose, drill, feet: Vector3, e: Dictionary, move: Dictionary,
		isle, zone: String, gain: float) -> Dictionary:
	if e.kind == "flight":
		if not _flights.has(e.path):
			action.contact(e.token,{"clear":false})
			return {}
		var frame: Transform3D = _flights[e.path]
		var r := _ray(h,action,drill,feet,e,frame,isle,zone,gain,frame.origin)
		if (e.back and e.end <= .0001) or (e.mode != "return" and e.end >= e.reach-.0001):
			_drop(e.path)
		return r
	var launch: Transform3D = pose.frame(e)
	var actual: Dictionary = pose.actual()
	if not launch.is_finite() or actual.is_empty() or _covered(h,launch.origin,
			actual.grip.origin,h.walker.camera.get_camera_transform()):
		if e.token > 0:
			action.contact(e.token,{"clear":false})
		if zone in ["rift","crown"] and (h.echoes.on_crown() or h.echoes.shared()):
			return {"ok":false,"reason":"pending"}
		return {"ok":false,"reason":"blocked"}
	if e.kind == "sweep":
		if zone in ["rift","crown"] and (h.echoes.on_crown() or h.echoes.shared()):
			return {"ok":false,"reason":"pending"}
		return _sweep(h,action,drill,feet,e,launch,isle,move)
	if e.token == 0:
		_flights[e.path] = launch
		return {}
	return _ray(h,action,drill,feet,e,launch,isle,zone,gain,actual.visual_tip)


# Evaluate the contact once at the hand's release pose. No beam, reaction or
# guide change until the equipment and the optional relay link commit together.
func probe(h, action, pose, e: Dictionary) -> Dictionary:
	var blocked := {"result":{"ok":false,"reason":"blocked"}}
	var m = h.island_trail()
	if not m is Bridge.Machine or not Bridge.nearby(h,m) or not Bridge.permitted(h,m) \
			or e.zone != "field" or e.effect != "bridge" or e.sku != "ion" or e.kind != "shot" \
			or e.id != h.day.pilot.gear.hand() or e.id not in h.day.pilot.gear.slots():
		return blocked
	var launch: Transform3D = pose.frame(e)
	var actual: Dictionary = pose.actual()
	if not launch.is_finite() or actual.is_empty() or _covered(h,launch.origin,
			actual.grip.origin,h.walker.camera.get_camera_transform()):
		action.contact(e.token,{"clear":false})
		return blocked
	var path := Contact.release_frame(e,launch)
	var a := path.origin
	var b: Vector3 = a-path.basis.z*e.reach
	var hit := _nearer(h,a,b,Bridge.first(m,a,b))
	var result: Dictionary = action.contact(e.token,hit if not hit.is_empty() else {"clear":false})
	if hit.is_empty():
		result = {"ok":false,"reason":"range"}
	elif result.ok:
		result.service = "circuit"
	return {"result":result,"start":actual.visual_tip,"end":hit.get("position",b),"index":hit.get("index",-1)}


func discharge(h, e: Dictionary, pulse: Dictionary, gain: float) -> Dictionary:
	if not pulse.has("end"):
		return pulse.result
	_line(h,e,pulse.start,pulse.end,gain)
	return _feedback(h,e,pulse.result,pulse.end)


func hit(swing: int) -> bool:
	return _hit == swing
