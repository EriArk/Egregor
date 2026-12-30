# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Physical controller for the two permanent exhibits. Grounds owns their
## clock and geometry. This object never records a step from a syllabus page.
const Site = preload("../nearshore/site.gd")
const Lab = preload("../shore_lab/instruments.gd")
const Catalog = preload("../armory/catalog.gd")
const Outfit = preload("../school_suit/outfit.gd")
const Journal = preload("journal.gd")
const GearBook = preload("../kit_folio/binding.gd")
const Water = preload("water.gd")
const Tutor = preload("tutor.gd")
const Fenlo = preload("fenlo.gd")
const PREFIX := "study/"
const READABLE := ["loose", "lamp", "light", "distortion"]
signal map_requested(page: String, focus: String)

var h
var isle
var room := ""
var water := Water.new()
var tutor := Tutor.new()
var _owner := ""
var _pilot_id := 0
var _visual := 0
var _hit := {}
var _request := {}
var _focus := {}
var _scanner := ""
var _finger := ""
var _last_scan := -1
var _last_tick := -1
var _reading := ""
var _show_reading := 0.
var _replay := false
var _lifted := false
var _locked := false
var _serial := 0
var _demo: Camera3D
var _previous: Camera3D
var _demo_from := Vector3.INF
var _demo_left := 0.
var _last_use := -1
var _quiet := ""
var _wait_hand := ""
var _charge_target := ""


func setup(home) -> void:
	clear()
	h = home


func _owned() -> bool:
	if not is_instance_valid(h) or not h.day.ready():
		return false
	var p = h.day.pilot
	return p == h.store.pilot and p.profile == h.profile and p.actor != "" \
			and not h.crew.bridge.guest and not h.flight.remote_helm


func carried() -> bool:
	return _owned() and Journal.carried(h.day.pilot.course)


func sample() -> Dictionary:
	return Journal.sample(h.day.pilot.course) if _owned() else {}


func notes() -> Array[Dictionary]:
	return Journal.notes(h.day.pilot.course if _owned() else null)


# Read-only, also usable by the map while paused. Never select a route.
func lab_target() -> Dictionary:
	if not _owned() or not h.day.ashore():
		return {}
	var campus = h.day.grounds()
	return Fenlo.target(h.day.pilot, campus) if campus else {}


func append_pages(book) -> void:
	if _owned() and book.ship == h:
		Journal.append_pages(book, h.day.pilot.course)


# For shared FieldKit / EchoEncounter gates. Ownership and use are
# independent of this island. Never let an old SDK slot stand in for a wand.
func wand_available() -> bool:
	if not _owned():
		return false
	var p = h.day.pilot
	return p.course.has_wand() and p.gear.carries_wand()


func _shore() -> bool:
	return is_instance_valid(h) and h.cabin_ready and h.outside and h.day.ashore() and _owned() \
			and not h.day.opening.busy() and is_instance_valid(h.walker) \
			and h.flight.avionics.sector == Site.Channel.SECTOR and h.day.pilot.course.completed("rise") \
			and not h.closing and not h.suspended_for_focus and not h.transit_locked and not h.riding \
			and not h.walker.seated and h.walker.vitals.health > 0. and not h.day.pilot.gear.in_range() \
			and h.walker.avatar_owner in ["", h.profile] and is_instance_valid(h.walker.visual)


func _my_hand() -> bool:
	return is_instance_valid(h) and is_instance_valid(h.walker) and is_instance_valid(h.walker.visual) \
			and h.walker.visual.get_instance_id() == _visual and h.day.pilot != null \
			and h.day.pilot.get_instance_id() == _pilot_id and h.day.pilot.actor == _owner \
			and h.day.pilot == h.store.pilot and h.profile == h.day.pilot.profile


func _same() -> bool:
	return isle != null and _shore() and _my_hand() and h.day.grounds() == isle


func _free() -> bool:
	return h._free_look() and h.kit.available() and not h.paused and not h.menu.visible \
			and not h.speech.visible and not h.quick.visible and not h.comms.visible \
			and not h.companion.panel.visible and not h.contact_ring.visible and not h.foot.wheel \
			and not h.foot.ability_held and not h.walker.gear_open and not h.editing \
			and not h.crew.panel.visible and not h.crew.seat and not h.lift_passage.active


