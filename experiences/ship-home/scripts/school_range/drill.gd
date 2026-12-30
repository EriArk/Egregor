# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local, physical evidence only. Ownership and durable, idempotent acceptance
## stay in Day.note. The course may be replaced by every successful note.
const Loadout = preload("../armory/loadout.gd")
const Lessons = preload("lessons.gd")
const Comparison = preload("comparison.gd")
const Layout = preload("../practice_art/layout.gd")
const Contact = preload("../practice_art/contact.gd")
const Work = preload("../practice_art/service_targets.gd")
const BOOM = preload("../practice_art/ring.gd")
const Sparring = preload("../practice_art/sparring.gd")
const STEEL := ["sword","sabre","rapier","katana","greatsword","twins","daggers"]
const GUN := ["pistol","revolver","smg","carbine","rifle","shotgun","lmg","marksman","sniper"]
# Loadout puts the first ranged weapon at 0 and the first melee at 2.
# Keep every row in the actual order of the wheel. No mutation on preview.
const RACKS := [
	["carbine","revolver","sword","sabre","rapier","katana","pistol","bow"],
	["shotgun","smg","greatsword","hammer","axe","rifle","lmg","crossbow"],
	["pulse","prism","twins","daggers","gauntlets","shield","bracers","needle"],
	["marksman","sniper","spear","halberd","glaive","staff","scythe","rail"],
	["plasma","beam","whip","chain","chakram","gravity","ion","experimental"]
]

var page := 0
var comparison: Comparison
var carbine_only := false
var _pilot: WeakRef
var _kit: Loadout
var _ticket := -1
var _prior_slot := 0
var _expected := ""
# The contact chain is evidence for this loan only. Store instance IDs,
# since two items from one manufacturer are not interchangeable here.
var _presented := ""
var _gun_hit := ""
var _blade_from := ""
var _return_to := ""
var _pending := {}
var _spar := false
var _answered := false
var _save_failed := false
var _isle
var _place := ""
var _work

# Page 5 is the optional comparison. The belt keeps one identity on both
# practice grounds even when that page is not available.
const PERSONAL := 6


static func first_slot(at: String) -> int:
	return 2 if at == "ring" else 0


static func personal_available(world, gear: Loadout) -> bool:
	if not gear or not Comparison.Duty.current(world):
		return false
	var pilot = world.captain_duty.get_ref()
	return pilot and pilot.get("gear") == gear and pilot.actor == gear.snapshot().get("owner") \
			and pilot.course and pilot.course.graduated


static func place(feet: Vector3) -> String:
	if not feet.is_finite() or feet.y < 2.85 or feet.y > 5.55:
		return ""
	# Allow walking to the imprint with the loan, never firing from there.
	for key: String in ["ring","range"]:
		var box: AABB = Layout.BOUNDS[key]
		if box.has_point(Vector3(feet.x,box.position.y+.1,feet.z)):
			return key
	return ""


static func on_mat(feet: Vector3) -> bool:
	var p: Vector3 = feet-Layout.POINTS.guard
	return p.is_finite() and absf(p.z) <= 3.54 and absf(p.y) <= 1.34 \
			and p.x >= -3.35 and p.x <= 3.4


static func station_at(at: String, feet: Vector3) -> bool:
	if at == "range":
		return Contact.at_line(feet)
	return at == "ring" and on_mat(feet) and absf(feet.y-Layout.POINTS.guard.y) <= .14


# The desk, a route pin and a wheel ticket can all outlive the visit.
# Resolve the current local pilot and the actual island again at use time.
static func _local(day, gear: Loadout, isle, at: String) -> bool:
	if not day or not day.ready() or not day.ashore() or not isle or day.grounds() != isle \
			or not isle.ready or not is_instance_valid(isle.origin):
		return false
	var h = day.h
	var p = day.pilot
	return h.store.pilot == p and p.gear == gear and h.store.writable and p.profile == h.profile \
			and h.store.owner == p.profile and p.world and p.world == h.flight.avionics.world \
			and not h.crew.bridge.guest and h.crew.seat == 0 and not h.flight.remote_helm \
			and not h.paused and not h.suspended_for_focus and not h.closing and not h.transit_locked \
			and h.walker.avatar_owner in ["",p.profile] and Lessons.admits(p.course,at)


