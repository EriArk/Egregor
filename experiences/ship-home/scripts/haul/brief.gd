# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A job has a task and a reward. Accounting data remains on the signed lot.
const Proceeds=preload("proceeds.gd")
const Sheet = preload("sheet.gd")
var pc
var shown := {}
var changed := ""


func setup(computer):
	pc = computer


func reset():
	shown = {}
	changed = ""


# Notice a real change to the selected offer, never a new fuel estimate.
func sync(row: Dictionary):
	if pc.page not in [pc.BOARD, pc.WAREHOUSE, pc.SHARED_FREIGHT] or row.get("shipment", {}).get("stage") != 0:
		reset()
		return
	var lot: Dictionary = row.shipment
	var now := {"page": pc.page, "scope": pc.Quay._scope(pc), "id": row.id,
			"source": lot.source, "dest": lot.dest, "goods": lot.cargo, "units": lot.units, "fee": Proceeds.quote(pc, lot, row.get("haul_estimate", {}))}
	if shown == now:return
	changed = ""
	if shown.get("id") == now.id and shown.scope == now.scope and shown.page == now.page:
		changed = pc.Quay.t(pc, "Listing changed")
		if shown.fee != now.fee:changed += " · " + Sheet.cash(shown.fee) + " → " + Sheet.cash(now.fee)
	shown = now


func task(row: Dictionary) -> String:
	var lot: Dictionary = row.shipment
	var here: int = pc.freight_port()
	var src: String = pc.Quay.place(pc, lot.source)
	var dest: String = pc.Quay.place(pc, lot.dest)
	if here == lot.dest:return Sheet.label("Pick up the cargo at %s and bring it back here.") % src
	if here != lot.source:return Sheet.label("Collect at %s and deliver to %s.") % [src, dest]
	if not lot.get("requester", "").is_empty():
		return Sheet.label("Deliver to %s for %s.") % [dest, pc.desk.t(lot.requester)]
	return Sheet.label("Pick up the shipment here and take it to %s.") % dest


# A loan deduction is the one exception where the carrier rate differs
# from the expected deposit. Don't subtract the value of fuel in the tank.
func payment(row: Dictionary) -> String:
	var value := Proceeds.quote(pc, row.shipment, row.get("haul_estimate", {}))
	if value != row.shipment.fee:return Sheet.label("After loan payment ≈%s") % Sheet.cash(value)
	return Sheet.label("Reward · %s") % Sheet.cash(value)


func conditions(row: Dictionary) -> String:
	# One concrete obstacle or material hazard. A reachable pump,
	# normal fuel use and dispatch's internal accounts are not warnings.
	if pc.needs_local_ship(row):return pc.desk.t("Call your ship to accept")
	if pc.cargo_required(row):return pc.Quay.t(pc, "Fit your compression module in the hold below deck.")
	var q: Dictionary = row.get("haul_estimate", {})
	if not q.is_empty():
		if q.beyond or q.dry:return Sheet.label("Out of range. Choose a shorter run.")
		if not q.funded:return Sheet.label("Check the route with dispatch.") if row.shipment.shared else Sheet.ready(q)
		if q.upfront > pc.wallet.total():return Sheet.label("Not enough for fuel. The docks have paid work.")
		if q.net <= 0 and row.shipment.shared and pc.action.disabled:return Sheet.label("Check the route with dispatch.")
		if q.need > pc.ship.flight.avionics.fuel and pc.action.disabled:return pc.ship.training.trip.payday.freight_text("Refuel first")
	var danger: bool = row.get("haul_rate", {}).get("risk", 0) > 0
	var warning := Sheet.label("Pirate risk") if danger else ""
	return changed + (" · " if not changed.is_empty() and danger else "") + warning