func _at(place: String) -> bool:
	# Applies to the live ray, belt, demonstrations, queued replies and pins.
	# An older pilot may already carry a usable scanner on arrival.
	if place == "lab" and not h.day.pilot.course.completed("touchdown"):
		return false
	# Both floors are at the same height. Reject the veranda, roof, other
	# storeys and characters reaching through a side wall or from the street.
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	var local := Site.frame(place).affine_inverse() * feet
	return local.is_finite() and absf(local.y) < .76 and absf(local.x) < 4.24 and absf(local.z) < 4.24


func active(place: String) -> bool:
	return room == place and _same() and _at(place) and _free() and not _showing()


func at_bench() -> bool:
	# The common map owns the pause while applying a personal pin. Check
	# the real position independently of hover, selection and chosen route.
	if not _same() or not _at("lab") or h.speech.visible or _showing():
		return false
	var hand: Vector3 = isle.origin.to_local(h.walker.global_position + h.walker.up_direction)
	var tool := Outfit.personal(h.day.pilot.gear, h.kit.IDS[1])
	var reach: float = Catalog.profile("scanner").reach
	if not tool.is_empty():
		reach = Catalog.profile("scanner", h.day.pilot.gear.item(tool).mods).reach
	return hand.distance_to(isle.bench.points.lamp) <= reach


func _sync() -> void:
	_replay = false
	_lifted = false
	if _same():
		var p = h.day.pilot
		isle.lab.sync(p.course, Journal.carried(p.course), p.career)


func _stop_scan() -> void:
	if _scanner != "" and _my_hand():
		var k = h.kit
		if k.slot == 1:
			k.held = false
			k.progress = 0.
			k.finger_scan = ""
			k.locked = ""
			h.walker.sight.level = 0.
		if _finger != "":
			h.prompts.cancel_pointer()
	_scanner = ""
	_finger = ""
	_reading = ""
	_show_reading = 0.


func _stop_charge() -> void:
	if _charge_target != "" and _my_hand() and h.kit.charging:
		h.kit.cancel_cast()
	_charge_target = ""


func suspend() -> void:
	_serial += 1
	tutor.cancel()
	_end_demo()
	_stop_charge()
	_wait_hand = ""
	_stop_scan()
	water.cancel(self)
	if isle and is_instance_valid(isle.origin):
		isle.lab.cancel()
		if _replay:
			isle.lab.rehearse(false)
	_replay = false
	_lifted = false
	_request = {}
	_hit = {}
	_focus = {}
	room = ""


func clear() -> void:
	suspend()
	if isle and is_instance_valid(isle.origin) and isle.ready:
		isle.lab.sync(null)
	isle = null
	_owner = ""
	_pilot_id = 0
	_visual = 0
	_wait_hand = ""
	_last_use = -1
	_last_scan = -1
	_last_tick = -1
	_quiet = ""


func _bind() -> bool:
	if not _shore():
		if isle:
			clear()
		return false
	var current = h.day.grounds()
	if not current or current.bench.is_empty():
		if isle:
			clear()
		return false
	if current != isle or h.day.pilot.get_instance_id() != _pilot_id or h.day.pilot.actor != _owner \
			or h.walker.visual.get_instance_id() != _visual:
		clear()
		isle = current
		_owner = h.day.pilot.actor
		_pilot_id = h.day.pilot.get_instance_id()
		_visual = h.walker.visual.get_instance_id()
		_sync()
	return true


func _drawn(slot: int) -> bool:
	var k = h.kit
	return k.slot == slot and Outfit.presented(h, k.IDS[slot])


func held(sku: String, slot: int) -> bool:
	var p = h.day.pilot
	var k = h.kit
	if sku == "scanner" and not p.course.completed("touchdown"):
		return false
	if not _drawn(slot) or p.gear.in_range():
		return false
	var item: Dictionary = p.gear.current()
	if item.is_empty() or item.sku != sku or item.on_wall or item.source == "loan" or item.condition <= 0:
		return false
	return sku != "wand" or (p.course.has_wand() and p.gear.has_wand() \
			and item.source == "course" and item.id == k.IDS[slot])


# Away from range/field Fighter, the SDK belt can switch tools on its
# own. Publish only a real presented tool or this station's explicit draw.
func _choose(id: String) -> bool:
	var p = h.day.pilot
	var gear = p.gear
	if gear.hand() == id:
		return true
	var before: Dictionary = gear.snapshot()
	if not gear.choose(id):
		return false
	if p.active() and p.commit.call():
		return true
	if p == h.store.pilot and p.gear == gear:
		gear.restore(before, p.actor)
	return false