# Guidance only. The outer edge of the old one-metre marker can be just
# beyond the cuff. Sparring.tick still owns the actual swept contact.
static func at_guard(feet: Vector3) -> bool:
	if not on_mat(feet) or feet.distance_to(Layout.POINTS.guard) > 1.:
		return false
	var radius := (feet-BOOM.PIVOT).slide(Vector3.UP).length()
	return radius >= BOOM.INNER-Sparring.CONTACT and radius <= BOOM.OUTER+Sparring.CONTACT


func owns(gear: Loadout) -> bool:
	return _kit != null and _kit == gear and _ticket == gear.session() and gear.in_range()


func invalidated(gear: Loadout) -> bool:
	return _kit != null and not owns(gear)


func here(gear: Loadout, isle, at: String) -> bool:
	return owns(gear) and isle != null and isle == _isle and _place == at


func exhausted() -> bool:
	if not carbine_only or not owns(_kit):
		return false
	var gun := _kit.current()
	return gun.sku == "carbine" and gun.source == "loan" and gun.ammo == 0 and gun.reserve == 0


# The first rack initially has only its first slot. On an explicit switch
# keep that exact loan (including reserve, wear and heat). Loadout starts
# a new ticket for the expanded belt. No personal entries are copied.
func _complete_rack(index: int) -> bool:
	if not carbine_only or not owns(_kit) or index <= 0 or index >= RACKS[0].size():
		return false
	var slots := _kit.slots()
	var gun := _kit.current()
	if gun.id != slots[0] or gun.sku != "carbine" or gun.source != "loan" or slots.count("") != 7:
		return false
	var stock := _kit._stock().duplicate()
	for i in range(1,RACKS[0].size()):
		var id := _kit._loan_id(i)
		slots[i] = id
		stock[id] = _kit._new_item(id,RACKS[0][i],"loan")
	if not _kit._start_range(slots,stock,gun.id):
		return false
	_ticket = _kit.session()
	carbine_only = false
	_kit.select_slot(index)
	expect()
	return true


func borrow(gear: Loadout, isle, at: String, row: int, index: int, prior_slot: int, world = null, day = null) -> bool:
	if not gear or not isle or at not in ["ring","range"] or row < 0 or row > PERSONAL:
		return false
	if not _local(day,gear,isle,at) or day.pilot.world != world \
			or day.pilot.actor != gear.snapshot().get("owner") or not day.h.walker.is_on_floor() \
			or not station_at(at,isle.origin.to_local(day.h.walker.global_position)):
		return false
	var first := Lessons.phase(day.pilot.course) == "shot"
	if first and (row != 0 or index != 0 or (gear.in_range() and not exhausted())):
		return false
	var trial := row == RACKS.size()
	var personal := row == PERSONAL
	if personal and not personal_available(world, gear):
		return false
	var models: Array = gear.practice_rack() if personal else (Comparison.RACK if trial else RACKS[row])
	if index < 0 or index >= models.size() or models[index] == "":
		return false
	# A locked preview, stale selection or different captain cannot replace
	# even an ordinary loan. All checks precede surrender of the old set.
	if trial and (at != "range" or not day.pilot.course.graduated or not Comparison.available(world, gear)):
		return false
	if gear.in_range():
		if not here(gear,isle,at) or not _pilot or _pilot.get_ref() != day.pilot:
			return false
		if page == row and not first:
			# Ordinary changes on a full rack use select_slot, never reissue.
			return _complete_rack(index)
		stop()
		_end_work()
		gear.end_range()
	else:
		_prior_slot = prior_slot
	comparison = null
	if first:
		# No hidden blade in the quick slot or other models on the belt.
		models = ["carbine"]
	var issued := gear.begin_practice_rack(index) if personal else (
			gear._begin_range(models, Comparison.fittings()) if trial else gear.begin_range(models))
	if not issued:
		return false
	_kit = gear
	_pilot = weakref(day.pilot)
	carbine_only = first
	_ticket = gear.session()
	_isle = isle
	_place = at
	page = row
	if trial:
		comparison = Comparison.new(gear.slots())
		gear.select_slot(index ^ 1)
	if not personal and (trial or index != 0):
		gear.select_slot(index)
	_presented = ""
	expect()
	return true


