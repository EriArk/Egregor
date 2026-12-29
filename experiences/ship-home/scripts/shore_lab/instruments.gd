# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local pilot on one shore. All vectors (even ray origins, hand and
## camera anchors) live in the mount parent's frame. Home owns input, item
## transfers, mana and persistence. Only sync publishes committed progress.
const Site = preload("../nearshore/site.gd")
const Atelier = preload("../nearshore_arch/atelier.gd")
const Bench = preload("bench.gd")
const Basin = preload("basin.gd")
const Sight = preload("sight.gd")
const Course = preload("../academy_day/course.gd")
const Career = preload("../registry/career.gd")
const Action = preload("../armory/action.gd")
const Spell = Basin.Spell
const CORNER := Transform3D(Basis.IDENTITY, Vector3(-2, 0, -2))
const REACH := 1.69
const EYE_LIMIT := .00645
const TRACE_SECONDS := 2.4
const PLATE := "threshold-isle/magic/prism"
const LESSONS := {
	"scan":"loose", "source":"lamp", "mark":"lamp", "collect":"loose", "handoff":"tray",
	"guide":"basin", "channel":"basin", "release":"basin", "wand":"magic",
	"effect":"basin", "weave":"node"}
var _root: Node3D
var _bench: Bench
var _basin: Basin
var _layer := 0
var _faces: Array[Dictionary] = []
var _points := {}
var _actor := ""
var _events: Array = []
var _issued := false
var _receipt := ""
var _carried := false
var _threshold := EYE_LIMIT
var _memory := TRACE_SECONDS
var _ray := {}
var _serial := 0
var _reading := ""
var _elapsed := 0.
var _sampled := false
var _pending := ""
var _flowing := false
var _marked_by: WeakRef
var _landings: Array[WeakRef] = []
var _replay := false
var _lifted := false
var _lab_close := false
var _magic_close := false
var _reduced := false


func mount(parent: Node3D, art, layer: int) -> Dictionary:
	if is_instance_valid(_root) or not is_instance_valid(parent) or not is_instance_valid(art):
		return {}
	if layer <= 0 or layer > 0xffffffff:
		return {}
	_layer = layer
	_root = Node3D.new()
	_root.name = "ShoreInstruments"
	_bench = Bench.new(Site.frame("lab") * CORNER, layer, Atelier.TRADES.lab)
	_basin = Basin.new(Site.frame("magic") * CORNER, layer, Atelier.TRADES.magic)
	var hulls: Array[AABB] = []
	_bench.build()
	_basin.build()
	hulls.append_array(_bench.assemble(_root))
	hulls.append_array(_basin.assemble(_root))
	_points = {"lab_stand":_bench.root.transform * Bench.STAND,
		"magic_stand":_basin.root.transform * Basin.STAND}
	for face: Dictionary in _bench.targets() + _basin.targets():
		_points[face.id] = face.centre
	parent.add_child(_root)
	_reset_pilot()
	return {"root":_root, "hulls":hulls, "points":_points.duplicate(),
		"bodies":[_bench.body, _basin.body]}


func unmount() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_bench = null
	_basin = null
	_faces.clear()
	_points.clear()
	_actor = ""
	_events = []
	_lab_close = false
	_magic_close = false
	_ray.clear()
	_marked_by = null
	_landings.clear()


func _reset_pilot() -> void:
	cancel()
	_actor = ""
	_events = []
	_carried = false
	_issued = false
	_receipt = ""
	_pending = ""
	_threshold = EYE_LIMIT
	_memory = TRACE_SECONDS
	_replay = false
	_lifted = false
	_marked_by = null
	_basin.reset()
	_bench.play("")
	_arrange()


func _arrange(animate_change := false) -> void:
	_bench.arrange(_events, _receipt, _replay, _lifted, animate_change)
	_basin.arrange(_events)
	_faces = _bench.targets()
	_faces.append_array(_basin.targets())
	_ray.clear()
	_refresh()


func _refresh() -> void:
	_bench.animate(0., _lab_close, _reduced)
	_basin.animate(0., _magic_close, _reduced)