func _follow_belt() -> void:
	var k = h.kit
	var slot: int = 1 if room == "lab" else k.WAND
	if k.slot != slot:
		_wait_hand = ""
		return
	if not _drawn(slot):
		return
	var p = h.day.pilot
	var id: String = k.IDS[slot]
	if id == _wait_hand or (slot == k.WAND and not p.course.has_wand()):
		return
	_wait_hand = id
	var instance := Outfit.personal(p.gear, id) if slot == 1 else id
	var item: Dictionary = p.gear.item(instance)
	if item.is_empty() or item.on_wall or item.source == "loan" or item.condition <= 0:
		return
	if not _choose(instance):
		k.cancel_use()
		tell("Couldn’t save. Try again here.")


func line_clear(a: Vector3, b: Vector3) -> bool:
	# Keep the same collision mask as FieldKit, including the equipment
	# bodies when a test scene places them on their own layer.
	var origin: Node3D = isle.origin
	var w = h.walker
	var mask: int = w.collision_mask
	for body: StaticBody3D in isle.bench.bodies:
		if is_instance_valid(body):
			mask |= body.collision_layer
	var ray := PhysicsRayQueryParameters3D.create(origin.to_global(a), origin.to_global(b), mask, [w.get_rid()])
	ray.hit_from_inside = true
	return origin.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func aim(reach: float) -> Dictionary:
	var cam: Camera3D = h.walker.camera
	if not cam.is_current():
		return {}
	var view := cam.get_camera_transform()
	var origin: Node3D = isle.origin
	var hand: Vector3 = h.walker.global_position + h.walker.up_direction
	var hit: Dictionary = isle.lab.aim(origin.to_local(view.origin), origin.global_basis.inverse() * -view.basis.z,
			origin.to_local(hand), reach, line_clear)
	return hit if hit.ok and hit.place == room else {}


func _reach() -> float:
	if room == "lab" and held("scanner", 1):
		return Catalog.profile("scanner", h.day.pilot.gear.current().mods).reach
	return 6. if room == "magic" else Lab.REACH


func tick(dt: float) -> void:
	if not is_finite(dt) or dt <= 0. or not _bind():
		return
	var frame := Engine.get_physics_frames()
	if frame == _last_tick:
		return
	_last_tick = frame
	# A tray reply runs through Talk. It must survive frames in which Talk
	# has stopped the walker, but not a pause, a new owner or leaving the room.
	if tutor.waiting() and h.speech.visible:
		return
	var here := "lab" if _at("lab") else ("magic" if _at("magic") else "")
	# A short equipment-wheel selection is part of the combination. Both
	# clocks still expire. No held flow, scan or flight may resolve behind it.
	if here == "magic" and room == here and h.walker.gear_open and not h.paused and not h.speech.visible:
		_stop_charge()
		water.wheel(self, dt)
		_hit = {}
		_request = {}
		return
	if room != "" and (room != here or not _free()):
		suspend()
	if here == "" or not _free():
		if here != _quiet:
			_quiet = ""
		return
	room = here
	if tutor.waiting():
		tutor.cancel()
	if _showing():
		_demo_left -= dt
		if _demo_left <= 0. or not _demo.is_current() or _demo_from.distance_to(h.walker.global_position) > .15:
			_end_demo()
		return
	if _replay and not isle.lab._replay:
		_replay = false
		_lifted = false
	_follow_belt()
	if room == "magic":
		water.step(self, dt)
	if not _same() or not _free():
		return
	_show_reading = maxf(0., _show_reading - dt)
	_hit = aim(_reach())
	_focus = {} if _hit.is_empty() else isle.lab.focus(_hit)
	if _charge_target == "" and h.kit.charging and aiming_wand():
		_charge_target = _hit.id
	if _charge_target != "" and (not h.kit.charging or _hit.get("id") != _charge_target \
			or not held("wand", h.kit.WAND)):
		_stop_charge()
	if water.flowing and (_hit.get("id") != "basin" or _hit.distance > Lab.REACH):
		water.stop(self)
	if _scanner != "" and (_hit.get("id") != _scanner or not held("scanner", 1)):
		_stop_scan()
	if not _request.is_empty():
		var job := _request
		_request = {}
		if job.serial == _serial and job.id == _hit.get("id") and job.course == h.day.pilot.course.get_instance_id() \
				and job.slot == h.kit.slot and job.hand == h.day.pilot.gear.hand():
			_perform(job.mode)
		elif job.mode in ["sample", "data"]:
			tell("Aim at the tray again.")


