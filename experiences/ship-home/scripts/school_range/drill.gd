# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local, physical evidence only. Ownership and durable, idempotent acceptance
## stay in Day.note. The course may be replaced by every successful note.
const Loadout = preload("../armory/loadout.gd")
const Comparison = preload("comparison.gd")
const Layout = preload("../practice_art/layout.gd")
const Contact = preload("../practice_art/contact.gd")
const BOOM = preload("../practice_art/ring.gd")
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
var _kit: Loadout
var _ticket := -1
var _prior_slot := 0
var _expected := ""
var _presented := ""
var _pending := {}
var _spar := false
var _isle
var _place := ""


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


func owns(gear: Loadout) -> bool:
	return _kit != null and _kit == gear and _ticket == gear.session() and gear.in_range()


func invalidated(gear: Loadout) -> bool:
	return _kit != null and not owns(gear)


func here(gear: Loadout, isle, at: String) -> bool:
	return owns(gear) and isle != null and isle == _isle and _place == at


func borrow(gear: Loadout, isle, at: String, row: int, index: int, prior_slot: int, world = null) -> bool:
	if not gear or not isle or at not in ["ring","range"] or row < 0 or row > RACKS.size():
		return false
	var trial := row == RACKS.size()
	var models: Array = Comparison.RACK if trial else RACKS[row]
	if index < 0 or index >= models.size():
		return false
	# A locked preview, stale selection or different captain cannot replace
	# even an ordinary loan. Six-argument calls only admit the original racks.
	if trial and (at != "range" or not Comparison.available(world, gear)):
		return false
	if gear.in_range():
		if not here(gear,isle,at):
			return false
		stop()
		gear.end_range()
	else:
		_prior_slot = prior_slot
	comparison = null
	var issued := gear._begin_range(models, Comparison.fittings()) if trial else gear.begin_range(models)
	if not issued:
		return false
	_kit = gear
	_ticket = gear.session()
	_isle = isle
	_place = at
	page = row
	if trial:
		comparison = Comparison.new(gear.slots())
		gear.select_slot(index ^ 1)
	if trial or index != 0:
		gear.select_slot(index)
	_presented = ""
	expect()
	return true


func stop() -> void:
	_pending = {}
	_expected = ""
	_presented = ""
	if _spar and _isle and _isle.ready and is_instance_valid(_isle.origin):
		_isle.practice.spar(false)
	_spar = false


func leave() -> int:
	stop()
	comparison = null
	var restore := -1
	if owns(_kit):
		_kit.end_range()
		restore = _prior_slot
	_kit = null
	_isle = null
	_place = ""
	_ticket = -1
	page = 0
	return restore


func expect() -> void:
	if owns(_kit):
		_expected = _kit.hand()


func _live(day, feet: Vector3) -> bool:
	return day.ready() and day.ashore() and here(day.pilot.gear,day.grounds(),place(feet))


func fired(day, feet: Vector3, e: Dictionary) -> void:
	if comparison and Comparison.at_mark(feet) and _live(day, feet) and e.id == _kit.hand():
		comparison.fired(e)


# One attempt for a deliberate draw, including the two halves of a real
# quick attack. Merely resuming after a menu never creates a transition.
func raised(day, feet: Vector3, actual: Dictionary) -> bool:
	if _expected.is_empty() or not _live(day,feet) or _kit.hand() != _expected:
		return false
	var item := _kit.current()
	if item.source != "loan" or actual.get("sku","") != item.sku \
			or actual.get("raise_weight",0.) < .999 or not actual.get("grip") is Transform3D \
			or not actual.grip.is_finite():
		return false
	_expected = ""
	var previous := _presented
	_presented = item.sku
	if item.sku in STEEL:
		if not day.pilot.course.completed("blade") and not day.note("blade",_place,"steel_drawn"):
			return false
		if previous in GUN and day.pilot.course.completed("firearm"):
			day.note("close",_place,"gun_to_blade")
	elif item.sku in GUN:
		if not day.pilot.course.completed("firearm") and not day.note("firearm",_place,"gun_drawn"):
			return false
		if previous in STEEL and day.pilot.course.completed("close"):
			day.note("switch_back",_place,"blade_to_gun")
	return true


