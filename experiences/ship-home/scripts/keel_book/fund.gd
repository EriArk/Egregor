# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold Isle, one authenticated local campaign. No scene, SDK, file or
## wallet. The caller commits the entire region and the personal proposals
## together, including the matching Course/Career and equipment snapshots.
const Audit = preload("audit.gd")
const Rules = Audit.R
const Pilot = Audit.Pilot
const Trade = Audit.Trade
const Lots = Audit.Lots
const Yard = Audit.Yard
const HOME := Rules.HOME
var _book: Dictionary = {}
var _guest := false
var _world_id := 0

func init_world(w) -> bool:
	if _guest or not _book.is_empty() or w.now != 0 or not w.ports.has(str(HOME)):
		return false
	var port: Dictionary = w.ports[str(HOME)]
	if port.credits != w.STATION_FLOAT or port.batches != 0 or port.batch_due != 0:
		return false
	if w.available_credits(HOME) < Rules.OPENING + Rules.SERVICE_FLOOR:
		return false
	var free: int = port.stock[Rules.COMPONENT] - w.reserved_exports(HOME, Rules.COMPONENT)
	if free < Rules.PIECES or w.goods_unit_price(Rules.COMPONENT, port.stock[Rules.COMPONENT]) != Rules.FOUNDING_PRICE:
		return false
	if Rules.maximum_support() + Yard.CREW_COST + 2 * Rules.FOUNDING_PRICE > Rules.OPENING:
		return false
	# A real withdrawal before free trading. Neither the protected part nor
	# these credits may be offered at the public counter a second time.
	port.stock[Rules.COMPONENT] -= Rules.PIECES
	port.credits -= Rules.OPENING
	_world_id = w.get_instance_id()
	_book = {"version": Rules.VERSION, "at": 0, "cash": Rules.OPENING,
		"pilot": Pilot.fresh(), "sales": Trade.fresh(), "alder": Lots.fresh(), "yard": Yard.fresh()}
	return true

# Optional early binding by the account owner. A guest never acquires this
# book. set_guest is a session guard and deliberately not part of the save.
func bind_owner(actor: String) -> bool:
	var id := Rules.uuid(actor)
	if _guest or _book.is_empty() or not Pilot.matches(_book.pilot, id):
		return false
	_book.pilot["id"] = id
	return true

func set_guest(value: bool) -> void:
	_guest = value

static func serial(actor: String) -> String:
	var id := Rules.uuid(actor)
	return "" if id.is_empty() else Rules.serial(id)

func snapshot() -> Dictionary:
	return Audit.snapshot(_book)

static func balance(data: Variant, now: int) -> int:
	return Audit.read(data, now).get("cash", -1)

static func fits(data: Variant, region: Dictionary) -> bool:
	return regional_balance(data, region) >= 0

# One validation pass for RegionDirector._verify after it checks its own rows.
static func regional_balance(data: Variant, region: Dictionary) -> int:
	if not Rules.whole(region.get("now")) or not region.get("ports") is Dictionary:
		return -1
	var book := Audit.read(data, region.now)
	if book.is_empty() or not region.ports.get(str(HOME)) is Dictionary or not Audit.fits(book, region):
		return -1
	return book.cash

func matches_personal(actor: String, course: Dictionary, career: Dictionary) -> bool:
	return not _guest and not _book.is_empty() and Pilot.agrees(_book.pilot, Rules.uuid(actor), course, career)

func restore(data: Variant) -> bool:
	if _guest or not data is Dictionary or not Rules.whole(data.get("at")):
		return false
	var candidate := Audit.read(data, data.at)
	if candidate.is_empty():
		return false
	if not _book.is_empty() and _book.pilot.id != "" and candidate.pilot.id != _book.pilot.id:
		return false
	_book = candidate
	return true

func _live(w) -> bool:
	return not _guest and not _book.is_empty() and w.now >= _book.at \
		and (_world_id == 0 or _world_id == w.get_instance_id())

func _record(w, changed: bool) -> bool:
	if changed:
		_world_id = w.get_instance_id()
		_book["at"] = w.now
	return changed

func grant(w, actor: String, action: String) -> bool:
	return _live(w) and _record(w, Pilot.grant(w, _book, Rules.uuid(actor), action))

func general(w, actor: String, target: int, operation_id: String) -> bool:
	return _live(w) and _record(w, Pilot.pay(w, _book, Rules.uuid(actor), target, operation_id))

func special(w, actor: String, career: String, level: int, effect: String, operation_id: String) -> bool:
	if not _live(w) or career.is_empty() or effect.is_empty():
		return false
	return _record(w, Pilot.pay(w, _book, Rules.uuid(actor), level, operation_id, career, effect))

func import_accepted(w, actor: String, data: Dictionary) -> bool:
	if not _live(w):
		return false
	var candidate := Pilot.accepted(_book.pilot, Rules.uuid(actor), data, w.now)
	if candidate.is_empty():
		return false
	if candidate.work.size() == Rules.ACTIONS.size() and _book.pilot.work.size() < candidate.work.size():
		if not Pilot.stamp_issue(w, candidate.id, candidate.work.back()):
			return false
	_book["pilot"] = candidate
	return _record(w, true)