func cue(name: String, point: Vector3) -> void:
	if h.sound.enabled and isle and is_instance_valid(isle.origin):
		h.sound.quay.cue(name, isle.origin.to_global(point))


func tell(line: String) -> void:
	h.notify(Journal.t(line))


# The result must belong to this particular mounted instrument and actor.
# Only its own producer may pass the appropriate action names here.
func publish(result: Dictionary, allowed: Array) -> bool:
	if _locked or not result.get("ok", false) or not _same():
		return false
	var id: String = result.event
	var p = h.day.pilot
	if id == "":
		return result.get("repeat", false)
	var detail: Dictionary = result.detail
	if id not in allowed or detail.actor != p.actor or p.course.completed(id) or not _at(detail.place):
		_sync()
		return false
	_locked = true
	var ok: bool = h.day.note(id, detail.place, detail.proof)
	_locked = false
	# A failed save must also release the bench's pending item reservation.
	# Day._present has already synced on success.
	if not ok:
		_sync()
		tell("Couldn’t save. Try again here.")
	return ok


func station() -> String:
	if _showing():
		return PREFIX + "demo" if _same() and _free() else ""
	if _hit.is_empty() or not active(room) or not _focus.get("ok", false):
		return ""
	var mode := _mode()
	return "" if mode.is_empty() else PREFIX + _hit.id + "/" + mode + "/" + str(_serial)


func target(id: String) -> Variant:
	if id == "" or id != station():
		return null
	if _showing():
		return null
	return isle.origin.to_global(_hit.point)


func _known(id: String) -> bool:
	var c = h.day.pilot.course
	return (id == "loose" and c.completed("scan")) or (id == "lamp" and c.completed("source"))


func _mode() -> String:
	var id: String = _hit.id
	var c = h.day.pilot.course
	if room == "lab":
		if id == "tray" and not c.completed("scan"):
			return ""
		if id == "tray" or (id == "loose" and _known(id)):
			if _hit.distance > Lab.REACH:
				return "near"
			# A piece left on the bench after sending data is for practice.
			if c.completed("handoff") and not _replay:
				return "again"
			return "tray" if id == "tray" else "take"
		if id == "lamp" and _known(id):
			return "map"
		if id == "distortion" and _focus.get("measurement", {}).get("resolved", false):
			return "measure"
		if held("scanner", 1):
			return "read"
		# Do not shadow a real conversation with an impossible equip action.
		return "equip" if Fenlo.scanner(h.day.pilot.gear) == "ready" else ""
	if not c.graduated:
		return "later"
	if not c.completed("guide") or (c.completed("release") and not c.has_wand() and not water.practice):
		return "nevi"
	if not c.has_wand() or water.practice:
		if id != "basin":
			return "water"
		if _hit.distance > Lab.REACH:
			return "near"
		return "stop" if water.flowing else "flow"
	if id == "node" and not c.completed("effect"):
		return "water"
	if id == "node" and not water.marked():
		return "prism"
	if not held("wand", h.kit.WAND):
		return "wand"
	if id == "node" and not h.kit.charging and not water.arc_ready(h.kit):
		return "tune"
	return "cast" if h.kit.charging else "charge"


const LABEL := {
	"demo": "End demonstration", "equip": "Equip scanner", "near": "Move closer",
	"read": "Hold to scan", "measure": "Measure the gap", "take": "Take glass sample",
	"map": "Show feed on map", "tray": "Use sample tray", "again": "Practise again",
	"nevi": "Speak to Nevi", "water": "Aim at the water", "later": "Visit after graduation",
	"flow": "Start flow · %d mana", "stop": "Stop the flow", "charge": "Focus wand · %d mana",
	"cast": "Cast", "tune": "Tune for discharge", "prism": "Mark the plate with Prism", "wand": "Equip wand"
}


func caption(id: String) -> String:
	if id == "" or id != station():
		return ""
	var mode := "demo" if _showing() else _mode()
	var label := Journal.t(LABEL[mode])
	if mode == "flow":
		return label % int(Water.DROP)
	if mode == "charge":
		return label % int(Water.COST)
	if mode == "prism" and h.day.pilot.gear.current().get("sku") != "prism":
		return Journal.t("Equip Prism")
	return label