func loaded(day, feet: Vector3, e: Dictionary, before: Dictionary) -> bool:
	if e.kind != "reload" or e.zone != "range" or e.sku not in GUN or _place != "range" \
			or not _live(day,feet) or not Contact.at_line(feet) or e.id != _kit.hand():
		return false
	var after := _kit.current()
	if e.id != before.id or after.source != "loan" or before.sku != e.sku or after.sku != e.sku \
			or after.ammo != e.ammo or after.ammo <= before.ammo \
			or before.reserve-after.reserve != after.ammo-before.ammo:
		return false
	return day.note("reload","range","rounds_loaded")


# Called only with the matching Action.contact result. The painted face,
# the serial of the swing and the exact borrowed instance must all agree.
func landed(day, feet: Vector3, e: Dictionary, result: Dictionary, hit: Dictionary) -> bool:
	if not result.get("ok",false) or not _live(day,feet) or e.zone != "range" \
			or result.instance != e.id or result.sku != e.sku or result.swing != e.swing \
			or _kit.item(e.id).get("source","") != "loan":
		return false
	var target: String = result.id
	var plate: bool = _place == "range" and e.kind in ["shot","flight"] and Contact.at_line(feet) \
			and target in ["plate_near","plate_mid","plate_far"]
	var dummy := _place == "ring" and on_mat(feet) and target == "dummy"
	if not (plate or dummy) or hit.get("swing",-1) != e.swing or hit.get("instance","") != e.id \
			or not _isle.practice.shot(result,hit):
		return false
	if comparison:
		comparison.landed(e, target)
	elif plate and result.aiming and e.sku in GUN and result.power > 0.:
		day.note("aim_hit","range","aimed_target")
	elif dummy and e.kind == "sweep" and e.sku in STEEL and result.power > 0.:
		day.note("strike","ring","dummy_hit")
	return true


func spar(enabled: bool) -> void:
	if not enabled:
		_pending = {}
	if _isle and _isle.ready and is_instance_valid(_isle.origin) and _place == "ring":
		_spar = enabled and owns(_kit)
		# The boom also disables itself if the pilot moves away.
		_isle.practice.spar(_spar)


func receive(blow: Dictionary) -> void:
	if not _spar or not _pending.is_empty() or not owns(_kit) or blow.is_empty():
		return
	_pending = {"blow":blow.duplicate(),"frame":Engine.get_physics_frames(),"id":_kit.hand()}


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
	if not _spar or _place != "ring" or not on_mat(feet) or not _live(day,feet) \
			or sample.frame != Engine.get_physics_frames() or sample.id != _kit.hand():
		return {}
	var blow: Dictionary = sample.blow
	if not blow.get("position") is Vector3 or not blow.get("origin") is Vector3 \
			or not blow.position.is_finite() or not blow.origin.is_finite() \
			or not is_equal_approx(blow.get("power",0.),12.) \
			or not blow.origin.is_equal_approx(BOOM.PIVOT-Vector3.UP*.804):
		return {}
	var local: Vector3 = _isle.origin.global_basis.inverse()*forward
	var r: Dictionary = action.defend(angle(local,Vector3.UP,blow.origin-feet),blow.power)
	# reply is single-use and only open for the tick on which the cuff hit.
	if not _isle.practice.reply(r):
		return {"ok":false,"reason":r.get("reason","timing")}
	var sku: String = _kit.current().sku
	if actual.get("sku","") != sku or actual.get("raise_weight",0.) < .999:
		return {}
	if r.reaction == "evade":
		day.note("evade","ring","blow_evaded")
	elif sku in STEEL or sku in ["shield","bracers"]:
		if r.reaction == "parry":
			day.note("parry","ring","blow_deflected")
		elif r.reaction == "block":
			day.note("block","ring","blow_stopped")
	r.position = _isle.origin.to_global(blow.position)
	return r