# Workstations share the selected rack. They never issue a grade or open
# a second scoring path for the measured comparison.
func start_work(action) -> bool:
	if not owns(_kit) or carbine_only or comparison or not action or action.training_kit() != _kit:
		return false
	if not _isle.practice.start_work(action):
		return false
	_work = _isle.practice
	return true


func station() -> Work:
	return _work.service if _work and owns(_kit) and _work.service.belongs(_kit,_ticket) else null


func _end_work() -> void:
	if _work:
		_work.end_work(_kit,_ticket)
		_work = null


func operate(day, feet: Vector3, action, e: Dictionary, hit: Dictionary) -> Dictionary:
	if not _work or comparison or not _live(day,feet) or _work != _isle.practice \
			or not _work.service.belongs(_kit,_ticket) or not Work.at(hit.get("id",""),feet) \
			or _place != ("ring" if hit.id == "service_handle" else "range"):
		return {"ok":false,"reason":"denied"}
	return _work.work(action,e,hit)


func stop() -> void:
	_pending = {}
	_answered = false
	_save_failed = false
	_expected = ""
	_presented = ""
	_gun_hit = ""
	_blade_from = ""
	_return_to = ""
	if _spar and _isle and _isle.ready and is_instance_valid(_isle.origin):
		_isle.practice.spar(false)
	_spar = false


func leave() -> int:
	stop()
	_end_work()
	comparison = null
	var restore := -1
	if owns(_kit):
		_kit.end_range()
		restore = _prior_slot
	_kit = null
	_pilot = null
	carbine_only = false
	_isle = null
	_place = ""
	_ticket = -1
	page = 0
	return restore


func expect() -> void:
	if owns(_kit):
		_expected = _kit.hand()


func _live(day, feet: Vector3) -> bool:
	return day and owns(_kit) and _pilot and _pilot.get_ref() == day.pilot and place(feet) == _place \
			and _local(day,_kit,_isle,_place) \
			and feet.is_equal_approx(_isle.origin.to_local(day.h.walker.global_position))


func fired(day, feet: Vector3, e: Dictionary) -> void:
	if not _live(day, feet) or e.id != _kit.hand():
		return
	_gun_hit = ""
	if comparison and Comparison.at_mark(feet):
		comparison.fired(e)


func at_pad() -> bool:
	return not _gun_hit.is_empty() and owns(_kit) and _presented == _kit.hand()


func can_cut() -> bool:
	return not _blade_from.is_empty() and owns(_kit) and _presented == _kit.hand()


func can_return() -> bool:
	return not _return_to.is_empty() and owns(_kit) and _presented == _kit.hand()


static func _gripped(item: Dictionary, actual: Dictionary) -> bool:
	return item.source == "loan" and actual.get("sku","") == item.sku \
			and actual.get("raise_weight",0.) >= .999 and actual.get("grip") is Transform3D \
			and actual.grip.is_finite()