## A remote summary cannot tell us which handoff took place. In that case
## show only a receipt; never conjure a sample in the tray or in the bag.
func sync(course: Course, carried := false, career: Career = null) -> bool:
	if not is_instance_valid(_root):
		return false
	var state := course.summary() if course else {}
	if state.is_empty() or (career and career.owner != state.owner):
		_reset_pilot()
		return false
	var same_pilot: bool = state.owner == _actor
	for previous: String in _events:
		if previous not in state.events:
			same_pilot = false
			break
	if not same_pilot:
		_reset_pilot()
	_actor = state.owner
	_events = state.events
	_issued = state.graduated
	_receipt = course.witnessed("handoff")
	_carried = carried and "collect" in _events and _receipt != "sample_received"
	_threshold = EYE_LIMIT
	_memory = TRACE_SECONDS
	if career and _issued:
		_threshold *= career.modifier("research", "distortion_threshold")
		_memory *= career.modifier("research", "trace_time")
	if _flowing and ("channel" not in _events or "release" in _events):
		_end_flow(false)
	_pending = ""
	_replay = false
	_lifted = false
	_arrange(same_pilot and _lab_close)
	return true


func tick(dt: float, observer: Vector3, reduced: bool) -> void:
	if not is_instance_valid(_root) or not is_finite(dt) or dt < 0.:
		return
	_ray.clear()
	if not _sampled and not _reading.is_empty():
		_interrupt_scan()
	_sampled = false
	var lab := observer.is_finite() and observer.distance_squared_to(_points.loose) < 15. * 15.
	var magic := observer.is_finite() and observer.distance_squared_to(_points.basin) < 15. * 15.
	if _lab_close and not lab:
		_interrupt_scan()
		_bench.reset_focus()
		_bench.play("")
	if _magic_close and not magic:
		_end_flow(false)
		_basin.reset()
		_marked_by = null
	if lab or _lab_close:
		_bench.animate(dt, lab, reduced)
	if magic or _magic_close:
		_basin.animate(dt, magic, reduced)
	if _flowing and (not magic or observer.distance_squared_to(_points.basin) > 4.6 * 4.6):
		_end_flow(false)
	_lab_close = lab
	_magic_close = magic
	_reduced = reduced


func _clear(a: Vector3, b: Vector3) -> bool:
	if not _root.is_inside_tree():
		return false
	var space := _root.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(_root.to_global(a), _root.to_global(b), _layer)
	query.hit_from_inside = true
	return space.intersect_ray(query).is_empty()


## Return a disposable contact, valid until the next aim, tick, sync or
## cancellation. The working copy stays private: no acting by target name.
func aim(eye: Vector3, direction: Vector3, hand: Vector3, reach := 6., clear := Callable()) -> Dictionary:
	_ray.clear()
	if not is_instance_valid(_root) or _actor.is_empty():
		return Sight.miss("actor")
	var hit := Sight.aim(_faces, eye, direction, hand, reach, clear if clear.is_valid() else _clear)
	if not hit.ok:
		_interrupt_scan()
		_end_flow(false)
		return hit
	if _flowing and (hit.id != "basin" or hit.distance > REACH):
		_end_flow(false)
	if _reading != hit.id:
		_interrupt_scan()
	_serial += 1
	hit.serial = _serial
	hit.station = get_instance_id()
	hit.place = "lab" if hit.id in Bench.ITEMS else "magic"
	hit.item = {"loose":"loose_glass", "lamp":"lamp_glass", "basin":"basin"}.get(hit.id, "")
	_ray = hit.duplicate()
	return hit


func _fresh(hit: Dictionary) -> bool:
	return is_instance_valid(_root) and not _actor.is_empty() and not _ray.is_empty() and _ray == hit


static func _miss_reason(hit: Dictionary) -> String:
	# Only the sight's own non-empty failure codes are useful here.
	var reason: Variant = hit.get("reason")
	if reason is String and reason in ["miss", "range", "behind", "blocked", "actor"]:
		return reason
	return "stale"


func _interrupt_scan() -> void:
	_reading = ""
	_elapsed = 0.
	_sampled = false


func _end_flow(success: bool) -> void:
	_flowing = false
	_basin.end_flow(success)


func cancel() -> void:
	_ray.clear()
	_interrupt_scan()
	_flowing = false
	if is_instance_valid(_root):
		_basin.end_flow(false)
		_bench.reset_focus()
		_bench.play("")
		_basin.play("")


static func _reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason, "event":"", "detail":{}}


static func _ok() -> Dictionary:
	return {"ok":true, "reason":"", "event":"", "detail":{}}