func _queue(mode: String) -> void:
	_request = {"id": _hit.id, "mode": mode, "serial": _serial, "slot": h.kit.slot,
		"course": h.day.pilot.course.get_instance_id(), "hand": h.day.pilot.gear.hand()}


func interact(id: String) -> void:
	if _locked or id == "" or id != station() or not _request.is_empty():
		return
	if _showing():
		_end_demo()
		return
	var now := Engine.get_physics_frames()
	if _last_use == now:
		return
	_last_use = now
	_queue(_mode())


func _equip(sku: String, slot: int) -> void:
	var p = h.day.pilot
	var id: String = Outfit.personal(p.gear, h.kit.IDS[slot]) if slot == 1 else p.gear.first(sku)
	if id == "":
		h.notify(GearBook.storage_hint(not p.course.graduated))
		return
	var prior: int = h.kit.slot
	h.kit.select_slot(slot)
	if h.kit.slot != slot or h.walker.equipment.instance_id != h.kit.IDS[slot]:
		return
	if not _choose(id):
		h.kit.select_slot(prior)
		tell("Couldn’t save. Try again here.")


func _perform(mode: String) -> void:
	if mode not in ["data", "sample"] and mode != _mode():
		return
	var c = h.day.pilot.course
	match mode:
		"near", "water", "later", "nevi":
			if mode in ["later", "nevi"] and _hit.item == "basin" and not c.examined("basin"):
				h.day.pilot.visit("magic", _hit.item)
			tell(LABEL[mode])
		"equip": _equip("scanner", 1)
		"wand": _equip("wand", h.kit.WAND)
		"read", "measure":
			if mode == "measure":
				h.notify(_gap(_focus.measurement))
			else:
				tell("Hold to scan")
		"map":
			if _known("lamp"):
				map_requested.emit("island", "lamp")
		"take":
			var result: Dictionary = isle.lab.take(_hit)
			# A pilot who originally sent data may have no collect receipt.
			# A successful rehearsal lift never enters the personal sleeve.
			if result.ok and _replay:
				_lifted = true
				tell("Practice glass · try the tray.")
			elif result.ok and not _replay and not result.event.is_empty() and publish(result, ["collect"]):
				cue("glass", _hit.point)
				tell("Glass sample in your bag.")
			else:
				_sync()
		"tray":
			if not c.completed("scan"):
				tell("Scan the loose glass first.")
				return
			tutor.tray(self, _has_sample())
		"sample", "data": _deliver(mode == "data")
		"again": rehearse()
		"flow", "stop":
			if mode == "flow":
				water.start(self, _hit)
			else:
				water.finish(self, _hit)
		"prism":
			if h.day.pilot.gear.current().get("sku") != "prism":
				_equip("prism", 4)
			else:
				if not h.weapons.shortcut("fire"):
					tell("Mark the plate with Prism")
		"tune":
			h.kit.tune(1 if h.kit.form == Lab.Spell.Form.RING else 0)
		"charge":
			# Same SDK action as the trigger. A second deliberate interaction
			# releases it. Touch has no need to synthesize keyboard events.
			if not h.kit.charging and not water.busy():
				if h.walker.equipment.use_item() and h.kit.charging:
					_charge_target = _hit.id
		"cast":
			if h.kit.charging:
				h.kit.release_cast()


func _has_sample() -> bool:
	return _lifted if _replay else carried()


func _deliver(data: bool) -> void:
	var c = h.day.pilot.course
	if _hit.id != "tray" or _hit.distance > Lab.REACH or c.completed("handoff") != _replay:
		tell("Aim at the tray again.")
		return
	if not c.completed("scan"):
		tell("Scan the loose glass first.")
		return
	if not data and not _has_sample():
		tell("Take the loose glass first.")
		return
	var result: Dictionary = isle.lab.give(_hit, data)
	if not result.ok:
		_sync()
		tell("Aim at the tray again.")
		return
	var expected := "data_received" if data else "sample_received"
	if _replay and result.get("repeat", false):
		_sync()
		tell("Practice over. Your sample’s still in your bag." if carried() else "Practice complete.")
	elif not _replay and result.event == "handoff" and result.detail.get("proof") == expected:
		if publish(result, ["handoff"]):
			cue("scan" if data else "glass", _hit.point)
			var receipt := Journal.t("Reading sent to Fenlo." if data else "Sample delivered to Fenlo.")
			var onward := Fenlo.next_stop(h.day.pilot.course)
			h.notify(receipt if onward.is_empty() else receipt + " " + onward)
	else:
		_sync()