# Only the physical callers below supply proof. Re-read the current course
# after every note, including when one stroke also completed a transition.
func _note(day, event: String, proof: String) -> bool:
	var course = day.pilot.course
	if course.recorded(event) or not course.available(event):
		return false
	if day.note(event,_place,proof):
		return true
	if not day.pilot.course.recorded(event) and day.pilot.course.available(event):
		_save_failed = true
	return false


func take_save_failure() -> bool:
	var failed := _save_failed
	_save_failed = false
	return failed


# A selection is not evidence of a draw. The optional transition also
# requires the edge to meet the pad before bringing the same gun back.
func raised(day, feet: Vector3, actual: Dictionary) -> bool:
	if _expected.is_empty() or not _live(day,feet) or _kit.hand() != _expected:
		return false
	var item := _kit.current()
	if not _gripped(item,actual):
		return false
	# Drawing during a visit, or while still above the mat, cannot stand
	# in for taking a lesson at the marked station.
	if Lessons.teaching(day.pilot.course,_place) and (not station_at(_place,feet) or not day.h.walker.is_on_floor()):
		return false
	_expected = ""
	var previous := _presented
	_presented = item.id
	if previous == _presented:
		return true
	var was_gun: bool = _kit.item(previous).get("sku","") in GUN
	var ready_to_cut := was_gun and ((_place == "ring" and on_mat(feet)) \
			or (_place == "range" and previous == _gun_hit and Contact.at_pivot(feet)))
	var returned: bool = _return_to == item.id
	_blade_from = ""
	_return_to = ""
	_gun_hit = ""
	if item.sku in STEEL:
		if _place == "ring" and not day.pilot.course.completed("blade") and not _note(day,"blade","steel_drawn"):
			_presented = ""
			return false
		if ready_to_cut and day.pilot.course.completed("firearm"):
			_blade_from = previous
	elif item.sku in GUN:
		if _place == "range" and not day.pilot.course.completed("firearm") and not _note(day,"firearm","gun_drawn"):
			_presented = ""
			return false
		if returned and day.pilot.course.completed("close"):
			_note(day,"switch_back","blade_to_gun")
	return true


func loaded(day, feet: Vector3, e: Dictionary, before: Dictionary) -> bool:
	if e.kind != "reload" or e.zone != "range" or e.sku not in GUN or _place != "range" \
			or not _live(day,feet) or not Contact.at_line(feet) or not day.h.walker.is_on_floor() \
			or e.id != _kit.hand() or e.id != _presented or before.get("id") != e.id \
			or before.get("source") != "loan" or before.get("ammo_source") != "range":
		return false
	var after := _kit.current()
	if after.source != "loan" or after.ammo_source != "range" or before.sku != e.sku or after.sku != e.sku \
			or after.ammo != e.ammo or after.ammo <= before.ammo \
			or before.reserve-after.reserve != after.ammo-before.ammo:
		return false
	return _note(day,"reload","rounds_loaded")


# Called only with the matching Action.contact result. The painted face,
# the serial of the swing and the exact borrowed instance must all agree.
func landed(day, feet: Vector3, e: Dictionary, result: Dictionary, hit: Dictionary) -> bool:
	if not result.get("ok",false) or not _live(day,feet) or e.zone != "range" \
			or result.instance != e.id or result.sku != e.sku or result.swing != e.swing \
			or e.get("token",0) <= 0 or not result.get("training",false):
		return false
	var item := _kit.item(e.id)
	if item.get("source") != "loan" or item.sku != e.sku:
		return false
	var target: String = result.id
	var plate: bool = _place == "range" and e.kind in ["shot","flight"] and Contact.at_line(feet) \
			and target in ["plate_near","plate_mid","plate_far"]
	var dummy := _place == "ring" and on_mat(feet) and target == "dummy"
	var pivot: bool = _place == "range" and Contact.at_pivot(feet) and target == "pivot" \
			and e.kind == "sweep" and e.sku in STEEL and not comparison
	if not (plate or dummy or pivot) or hit.get("swing",-1) != e.swing or hit.get("instance","") != e.id \
			or not _isle.practice.shot(result,hit):
		return false
	if comparison:
		comparison.landed(e, target)
	elif plate and e.sku in GUN and result.power > 0.:
		if target == "plate_near" and e.id == _kit.hand() and e.id == _presented and Contact.at_pivot(feet):
			_gun_hit = e.id
		if result.aiming and e.aiming and e.id == _presented and day.h.walker.is_on_floor():
			_note(day,"aim_hit","aimed_target")
	elif (dummy or pivot) and e.kind == "sweep" and e.sku in STEEL and result.power > 0.:
		if dummy and _note(day,"strike","dummy_hit") and Lessons.phase(day.pilot.course) == "guard":
			# Start the first wind-up only after the real cut has saved.
			spar(true)
		if e.id == _presented and can_cut():
			if day.pilot.course.completed("close") or _note(day,"close","gun_to_blade"):
				_return_to = _blade_from
			_blade_from = ""
	return true


