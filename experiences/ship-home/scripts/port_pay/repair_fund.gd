# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One dock job per world. Only the payer is debited here. The workshop
## owns the captain's matching credit, the couplings and the home save.
const R = preload("../egregore_regions.gd")
const Fund = preload("../haul/transport_fund.gd")
const WORK := "dock-rig"
const LEASE := &"dock_rig_lease"
const NONE := -2
const AUTHORITY := -1

var _world
var _fund: Fund
var _claim := {}
var _wage := 0
var _before := {}


static func _source(w, site: int, wage: int) -> int:
	if wage <= 0 or site not in R.PORT_CONTACT or not w is Object or w.has_meta(LEASE) \
			or not w.get("authority") is Fund or not w.get("ports") is Dictionary \
			or not w.ports.get(str(site)) is Dictionary:
		return NONE
	var fund: Fund = w.authority
	# A busy key is never a reason to fall back, even on an empty fund.
	if fund.reservation(WORK) >= 0:
		return NONE
	if fund.can_hold(WORK, wage):
		return AUTHORITY
	if not w.has_method("new_work_budget") or not w.has_method("available_credits"):
		return NONE
	if w.new_work_budget(site) >= wage:
		return site
	var gate: int = R.GATE_CONTACT[R.CONTACTS[site].sector]
	if gate != site and w.ports.has(str(gate)) and w.new_work_budget(gate) >= wage:
		return gate
	# Only participating stations can sponsor another port. Prefer the
	# largest free budget, breaking ties in stable catalogue order.
	var payer := NONE
	var best := wage - 1
	for other: int in R.PORT_CONTACT:
		if other == site or other == gate or R.CONTACTS[other].kind != "station" or not w.ports.has(str(other)):
			continue
		var free: int = w.new_work_budget(other)
		if free > best:
			best = free
			payer = other
	return payer


static func available(w, site: int, wage: int) -> bool:
	return _source(w, site, wage) != NONE


static func held(w, site: int) -> int:
	if site < 0 or not w.has_meta(LEASE):
		return 0
	var claim: Dictionary = w.get_meta(LEASE)
	return claim.due if claim.payer == site and is_same(claim.till, w.ports.get(str(site))) else 0


func begin(w, site: int, wage: int) -> bool:
	if _world != null:
		return false
	var payer := _source(w, site, wage)
	if payer == NONE:
		return false
	var fund: Fund = w.authority
	var free := 0
	if payer == AUTHORITY:
		if not fund.hold(WORK, wage):
			return false
	else:
		free = w.available_credits(payer)
		# A zero ceiling keeps the native key exclusive without reserving
		# anything from transport. Only the port owes this wage.
		if not fund.exchange_hold(WORK, -1, 0):
			return false
	_world = w
	_fund = fund
	_wage = wage
	_claim = {"site": site, "port": w.ports[str(site)], "payer": payer,
			"till": w.ports.get(str(payer)), "due": wage}
	w.set_meta(LEASE, _claim)
	# A partial adapter without the director's deduction cannot promise pay.
	if payer >= 0 and (free < wage or w.available_credits(payer) != free - wage):
		release()
		return false
	return true


func current(w) -> bool:
	return w is Object and w == _world and w.authority == _fund and w.has_meta(LEASE) \
			and is_same(w.get_meta(LEASE), _claim) and is_same(w.ports.get(str(_claim.site)), _claim.port) \
			and _fund.reservation(WORK) == (_claim.due if _claim.payer == AUTHORITY else 0) \
			and (_claim.payer == AUTHORITY or is_same(w.ports.get(str(_claim.payer)), _claim.till))


func debit() -> bool:
	if not current(_world) or _claim.due == 0:
		return false
	if _claim.payer == AUTHORITY:
		_before = _fund.book.duplicate()
		if not _fund.pay_held(WORK, _wage):
			return false
		# pay_held restores the ceiling. Keep only the key during save.
		if not _fund.exchange_hold(WORK, _wage, 0):
			_fund.restore(_before)
			return false
	else:
		# Our wage is already excluded. All other invoices must still fit.
		if _world.available_credits(_claim.payer) < 0:
			return false
		_claim.till.credits -= _wage
	_claim.due = 0
	return true


func undo() -> void:
	if not current(_world) or _claim.due != 0:
		return
	if _claim.payer == AUTHORITY:
		_fund.restore(_before)
		_fund.exchange_hold(WORK, 0, _wage)
	else:
		_claim.till.credits += _wage
	_claim.due = _wage


func release() -> void:
	if _world == null:
		return
	if _world.has_meta(LEASE) and is_same(_world.get_meta(LEASE), _claim):
		_world.remove_meta(LEASE)
		_fund.release(WORK)
	_world = null
	_fund = null
	_claim = {}
	_before = {}


func _notification(what: int) -> void:
	# During PREDELETE this RefCounted cannot acquire another self reference.
	if what == NOTIFICATION_PREDELETE and _world != null and _world.has_meta(LEASE) \
			and is_same(_world.get_meta(LEASE), _claim):
		_world.remove_meta(LEASE)
		_fund.release(WORK)