func rehearse() -> bool:
	if not active("lab") or not h.day.pilot.course.completed("handoff"):
		return false
	_stop_scan()
	_replay = isle.lab.rehearse(true)
	_lifted = false
	if _replay:
		_quiet = ""
		tell("Practice glass stays in the lab.")
	return _replay


func _gap(measurement: Dictionary) -> String:
	return Journal.t("Gap · %.1f mm") % (float(measurement.separation) * 1000.)


func _readout(key: String) -> String:
	if _show_reading > 0.:
		return _reading
	if key == "light":
		return Journal.t("Follow the wire down.")
	if key == "distortion" and _focus.get("measurement", {}).get("resolved", false):
		return _gap(_focus.measurement)
	if key == "loose" and not _replay and h.day.pilot.course.completed("handoff"):
		return Journal.t("The loose glass has no current.")
	if _known(key):
		return Journal.t("Lamp feed · leave connected" if key == "lamp" else "Loose glass · safe to take")
	return Journal.t("Glass under test") if key != "distortion" else Journal.t("Reference slit")


func _read(hit: Dictionary, dt: float, duration: float) -> float:
	var k = h.kit
	var result: Dictionary = isle.lab.scan(hit, dt, h.day.pilot.gear.current().sku, duration)
	if not result.ok:
		k.held = false
		if result.reason == "follow_feed":
			_reading = Journal.t("Follow the wire down.")
			_show_reading = 1.5
		return 0.
	if not result.complete:
		return result.progress
	k.held = false
	var accepted: bool = result.id == "distortion" or publish(result, ["scan", "source"])
	if accepted:
		cue("glass" if result.feed else "scan", hit.point)
		_reading = _gap(result.measurement) if result.id == "distortion" else _readout(result.id)
		_show_reading = 2.
		if hit.item != "" and not h.day.pilot.course.examined(hit.item):
			h.day.pilot.visit("lab", hit.item)
	return 1. if accepted else 0.


# FieldKit owns held/released and the one SDK hand. Its existing wildlife
# counter, survey registry and crew rescan must not also handle this ray.
# A workbench reading shares the field tool's progress bar, but never
# claims a target from the field notebook. This frame must still own it.
func scanning() -> bool:
	return room == "lab" and _last_scan >= 0 and _last_scan == _last_tick \
			and not _scanner.is_empty() and _scanner == _hit.get("id")


func scanner(dt: float) -> bool:
	if room != "lab" or _hit.get("id") not in READABLE or not active("lab") or not held("scanner", 1):
		return false
	var frame := Engine.get_physics_frames()
	if frame != _last_tick or _last_scan == frame:
		return true
	_last_scan = frame
	var k = h.kit
	var key: String = _hit.id
	if _scanner != key:
		_scanner = key
		k.progress = 0.
		k.locked = ""
		if k.finger_scan != "":
			k.held = false
			k.finger_scan = ""
		k.current_mark = Vector2.INF
		k.current_action = ""
		k.current_warning = false
		k.weather_icon = ""
		k.animal_focus = null
		k.signs.clear()
		k.readout.offset_left = -180
		k.queue_redraw()
	var finger := _scan_key(key)
	if _finger != "" and not h.prompts.holding(_finger):
		k.held = false
		_finger = ""
	if _finger == "" and h.prompts.holding(finger) and not k.held:
		if h.walker.equipment.use_item():
			_finger = finger
	var duration: float = 1.10 if "scanner" in h.flight.avionics.installed else k.SCAN_SECONDS
	var fraction := 0.
	if k.held:
		if k.progress == 0.:
			h.walker.react("concentrate")
		_show_reading = 0.
		fraction = _read(_hit, dt, duration)
	elif k.progress > 0.:
		isle.lab.cancel()
	k.progress = fraction * duration if k.held else 0.
	h.walker.sight.level = fraction
	k.readout.text = (Journal.t("Reading · %d%%") % roundi(fraction * 100.)) if k.held else _readout(key)
	var percent := roundi(fraction * 100.)
	if not k.reticle or k.display_progress != percent:
		k.reticle = true
		k.display_progress = percent
		k.queue_redraw()
	return true