func awaiting_blow() -> bool:
	return _spar and not _answered and owns(_kit)


func _may_spar() -> bool:
	if not owns(_kit) or not _pilot or _place != "ring":
		return false
	var p = _pilot.get_ref()
	return p and p.gear == _kit and p.active() and (p.course.graduated or p.course.completed("strike"))


func spar(enabled: bool) -> void:
	enabled = enabled and _may_spar()
	_answered = false
	if not enabled:
		_pending = {}
	if _isle and _isle.ready and is_instance_valid(_isle.origin) and _place == "ring":
		_spar = enabled
		# The boom also disables itself if the pilot moves away.
		_isle.practice.spar(_spar)


func receive(blow: Dictionary) -> void:
	if not awaiting_blow() or not _may_spar() or blow.is_empty():
		return
	var frame := Engine.get_physics_frames()
	if _pending.get("frame") == frame:
		return
	_pending = {"blow":blow.duplicate(),"frame":frame,"id":_kit.hand()}


static func angle(forward: Vector3, up: Vector3, offset: Vector3) -> float:
	var face := forward.slide(up)
	var toward := offset.slide(up)
	if face.is_zero_approx() or toward.is_zero_approx():
		return 180.
	return rad_to_deg(face.angle_to(toward))


func defend(day, action, feet: Vector3, forward: Vector3, actual: Dictionary) -> Dictionary:
	if _pending.is_empty():
		return {}
	var sample := _pending
	_pending = {}
	if not awaiting_blow() or not _may_spar() or not on_mat(feet) or not _live(day,feet) \
			or sample.frame != Engine.get_physics_frames() or sample.id != _kit.hand() \
			or action.training_kit() != _kit or not _gripped(_kit.current(),actual):
		return {}
	var blow: Dictionary = sample.blow
	if not blow.get("position") is Vector3 or not blow.get("origin") is Vector3 \
			or not blow.position.is_finite() or not blow.origin.is_finite() \
			or not is_equal_approx(blow.get("power",0.),12.) \
			or not blow.origin.is_equal_approx(BOOM.PIVOT-Vector3.UP*Sparring.CUFF_Y):
		return {}
	var local: Vector3 = _isle.origin.global_basis.inverse()*forward
	var r: Dictionary = action.defend(angle(local,Vector3.UP,blow.origin-feet),blow.power)
	# reply is single-use and only open for the tick on which the cuff hit.
	if not _isle.practice.reply(r):
		return {"ok":false,"reason":r.get("reason","timing")}
	_answered = true
	var sku: String = _kit.current().sku
	if r.reaction == "evade":
		_note(day,"evade","blow_evaded")
	elif sku in STEEL or sku in ["shield","bracers"]:
		if r.reaction == "parry":
			_note(day,"parry","blow_deflected")
		elif r.reaction == "block":
			_note(day,"block","blow_stopped")
	r.position = _isle.origin.to_global(blow.position)
	return r