func _proof(place: String, event: String, proof: String) -> Dictionary:
	var result := _ok()
	result.repeat = event in _events
	if not result.repeat:
		result.event = event
		result.detail = {"actor":_actor, "place":place, "proof":proof}
	return result


func _measure(hit: Dictionary, instrument: bool) -> Dictionary:
	var centre: Vector3 = _points.distortion
	var other := _bench.root.transform * (Bench.SLIT + Bench.SHIFT)
	var reading := Sight.reading(hit.hand, centre, other, _threshold)
	reading.assisted = instrument
	reading.resolved = instrument or reading.visible
	reading.memory = _memory
	if not reading.resolved:
		reading.erase("separation")
	return reading


## A gaze never records a lesson. The caller can pass item to Course.inspect
## for actual examination, independently of the scanner.
func focus(hit: Dictionary) -> Dictionary:
	if not _fresh(hit):
		return _reject(_miss_reason(hit))
	var result := _ok()
	result.item = hit.item
	result.quality = hit.quality
	if hit.place == "magic":
		_basin.illuminate(hit.id)
	else:
		var resolved := false
		if hit.id == "distortion":
			result.measurement = _measure(hit, false)
			resolved = result.measurement.resolved
		_bench.illuminate(hit.id, _memory if resolved else .18, resolved)
	return result


## Call once per held scanner tick. The two field-kit dwell times are
## 1.65 s and 1.10 s with the installed avionics scanner. No instant scans.
func scan(hit: Dictionary, dt: float, sku: String, duration := 1.65) -> Dictionary:
	if not _fresh(hit):
		_interrupt_scan()
		return _reject(_miss_reason(hit))
	_ray.clear()
	if sku != "scanner" or hit.id not in ["lamp", "loose", "distortion", "light"]:
		_interrupt_scan()
		return _reject("scanner" if sku != "scanner" else "target")
	if not is_finite(dt) or not is_finite(duration) or dt <= 0. or duration < 1.10:
		_interrupt_scan()
		return _reject("clock")
	if "rise" not in _events:
		return _reject("rise")
	if hit.id == "light":
		_bench.illuminate("light", _memory, false)
		return _reject("follow_feed")
	if _reading != hit.id:
		_interrupt_scan()
		_reading = hit.id
	_sampled = true
	_elapsed += minf(dt, .25)
	var complete := _elapsed + .000001 >= duration
	var progress := 1. if complete else (_elapsed / duration)
	var result := _ok()
	if complete:
		match hit.id:
			"loose": result = _proof("lab", "scan", "loose_reading")
			"lamp": result = _proof("lab", "source", "lamp_feed")
			"distortion": result.measurement = _measure(hit, true)
		_interrupt_scan()
	result.id = hit.id
	result.progress = progress
	result.complete = complete
	result.quality = hit.quality
	result.feed = hit.id == "lamp"
	_bench.illuminate(hit.id, _memory if complete else .18, complete, progress)
	return result


## The map is free to close and reopen after the scan. Verify the actual
## pinned location against the permanent source, not the lamp or the room.
func pin(at: Vector3) -> Dictionary:
	if not is_instance_valid(_root) or _actor.is_empty():
		return _reject("actor")
	if "source" not in _events:
		return _reject("source")
	if not at.is_finite() or at.distance_to(_points.lamp) > .12:
		return _reject("wrong_pin")
	return _proof("lab", "mark", "feed_marked")


func _reach_error(hit: Dictionary, id: String) -> String:
	if not _fresh(hit):
		return _miss_reason(hit)
	if hit.distance > REACH:
		return "closer"
	if hit.id != id:
		if hit.id in ["light", "lamp"] and id == "loose":
			return "wired"
		return id
	return ""


func _touch(hit: Dictionary, id: String) -> String:
	var why := _reach_error(hit, id)
	_ray.clear()
	if why == "wired":
		_bench.illuminate("lamp", _memory, false)
	return why


func take(hit: Dictionary) -> Dictionary:
	var why := _touch(hit, "loose")
	if not why.is_empty():
		return _reject(why)
	if "scan" not in _events:
		return _reject("scan")
	if _replay:
		_lifted = true
		_arrange(true)
		var result := _ok()
		result.repeat = true
		return result
	if not _pending.is_empty() or "collect" in _events or _carried:
		return _reject("taken")
	_pending = "collect"
	return _proof("lab", "collect", "loose_taken")