func _scan_key(key: String) -> String:
	return PREFIX + key + "/read/" + str(_serial)


func prompt(id: String) -> bool:
	if not id.begins_with(PREFIX) or id != station():
		return false
	if _showing():
		h.prompts.show_focus(id, caption(id), "field_interact")
		return true
	var mode := _mode()
	if room == "lab" and held("scanner", 1) and (mode == "read" or h.kit.held and _hit.id in READABLE):
		h.prompts.show_focus(_scan_key(_hit.id), Journal.t("Hold to scan"), "tool_primary", true)
	elif mode == "prism" and h.day.pilot.gear.current().get("sku") == "prism":
		h.prompts.show_focus(id, caption(id), "tool_primary")
	else:
		h.prompts.show_focus(id, caption(id), "field_interact")
	return true


func dialogue(id: String, chat: Dictionary, speaker: Node3D) -> void:
	tutor.dialogue(self, id, chat, speaker)


func _showing() -> bool:
	return is_instance_valid(_demo)


func _end_demo() -> void:
	if _showing():
		if _demo.is_current() and is_instance_valid(_previous) and _previous.is_inside_tree():
			_previous.make_current()
		_demo.queue_free()
		if isle and is_instance_valid(isle.origin):
			isle.lab.cancel()
	_demo = null
	_previous = null
	_demo_left = 0.


func demonstrate(id: String) -> bool:
	var key: String = Lab.LESSONS.get(id, id)
	var place := "lab" if key == "lab" or key in Lab.Bench.ITEMS else "magic"
	if not active(place) or (place == "magic" and not h.day.pilot.course.graduated) \
			or water.busy() or not h.walker.camera.is_current():
		return false
	if key == "loose" and h.day.pilot.course.completed("collect") and not _replay:
		id = "lamp"
	_stop_scan()
	_stop_charge()
	water.stop(self)
	var shot: Dictionary = isle.lab.demo(id)
	if shot.is_empty():
		return false
	h.kit.cancel_use()
	_request = {}
	_hit = {}
	_previous = h.walker.camera
	_demo_from = h.walker.global_position
	_demo = Camera3D.new()
	_demo.near = .035
	_demo.fov = shot.fov
	_demo.cull_mask = _previous.cull_mask
	_demo.environment = _previous.environment
	_demo.attributes = _previous.attributes
	_demo.far = _previous.far
	isle.origin.add_child(_demo)
	_demo.transform = Transform3D(Basis.IDENTITY, shot.eye).looking_at(shot.look)
	_demo.make_current()
	_demo_left = 3.2
	cue("glass" if place == "lab" else "field", shot.look)
	return true


func handle(event: InputEvent) -> bool:
	if room == "" or not isle or not _same():
		return false
	if event.is_action_pressed("pause_ship"):
		suspend()
		return false
	if not _free():
		return false
	if _scanner != "" and _finger == "" and h.kit.held and event.is_action_released("field_use"):
		isle.lab.cancel()
		_stop_scan()
	var back := event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel")
	if _showing():
		if back or event.is_action_pressed("field_interact") or event.is_action_pressed("interact") \
				or event.is_action_pressed("field_use") or event.is_action_pressed("ui_accept") \
				or event is InputEventScreenTouch and event.pressed:
			_end_demo()
			return true
		if event.is_action_pressed("field_swap") or event.is_action_pressed("quick_ship"):
			_end_demo()
			return true
		return false
	if back and (water.flowing or _replay or _charge_target != "" or water.practice \
			or _scanner != "" and h.kit.held or not _request.is_empty() or water.busy()):
		suspend()
		return true
	return false


func can_prism() -> bool:
	# Stable while the hand changes. Only the shot itself needs the Prism
	# drawn. Switching to the wand must keep the same Action and mark alive.
	if not _same() or not _at("magic") or _showing() or water.practice:
		return false
	var p = h.day.pilot
	return p.course.completed("effect") and wand_available() \
			and isle.origin.to_local(h.walker.global_position).distance_to(isle.bench.points.node) < 5.5


func aiming_prism() -> bool:
	return _hit.get("id") == "node" and can_prism() and active("magic") \
			and h.day.pilot.gear.current().get("sku") == "prism"


func aiming_wand() -> bool:
	return _hit.get("id") in ["basin", "node"] and active("magic") and held("wand", h.kit.WAND)


