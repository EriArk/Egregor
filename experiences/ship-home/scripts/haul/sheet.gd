# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One promise on the ticket and one actual deposit in the log.
## Keep signed figures for settlement and navigation. Show what changed hands.
const L = preload("../game_language.gd")
const Pump = preload("../ship_service/bill.gd")
const Labels = preload("../ship_service/labels.gd")

static func t(key: String) -> String:
	return L.t(key, "freight-costs")

static func label(key: String) -> String:
	return L.t(key, "haul-brief")

static func cash(n: int) -> String:
	return t("%d cr") % n

static func ready(q: Dictionary) -> String:
	if not q.funded:
		return L.t("Buyer short of funds", "quay-jobs")
	if q.dry or q.beyond:
		return t("No pump on this leg. Refuel before accepting.")
	if q.upfront > 0:
		return t("Refuel first · %d cr") % q.upfront
	return ""

static func saved(w, lot: Dictionary) -> Dictionary:
	if lot.stage != 3:
		return {}
	if lot.shared:
		return lot.get("reading", {})
	for r: Dictionary in w.deliveries:
		if r.id == lot.id and r.get("paid") == lot.fee:
			return r.get("statement", {})
	return {}

static func time(q: Dictionary) -> String:
	var minutes := maxi(1, ceili(q.duration / 60.0))
	return t("≈%d min incl. pickup" if q.pickup else "≈%d min round trip") % minutes

# Only on the requested spread. No unconfirmed backhaul or second fuel charge.
static func offer(q: Dictionary) -> String:
	if not q.funded:
		return L.t("Buyer short of funds", "quay-jobs")
	var loan := int(q.get("repayment", 0))
	if loan > 0:
		return t("≈%d cr left · %d to loan") % [int(q.net) - loan, loan]
	return t("≈%d cr net round trip" if q.get("back", 0.0) > 0 else "≈%d cr after fuel") % int(q.net)

static func earnings(s: Dictionary) -> String:
	if not s.has_all(["net", "cost"]):
		return ""
	return t("Net at delivery · %d cr") % int(s.net)

# Only the logbook carries these details. Stop at the meter recorded on
# handover. An empty return is a forecast, never a charge on a paid trip.
static func entry(row: Dictionary) -> String:
	var s: Dictionary = row.get("statement", {})
	if row.get("family") != "freight" or not row.has("paid") or s.is_empty():
		return ""
	# The log already draws the route and signed deposit. Keep the
	# original readings in the record, not in the player's job description.
	var paid := int(row.paid)
	var text := label("Credited") + "  " + deposit(paid, s)
	var loan := withheld(paid, s)
	if loan > 0:text += "\n" + t("Loan payment %d cr") % loan
	return text

static func units(quantity: float) -> String:
	var amount := "%.2f" % quantity
	if L.current() in ["ru", "es", "pt_BR"]:
		amount = amount.replace(".", ",")
	return Labels.t("%s units") % amount

static func reading(meter: int, rate: int) -> String:
	return units(float(meter) / (rate * Pump.METER))

static func withheld(paid: int, statement: Dictionary) -> int:
	return clampi(int(statement.get("withheld", 0)), 0, maxi(0, paid))

static func deposit(paid: int, statement: Dictionary) -> String:
	return "+" + cash(paid - withheld(paid, statement))

# Only for the archive's amount badges and total. Keep the signed row for
# entry(), the original forecast and all payment / validation paths.
static func display_row(row: Dictionary) -> Dictionary:
	if row.get("family") != "freight" or not row.has("paid") or not row.get("statement", {}).get("withheld", 0):
		return row
	var view := row.duplicate()
	view.paid = int(row.paid) - withheld(row.paid, row.statement)
	return view

# Dock shifts still include the repayment in their own result message.
static func result(paid: int, statement: Dictionary) -> String:
	return deposit(paid, statement)