# Keep the private address out of display(), receipts and subsequent acknowledgements.
func issue_echo(actor: String) -> Dictionary:
	if _guest or _book.is_empty() or _book.pilot.id != actor or _book.pilot.work.size() != Rules.ACTIONS.size():
		return {}
	var step: Dictionary = _book.pilot.work.back()
	if not step.has("echo"):
		return {}
	return {"at": step.at, "received": step.echo.received, "call": step.echo.call}

# Observers are called inside the successful operations, never on opening
# a menu, polling a report, loading a snapshot or replaying a lesson.
func freight(w, job: Dictionary) -> bool:
	return _live(w) and _record(w, Trade.freight(w, _book, job))

func handling(w, job: Dictionary, paid: int) -> bool:
	return _live(w) and _record(w, Trade.handling(w, _book, job, paid))

func packed(w) -> bool:
	return _live(w) and _record(w, Trade.packed(w, _book))

func alder_loaded(w, row: Dictionary, unit_price: int) -> bool:
	if not _live(w):
		return false
	if row.get("home") == Trade.LAB:
		return _record(w, Lots.loaded(w, _book.alder, row, unit_price))
	if row.get("home") != HOME:
		return false
	if row.get("good") == Rules.SAMPLE:
		if row.get("ready") != w.now or w.transit.loads.is_empty() or not is_same(w.transit.loads.back(), row):
			return false
		return _record(w, Lots.moved(_book.alder, "alder", row.leg, row.units))
	return _record(w, Trade.alder(w, _book, row, unit_price))

func alder_arrived(w, run: Dictionary, row: Dictionary) -> bool:
	return _live(w) and _record(w, Lots.arrived(w, _book.alder, run, row))

func withdraw(w, job: Dictionary) -> bool:
	if not _live(w) or job.get("source") != HOME or job.get("good") != Rules.SAMPLE:
		return false
	if job.get("phase") != "aboard" or not is_same(w.jobs.get(str(job.dest)), job):
		return false
	return _record(w, Lots.moved(_book.alder, str(job.dest), job.born, job.units))

func production(w, old_batches: int, old_due: int) -> bool:
	return _live(w) and _record(w, Yard.production(w, _book, old_batches, old_due))

func display(actor: String) -> Dictionary:
	var id := Rules.uuid(actor)
	if _guest or _book.is_empty() or not Pilot.matches(_book.pilot, id):
		return {}
	var p: Dictionary = _book.pilot
	var count: int = p.work.size()
	var issued := count == Rules.ACTIONS.size()
	var local: bool = count > 0 and not p.work[0].remote
	var sales: Dictionary = _book.sales
	var reserve := Yard.reserve(_book.yard)
	var available: bool = not local or not reserve.is_empty()
	var report := {"stage": Rules.STAGES[count], "serial": Rules.serial(id), "origin": HOME,
		"owner": "pilot" if issued else "yard", "booked": count > 0, "issued": issued,
		"work": Pilot.work(p), "material": Yard.material(p, _book.yard), "procedures": Pilot.procedures(p),
		"fund": {"opening": Rules.OPENING, "cash": _book.cash, "income": sales.income,
			"spent": Rules.OPENING + sales.income - _book.cash},
		"reserve": int(available), "shortage": int(not available), "reserve_act": reserve,
		"orders": sales.orders, "turnover": sales.turnover, "exports": sales.units,
		"sales": Trade.receipts(sales), "version": p.version, "batches": _book.yard.batches,
		"build_batch": _book.yard.reserve.number if _book.yard.reserve.has("allocation") else 0,
		"production": Lots.describe(_book.yard.run), "latest": Lots.describe(_book.yard.latest),
		"alder": _book.alder.duplicate(true)}
	if issued:
		report["act"] = {"serial": report.serial, "origin": HOME, "player_id": id,
			"tick": p.work.back().at, "remote": p.work.back().remote, "material": report.material.duplicate(true)}
	return report

# Preserve the job, tick and debit on each receipt. Only the component went
# to the other hull. Both reports are detached from the saved work records.
static func _paid_component(row: Dictionary, hull: Dictionary) -> void:
	row["component"] = hull.material.cost
	row["component_lot"] = hull.material.lot
	row["component_serial"] = hull.serial

func receipts(actor: String) -> Array:
	var view := display(actor)
	if view.is_empty():
		return []
	var rows: Array = view.sales
	var assigned: bool = _book.yard.reserve.has("allocation")
	for item: Dictionary in view.work:
		item["kind"] = "work"
		item["serial"] = view.serial
		if assigned and item.action == "reserve":
			_paid_component(item, view.reserve_act)
		rows.append(item)
	if not view.reserve_act.is_empty():
		if assigned:
			_paid_component(view.reserve_act, view)
		rows.append(view.reserve_act)
	rows.append_array(view.procedures)
	# Several steps can share a world tick. Keep their relative order.
	for i: int in rows.size():
		rows[i]["position"] = i
		rows[i]["delta"] = rows[i].credits if i < _book.sales.history.size() else -rows[i].credits
	rows.sort_custom(func(a, b): return a.tick > b.tick if a.tick != b.tick else a.position > b.position)
	for row: Dictionary in rows:
		row.erase("position")
	return rows