func sight(camera: Transform3D) -> Vector3:
	if not can_prism() or not active("magic") or h.day.pilot.gear.current().get("sku") != "prism" \
			or not h.walker.camera.get_camera_transform().is_equal_approx(camera):
		return Vector3.INF
	var hit := aim(6.)
	return isle.origin.to_global(hit.point) if hit.get("id") == "node" else Vector3.INF


func prism_paid(action: Lab.Action, event: Dictionary, before_energy: float) -> bool:
	return water.paid(self, action, event, before_energy)


func strike(action: Lab.Action, event: Dictionary, a: Vector3, b: Vector3) -> Dictionary:
	return water.strike(self, action, event, a, b)


func release_cast() -> bool:
	if _showing():
		return true
	var target_id := _charge_target
	_charge_target = ""
	if target_id != "" and _hit.get("id") != target_id:
		return true
	if room != "magic" or _hit.is_empty():
		return false
	return water.practice or water.request(self, _hit.id)


func _lab_hint(ribbon) -> bool:
	var c = h.day.pilot.course
	if not _replay and c.completed("handoff"):
		return false
	var target_id: String = _hit.get("id", "")
	var key := ""
	var line := ""
	var explanation := ""
	if not c.completed("scan"):
		var state := Fenlo.scanner(h.day.pilot.gear)
		if state != "ready":
			ribbon._hint("", Fenlo.directions(h.day.pilot, state), "")
			return true
		# Both unknown panes get the same prompt, in either order.
		line = Journal.t("Scan the glass on the shared bench.")
		explanation = Journal.t("One piece powers the lamp. Look for a reading with no current.")
		if target_id in ["loose", "lamp"] and not _known(target_id):
			if held("scanner", 1):
				key = h.prompts.glyph("tool_primary")
				line = Journal.t("Hold to scan")
			else:
				key = h.prompts.action_symbol()
				line = Journal.t("Equip scanner")
	else:
		explanation = Journal.t("The tray is at the front of the bench. A reading takes no bag space.")
		if target_id == "tray":
			if _hit.distance > Lab.REACH:
				line = Journal.t("Move closer")
			else:
				key = h.prompts.action_symbol()
				line = Journal.t("Use sample tray")
		elif _has_sample():
			line = Journal.t("Use Fenlo’s tray to send the reading or return the glass.")
		elif not _replay and c.completed("collect"):
			line = Journal.t("Send the reading at the tray.")
		else:
			line = Journal.t("Send the reading at the tray or take the loose glass.")
	ribbon._hint(key, line, explanation)
	return true


func hint(ribbon) -> bool:
	if room == "" or not _same() or not _free() or not _at(room):
		return false
	if _showing():
		ribbon._hint(h.prompts.action_symbol(), Journal.t("End demonstration"), "")
		return true
	if _quiet == room and (room != "lab" or _hit.is_empty()):
		return false
	if room == "lab":
		return _lab_hint(ribbon)
	var c = h.day.pilot.course
	var step := ""
	var key := ""
	var line := ""
	if c.graduated and c.completed("guide"):
		var page: Dictionary = c.magic_step()
		step = page.get("id", "")
		if step in ["channel", "release"] or water.practice:
			step = "release" if water.flowing else "channel"
			if _hit.get("id") != "basin":
				line = "Aim at the water"
			elif _hit.distance > Lab.REACH:
				line = "Move closer"
			elif not water.flowing and h.walker.vitals.mana <= Water.DROP:
				line = "Let mana recover. Leave a little in reserve."
		elif step == "effect":
			line = "Aim at the water" if held("wand", h.kit.WAND) else "Equip wand"
		elif step == "weave":
			if not water.marked():
				line = "Mark the plate with Prism"
			elif not held("wand", h.kit.WAND):
				line = "Equip wand"
			elif not water.arc_ready(h.kit):
				line = "Choose Arc with Flow or Link."
			elif _hit.get("id") == "node":
				line = caption(station())
	if step == "":
		return false
	var page: Dictionary = c.lesson(step)
	var id := station()
	if id != "" and key == "" and not _hit.is_empty():
		var mode := _mode()
		if mode in ["flow", "stop", "charge", "cast", "wand", "tune"]:
			key = h.prompts.action_symbol()
		if mode in ["flow", "stop"] and step in ["channel", "release"]:
			line = caption(id)
	ribbon._hint(key, Journal.t(line) if line != "" else page.hint, page.explanation)
	return true