func give(hit: Dictionary, data_only := false) -> Dictionary:
	var why := _touch(hit, "tray")
	if not why.is_empty():
		return _reject(why)
	if "scan" not in _events:
		return _reject("scan")
	if not data_only and (not _lifted if _replay else "collect" not in _events):
		return _reject("collect")
	var proof := "data_received" if data_only else "sample_received"
	if _replay:
		_bench.arrange(_events, proof, false, false, true)
		_replay = false
		_lifted = false
		return _proof("lab", "handoff", proof)
	if not _pending.is_empty() or "handoff" in _events:
		return _reject("received")
	if not data_only and not _carried:
		return _reject("bag")
	_pending = "handoff"
	return _proof("lab", "handoff", proof)


## A fresh teaching piece after delivery is for local rehearsal only. No
## item claim, XP or second proof. Turning rehearsal off restores the tray.
func rehearse(active := true) -> bool:
	if not is_instance_valid(_root) or "handoff" not in _events:
		return false
	_interrupt_scan()
	_replay = active
	_lifted = false
	_arrange()
	return true


func _practice() -> String:
	if not _issued:
		return "graduate"
	if "guide" not in _events:
		return "guide"
	return ""


## Non-consuming preflight before the caller debits any mana.
func can_flow(hit: Dictionary) -> Dictionary:
	var why := _reach_error(hit, "basin")
	if why.is_empty():
		why = _practice()
	return _ok() if why.is_empty() else _reject(why)


## Home supplies actual mana immediately before and after an applied flow.
## No saved completion, demonstration or button release implies live flow.
func flow(hit: Dictionary, before: float, after: float) -> Dictionary:
	var ready := can_flow(hit)
	_ray.clear()
	if not ready.ok:
		if is_instance_valid(_root):
			_end_flow(false)
		return ready
	if not is_finite(before) or not is_finite(after) or after < 0. or after >= before:
		_end_flow(false)
		return _reject("mana")
	_basin.start_flow(hit.point, before - after)
	_flowing = true
	if after <= 0.:
		_end_flow(false)
		return _reject("depleted")
	var result := _proof("magic", "channel", "mana_flow")
	result.amount = before - after
	result.point = hit.point
	return result


func settle(hit: Dictionary, mana: float) -> Dictionary:
	var why := _touch(hit, "basin")
	if not why.is_empty():
		if is_instance_valid(_root):
			_end_flow(false)
		return _reject(why)
	if not _flowing or "channel" not in _events:
		_end_flow(false)
		return _reject("flow")
	if not is_finite(mana) or mana <= 0.:
		_end_flow(false)
		return _reject("depleted")
	_end_flow(true)
	return _proof("magic", "release", "flow_stopped")


## Feed the actual muzzle ray here, including Action's spread. This is a
## protected practice object. There is no generic attack on a nearby NPC.
func strike(hit: Dictionary, action: Action, token: int) -> Dictionary:
	if not _fresh(hit) or hit.id != "node":
		return _reject("node")
	_ray.clear()
	if not _issued or "wand" not in _events:
		return _reject("wand")
	if "effect" not in _events:
		return _reject("effect")
	if not action or token <= 0:
		return _reject("shot")
	var delta: Vector3 = hit.point - hit.hand
	var angle: float = rad_to_deg(delta.angle_to(hit.direction))
	var target := {"id":PLATE, "kind":"object", "tag":"node", "practice":true,
		"allowed":true, "clear":true, "material":"metal", "distance":hit.distance,
		"angle":angle, "height":delta.y - hit.direction.y * hit.distance}
	var impact := action.contact(token, target)
	if not impact.ok:
		return _reject(impact.reason)
	if impact.sku != "prism" or not impact.mark or impact.status_time <= 0.:
		return _reject("prism")
	_marked_by = weakref(action)
	_basin.mark(impact.status_time)
	var result := _ok()
	result.impact = impact
	result.point = hit.point
	return result


## Only an SDK landing tick, never a forecast, arm animation or lingering
## field. EchoEncounter offsets free endpoints by 15 cm along the normal
## (25 cm above floor for Ring). Project only that normal clearance onto
## the finite face, without inflating its radius or selecting a nearby prop.
func landing(cast: Spell, frame: Transform3D, action: Action = null) -> Dictionary:
	if not is_instance_valid(_root) or not _issued or "wand" not in _events:
		return _reject("wand")
	if not cast or not cast.landed or cast.done or cast.target != 0 or not cast.hits.is_empty():
		return _reject("landing")
	if cast.form < 0 or cast.form >= Spell.FORMS.size() or cast.element < 0 or cast.element >= Spell.Fields.COLORS.size():
		return _reject("spell")
	var arrival := cast.arrival + (Spell.ARM if cast.form == Spell.Form.LINK else 0)
	if cast.age != arrival or not cast.point.is_equal_approx(cast.end) or not frame.is_finite():
		return _reject("landing")
	# A spell may outlive a second pulse during the SDK afterglow.
	# Keep only live references, including across an in-place sync.
	for i in range(_landings.size() - 1, -1, -1):
		var seen := _landings[i].get_ref() as Spell
		if not seen:
			_landings.remove_at(i)
		elif seen == cast:
			return _reject("repeat")
	var start := frame * cast.start
	var end := frame * cast.point
	if not start.is_finite() or not end.is_finite() or not frame.basis.is_equal_approx(frame.basis.orthonormalized()):
		return _reject("frame")
	var reach := Spell.reach(cast.form, cast.charge)
	var impact := {}
	for face: Dictionary in _faces:
		if face.id not in ["basin", "node"]:
			continue
		if face.id == "node" and cast.form == Spell.Form.RING:
			continue
		var gap := (end - Vector3(face.centre)).dot(face.normal)
		var allowance := .26 if cast.form == Spell.Form.RING else .155
		if gap < -.025 or gap > allowance:
			continue
		var point := end - Vector3(face.normal) * gap
		var ray := Sight.aim(_faces, start, point - start, start, reach + .025, _clear)
		if ray.ok and ray.id == face.id:
			impact = ray
			break
	if impact.is_empty():
		return _reject("miss")
	_landings.append(weakref(cast))
	var paired: bool = impact.id == "node"
	if paired:
		if "effect" not in _events:
			return _reject("effect")
		if cast.effect().move != &"arc":
			return _reject("arc")
		if not action or not _marked_by or action != _marked_by.get_ref() or not _basin.marked():
			return _reject("mark")
		if not action.consume_mark(PLATE, "arc"):
			return _reject("mark")
		_marked_by = null
	_basin.respond(impact.point, cast, paired)
	var result := _proof("magic", "weave", "paired_effect") if paired else _proof("magic", "effect", "basin_changed")
	result.point = impact.point
	result.id = impact.id
	result.form = cast.form
	result.element = cast.element
	result.quality = impact.quality
	return result


## No camera is moved here. Return a still pose compatible with the local
## conversation director, including an unobstructed vertical field of view.
func view(id: String) -> Dictionary:
	if not is_instance_valid(_root):
		return {}
	var key: String = LESSONS.get(id, id)
	var pose := _bench.root.transform
	var eye := Vector3(.465, 1.567, 2.274)
	var look := Vector3(0, 1.04, .004)
	var fov := 48.
	match key:
		"lab":
			pass
		"loose", "lamp", "light", "distortion", "tray":
			var centre: Vector3 = pose.affine_inverse() * Vector3(_points[key])
			look = centre
			match key:
				"distortion":
					eye = Vector3(.078, 1.282, .706)
					fov = 33.
				"loose":
					eye = Vector3(-.732, 1.333, 1.072)
					fov = 41.
				"tray":
					eye = Vector3(-.118, 1.62, 1.311)
					fov = 43.
				_:
					look = Vector3(.34, 1.382, .045)
					eye = Vector3(.642, 1.494, 1.778)
					fov = 43.
		"magic", "basin", "node":
			pose = _basin.root.transform
			look = Vector3(0, .916, -.079)
			eye = Vector3(-.547, 1.811, 2.13)
			fov = 47.
			if key == "basin":
				eye = Vector3(-.347, 2.079, 1.527)
				look = Basin.WATER
				fov = 44.
			elif key == "node":
				eye = Vector3(.277, 1.39, .872)
				look = Basin.NODE
				fov = 41.
		_:
			return {}
	return {"eye":pose * eye, "look":pose * look, "fov":fov}


func demo(id: String) -> Dictionary:
	var shot := view(id)
	if shot.is_empty():
		return {}
	cancel()
	var key: String = LESSONS.get(id, id)
	if key in Bench.ITEMS or key == "lab":
		_bench.play("lamp" if key == "lab" else key)
	else:
		_basin.play(id if id in ["release", "weave"] else ("basin" if key == "magic" else key))
	_refresh()
	return shot
